# Languages: Primary Doc Root and Translated Mirrors

A project may keep its llmdoc in one language and publish translated copies for readers who work in another language. This reference is the contract; every workflow defers to it. Projects without `.llmdoc.conf` are unaffected: their single doc root is `llmdoc/`.

## Model

- **Primary**: the one doc root that holds the truth. Every knowledge edit (`init`, `update`, `prune --apply`) is written here, in the primary language. It alone owns `state/` (the commit watermark) and `memory/` (`doc-gaps.md`).
- **Mirror**: a derived translation of the primary, in its own directory. Only the translation step writes it. A mirror never holds a fact its primary lacks, and a hand edit to a mirror is a defect to report, not knowledge to keep.
- **Read root**: the directory one session reads. It is a per-person choice. It never changes where writes go.

Why only one direction: two editable copies of the same facts drift apart with no referee. Deriving mirrors from the primary keeps every claim checkable against one source, and content hashes make mirror freshness a deterministic fact instead of a judgment.

## Configuration: `.llmdoc.conf` (repository root, tracked or local)

```
# llmdoc language configuration
primary: llmdoc zh-CN          # <dir> <lang>  — exactly one
mirror: llmdoc-en en           # <dir> <lang> [auto|manual|off]  — zero or more
mirror: llmdoc-ja ja manual
sync: auto                     # default sync for mirrors without their own value
default-read: zh-CN            # language a session reads when LLMDOC_LANG is unset
```

- `primary`: the doc root and its language tag (free-form, e.g. `zh-CN`, `en`, `ja`). Any language can be primary. Without the line, the primary is `llmdoc` with no declared language.
- `mirror`: one line per translated copy. Each mirror directory must differ from the primary, must not nest inside it (or contain it), and must not repeat the primary language.
- `sync`:
  - `auto`: `/llmdoc:update` refreshes the mirror at the end of every run that changed primary docs.
  - `manual`: only `/llmdoc:translate` refreshes it; sessions are told how far it lags.
  - `off`: never refreshed and never reported, unless `/llmdoc:translate` names it explicitly.
- `default-read`: the language sessions read when the reader sets nothing. Defaults to the primary language.
- Paths are repository-root-relative with no spaces and no `..`. `#` starts a comment.
- No `mirror` line means no translation at all. Deleting the file restores the single-root behavior.

`.llmdoc.conf` is configuration, not knowledge: never index it, never add it to `startup.md` or `must/`. `init`/`team-init` write it when the user asks for a language setup; afterwards humans edit it.

The file may be committed or kept untracked (git-ignored, per person). Either works, because every recorded mirror also describes itself: its manifest header (`<mirror>/state/mirror.md`) names the source root, the source language, the mirror language, and the sync mode. Without `.llmdoc.conf`, the helper discovers mirrors from those manifests in top-level directories (`config=discovered`), so drift checks, the update loop-breaker, `auto` refresh, and `LLMDOC_LANG` behave the same for every teammate. The config is needed only to declare a mirror before its first translation, to change a mirror's sync mode (re-record afterwards), or to set `default-read`. When it exists, it wins over the manifests.

Linked worktrees: git does not copy an ignored file into a new worktree (agent isolation, `git worktree add`). When the worktree has no `.llmdoc.conf` and its branch does not track one, the helper reads the main worktree's copy if that copy is untracked, and `resolve` prints `config_from=<main worktree>`. A borrowed config is read-only: never write or create it from a linked worktree; edit it in the main worktree, or create a local `.llmdoc.conf` in the linked worktree, which then wins. A tracked config is branch content and is never borrowed.

## Read root: `LLMDOC_LANG` (per person, untracked)

Which language a person's sessions read is a personal choice, like any other machine-local setting. Set it outside the repository:

- Claude Code: `.claude/settings.local.json` → `{"env": {"LLMDOC_LANG": "en"}}`
- Codex or any shell: `export LLMDOC_LANG=en` in the shell profile

Resolution (case-insensitive language match):

1. `LLMDOC_LANG`, else `default-read`, else the primary.
2. Primary language → the primary.
3. A configured mirror whose `index.md` exists → that mirror.
4. A configured mirror not generated yet, or a language with no mirror → the primary, with a one-line note in the SessionStart message.

