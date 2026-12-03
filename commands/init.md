---
description: "Initialize or re-bootstrap llmdoc using the minimal init workflow."
---

# /llmdoc:init

Use this command to initialize `llmdoc/` for a project, or to re-bootstrap an incomplete llmdoc tree.

Before executing the workflow, load the `llmdoc` skill.

Why:

- the skill defines the docs-first operating model
- the skill explains the recommended llmdoc structure and templates
- this command should focus on orchestration, not duplicate the full methodology

## Actions

1. Confirm the edition (standalone vs team) before touching anything.
   - Ask the user whether this project is governed by a shared team baseline repository (a repo of team-wide conventions, e.g. `hmbird-llmdoc`) — the team edition — or stands alone.
   - Team edition → STOP this command without making changes and run the `/llmdoc:team-init` workflow (`commands/team-init.md`) instead; it layers the team wiring on top of this base contract.
   - Skip this question when the current run was entered FROM `/llmdoc:team-init` (its init/retrofit step re-enters this workflow); the answer is already decided, and asking again would loop.
   - Then confirm the doc languages (skip when a language setup (`.llmdoc.conf`, or mirror manifests `llmdoc-lang.sh resolve` discovers) already exists, and honor it; skip also when entered from `/llmdoc:team-init`, which asks this itself). Ask two things: the **primary language** the docs are written in (default: the language the user writes in; for an existing tree, the language it is already written in), and whether to publish **translated mirrors** — which languages, the directory for each (default `llmdoc-<lang>`), and sync `auto` (refreshed by every `/llmdoc:update`) or `manual` (only by `/llmdoc:translate`). When the user wants mirrors or names a primary language, write `.llmdoc.conf` at the project root (template in `templates.md`; contract in the skill's `languages.md`). Otherwise leave it absent: a single `llmdoc/` root is the default.

2. Inspect the project root.
   - Read top-level manifests and README files.
   - Avoid dependency and build directories.

3. Create or repair the llmdoc skeleton.
   - Ensure these directories exist:
     - `llmdoc/startup.md`
     - `llmdoc/must/`
     - `llmdoc/overview/`
     - `llmdoc/architecture/`
     - `llmdoc/guides/`
     - `llmdoc/reference/`
     - `llmdoc/memory/doc-gaps.md`
     - `llmdoc/state/sync.md`
     - `.llmdoc-tmp/investigations/`
   - Seed the commit watermark in `llmdoc/state/sync.md` (template in `skills/llmdoc/references/templates.md`): set `watermark-commit` to `$(git rev-parse HEAD)`, so the first `/llmdoc:update` has a valid anchor. Skip this in a non-git project. `llmdoc/state/sync.md` is machine-managed state, not knowledge: never index it or add it to `startup.md`/`must/`.
   - When re-bootstrapping an existing tree, delete scratch reports under `.llmdoc-tmp/investigations/` that are stale by their own metadata (recorded revision missing from the repository, or reuse conditions no longer met). Git never tracked them; deletion is final and safe.
4. Run investigation.
   - Use `investigator` for evidence gathering.
   - Default to multiple focused investigators instead of one broad investigator pass.
   - On most non-trivial repositories, start with 3-5 parallel investigators.
   - Bias toward coverage, not just speed. `init` should leave a reusable retrieval map, not only enough facts to draft a first document set.
   - Split by theme, not by random directories. Good slices include repo shape and entrypoints, runtime architecture, feature areas, tests and quality signals, and delivery or ops surfaces when present.
   - Explicitly cover the major repo surfaces that exist. At minimum, consider public interface docs, command contracts, agent prompts, runtime or tool configuration, quality signals, and integration surfaces.
   - Do not slice a developer-environment or local build/run theme, and do not spend investigation budget deriving setup steps, command lines, or launch parameters — see Scope exclusions in the skill's `doc-structure.md`. Reading build and config files for the module graph, dependency direction, and the authoritative configuration source stays in scope.
   - Prefer `depth=deep` for the core investigation slices. Use `depth=quick` only for clearly secondary slices.
   - Persist reports under `.llmdoc-tmp/investigations/`.
   - Do not wait for the repository to be "large enough" before splitting. Split whenever doing so will produce better coverage or clearer retrieval maps.
   - After the first wave, run at least one follow-up investigation pass to resolve gaps, conflicts, and cross-cutting relationships discovered by the initial investigators.
   - Before handing off to `recorder`, consolidate what was covered, what was intentionally skipped, and what remains uncertain. Missing evidence should become an explicit gap, not a silent omission.
   - Treat these reports as scratch artifacts for bootstrapping, not stable project memory.

5. Generate the initial stable docs with `recorder`.
   - With a language setup, every doc below is written to the primary root it declares, in the primary language. Never write a mirror here; mirrors come from step 8.
   - `recorder` should directly read the relevant raw investigation reports under `.llmdoc-tmp/investigations/` before writing stable docs. Do not rely only on second-hand summaries from the coordinating assistant.
   - Synthesize across all investigation reports, not just the first one that looks complete.
   - Treat uncovered major areas as documentation gaps to record, not as proof that those areas do not matter.
   - Create `llmdoc/index.md` as the global documentation map.
   - Create `llmdoc/startup.md`.
   - Create a small set of MUST docs for recurring startup context.
   - Include `must/doc-routing.md`, the map from subsystems to their `guides/` and other docs: the startup template lists it and `/llmdoc:review` routes its compliance pass through it. Its Subsystem Routing table (template in `templates.md`) must carry repo-root-relative code-path globs per row — `/llmdoc:update` computes candidate impacted docs from these globs, so a row without globs is an incomplete row.
   - Treat the startup pack as a cold-start-only package; context compaction must resume from preserved task state instead of replaying it.
   - Keep `index.md` + `startup.md` + `must/` under 24 KiB by default. For a monolith, make the root index an L0 router and add subsystem indexes rather than listing every leaf document.
   - Ensure `llmdoc/index.md` does not duplicate the ordered startup list in `llmdoc/startup.md`.
   - Ensure `llmdoc/startup.md` does not duplicate the global category catalog from `llmdoc/index.md`.
   - Create `llmdoc/overview/project-overview.md`.
   - Do not create a project-setup / getting-started / how-to-run-locally guide, under that or any other name. Machine-local environment and launch configuration is a scope exclusion, not a gap to record.
   - Guides remain a first-class output. Create `guides/` docs (one workflow per document, see `doc-structure.md`) for the repeatable in-scope workflows the investigation surfaced. The exclusion above removes only machine-local setup/build/run content — it does not remove the `guides/` category. An init run that leaves `guides/` empty when the investigation surfaced repeatable workflows is incomplete.
   - In the first stable pass, prioritize 2-3 core architecture or reference docs that capture the system's deepest invariants, flows, and contracts. Do not spread the first pass across many shallow documents.
   - Create focused architecture and reference docs based on the investigation reports, then expand into additional smaller docs only after the core docs are deep enough to stand on their own.
   - Treat document length as a quality tradeoff, not a hard limit. If a core doc needs more space to preserve causal flow, invariants, and terminology, keep it cohesive before splitting.

6. Synchronize `llmdoc/index.md`.
   - In a small repository, index stable docs directly. In a monolith, index subsystem routers and let those indexes route to leaf documents.
   - Keep `memory/doc-gaps.md` as the only file under `llmdoc/memory/`; store no narrative process memory.
   - Do not treat `.llmdoc-tmp/` as part of llmdoc.

7. Run the retrieval acceptance check (the context floor) before declaring success.
   - Build a scratch owner matrix over the major subsystems the investigation surfaced: each subsystem is `documented` (an owning doc exists), `intentionally reconstructable` (deliberately undocumented — cheap to re-derive, per the stable knowledge gate), or `gap`.
   - For each `documented` subsystem, verify retrieval actually lands: 2-3 natural-language term searches (`grep -ri` over `llmdoc/`) must surface the owning doc among the first hits, and reverse lookup through the `must/doc-routing.md` globs must reach the owning doc from one entry-point file and one leaf file of that subsystem.
   - A routing glob must not claim unrelated sibling subsystems; narrow it instead of letting one row own everything.
   - Fix cheap failures in place (add an index entry or routing row, adjust a glob, sharpen a title); record the rest in `memory/doc-gaps.md` with closure criteria.
   - The owner matrix is scratch under `.llmdoc-tmp/`, never a tracked doc.
   - Any subsystem left at `gap` without a doc-gaps entry, or any `documented` subsystem that fails both retrieval checks, caps the run's result state at `incomplete`.

8. Generate translated mirrors (only when `llmdoc-lang.sh resolve` lists mirrors).
   - After acceptance passes on the primary, run the `/llmdoc:translate` workflow (`commands/translate.md`) for every `auto` mirror, including its cost confirmation. Offer it for `manual` mirrors.
   - A mirror that could not be fully generated caps the result state at `incomplete`. Name the mirror and the remaining file count.

9. Report exactly one result state (see the skill's `operating-protocol.md`): `success`, `incomplete` (a required output is missing or acceptance failed — name what is missing), or `failed`. Then summarize what was created, where the main startup docs live, and, with `.llmdoc.conf`, the primary language and each mirror's status. Remind mirror readers to set `LLMDOC_LANG` in their personal settings (`languages.md`).
