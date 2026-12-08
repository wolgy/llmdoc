#!/usr/bin/env bash
set -eu

session_mode="${1:-cold}"
project_dir="${CLAUDE_PROJECT_DIR:-$PWD}"

if command -v git >/dev/null 2>&1; then
  git_root="$(git -C "$project_dir" rev-parse --show-toplevel 2>/dev/null || true)"
  if [ -n "$git_root" ]; then
    project_dir="$git_root"
  fi
fi

# Doc-root resolution (multi-language support, contract: references/languages.md).
# Fail-open: without the helper or .llmdoc.conf, the primary and read root are both llmdoc/.
primary_dir="llmdoc"
primary_lang=""
read_dir="llmdoc"
read_lang=""
read_role="primary"
lang_resolve_note=""
config_errors=""
config_from=""
mirror_lines=""
lang_helper="$(CDPATH= cd -- "$(dirname -- "$0")/../scripts" 2>/dev/null && pwd)/llmdoc-lang.sh"
if [ -f "$lang_helper" ]; then
  resolved="$(bash "$lang_helper" -C "$project_dir" resolve 2>/dev/null || true)"
  while IFS= read -r kv; do
    case "$kv" in
      primary_dir=?*) primary_dir="${kv#*=}" ;;
      primary_lang=*) primary_lang="${kv#*=}" ;;
      read_dir=?*) read_dir="${kv#*=}" ;;
      read_lang=*) read_lang="${kv#*=}" ;;
      read_role=?*) read_role="${kv#*=}" ;;
      note=*) lang_resolve_note="${kv#*=}" ;;
      config_errors=*) config_errors="${kv#*=}" ;;
      config_from=*) config_from="$(printf '%s' "${kv#*=}" | tr -d '"\\')" ;;  # embedded in JSON
      mirror=?*) mirror_lines="${mirror_lines}${kv#*=}
" ;;
    esac
  done <<RESOLVED
$resolved
RESOLVED
fi

if [ ! -d "$project_dir/$primary_dir" ]; then
  if [ "$session_mode" = compact ]; then
    exit 0
  fi

  cat <<'EOF'
{
  "hookSpecificOutput": {
    "hookEventName": "SessionStart",
    "additionalContext": "No llmdoc directory was detected. Fall back to README files and source code. If durable documentation would help, consider /llmdoc:init."
  }
}
EOF
  exit 0
fi

list_startup_files() {
  [ -f "$project_dir/$read_dir/index.md" ] && printf '%s\n' "$project_dir/$read_dir/index.md"
  [ -f "$project_dir/$read_dir/startup.md" ] && printf '%s\n' "$project_dir/$read_dir/startup.md"
  if [ -d "$project_dir/$read_dir/must" ]; then
    find "$project_dir/$read_dir/must" -type f -print
  fi
}

file_digest() {
  file_path="$1"
  if command -v git >/dev/null 2>&1; then
    git hash-object "$file_path"
  else
    cksum < "$file_path" | awk '{ print $1 "-" $2 }'
  fi
}

startup_manifest() {
  list_startup_files \
    | LC_ALL=C sort \
    | while IFS= read -r file_path; do
        relative_path="${file_path#"$project_dir"/}"
        byte_count="$(wc -c < "$file_path" | tr -d '[:space:]')"
        printf '%s %s %s\n' "$(file_digest "$file_path")" "$byte_count" "$relative_path"
      done
}

manifest="$(startup_manifest)"
startup_bytes="$(printf '%s\n' "$manifest" | awk '{ total += $2 } END { print total + 0 }')"

if command -v git >/dev/null 2>&1; then
  startup_fingerprint="$(printf '%s' "$manifest" | git hash-object --stdin)"
else
  startup_fingerprint="cksum-$(printf '%s' "$manifest" | cksum | awk '{ print $1 "-" $2 }')"
fi

startup_budget="${LLMDOC_STARTUP_MAX_BYTES:-24576}"
case "$startup_budget" in
  ''|*[!0-9]*) startup_budget=24576 ;;
esac

if [ "$startup_bytes" -gt "$startup_budget" ]; then
  budget_note="The startup pack exceeds the recommended byte budget; load it for this cold start, then use /llmdoc:update to shrink MUST docs or add layered routing."
else
  budget_note="The startup pack is within the recommended byte budget."
fi

