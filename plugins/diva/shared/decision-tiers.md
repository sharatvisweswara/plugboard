# Decision tiers and the judgement log

Shared reference for the diva skills. `design` and `implement` sort every open
question with the framework below, and both write autonomous decisions to the
same judgement log. `verify` and `autoland` use the same tiers when a decision
comes up during their runs. Change the rules here, not in any one skill, so the
skills cannot drift apart.

A repository can add to these rules in `.claude/diva/common.md` — for example,
naming extra domains that are always T2 in that codebase. It can make the
framework stricter, never looser: nothing in an adapter can move a money,
security, schema, or public-contract decision into T4.

---

## The four tiers

Ask these tests in order and stop at the first one that matches.

| Tier | Test | Who decides | How |
|---|---|---|---|
| **T1 — Critical** | You cannot write the Deliverables or Acceptance criteria without the answer. Different answers produce a different feature. | Operator | Chat, one question per `AskUserQuestion` call. Blocking. |
| **T2 — Significant** | Scope is set, but a wrong pick is costly to undo: data model or migration shape, a public API or cross-subsystem contract, money, security or auth, PII, a user-visible workflow. | Operator | Interactive artifact, top section. Must be answered. |
| **T3 — Preference** | Reversible with modest effort, and the operator may care: user-facing names or copy, visible defaults, a choice among existing UI patterns, a scope trim. | Operator, else default | Interactive artifact, lower section. If left unanswered, the recommended choice applies. |
| **T4 — Autonomous** | Easily reversible, low impact, internal: file or module placement, internal names, test layout, which existing convention to follow, a library usage the codebase already settles. | Agent | Decide, then record it in the judgement log. Never ask. |

**Tiebreak.** If a question sits between two tiers, pick the higher one (the
more user-facing one).

**Guard.** A decision that touches money, security, a schema, or a public
contract is never T4, however small it looks.

**Flood check.** T4 is the cutoff that keeps the operator from facing an
endless list. If a round collects more than about eight user-facing questions,
recheck each borderline T3 against the T4 test before asking. Do not demote a
question only to shorten the list; demote it only if it meets the T4 test.

---

## The format every user-facing question follows (T1, T2, T3)

- **Context first.** Say what the decision affects and why it matters, so the
  operator can answer without re-deriving it.
- **Two or more choices.** The first choice is the recommended one, with a
  one-line reason.
- **A free-text input** for anything the operator wants to add beyond the
  choices.

In chat (`AskUserQuestion`): label the first option `(Recommended)`; the tool's
built-in "Other" option is the free-text input. Ask one question per call.

In the artifact: each item shows the proposed design choice (what you recommend
and why) immediately followed by its question, its choices, and a free-text
field.

---

## The clarification loop

Questions are resolved in rounds, not in one pass. An answer can settle a
question, raise a new one, or show that an earlier question was in the wrong
tier.

1. Sort every open question into T1–T4.
2. Record each T4 decision in the judgement log.
3. Ask every T1 question in chat, one at a time. Wait for each answer.
4. Present the T2 and T3 questions in the interactive artifact.
5. When answers arrive, fold them into the plan, then sort again. New
   questions enter the next round at their tier. A question whose answer moves
   scope is promoted to T1 and asked in chat.
6. Repeat until no T1 or T2 question is open and every T3 question is answered
   or defaulted.

For each round after the first, republish the **same** artifact (same file
path) rather than creating a new one. Show answered items as resolved, so the
operator sees the full history in one place.

A T2 question left blank blocks the loop. The artifact marks T2 items as
required, and if one comes back blank anyway, it stays open in the next round.

A T3 question left blank takes its recommended choice. Record that in the plan
under **Notes for the implementer** as an auto-default, so the implementer
knows it was not an explicit decision.

---

## The judgement log

**Location:** beside the plan file it belongs to, with the same name and a
`.judgement.md` suffix — `<plans dir>/NNN-slug.judgement.md`. The plans
directory comes from `.claude/diva/common.md` (default `plans/`). The log has
the same lifecycle as its plan: if the repository treats plans as working
notes, delete the log with the plan once the plan is implemented and merged.

**Who writes it:** `design` creates it on the first T4 decision. `implement`
appends to it (and creates it if `design` made no T4 decisions). Both skills
read it before they start.

**Visibility:** the T2/T3 artifact carries a collapsed, read-only list of the
current T4 entries, so the operator can spot-check them without being asked.
The `implement` report summarizes the entries in a form ready for the PR body,
and `autoland` puts that summary in the PR it opens.

**Overrides:** the operator can override any T4 entry at any time. Mark the
entry `overridden`, record what the operator chose, and apply it as if it were
an answered T3 question.

**Entry format:**

```markdown
## J-<n> — <short decision title>

- **Phase:** design | implement (phase N)
- **Decision:** what was chosen
- **Alternatives:** what else was considered
- **Why:** the reason for the choice
- **Undo:** how to reverse it, and roughly what that costs
- **Why T4:** which part of the T4 test it meets
- **Status:** active | overridden (operator chose …)
```

Number entries in order (`J-1`, `J-2`, …) across both skills, so an entry keeps
its ID from design through implementation.
