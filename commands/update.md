---
description: "Keep tracked llmdoc docs current with the repository using commit-based change detection and the lightest sufficient update mode."
argument-hint: "[summary] [--range A..B ...] [--commits SHA,SHA ...] [--since REF] [--from SHA] [--working-tree-only] [--include-default] [--no-translate]"
---

# /llmdoc:update

Use this command after a task when the tracked project knowledge, workflow guidance, or doc structure should be updated.

The goal is not to archive everything the task discovered. The goal is to keep tracked `llmdoc/` docs consistent with the current repository while staying smaller than the source code or adding architectural explanation the source cannot provide by itself.

Change detection is **commit-based**: it is anchored on a durable watermark (`llmdoc/state/sync.md`) recording the last source commit already reflected in `llmdoc/`, not on the working tree or the date. Uncommitted changes are an additional input; they never move the watermark.

Before executing the workflow, load the `llmdoc` skill.

Why:

- the skill defines what belongs in `must/`, stable docs, and memory
- the skill explains update modes, memory handling, and process-signal triage
- this command should focus on orchestration, not re-explain the whole system

Invariants, design rationale, and verified git semantics: `llmdoc/architecture/update-orchestration.md`.

Languages: with a language setup (`.llmdoc.conf`, or mirror manifests `llmdoc-lang.sh resolve` discovers), `llmdoc/` below means the **primary** doc root it declares, even when the session reads a translated mirror. Every read used to decide or write a doc edit uses the primary version; every write goes to the primary, in the primary language. Translated mirrors are refreshed only in step 9. Contract: the `llmdoc` skill's `references/languages.md`.

## Sync State

`llmdoc/state/sync.md` is a tracked, machine-managed markdown file holding one load-bearing field, `watermark-commit` (the full commit SHA, whatever hash the repo uses — SHA-1 or SHA-256). It is not project knowledge: never index it, never add it to `startup.md`/`must/`, never count it as active memory. Read the watermark with a single anchored line:

```sh
W=$(awk -F': ' '/^- watermark-commit:/{print $2}' llmdoc/state/sync.md 2>/dev/null | tr -d '[:space:]')
```

`recorder` is the only writer of `sync.md`, and only advances it as the terminal step of a successful update (see Watermark Advance).

## Change Detection (commit range)

Run all git plumbing without `set -e` (capture each exit code) so a `128` degrades instead of aborting. The resolution ladder order is an invariant — never reorder:

```sh
# 1. Capability probe (gates the whole ladder — steps 2-5 assume a git work tree)
[ "$(git rev-parse --is-inside-work-tree 2>/dev/null)" = true ] || {
  echo "non-git: watermark inactive"   # STOP HERE: use legacy working-tree + staged + summary detection;
  return 0 2>/dev/null || exit 0        # do NOT run steps 2-5, do NOT read or advance the watermark
}
SHALLOW=$(git rev-parse --is-shallow-repository)
H=$(git rev-parse HEAD)                                  # capture once

# 2. Read watermark
W=$(awk -F': ' '/^- watermark-commit:/{print $2}' llmdoc/state/sync.md 2>/dev/null | tr -d '[:space:]')

# 3-4. Resolve RANGE_BASE with EXPLICIT branching. Existence gates reachability: never run merge-base
#      on an empty/missing $W — it would fatal-128, not skip. Each branch is terminal.
if [ -z "$W" ]; then
  echo "watermark empty/missing → first-run: base=HEAD (no backfill unless --from/--since), force ≥ analysis, seed at HEAD on success"
  RANGE_BASE=$H
elif ! git rev-parse --verify --quiet "$W^{commit}" >/dev/null; then
  echo "watermark object missing (GC'd / below shallow boundary) → first-run baseline=HEAD, warn, do NOT advance"
  # if $SHALLOW = true, suggest: git fetch --unshallow. (rev-parse --verify --quiet exits 1 cleanly; cat-file -e "$W^{commit}" would fatal 128 on the peel.)
  RANGE_BASE=$H
elif git merge-base --is-ancestor "$W" "$H"; then
  RANGE_BASE=$W                                          # watermark valid
elif git merge-base --is-ancestor "$H" "$W"; then
  echo "HEAD BEHIND watermark → REFUSE (reverse W..HEAD would list future files as deletions and strip docs); working-tree input only, do NOT advance"
  RANGE_BASE=$H
else
  RANGE_BASE=$(git merge-base "$W" "$H")                 # true divergence (rebase/squash-merge); force ≥ analysis
fi

# 5. Net change set (rename-aware, NUL-safe). In -z mode a rename/copy record is STATUS\0OLD\0NEW\0
#    (3 fields; STATUS is R<score>/C<score>); a normal record is STATUS\0PATH\0.
git diff --name-status -M -C -z "$RANGE_BASE" "$H"
```

