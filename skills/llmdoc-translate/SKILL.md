---
name: llmdoc-translate
description: "Codex-native entry skill for generating or refreshing translated llmdoc mirrors from the primary doc root, translating only files whose source changed. Use this when you want the /llmdoc:translate workflow in Codex."
allowed-tools: Read, Glob, Grep, Bash, Write, Edit
---

# llmdoc-translate

This skill is the Codex-native equivalent of `/llmdoc:translate`.

Use it to generate a translated mirror for the first time, refresh a `manual` mirror, repair a mirror after a failed refresh, or retranslate everything with `--full`.

The contract is the `llmdoc` skill's `references/languages.md`. Load the `llmdoc` skill and read that reference first. Every deterministic step runs through the `llmdoc` skill's `scripts/llmdoc-lang.sh` (below: `LANG_SH`, run from the project root).

Read flags from `$ARGUMENTS` / the user message: `[<lang|mirror-dir> ...] [--full] [--dry-run] [--retranslate-edited]`.

## Workflow

1. Resolve: `LANG_SH resolve`. No `mirror=` lines (no config, no recorded manifest) → `no_change`, with a hint on declaring mirrors in `.llmdoc.conf`. `config_errors=` → `failed`, naming the errors. Targets: the mirrors named in the arguments (by language or directory), else every `auto`/`manual` mirror; an `off` mirror only when named.
2. Plan per target from `LANG_SH status <mirror>`:
   - `missing`/`stale` → translate
   - `orphan` → delete the mirror file
   - `edited`/`stale-edited` → report and skip unless `--retranslate-edited` or the user confirms (name each file; the hand edit is lost; a real fact belongs in the primary through `llmdoc-update`)
   - `--full` → also retranslate `ok` files
   - `--dry-run` → print the plan and stop with `dry_run`
3. Confirm cost: more than about 20 files, or any `--full` run, needs the user's confirmation after showing counts and source bytes.
4. Translate with `llmdoc_translator` agents, batched by directory (about 10–15 files or 150 KB each), in parallel within the configured agent limits. Each agent gets the primary and mirror roots and languages, the file list, a glossary of term pairs sampled from existing mirror docs, and the instruction to follow the `references/languages.md` translation rules. Feed each finished batch's reported terms (including translated headings) into the glossary of later batches; after all batches, check every `§<heading>` reference against its target mirror doc's headings and send mismatches back with the correct heading. Copy non-markdown files verbatim. Delete orphan mirror files yourself.
5. Verify: `LANG_SH lint <mirror> <paths...>`. On `ERROR`, return the file to a translator once with the lint output; a file that still fails stays unrecorded and is reported. `WARN` does not block.
6. Record: `LANG_SH record <mirror> <paths...>` for every translated file that passed lint, every verbatim copy, and every deleted orphan. Never record a failed file; never hand-edit `state/mirror.md`. Re-run `status` and confirm everything recorded is now `ok`.
7. Report exactly one result state (`success`, `no_change`, `dry_run`, `incomplete`, `failed`; see `operating-protocol.md`), then per mirror: translated, copied, deleted, skipped with reason, lint warnings, and remaining non-`ok` count.

Invariants: the primary is read-only here; `state/` and `memory/` are never mirrored; the watermark is never read for staleness or moved; the mirror is written only by the translator agents, this workflow (copies, orphan deletion), and `llmdoc-lang.sh record` (manifest).