# Watermark drift status line. Read-only, fail-open: any missing input degrades to
# an empty note, never to an error — this hook must not block a session start.
watermark_drift_note() {
  command -v git >/dev/null 2>&1 || return 0
  [ -f "$project_dir/$primary_dir/state/sync.md" ] || return 0
  git -C "$project_dir" rev-parse --is-inside-work-tree >/dev/null 2>&1 || return 0

  wm="$(awk -F': ' '/^- watermark-commit:/{print $2}' "$project_dir/$primary_dir/state/sync.md" 2>/dev/null | tr -d '[:space:]' || true)"
  [ -n "$wm" ] || return 0

  if ! git -C "$project_dir" rev-parse --verify --quiet "${wm}^{commit}" >/dev/null 2>&1; then
    printf 'llmdoc drift: the watermark commit is missing from this clone; run /llmdoc:update to re-baseline.'
    return 0
  fi
  if ! git -C "$project_dir" merge-base --is-ancestor "$wm" HEAD 2>/dev/null; then
    printf 'llmdoc drift: the watermark is not an ancestor of HEAD (rebase or divergence); run /llmdoc:update to re-baseline.'
    return 0
  fi

  behind="$(git -C "$project_dir" rev-list --count "${wm}..HEAD" 2>/dev/null || true)"
  case "$behind" in ''|*[!0-9]*) return 0 ;; esac
  if [ "$behind" -eq 0 ]; then
    printf 'llmdoc drift: none — docs are synced through HEAD.'
    return 0
  fi

  # Exclude every doc root (primary and mirrors) and the language config: a translation
  # commit is doc work, never source drift.
  set -- ":(exclude)$primary_dir/**" ":(exclude).llmdoc.conf"
  while IFS=' ' read -r m_dir _ _; do
    if [ -n "$m_dir" ]; then set -- "$@" ":(exclude)$m_dir/**"; fi
  done <<MIRRORS
$mirror_lines
MIRRORS
  changed="$(git -C "$project_dir" diff --name-only "$wm" HEAD -- "$@" 2>/dev/null | grep -c . || true)"
  case "$changed" in ''|*[!0-9]*) changed=0 ;; esac
  if [ "$changed" -eq 0 ]; then
    printf 'llmdoc drift: %s doc-only commit(s) behind; the next /llmdoc:update fast-forwards the watermark.' "$behind"
    return 0
  fi

  impacted_note=""
  routing="$project_dir/$primary_dir/must/doc-routing.md"
  if [ -f "$routing" ]; then
    glob_hits=0
    globs="$(awk -F'|' '/^\|/{print $3}' "$routing" 2>/dev/null | grep -o '`[^`]*`' | tr -d '`' || true)"
    while IFS= read -r glob; do
      [ -n "$glob" ] || continue
      if [ -n "$(git -C "$project_dir" diff --name-only "$wm" HEAD -- ":(glob)$glob" 2>/dev/null | head -1)" ]; then
        glob_hits=$((glob_hits + 1))
      fi
    done <<DRIFT_GLOBS
$globs
DRIFT_GLOBS
    [ "$glob_hits" -gt 0 ] && impacted_note=" ~${glob_hits} routed code area(s) impacted."
  fi

  printf 'llmdoc drift: %s commit(s) behind the watermark, %s source file(s) changed.%s Consider /llmdoc:update.' "$behind" "$changed" "$impacted_note"
}

drift_note="$(watermark_drift_note 2>/dev/null || true)"

