---
description: "Generate or refresh translated llmdoc mirrors from the primary doc root, translating only files whose source changed."
argument-hint: "[<lang|mirror-dir> ...] [--full] [--dry-run] [--retranslate-edited]"
---

# /llmdoc:translate

Use this command to generate a translated mirror for the first time, refresh a `manual` mirror, repair a mirror after a failed refresh, or retranslate everything with `--full`.

The contract, including configuration, translation rules, and manifest states, is the `llmdoc` skill's `references/languages.md`. Load the `llmdoc` skill and read that reference before executing. Every deterministic step runs through the skill's `scripts/llmdoc-lang.sh` (below: `LANG_SH`, invoked from the project root).

## Actions

1. Resolve the configuration.
   - Run `LANG_SH resolve`. With no `mirror=` lines (no `.llmdoc.conf` and no recorded mirror manifest), report `no_change` and explain how to declare mirrors in `.llmdoc.conf`; after the first recording, a mirror's manifest describes it even without the config. With `config_errors=`, report `failed` and name the errors; do not guess around a broken config.
   - Targets: the mirrors named in `$ARGUMENTS` (by language or directory). With no argument, every mirror whose sync is `auto` or `manual`. An `off` mirror is processed only when named explicitly.

2. Plan per target from `LANG_SH status <mirror>`.
   - `missing`, `stale` → translate.
   - `orphan` → delete the mirror file.
   - `edited`, `stale-edited` → report and skip. Retranslate them only with `--retranslate-edited` or after the user confirms; the hand edit is lost either way, so name each file. A hand edit that contains a real fact belongs in the primary through `/llmdoc:update`.
   - `--full` → also retranslate `ok` files (useful after a terminology decision). `edited` files still need the flag or confirmation.
   - `--dry-run` → print the plan per mirror (counts by state and the file lists) and stop with `dry_run`.

3. Confirm cost. When the plan translates more than about 20 files, or any `--full` run, show the counts and total source bytes, and wait for the user's confirmation before dispatching.

4. Translate with `translator` agents.
   - Batch the files by directory, about 10–15 files or 150 KB of source per agent, and run batches in parallel within the session's agent limits.
   - Each agent receives: primary root and language, mirror root and language, the file list, and an instruction to load the `llmdoc` skill and follow `references/languages.md` translation rules. Pass a short glossary when the mirror already uses established translations for recurring domain terms: sample a few existing mirror docs and give the agent their term pairs, so new files match the existing ones.
   - Feed each finished batch's reported **Terms** (including translated headings) into the glossary of batches not yet dispatched. After all batches, check that every `§<heading>` reference in the translated files matches a heading in its target mirror doc, and send mismatches back to a `translator` with the correct heading.
   - Non-markdown files are copied verbatim (`cp`), not sent to an agent.
   - Delete orphan mirror files yourself (`rm` of the listed mirror paths only).

5. Verify.
   - Run `LANG_SH lint <mirror> <translated paths...>`. On `ERROR`, send the file back to a `translator` once with the lint output; a file that still fails is left unrecorded and reported. `WARN` lines are reported but do not block recording.

6. Record.
   - Run `LANG_SH record <mirror> <paths...>` with every translated file that passed lint, every verbatim copy, and every deleted orphan. Never record a file that failed lint. Never hand-edit `state/mirror.md`.
   - Re-run `LANG_SH status <mirror>` and confirm that everything recorded is now `ok`.

7. Report exactly one result state (see the skill's `operating-protocol.md`):
   - `success`: every planned file was translated, recorded, and is `ok`.
   - `no_change`: nothing was stale.
   - `dry_run`: plan only.
   - `incomplete`: some files failed lint, were skipped as hand-edited, or were not confirmed.
   - `failed`: config errors or no git.

   Then list, per mirror: files translated, copied, deleted, skipped (with reason), lint warnings, and the remaining non-`ok` count.

## Invariants

- The primary is read-only for this command. A mirror is never a source for another mirror.
- `state/` and `memory/` are never mirrored. The watermark (`<primary>/state/sync.md`) is never read for staleness and never moved.
- The mirror is written only by `translator` (docs), this workflow (verbatim copies and orphan deletion), and `llmdoc-lang.sh record` (manifest).
- The commit that results is doc-only; the next `/llmdoc:update` fast-forwards the watermark over it.