The SessionStart hook resolves the read root and names it in every lifecycle message. **The directory that message names is the read root for the whole session**: wherever an llmdoc contract says "read `llmdoc/index.md`" or "grep `llmdoc/`", a mirror reader uses the mirror directory instead.

## Write rules

- `recorder` writes only the primary, in the primary language, whatever the session's read root is. Before editing a doc, read the primary version of it, never the mirror.
- Only `translator` writes mirror docs. Only the translation step (inside `/llmdoc:translate` or `/llmdoc:update`) writes a mirror's manifest `<mirror>/state/mirror.md`, and it does so through the helper script.
- `worker` and `investigator` never write any doc root.
- Citations in reports (review findings, doc-gaps entries, update reports) name primary paths, so a finding means the same thing to every reader.

## What is mirrored

Every file under the primary except `state/` and `memory/`, at the same relative path. Markdown files are translated; any other file is copied verbatim. A mirror has no `memory/` directory; its `state/` holds only `mirror.md`.

## Mirror manifest and staleness

`<mirror>/state/mirror.md` has a header (`- source:`, `- source-lang:`, `- lang:`, `- sync:`, copied from the configuration at record time) and records, for each mirrored path, the git blob hash of the primary file it was translated from and of the mirror file as written. `llmdoc-lang.sh status <mirror>` compares these hashes with the files on disk:

| State | Meaning | Action |
|---|---|---|
| `ok` | Source and mirror unchanged since recording | none |
| `missing` | Source exists, mirror file does not | translate |
| `stale` | Source changed since recording | translate |
| `edited` | Mirror changed by hand, source unchanged | report; restore by retranslating only on request |
| `stale-edited` | Both changed | report; retranslate only on request (the hand edit is lost) |
| `orphan` | Mirror file whose source is gone | delete the mirror file, then record it |

