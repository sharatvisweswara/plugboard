---
name: implement
description: Builds a feature from a plan marked ready, with phase-gated TDD, independent review of every phase, docs updated in the same change, and a stop for the operator on any user-facing decision the plan left open. Use when asked to implement, build, or code up a feature that has a ready plan — "implement the plan", "start building", "/diva:implement".
disable-model-invocation: true
allowed-tools:
  - Read
  - Write
  - Edit
  - Bash
  - Grep
  - Glob
  - Skill
  - Agent
  - AskUserQuestion
  - Bash("${CLAUDE_PLUGIN_ROOT}/scripts/load-adapter.sh" *)
---

# Implement from a Plan

## Repository adapter

!`"${CLAUDE_PLUGIN_ROOT}/scripts/load-adapter.sh" "${CLAUDE_PROJECT_DIR}" implement`

If the block above shows `[shell command execution disabled by policy]`
instead of adapter text, Read `.claude/diva/common.md` and
`.claude/diva/implement.md` from the repository root yourself. The adapter
contract is in `${CLAUDE_PLUGIN_ROOT}/shared/adapters.md`. For any adapter
marked `NO_ADAPTER`, say in your first message which defaults you are assuming.

---

Second stage of the diva loop. `/diva:design` produces a ready plan;
`implement` turns it into code and matching docs updates, with the discipline
scaled to how risky the change is.

## Step 1: Identify the plan

If the operator named a plan (by number, slug, or feature), find it in the
plans directory (adapter `## Plans`, default `plans/`). If several match, list
them and ask which one. If none was named, list the plans and ask.

Read the full plan file. Also read its judgement log
(`<plans dir>/NNN-slug.judgement.md`, if present) — the autonomous decisions
design already made — and `${CLAUDE_PLUGIN_ROOT}/shared/decision-tiers.md`, the
decision framework every diva skill shares.

---

## Step 2: Pre-flight checks

Run all three before writing code. Do not proceed past a failed check without
the operator's explicit sign-off.

**Check A — status is `ready`.** If `in-progress`: the plan is still in design;
finish `/diva:design` first. If `done`: it is already implemented; start a new
design for follow-on work. Anything else: flag it and ask.

**Check B — deliverables and acceptance criteria are concrete.** Deliverables
name actual files and behavior, not "TBD". Acceptance criteria are observable.
If either is underspecified, flag the gaps and send the operator back to design.

**Check C — docs impact is present.** If the repository has docs (adapter
`## Docs`, or a `docs/` tree), the plan must list the docs the change makes
wrong, extends, or creates — or say "none". If the section is missing, derive it
with the operator now, using the adapter's docs rules. An implementation that
leaves a doc describing old behavior is incomplete. Skip this check only when
the repository has no docs.

---

## Step 3: Classify the work intensity

How carefully you build depends on how much risk the change carries. Classify,
announce the choice in one sentence, and proceed — no confirmation gate.

**Core question: am I changing what already exists, or adding something new?**

| Intensity | When | Examples |
|---|---|---|
| **Light** | Zero new logic. Diff readable in ten seconds. | Typo, rename, comment, config value |
| **Medium** | Fixes or improves existing behavior. No new product surface. | Bug fix, refactor a module, add missing tests, perf fix |
| **Deep** | Adds a capability or surface that did not exist. | New feature, endpoint, data model, integration, auth flow, screen |

**Security-surface override.** Work that changes how the system makes a security
decision — auth, secrets or credentials, PII access, cryptography, sessions or
tokens, access control — is **Deep** whether it changes existing code or adds
new.

A Light change rarely needs a plan; if the plan describes one, say so and handle
it inline. If scope expands mid-build (a security surface appears, far more
files than expected, an unplanned schema change), pause, announce the
escalation, and resume at the higher intensity.

---

## Step 4: Confirm understanding

State your understanding in two or three sentences: what the plan asks for, the
key behavior change, the expected outcome.

List any open questions the plan left implicit and sort each with the test in
`decision-tiers.md`:

- **T1, T2, or T3** — ask before you proceed: one `AskUserQuestion` call per
  question, with context, two or more choices (recommended first, labelled
  `(Recommended)`), and the built-in "Other" as the free-text input.
- **T4** — decide it and record it in the judgement log, continuing the `J-<n>`
  numbering design started.

If nothing above T4 is open, state the understanding and proceed in the same
turn.

---

## Step 5: Build (phased TDD)

A **phase** is a coherent, independently reviewable slice of the deliverables —
usually one subsystem or layer. Light work is one phase; Deep work splits along
the Deliverables so each phase ends at a commit that keeps the suite green.

