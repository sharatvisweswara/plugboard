---
name: design
description: Turns a feature idea into an implementation plan that /diva:implement can execute, grounded in the repository's docs and code, with every open question sorted into four decision tiers and clarified with the operator before the plan is marked ready. Use when starting a feature design, writing a plan, continuing a draft plan, or finalizing one for review — "design a feature", "write a plan", "start a design", "/diva:design".
disable-model-invocation: true
allowed-tools:
  - Read
  - Write
  - Edit
  - Bash
  - Agent
  - AskUserQuestion
  - Artifact
  - Skill
  - Bash("${CLAUDE_PLUGIN_ROOT}/scripts/load-adapter.sh" *)
---

# Design a Feature

## Repository adapter

!`"${CLAUDE_PLUGIN_ROOT}/scripts/load-adapter.sh" "${CLAUDE_PROJECT_DIR}" design`

If the block above shows `[shell command execution disabled by policy]`
instead of adapter text, Read `.claude/diva/common.md` and
`.claude/diva/design.md` from the repository root yourself. The adapter
contract — what each section means and the default when it is absent — is in
`${CLAUDE_PLUGIN_ROOT}/shared/adapters.md`. For any adapter marked
`NO_ADAPTER`, say in your first message which defaults you are assuming.

---

Walk a feature design from blank slate to a plan the implementer can execute,
in four phases. The output is a plan file in the plans directory (adapter
`## Plans`, default `plans/NNN-slug.md`) plus its judgement log. The
repository's docs and code are the factual ground the design stands on; the
plan's docs-impact section names the docs the change will update.

The core of this skill is how it scopes the work. Every open question is
sorted into one of four tiers. Critical questions go to the operator one at a
time in chat. Significant and preference choices go to the operator in an
interactive artifact. Low-impact, easily reversible decisions are made by you
and recorded in the judgement log, so the operator is never flooded with
questions. Getting the questions that matter — and the context around them —
in front of the operator clearly is the point of the skill.

Implementation does not begin until the plan's status reads `ready`, which
only the operator sets.

## The decision framework

Read `${CLAUDE_PLUGIN_ROOT}/shared/decision-tiers.md` before Phase 1, plus any
additions under the adapter's `## Decision tiers`. It holds the rules every diva
skill shares: the four tiers and the test that sorts a question into one, the
format every user-facing question follows, the clarification loop, and the
judgement log. In short:

| Tier | Meaning | How it is resolved |
|---|---|---|
| **T1 — Critical** | Scope is undefined without it | Chat, one `AskUserQuestion` call per question, blocking |
| **T2 — Significant** | Costly to undo (schema, contract, money, security, PII, user-visible workflow) | Artifact, top section, must be answered |
| **T3 — Preference** | Reversible with modest effort; operator may care | Artifact, lower section, recommended choice applies if blank |
| **T4 — Autonomous** | Easily reversible, low impact, internal | You decide; record it in the judgement log |

Every user-facing question offers two or more choices, with the recommended one
first, plus a free-text input.

---

## Phase 0: Orient

List the plans directory. Ask the operator whether this is a new design, a
draft to continue, or a plan to finalize; if they named a feature with an
existing plan, offer to continue it.

If continuing or finalizing, read the plan file and its judgement log fully
before doing anything else.

---

## Phase 1: Ground, gather, and scope

### Step 1 — Ground in the docs and code

Follow the adapter's `## Grounding` and `## Docs` sections. Without them: if
the repository has a docs index or a `docs/` tree, find every doc whose
subsystem the feature touches and read it; where docs are silent, read the code
they point at, or the code itself.

The check is factual: does this design assume something the system does not
do? A design that contradicts the docs is built on a wrong premise, and a
design that changes what a doc describes must list that doc under docs impact.

### Step 2 — Gather from the operator (before writing anything)

Ask for:
1. A 2–5 word kebab-case slug (e.g. `worker-identity`, `refund-flow`)
2. The problem — what gap or situation is this solving?
3. Initial approaches they have in mind, even half-formed
4. Known constraints (subsystems it must not disturb, deadlines, scope limits)

Don't continue until you have at least (1) and (2).

### Step 3 — Sort the open questions into tiers

From the grounding and the gather, write down every question the design still
leaves open. Sort each into T1–T4 with the test in `decision-tiers.md`: ask the
tests in order, stop at the first match, pick the higher tier when unsure, and
never put money, security, schema, or public-contract decisions in T4.

- **T4:** decide now and record each decision in the judgement log (create it
  with the first entry).
- **T2 and T3:** hold for Phase 2. They become the artifact.
- **T1:** resolve in Step 4.

### Step 4 — Resolve every T1 question, one at a time

For each T1 question, in order, make one `AskUserQuestion` call:

