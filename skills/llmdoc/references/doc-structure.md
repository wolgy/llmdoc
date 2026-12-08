# Doc Structure

## Model

`llmdoc` separates stable knowledge, pending doc-gaps, and temporary scratch space:

- `must/`: recurring must-read startup docs
- `overview/`: project or feature identity and boundaries
- `architecture/`: ownership boundaries, flows, invariants, retrieval maps
- `guides/`: one workflow per document
- `reference/`: stable lookup facts, schemas, conventions, contracts
- `memory/`: `doc-gaps.md` only — actionable documentation gaps with closure criteria
- `.llmdoc-tmp/`: local temporary context cache for scratch artifacts

Why this split works:

- stable docs stay small and reusable
- transient notes stop polluting architecture docs
- temporary reports can go stale or disappear without contaminating long-lived docs

`memory/` holds no permanent residents: every doc-gap entry either closes because the doc got fixed, or is removed as stale. Narrative process memory (per-task reflections, standalone decision records) is deliberately not stored — such narratives are unverifiable against the repository, and durable design rationale belongs in stable-doc prose as current-state facts ("X is deliberately absent because Y").

## Stable knowledge gate

Before writing anything into a tracked doc, apply one test: **is this knowledge expensive to reconstruct from the repository?**

Worth writing — what source code does not explain cheaply:

- decisions and their standing rationale ("X is deliberately absent because Y")
- constraints and invariants that span modules or repositories
- ownership boundaries and cross-module contracts
- the retrieval map itself (which doc owns which subsystem)

Not worth writing — cheaply reconstructable on demand:

- what a function does, restated from its body
- file listings, symbol inventories, or import graphs a search reproduces in seconds
- transient implementation notes that the next commit invalidates
- anything a competent agent would rather re-derive from source than trust second-hand

A doc that fails the gate is maintenance debt: every future update run pays to keep it in sync, and every cold start pays to skip over it. Deleting such a doc is an improvement, not a loss — `/llmdoc:update` and `/llmdoc:prune` both treat cheaply-reconstructable content as removal candidates.

## Write discipline

The gate decides whether a claim may enter a tracked doc. These rules decide how it enters. They bind every write `/llmdoc:update` makes, so the docs converge on each run instead of waiting for a cleanup.

- **No write is the default.** A bug fix, a refactor that keeps its contracts, or new code that follows a documented pattern changes no documented claim and adds none that passes the gate. The correct result is `verified unchanged`.
- **Gate each candidate claim separately.** A candidate from the diff, the task summary, or an investigator report enters only if it passes the gate. That it is new, true, or was costly to find out is not a reason. A rejected candidate is dropped; it is not a doc-gap.
- **Find the owner before writing.** Search the tracked docs for the subject of the claim. If a doc owns it, rewrite the owning sentences so they state the new current state. Do not append a section, a dated or "now / previously" note, or a second statement of the fact beside the old one. Put a single fact into its nearest owner. Create a doc only for a concept or workflow that no doc owns.
- **One owner per claim.** Other docs link to the owner; they do not restate it.
- **Clean the doc you edit.** A doc that gets a prose edit in this run is also checked against the gate as a whole: delete what fails it, what the range made obsolete, and what repeats another owner. Docs that verify unchanged stay untouched; converging untouched docs is the job of `/llmdoc:prune`.
- **Account for growth.** Measure the tracked doc bytes before and after the run and report the delta. For each net addition, name the claim and what makes it expensive to reconstruct. An addition that cannot be justified this way is removed before the run ends.

## Scope exclusions

Some knowledge is real, useful, and still out of scope for llmdoc. Excluding it is a decision, not an omission: it is never recorded as a doc-gap.

### Developer environment and local run setup

Do not create or maintain documents that tell a developer how to set up, build, or launch the project on their own machine:

- toolchain locations and per-machine paths (SDK/JDK homes, package-manager settings files, credential stores)
- build / test / run command lines and their flag sets
- local launch configuration (environment variables, JVM or CLI flags, profile switches, local ports, config-server addresses)
- "getting started", "project setup", "how to run locally" guides under any name

Why: these values differ per machine and per developer preference. A tracked doc is therefore wrong for most readers, and it exerts standing pressure to converge on one person's setup instead of letting each developer configure their own. Every reader pays cold-start context for it; the reader who already has a working environment gets nothing back.

Where it belongs instead: the project's own `README`/`CONTRIBUTING` for the parts the team genuinely shares, and the developer's personal tooling (shell profile, IDE run configuration, personal agent skill) for the machine-specific parts. llmdoc references neither — a pointer is still a maintained claim.

Not excluded by this rule: architectural facts that build and deploy files happen to encode. The module graph and dependency direction, which configuration source is authoritative, what artifacts are produced, and deployment topology all remain in scope. Document the fact — "runtime configuration is loaded from X, not from in-repo resources" — never the procedure — "export Y and run Z".

