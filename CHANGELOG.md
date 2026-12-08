<!--
  Human-facing release notes. Deliberately referenced by NO llmdoc runtime surface:
  do not reference or index this file from llmdoc/index.md, startup.md, must/,
  skills/, commands/, or agents/, and do not let recorder absorb it as knowledge.

  This English version is the default and authoritative one. Keep the Chinese
  translation (CHANGELOG.zh-CN.md) in sync with every release entry.
-->

# Changelog

[中文版](CHANGELOG.zh-CN.md)

## 2.5.0-team.5 — 2026-12-08

### Changed: linked worktrees read the main worktree's git-ignored `.llmdoc.conf`

Git does not copy an ignored file into a new worktree, so an agent in an isolated worktree (Claude Code `isolation: "worktree"`, Codex, `git worktree add`) lost every setting that only the config holds: the primary language (the language docs are written in, when there are no mirrors), mirrors declared but not yet translated, sync-mode overrides, and `default-read`.

- **Fallback in `llmdoc-lang.sh`.** When the worktree has no `.llmdoc.conf` and its branch does not track one, the helper reads the main worktree's copy if that copy is untracked. The worktree's own config still wins; a tracked config is branch content and is never borrowed; a bare main repository is skipped; any git failure falls back to the old behavior.
- **Visible source.** `resolve` prints `config_from=<main worktree>`, and the SessionStart language line names the borrowed file (and the file to fix when it has errors).
- **Read-only.** A borrowed config counts as an existing language setup, so `init`/`team-init` do not write a config into the linked worktree; `languages.md` says to edit it in the main worktree.
- `verify-lifecycle-hooks.sh` covers the borrowed config, the local override, and the tracked-on-branch case.

## 2.5.0-team.4 — 2026-12-08

### Changed: `/llmdoc:review` reviews the change set only

- **The doc-impact pass is removed.** Review no longer reports whether llmdoc is up to date with the change, no longer recommends `/llmdoc:update`, and no longer lists doc defects (`D1, D2, …`). It reads llmdoc only as the rule source for the compliance pass. The report has three sections: native findings, compliance findings, checklist results.
- A malformed team-baseline declaration is now stated in the opening line of the report (it still marks the compliance pass incomplete) instead of under Doc impact.
- Review no longer flags a translated mirror edited without its primary; `/llmdoc:translate` and `/llmdoc:prune` already report hand-edited mirror files.
- `/llmdoc:update` signal triage no longer lists review doc defects as a source.

## 2.5.0-team.3 — 2026-12-08

### Changed: `/llmdoc:update` converges as it writes

Before this release the stable knowledge gate was a reference section that the update workflow never applied: step 6 said to update impacted docs, create new ones, and "split aggressively instead of appending", so each run added text and `/llmdoc:prune` removed it later. The write rules now bind update itself.

- **New "Write discipline" section** in `doc-structure.md`, next to the stable knowledge gate. No write is the default. Each candidate claim is gated separately, and a rejected one is dropped, not recorded as a doc-gap. A claim is rewritten in the doc that owns it; a section, a dated or "now / previously" note, or a second statement of the same fact is never appended. A new doc is created only for a concept or workflow that no doc owns. Each doc that gets a prose edit is also cleaned of content that fails the gate, is obsolete, or repeats another doc; docs that verify unchanged stay untouched.
- **Growth is measured.** Update records the tracked doc byte size before step 6 and after step 7, removes any addition it cannot justify as expensive to reconstruct, and reports the delta, the reason for each net addition, and the content it removed.
- **Splitting no longer adds mass.** "Split aggressively" is replaced by: split only a doc that holds more than one concept or workflow, after deleting what fails the gate; a split moves text and adds none.
- **Same rules on every surface**: `commands/update.md`, `skills/llmdoc-update/SKILL.md`, `agents/recorder.md`, `.codex/agents/llmdoc-recorder.toml`. Investigator "Promotion Notes" are candidates that `recorder` gates again.
- **`/llmdoc:prune` is narrower.** It covers what a range-scoped update cannot see: overlap between docs no recent range touched, orphans, dead routing rows, and docs written before this release. Needing it after every few updates is a signal that update is writing too much.

Migration: none. Docs written by earlier versions are not cleaned until an update edits them or `/llmdoc:prune` runs.

## 2.5.0-team.2 — 2026-12-03