Staleness is a content fact, not a commit fact: a mirror has no watermark of its own, and the helper needs git only for hashing (`git hash-object`, which applies the repository's line-ending normalization).

A mirror reader is never sent to a stale translation. The SessionStart message lists the mirror docs behind the primary and tells the reader to read the primary version of those paths.

## Translation rules

A mirror is a **dense, faithful** rendering, not a word-for-word one. Every fact survives; the wording is as short as the target language allows. Agents read these docs at every cold start, so each byte costs every session.

Keep every fact:

- every claim, condition, exception, and list item; nothing merged away, nothing added
- qualifiers and negations exactly as strong as the source (only / never / always / must / should / not / unless / same-period); a hedge stays a hedge (`code inference`, `pending confirmation`, `known deviation`). Compression most often loses these: a scope line ("this doc covers only X") keeps its "only", an expected baseline keeps its "should", and an arrow or colon never stands in for "must"
- every number as digits (error codes, state values, limits, counts, dates), never spelled out
- causal and ordering words that carry meaning (because, before, then, otherwise)

Write it densely:

- technical register: drop filler, connective padding, and restated subjects; prefer a noun phrase or fragment to a full sentence when nothing is lost; use `→`, `/`, `=`, `≠` where the source does or where they replace a clause
- headings: short noun phrases
- no explanatory additions; pick words that cannot be misread in the domain (a determination is a "check", not a "test"; a sequence is a "sequence", not an "order", in an order domain)
- literal strings stay in the source language, verbatim, followed by a short gloss in parentheses: log text, UI text, error and response messages, and keys into files that are not mirrored (a `memory/doc-gaps.md` entry title). Readers and tools match on these exact strings
- an inline code span that contains source-language text stays verbatim and gets a short gloss in parentheses right after it, so a reader of the mirror language can parse it
- otherwise keep the original-language term in parentheses only when readers grep for it; not for ordinary domain terms
- reuse the mirror's established translation for every recurring term

Keep these exactly as they are:

- file and directory names, link targets, anchors, and URLs
- code, identifiers, and glob patterns in code blocks and inline code (the routing table's `Code paths` column above all); an inline code span that contains source-language text stays verbatim too. Natural-language comments and annotations inside a code block (a `#` comment, a note beside a directory tree) are prose: translate them and keep the code on the same line unchanged
- machine-readable lines such as `- team-baseline-path: <path>` (the key and the value)
- markdown structure: the same headings, list nesting, table rows and columns, and code fences in the same order
- result-state words (`success`, `incomplete`, …), category names (`must/`, `guides/`, …), and command names

Rewrite these:

- doc-root path tokens: `<primary>/x` becomes `<mirror>/x`, except under `state/` and `memory/`, which keep pointing at the primary because they are not mirrored
- relative links into `state/` or `memory/`: point them at the primary file (for example `../memory/doc-gaps.md` from `<mirror>/must/a.md` becomes `../../<primary>/memory/doc-gaps.md`)

Leave untouched any path outside the primary, such as a team baseline (`../<baseline>/...`) or another repository's docs quoted in a code span. The baseline's language is chosen by its own checkout, not by this mirror.

A doc's H1 translates that doc's own H1; link text naming another doc translates the link text. Section references across docs (`§<heading>`, or a link anchor to a heading) must match the target doc's heading in the mirror. When the target's mirror file already exists, copy its heading text; otherwise translate the heading and report the pair, so the orchestrator can pass it to later batches as a glossary entry and check the references once all files are written. When retranslating a file, keep its existing mirror headings where the source heading is unchanged, since other docs reference them.

`llmdoc-lang.sh lint <mirror> <path>...` checks the mechanical part of these rules: fence, heading, and table-row counts; machine-readable `- key:` lines; links that resolve in the source must resolve in the mirror (errors); inline code spans that did not survive verbatim, CJK text in an inline code span with no parenthesized gloss after it (a span starting with the primary root passes either verbatim or rewritten, since it may quote another repository's docs), and numbers in source prose missing from the mirror (warnings). A file that fails lint is not recorded. Lint cannot see a dropped qualifier or a merged claim; density never excuses one.

## Sync triggers

- `/llmdoc:update`: after the primary is written (and after the watermark step, whether or not the watermark moved), refresh every `auto` mirror. Stale and missing files are translated, orphans deleted, and the manifest recorded. Hand-edited files are reported, not overwritten. When more than about 20 files need translation, stop and ask, or hand off to `/llmdoc:translate`. `--no-translate` skips the refresh for one run.
- `/llmdoc:translate`: explicit refresh for any mirror (including `manual` and `off` ones when named), first-time generation, `--full` retranslation, and repair. Report-first with `--dry-run`.
- `/llmdoc:init` / `/llmdoc:team-init`: after the primary is generated, generate `auto` mirrors through the translate workflow.

A failed or partial mirror refresh never undoes or blocks the primary update. It is reported; the next refresh picks up the remainder because staleness is recomputed from hashes.

## Interaction with other workflows

- Change detection: every "is there source work?" diff excludes all doc roots and `.llmdoc.conf` (`llmdoc-lang.sh pathspecs`). A translation commit is doc-only and is fast-forwarded by the update loop-breaker like any other doc commit.
- Startup budget: measured per read root. Text length differs by language, so check the budget of each mirror as well as the primary.
- `/llmdoc:review`: rule sources are read from the read root, but findings cite primary paths. Review does not check mirrors; a hand-edited mirror file is reported by `/llmdoc:translate` and `/llmdoc:prune`.
- `/llmdoc:prune`: reports `edited`, `stale-edited`, and `orphan` mirror files, plus mirrors that are not generated. It never edits a mirror; applying a prune changes the primary and leaves the mirror refresh to the sync triggers.

## Changing the primary language

There is no in-place switch. To promote a mirror: bring it fully up to date, swap the `primary` and `mirror` lines (the old primary becomes a mirror), move `state/` and `memory/` into the new primary, delete the new mirror's `state/mirror.md`, and run `/llmdoc:translate --full` for the demoted root. Treat this as a reviewed, one-off migration commit.

## Helper script

`scripts/llmdoc-lang.sh` (in this skill) holds every deterministic step. Run it from the project root, or pass `-C <project-root>`:

- `resolve`: prints the config state (`present`, `discovered` from manifests, or `absent`), `config_from` when the config is borrowed from the main worktree, primary, read root, a note, and the mirror list as `key=value` lines
- `pathspecs`: git exclude pathspecs for every doc root and `.llmdoc.conf`
- `status <mirror>`: one `<state> <path>` line per mirrorable path
- `record <mirror> <path>...`: records blobs after translation; refuses a path whose mirror file is missing, or an orphan whose mirror file still exists
- `lint <mirror> <path>...`: the structural check above
