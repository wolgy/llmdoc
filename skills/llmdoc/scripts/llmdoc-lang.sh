#!/usr/bin/env bash
# llmdoc multi-language helper. Deterministic plumbing shared by the SessionStart hook,
# /llmdoc:update, /llmdoc:translate, /llmdoc:prune, and /llmdoc:review.
#
# Contract: skills/llmdoc/references/languages.md
#
# Subcommands (project root = git toplevel of $CLAUDE_PROJECT_DIR or $PWD, override with -C <dir>):
#   resolve                 print key=value lines: config (present|discovered|absent), primary_dir,
#                           primary_lang, read_dir, read_lang, read_role (primary|mirror), note,
#                           and one `mirror=<dir> <lang> <sync>` line per mirror. A linked
#                           worktree with no .llmdoc.conf (and none tracked) reads the main
#                           worktree's untracked one (config_from=<main worktree>). Without
#                           any config, mirrors are discovered from <dir>/state/mirror.md
#                           manifests in top-level directories (config=discovered)
#   pathspecs               print one git exclude pathspec per line covering every doc root
#                           and .llmdoc.conf (for "is there source work?" diffs)
#   status <mirror-dir>     print "<state> <relpath>" per mirrorable path; states:
#                           ok | missing | stale | orphan | edited | stale-edited
#   record <mirror-dir> <relpath>...
#                           record current source/mirror blobs for the given paths in
#                           <mirror-dir>/state/mirror.md; a path whose source file is gone is
#                           dropped from the manifest (delete the mirror file first)
#   lint <mirror-dir> <relpath>...
#                           structural check of mirror files against their sources, plus a
#                           number-survival check on prose; prints "ERROR|WARN <relpath>: <reason>"
#                           lines, exits 1 on any ERROR
#
# Requires git for status/record (blob hashes); resolve/pathspecs work without git.
# Portable to macOS bash 3.2 and BSD awk.

set -u

CONF_NAME=".llmdoc.conf"

die() {
  printf 'llmdoc-lang: %s\n' "$1" >&2
  exit 2
}

project_dir="${CLAUDE_PROJECT_DIR:-$PWD}"
if [ "${1:-}" = "-C" ]; then
  [ -n "${2:-}" ] || die "-C needs a directory"
  project_dir="$2"
  shift 2
fi
if command -v git >/dev/null 2>&1; then
  git_root="$(git -C "$project_dir" rev-parse --show-toplevel 2>/dev/null || true)"
  [ -n "$git_root" ] && project_dir="$git_root"
fi

conf="$project_dir/$CONF_NAME"
conf_from=""    # main worktree path when its untracked config is borrowed

# A git-ignored config is not copied into linked worktrees (agent isolation, `git worktree
# add`). When this worktree has no config and does not track one, borrow the main worktree's
# untracked config, read-only. A tracked config is branch content: never borrowed.
borrow_main_config() {
  [ -f "$conf" ] && return 0
  command -v git >/dev/null 2>&1 || return 0
  git -C "$project_dir" ls-files --error-unmatch -- "$CONF_NAME" >/dev/null 2>&1 && return 0
  git -C "$project_dir" cat-file -e "HEAD:$CONF_NAME" 2>/dev/null && return 0
  main="$(git -C "$project_dir" worktree list --porcelain 2>/dev/null | awk '
    NR == 1 && /^worktree / { sub(/^worktree /, ""); p = $0; next }
    NR > 1 && /^$/ { exit }
    /^bare$/ { p = "" }
    END { print p }')"
  [ -n "$main" ] && [ -f "$main/$CONF_NAME" ] || return 0
  [ "$(cd -P -- "$main" 2>/dev/null && pwd -P)" != "$(cd -P -- "$project_dir" 2>/dev/null && pwd -P)" ] || return 0
  git -C "$main" ls-files --error-unmatch -- "$CONF_NAME" >/dev/null 2>&1 && return 0
  conf="$main/$CONF_NAME"
  conf_from="$main"
}
borrow_main_config

lower() { printf '%s' "$1" | tr '[:upper:]' '[:lower:]'; }