### Changed: dense translations, and `.llmdoc.conf` may stay local

- **Dense, faithful translation.** The translation rules (`languages.md`, `translator`, `llmdoc_translator`) no longer ask for a literal rendering. A mirror keeps every claim, condition, exception, qualifier, negation, hedge, and number (always as digits), but uses the shortest wording the target language allows: technical register, fragments where nothing is lost, short noun-phrase headings. The source-language term is kept in parentheses only when readers grep for it (logs, UI text, error messages). Rationale: agents pay for every mirror byte at each cold start, and a literal English rendering of dense Chinese prose ran about 10% over the Chinese pack.
- **Measured on a 94-doc zh-CN primary.** Mirror size against the literal translation: 689 KB → 624 KB (−9.4%), prose −12.6%, estimated tokens −9.5% (about +6% over the Chinese source, previously +17%). The startup pack shrank less (23,656 → 22,609 bytes, −4.4%) because about half of it is routing globs and paths, which stay verbatim. A claim-by-claim review of 12 docs (about 900 claims) found no high-severity defect in the dense version and 20 low-severity ones, mostly dropped qualifiers and untranslated code spans, now fixed and folded into the rules below. The literal version had 3 high-severity defects: translated log and response strings that callers and log searches match on.
- **Literals and qualifiers.** Log text, UI text, error and response messages, keys into unmirrored files, and inline code spans containing source-language text stay verbatim with a short gloss in parentheses. Scope lines keep their "only", baselines their "should", and an arrow never replaces "must". Lint warns about a CJK code span with no gloss in a non-CJK mirror.
- **Number-survival lint.** `llmdoc-lang.sh lint` now warns when a number in the source prose (outside code, inline code, and link targets) is missing from the mirror. It is the cheapest signal of a fact lost to compression; lint still cannot see a dropped qualifier.
- **Self-describing mirrors.** `record` now writes `- source-lang:` and `- sync:` into the manifest header. Without `.llmdoc.conf`, `llmdoc-lang.sh resolve` discovers mirrors from `*/state/mirror.md` (`config=discovered`), so teammates without the file get the same drift exclusions, update loop-breaker, `auto` refresh, and `LLMDOC_LANG` read root. The file can therefore be committed or git-ignored; it is needed only to declare a mirror before its first translation, change a sync mode, or set `default-read`. Commands, skills, and references now gate on "a language setup" (config or discovered manifests) instead of the file.
- **Translation details.** A doc's H1 translates its own H1, not the link text other docs use for it; a retranslation keeps existing mirror headings where the source heading is unchanged; another repository's paths quoted in code spans stay untouched.
- `verify-lifecycle-hooks.sh` covers discovery without the config, the new manifest fields, and the number lint.

Migration: a mirror recorded by 2.5.0-team.1 has no `- sync:` line; discovery treats it as `auto` until the next `record` rewrites the header.

## 2.5.0-team.1 — 2026-12-02

### Added: translated doc mirrors — one primary root, any number of languages

A project can now keep llmdoc in one language and publish translated copies for people who work in another. An optional, tracked `.llmdoc.conf` at the repository root declares one **primary** doc root (`primary: llmdoc zh-CN`) and zero or more **mirrors** (`mirror: llmdoc-en en [auto|manual|off]`), plus a default sync mode and a default read language. Any language can be primary; with no `mirror` line nothing is translated; with no file at all, behavior is exactly as before (verified byte-identical hook output).

