---
name: llmdoc-prune
description: "Codex-native entry skill for converging tracked llmdoc docs: report duplicate, fragmented, or cheaply-reconstructable knowledge first, then apply the reduction on confirmation. Use this when you want the /llmdoc:prune workflow in Codex."
allowed-tools: Read, Glob, Grep, Bash, Write, Edit
---

# llmdoc-prune

This skill is the Codex-native equivalent of `/llmdoc:prune`.

Use it when tracked `llmdoc/` has accumulated weight: overlapping docs, fragments, content that fails the stable knowledge gate, or a startup pack pushing its byte budget. `llmdoc-update` already gates what it writes and cleans each doc it edits, so prune is for what a range-scoped update cannot see: overlap between docs no recent range touched, orphans, dead routing rows, and docs written before that discipline. Needing it after every few updates is a signal that update is writing too much.

Prune is **report-first**: the default run modifies nothing and ends in `dry_run`. Apply only with `--apply` in `$ARGUMENTS`, or after the user confirms a presented report in the same session. The removal criteria are the stable knowledge gate and scope exclusions in the `llmdoc` skill's `doc-structure.md`; result states are defined in its `operating-protocol.md`.

Read flags from `$ARGUMENTS` / the user message: `[--apply] [--scope <llmdoc path or category>]`.

## Report pass (always runs)

Scan tracked `llmdoc/` (honoring `--scope`) and report, each finding with actionable evidence:

1. **Duplicates and overlaps** — name the survivor and the merge direction.
2. **Fragments** — single-fact docs; name the merge target.
3. **Reconstructable content** — fails the stable knowledge gate; deletion is an improvement.
4. **Scope-exclusion violations** — developer-environment or local build/run content; deletions, never doc-gaps.
5. **Orphans** — unreachable from `llmdoc/index.md`, `startup.md`, and the `must/doc-routing.md` table; wire in or retire.
6. **Dead routing rows** — globs matching nothing, or rows whose docs no longer exist.
7. **Startup budget** — `index.md` + `startup.md` + `must/` UTF-8 size vs the 24 KiB default; heaviest contributors when over.
8. **Stale doc-gaps** — entries whose closure criteria are met or whose concern no longer applies.
9. **Translated mirrors** (only with a language setup (`.llmdoc.conf`, or mirror manifests `llmdoc-lang.sh resolve` discovers)) — per mirror from the `llmdoc` skill's `scripts/llmdoc-lang.sh status <mirror>`: hand-edited files (`edited`, `stale-edited`; a real fact belongs in the primary), `orphan` files, the `missing`/`stale` count, mirrors not generated, and each mirror's startup-pack size against the budget. Fixed by `llmdoc-translate`, never by prune.

With a language setup, `llmdoc/` means the primary root: findings 1–8 cover the primary only and cite primary paths; mirrors appear only under finding 9.

Boundaries: `.llmdoc-tmp/` is never counted (its GC belongs to update/init); `llmdoc/state/sync.md` is never a target; the team baseline is read-only, and `must/team-standards.md` / `reference/team-overrides.md` are never deletion candidates — a suspicious override row is reported for review/update to pursue, not touched here.

End with the proposed action list and `dry_run` (or `no_change` when there is nothing to prune).

## Apply pass (only with `--apply` or explicit confirmation)

1. Execute the confirmed action list only — no opportunistic extra edits.
2. Move hygiene is mandatory: every merge, rename, or deletion rewrites all references — `llmdoc/index.md`, `startup.md`, the routing table (rows and globs), and cross-doc links. A dangling reference is a failed prune.
3. Merge before deleting: a doc is removed only after its surviving claims live in the named target.
4. Reconcile `memory/doc-gaps.md`: close resolved entries; add no new gaps for content deleted under the knowledge gate or a scope exclusion.
5. Keep the cold-start pack within budget; report before/after byte size.
6. Never advance the watermark or touch `llmdoc/state/sync.md` — the next `llmdoc-update` fast-forwards the doc-only commit via its loop-breaker.
7. Never edit a translated mirror. After applying, name the mirrors now behind so the user can run `llmdoc-translate` (`auto` mirrors are also refreshed by the next `llmdoc-update`).

## Report

Exactly one result state: `dry_run`, `success`, `no_change`, or `failed`. Then the findings by category (report pass) or the actions taken with before/after startup-pack size (apply pass).