Batch flags (if any of `--range/--commits/--since/--from` is given, the default `RANGE_BASE..HEAD` is NOT added unless `--include-default`). Each batch resolves to a set of changed **paths**: parse the `--name-status -z` records — drop the status column; in `-z` mode a record is `STATUS\0PATH\0`, but a rename/copy record (status `R<score>`/`C<score>`) is `STATUS\0OLD\0NEW\0`, so read TWO path tokens when the status starts with `R` or `C` (take both) and one otherwise, or the parser desyncs. Union all batch path-sets with the working-tree set, deduplicated (do not `sort -u` raw NUL/status records):

- `--range A..B` (repeatable): `git diff --name-status -M -C -z A B`.
- `--commits SHA,…`: per commit `git diff --name-status -M -C -z <sha>^ <sha>`; **reject merge commits** (parent count > 1 → tell the user to pass `A..B`); **root commit** diffs against the empty tree `git hash-object -t tree /dev/null` (`4b825dc642cb6eb9a060e54bf8d69288fbee4904`).
- `--since REF|date`: for a ref, `<ref>..HEAD`; for a date, resolve a boundary commit `B=$(git rev-list -1 --before=<date> HEAD)` and diff `B..HEAD` with the same `git diff --name-status -M -C -z` as every other branch. If `B` is empty (no commit predates `<date>`, so the whole history is in range), diff against the empty tree `git hash-object -t tree /dev/null` instead of `B..HEAD` (which would be `..HEAD` and fatal). Do NOT `git log --name-only`, which yields a statusless, blank-line-polluted shape that will not union cleanly.
- `--from SHA`: one-off start override for this run only; does not touch `sync.md`.
- `--working-tree-only`: skip the committed range entirely; document only uncommitted changes; never advance the watermark.

Always fold in, as an ADDITIONAL input tagged `worktree` (never advances the watermark): `git diff --name-only HEAD` (every tracked path whose on-disk content differs from HEAD — staged and unstaged) ∪ `git ls-files --others --exclude-standard` (untracked). `git diff --name-only HEAD` already covers staged changes, so a separate `--cached` diff is redundant.

Empty range (already synced) — applies ONLY when the watermark was VALID (the `RANGE_BASE=$W` branch) and `W == HEAD`: if there are also no working-tree changes and no batch flags, report `already up to date through <Hshort>` and exit without touching docs, the index, or the watermark. The degraded branches that force `RANGE_BASE=HEAD` (empty/missing watermark → first-run seed; HEAD-behind → refuse) also produce an empty range but are NOT "already synced" — each is handled by its own branch outcome above, not by this terminal.

Doc-commit loop-breaker: exclude every doc root from the "is there source work?" test. If `git diff --name-only "$RANGE_BASE".."$H" -- ':(exclude)llmdoc/**'` is empty (range non-empty but doc-only), fast-forward the watermark to HEAD with zero doc work. With a language setup (`.llmdoc.conf`, or mirror manifests `llmdoc-lang.sh resolve` discovers), use the exclusion list from the `llmdoc` skill's `scripts/llmdoc-lang.sh pathspecs` instead of the single `llmdoc/**` pathspec: it covers the primary, every translated mirror, and `.llmdoc.conf`, so a translation commit never counts as source work. Always exclude the sync file and `.llmdoc-tmp/` from every diff so a run never self-triggers.

Content selection: `recorder` reads committed-batch file content at the BATCH TIP (`git show <tip>:<path>`), never from HEAD/disk, except for the uncommitted working-tree set (read from disk, which wins for any currently-dirty path).

## Mode Selection

Choose the lightest mode that can keep the docs correct. The trigger is range size × authorship × risk (not context freshness).

- `fast`: small range (≤ ~3 commits), self-authored, impacted docs nameable. `--working-tree-only` defaults here. Skip mandatory investigation; update stable docs from the task summary, diff, targeted checks, and any still-valid scratch reports.
- `analysis`: ~4–15 commits, OR any non-self-authored commit, OR multiple clusters, OR a recovered/derived/first-run baseline. Use one focused `investigator` pass with `sink=file`, then `recorder`.
- `full`: > ~15 commits, multi-batch backfill, history-rewrite recovery, disputed facts, or failure-heavy tasks. Use investigator and recorder as separate roles.

Hard floors (always force ≥ `analysis`): a merge-base-recovered baseline, a derived/first-run baseline, or any non-self-authored commit. Backfill blast-radius cap: a first-run/`--since` range beyond ~20 commits or ~50 files forces `full` and explicit user confirmation. Thresholds are tunable defaults; report the chosen mode and the signals that triggered it.

Self-authored test: a commit is self-authored when its author email (`git log -1 --format=%ae <sha>`) equals the current `git config user.email`. If the identity cannot be determined (e.g., a subagent with no git identity, or `user.email` unset), treat commits as non-self-authored — the conservative side that forces ≥ `analysis`.

