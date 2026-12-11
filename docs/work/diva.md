# diva — design, implement, verify, autoland

**Status:** building

## Goal

One plugin that takes a feature from idea to merged PR: `/diva:design` writes a
plan, `/diva:implement` builds it, `/diva:verify` proves it on a running stack,
`/diva:autoland` lands it. The core is generic and public; each repository
tunes it with adapter files under `.claude/diva/`.

## Origin

The first three skills grew inside one product repository, where they depended
on that repository's paths, docs rules, reviewer agents, and local-stack
runbook, and `implement` depended on a methodology plugin teammates could not
install. `autoland` already lived here as its own plugin. A section-by-section
count put roughly 20–25% of `design` and `implement`, and 55–60% of `verify`,
as repository-specific; the rest was a general loop worth sharing.

## Structure

```
plugins/diva/
  .claude-plugin/plugin.json
  scripts/load-adapter.sh      # prints common.md + <skill>.md, or common.md + a file list for init; always exits 0
  shared/decision-tiers.md     # four decision tiers, clarification loop, judgement log
  shared/adapters.md           # adapter contract: sections, precedence, defaults
  templates/*.md               # copyable adapter skeletons
  skills/{design,implement,verify,autoland,init}/SKILL.md
```

## Operator decisions

- The standalone `autoland` plugin is removed; autoland lives only in diva
  (`/diva:autoland`). Installs of `autoland@plugboard` move to `diva@plugboard`.
- A repo without adapters runs on stated defaults; `/diva:init` drafts adapters
  for the operator to confirm.
- Skills name the next step and never run it. This keeps the human gates — the
  operator marking a plan `ready`, and reading verify's verdict — in front of
  autoland's no-approval merge.
- Every adapter path follows the plugboard-wide convention
  `.claude/<plugin>/common.md` + `.claude/<plugin>/<skill>.md`.

## Mechanisms and why

- **Adapters load by injection at the top of each SKILL.md.** Injected output
  becomes part of the rendered skill, and compaction keeps the first 5,000
  tokens of each invoked skill, so the adapter survives long runs; a Read tool
  result would not. The loader handles a missing file itself and exits 0,
  because a failing injection aborts the invocation and an `|| echo` fallback
  would need its own permission rule. Source:
  https://code.claude.com/docs/en/skills.md ("Inject dynamic context",
  "Skill content lifecycle", "Available string substitutions").
- **Per-repo config is a committed file, not `userConfig`.** Plugin
  `userConfig` values are read only from user and managed settings, so they are
  per user, not per repository
  (https://code.claude.com/docs/en/settings-reference.md). The nearest
  Anthropic convention is `.claude/<plugin>.local.md` (plugin-dev's
  plugin-settings skill), which is per-user and gitignored; committed adapters
  therefore use no `.local` suffix.
- **Shared rules live in `shared/`**, referenced as `${CLAUDE_PLUGIN_ROOT}/…`,
  which Claude Code substitutes in plugin SKILL.md bodies and in
  `allowed-tools` Bash rules.
- **Skills never write adapters on their own.** Everything under `.claude/` is
  a protected path: writes always prompt, and are refused in `dontAsk` mode
  (https://code.claude.com/docs/en/permission-modes.md#protected-paths).
- **`disable-model-invocation: true` on all four skills.** Each is an explicit
  operator action; for `autoland` it also means Claude cannot start a merge on
  its own initiative. Consequence: one skill cannot invoke the next — the
  operator runs it, or stacks commands at the prompt
  (`/diva:verify /diva:autoland`).

## Decisions made without asking (T4)

- Generic replacements for one person's global rules: "fetch current library
  docs (Context7 if available)" and "most capable model, high effort, for
  reviews" are in the core; artifact-sharing rules belong in an adapter's
  `## Sharing`.
- Plan template ships as `skills/design/plan-template.md`, replaced wholesale by
  a template the adapter names. Section "KB impact" generalizes to "Docs
  impact".
- `design` falls back to `AskUserQuestion` for T2/T3 when the `Artifact` tool is
  absent, so the skill still works outside claude.ai-connected sessions.
- `autoland` scripts are addressed as `${CLAUDE_SKILL_DIR}/scripts/…`; the
  previous relative `scripts/…` resolved only when the working directory was
  the skill folder.
- `autoland` sorts review comments with the shared tiers (T4 fix and resolve;
  T1–T3 ask), replacing its own list of "significant" cases.
- No formal `evals/` for v1; validation is a trial run on the originating
  repository.

## Open

- Formal evals (`claude plugin eval`) once the skills settle.
- Retrofitting other plugboard plugins to the adapter convention (`cleanup`
  hardcodes `plans/*.md`).
- Narrowing `allowed-tools` from unrestricted `Bash`. The operator kept it for
  now (the skills run long shell-heavy flows that prompts would stall);
  revisit after the trial run.
