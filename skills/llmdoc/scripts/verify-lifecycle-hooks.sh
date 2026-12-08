#!/usr/bin/env bash
set -eu

skill_root="$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)"
plugin_root="$(CDPATH= cd -- "$skill_root/../.." && pwd)"
project_dir="${1:-$plugin_root}"
session_script="$skill_root/templates/session-start.sh"
template_hooks="$skill_root/templates/codex-hooks.json"
bundled_hooks="$plugin_root/hooks/hooks.json"

fail() {
  printf 'FAIL: %s\n' "$1" >&2
  exit 1
}

assert_contains() {
  value="$1"
  expected="$2"
  printf '%s' "$value" | grep -F -e "$expected" >/dev/null \
    || fail "expected output to contain: $expected"
}

assert_not_contains() {
  value="$1"
  unexpected="$2"
  if printf '%s' "$value" | grep -F -e "$unexpected" >/dev/null; then
    fail "expected output not to contain: $unexpected"
  fi
}

cold_output="$(CDPATH= cd -- "$project_dir" && "$session_script" cold)"
resume_output="$(CDPATH= cd -- "$project_dir" && "$session_script" resume)"
compact_output="$(CDPATH= cd -- "$project_dir" && "$session_script" compact)"

assert_contains "$cold_output" "LLMDOC_COLD_START v1"
assert_contains "$cold_output" "Load the llmdoc skill once"
assert_contains "$resume_output" "LLMDOC_RESUME v1"
assert_contains "$compact_output" "LLMDOC_COMPACT_REENTRY v1"
assert_contains "$compact_output" "Do not reload the llmdoc skill"
assert_not_contains "$compact_output" "Load the llmdoc skill once"

cold_fingerprint="$(printf '%s' "$cold_output" | sed -n 's/.*startup-pack-fingerprint=\([0-9a-z-]*\).*/\1/p')"
compact_fingerprint="$(printf '%s' "$compact_output" | sed -n 's/.*startup-pack-fingerprint=\([0-9a-z-]*\).*/\1/p')"

[ -n "$cold_fingerprint" ] || fail "cold-start fingerprint is missing"
[ "$cold_fingerprint" = "$compact_fingerprint" ] \
  || fail "cold-start and compact fingerprints differ"

assert_contains "$(<"$template_hooks")" '"matcher": "^(startup|clear)$"'
assert_contains "$(<"$template_hooks")" '"matcher": "^resume$"'
assert_contains "$(<"$template_hooks")" '"matcher": "^compact$"'
assert_contains "$(<"$bundled_hooks")" '"matcher": "^(startup|clear)$"'
assert_contains "$(<"$bundled_hooks")" '"matcher": "^resume$"'
assert_contains "$(<"$bundled_hooks")" '"matcher": "^compact$"'

if command -v jq >/dev/null 2>&1; then
  jq -e . "$template_hooks" >/dev/null
  jq -e . "$bundled_hooks" >/dev/null
fi

