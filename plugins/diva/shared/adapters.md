# Adapter contract

The diva skills are generic. A repository tunes them with adapter files under
`.claude/diva/` at the repository root:

| File | Read by | Holds |
|---|---|---|
| `common.md` | every diva skill | facts all the skills need: where plans live, the docs and their gate, review agents, gate commands, extra T2 domains |
| `design.md` | `design` | how to ground a design in this repo's docs and code |
| `implement.md` | `implement` | build and test commands, change checklists, per-path conventions |
| `verify.md` | `verify` | the local-stack runbook: reset, start, health, seed, log in, drive the UI, stop |
| `autoland.md` | `autoland` | PR template, review bot, CI provider and its log tools, merge method |

Each skill loads `common.md` and its own file when it starts. Every adapter is
optional. A skill that finds no adapter uses the defaults below and says, in
its first message, which defaults it assumed — so the operator can correct a
wrong guess at once instead of finding it in the result.

---

## Precedence

1. The repository's `CLAUDE.md` files always apply. Adapters add what diva
   needs; they do not repeat what `CLAUDE.md` already says. Where an adapter and
   `CLAUDE.md` disagree, follow `CLAUDE.md` and mention the conflict in the
   skill's report.
2. The skill's own adapter (`<skill>.md`) overrides `common.md`.
3. `common.md` overrides the skill's built-in defaults.

An adapter can make a skill stricter, never looser on safety: it cannot move a
money, security, schema, or public-contract decision into T4, skip a phase's
independent review, or allow a force-merge.

---

## Format

Plain Markdown, written for a reader who is an agent. Use the section headings
below so a skill can find what it needs; leave out any section that does not
apply. Prefer commands the agent can run and paths it can read over prose
descriptions. Keep each file short — every line is loaded into context on
every run of the skill.

### `common.md` sections

| Heading | Content | Default when absent |
|---|---|---|
| `## Plans` | plans directory, file naming, plan template or a pointer to it, whether plans are committed | `plans/NNN-slug.md`, the template in the `design` skill, treated as working notes |
| `## Docs` | where architecture docs live, their index, the rule for when a change must update them, the docs gate command | if `docs/` exists, ground in it; no docs gate |
| `## Review agents` | which subagent reviews which paths | a general-purpose reviewer for every path |
| `## Gates` | the commands that must pass before a commit (lint, format, type check, tests) | the repo's pre-commit config if present, else the test command from `CLAUDE.md` |
| `## Decision tiers` | extra domains that are always T2 in this repo | none beyond the shared list |
| `## Sharing` | how design artifacts may be shared outside the session | keep artifacts private to the operator |

### `design.md` sections

| Heading | Content | Default when absent |
|---|---|---|
| `## Grounding` | which docs to read first and how to find the ones a feature touches | read the docs index (or `docs/`), then the code the docs point at |
| `## Docs impact rules` | what counts as a change a doc must reflect, and what never does | a doc that describes changed behavior is updated in the same change |

### `implement.md` sections

| Heading | Content | Default when absent |
|---|---|---|
| `## Build and test` | commands to run the touched area's tests and the full suite | infer from `CLAUDE.md`, the package manifests, and CI config |
| `## Change checklists` | extra steps a kind of change requires (new package, new env var, new service) | none |
| `## Commits` | commit message format and scopes | follow `CLAUDE.md`; else conventional commits |

### `verify.md` sections

| Heading | Content | Default when absent |
|---|---|---|
| `## Reset` | how to get a known-empty database or state | ask the operator before anything destructive |
| `## Start` | how to run the app off the working tree, and how to find its URL | infer from `CLAUDE.md`, scripts, and manifests |
| `## Health` | how to confirm each service is up | poll the start URL |
| `## Seed` | how to create the data a walkthrough needs, through real entry points | create it through the UI or public API |
| `## Log in` | how an agent gets an authenticated session without a password | ask the operator |
| `## Browser` | which browser automation to use | the first available of: Playwright, Claude in Chrome |
| `## Stop` | how to tear down what `## Start` started | stop the processes this run started |
| `## Known traps` | things that make a walk lie (wrong port, stale env, stuck SPA) | none |

### `autoland.md` sections

| Heading | Content | Default when absent |
|---|---|---|
| `## Pull request` | PR template, title format, labels | the repo's PR template if present |
| `## Review bot` | the reviewer to request and its login | `copilot-pull-request-reviewer[bot]` |
| `## CI` | provider, the check that proves tests passed, how to read failure logs | `gh pr checks` and `gh run view --log-failed` |
| `## Merge` | allowed merge method | `--merge`, else `--rebase`; never `--squash` |

---

## Creating adapters

Run `/diva:init`: it inspects the repository, drafts the adapters it has
evidence for, asks about the gaps that matter, and writes the files once the
operator confirms. To write them by hand, copy the templates in
`${CLAUDE_PLUGIN_ROOT}/templates/`.

Files under `.claude/` are protected paths in Claude Code, so writing one always
asks the operator for permission. No diva skill other than `init` writes
adapters.
