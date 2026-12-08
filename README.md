# llmdoc for Claude Code and Codex

[中文文档](README.zh-CN.md)

`llmdoc` is a doc-driven workflow for both Claude Code and Codex.

- Core skill: `llmdoc`
- Claude Code commands: `/llmdoc:init`, `/llmdoc:team-init`, `/llmdoc:update`, `/llmdoc:review`, `/llmdoc:prune`, `/llmdoc:translate`
- Codex helper skills: `llmdoc-init`, `llmdoc-team-init`, `llmdoc-update`, `llmdoc-review`, `llmdoc-prune`, `llmdoc-translate`

## About This Fork

This repository is a fork of [TokenRollAI/llmdoc](https://github.com/TokenRollAI/llmdoc), diverging at upstream **v2.3.0** (commit `1ad676f`, 2026-07-28). Everything below v2.3.0 — bounded cold-start context, L0/L1 routing, commit-watermark updates, lifecycle-aware hooks — is inherited from upstream unchanged. The fork differs in seven ways:

1. **Narrative process memory is removed.** Upstream stores per-task reflections (`memory/reflections/`, written by a `reflector` agent), durable decisions (`memory/decisions/`), and a count-triggered `lessons-learned.md` archive. This fork deletes all three surfaces and the `reflector` agent. Rationale: a stable-doc claim is falsifiable against the repository, but a narrative about a past task is not — and unverifiable narratives that get read as quality input contaminate future work. Process signals are instead **triaged at update time into exactly three exits**: a verifiable stable-doc fix applied in the same run, an actionable `doc-gaps.md` entry with closure criteria, or the trash. `memory/` holds a single file (`doc-gaps.md`) with no permanent residents; durable design rationale is written into stable-doc prose as current-state facts.
2. **`/llmdoc:review` is added** (`llmdoc-review` in Codex): a read-only two-layer change-set review — the native pass (correctness, concurrency, security, tests) plus a compliance pass against project llmdoc conventions and the team baseline. Every compliance finding must cite the written rule it violates; registered deviations suppress findings, stale deviation reasons are themselves reported, and applicable checklist items are evaluated per ID.
3. **`/llmdoc:team-init` is added** (`llmdoc-team-init` in Codex): initializes or retrofits a project governed by a shared team baseline repository — asks for the baseline's sibling location (fail-closed when unreadable), wires in the gate (`must/team-standards.md`) and the deviation registry (`reference/team-overrides.md`) from the baseline's own templates, and generates project docs as deltas that reference team rules instead of copying them.
4. **The team baseline layer is a first-class concept**: the machine-readable `- team-baseline-path:` declaration, the baseline-is-read-only invariant in `recorder`, generic fallback templates, and a defined two-layer knowledge model in the doc-structure reference.
5. **`.llmdoc-tmp/` cleanup is active, not just permitted.** Upstream grants permission to delete scratch artifacts but nothing ever deletes them. This fork adds deterministic cleanup: `/llmdoc:update` garbage-collects consumed investigation reports after every successful watermark advance, `/llmdoc:init` re-bootstrap drops reports that are stale by their own metadata, and the optional `Stop` hook prunes its own logs after 7 days.
6. **The developer environment is an explicit scope exclusion.** A `Scope exclusions` category is added to the doc-structure reference, and its first entry puts machine-local setup out of scope: toolchain paths, build/test/run command lines and their flags, local launch configuration, and "project setup" guides under any name. Rationale: those values differ per machine and per developer preference, so a tracked doc is wrong for most readers by construction — and it is not inert, because a documented setup pressures everyone toward one person's environment while costing every reader cold-start budget. The exclusion is enforced at each stage rather than stated once and ignored: `investigator` does not gather the evidence, `init` does not slice the theme or emit the guide, `update` discards such signals instead of recording a doc-gap, and `recorder` deletes existing such docs instead of refreshing them. Architectural facts that build and deploy files encode stay fully in scope — document the fact, never the procedure.
7. **Docs can be published in several languages.** An optional `.llmdoc.conf` declares one **primary** doc root (the truth, written in one language) and any number of translated **mirrors** (e.g. `llmdoc-en/`). Mirrors are derived, never edited: the new `/llmdoc:translate` (`llmdoc-translate` in Codex) and the `translator` agent write them, `/llmdoc:update` refreshes `auto` mirrors at the end of each run, and a per-mirror manifest of git blob hashes makes staleness a deterministic fact. Each person picks the language their sessions read with `LLMDOC_LANG`; the SessionStart hook loads that root and sends the reader to the primary for any mirror doc that is behind. Rationale: two hand-maintained copies of the same facts drift with no referee, so exactly one root is ever written.

The full change record, rationale, and migration guide for existing projects live in [CHANGELOG.md](CHANGELOG.md).

The default setup is simple:

- `CLAUDE.md` and `AGENTS.md` only need one short rule: step one is loading the `llmdoc` skill
- the core skill entry is short, while detailed rationale, protocols, and templates are split under `skills/llmdoc/references/`
- the core skill defines proactive guide reading and proactive user discussion before non-trivial edits
- the startup package is loaded once on cold start; Codex compaction resumes through a compact `LLMDOC_STATE` instead of replaying llmdoc
- monoliths keep a bounded root router and use subsystem indexes instead of loading a repository-wide leaf catalog
- the workflow restores the good pattern of proactively asking whether to run `/llmdoc:update` at the end of non-trivial tasks
- `/llmdoc:update` supports lightweight and heavier modes, so immediate post-task doc updates do not always require a full multi-agent pipeline
- helper Codex skills provide command-like entrypoints without pretending Codex has custom slash commands for this plugin
- agents and command contracts stay focused on execution instead of carrying a large amount of duplicated guidance

## Why This Version (upstream 2.0 history)

This section records the rationale for the upstream 2.0 redesign and is inherited unchanged; for what this fork changes, see [About This Fork](#about-this-fork) above.

The previous design exposed too many internal steps:

- separate skills for reading docs, investigating, and doc workflow
- separate `scout` and `investigator` agents with overlapping responsibilities
- heavy line-level references instead of file-level retrieval

This refactor keeps the public interface small and moves the rest into one reusable operating skill plus small Codex helper entry skills.

## Public Surface

- Core skill: `llmdoc`
- Claude Code commands: `/llmdoc:init`, `/llmdoc:team-init`, `/llmdoc:update`, `/llmdoc:review`, `/llmdoc:prune`, `/llmdoc:translate`
- Codex helper skills: `llmdoc-init`, `llmdoc-team-init`, `llmdoc-update`, `llmdoc-review`, `llmdoc-prune`, `llmdoc-translate`
- Optional language config: `.llmdoc.conf` (primary doc root plus translated mirrors) and the per-person `LLMDOC_LANG`
- Claude Code plugin support: `.claude-plugin/`
- Codex CLI plugin support: `.codex-plugin/plugin.json` and `.agents/plugins/marketplace.json`
- Codex CLI subagents: `.codex/agents/*.toml`
- Codex CLI hooks: lifecycle-aware `SessionStart` bundled; `Stop` and compact-prompt templates included

## Workflow

### `use`

`use` is not a command.

It is the operating mode defined by the `llmdoc` skill. The recommended setup is to tell the model to load that skill first, then follow it.

### `/llmdoc:init`

Use `/llmdoc:init` to create or repair the llmdoc skeleton and generate initial docs.

In Claude Code, this is a command.
In Codex, use the helper skill `llmdoc-init` for the equivalent workflow.

The command:

1. Inspects the repo
2. Creates the llmdoc directory structure
3. Runs multi-investigator temporary scratch work with explicit coverage checks, then a follow-up gap-check pass
4. Generates initial MUST, overview, architecture, and reference docs
5. Synchronizes `llmdoc/index.md`

### `/llmdoc:team-init`

Use `/llmdoc:team-init` instead of `/llmdoc:init` for a project governed by a shared team baseline repository (a repo of team-wide conventions, e.g. `hmbird-llmdoc`).

In Claude Code, this is a command.
In Codex, use the helper skill `llmdoc-team-init` for the equivalent workflow.

The command asks the user where the baseline repository is (or takes the path as an argument) instead of guessing, and reminds them of the sibling constraint: the baseline must be cloned as a sibling of the project root, since all references use project-root-relative `../<dirname>/...` paths — only sibling-form paths are accepted. It is fail-closed: when the declared baseline's `index.md` is unreadable, the command stops without changing anything. On top of the standard init workflow it:

1. Wires in `must/team-standards.md` (fail-closed gate + machine-readable `- team-baseline-path: <sibling path>` line + team must-reads + team↔project mapping) and `reference/team-overrides.md` (deviation registry), built from the baseline's own templates
2. Puts the gate as step 0 of `startup.md`
3. Has investigators read the baseline conventions before code, so deviations are recognized instead of documented as house style
4. Generates project docs as deltas that reference team rules instead of copying them, seeding the override registry with verified deviations only
5. Also works as a retrofit on a project that already has `llmdoc/`: it adds the team wiring without regenerating correct docs

### `/llmdoc:update`

Use `/llmdoc:update` after meaningful work when project knowledge should be persisted.

In Claude Code, this is a command.
In Codex, use the helper skill `llmdoc-update` for the equivalent workflow.

The command keeps tracked `llmdoc/` docs consistent with the current repository. Stable docs should stay compact: either smaller than the source they describe or useful because they explain architecture, implementation intent, boundaries, and stable contracts.

Change detection is **commit-based**. A tracked watermark, `llmdoc/state/sync.md`, records the last source commit already reflected in `llmdoc/`. By default the command diffs `watermark..HEAD` (the net change across every commit since the last sync) and advances the watermark on success. Uncommitted working-tree changes are folded in as an additional input but never move the watermark.

It can ingest multiple commit batches in one run — `--range A..B` (repeatable), `--commits SHA,…`, `--since REF`, `--from SHA`, `--working-tree-only` — and degrades gracefully on non-git projects, shallow clones, a first run with no watermark, and rebased/orphaned watermarks.

The command selects the lightest mode that can keep docs correct, keyed on range size × authorship × risk:

- `fast`: a small, self-authored range with nameable impacted docs
- `analysis`: a larger range, any non-self-authored commit, or a recovered/first-run baseline — one focused evidence pass
- `full`: large or high-risk ranges, multi-batch backfill, or history-rewrite recovery — separate investigation and recording

The command:

1. Reads the watermark and computes the commit range (plus any batch flags and the working tree)
2. Proactively reads relevant guides and open doc-gaps
3. Chooses an update mode from range size, authorship, and risk
4. Investigates impacted concepts only when the selected mode requires it
5. Triages process signals: verifiable doc defects are fixed in the same run, real-but-unfixable ones become `doc-gaps.md` entries with closure criteria, and everything else is discarded — no narrative memory files are written
6. Updates stable docs and reconciles `llmdoc/memory/doc-gaps.md`. Writing nothing is the default: each candidate claim must pass the stable knowledge gate, it is rewritten in the doc that owns it instead of appended, each edited doc is cleaned of content that fails the gate, and the run reports the tracked doc byte delta with a reason for each net addition
7. Synchronizes `llmdoc/index.md` and advances the watermark on success
8. Refreshes `auto` translated mirrors when any are configured or recorded (skip with `--no-translate`); see [Languages](#languages)

In normal use, the main assistant should proactively ask whether to run `/llmdoc:update` when the task produced durable knowledge or surfaced doc defects.

### `/llmdoc:review`

Use `/llmdoc:review` to review a change set before commit, push, or merge.

In Claude Code, this is a command.
In Codex, use the helper skill `llmdoc-review` for the equivalent workflow.

The review runs two layers on top of the resolved diff (uncommitted work by default; `--against REF`, `--range`, `--commits` for branches and explicit ranges):

1. a **native pass** — correctness, concurrency, error handling, security, tests — with normal review judgment
2. a **compliance pass** — the diff checked against project llmdoc conventions and, when `llmdoc/must/team-standards.md` declares one, the team baseline

Every compliance finding must cite the written rule it violates (file + section, or a rule ID); a finding without a citation is native or an opinion, never compliance. Deviations registered in `reference/team-overrides.md` suppress the corresponding baseline findings — but a registered reason that no longer holds is itself reported as a stale override, and an unregistered deviation is always a violation. When applicable checklists exist, their items are evaluated one by one. Every issue carries a report-unique number — `N1, N2, …` for native findings, `C1, C2, …` for compliance findings (stale-overrides share the sequence), while checklist rows keep their item IDs — so a follow-up like "fix C2" is unambiguous. Each finding carries quoted evidence, a concrete trigger scenario, impact, and a concrete fix — concise output styles shorten only the summary, never the findings; pass `--brief` for a one-line-per-finding report. The review is read-only and covers the change set only: it uses llmdoc as the rule source and says nothing about whether the docs are up to date.

### `/llmdoc:prune`

Use `/llmdoc:prune` when tracked `llmdoc/` has accumulated weight: overlapping docs, fragments, content that fails the stable knowledge gate, or a startup pack pushing its byte budget. `/llmdoc:update` keeps the docs it edits converged, so prune is for what a range-scoped update cannot see: overlap between untouched docs, orphans, dead routing rows, and docs written before 2.5.0-team.3.

In Claude Code, this is a command.
In Codex, use the helper skill `llmdoc-prune` for the equivalent workflow.

Prune is report-first: the default run modifies nothing and ends in `dry_run`, listing duplicates, fragments, reconstructable content, scope-exclusion violations, orphans, dead routing rows, the startup-budget status, and stale doc-gaps. Apply the reduction only with `--apply` or after confirming the report. Applying enforces move hygiene — every merge, rename, or deletion rewrites all references, including the `must/doc-routing.md` rows and globs — and never touches the watermark, `.llmdoc-tmp/`, or the team-baseline files.

### `/llmdoc:translate`

Use `/llmdoc:translate` to generate a translated mirror for the first time, refresh a `manual` mirror, repair one after a failed refresh, or retranslate everything with `--full`.

In Claude Code, this is a command.
In Codex, use the helper skill `llmdoc-translate` for the equivalent workflow.

It translates only mirror files whose primary source changed (by git blob hash), deletes orphans, lints every translation for structure (headings, tables, code fences, machine-readable lines, resolvable links), and records the result in the mirror's manifest. Hand-edited mirror files are reported, not overwritten. `--dry-run` shows the plan; runs over about 20 files ask before dispatching `translator` agents.

## Languages

A project can keep its llmdoc in one language and publish translated copies for people who work in another. Without `.llmdoc.conf` and without a recorded mirror, nothing changes: the single doc root is `llmdoc/`.

```
# .llmdoc.conf (repository root; commit it or git-ignore it)
primary: llmdoc zh-CN        # the truth; the only root knowledge is written to
mirror: llmdoc-en en         # zero or more; optional per-mirror auto|manual|off
sync: auto                   # auto = refreshed by every /llmdoc:update; manual = only /llmdoc:translate
default-read: zh-CN          # what sessions read when LLMDOC_LANG is unset
```

- **The config can stay local.** Each mirror's manifest records its source, both languages, and its sync mode, so teammates without `.llmdoc.conf` get the same drift exclusions, `auto` refresh, and `LLMDOC_LANG` behavior. The file is needed only to declare a mirror before its first translation, change a sync mode, or set `default-read`. A linked worktree without its own copy (for example an agent's isolated worktree) reads the main worktree's git-ignored `.llmdoc.conf`, read-only.
- **One direction.** `recorder` writes only the primary, in the primary language, even in a session that reads a mirror. Mirrors are written only by the translation step, so they never hold a fact the primary lacks. `state/` (the watermark) and `memory/` (`doc-gaps.md`) exist only in the primary.
- **Each reader picks a language.** Set `LLMDOC_LANG` outside the repository: `.claude/settings.local.json` → `{"env": {"LLMDOC_LANG": "en"}}` in Claude Code, or `export LLMDOC_LANG=en` for Codex. The SessionStart hook loads that root's startup pack and names it in the session context.
- **Staleness is a fact, not a guess.** `<mirror>/state/mirror.md` records the blob hash of each source and translation. The hook lists mirror docs that are behind the primary and tells the reader to read the primary version of those; primary readers see how far each mirror lags.
- **Dense, not literal.** A mirror keeps every fact (claims, conditions, qualifiers, negations, every number as digits) but uses the shortest wording the language allows, because agents pay for every byte at each cold start. Lint warns when a number from the source prose is missing.
- **Translations keep what tools read.** Paths, link targets, code, identifiers, routing globs, and `- key:` lines stay verbatim; doc-root paths are rewritten to the mirror; links to a team baseline are left alone (the baseline's language is chosen by its own checkout, e.g. an `en` branch).
- **No loops.** Every doc root and `.llmdoc.conf` are excluded from change detection, so a translation commit is doc-only and never triggers another update.

Full contract: [`skills/llmdoc/references/languages.md`](skills/llmdoc/references/languages.md).

## Context Lifecycle

`llmdoc` distinguishes a cold start from compact re-entry:

- `startup` and `clear` load the core skill, root index, startup list, and MUST pack once
- `resume` reuses a valid `LLMDOC_STATE`, otherwise it performs one cold start
- `compact` continues the same task without reloading the skill, startup pack, or already-loaded task docs

The bundled Codex `SessionStart` hook fingerprints the startup pack and reports its byte size. Re-entry refreshes only the smallest relevant document set when the fingerprint changed, a relevant document changed, the task entered a new subsystem, or the compact state is insufficient.

The default startup budget is 24 KiB for `index.md` + `startup.md` + `must/`. This is a deterministic proxy, not an exact model-token count. In a monolith, keep `llmdoc/index.md` as an L0 router, add subsystem indexes beside their docs, and load only the active subsystem route.

## llmdoc Layout

```text
llmdoc/
├── index.md
├── startup.md
├── must/                 # Small cold-start context package
├── overview/             # Project and feature identity
├── architecture/         # Retrieval maps, invariants, ownership
├── guides/               # One workflow per document
├── reference/            # Stable lookup facts and conventions
└── memory/
    └── doc-gaps.md       # Actionable documentation gaps with closure criteria

.llmdoc-tmp/
└── investigations/       # Temporary scratch investigation reports
```

`llmdoc/index.md` is the bounded global router.
`llmdoc/startup.md` is only the cold-start reading order.
They should link to each other, but they should not repeat the same content.

`.llmdoc-tmp/` is a local temporary context cache. Investigator reports can persist across nearby sessions and help avoid repeated research, but they are ignored by git, not indexed, and not a source of truth. Promote only durable conclusions into tracked `llmdoc/` docs.

### Out of scope: the developer environment

llmdoc does not document how to set up, build, or launch the project on a developer's machine — toolchain paths, build/test/run command lines and their flags, local launch configuration (env vars, JVM/CLI flags, profile switches, local ports, config-server addresses), or a "project setup" guide under any name.

Those values differ per machine and per developer preference, so a tracked doc is wrong for most readers and pushes everyone toward one person's setup. `init` does not investigate that surface, `update` discards signals asking for it instead of recording a doc-gap, and `recorder` deletes such a doc rather than refreshing it. Keep the shared parts in the project's own `README`/`CONTRIBUTING` and the machine-specific parts in personal tooling.

Architectural facts that build and deploy files happen to encode — module graph, dependency direction, the authoritative configuration source, produced artifacts, deployment topology — remain fully in scope. Document the fact, not the procedure.

## Internal Agents

| Agent | Purpose |
|------|---------|
| `investigator` | Evidence gathering for chat, current-state research, or temporary scratch reports |
| `worker` | Executes well-defined tasks and hands off process signals |
| `recorder` | Maintains stable llmdoc documents and `memory/doc-gaps.md` |
| `translator` | Writes translated mirror docs from the primary root, preserving structural tokens |

## Install

### Claude Code

Install Claude Code first. Anthropic’s official docs currently list:

- `npm install -g @anthropic-ai/claude-code`
- or native install on macOS/Linux/WSL: `curl -fsSL https://claude.ai/install.sh | bash`

Official docs:

- https://docs.anthropic.com/en/docs/claude-code/quickstart
- https://docs.anthropic.com/en/docs/claude-code/setup

Then install this plugin marketplace and plugin:

```bash
/plugin marketplace add https://github.com/wolgy/llmdoc
/plugin install llmdoc@llmdoc-cc-plugin
```

After installation:

1. Copy [`CLAUDE.example.md`](CLAUDE.example.md) into `~/.claude/CLAUDE.md`.
2. If you want repository-local instructions, adapt [`AGENTS.example.md`](AGENTS.example.md) into the project root.
3. Restart Claude Code so the new prompt and plugin state are loaded.

### Codex CLI

Install Codex CLI first. OpenAI’s official docs currently list:

```bash
npm i -g @openai/codex
codex
```

Official docs:

- https://developers.openai.com/codex/cli
- https://developers.openai.com/codex/plugins
- https://developers.openai.com/codex/plugins/build
- https://developers.openai.com/codex/subagents
- https://developers.openai.com/codex/hooks

This repository contains two separate Codex integration surfaces:

- Plugin packaging for `llmdoc` itself:
  - [`.codex-plugin/plugin.json`](.codex-plugin/plugin.json)
  - [`skills/llmdoc/`](skills/llmdoc/)
  - [`skills/llmdoc-init/`](skills/llmdoc-init/)
  - [`skills/llmdoc-team-init/`](skills/llmdoc-team-init/)
  - [`skills/llmdoc-update/`](skills/llmdoc-update/)
  - [`skills/llmdoc-review/`](skills/llmdoc-review/)
  - [`hooks/hooks.json`](hooks/hooks.json) for the bundled lifecycle-aware `SessionStart` hook
  - [`.agents/plugins/marketplace.json`](.agents/plugins/marketplace.json) as a repo-scoped local marketplace example
- Repo-local Codex workflow files for this repository:
  - [`.codex/config.toml`](.codex/config.toml)
  - [`.codex/agents/`](.codex/agents)
  - [`skills/llmdoc/templates/codex-hooks.json`](skills/llmdoc/templates/codex-hooks.json)
  - [`skills/llmdoc/templates/compact-prompt.md`](skills/llmdoc/templates/compact-prompt.md)

#### Option 1: Install from GitHub (recommended)

Use this when you want the `llmdoc` plugin available across all repositories on your machine.

```bash
codex plugin marketplace add wolgy/llmdoc
```

Then:

1. Restart Codex so the new marketplace source is loaded.
2. Run `/plugins` in Codex.
3. Find `llmdoc` in the plugin list, select it to open the detail page.
4. Install the plugin.
5. Review and trust the bundled lifecycle hook in `/hooks`.
6. Start a new thread in any repository and either:
   - ask Codex to load the `llmdoc` skill first for normal work
   - choose `llmdoc-init` when you want the `/llmdoc:init` workflow
   - choose `llmdoc-team-init` when you want the `/llmdoc:team-init` workflow (team-baseline projects)
   - choose `llmdoc-update` when you want the `/llmdoc:update` workflow
   - choose `llmdoc-review` when you want the `/llmdoc:review` workflow
   - or type `@` and choose the plugin or one of its bundled skills explicitly

#### Option 2: Use this repository directly (local development)

Use this when you are working inside this repository — contributing to `llmdoc` or testing local changes.

1. Open this repository in Codex.
2. Make sure [`.agents/plugins/marketplace.json`](.agents/plugins/marketplace.json) exists.
3. If Codex was already running, restart it so the repo marketplace and project-scoped agents are reloaded.
4. In Codex, run `/plugins`.
5. Find `llmdoc` in the plugin list, select it to open the detail page.
6. Install the plugin.
7. Start a new thread in this repository and either:
   - ask Codex to load the `llmdoc` skill first for normal work
   - choose `llmdoc-init` when you want the `/llmdoc:init` workflow
   - choose `llmdoc-team-init` when you want the `/llmdoc:team-init` workflow (team-baseline projects)
   - choose `llmdoc-update` when you want the `/llmdoc:update` workflow
   - choose `llmdoc-review` when you want the `/llmdoc:review` workflow
   - or type `@` and choose the plugin or one of its bundled skills explicitly
8. Review and trust the bundled hook in `/hooks`. If you prefer repo-local hooks instead of the installed plugin hook, copy [`skills/llmdoc/templates/codex-hooks.json`](skills/llmdoc/templates/codex-hooks.json) to `.codex/hooks.json` and adjust the script paths for your machine; do not enable both copies.

The compact-prompt template is optional because configuring `compact_prompt` or `experimental_compact_prompt_file` overrides Codex's built-in compaction prompt. Use it only when you want a stronger `LLMDOC_STATE` shape and are prepared to review it as Codex evolves.

When you open this repository itself, Codex can also use the project-scoped agents under [`.codex/agents/`](.codex/agents) and the agent limits from [`.codex/config.toml`](.codex/config.toml).

### Migrating from an upstream install

For machines that already installed llmdoc from the upstream marketplace ([TokenRollAI/llmdoc](https://github.com/TokenRollAI/llmdoc)), switch to this fork as follows. The fork keeps the same marketplace name (`llmdoc-cc-plugin`) and plugin name (`llmdoc`), so the upstream source must be removed first — the two cannot coexist.

**Claude Code**

```bash
/plugin uninstall llmdoc@llmdoc-cc-plugin
/plugin marketplace remove llmdoc-cc-plugin
/plugin marketplace add https://github.com/wolgy/llmdoc
/plugin install llmdoc@llmdoc-cc-plugin
```

Then restart Claude Code and check the installed llmdoc version in `/plugin`: **a version with the `-team` suffix (e.g. `2.3.0-team.1`) means the fork; a plain `2.3.0` means you are still on upstream** — the version number is the quickest way to confirm which source is active. `~/.claude/CLAUDE.md` needs no change.

**Codex CLI**

1. In `/plugins`, uninstall `llmdoc`.
2. Remove the upstream marketplace source (check `codex plugin marketplace list` for its registered name), then add the fork: `codex plugin marketplace add wolgy/llmdoc`.
3. Restart Codex, install `llmdoc` from `/plugins`, and confirm the version carries the `-team` suffix.
4. Re-review and trust the bundled `SessionStart` hook in `/hooks` — the hook scripts changed in this fork, so review them again before trusting.

**Project-side migration**

Switching the plugin does not touch any project's `llmdoc/` content. To migrate a project's docs to the fork's memory model (retiring `memory/reflections/`, `memory/decisions/`, and `lessons-learned.md`), follow the migration guide in [CHANGELOG.md](CHANGELOG.md). For projects governed by a team baseline, run `/llmdoc:team-init` afterwards — it retrofits the team wiring without regenerating docs that are already correct.

## Repo Files

The reusable skill lives at [`skills/llmdoc/SKILL.md`](skills/llmdoc/SKILL.md).
The Codex helper entry skills live at [`skills/llmdoc-init/SKILL.md`](skills/llmdoc-init/SKILL.md), [`skills/llmdoc-team-init/SKILL.md`](skills/llmdoc-team-init/SKILL.md), [`skills/llmdoc-update/SKILL.md`](skills/llmdoc-update/SKILL.md), [`skills/llmdoc-review/SKILL.md`](skills/llmdoc-review/SKILL.md), [`skills/llmdoc-prune/SKILL.md`](skills/llmdoc-prune/SKILL.md), and [`skills/llmdoc-translate/SKILL.md`](skills/llmdoc-translate/SKILL.md).
The language helper (config resolution, mirror staleness, translation lint) lives at [`skills/llmdoc/scripts/llmdoc-lang.sh`](skills/llmdoc/scripts/llmdoc-lang.sh).
Detailed references live under [`skills/llmdoc/references/`](skills/llmdoc/references/).
Codex hook templates live under [`skills/llmdoc/templates/`](skills/llmdoc/templates/).
The plugin-bundled Codex hook lives at [`hooks/hooks.json`](hooks/hooks.json).

## Codex Subagents

This repository now also includes project-scoped Codex custom agents:

- [`.codex/config.toml`](.codex/config.toml)
- [`.codex/agents/llmdoc-investigator.toml`](.codex/agents/llmdoc-investigator.toml)
- [`.codex/agents/llmdoc-worker.toml`](.codex/agents/llmdoc-worker.toml)
- [`.codex/agents/llmdoc-recorder.toml`](.codex/agents/llmdoc-recorder.toml)
- [`.codex/agents/llmdoc-translator.toml`](.codex/agents/llmdoc-translator.toml)

These follow the Codex subagent docs pattern for project-scoped standalone TOML files under `.codex/agents/`, so they apply when you open this repository in Codex.

The names are intentionally prefixed with `llmdoc_` so they do not override Codex built-in agents like `worker` or `explorer`.

## Migration Notes

This version removes the old fragmented skills and replaces them with one skill:

- active skill: `llmdoc`
- removed skills: `read-doc`, `investigate`, `update-doc`, `doc-workflow`, `deep-dive`, `commit`
- removed commands: `initDoc`, `withScout`, `what`
- removed agent: `scout`

If you used those before:

- use `/llmdoc:init` instead of the old `tr`-prefixed init command
- use `/llmdoc:update` instead of `/update-doc`
- load the `llmdoc` skill instead of using separate read/investigate skills
