# Operating Protocol

## Lifecycle modes

Distinguish three modes:

- **Cold start** (`startup` or `clear`): load the core skill and startup pack once.
- **Resume**: reuse a valid preserved state; otherwise fall back to one cold start.
- **Compact re-entry**: continue the same task from the compact summary. Compaction alone never triggers a full llmdoc reload.

## Cold-start reads

The read root is the doc directory the SessionStart message names: `llmdoc/` by default, or a translated mirror chosen through `LLMDOC_LANG` (see `languages.md`). Below, `llmdoc/` means the read root for reads. Knowledge writes always go to the primary root.

On a cold start, if `llmdoc/` exists:

1. Read `llmdoc/index.md`.
2. Read `llmdoc/startup.md` when it exists.
3. Read the MUST files listed there, in order.
4. Proactively read task-relevant `guides/` before planning or editing.
5. Read the remaining task-relevant docs from `overview/`, `architecture/`, and `reference/`.

Why:

- startup reads give the minimum common context
- proactive guide reads reduce avoidable implementation mistakes

The cold-start package must stay bounded as the repository grows. Treat `index.md` as a top-level router, not an inventory of every leaf document, and keep `startup.md` plus `must/` small enough to load once without crowding out task work.

## Retrieval routing gate

Apply this gate before the first broad exploration of the session, and again each time the work enters a new subsystem. Pick exactly ONE entry point matching the intent — these are alternatives, not a sequence:

- Concept, contract, term, or "where is X?" → search tracked docs (`grep -ri <term> llmdoc/`).
- Context for concrete source files in hand → reverse-look them up through the routing map in `must/doc-routing.md` (code-path globs → owning docs).
- Cold start or unclear scope → `llmdoc/index.md` (then the subsystem index it routes to).
- Known topic or category → the matching subsystem index or category directory.
- Documents already identified → read them directly.

Once llmdoc has narrowed the working set, switch to native tools for exact source text, line numbers, test behavior, counts, and git state. Do not keep re-querying docs for facts the repository answers authoritatively.

## Workflow result states

Every explicit llmdoc workflow (`init`, `team-init`, `update`, `review`, `prune`) ends by reporting exactly ONE result state:

- `success`: the workflow completed and its outputs hold.
- `no_change`: the workflow ran and correctly determined nothing needed doing.
- `dry_run`: a report-only pass; nothing was modified by design.
- `incomplete`: the workflow stopped with acknowledged gaps (degraded inputs, unmet acceptance, missing baseline); state what is missing.
- `failed`: the workflow could not complete; state why.

Never blend states ("mostly done") and never upgrade `incomplete` to `success` by silently narrowing the goal.

## Re-entry rules

After compact re-entry, trust the compact summary and its `LLMDOC_STATE`. Do not re-read the core skill, `index.md`, `startup.md`, MUST docs, or already-loaded task docs just because context was compacted.

The compact state should preserve only:

- startup-pack fingerprint when available
- active goal and exact next action
- loaded document paths and task-critical invariants
- decisions, changed files, validation status, and unresolved risks

Do not copy full document bodies into the state.

Re-read the smallest relevant document set before broad code search only when:

- entering a new subsystem
- the preserved startup fingerprint differs from the current one
- a relevant document changed
- the compact state lacks a fact required for the next action
- seeing conflicting evidence
- hitting a failed command or test
- needing stronger confidence before editing
- seeing a related guide that might improve quality

If refresh is needed, start with the named task document or subsystem index. Fall back to the complete cold-start package only when required invariants cannot otherwise be recovered.

## Collaboration

Before planning or editing non-trivial code, the main assistant should actively synchronize with the user unless the request is trivial and unambiguous.

Do this by default:

1. State the current understanding of the task.
2. Surface the main assumptions, risks, or tradeoffs.
3. Ask focused questions when scope, intent, or constraints are unclear.
4. Discuss the likely approach before writing non-trivial code or restructuring docs.

This collaboration rule is for the coordinating assistant, not for execution-only worker subagents.

## Code reference policy

Default to file or symbol granularity:

`path/to/file.ext` (`SymbolName`): Brief description.

Add line numbers only when needed to prove a disputed, subtle, or non-obvious behavior.