# Language fixture: a zh-CN primary with an en mirror in a throwaway git repository.
lang_helper="$skill_root/scripts/llmdoc-lang.sh"
if command -v git >/dev/null 2>&1; then
  fixture="$(mktemp -d "${TMPDIR:-/tmp}/llmdoc-lang-fixture.XXXXXX")"
  cleanup_fixture() {
    case "$fixture" in
      "${TMPDIR:-/tmp}"/llmdoc-lang-fixture.*) rm -r -f -- "$fixture" ;;
    esac
  }
  trap cleanup_fixture EXIT
  (
    cd "$fixture"
    git init -q
    git config user.email fixture@example.invalid
    git config user.name fixture
    mkdir -p llmdoc/must llmdoc/state llmdoc/memory llmdoc-en/must
    printf '# 索引\n\n- [基础](must/basics.md)\n' > llmdoc/index.md
    printf '# 启动\n\n1. `llmdoc/must/basics.md`\n' > llmdoc/startup.md
    printf '# 基础\n\n- team-baseline-path: ../base\n' > llmdoc/must/basics.md
    printf -- '- watermark-commit: none\n' > llmdoc/state/sync.md
    printf '# Gaps\n' > llmdoc/memory/doc-gaps.md
    printf 'primary: llmdoc zh-CN\nmirror: llmdoc-en en\n' > .llmdoc.conf
    printf '# Index\n\n- [Basics](must/basics.md)\n' > llmdoc-en/index.md
    printf '# Startup\n\n1. `llmdoc-en/must/basics.md`\n' > llmdoc-en/startup.md
    printf '# Basics\n\n- team-baseline-path: ../base\n' > llmdoc-en/must/basics.md
    git add -A
    git commit -q -m fixture
  )
  bash "$lang_helper" -C "$fixture" lint llmdoc-en index.md startup.md must/basics.md >/dev/null \
    || fail "lint rejected a structurally faithful translation"
  bash "$lang_helper" -C "$fixture" record llmdoc-en index.md startup.md must/basics.md >/dev/null \
    || fail "record failed on the fixture"
  status_out="$(bash "$lang_helper" -C "$fixture" status llmdoc-en)"
  assert_not_contains "$status_out" "stale"
  assert_not_contains "$status_out" "missing"
  assert_not_contains "$status_out" "state/"
  assert_not_contains "$status_out" "memory/"

  en_cold="$(CLAUDE_PROJECT_DIR="$fixture" LLMDOC_LANG=en "$session_script" cold)"
  assert_contains "$en_cold" "Read llmdoc-en/index.md"
  assert_contains "$en_cold" "Edit docs only in llmdoc/"
  assert_not_contains "$en_cold" "behind the primary"
  zh_cold="$(CLAUDE_PROJECT_DIR="$fixture" LLMDOC_LANG= "$session_script" cold)"
  assert_contains "$zh_cold" "Read llmdoc/index.md"

  printf '\n更新\n' >> "$fixture/llmdoc/must/basics.md"
  en_stale="$(CLAUDE_PROJECT_DIR="$fixture" LLMDOC_LANG=en "$session_script" cold)"
  assert_contains "$en_stale" "1 mirror doc(s) are behind the primary"
  assert_contains "$en_stale" "must/basics.md"
  zh_stale="$(CLAUDE_PROJECT_DIR="$fixture" LLMDOC_LANG= "$session_script" cold)"
  assert_contains "$zh_stale" "llmdoc-en (en) 1 doc(s) behind"
  en_compact="$(CLAUDE_PROJECT_DIR="$fixture" LLMDOC_LANG=en "$session_script" compact)"
  assert_contains "$en_compact" "Do not reload the llmdoc skill, llmdoc-en/index.md"

  if command -v jq >/dev/null 2>&1; then
    printf '%s' "$en_stale" | jq -e . >/dev/null || fail "mirror cold-start output is not valid JSON"
  fi

  # The manifest describes the mirror, so a git-ignored or absent .llmdoc.conf changes nothing.
  manifest="$(cat "$fixture/llmdoc-en/state/mirror.md")"
  assert_contains "$manifest" "- source-lang: zh-CN"
  assert_contains "$manifest" "- sync: auto"
  mv "$fixture/.llmdoc.conf" "$fixture/.llmdoc.conf.off"
  discovered="$(bash "$lang_helper" -C "$fixture" resolve)"
  assert_contains "$discovered" "config=discovered"
  assert_contains "$discovered" "mirror=llmdoc-en en auto"
  assert_contains "$(bash "$lang_helper" -C "$fixture" pathspecs)" ":(exclude)llmdoc-en/**"
  en_noconf="$(CLAUDE_PROJECT_DIR="$fixture" LLMDOC_LANG=en "$session_script" cold)"
  assert_contains "$en_noconf" "Read llmdoc-en/index.md"
  assert_contains "$en_noconf" "1 mirror doc(s) are behind the primary"
  mv "$fixture/.llmdoc.conf.off" "$fixture/.llmdoc.conf"

  # Numbers in source prose must survive translation (a warning, not an error).
  printf '# 基础\n\n- team-baseline-path: ../base\n- 超时 15 天自动完成，错误码 158\n' > "$fixture/llmdoc/must/basics.md"
  printf '# Basics\n\n- team-baseline-path: ../base\n- auto-complete after fifteen days, error 158\n' > "$fixture/llmdoc-en/must/basics.md"
  lint_out="$(bash "$lang_helper" -C "$fixture" lint llmdoc-en must/basics.md)" \
    || fail "a number-only lint finding must not be an error"
  assert_contains "$lint_out" "number(s) in source prose missing from the mirror: 15"
  assert_not_contains "$lint_out" "158"

  # A verbatim code span with CJK text needs a gloss for an English reader.
  printf '# 基础\n\n- team-baseline-path: ../base\n- 归属 `会话 appId`\n' > "$fixture/llmdoc/must/basics.md"
  printf '# Basics\n\n- team-baseline-path: ../base\n- owner `会话 appId`\n' > "$fixture/llmdoc-en/must/basics.md"
  assert_contains "$(bash "$lang_helper" -C "$fixture" lint llmdoc-en must/basics.md)" "1 inline code span(s) with CJK text have no parenthesized gloss"
  printf '# Basics\n\n- team-baseline-path: ../base\n- owner `会话 appId` (session appId)\n' > "$fixture/llmdoc-en/must/basics.md"
  assert_not_contains "$(bash "$lang_helper" -C "$fixture" lint llmdoc-en must/basics.md)" "gloss"

  # A git-ignored config is not copied into a linked worktree: the worktree borrows the main
  # worktree's copy, unless it has its own or its branch tracks one.
  wt_main="$fixture/wt-main"
  wt_link="$fixture/wt-link"
  (
    mkdir -p "$wt_main/llmdoc"
    cd "$wt_main"
    git init -q
    git config user.email fixture@example.invalid
    git config user.name fixture
    printf '# 索引\n' > llmdoc/index.md
    printf '# 启动\n' > llmdoc/startup.md
    printf '.llmdoc.conf\n' > .gitignore
    git add -A
    git commit -q -m fixture
    printf 'primary: llmdoc zh-CN\n' > .llmdoc.conf
    git worktree add -q -b wt-branch "$wt_link"
  )
  main_resolve="$(bash "$lang_helper" -C "$wt_main" resolve)"
  assert_not_contains "$main_resolve" "config_from="
  link_resolve="$(bash "$lang_helper" -C "$wt_link" resolve)"
  assert_contains "$link_resolve" "config=present"
  assert_contains "$link_resolve" "config_from="
  assert_contains "$link_resolve" "primary_lang=zh-CN"
  link_cold="$(CLAUDE_PROJECT_DIR="$wt_link" LLMDOC_LANG= "$session_script" cold)"
  assert_contains "$link_cold" "using the main worktree's"
  if command -v jq >/dev/null 2>&1; then
    printf '%s' "$link_cold" | jq -e . >/dev/null || fail "borrowed-config cold-start output is not valid JSON"
  fi
  # The worktree's own config wins.
  printf 'primary: llmdoc en\n' > "$wt_link/.llmdoc.conf"
  own_resolve="$(bash "$lang_helper" -C "$wt_link" resolve)"
  assert_contains "$own_resolve" "primary_lang=en"
  assert_not_contains "$own_resolve" "config_from="
  # A config tracked on the worktree's branch is never borrowed, even when deleted on disk.
  (cd "$wt_link" && git add -f .llmdoc.conf && git commit -q -m conf && rm .llmdoc.conf)
  tracked_resolve="$(bash "$lang_helper" -C "$wt_link" resolve)"
  assert_contains "$tracked_resolve" "config=absent"
  assert_not_contains "$tracked_resolve" "config_from="
fi

printf 'Lifecycle hook verification passed. fingerprint=%s\n' "$cold_fingerprint"