- **One direction.** Knowledge is written only to the primary, in the primary language, even in a session that reads a mirror. `recorder` never touches a mirror; the new `translator` agent (Claude `agents/translator.md`, Codex `llmdoc_translator`) is the only writer of mirror docs. `state/` and `memory/` exist only in the primary. Rationale: two editable copies of the same facts drift with no referee.
- **Per-person read root.** Each person sets `LLMDOC_LANG` outside the repository (Claude Code `.claude/settings.local.json` env, or the shell for Codex). The SessionStart hook loads that root's startup pack, names it in every lifecycle message, and tells mirror readers to write only to the primary.
- **Deterministic staleness.** Each mirror keeps `state/mirror.md`, a manifest of the git blob hash of every source and translation. States: `ok`, `missing`, `stale`, `edited` (hand-edited mirror), `stale-edited`, `orphan`. Mirror readers are sent to the primary version of any doc that is behind; primary readers see how far each mirror lags.
- **New `/llmdoc:translate`** (`llmdoc-translate` in Codex): first-time generation, refresh, repair, and `--full` retranslation. It translates only stale or missing files, deletes orphans, reports hand edits instead of overwriting them, lints every translation, records the manifest, and asks before runs over about 20 files. `--dry-run` reports the plan.
- **`/llmdoc:update` refreshes `auto` mirrors** as a new final step (step 9), after the watermark step and independent of it. `--no-translate` skips the refresh. A failed refresh never rolls back the primary or the watermark; it caps the result at `incomplete`, and the next refresh picks up the remainder from the hashes. The loop-breaker now excludes every doc root and `.llmdoc.conf`, so a translation commit is doc-only.
- **Init, team-init, prune, review.** `init`/`team-init` ask for the primary language and mirrors, write `.llmdoc.conf`, and generate `auto` mirrors after acceptance. `prune` reports mirror hand edits, orphans, lag, and per-mirror startup budgets, and never edits a mirror. `review` reads rules from the session's read root but cites primary paths, and flags edits to a mirror that have no matching primary edit.
- **Translation rules.** Paths, link targets, code, identifiers, routing globs, and `- key:` lines stay verbatim. Doc-root paths are rewritten to the mirror, except `state/` and `memory/`, which keep pointing at the primary. Team-baseline links are untouched: the baseline's language comes from its own checkout (for example an `en` branch).
- **Helper script** `skills/llmdoc/scripts/llmdoc-lang.sh` holds every deterministic step (`resolve`, `pathspecs`, `status`, `record`, `lint`). `verify-lifecycle-hooks.sh` now also builds a zh/en fixture and checks resolution, staleness, and the hook's language lines.

Contract: `skills/llmdoc/references/languages.md`.

Migration: none required. To add a mirror to an existing project, add `.llmdoc.conf`, run `/llmdoc:translate` (the first run translates the whole tree, so it asks first), and have mirror readers set `LLMDOC_LANG`. Update the project's `CLAUDE.md`/`AGENTS.md` if they hard-code `llmdoc/index.md` as the entry point: point them at the doc root named in the SessionStart message.

## 2.4.0-team.5 — 2026-11-02

### Fixed: review findings collapsed to one-liners under a concise output style (found in oc-app)

In a project with `"outputStyle": "Concise"`, `/llmdoc:review` reported each finding as a bare label — severity, location, a few words — with no evidence or failure scenario, which is useless for code review. The output contract listed the finding fields but never required depth, so session-wide brevity pressure won. Both review contracts now carry a Finding Detail Contract: every `N`/`C` finding must include the quoted offending code (plus quoted rule text for compliance), a concrete trigger scenario, impact, and a concrete fix; brevity preferences apply only to the verdict summary and framing. A finding without a concrete scenario is downgraded to an explicit `note` or dropped. The new `--brief` flag opts into the compact one-line-per-finding report and is the only thing that strips finding detail.

## 2.4.0-team.4 — 2026-09-29

### Fixed: lazy glob migration skipped legacy routing docs (found by dogfood test)

A real-project test run of `/llmdoc:update` (oc-app, whose `doc-routing.md` is a legacy free-form task→doc-chain table with no Code paths column) updated the routing rows but skipped the glob backfill entirely: with no table structure to fill, the model treated the migration as inapplicable. Both update contracts now state the migration is lazy but ACTIVE — when the Subsystem Routing table does not exist, create it (template in `templates.md`) and add rows with globs for the subsystems the range touches; touching a subsystem is what creates its row. Bulk-migrating untouched subsystems remains banned.

## 2.4.0-team.3 — 2026-09-29

### Added: `/llmdoc:prune` — report-first convergence (`llmdoc-prune` in Codex)

New command/skill pair for reducing accumulated documentation weight. The default run is a read-only report ending in `dry_run`: duplicates and overlaps (with survivor and merge direction), fragments, content failing the stable knowledge gate, scope-exclusion violations, orphans unreachable from index/startup/routing, dead routing rows, the startup-pack budget status, and stale doc-gaps. Applying requires `--apply` or explicit confirmation, executes only the confirmed action list, and enforces move hygiene: every merge, rename, or deletion rewrites all references including routing rows and globs — a dangling reference is a failed prune.