# Doc-root paths are repo-root-relative, no spaces, no leading '/', no '..' segment.
valid_dir() {
  case "$1" in
    ''|/*|*' '*|..|../*|*/..|*/../*) return 1 ;;
  esac
  return 0
}

# --- config parsing ---------------------------------------------------------------
primary_dir="llmdoc"
primary_lang=""
sync_default="auto"
default_read=""
mirrors=""      # newline-separated "dir lang sync"
config_state="absent"
config_errors=""

add_error() { config_errors="${config_errors}${config_errors:+; }$1"; }

parse_config() {
  [ -f "$conf" ] || return 0
  config_state="present"
  while IFS= read -r raw || [ -n "$raw" ]; do
    line="${raw%%#*}"
    # trim
    line="$(printf '%s' "$line" | sed -e 's/^[[:space:]]*//' -e 's/[[:space:]]*$//')"
    [ -n "$line" ] || continue
    key="${line%%:*}"
    [ "$key" != "$line" ] || { add_error "unparsable line: $line"; continue; }
    value="$(printf '%s' "${line#*:}" | sed -e 's/^[[:space:]]*//')"
    # shellcheck disable=SC2086
    set -- $value
    case "$key" in
      primary)
        if [ $# -ge 1 ] && valid_dir "$1"; then primary_dir="${1%/}"; else add_error "invalid primary dir"; fi
        primary_lang="${2:-}"
        ;;
      mirror)
        if [ $# -lt 2 ] || ! valid_dir "$1"; then add_error "invalid mirror line: $value"; continue; fi
        m_sync="${3:-}"
        case "$m_sync" in ''|auto|manual|off) ;; *) add_error "invalid sync '$m_sync' for mirror $1"; m_sync="" ;; esac
        mirrors="${mirrors}${1%/} $2 ${m_sync:--}
"
        ;;
      sync)
        case "${1:-}" in auto|manual|off) sync_default="$1" ;; *) add_error "invalid sync '${1:-}'" ;; esac
        ;;
      default-read)
        default_read="${1:-}"
        ;;
      *)
        add_error "unknown key: $key"
        ;;
    esac
  done < "$conf"
}

# Without .llmdoc.conf (it may be kept untracked, per person), every recorded mirror still
# describes itself: its manifest header names the source root, both languages, and the sync
# mode. Discovery covers top-level directories only.
manifest_field() {   # file key -> value of "- key: value" in the manifest header
  awk -v k="$2" '/^\|/ { exit } index($0, "- " k ": ") == 1 { sub(/^- [^:]*: */, ""); print; exit }' "$1"
}

discover_manifests() {
  [ -f "$conf" ] && return 0
  found_source=""
  for f in "$project_dir"/*/state/mirror.md; do
    [ -f "$f" ] || continue
    d="${f%/state/mirror.md}"; d="${d##*/}"
    src="$(manifest_field "$f" source)"; lang="$(manifest_field "$f" lang)"
    [ -n "$src" ] && [ -n "$lang" ] && valid_dir "$src" || continue
    if [ -n "$found_source" ] && [ "$found_source" != "$src" ]; then
      add_error "mirror manifests disagree on the primary ($found_source vs $src); declare it in $CONF_NAME"
      continue
    fi
    found_source="$src"
    primary_dir="${src%/}"
    s_lang="$(manifest_field "$f" source-lang)"
    [ -z "$s_lang" ] || primary_lang="$s_lang"
    m_sync="$(manifest_field "$f" sync)"
    case "$m_sync" in auto|manual|off) ;; *) m_sync="-" ;; esac
    mirrors="${mirrors}${d} ${lang} ${m_sync}
"
    config_state="discovered"
  done
}
parse_config
discover_manifests

# Resolve per-mirror sync and validate nesting.
resolved_mirrors=""
while IFS=' ' read -r m_dir m_lang m_sync; do
  [ -n "$m_dir" ] || continue
  [ "$m_sync" = "-" ] && m_sync="$sync_default"
  case "$m_dir/" in
    "$primary_dir/"*) add_error "mirror $m_dir is inside primary $primary_dir"; continue ;;
  esac
  case "$primary_dir/" in
    "$m_dir/"*) add_error "primary $primary_dir is inside mirror $m_dir"; continue ;;
  esac
  if [ -n "$primary_lang" ] && [ "$(lower "$m_lang")" = "$(lower "$primary_lang")" ]; then
    add_error "mirror $m_dir repeats the primary language $m_lang"; continue
  fi
  resolved_mirrors="${resolved_mirrors}${m_dir} ${m_lang} ${m_sync}