# Language line. Read-only and fail-open, like the drift line.
language_note() {
  [ -f "$lang_helper" ] || return 0
  out=""
  [ -z "$config_from" ] || out="llmdoc language: this worktree has no .llmdoc.conf; using the main worktree's ${config_from}/.llmdoc.conf (read-only here)."
  [ -z "$config_errors" ] || out="${out:+$out }.llmdoc.conf errors (fix the file${config_from:+ in ${config_from}/}): ${config_errors}."
  [ -z "$lang_resolve_note" ] || out="${out:+$out }llmdoc language: ${lang_resolve_note}."
  if [ "$read_role" = mirror ]; then
    out="${out:+$out }llmdoc language: reading ${read_dir}/, the ${read_lang} mirror of the primary ${primary_dir}/ (${primary_lang:-primary language}). Edit docs only in ${primary_dir}/ via /llmdoc:update, never in ${read_dir}/; state/ and memory/ exist only in ${primary_dir}/."
    behind="$(bash "$lang_helper" -C "$project_dir" status "$read_dir" 2>/dev/null \
      | awk '$1 == "missing" || $1 == "stale" || $1 == "stale-edited" { print $2 }' || true)"
    if [ -n "$behind" ]; then
      n="$(printf '%s\n' "$behind" | grep -c .)"
      sample="$(printf '%s\n' "$behind" | head -3 | tr '\n' ' ' | sed 's/ $//')"
      more=""
      [ "$n" -gt 3 ] && more=" (+$((n - 3)) more)"
      out="$out ${n} mirror doc(s) are behind the primary; for these read ${primary_dir}/<same path> instead: ${sample}${more}. /llmdoc:translate refreshes them."
    fi
  elif [ -n "$mirror_lines" ]; then
    lag=""
    while IFS=' ' read -r m_dir m_lang m_sync; do
      if [ -z "$m_dir" ] || [ "$m_sync" = off ]; then continue; fi
      if [ ! -d "$project_dir/$m_dir" ]; then
        lag="${lag}${lag:+, }${m_dir} (${m_lang}) not generated"
        continue
      fi
      c="$(bash "$lang_helper" -C "$project_dir" status "$m_dir" 2>/dev/null \
        | awk '$1 != "ok" && $1 != "edited"' | grep -c . || true)"
      case "$c" in ''|*[!0-9]*|0) ;; *) lag="${lag}${lag:+, }${m_dir} (${m_lang}) ${c} doc(s) behind" ;; esac
    done <<MIRRORS
$mirror_lines
MIRRORS
    [ -z "$lag" ] || out="${out:+$out }llmdoc mirrors: ${lag}; /llmdoc:translate refreshes them."
  fi
  printf '%s' "$out"
}

lang_note="$(language_note 2>/dev/null || true)"

case "$session_mode" in
  compact)
    cat <<EOF
{
  "hookSpecificOutput": {
    "hookEventName": "SessionStart",
    "additionalContext": "LLMDOC_COMPACT_REENTRY v1. Current startup-pack-fingerprint=${startup_fingerprint}; startup-pack-bytes=${startup_bytes}. Continue the same task from the compacted summary. Do not reload the llmdoc skill, ${read_dir}/index.md, ${read_dir}/startup.md, MUST docs, or already-loaded task docs merely because compaction occurred. Re-read only when the summary is insufficient, the preserved fingerprint differs, a relevant file changed, a new subsystem is entered, or evidence conflicts. Prefer the smallest targeted read; a compact event alone never authorizes a full llmdoc reload. Preserve or refresh the compact LLMDOC_STATE block on the next compaction."
  }
}
EOF
    ;;
  resume)
    cat <<EOF
{
  "hookSpecificOutput": {
    "hookEventName": "SessionStart",
    "additionalContext": "LLMDOC_RESUME v1. Current startup-pack-fingerprint=${startup_fingerprint}; startup-pack-bytes=${startup_bytes}. If the resumed summary contains a usable LLMDOC_STATE with the same fingerprint, continue from it without reloading already-loaded docs. If the state is absent, stale, or insufficient, perform the cold-start read once: load the llmdoc skill, then ${read_dir}/index.md, ${read_dir}/startup.md, and its listed MUST docs. Read only task-relevant guides and subsystem docs. ${budget_note} ${drift_note}${lang_note:+ $lang_note}"
  }
}
EOF
    ;;
  *)
    cat <<EOF
{
  "hookSpecificOutput": {
    "hookEventName": "SessionStart",
    "additionalContext": "LLMDOC_COLD_START v1. startup-pack-fingerprint=${startup_fingerprint}; startup-pack-bytes=${startup_bytes}; recommended-max-bytes=${startup_budget}. Load the llmdoc skill once. Read ${read_dir}/index.md, then ${read_dir}/startup.md, then the MUST docs listed there. Read only task-relevant guides and subsystem docs. Before non-trivial edits, align with the user. In future compaction summaries preserve a compact LLMDOC_STATE containing this fingerprint, active goal, loaded doc paths, invariants, decisions, changed files, validation status, next action, and unresolved risks; never copy full document bodies into that state. ${budget_note} ${drift_note}${lang_note:+ $lang_note}"
  }
}
EOF
    ;;
esac
