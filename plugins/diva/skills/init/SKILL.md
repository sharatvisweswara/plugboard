---
name: init
description: Creates or updates a repository's diva adapter files (.claude/diva/common.md and one file per skill) by inspecting the repo — CLAUDE.md files, docs, manifests, task runners, CI, PR templates, review agents — drafting only what it has evidence for, and asking the operator about the gaps that matter. Use when setting diva up in a repo, when a diva skill reported NO_ADAPTER, or when adapters are stale — "set up diva", "create diva adapters", "/diva:init".
disable-model-invocation: true
allowed-tools:
  - Read
  - Grep
  - Glob
  - Bash
  - Write
  - Edit
  - AskUserQuestion
  - Bash("${CLAUDE_PLUGIN_ROOT}/scripts/load-adapter.sh" *)
---

# Set up diva adapters

## Current adapters

!`"${CLAUDE_PLUGIN_ROOT}/scripts/load-adapter.sh" "${CLAUDE_PROJECT_DIR}" init`

(`init` has no adapter of its own; the block above shows whether `common.md`
exists. List `.claude/diva/` to see the per-skill files.)

---

The diva skills read facts about this repository from adapter files under
`.claude/diva/`. This skill writes them. Read
`${CLAUDE_PLUGIN_ROOT}/shared/adapters.md` first — it defines every file, its
section headings, and the default each skill uses when a section is absent. The
blank templates are in `${CLAUDE_PLUGIN_ROOT}/templates/`.

An adapter is loaded on every run of its skill, so a good one is short and
holds only what the skill cannot work out on its own. A section that would
only restate a default, or repeat what a `CLAUDE.md` already says, is left out.

## Step 1: Take stock

List `.claude/diva/`. For each existing file, read it: this run updates those
files rather than replacing them, and keeps any section the operator wrote
unless the repository now contradicts it.

## Step 2: Gather evidence

Read, as far as they exist:

- every `CLAUDE.md` (root and nested) — commit format, gates, conventions,
  local-dev instructions;
- the docs tree and any docs index — where architecture docs live, a docs gate
  script, rules for when docs must change;
- the plans directory, if one exists, and any plan template;
- task runners and manifests — `Justfile`, `Makefile`, `package.json` scripts,
  `pyproject.toml`, `docker-compose.yml` — for test, start, reset, seed, and stop
  commands;
- `.pre-commit-config.yaml` and CI config (`.github/workflows/`, `.circleci/`,
  others) — gate commands, the check that proves tests ran, the CI provider;
- `.github/pull_request_template.md` and branch protection hints;
- `.claude/agents/` — project review agents and the paths they cover.

Note the source file for every fact you will put in an adapter.

## Step 3: Draft

For each adapter file, draft only the sections you have evidence for, using the
headings in `adapters.md`:

- Prefer an exact command, or a pointer to the file that holds the detail
  ("follow the Planning Workflow section of the root `CLAUDE.md`"), over
  copying text — copied text goes stale.
- Leave out a section whose default already fits.
- Leave out a file entirely if every one of its sections would be left out.

## Step 4: Close the gaps that matter

Some sections cannot be inferred — usually how an agent logs in to the local
app, which data a walkthrough needs, and extra T2 domains. Sort each gap with
the tiers in `${CLAUDE_PLUGIN_ROOT}/shared/decision-tiers.md`:

- A gap that would make a skill do something unsafe or wrong (a reset that
  destroys data it should not, a login method it cannot use) — ask, one
  `AskUserQuestion` call per question, with your recommended answer first.
- A gap where the default is acceptable — leave the section out and list it in
  the summary as a default the operator may want to override later.

## Step 5: Review and write

Show the operator the drafted files in full, each fact with its source. Write
them only after the operator confirms. Everything under `.claude/` is a
protected path, so Claude Code asks for permission on each write; that prompt
is expected.

Report: the files written or updated, the sections left on defaults, and the
next step — run any diva skill, and it will load the new adapters.

## Invariants

- Never write an adapter before the operator has seen and confirmed it.
- Never put a secret, token, or password in an adapter; point to where the
  repository keeps it instead.
- Never weaken the shared safety rules in an adapter (see `adapters.md`,
  "Precedence").
- Prefer pointers and commands over copied prose.