Boundaries: `.llmdoc-tmp/` GC stays with update/init; `llmdoc/state/sync.md` is never a target and the watermark never moves (the next update fast-forwards the doc-only commit); the team baseline, `must/team-standards.md`, and `reference/team-overrides.md` are never deletion candidates — suspicious override rows are reported for review/update to pursue. Both READMEs document the workflow; `repo-surfaces.md` and `doc-routing.md` route it.

## 2.4.0-team.2 — 2026-09-29

### Added: file→doc reverse lookup through routing globs

`must/doc-routing.md` gains a Subsystem Routing table (template added to `templates.md`) whose `Code paths` column carries repo-root-relative globs per row. `/llmdoc:update` now resolves the candidate impacted-doc set deterministically — a row is impacted when `git diff --name-only ... -- ":(glob)<glob>"` is non-empty — then refines by judgment and backfills missing globs in the same run. `/llmdoc:review` resolves touched subsystems through the same globs. Existing trees migrate lazily: globs are added for whichever subsystems the current range touches, never as a bulk pass. This repository's own `doc-routing.md` carries the table.

### Added: init retrieval acceptance — the context floor

Both init contracts gain an acceptance step before declaring success: build a scratch owner matrix (`documented` / `intentionally reconstructable` / `gap`) over the surfaced subsystems; for each documented subsystem, 2-3 natural-language searches must surface the owning doc and routing-glob reverse lookup must reach it from an entry-point file and a leaf file; overly-broad globs are narrowed. Unresolved gaps without a doc-gaps entry, or documented subsystems failing both checks, cap the result state at `incomplete`.

### Added: SessionStart drift status line

`session-start.sh` now appends a read-only, fail-open drift note to cold-start and resume context: how many commits HEAD is past the watermark, how many source files changed, and — when routing globs exist — roughly how many routed code areas are impacted, with a `/llmdoc:update` suggestion. Doc-only drift, missing-watermark, and divergence each get an accurate one-liner instead of silence. No network, no new dependencies; any missing input degrades to an empty note.

## 2.4.0-team.1 — 2026-09-29

The 2.4.0-team line backports CLI-independent concepts from upstream llmdoc V3 into this V2 fork. Everything stays at the prompt/template/shell layer: no npx hooks, no TypeScript runtime, no V3 storage-format migration.

### Changed: a change-set hit is a review obligation, not a rewrite obligation

`/llmdoc:update` and `llmdoc-update` now state the verified-unchanged semantics explicitly: an impacted doc whose claims still hold against the batch-tip state is recorded as **verified unchanged** with no prose edit, and a run whose impacted docs all verify unchanged is still a successful run that advances the watermark. This removes the implicit pressure to invent prose churn on every update. The shared reference `update-and-memory.md` carries the same rule.

### Added: retrieval routing gate

`operating-protocol.md` gains an intent-based routing gate applied before the first broad exploration and on entering each new subsystem — exactly one entry point per intent (term → grep docs; concrete files → `must/doc-routing.md` reverse lookup; cold start → `index.md`; known topic → subsystem index; identified docs → read directly), then native tools for exact facts.

### Added: unified workflow result states

Every explicit workflow (init, team-init, update, review, and the upcoming prune) now ends by reporting exactly one of `success / no_change / dry_run / incomplete / failed`, defined once in `operating-protocol.md`. All four command contracts and their Codex twins wire the applicable subset into their report steps; blended states and silent goal-narrowing are banned.

### Added: stable knowledge gate

`doc-structure.md` gains a write-time test — is this knowledge expensive to reconstruct from the repository? — with explicit worth-writing / not-worth-writing lists. Cheaply-reconstructable content is named maintenance debt and becomes a removal candidate for update and prune runs.

### Changed: init confirms the edition first and hands team projects to team-init

`/llmdoc:init` and `llmdoc-init` now open with a mandatory edition confirmation before touching anything: the user is asked whether the project is governed by a shared team baseline repository (team edition) or stands alone. Choosing the team edition stops init with no changes made and hands the run to `/llmdoc:team-init` / `llmdoc-team-init`, which layers team wiring on top of the same base contract.

Because team-init's initialize-or-retrofit step re-enters the full init workflow, a re-entered run skips the question — both team-init contracts now state this explicitly, closing the loop in both directions. Remaining init steps are renumbered accordingly.

Purpose: a team project bootstrapped via plain init silently misses the fail-closed baseline gate, `must/team-standards.md`, and the override registry; the retrofit afterwards costs more than asking one question up front.