## `.llmdoc-tmp/`

`.llmdoc-tmp/` is a local temporary context cache, not stable project memory.

- Investigator reports may be retained across sessions under `.llmdoc-tmp/investigations/`.
- They are ignored by git, not indexed by `llmdoc/index.md`, and may be deleted at any time.
- Reuse them only after checking their recorded git revision, resolved range, scope, and unresolved gaps against the current repository.
- Promote only durable conclusions into tracked `llmdoc/` docs.
- Cleanup is active, not just permitted: this command garbage-collects consumed reports as part of a successful watermark advance (see the terminal step).

## Actions

1. Rebuild task context.
   - Read `llmdoc/index.md`, `llmdoc/startup.md`, and the MUST docs it lists.
   - Proactively read relevant `llmdoc/guides/` and the open entries in `llmdoc/memory/doc-gaps.md` before planning edits.
   - Note any explicit change summary from `$ARGUMENTS`.

2. Resolve sync state and compute the change set.
   - Run the resolution ladder above; parse batch flags; union batch impact sets with the working-tree set; apply the loop-breaker.
   - Handle degraded cases (non-git, shallow-below-boundary, first-run, orphaned, diverged, HEAD-behind) per the ladder; never fabricate a watermark advance on a degraded run.

3. Select the update mode from range size × authorship × risk. Honor the hard floors and the backfill cap.

4. Investigate only when the selected mode needs it.
   - Seed the investigator with the resolved net-diff path list. Persist one scratch report under `.llmdoc-tmp/investigations/` recording the resolved `RANGE_BASE..H` range.
   - Prefer targeted questions over broad repo scans.

5. Triage process signals before updating stable docs.
   - Collect the signals while they are fresh: worker `Process Signals` handoffs, doc defects reported by `/llmdoc:review`, failed commands or tests, user corrections, rework, and doc claims contradicted by evidence.
   - Route every signal to exactly one exit:
     - **fix now**: the signal traces to a stable-doc defect (wrong claim, missing routing, ambiguous contract) that is verifiable against the current repository — fold the fix into step 6.
     - **doc-gap**: real but not fixable in this run — add an actionable entry with closure criteria to `llmdoc/memory/doc-gaps.md`.
     - **discard**: not attributable to a verifiable doc defect — treat as noise. A signal asking for developer-environment or local build/run documentation is discarded here, never promoted to a doc-gap: it is a scope exclusion (skill `doc-structure.md`), so there is no gap to close.
   - Never write narrative memory files. Unverifiable process narratives do not belong anywhere under `llmdoc/`.
   - Routine `fast` updates with no signals skip this step.

6. Update stable llmdoc with `recorder`.
   - Resolve the candidate impacted-doc set deterministically first: for each row of the Subsystem Routing table in `must/doc-routing.md`, the row is impacted when `git diff --name-only "$RANGE_BASE" "$H" -- ":(glob)<glob>"` is non-empty for any of its globs (union the working-tree path set the same way). Then refine by judgment: drop false positives, add docs the globs missed — and backfill the missing or wrong globs in the same run so the next run's candidate set is right. A routing file without globs yet — including a legacy free-form routing doc with no Code paths column at all — is migrated lazily but ACTIVELY: create the Subsystem Routing table (template in the skill's `templates.md`) at the top of `must/doc-routing.md` if it does not exist, then add rows with globs for the subsystems this range touches. Skipping the backfill because the table structure is missing defeats the migration; touching a subsystem is what creates its row. Never bulk-migrate untouched subsystems.
   - A path hit creates a review obligation, not a rewrite obligation: verify each impacted doc against the batch-tip state, and when its claims still hold, record it as **verified unchanged** — no prose edit. Never invent prose changes to justify the run; a successful run whose impacted docs all verify unchanged still advances the watermark.
   - Before the first edit, record the tracked doc size: `find llmdoc -name '*.md' -not -path 'llmdoc/state/*' -exec cat {} + | wc -c` (use the primary root).
   - Update only the impacted docs, against the batch-tip state, under the Write discipline in the skill's `doc-structure.md`. No write is the default outcome:
     - Gate each candidate claim separately with the stable knowledge gate. Drop the ones that fail; do not record them as doc-gaps. Investigator promotion candidates are candidates, not a to-do list.
     - Find the owner first: search the tracked docs for the subject of the claim, and rewrite the owning sentences in place to state the new current state. Never append a section, a dated or "now / previously" note, or a second statement of the same fact.
     - Create a new stable doc (including `guides/` and architecture docs) only when the range introduces a concept or workflow that passes the gate and that no existing doc owns. A single fact goes into its nearest owner.
     - Clean each doc you edit: delete content in it that fails the gate, that the range made obsolete, or that repeats another doc's claim (link to the owner instead). Do not open docs that verified unchanged for this.
   - Remove or correct stable-doc claims that no longer match the current code.
   - Delete tracked docs that fall under a scope exclusion (skill `doc-structure.md`) when the range touches them; do not refresh their machine-local values.
   - Split a doc only when it holds more than one concept or workflow. A split moves text; it adds none.
   - Reconcile `llmdoc/memory/doc-gaps.md`: close resolved gaps, mark stale gaps, add only actionable new gaps with closure criteria.
   - Keep the cold-start pack (`index.md` + `startup.md` + `must/`) under 24 KiB by default. In a monolith, preserve a small L0 root router and route leaf docs through subsystem indexes.

