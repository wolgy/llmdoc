---
description: "Review a change set with the native code-quality pass plus an llmdoc/team-convention compliance pass, producing rule-cited findings."
argument-hint: "[--against REF] [--range A..B ...] [--commits SHA,SHA ...] [--staged] [--working-tree] [--brief]"
---

# /llmdoc:review

Use this command to review a change set in an llmdoc-enabled project.

The review has two layers, and the second is what this command adds over a plain review:

1. **Native pass**: normal review judgment — correctness, concurrency, error handling, security, test coverage. Not constrained to written rules.
2. **Compliance pass**: check the change against the project's llmdoc conventions and, when present, the team baseline. Every compliance finding MUST cite the written rule it violates (file path + section, or a rule ID such as `T1`). A finding that cannot cite a written rule is a native finding or an opinion — never present an opinion as compliance.

Before executing, load the `llmdoc` skill and perform the cold-start reads if not already done this session.

This command is **read-only**: report findings; never edit code or docs during review. Doc defects discovered here are handed to `/llmdoc:update` signal triage, not fixed inline.

## Scope Resolution

Default scope: uncommitted work — `git diff --name-status -M -C -z HEAD` plus untracked files (`git ls-files --others --exclude-standard`).

- `--against REF`: review the branch — diff `$(git merge-base REF HEAD)..HEAD` so upstream commits are excluded, folding in the working tree.
- `--range A..B` (repeatable) / `--commits SHA,…`: explicit ranges, parsed exactly like `/llmdoc:update` (rename/copy records carry two path tokens; reject merge commits in `--commits`).
- `--staged` / `--working-tree`: restrict to the staged set or the full working tree.
- `--brief`: opt into the compact report — one line per finding (ID, severity, `file:line`, what, fix). Without this flag the full Finding Detail Contract below applies.

Read committed-range file content at the range tip (`git show <tip>:<path>`); read working-tree files from disk. In a non-git project, review the files the user names.

## Rule Sources (compliance pass)

Resolve the applicable rule set before reading the diff in depth. Rules are read from the session's read root (a translated mirror for a mirror reader; see the skill's `languages.md`). Citations always name the **primary** path, so a finding means the same thing to every reader. When a mirror doc is behind its primary, read the primary version of that doc.

1. **Project llmdoc**: `must/` rules, `reference/` conventions, `architecture/` invariants, and the `guides/` mapped to the touched subsystems via `must/doc-routing.md` and `llmdoc/index.md`. When the routing table carries code-path globs, resolve the touched subsystems deterministically: a routing row applies when any changed path matches one of its globs (`git diff --name-only ... -- ":(glob)<glob>"`).
2. **Team baseline**. A baseline is declared when `llmdoc/must/team-standards.md` exists AND carries the machine-readable `- team-baseline-path:` line. When declared, read the baseline conventions and checklists relevant to the diff.
   - Baseline declared but unreadable: the review may continue (it is read-only), but the report MUST open with a "team baseline not loaded" declaration, and the compliance pass MUST be marked incomplete. Never reconstruct team rules from memory.
   - `team-standards.md` exists but the declaration line is missing: treat it as a malformed declaration — report it as a doc defect under Doc impact, and mark the compliance pass incomplete the same way.
3. **Override registry** (`reference/team-overrides.md`, when present): a registered deviation SUPPRESSES the corresponding baseline-rule finding — do not report it as a violation. Instead verify that the recorded reason is still a true fact about the repository; if it no longer holds, report a `stale-override` finding citing the registry row.

An unregistered deviation from a baseline rule is always a violation finding, even when the project's existing code deviates the same way — cite the rule and note the precedent separately.

## Review Passes

Run in order; later passes reuse earlier evidence:

1. **Native pass** over the diff: bugs, correctness, concurrency, error handling, security, tests. Normal judgment.
2. **Compliance pass**: for each changed file, check the resolved rule set. Cite every finding (`<rule file> §<section>` or rule ID). Do not flag rules that plainly do not apply to the touched code.
3. **Checklist pass**: when domain or otherwise gated code changed and an applicable checklist exists (team change checklist, project-specific checklist items), evaluate each applicable item and report pass / fail / not-applicable per item ID.
4. **Doc-impact pass**: does the change contradict a stable llmdoc claim, or introduce knowledge worth persisting? Report whether `/llmdoc:update` is warranted and name the impacted docs. Doc defects found while reviewing are reported here as triage input, not fixed. With `.llmdoc.conf`, a change set that edits a translated mirror without the matching primary edit is a doc-impact signal: mirrors are derived, so the fact belongs in the primary and the mirror edit will be reported as hand-edited.

## Output

Open with the verdict summary and exactly one result state (see the skill's `operating-protocol.md`): `success` (all passes ran on the resolved rule set), `incomplete` (a declared baseline was not loaded or the declaration is malformed — the compliance pass is marked incomplete), or `failed`. Include the baseline-not-loaded declaration when applicable, then:

- **Native findings**: `N1, N2, …` — each in the Finding Detail Contract format below.
- **Compliance findings**: `C1, C2, …` — each in the Finding Detail Contract format below, with the violated rule citation. Include `stale-override` findings here; they share the `C` sequence.
- **Checklist results**: per item ID — pass / fail / not-applicable, with one-line evidence for fail.
- **Doc impact**: whether to run `/llmdoc:update`, impacted docs, and doc-defect signals numbered `D1, D2, …` to carry into its triage.

Every finding carries a report-unique ID so follow-up requests ("fix C2", "explain N3") are unambiguous. Number in severity order within each section; IDs are per-report, not stable across runs.

### Finding Detail Contract

Findings are the deliverable of a review. Brevity, concise-output, or terse-style preferences (output styles, project instructions) apply to the verdict summary and section framing ONLY — never to the content of a finding. Unless `--brief` was passed, every `N` and `C` finding carries all of:

- **Header**: ID · severity · `file:line` (or line range) · one-line title.
- **Evidence**: the offending code quoted from the reviewed content (the few lines that matter), not just a location. For compliance findings, also quote the violated rule text alongside its citation.
- **Scenario**: the concrete input, state, or sequence that triggers the problem and the resulting wrong behavior (crash, wrong value, data loss, leak, rule deviation). For compliance findings, what the code does versus what the rule requires.
- **Impact**: who or what is affected and how likely or severe it is.
- **Fix**: a concrete change — a code snippet or an exact edit — not "consider handling X". When several fixes are viable, recommend one.

A finding that cannot state a concrete scenario is not a finding: downgrade it to a `note`-severity item that says so explicitly, or drop it. A finding missing evidence or a fix is incomplete — complete it before reporting. `--brief` collapses each finding to one line but never drops the citation of a compliance finding.

Rank findings by severity within each section. When a section is empty, state that explicitly — an empty compliance section with a loaded baseline is a meaningful result, an empty one with an unloaded baseline is not.

## Invariants

- Review never edits files; it only reports.
- Compliance findings without a rule citation are invalid — recategorize or drop them.
- A registered override is not a violation; a stale override reason is.
- An unreadable declared baseline never silently downgrades the review: the gap is stated in the opening line.
- Output-style brevity never strips finding detail; only `--brief` does.
