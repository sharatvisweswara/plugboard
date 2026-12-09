---
name: verify
description: Proves an implemented feature works end to end — resets local state, runs the app off the working tree, seeds the data the walkthrough needs, then drives the real UI to check each acceptance criterion from the plan and reports pass, fail, or blocked with evidence. Use after /diva:implement, before merge — "verify the feature", "verify the plan", "walk through the UI", "prove it works", "/diva:verify".
disable-model-invocation: true
allowed-tools:
  - Read
  - Bash
  - Skill
  - Agent
  - AskUserQuestion
  - Bash("${CLAUDE_PLUGIN_ROOT}/scripts/load-adapter.sh" *)
---

# Verify a Feature End to End

## Repository adapter

!`"${CLAUDE_PLUGIN_ROOT}/scripts/load-adapter.sh" "${CLAUDE_PROJECT_DIR}" verify`

If the block above shows `[shell command execution disabled by policy]`
instead of adapter text, Read `.claude/diva/common.md` and
`.claude/diva/verify.md` from the repository root yourself. The adapter
contract is in `${CLAUDE_PLUGIN_ROOT}/shared/adapters.md`. The `verify.md`
adapter is this repository's local-stack runbook: follow its commands exactly
where it gives them. For any adapter marked `NO_ADAPTER`, say in your first
message which defaults you are assuming.

---

Third stage of the diva loop. `implement` produces code from a ready plan;
`verify` proves the code does what the plan said, by running it and watching
the UI — not by reading the diff.

Five phases: **Scope**, **Clean slate**, **Seed**, **Walk**, **Report**.

This skill runs the actual stack against the actual code in the current
worktree. It does not mock, does not read tests as a substitute for running,
and does not call a criterion "pass" without an observed result.

---

## Phase 1: Scope

Pin down what is being verified. If the operator named a plan, feature, or
branch, use it; otherwise infer from the current branch and recent commits.

Gather the acceptance criteria, in priority order:

1. The plan in the plans directory (adapter `## Plans`) — its acceptance
   criteria are the contract. Read the file fully.
2. The docs for the touched subsystem — when no plan exists, they describe the
   behavior the system must still show.
3. Anything the operator states directly.

Write a short, numbered checklist of **observable** criteria — each one a thing
a person could watch happen in the UI, or confirm in an API response. "Stores
the plan in a row" is not observable from the UI; "after placing the order, the
plan appears with status Scheduled" is. Keep state-only assertions (database
rows, queue contents) in a separate list.

Show the operator the checklist and its sources. If no plan, docs, or operator
statement exists to verify against, stop and say so.

---

## Phase 2: Clean slate

The goal is known state plus the app running the **working-tree** code, so
uncommitted changes are exercised — never prebuilt images.

1. **Reset** per the adapter's `## Reset`. If a reset destroys data and the
   adapter does not mark it as local-only and safe, ask the operator first.
2. **Start** per `## Start`. Resolve the app's URL the way the adapter says;
   never assume a default port. A wrong port does not fail loudly — it often
   hits another checkout's server, returns 200, and the whole walk then verifies
   code you did not change while reporting on this branch.
3. **Health:** poll each service per `## Health` until it answers. Poll, do not
   sleep blindly.

If a service fails to come up, read its log, report the error, and stop — a
broken boot is itself a verification failure. Read `## Known traps` before
going further. Start background workers only if the criteria involve
background processing.

---

## Phase 3: Seed

Create the data the walkthrough acts on, per the adapter's `## Seed`. Prefer
real entry points so the data is valid, in this order: the project's CLI, its
public API, a seed the feature itself ships, and direct database writes only as
a last resort for rows no command can create.

- Never hand-write rows that bypass invariants the feature relies on. If a
  criterion starts mid-flow ("an existing draft order"), create that
  precondition the way a user would.
- For anything that moves money, use the payment provider's real test mode, not
  a mock. Mocks miss real-SDK behavior, and money bugs hide exactly there.
- If a criterion needs deep downstream state that cannot be built honestly in
  the time available, scope it out explicitly and say so in the report — never
  declare it passing from code-reading.

Tell the operator exactly what you seeded and how. A walk's result means
something only when its starting state is known.

---

## Phase 4: Walk the UI

Drive a real browser with the tool the adapter's `## Browser` names; default to
the first available of Playwright or Claude in Chrome. Log in per `## Log in`;
if the adapter gives no method, ask the operator — never type or store a
password yourself.

For every item on the Phase 1 checklist, in order:

1. Drive the UI to the point the criterion describes.
2. Read the resulting state from the page.
3. Compare it with the expected result. Record **pass** or **fail** with the
   concrete observation ("status chip reads 'Scheduled'", not "looks right").
4. Screenshot the state that proves it.

Do not skip a criterion because an earlier one failed — record the failure,
recover or re-seed, and continue, so the report shows whether there is one bug
or several. If a step cannot be reached at all, mark every criterion downstream
of it **blocked**, not pass.

If a page sticks on "loading" after you changed session or fixture state out of
band, hard-reload before treating it as a finding: a client-side router often
treats navigation to the same URL as a no-op and keeps a stale query alive.
Report a stuck state as a bug only if it survives a hard reload, and say whether
a normal user path reaches it or only your scripted state change did.

Then check the state-only assertions from Phase 1 directly, and keep those
results separate from the UI observations.

---

## Phase 5: Report and tear down

Write a verdict the operator can act on:

- A table of **criterion → pass / fail / blocked → evidence** (screenshot path
  or query result).
- Every deviation from the plan: what it said, what the UI did.
- Any console or server error seen during the walk.
- Whether the docs the plan lists under docs impact were updated, and the docs
  gate result.
- Overall: does the feature meet its plan?

Tear down what you started, per `## Stop`. Leave the database as it is unless
the operator asks to wipe it.

Offer an adversarial second opinion: a fresh-context reviewer subagent (most
capable model, high effort) given the checklist and the running URLs — not your
verdict — re-walks the same criteria. A second walker catches what the first
one talked itself into.

When the verdict is all-pass, the next step is `/diva:autoland`.

---

## Invariants

- Never report a criterion as passing without an observed UI or query result.
- Always start from reset state; a dirty database makes a green walk
  meaningless.
- Always run the working-tree code, never prebuilt images.
- Never seed data in a way that bypasses invariants the feature depends on.
- Finish the whole checklist even after a failure.
- Tear down what you started; leave the database unless asked.
- `verify` never commits, pushes, or merges.
