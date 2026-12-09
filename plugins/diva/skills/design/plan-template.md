# Default plan template

Used when `.claude/diva/common.md` names no template under `## Plans`. A
repository's own template replaces this one entirely, including section names.

```markdown
**Status:** in-progress
**Owner:** <name>
**Scope:** <one line>

# NNN — <Title>

## Goal
One paragraph: what done looks like.

## Background
Context the implementer does not have yet.

## Deliverables
Numbered. Each names file paths and behavior, not code.

## Out of scope
Things deferred to later plans, including deferred questions.

## Acceptance criteria
Testable bullets. Each is observable behavior, not implementation detail.

## Notes for the implementer
Pointers to existing code, gotchas, things not to generalize. Auto-defaulted
T3 choices are recorded here.

## Docs impact
The docs this change makes wrong, extends, or creates — or "none".
```

Rules for every plan, whatever its template:

- **Status** moves `in-progress` → `ready` → `done`. Only the operator sets
  `ready`.
- A plan describes the shape, not the implementation: no full function bodies,
  no SQL, no field-by-field models. If a section needs more than about five
  lines of code, it is too detailed.
