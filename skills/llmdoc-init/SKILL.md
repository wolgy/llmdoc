---
name: llmdoc-init
description: "Codex-native entry skill for bootstrapping llmdoc. Use this when you want the /llmdoc:init workflow in Codex."
allowed-tools: Read, Glob, Grep, Bash, Write, Edit, WebSearch, WebFetch
---

# llmdoc-init

This skill is the Codex-native equivalent of `/llmdoc:init`.

Use it when:

- the repository does not have `llmdoc/` yet
- the existing `llmdoc/` tree is incomplete or stale
- you want a command-like Codex entrypoint for bootstrapping docs

Before broad exploration, follow the `llmdoc` operating model:

- prefer docs first, code and config second
- align with the user before non-trivial edits
- keep temporary investigation artifacts under `.llmdoc-tmp/`

Then execute this workflow:

1. Confirm the edition (standalone vs team) before touching anything.
   - Ask the user whether this project is governed by a shared team baseline repository (a repo of team-wide conventions, e.g. `hmbird-llmdoc`) — the team edition — or stands alone.
   - Team edition → STOP this skill without making changes and run the `llmdoc-team-init` workflow instead; it layers the team wiring on top of this base contract.
   - Skip this question when the current run was entered FROM `llmdoc-team-init` (its init/retrofit step re-enters this workflow); the answer is already decided, and asking again would loop.
   - Then confirm the doc languages (skip when a language setup (`.llmdoc.conf`, or mirror manifests `llmdoc-lang.sh resolve` discovers) already exists, and honor it; skip also when entered from `llmdoc-team-init`, which asks this itself). Ask two things: the **primary language** the docs are written in (default: the language the user writes in; for an existing tree, the language it is already written in), and whether to publish **translated mirrors** — which languages, the directory for each (default `llmdoc-<lang>`), and sync `auto` (refreshed by every `llmdoc-update`) or `manual` (only by `llmdoc-translate`). When the user wants mirrors or names a primary language, write `.llmdoc.conf` at the project root (template in the `llmdoc` skill's `templates.md`; contract in its `languages.md`). Otherwise leave it absent: a single `llmdoc/` root is the default.

2. Inspect the project root.
   - Read top-level manifests and README files.
   - Avoid dependency and build directories.

3. Create or repair the llmdoc skeleton.
   - Ensure these paths exist:
     - `llmdoc/startup.md`
     - `llmdoc/must/`
     - `llmdoc/overview/`
     - `llmdoc/architecture/`
     - `llmdoc/guides/`
     - `llmdoc/reference/`
     - `llmdoc/memory/doc-gaps.md`
     - `llmdoc/state/sync.md`
     - `.llmdoc-tmp/investigations/`
   - Seed the commit watermark in `llmdoc/state/sync.md` (template in `skills/llmdoc/references/templates.md`): set `watermark-commit` to `$(git rev-parse HEAD)`, so the first `llmdoc-update` has a valid anchor. Skip this in a non-git project. `llmdoc/state/sync.md` is machine-managed state, not knowledge: never index it or add it to `startup.md`/`must/`.
   - When re-bootstrapping an existing tree, delete scratch reports under `.llmdoc-tmp/investigations/` that are stale by their own metadata (recorded revision missing, or reuse conditions no longer met).
4. Run investigation.
   - Prefer multiple focused investigators over one broad pass.
   - On most non-trivial repositories, start with 3-5 focused slices.
   - Split by theme, not by random directories.
   - Do not slice a developer-environment or local build/run theme, and do not derive setup steps, command lines, or launch parameters — a scope exclusion (see the `llmdoc` skill's `doc-structure.md`). Reading build and config files for the module graph, dependency direction, and the authoritative configuration source stays in scope.
   - Run at least one follow-up pass for gaps, conflicts, and cross-cutting relationships.
   - Treat investigation output as scratch material, not stable project memory.

5. Generate the initial stable docs.
   - With a language setup, every doc below is written to the primary root it declares, in the primary language. Never write a mirror here; mirrors come from step 8.
   - Create `llmdoc/index.md` as the global doc map.
   - Create `llmdoc/startup.md`.
   - Create a small set of MUST docs.
   - Include `must/doc-routing.md`, the map from subsystems to their `guides/` and other docs; `llmdoc-review` routes its compliance pass through it. Its Subsystem Routing table (template in the `llmdoc` skill's `templates.md`) must carry repo-root-relative code-path globs per row — `llmdoc-update` computes candidate impacted docs from these globs, so a row without globs is an incomplete row.
   - Make the startup pack cold-start-only and keep `index.md` + `startup.md` + `must/` under 24 KiB by default.
   - In a monolith, use the root index as an L0 router and add subsystem indexes instead of listing every leaf document.
   - Create `llmdoc/overview/project-overview.md`.
   - Create focused architecture and reference docs from the strongest investigation slices first.
   - Do not create a project-setup / getting-started / how-to-run-locally guide, under that or any other name. Machine-local environment and launch configuration is a scope exclusion, not a gap to record.
   - Create `guides/` docs for the repeatable in-scope workflows the investigation surfaced (one workflow per document). Only machine-local setup/build/run content is excluded, not the `guides/` category.

6. Synchronize `llmdoc/index.md`.
   - Index stable docs directly only when the repository is small; otherwise index subsystem routers that lead to leaf documents.
   - Keep `memory/doc-gaps.md` as the only file under `llmdoc/memory/`; store no narrative process memory.
   - Do not treat `.llmdoc-tmp/` as part of llmdoc.

7. Run the retrieval acceptance check (the context floor) before declaring success.
   - Build a scratch owner matrix over the major subsystems the investigation surfaced: each is `documented`, `intentionally reconstructable` (cheap to re-derive, per the stable knowledge gate), or `gap`.
   - For each `documented` subsystem: 2-3 natural-language term searches (`grep -ri` over `llmdoc/`) must surface the owning doc among the first hits, and reverse lookup through the `must/doc-routing.md` globs must reach the owning doc from one entry-point file and one leaf file of that subsystem.
   - A routing glob must not claim unrelated sibling subsystems.
   - Fix cheap failures in place; record the rest in `memory/doc-gaps.md` with closure criteria. The owner matrix is scratch under `.llmdoc-tmp/`, never a tracked doc.
   - Any subsystem left at `gap` without a doc-gaps entry, or any `documented` subsystem that fails both retrieval checks, caps the run's result state at `incomplete`.

8. Generate translated mirrors (only when `llmdoc-lang.sh resolve` lists mirrors): after acceptance passes on the primary, run the `llmdoc-translate` workflow for every `auto` mirror, including its cost confirmation; offer it for `manual` mirrors. A mirror that could not be fully generated caps the result state at `incomplete` (name it and the remaining file count).

9. Report exactly one result state (see the `llmdoc` skill's `operating-protocol.md`): `success`, `incomplete` (a required output is missing or acceptance failed — name what is missing), or `failed`. Then summarize what was created, where the startup docs live, and, with `.llmdoc.conf`, the primary language and each mirror's status. Remind mirror readers to set `LLMDOC_LANG` in their personal settings (`languages.md`).

If the repository already contains `llmdoc/`, read `llmdoc/index.md`, `llmdoc/startup.md`, and the listed MUST docs once on cold start before making broader changes. After context compaction, resume from `LLMDOC_STATE` instead of replaying that package.
