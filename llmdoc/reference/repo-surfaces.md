# Repo Surfaces Reference

## Scope
- Stable lookup facts for the main files that define this repository's public workflow and Codex integration surfaces.

## Stable Facts
- `commands/init.md`: Contract for initializing or re-bootstrapping llmdoc.
- `commands/team-init.md`: Contract for initializing or retrofitting llmdoc under a shared team baseline; asks the user for the baseline's sibling location (fail-closed, no guessing) and layers team wiring on top of the standard init contract.
- `commands/update.md`: Contract for selecting an update mode and keeping tracked stable docs current.
- `commands/review.md`: Contract for the two-layer change-set review — native pass plus rule-cited llmdoc/team-convention compliance pass; read-only.
- `commands/prune.md`: Contract for the report-first convergence pass — duplicates, fragments, reconstructable content, orphans, dead routing rows, startup budget; applies only with `--apply` or explicit confirmation.
- `commands/translate.md`: Contract for generating or refreshing translated doc mirrors from the primary root — hash-based staleness, `translator` dispatch, structural lint, manifest record; report-first with `--dry-run`.
- `skills/llmdoc/SKILL.md`: Core operating skill for llmdoc projects.
- `skills/llmdoc/references/languages.md`: Multi-language contract — `.llmdoc.conf` (one primary root, optional translated mirrors; tracked or local, since recorded mirrors are discovered from their manifests and linked worktrees borrow the main worktree's untracked copy), dense-faithful translation rules, per-person `LLMDOC_LANG` read root, write-only-to-primary rule, translation rules, staleness states, sync triggers.
- `skills/llmdoc/scripts/llmdoc-lang.sh`: Deterministic helper shared by the hooks and workflows — `resolve`, `pathspecs`, `status`, `record`, `lint`.
- `skills/llmdoc-init/SKILL.md`, `skills/llmdoc-team-init/SKILL.md`, `skills/llmdoc-update/SKILL.md`, `skills/llmdoc-review/SKILL.md`, `skills/llmdoc-prune/SKILL.md`, and `skills/llmdoc-translate/SKILL.md`: Codex-native helper entry skills that mirror `/llmdoc:init`, `/llmdoc:team-init`, `/llmdoc:update`, `/llmdoc:review`, `/llmdoc:prune`, and `/llmdoc:translate`.
- `hooks/hooks.json`: Bundled plugin hook surface for lifecycle-aware Codex `SessionStart`.
- `skills/llmdoc/templates/session-start.sh`: Emits cold-start, resume, and compact-reentry startup guidance plus startup-pack fingerprint and byte-budget signals; with `.llmdoc.conf` it resolves the read root and adds the language line (write-to-primary rule, stale mirror docs, mirror lag). Without the config its output is unchanged.
- `skills/llmdoc/templates/codex-hooks.json`, `skills/llmdoc/templates/compact-prompt.md`, and `skills/llmdoc/templates/stop.sh`: Installable lifecycle templates; compact-prompt and `Stop` remain opt-in.
- `skills/llmdoc/scripts/verify-lifecycle-hooks.sh`: Verifier for matcher separation, compact no-reload behavior, and stable startup-pack fingerprinting.
- `agents/investigator.md`, `agents/worker.md`, `agents/recorder.md`, `agents/translator.md`: Claude-style role prompts for the internal workflow; `translator` is the only writer of mirror docs.
- `.codex/config.toml`: Codex-wide agent fan-out and depth limits for this repository.
- `.codex/agents/*.toml`: Project-scoped Codex custom agents.
- `.codex-plugin/plugin.json` and `.claude-plugin/plugin.json`: Plugin metadata for Codex and Claude Code.
- `README.md` and `README.zh-CN.md`: Public summaries that should reflect actual workflow behavior, not aspirational behavior.
- `llmdoc/state/sync.md`: Tracked, machine-managed commit watermark (`watermark-commit`) recording the last source commit reflected in `llmdoc/`. It is state, not knowledge: `recorder` is its sole writer, and it is never indexed or added to `startup.md`/`must/`. Seeded at init; advanced only as the terminal step of a successful `/llmdoc:update`.

## Sources of Truth
- `README.md` (`Public Surface`): English user-facing contract.
- `README.zh-CN.md` (`公开接口`): Chinese user-facing contract.
- `commands/init.md` (`/llmdoc:init`): Init workflow source of truth.
- `commands/team-init.md` (`/llmdoc:team-init`): Team-baseline init/retrofit source of truth.
- `commands/update.md` (`/llmdoc:update`): Update workflow source of truth.
- `commands/review.md` (`/llmdoc:review`): Review workflow source of truth.
- `commands/translate.md` (`/llmdoc:translate`): Mirror generation/refresh source of truth.
- `skills/llmdoc/references/languages.md` (`Languages`): Primary/mirror model, config format, and translation-rule source of truth.
- `hooks/hooks.json` (`bundled SessionStart`): Runtime matcher and command source of truth for the plugin-shipped hook.
- `skills/llmdoc/templates/session-start.sh` (`lifecycle payload`): Startup-pack fingerprint, byte-budget, and lifecycle-specific re-entry wording source of truth.
- `llmdoc/architecture/update-orchestration.md` (`/llmdoc:update` design): Update mode, commit-watermark model, and knowledge-layer source of truth.
- `llmdoc/architecture/context-lifecycle.md` (`llmdoc re-entry design`): Cold-start, resume, compact-reentry, and startup-pack routing invariants.
- `llmdoc/state/sync.md` (`watermark-commit`): Machine-managed change-detection anchor; not a knowledge source of truth.
- `.codex/config.toml` (`[agents]`): Codex runtime limit source of truth.