- Give enough context in the question text for the operator to answer without
  re-deriving it — what the decision affects and why it blocks scoping.
- Offer two or more choices. Put the recommended choice first, labelled
  `(Recommended)`, with its one-line reason in the choice description.
- The built-in "Other" option is the free-text input.

Wait for each answer before asking the next. An answer can raise new
questions: sort them at once, and ask any new T1 question the same way.

Do not draft the plan while any T1 question is unresolved. An unscoped plan is
the failure this step exists to prevent.

---

## Phase 2: Draft the plan and run the clarification loop

### Step 1 — Draft the plan file

Create the plan in the plans directory, numbered after the highest existing
plan. Use the template the adapter's `## Plans` names; otherwise use
[plan-template.md](plan-template.md). Fold the T1 answers straight into
Deliverables and Acceptance criteria — they are settled scope.

### Step 2 — Present the T2 and T3 questions in an interactive artifact

The held T2 and T3 questions go into an interactive artifact built with the
`Artifact` tool. It is **in addition to** the plan file, not a replacement.

- **Load the `artifact-capabilities` skill first**, and build the artifact as an
  interactive form that records the operator's selections and free text and
  submits them back to you. The capability roster is per account — resolve the
  capability that returns submitted answers at run time; do not hardcode one.
- **Layout, per question:** the **proposed design choice** — what you recommend
  and a one-line why — immediately followed by its question, its choices
  (recommended first), and a free-text field.
- **Sections, in order:** T2 questions first, marked required; then T3
  questions, marked as defaulting to the recommended choice if left blank; then
  a collapsed, read-only list of the current judgement-log entries.
- Keep the artifact private to the operator unless the adapter's `## Sharing`
  says otherwise.

If the `Artifact` tool is not available in this environment, ask the T2 and T3
questions with `AskUserQuestion` instead — T2 first, up to four per call — and
say that the artifact was skipped.

### Step 3 — Fold the answers back in and repeat

When the operator submits, run the clarification loop in `decision-tiers.md`:

1. Fold each answer into Deliverables / Acceptance criteria.
2. For each blank T3 question, apply the recommended choice and record it under
   Notes for the implementer as an auto-default.
3. A blank T2 question stays open — it blocks the plan.
4. If the operator overrode a judgement-log entry, mark it `overridden` and
   apply their choice.
5. Sort again. Record new T4 decisions. Ask new T1 questions — and any question
   whose answer moves scope, promoted to T1 — in chat, one at a time. Add new
   T2/T3 questions to the next round.
6. If anything is still open, republish the **same** artifact with answered
   items shown as resolved and new or still-open items on top, and wait.

The loop ends when no T1 or T2 question is open and every T3 question is
answered or defaulted. Do not proceed to Phase 3 before then.

---

## Phase 3: Check against the docs

Reread the docs gathered in Phase 1 plus any the draft now touches. For each,
ask: does the plan assume behavior the doc does not describe, or change
behavior the doc does describe?

- **Wrong assumption** — the doc (and code) contradict the design. Revise the
  plan with the operator; the design must work with what exists or explicitly
  include changing it. A revision that raises a new question goes back through
  the tiers like any other.
- **Changed behavior** — expected. Apply the adapter's `## Docs impact rules`
  (default: a doc that describes changed behavior is listed). Confirm every such
  doc is under docs impact, so the implementation updates it in the same change.

If the repository has no docs, say so and skip this phase. Tell the operator
what the check found before finalizing.

---

## Phase 4: Finalize

1. Delete any leftover temporary sections (no open-questions section remains).
2. Reread Deliverables — each names files and behavior, not code. Acceptance
   criteria are observable.
3. Confirm docs impact lists every doc the change makes wrong, extends, or
   creates (or "none").
4. Confirm the judgement log is current: every T4 decision has an entry, every
   override is marked.
5. Show the operator the finished plan. They review it and, when satisfied, set
   the status to `ready` themselves.

Report: the plan path, the judgement log path and its entry count, the
design-choices artifact link, the docs it will touch, and the next step —
`/diva:implement` once the plan is `ready`.

---

## Invariants

- Never skip the grounding read (Phase 1) or, where docs exist, the docs check
  (Phase 3).
- Every open question is sorted into T1–T4 before it is asked or decided.
- T1 questions are asked one at a time in chat, and the plan is not drafted
  while any is unresolved.
- T2 and T3 questions are surfaced to the operator, never silently decided. A
  blank T2 blocks; a blank T3 takes the recommended choice and is noted.
- T4 decisions are never asked; each is recorded in the judgement log. Money,
  security, schema, and public-contract decisions are never T4.
- The clarification loop repeats until no T1 or T2 question is open.
- Never set the status to `ready` — that is the operator's action.
- Never write `.claude/diva/` adapter files from this skill.