## 2.3.0-team.5 — 2026-09-09

### Changed: every review issue is numbered

`/llmdoc:review` and `llmdoc-review` now assign a report-unique ID to every issue they report: native findings are `N1, N2, …`, compliance findings are `C1, C2, …` (stale-override findings share the `C` sequence), and doc-impact signals handed to `/llmdoc:update` triage are `D1, D2, …`. Checklist rows keep their existing per-item IDs. IDs are assigned in severity order within each section and are valid for that report only — they are not stable across runs.

Purpose: follow-up requests against a review report ("fix C2", "explain N3", "carry D1 into the update") become unambiguous instead of relying on positional references. Both READMEs' review sections document the scheme.

## 2.3.0-team.4 — 2026-09-08

### Fixed: `/llmdoc:init` stopped producing `guides/` (over-generalized scope exclusion)

Since 2.3.0-team.2, the only sentence in `commands/init.md` containing the word "guide" was the developer-environment prohibition ("Do not create a project-setup / getting-started / how-to-run-locally guide, under that or any other name"), and the recorder step never affirmatively listed guides as an output. Models over-generalized the prohibition to the whole `guides/` category and left the directory empty. `/llmdoc:team-init` was unaffected because baseline conventions affirmatively demand workflow docs — which is exactly how the bug surfaced.

Both init contracts (`commands/init.md`, `skills/llmdoc-init/SKILL.md`) now state that guides are a first-class output — one workflow per document — and that the exclusion removes only machine-local setup/build/run content, never the `guides/` category itself.

### Fixed: three more contract gaps of the same shape

An audit of every command, skill, agent, and reference surface for the same failure shape (a consumed artifact with no affirmative producer; an over-generalizable prohibition; command↔skill parity drift) found and fixed:

- **`must/doc-routing.md` had no producer.** `/llmdoc:review` routes its compliance pass through it and the startup template lists it, but init only said "create a small set of MUST docs" without naming it. Both init contracts now create it explicitly, with its subsystem→docs routing function stated.
- **Codex `llmdoc-init` never received the 2.3.0-team.2 scope exclusion.** The Claude command got the prohibitions (causing the guides regression); the Codex skill got neither, so a Codex-side init could still produce a getting-started guide. The exclusion now appears in both its investigation and doc-generation steps, mirroring the command.
- **`/llmdoc:update` said "update only the impacted docs" but never said to create docs.** When a range introduces a concept or workflow no existing doc owns, "update only" reads as "do not add files". Both update contracts now define "impacted" to include creating new stable docs (guides included) for unowned knowledge.

Also aligned `llmdoc-review` with `/llmdoc:review` on guide routing (via `must/doc-routing.md` and `llmdoc/index.md`).

## 2.3.0-team.3 — 2026-08-25

### Fixed: SessionStart hooks failed under Claude Code (`/skills/...: No such file or directory`)

`hooks/hooks.json` referenced the plugin directory as `$PLUGIN_ROOT`, a variable only Codex exports. Claude Code exports `CLAUDE_PLUGIN_ROOT` instead, so the variable expanded to an empty string and every SessionStart hook (startup/clear, resume, compact) tried to execute `/skills/llmdoc/templates/session-start.sh`, failing non-blockingly — llmdoc startup/resume context was silently never injected.

Each hook command now resolves the plugin directory at runtime, compatible with old and new versions of both runtimes:

```sh
ROOT="${CLAUDE_PLUGIN_ROOT}"; [ -d "$ROOT" ] || ROOT="$PLUGIN_ROOT"; "$ROOT"/skills/llmdoc/templates/session-start.sh <mode>
```

This works whether the runtime injects `CLAUDE_PLUGIN_ROOT` as an environment variable (current Claude Code), performs literal `${CLAUDE_PLUGIN_ROOT}` string substitution (older Claude Code), or exports `PLUGIN_ROOT` (Codex).

## 2.3.0-team.2 — 2026-08-24

### Changed: the developer environment is now an explicit scope exclusion

`llmdoc` no longer documents how to set up, build, or launch a project on a developer's own machine. `skills/llmdoc/references/doc-structure.md` gains a `Scope exclusions` section — the first entry of a category that is deliberately open for future exclusions — naming what is out:

- toolchain locations and per-machine paths (SDK/JDK homes, package-manager settings files, credential stores);
- build / test / run command lines and their flag sets;
- local launch configuration (environment variables, JVM or CLI flags, profile switches, local ports, config-server addresses);
- "getting started" / "project setup" / "how to run locally" guides under any name.

**Rationale.** These values differ per machine and per developer preference, so a tracked doc is wrong for most readers by construction. Worse, it is not inert: a documented setup exerts standing pressure to converge on one person's environment, and a developer who wants a different launch configuration must either fight the doc or spend context reconciling with it. Meanwhile every reader pays cold-start budget for it, and the reader who already has a working environment gets nothing back. The shared parts belong in the project's own `README`/`CONTRIBUTING`; the machine-specific parts belong in personal tooling (shell profile, IDE run configuration, personal agent skill). llmdoc references neither — a pointer is still a maintained claim.

**Boundary.** The exclusion is about procedures and per-machine values, not about build files. Architectural facts those files encode stay fully in scope: module graph and dependency direction, which configuration source is authoritative, produced artifacts, deployment topology. The test is *document the fact, never the procedure* — "runtime configuration is loaded from X, not from in-repo resources" is in; "export Y and run Z" is out.

**Enforcement at every stage** (the rule is stated once and referenced, not restated as prose everywhere):

- `commands/init.md`: investigation must not slice a developer-environment theme or spend budget deriving setup steps, command lines, or launch parameters; step 4 must not create a project-setup guide under any name;
- `commands/update.md`: a signal asking for build/run documentation takes the **discard** exit, never the doc-gap exit — there is no gap to close under an exclusion; `recorder` deletes tracked docs that fall under an exclusion when the range touches them, instead of refreshing their machine-local values;
- `agents/investigator.md` + `.codex/agents/llmdoc-investigator.toml`: do not gather that evidence at all — it can never be promoted, so collecting it is pure context burn;
- `agents/recorder.md` + `.codex/agents/llmdoc-recorder.toml`: never write it, never link to where it lives, and delete existing such docs along with their index and cross-doc links in the same run;
- `llmdoc/architecture/init-investigation-orchestration.md`: a new invariant — coverage checks must not count the absence of a setup guide as a blind spot.

Also updated: both READMEs (new `Out of scope: the developer environment` subsection under the layout section).

## 2.3.0-team.1 — 2026-08-21

### Added: `/llmdoc:review` two-layer code review (command + Codex skill)

New `commands/review.md` (Claude Code command `/llmdoc:review`) and `skills/llmdoc-review/SKILL.md` (Codex helper skill `llmdoc-review`), layering an llmdoc convention-compliance review on top of the native review:

- **Two layers**: a native pass (correctness / concurrency / error handling / security / tests, normal review judgment) plus a compliance pass (against project llmdoc conventions and the team baseline);
- **Every compliance finding must cite the written rule** (file + section, or rule ID); findings without a citation are downgraded to native findings or opinions — the same falsifiability principle this release is built on;
- **Team-baseline awareness**: a baseline is declared when `llmdoc/must/team-standards.md` exists and carries the machine-readable `- team-baseline-path:` line; a declared-but-unreadable baseline lets the (read-only) review continue, but the report must open with a "team baseline not loaded" declaration and mark the compliance pass incomplete — reconstructing team rules from memory is forbidden; a file without the declaration line is a malformed declaration reported as a doc defect;
- **Override suppression**: deviations registered in `reference/team-overrides.md` are not reported as violations, but a registered reason that no longer holds is reported as `stale-override`; unregistered deviations are always violations (even when existing code deviates the same way);
- **Checklist pass**: when applicable checklists exist (e.g. team T-items / project A-items), each item is evaluated as pass / fail / not-applicable by ID;
- **Read-only invariant**: the review never edits files; doc defects it surfaces are handed to `/llmdoc:update` signal triage;
- Scope resolution reuses the update command's git plumbing conventions: uncommitted work by default, `--against REF` (merge-base based, excludes upstream commits), `--range`, `--commits` (merge commits rejected), `--staged`, `--working-tree`.

Also updated: both READMEs, `skills/README.md`, `llmdoc/reference/repo-surfaces.md`, `llmdoc/must/doc-routing.md`, `.codex-plugin/plugin.json` (defaultPrompt gains a review entry; the Codex plugin auto-discovers new skills from `skills/`).

### Added: `/llmdoc:team-init` team-baseline init (command + Codex skill)