7. Synchronize `llmdoc/index.md`.
   - Ensure new and changed docs are discoverable.
   - Do not grow the root index into a monolith-wide leaf inventory; point it at subsystem indexes when direct enumeration would violate the startup budget.
   - Do not index `.llmdoc-tmp/`, and do not index `llmdoc/state/sync.md` as knowledge.
   - Measure the tracked doc size again with the step 6 command. If the run grew the docs, list each added claim with what makes it expensive to reconstruct, and remove any addition you cannot justify that way before continuing.

8. Advance the watermark (recorder-owned terminal step).
   - Safe-to-advance gate — ALL must hold: the update completed successfully and consumed a committed range; HEAD is attached (`git symbolic-ref -q HEAD` succeeds); and no git operation is in progress. Test the last one by whether the resolved path EXISTS on disk (`git rev-parse --git-path` always prints a path and exits 0 regardless of existence, so check with `[ -f ]`/`[ -d ]`): none of `[ -f "$(git rev-parse --git-path MERGE_HEAD)" ]`, `CHERRY_PICK_HEAD`, `REVERT_HEAD`, `[ -d "$(git rev-parse --git-path rebase-merge)" ]`, `rebase-apply` may exist.
   - If the gate holds, advance `watermark-commit` to the captured `H` (default) or the highest unbroken-prefix tip (partial/batch). Rewrite ONLY these fields, keeping the exact `- watermark-commit: ` line prefix (the reader anchors on it — do not reformat it):
     - `watermark-commit`: the new full commit SHA
     - `watermark-subject`: `git log -1 --format=%s <new-sha>`
     - `updated-at`: ISO-8601 UTC, e.g. `date -u +%Y-%m-%dT%H:%M:%SZ`
     - `updated-by`: `/llmdoc:update`
   - NEVER advance on a `--working-tree-only` run, a failed/partial run, a HEAD-behind-watermark run, or when the safe-to-advance gate fails.
   - After a successful advance, garbage-collect `.llmdoc-tmp/investigations/`: delete every scratch report whose recorded `Range:` tip is an ancestor of the new watermark (`git merge-base --is-ancestor <tip> <new-watermark>`) — its evidence has been consumed. Also delete reports whose recorded revision no longer exists in the repository. Skip GC entirely on runs that did not advance. Git never tracked these files, so deletion is final and safe.

9. Refresh translated mirrors (only when `llmdoc-lang.sh resolve` lists mirrors).
   - Runs after step 8 whether or not the watermark moved, because mirror staleness is a content fact, not a commit fact. Skip it with `--no-translate`, or when this run changed no primary doc and no `auto` mirror is behind.
   - For each mirror whose sync is `auto`, run the `/llmdoc:translate` workflow (`commands/translate.md`) on that mirror, without its dry-run stop: translate `missing`/`stale`, delete orphans, lint, record. Report hand-edited files (`edited`, `stale-edited`) and do not overwrite them.
   - When more than about 20 files need translation, ask before dispatching, or leave the mirror for an explicit `/llmdoc:translate` and say so.
   - `manual` and `off` mirrors are not touched. Name `manual` mirrors that are now behind, so the user can run `/llmdoc:translate`.
   - A failed or partial refresh never rolls back the primary update or the watermark. It caps the result state at `incomplete`; the next refresh recomputes staleness from hashes and picks up the remainder.

10. Report exactly one result state (see the skill's `operating-protocol.md`): `success` (a committed range was consumed — docs changed, verified unchanged, or both — and the watermark advanced, and any `auto` mirror refresh completed), `no_change` (already up to date; nothing consumed), `incomplete` (degraded or partial run that must not advance, or an `auto` mirror refresh that did not complete), or `failed`. Then report the mode used, resolved range(s)/batches and commit count, old → new watermark (or why it did not move), the docs verified unchanged, any scratch report path, the signal triage outcome (fixed / doc-gap / discarded), the tmp-GC outcome (reports deleted or GC skipped), the stable docs that changed, the tracked doc byte delta (before → after) with the justification for each net addition and the content removed from edited docs, and the mirror outcome per mirror (translated / deleted / skipped hand edits / still behind, or "no mirrors").