"
done <<EOF
$mirrors
EOF
mirrors="$resolved_mirrors"

mirror_lang_of() {   # dir -> lang (empty when not configured)
  printf '%s' "$mirrors" | awk -v d="$1" '$1 == d { print $2; exit }'
}

# --- read-root resolution ---------------------------------------------------------
resolve_read() {
  read_dir="$primary_dir"
  read_lang="$primary_lang"
  read_role="primary"
  note=""
  want="${LLMDOC_LANG:-$default_read}"
  [ -n "$want" ] || return 0
  if [ -n "$primary_lang" ] && [ "$(lower "$want")" = "$(lower "$primary_lang")" ]; then
    return 0
  fi
  hit="$(printf '%s' "$mirrors" | awk -v w="$(lower "$want")" 'tolower($2) == w { print $1 " " $2; exit }')"
  if [ -z "$hit" ]; then
    note="no '$want' mirror is configured; reading the primary $primary_dir/"
    return 0
  fi
  hit_dir="${hit%% *}"
  if [ ! -f "$project_dir/$hit_dir/index.md" ]; then
    note="mirror $hit_dir/ ($want) has not been generated yet; reading the primary $primary_dir/ (run /llmdoc:translate)"
    return 0
  fi
  read_dir="$hit_dir"
  read_lang="${hit#* }"
  read_role="mirror"
}

# --- mirror manifest helpers ------------------------------------------------------
require_git() {
  command -v git >/dev/null 2>&1 || die "git is required"
  git -C "$project_dir" rev-parse --is-inside-work-tree >/dev/null 2>&1 || die "not a git work tree"
}

require_mirror() {
  [ -n "$1" ] || die "missing mirror dir"
  [ -n "$(mirror_lang_of "$1")" ] || die "$1 is not a configured mirror (declare it in $CONF_NAME; recorded mirrors are also discovered from their manifest)"
}

mirror_sync_of() {
  printf '%s' "$mirrors" | awk -v d="$1" '$1 == d { print $3; exit }'
}

# Mirrorable source paths: every file under the primary root except state/ and memory/,
# relative to the primary root, sorted.
source_paths() {
  [ -d "$project_dir/$primary_dir" ] || return 0
  (
    cd "$project_dir/$primary_dir" || exit 0
    find . -type f ! -path './state/*' ! -path './memory/*' ! -name '.DS_Store' -print \
      | sed 's|^\./||' | LC_ALL=C sort
  )
}

mirror_paths() {
  [ -d "$project_dir/$1" ] || return 0
  (
    cd "$project_dir/$1" || exit 0
    find . -type f ! -path './state/*' ! -name '.DS_Store' -print | sed 's|^\./||' | LC_ALL=C sort
  )
}

# "relpath<TAB>blob" for each existing file under root dir $1 among paths on stdin.
hash_under() {
  root="$1"
  paths="$(cat)"
  [ -n "$paths" ] || return 0
  existing="$(printf '%s\n' "$paths" | while IFS= read -r p; do
    [ -f "$project_dir/$root/$p" ] && printf '%s\n' "$p"
  done)"
  [ -n "$existing" ] || return 0
  hashes="$(printf '%s\n' "$existing" | sed "s|^|$project_dir/$root/|" | git -C "$project_dir" hash-object --stdin-paths)"
  printf '%s\n' "$existing" > "${TMPDIR:-/tmp}/llmdoc-lang.$$.p"
  printf '%s\n' "$hashes" | paste "${TMPDIR:-/tmp}/llmdoc-lang.$$.p" -
  rm -f "${TMPDIR:-/tmp}/llmdoc-lang.$$.p"
}

