---
description: "Converge tracked llmdoc docs: report duplicate, fragmented, or cheaply-reconstructable knowledge first, then apply the reduction on confirmation."
argument-hint: "[--apply] [--scope <llmdoc path or category>]"
---

# /llmdoc:prune

Use this command when tracked `llmdoc/` has accumulated weight: overlapping docs, fragments, content that fails the stable knowledge gate, or a startup pack pushing its budget. Prune reduces knowledge mass without losing load-bearing facts. `/llmdoc:update` already gates what it writes and cleans each doc it edits, so prune is for what a range-scoped update cannot see: overlap between docs no recent range touched, orphans, dead routing rows, and docs written before that discipline. Needing it after every few updates is a signal that update is writing too much.

Prune is **report-first**: the default run modifies nothing and ends in `dry_run`. Apply the reduction only with `--apply`, or after the user confirms a presented report in the same session.

Before executing, load the `llmdoc` skill. The stable knowledge gate and scope exclusions in its `doc-structure.md` are the removal criteria; the result states are defined in its `operating-protocol.md`.

## Report pass (always runs)

Scan tracked `llmdoc/` (honoring `--scope` when given) and report, each finding with the evidence that makes it actionable:

1. **Duplicates and overlaps**: two docs owning the same claim set, or a doc restating another's section. Name the survivor and the merge direction.
2. **Fragments**: single-fact or near-empty docs that cost a routing entry but not a read. Name the merge target.
3. **Reconstructable content**: sections or whole docs that fail the stable knowledge gate (restated function behavior, file inventories, transient implementation notes). Deleting these is an improvement, not a loss.
4. **Scope-exclusion violations**: developer-environment or local build/run content that survived earlier passes. These are deletions, never doc-gaps.
5. **Orphans**: docs unreachable from `llmdoc/index.md`, `startup.md`, and the `must/doc-routing.md` table. Either wire them in or retire them — name which.
6. **Dead routing rows**: Subsystem Routing globs that match nothing in the current repository, and rows whose docs no longer exist.
7. **Startup budget**: current UTF-8 size of `index.md` + `startup.md` + `must/` against the 24 KiB default; name the heaviest contributors when over.
8. **Stale doc-gaps**: `memory/doc-gaps.md` entries whose closure criteria are met or whose underlying concern no longer applies.
9. **Translated mirrors** (only with a language setup (`.llmdoc.conf`, or mirror manifests `llmdoc-lang.sh resolve` discovers)): per mirror, from the skill's `scripts/llmdoc-lang.sh status <mirror>` — hand-edited files (`edited`, `stale-edited`; a real fact in one belongs in the primary), `orphan` files, the count of `missing`/`stale` files, mirrors not generated at all, and each mirror's startup-pack size against the budget. Mirror findings are fixed by `/llmdoc:translate`, never by this command.

Report boundaries:

- `.llmdoc-tmp/` is never counted — its GC belongs to `/llmdoc:update` and `/llmdoc:init`.
- `llmdoc/state/sync.md` is machine-managed state: never a prune target, never a finding.
- With a language setup, `llmdoc/` means the primary root. Findings 1–8 are about the primary only and cite primary paths; translated mirrors appear only under finding 9.
- The team baseline (when declared) is read-only input. `must/team-standards.md` and `reference/team-overrides.md` are never deletion candidates; a suspicious override row is reported as a finding for `/llmdoc:review` / `/llmdoc:update` to pursue, not touched here.

End the report with the proposed action list and the result state `dry_run` (or `no_change` when there is nothing to prune).

## Apply pass (only with `--apply` or explicit confirmation)

1. Execute the confirmed action list only — no opportunistic extra edits.
2. Move hygiene is mandatory: every merge, rename, or deletion rewrites all references to the affected paths — `llmdoc/index.md`, `startup.md`, the `must/doc-routing.md` table (rows and globs), and cross-doc links. A dangling reference is a failed prune, not a cosmetic issue.
3. Preserve load-bearing facts by merging before deleting: a doc is removed only after its surviving claims live in the named target.
4. Reconcile `memory/doc-gaps.md`: close entries the prune resolved; do not add new gaps for content deleted under the knowledge gate or a scope exclusion.
5. Keep the cold-start pack within budget; report the before/after byte size.
6. Do not advance the watermark and do not touch `llmdoc/state/sync.md` — the resulting doc-only commit is fast-forwarded by the next `/llmdoc:update` via its loop-breaker.
7. Never edit a translated mirror. After applying, name the mirrors that are now behind so the user can run `/llmdoc:translate` (an `auto` mirror is also refreshed by the next `/llmdoc:update`).

## Report

Exactly one result state: `dry_run` (report only), `success` (confirmed actions applied, references rewritten, budget reported), `no_change` (nothing to prune), or `failed`. Then the findings by category (report pass) or the actions taken with before/after startup-pack size (apply pass).
