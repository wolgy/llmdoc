# Doc Routing

## Subsystem Routing

| Subsystem | Code paths | Docs |
|---|---|---|
| init & team-init workflows | `commands/init.md` `commands/team-init.md` `skills/llmdoc-init/**` `skills/llmdoc-team-init/**` | `llmdoc/architecture/init-investigation-orchestration.md`, `llmdoc/guides/updating-init-investigation-depth.md` |
| update workflow | `commands/update.md` `skills/llmdoc-update/**` | `llmdoc/architecture/update-orchestration.md`, `llmdoc/guides/updating-update-workflow.md` |
| review workflow | `commands/review.md` `skills/llmdoc-review/**` | `llmdoc/reference/repo-surfaces.md` |
| prune workflow | `commands/prune.md` `skills/llmdoc-prune/**` | `llmdoc/reference/repo-surfaces.md` |
| languages & translate | `commands/translate.md` `skills/llmdoc-translate/**` `skills/llmdoc/references/languages.md` `skills/llmdoc/scripts/llmdoc-lang.sh` `agents/translator.md` `.codex/agents/llmdoc-translator.toml` | `llmdoc/reference/repo-surfaces.md`, `llmdoc/architecture/context-lifecycle.md` |
| lifecycle & hooks | `hooks/**` `skills/llmdoc/templates/**` `skills/llmdoc/references/codex-cli-hooks.md` | `llmdoc/architecture/context-lifecycle.md`, `llmdoc/guides/updating-lifecycle-hooks.md` |
| shared skill core | `skills/llmdoc/SKILL.md` `skills/llmdoc/references/*.md` | `llmdoc/reference/repo-surfaces.md`, `llmdoc/overview/project-overview.md` |
| internal agents | `agents/**` | `llmdoc/reference/repo-surfaces.md` |
| public surface & manifests | `README*.md` `.claude-plugin/**` | `llmdoc/overview/project-overview.md`, `llmdoc/reference/repo-surfaces.md` |

## Read Next By Task
- For `/llmdoc:init` changes: read `llmdoc/architecture/init-investigation-orchestration.md` and `llmdoc/guides/updating-init-investigation-depth.md`.
- For `/llmdoc:team-init` changes: read `commands/team-init.md` and keep `skills/llmdoc-team-init/SKILL.md` mirrored; the base init contract stays in `commands/init.md`.
- For `/llmdoc:update` changes: read `llmdoc/architecture/update-orchestration.md` and `llmdoc/guides/updating-update-workflow.md`.
- For `/llmdoc:review` changes: read `commands/review.md` and keep `skills/llmdoc-review/SKILL.md` mirrored, the same way update keeps its Codex skill aligned.
- For `/llmdoc:prune` changes: read `commands/prune.md` and keep `skills/llmdoc-prune/SKILL.md` mirrored; removal criteria live in the skill's `doc-structure.md` (stable knowledge gate, scope exclusions).
- For multi-language / `/llmdoc:translate` changes: read `skills/llmdoc/references/languages.md` (the contract) and keep `commands/translate.md` ↔ `skills/llmdoc-translate/SKILL.md` and `agents/translator.md` ↔ `.codex/agents/llmdoc-translator.toml` mirrored; behavior lives in `skills/llmdoc/scripts/llmdoc-lang.sh`, and `skills/llmdoc/scripts/verify-lifecycle-hooks.sh` carries its fixture test.
- For lifecycle, compaction, or Codex hook changes: read `llmdoc/architecture/context-lifecycle.md` and `llmdoc/guides/updating-lifecycle-hooks.md`.
- For public interface or repo layout changes: read `llmdoc/overview/project-overview.md` and `llmdoc/reference/repo-surfaces.md`.
- For repeated workflow mistakes or regressions: check `llmdoc/memory/doc-gaps.md` for a matching open gap, then the relevant guide.

## Escalation Hints
- If the question is about why a workflow exists, prefer `overview/` and `architecture/`.
- If the question is about how to execute a recurring maintenance task, prefer `guides/`.
- If the question is about stable filenames, commands, or config surfaces, prefer `reference/`.