# Manifest rows as "relpath<TAB>source-blob<TAB>mirror-blob".
manifest_rows() {
  f="$project_dir/$1/state/mirror.md"
  [ -f "$f" ] || return 0
  awk -F'|' '/^\| *`/ {
    p=$2; s=$3; m=$4
    gsub(/[ `]/, "", p); gsub(/[ `]/, "", s); gsub(/[ `]/, "", m)
    if (p != "") print p "\t" s "\t" m
  }' "$f"
}

cmd_status() {
  m="${1:-}"
  require_mirror "$m"
  require_git
  tmp="${TMPDIR:-/tmp}/llmdoc-lang-status.$$"
  source_paths | hash_under "$primary_dir" > "$tmp.src"
  mirror_paths "$m" | hash_under "$m" > "$tmp.mir"
  manifest_rows "$m" > "$tmp.man"
  awk -F'\t' '
    FILENAME == ARGV[1] { src[$1] = $2; next }
    FILENAME == ARGV[2] { mir[$1] = $2; next }
    { rs[$1] = $2; rm[$1] = $3 }
    END {
      for (p in src) {
        if (!(p in mir)) { print "missing " p; continue }
        stale = (!(p in rs) || rs[p] != src[p])
        edited = ((p in rm) && rm[p] != mir[p])
        if (stale && edited) print "stale-edited " p
        else if (stale) print "stale " p
        else if (edited) print "edited " p
        else print "ok " p
      }
      for (p in mir) if (!(p in src)) print "orphan " p
    }' "$tmp.src" "$tmp.mir" "$tmp.man" | LC_ALL=C sort -k2
  rm -f "$tmp.src" "$tmp.mir" "$tmp.man"
}

cmd_record() {
  m="${1:-}"
  require_mirror "$m"
  require_git
  shift
  [ $# -gt 0 ] || die "record needs at least one relpath"
  tmp="${TMPDIR:-/tmp}/llmdoc-lang-record.$$"
  : > "$tmp.req"
  for p in "$@"; do
    p="${p#./}"
    case "$p" in state/*|memory/*|/*|*..*) die "not a mirrorable path: $p" ;; esac
    if [ -f "$project_dir/$primary_dir/$p" ] && [ ! -f "$project_dir/$m/$p" ]; then
      die "cannot record $p: $m/$p does not exist (translate it first)"
    fi
    if [ ! -f "$project_dir/$primary_dir/$p" ] && [ -f "$project_dir/$m/$p" ]; then
      die "cannot drop $p: source is gone but $m/$p still exists (delete it first)"
    fi
    printf '%s\n' "$p" >> "$tmp.req"
  done
  hash_under "$primary_dir" < "$tmp.req" > "$tmp.src"
  hash_under "$m" < "$tmp.req" > "$tmp.mir"
  manifest_rows "$m" > "$tmp.old"
  awk -F'\t' '
    FILENAME == ARGV[1] { req[$1] = 1; next }
    FILENAME == ARGV[2] { src[$1] = $2; next }
    FILENAME == ARGV[3] { mir[$1] = $2; next }
    { if (!($1 in req)) row[$1] = $2 "\t" $3 }
    END {
      for (p in req) if ((p in src) && (p in mir)) row[p] = src[p] "\t" mir[p]
      for (p in row) print p "\t" row[p]
    }' "$tmp.req" "$tmp.src" "$tmp.mir" "$tmp.old" | LC_ALL=C sort > "$tmp.rows"
  mkdir -p "$project_dir/$m/state"
  {
    printf '# llmdoc mirror state\n'
    printf '<!-- Machine-managed by /llmdoc:translate and /llmdoc:update. Do not hand-edit.\n'
    printf '     Never index, never add to startup.md / MUST. Contract: llmdoc skill references/languages.md. -->\n\n'
    printf -- '- schema: 1\n'
    printf -- '- source: %s\n' "$primary_dir"
    [ -z "$primary_lang" ] || printf -- '- source-lang: %s\n' "$primary_lang"
    printf -- '- lang: %s\n' "$(mirror_lang_of "$m")"
    printf -- '- sync: %s\n' "$(mirror_sync_of "$m")"
    printf -- '- recorded-at: %s\n\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)"
    printf '| Path | Source blob | Mirror blob |\n|---|---|---|\n'
    awk -F'\t' '{ printf "| `%s` | `%s` | `%s` |\n", $1, $2, $3 }' "$tmp.rows"
  } > "$project_dir/$m/state/mirror.md"
  printf 'recorded %s path(s) in %s/state/mirror.md (%s row(s) total)\n' \
    "$#" "$m" "$(wc -l < "$tmp.rows" | tr -d '[:space:]')"
  rm -f "$tmp.req" "$tmp.src" "$tmp.mir" "$tmp.old" "$tmp.rows"
}

# --- lint -------------------------------------------------------------------------
count_re() { grep -cE "$1" "$2" 2>/dev/null || true; }

# Relative link targets of a markdown file, one per line (anchors and URLs dropped).
link_targets() {
  grep -oE '\]\([^)[:space:]]+\)' "$1" 2>/dev/null \
    | sed -e 's/^](//' -e 's/)$//' -e 's/#.*$//' \
    | grep -vE '^$|^[a-zA-Z][a-zA-Z0-9+.-]*:' || true
}

machine_keys() {
  grep -oE '^- [a-z][a-z0-9]*(-[a-z0-9]+)+:' "$1" 2>/dev/null | LC_ALL=C sort -u || true
}

code_spans() {
  grep -oE '`[^`]+`' "$1" 2>/dev/null | LC_ALL=C sort -u || true
}

# Numbers written in a file's prose: fenced blocks, inline code, and link targets removed
# (those are checked verbatim elsewhere). With $2 = all, nothing is removed.
prose_numbers() {
  awk -v all="${2:-}" '
    /^[[:space:]]*```/ { fence = !fence; if (all == "") next }
    fence && all == "" { next }
    { if (all == "") { gsub(/`[^`]*`/, ""); gsub(/\]\([^)]*\)/, "]") } print }' "$1" \
    | grep -oE '[0-9]+([.:][0-9]+)*' | LC_ALL=C sort -u || true
}

