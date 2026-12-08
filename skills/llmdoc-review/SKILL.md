---
name: llmdoc-review
description: "Codex-native entry skill for reviewing a change set with the native code-quality pass plus an llmdoc/team-convention compliance pass. Use this when you want the /llmdoc:review workflow in Codex."
allowed-tools: Read, Glob, Grep, Bash
---

# llmdoc-review

This skill is the Codex-native equivalent of `/llmdoc:review`.

Use it when:

- a change set should be reviewed before commit, push, or merge
- the review must check llmdoc conventions and the team baseline, not only generic code quality
- you want rule-cited compliance findings instead of style opinions

The review has two layers:

1. **Native pass**: normal review judgment — correctness, concurrency, error handling, security, tests.
2. **Compliance pass**: check the change against project llmdoc conventions and, when present, the team baseline. Every compliance finding MUST cite the written rule it violates (file path + section, or a rule ID). A finding without a citation is a native finding or an opinion — never present an opinion as compliance.

The review is **read-only**: report findings; never edit code or docs.

The review is about the change set, not about the docs. It reads llmdoc only as the rule source. It does not judge whether llmdoc is up to date with the change, does not recommend `llmdoc-update`, and does not report doc defects; keeping docs current is the job of `llmdoc-update`.

Read scope flags from `$ARGUMENTS` / the user message:
`[--against REF] [--range A..B ...] [--commits SHA,SHA ...] [--staged] [--working-tree] [--brief]`

## Workflow

1. Load the `llmdoc` skill and perform the cold-start reads if not already done this session.
2. Resolve scope. Default: `git diff --name-status -M -C -z HEAD` plus untracked files. `--against REF` diffs `$(git merge-base REF HEAD)..HEAD` plus the working tree. Ranges parse exactly like `llmdoc-update` (rename/copy records carry two path tokens; reject merge commits in `--commits`). Read committed content at the range tip (`git show <tip>:<path>`), working-tree content from disk.
3. Resolve the rule set. Rules are read from the session's read root (a translated mirror for a mirror reader; see the `llmdoc` skill's `languages.md`), but citations always name the **primary** path; when a mirror doc is behind its primary, read the primary version.
   - project llmdoc: `must/` rules, `reference/` conventions, `architecture/` invariants, and the `guides/` mapped to touched subsystems via `must/doc-routing.md` and `llmdoc/index.md`. When the routing table carries code-path globs, resolve touched subsystems deterministically: a row applies when any changed path matches one of its globs (`git diff --name-only ... -- ":(glob)<glob>"`)
   - team baseline: declared when `llmdoc/must/team-standards.md` exists AND carries the machine-readable `- team-baseline-path:` line. When declared, read the conventions and checklists relevant to the diff. Declared but unreadable → continue (read-only), but the report MUST open with a "team baseline not loaded" declaration and mark the compliance pass incomplete; never reconstruct team rules from memory. File present but line missing → malformed declaration: say so in the opening line of the report and mark the compliance pass incomplete the same way.
   - override registry (`reference/team-overrides.md`, when present): a registered deviation suppresses the corresponding baseline finding; verify its recorded reason is still true and report a `stale-override` finding when it is not. An unregistered deviation is always a violation, even when existing code deviates the same way.
4. Run the passes in order: native → compliance (rule-cited) → checklist (per applicable item ID: pass / fail / not-applicable). There is no doc pass: changed files under a doc root (the primary, a translated mirror) are not review targets.
5. Report: verdict summary and exactly one result state first — `success` (all passes ran on the resolved rule set), `incomplete` (a declared baseline was not loaded or the declaration is malformed), or `failed` (see the `llmdoc` skill's `operating-protocol.md`) — with the baseline-not-loaded or malformed-declaration statement when applicable, then Native findings (`N1, N2, …`), Compliance findings (`C1, C2, …`, including `stale-override`), and Checklist results (per item ID). Each finding follows the detail contract in step 6 (or one line per finding under `--brief`). IDs are report-unique so follow-ups like "fix C2" are unambiguous — numbered in severity order, per-report, not stable across runs. State empty sections explicitly.
6. Finding detail contract. Findings are the deliverable: brevity, concise-output, or terse-style preferences apply to the verdict summary and section framing ONLY, never to a finding's content. Unless `--brief` was passed, every `N`/`C` finding carries — **Header**: ID · severity · `file:line` · one-line title; **Evidence**: the offending code quoted from the reviewed content (plus the quoted rule text for compliance findings); **Scenario**: the concrete input/state/sequence that triggers it and the resulting wrong behavior (or, for compliance, what the code does versus what the rule requires); **Impact**: who or what is affected and how likely/severe; **Fix**: a concrete code snippet or exact edit, recommending one when several are viable. A finding with no concrete scenario is downgraded to an explicit `note` or dropped; one missing evidence or a fix is completed before reporting. `--brief` collapses each finding to one line (ID, severity, `file:line`, what, fix) but never drops a compliance citation.

## Invariants

- Review never edits files; it only reports.
- Review never reports on llmdoc freshness: no "docs not updated" notice, no `llmdoc-update` recommendation, no doc-defect list.
- Compliance findings without a rule citation are invalid — recategorize or drop.
- A registered override is not a violation; a stale override reason is.
- An unreadable declared baseline never silently downgrades the review.
- Output-style brevity never strips finding detail; only `--brief` does.