## Doc roots and languages

A project normally has one doc root, `llmdoc/`. With a language setup (`.llmdoc.conf`, or mirror manifests `llmdoc-lang.sh resolve` discovers) it has one **primary** root (the truth, in the primary language, the only place knowledge is written, the sole owner of `state/` and `memory/`) and zero or more **mirrors**: derived translations at the same relative paths, written only by the translation step and tracked by content hash in `<mirror>/state/mirror.md`. Each person picks the root their sessions read with `LLMDOC_LANG`. The full contract (config, read-root resolution, translation rules, staleness states, sync triggers) is `languages.md`.

## Team baseline layer

A project may adopt a shared team baseline: a sibling repository of team-wide conventions, declared by `llmdoc/must/team-standards.md` through its machine-readable `- team-baseline-path: <path>` line. When a baseline is declared:

- the baseline is read-only input for every llmdoc workflow — never edit it from the project side, and never treat its relative-path references as dangling
- project llmdoc holds only project-specific facts and explicit deviations; team rules are referenced by relative path, never copied
- `reference/team-overrides.md` registers every deviation from the baseline, each with a currently-true reason; an unregistered deviation is a violation
- the fail-closed gate lives in `must/team-standards.md`: when the declared baseline entry is unreadable, code changes stop; read-only work continues with an explicit "team baseline not loaded" declaration

## Index responsibilities

`llmdoc/index.md` and `llmdoc/startup.md` must not duplicate each other.

Use this split:

- `llmdoc/index.md`: global map of the documentation system
- `llmdoc/startup.md`: startup reading order for recurring must-read docs

`llmdoc/index.md` should contain:

- the purpose of each top-level category
- the major documents or subsystem indexes available in each category
- routing hints for `must/`, `overview/`, `architecture/`, `guides/`, `reference/`, and `memory/`

`llmdoc/startup.md` should contain:

- only the startup reading order
- short escalation hints for what to read next

## Context budgets and monolith routing

The model-visible startup cost must remain bounded independently of the total number of llmdoc documents.

- Keep the root `index.md` as an L0 router. In a monolith, point it at subsystem indexes instead of listing every leaf document.
- Put L1 subsystem indexes beside the documents they route, for example `llmdoc/architecture/payments/index.md`.
- Load only the L1 index for the active subsystem, then only the leaf documents needed for the task.
- Do not add every subsystem index or leaf document to `startup.md`.
- Keep the UTF-8 size of `index.md` + `startup.md` + `must/` under 24 KiB by default. A project may set a stricter `LLMDOC_STARTUP_MAX_BYTES`; exceeding the budget is a maintenance signal, not permission to omit required invariants silently. With translated mirrors, the budget applies to each root separately: the same content takes a different number of bytes in each language.
- Prefer no more than about eight task documents at once. If more appear necessary, route again by responsibility or runtime flow.

The byte limit is a deterministic proxy rather than an exact model-token count. It exists to prevent unbounded growth across models and languages.

## Ownership

- `recorder` owns `llmdoc/index.md`, `llmdoc/startup.md`, all stable docs, and `memory/doc-gaps.md` — in the primary root only
- `translator` writes mirror docs; `scripts/llmdoc-lang.sh record` alone writes a mirror's `state/mirror.md`
- temporary investigation scratch stays in `.llmdoc-tmp/`

## Splitting rules

- One concept per document.
- One workflow per guide.
- One ownership boundary or invariant cluster per architecture doc.
- Put repeated startup knowledge in `must/`, not in `overview/`.
- In monoliths, add subsystem indexes instead of growing the root index into a leaf catalog.
- Triage process signals into stable-doc fixes or `memory/doc-gaps.md` entries; never into narrative memory files.
- Keep temporary investigation reports in `.llmdoc-tmp/`, not in `llmdoc/memory/`.

## Temporary Context Cache

`.llmdoc-tmp/` is deliberately outside stable llmdoc.

Use it for:

- investigator scratch reports under `.llmdoc-tmp/investigations/`
- hook logs or other local run artifacts
- temporary handoff notes that may help the current or next nearby session

Do not use it for:

- current-state snapshots that should be trusted by future users
- tracked project documentation
- entries in `llmdoc/index.md`
- doc-gap entries, which belong in `memory/doc-gaps.md`

Scratch reports may survive across sessions, but they are still temporary. Reuse them only after validating their recorded git revision, scope, and unresolved gaps against the current repository. If they are stale, delete or ignore them and investigate again.

## Recommended architecture slicing

Prefer slicing by responsibility, ownership, or runtime flow.

Good architecture doc families:

- request or command flow
- domain model and invariants
- persistence and data ownership
- external integrations
- async jobs and background processing
- frontend composition and state boundaries
- agent and workflow orchestration