New `commands/team-init.md` (`/llmdoc:team-init`) and `skills/llmdoc-team-init/SKILL.md` (`llmdoc-team-init`). The standard `/llmdoc:init` stays untouched; team-governed projects use team-init, which layers team wiring on top of the standard init contract:

- **Ask, don't guess**: init asks the user where the team baseline repository is (or takes it as an argument) — no probing. The prompt reminds the user of the **sibling constraint**: the baseline must be cloned as a sibling of the project root, because every reference is a project-root-relative `../<dirname>/...` path; only sibling-form paths are accepted, and a repository living elsewhere must be cloned/moved to a sibling first. Fail-closed: when the declared path's `index.md` is unreadable the whole command stops with zero changes; scaffolding team files from memory or generic templates while the baseline is absent is forbidden;
- **Team wiring scaffold**: generates `must/team-standards.md` (fail-closed gate + machine-readable `- team-baseline-path: <sibling path>` line + team must-read list + team↔project mapping table) and `reference/team-overrides.md` (deviation registry), sourced from the baseline's own `templates/` (the generic templates in `references/templates.md` are only a fallback for baselines without templates); the gate becomes step 0 of `startup.md`;
- **Two modes**: no `llmdoc/` yet → full init workflow plus the team additions; existing `llmdoc/` → retrofit only, without regenerating docs that are already correct;
- **Investigation ordering**: investigators read the baseline conventions BEFORE code, and every investigator prompt carries that context — otherwise deviations get documented as house style;
- **Delta principle**: project docs hold only project-specific deltas, referencing team rules by relative path instead of copying them; verified deviations (rule citation + a currently-true reason) go into the override registry, suspected ones become doc-gaps with closure criteria; project checklist items follow the baseline's ID-namespace convention;
- **Baseline read-only invariant**: `doc-structure.md` gains a "Team baseline layer" section defining the two-layer knowledge model; recorder (agent + Codex TOML) gains rules — the declared baseline repository is always read-only, its relative-path references are not dangling, and gate wording is not a stale claim, so `/llmdoc:update` cannot damage the team wiring; worker gains gate inheritance — it honors the fail-closed gate even when the caller referenced specific docs.

The machine-readable `- team-baseline-path:` line is also the parse anchor for the `/llmdoc:review` compliance layer. All surfaces stay generic — no team repository name is hardcoded; `hmbird-llmdoc` appears only as an example.

### Added: deterministic `.llmdoc-tmp/` cleanup

Upstream only grants permission to delete scratch artifacts; nothing actually deletes them. This release adds three deterministic rules (zero model cost):

- **Update terminal GC**: after `/llmdoc:update` successfully advances the watermark, delete reports under `.llmdoc-tmp/investigations/` whose recorded `Range:` tip is an ancestor of the new watermark (consumed evidence) and reports whose recorded revision no longer exists in the repository; runs that did not advance skip GC entirely;
- **Init re-bootstrap cleanup**: when `/llmdoc:init` repairs an existing tree, delete investigation reports that are stale by their own metadata (missing revision, reuse conditions no longer met);
- **stop.sh log pruning**: before writing a new log, `find ... -mtime +7 -delete` removes `stop-*.json` files older than 7 days under `.llmdoc-tmp/hooks/`.

`.llmdoc-tmp/` is never tracked by git, so deletion is final with no archive burden. The update report gains a tmp-GC outcome item.

### Breaking: narrative process memory removed (reflection / decision / lessons-learned)

llmdoc no longer stores any narrative process memory. `llmdoc/memory/` converges to a single file, `doc-gaps.md`.

**Rationale.** A stable-doc claim is falsifiable against the current repository; a narrative about a vanished past task (a reflection) is not — an attribution that was wrong when written stays wrong forever, and the old protocol required reading reflections as quality input, so wrong narratives kept contaminating future work. Decision documents share the fate: a decision that still holds is really a current-state fact of the system and belongs in the relevant stable doc's prose ("X is deliberately absent because Y"), not in a standalone decision archive. The **act** of reflection is kept, but its only permitted outputs are verifiable changes.

**New mechanism: three-exit signal triage.** Step 5 of `/llmdoc:update` changes from "write a reflection" to triage. Signal sources include worker `Process Signals` handoffs, doc defects reported by `/llmdoc:review`, failed commands/tests, user corrections, rework, and evidence contradicting doc claims. Every signal takes exactly one exit:

1. **fix now** — a doc defect verifiable against the current repository (wrong claim, missing route, ambiguous contract): fix it in the same run;
2. **doc-gap** — real but not fixable this run: record it in `memory/doc-gaps.md` with a verifiable closure condition;
3. **discard** — anything not attributable to a verifiable doc defect is noise; "keep it for later" is not an option, because later has no referee.

**Removed surfaces:**

- `agents/reflector.md`, `.codex/agents/llmdoc-reflector.toml` (the reflector agent, entirely)
- `skills/llmdoc/references/lessons-learned.md` and the former step 7 "active-memory archive check" of `/llmdoc:update` (the count>5-triggered lessons-learned distillation + archive/ relocation mechanism, entirely)
- `llmdoc/memory/reflections/` and `llmdoc/memory/decisions/` from the skeleton and every contract
- this repository's two dogfood reflections (their promotion candidates had all landed in stable docs such as `context-lifecycle.md`; residual value zero; git history is the archive)

**Changed surfaces:**

- `commands/update.md` / `skills/llmdoc-update/SKILL.md`: step 5 becomes signal triage, the old step 7 is removed and steps renumbered, the report switches from reflection/archive to triage outcomes
- `skills/llmdoc/references/update-and-memory.md`: the Reflection protocol section is replaced by Process-signal triage; Memory ownership converges to the single doc-gaps file, with the "memory holds no permanent residents" invariant
- `skills/llmdoc/references/doc-structure.md`, `templates.md`, `operating-protocol.md`, `design-goals.md`, `codex-cli-hooks.md`, `skills/llmdoc/SKILL.md`: reflection/decision/lessons protocols removed throughout
- `agents/worker.md` / `llmdoc-worker.toml`: the output field `Reflection Handoff` renamed to `Process Signals`, triaged by the caller
- `agents/investigator.md`, `agents/recorder.md` and their TOMLs: reflection-reading requirements removed; recorder's memory ownership converges to doc-gaps.md
- `skills/llmdoc/templates/stop.sh`: the count>5 archive reminder becomes a contamination warning when `memory/` contains anything besides doc-gaps.md
- `skills/llmdoc/templates/session-start.sh`: cold-start guidance no longer asks to read lessons-learned.md / reflections
- `commands/init.md` / `skills/llmdoc-init/SKILL.md`: the skeleton replaces `memory/reflections/` + `memory/decisions/` with `memory/doc-gaps.md`
- `README.md`, `README.zh-CN.md`, `AGENTS.example.md`, `CLAUDE.example.md`, `skills/README.md`: public narratives synced
- this repository's dogfood `llmdoc/` docs fully synced (index, startup, must/, architecture/, guides/, reference/)

### Migration guide for existing projects

1. Give every existing reflection a final triage: delete those whose lessons are already absorbed into stable docs or no longer apply; for still-valid but unlanded ones, translate the conclusion into current-state statements in the relevant stable doc, or record a doc-gap with closure criteria.
2. Decisions under `memory/decisions/`: those that still hold go into the relevant stable doc's prose; those whose premises expired are deleted.
3. Delete `memory/lessons-learned.md` and `memory/archive/` (first handle any still-valid rules per step 1).
4. Afterwards `llmdoc/memory/` should contain only `doc-gaps.md`. No separate backup is needed for any deletion — git history is the archive.

### Version and versioning scheme

- `.claude-plugin/plugin.json`, `.codex-plugin/plugin.json`: `2.3.0` → `2.3.0-team.1`.
- This fork uses an **upstream-anchored version scheme** `<upstream-base>-team.<fork-iteration>` instead of an independent major version (briefly named 3.0.0, now abandoned) — an independent number would collide with upstream's future sequence and hide which upstream base the fork tracks.
- Rules: fork-only iterations bump the last number (`2.3.0-team.2`, `.3`, …); after rebasing onto a new upstream release, reset to `<new-base>-team.1` (e.g. upstream 2.4.0 → `2.4.0-team.1`).
- Discriminator: a version **with the `-team` suffix = this fork; a plain upstream version = upstream**. The version checks in the install/migration SOPs rely on this.
- Semver caveat: under strict semver precedence, `2.3.0-team.1` ranks **below** `2.3.0` (pre-release rule). The Claude Code / Codex plugin marketplaces install by source and do not compare versions across sources, so there is no practical impact today; address this before introducing any tooling that compares versions automatically.