For each phase, in order:

1. **Write the phase goal** — the deliverables it covers, the files it will
   touch, the tests that will prove it. For Deep work, list the files
   exhaustively so review has a scope to check against.
2. **Tests first.** Write the failing tests that encode the phase's acceptance
   criteria. Run them and confirm they fail for the right reason. A test written
   after the code tends to assert what the code does, not what the plan asked.
3. **Implement** until the phase's tests pass. Follow the `CLAUDE.md` nearest the
   code you touch. Before writing code against a library, framework, SDK, or CLI,
   fetch its current documentation (a docs tool such as Context7 if one is
   available) — memory of a dependency's API is often out of date.
4. **Regression check.** Run the full pre-existing suite for the touched area
   (adapter `## Build and test`). The phase is green only with zero new failures
   against the pre-phase baseline. Record the actual output — pass and fail
   counts, not a claim.
5. **Commit the phase.** One concern per commit, in the repository's commit
   format (adapter `## Commits`, else `CLAUDE.md`, else conventional commits).
   Run the adapter's `## Gates` commands first.
6. **Independent phase-end review (Medium and Deep).** Spawn a reviewer
   subagent on the phase diff. Give it the phase goal and the diff, not your
   conclusion, so its read is independent. Pick the reviewer from the adapter's
   `## Review agents` by the paths the diff touches; default to a
   general-purpose reviewer with a correctness and convention lens. Set the
   subagent's model and effort explicitly: the most capable model available, at
   high reasoning effort, because a cheap review that misses a defect costs more
   than it saves. Resolve every critical and high finding before the next phase;
   defer one only with a stated reason.

Start the next phase only after the current one is committed and reviewed.

### Questions that surface during the build

Building often exposes a decision the plan did not settle. Sort each one with
the test in `decision-tiers.md` as soon as it appears:

- **Any T1, T2, or T3 question: stop the build and ask**, one `AskUserQuestion`
  call per question, in the Step 4 format. Do not guess and keep going, and do
  not save these for later — a user-facing decision made silently mid-build is
  the failure this rule prevents. Fold the answer into the phase goal, and into
  the plan if it changes scope.
- **T4: decide and record** — append a judgement-log entry with phase
  `implement (phase N)` and keep going. Money, security, schema, and
  public-contract decisions are never T4.

If the operator overrides a judgement-log entry, mark it `overridden` and apply
their choice.

---

## Step 6: Update the docs in the same change

Update every doc the plan lists under docs impact so it describes the new
behavior, following the adapter's docs rules: correct what the change makes
wrong, add what it introduces, add a new doc (and an index entry, if the repo
keeps one) for a new subsystem. Then run the docs gate from the adapter's
`## Docs`, if it names one.

Work through the adapter's `## Change checklists` for every kind of change this
plan makes (a new package, service, dependency, env var). These steps tend to
fail at release rather than in CI, so they are easy to miss.

---

## Step 7: Final audit (Deep only)

Before declaring Deep work done, run one fresh-context audit of the whole change
— the phase reviews each saw only one slice. Spawn a reviewer subagent (most
capable model, high effort) with the full diff and the plan, and ask what a
hostile reviewer would attack: missed edge cases, a documented rule the change
breaks, an unguarded security surface, tests that assert nothing. Resolve every
critical finding, or escalate the specific risk to the operator.

---

## Step 8: Report

Tell the operator, concisely:

- What was built, phase by phase, with each commit.
- Test counts and the regression result — the actual numbers.
- Every doc updated, and the docs gate result.
- Any deviation from the plan, stated plainly.
- Every question asked mid-build and the operator's answer.
- A judgement-log summary for the PR body: one line per entry — ID, decision,
  how to undo it — with overrides marked.
- Honest weaknesses: what a reviewer would still attack, and anything deferred.

The next step is `/diva:verify`, which proves the feature end to end on a clean
stack.

---

## Invariants

- Never start building unless the plan status is `ready`.
- Any T1, T2, or T3 question stops the build until the operator answers it.
  Only T4 decisions are made autonomously, and each is logged.
- Tests come before implementation at every intensity above Light.
- Every phase ends green against the full pre-existing suite, with the real
  output recorded.
- Medium and Deep get independent phase-end review; Deep also gets a final
  audit. A self-review never stands in for an independent one on a security
  surface.
- Docs listed under docs impact are updated in the same change, and the docs
  gate passes, before the work is called done.
- `implement` does not push, open a PR, or run `/diva:verify` on its own.