cmd_lint() {
  m="${1:-}"
  require_mirror "$m"
  shift
  [ $# -gt 0 ] || die "lint needs at least one relpath"
  errors=0
  case "$(lower "$(mirror_lang_of "$m")")" in zh*|ja*|ko*) cjk_mirror=1 ;; *) cjk_mirror=0 ;; esac
  tmp="${TMPDIR:-/tmp}/llmdoc-lang-lint.$$"
  set -f
  for p in "$@"; do
    p="${p#./}"
    s="$project_dir/$primary_dir/$p"
    t="$project_dir/$m/$p"
    if [ ! -f "$s" ]; then printf 'ERROR %s: source %s/%s does not exist\n' "$p" "$primary_dir" "$p"; errors=1; continue; fi
    if [ ! -f "$t" ]; then printf 'ERROR %s: mirror file is missing\n' "$p"; errors=1; continue; fi
    case "$p" in *.md) ;; *)
      cmp -s "$s" "$t" || { printf 'ERROR %s: non-markdown file must be a verbatim copy\n' "$p"; errors=1; }
      continue ;;
    esac
    for spec in 'fence:^[[:space:]]*```' 'heading:^#{1,6} ' 'table row:^[[:space:]]*\|'; do
      label="${spec%%:*}"; re="${spec#*:}"
      a="$(count_re "$re" "$s")"; b="$(count_re "$re" "$t")"
      [ "$a" = "$b" ] || { printf 'ERROR %s: %s count %s in source vs %s in mirror\n' "$p" "$label" "$a" "$b"; errors=1; }
    done
    a="$(machine_keys "$s")"; b="$(machine_keys "$t")"
    [ "$a" = "$b" ] || { printf 'ERROR %s: machine-readable "- key:" lines differ (must stay verbatim)\n' "$p"; errors=1; }
    # Every relative link that resolves from the source must resolve from the mirror.
    sd="$(dirname "$s")"; td="$(dirname "$t")"
    src_ok=0
    for l in $(link_targets "$s"); do [ -e "$sd/$l" ] && src_ok=$((src_ok + 1)); done
    mir_ok=0; mir_bad=""
    for l in $(link_targets "$t"); do
      if [ -e "$td/$l" ]; then mir_ok=$((mir_ok + 1)); else mir_bad="$mir_bad $l"; fi
    done
    if [ -n "$mir_bad" ]; then printf 'ERROR %s: dangling link(s) in mirror:%s\n' "$p" "$mir_bad"; errors=1; fi
    [ "$src_ok" -le "$mir_ok" ] || { printf 'ERROR %s: %s resolving link(s) in source vs %s in mirror\n' "$p" "$src_ok" "$mir_ok"; errors=1; }
    # Code spans should survive verbatim, except doc-root path prefixes rewritten to the mirror
    # (state/ and memory/ are never mirrored, so those keep pointing at the primary).
    # A span naming the primary root may also stay verbatim: it can quote another repository's
    # docs (same root name), which must not be rewritten.
    code_spans "$t" > "$tmp.t"
    missing="$(code_spans "$s" | LC_ALL=C comm -23 - "$tmp.t" \
      | sed -e "s|^\`$primary_dir/|\`$m/|" -e "s|^\`$m/state/|\`$primary_dir/state/|" -e "s|^\`$m/memory/|\`$primary_dir/memory/|" \
      | LC_ALL=C sort -u | LC_ALL=C comm -23 - "$tmp.t" | grep -c . || true)"
    [ "$missing" = 0 ] || printf 'WARN %s: %s code span(s) from the source are not verbatim in the mirror\n' "$p" "$missing"
    # Facts carried by numbers (error codes, states, limits, counts) must survive translation.
    prose_numbers "$t" all > "$tmp.t"
    lost="$(prose_numbers "$s" | LC_ALL=C comm -23 - "$tmp.t" | tr '\n' ' ' | sed 's/ $//')"
    [ -z "$lost" ] || printf 'WARN %s: number(s) in source prose missing from the mirror: %s\n' "$p" "$lost"
    # A verbatim span carrying CJK text is opaque to a non-CJK reader: it needs a gloss after it.
    if [ "$cjk_mirror" -eq 0 ] && command -v perl >/dev/null 2>&1; then
      bare="$(perl -CSD -ne 'if (/^\s*```/) { $f = !$f; next } next if $f;
        while (/`([^`]+)`(\s*\()?/g) { $n++ if !defined $2 && $1 =~ /[\x{3040}-\x{30ff}\x{3400}-\x{9fff}\x{ac00}-\x{d7af}]/ }
        END { print $n + 0 }' "$t" 2>/dev/null || echo 0)"
      [ "$bare" = 0 ] || printf 'WARN %s: %s inline code span(s) with CJK text have no parenthesized gloss\n' "$p" "$bare"
    fi
  done
  set +f
  rm -f "$tmp.t"
  [ "$errors" -eq 0 ] || exit 1
}

# --- dispatch ---------------------------------------------------------------------
sub="${1:-}"
[ $# -gt 0 ] && shift
case "$sub" in
  resolve)
    resolve_read
    printf 'config=%s\n' "$config_state"
    [ -z "$conf_from" ] || printf 'config_from=%s\n' "$conf_from"
    [ -z "$config_errors" ] || printf 'config_errors=%s\n' "$config_errors"
    printf 'primary_dir=%s\nprimary_lang=%s\nread_dir=%s\nread_lang=%s\nread_role=%s\nnote=%s\n' \
      "$primary_dir" "$primary_lang" "$read_dir" "$read_lang" "$read_role" "$note"
    printf '%s' "$mirrors" | while IFS= read -r l; do [ -n "$l" ] && printf 'mirror=%s\n' "$l"; done
    ;;
  pathspecs)
    printf ':(exclude)%s/**\n' "$primary_dir"
    printf '%s' "$mirrors" | while IFS=' ' read -r d _ _; do [ -n "$d" ] && printf ':(exclude)%s/**\n' "$d"; done
    printf ':(exclude)%s\n:(exclude).llmdoc-tmp/**\n' "$CONF_NAME"
    ;;
  status) cmd_status "$@" ;;
  record) cmd_record "$@" ;;
  lint) cmd_lint "$@" ;;
  *) die "usage: llmdoc-lang.sh [-C dir] resolve|pathspecs|status <mirror>|record <mirror> <path>...|lint <mirror> <path>..." ;;
esac
