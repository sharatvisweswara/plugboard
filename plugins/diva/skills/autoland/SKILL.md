---
name: autoland
description: Takes a change from working tree to merged PR — commit, push, open the PR, request the review bot, resolve review comments, watch CI and fix breaks, merge when green — asking the operator only about decisions that matter. Final stage of the diva loop. Not model-invocable; trigger explicitly with "/diva:autoland" or "land this PR".
disable-model-invocation: true
allowed-tools:
  - Read
  - Edit
  - Write
  - Bash
  - Agent
  - AskUserQuestion
  - Bash("${CLAUDE_PLUGIN_ROOT}/scripts/load-adapter.sh" *)
---

# autoland

## Repository adapter

!`"${CLAUDE_PLUGIN_ROOT}/scripts/load-adapter.sh" "${CLAUDE_PROJECT_DIR}" autoland`

If the block above shows `[shell command execution disabled by policy]`
instead of adapter text, Read `.claude/diva/common.md` and
`.claude/diva/autoland.md` from the repository root yourself. The adapter
contract is in `${CLAUDE_PLUGIN_ROOT}/shared/adapters.md`.

---

Take a change from working tree to merged PR with no human in the loop except
for genuinely significant calls. This is an explicit invocation — begin at
phase 1 immediately, no confirmation needed to start. Five phases, run in
order, looping back into phase 3/4 whenever a push produces new review
comments or new CI results.

1. **Commit, push, PR** — the usual flow.
2. **Copilot reviewer** — make sure it's actually requested.
3. **Resolve review comments** — autonomously; escalate only on significant
   decisions.
4. **Watch CI and fix breaks** — don't just wait, fix and keep going.
5. **Merge** — the moment everything is green, no approval requested.

---

## Phase 1: Commit, push, PR

Standard flow:

1. `git status` / `git diff HEAD` to see what's changed.
2. If on `main`/`master`, create a new branch.
3. Run the adapter's `## Gates` commands, then stage and commit with a
   message in this repo's format (adapter `## Commits`, else `CLAUDE.md`,
   else a plain, imperative, why-focused message). Split unrelated changes
   into separate commits.
4. `git push -u origin <branch>`.
5. `gh pr create` with a real title, summary, and test plan, following the
   adapter's `## Pull request` (else the repo's PR template, if one exists).
   If this change implements a diva plan, add the judgement-log summary: use
   the one in `implement`'s report if it is in this conversation; otherwise,
   if exactly one plan in the plans directory matches this branch's change,
   summarize its `.judgement.md` log — one line per entry: ID, decision, how
   to undo it. If no plan matches clearly, leave the summary out.

Do this in one batch — there's nothing to decide yet.

## Phase 2: Make sure Copilot is on as a reviewer

Many orgs auto-request a Copilot review on every PR; don't assume it worked.

```bash
gh pr view --json reviewRequests,reviews --jq '.reviewRequests, .reviews'
```

The reviewer to request comes from the adapter's `## Review bot` (default
`copilot-pull-request-reviewer[bot]`). If it is not in `reviewRequests` and
hasn't already left a review, request it explicitly:

```bash
gh api repos/{owner}/{repo}/pulls/{pr}/requested_reviewers \
  -f 'reviewers[]=copilot-pull-request-reviewer[bot]'
```

If that 422s, Copilot reviews likely aren't enabled for this repo at all —
note it and move on rather than retrying.

## Phase 3: Wait for and resolve review comments

Poll for Copilot's review to land (it can take a few minutes):

```bash
gh pr view --json reviews --jq '.reviews[] | select(.author.login | test("copilot"; "i"))'
```

Once it's posted (or any other reviewer left comments), use this skill's own
scripts, bundled in `${CLAUDE_SKILL_DIR}/scripts/` — all auto-detect
owner/repo/PR from the current git context; pass an explicit PR number as
the last argument to override:

```bash
"${CLAUDE_SKILL_DIR}/scripts/fetch-comments.sh"              # inline review comments + general PR comments, as JSON
"${CLAUDE_SKILL_DIR}/scripts/list-threads.sh"                # thread node IDs + resolved status + root comment DB id
"${CLAUDE_SKILL_DIR}/scripts/reply-to-thread.sh" COMMENT_ID "..."
"${CLAUDE_SKILL_DIR}/scripts/resolve-thread.sh" THREAD_NODE_ID
```

`fetch-comments.sh` output: each comment has `id`, `user`, `path`, `line`,
`body`, `in_reply_to_id`. Group by thread — a thread root has no
`in_reply_to_id`; replies share the root's `id` as their `in_reply_to_id`.
Skip threads that already have a reply from you. Reply before resolving, so
the thread shows context; match `list-threads.sh`'s `commentId` to the
comment IDs you replied to before resolving. Resolution is GraphQL-only
(`resolveReviewThread` mutation, handled by the script) — there's no REST
equivalent.

For each open thread, plan the fix before touching anything: read the full
comment body and the commented line(s), check whether recent commits already
address it. Then sort the decision with the tiers in
`${CLAUDE_PLUGIN_ROOT}/shared/decision-tiers.md`:

- **T4** — the fix is mechanical and unambiguous (style, an obvious bug, a
  naming nit, a missing null check, a test gap the reviewer flagged
  correctly). Apply it, commit, push, reply to the thread referencing what
  changed, resolve it. Proceed without asking.
- **T1–T3** — the comment implies a decision with real weight: it contradicts
  a documented decision or rule, changes a public API or contract, touches
  auth or security in a non-obvious way, requires a schema or migration
  choice, or the suggestion is itself debatable. Stop and ask the operator
  with `AskUserQuestion`: the comment, your read of the tradeoff, two or more
  choices with your recommendation first. Don't guess on these.
- If a comment is flat wrong or not applicable, reply explaining why and
  resolve it — that's not a "significant decision," it's routine review
  hygiene.

Every push here can trigger a fresh Copilot review — after pushing fixes,
re-fetch comments before moving to phase 4, and loop phase 3 until there are
no unresolved actionable threads left.

## Phase 4: Watch CI and fix breaks

Poll directly and react — don't exit on the first failure:

```bash
gh pr checks
```

A `build` check passing does not mean tests passed. Watch for the check the
adapter's `## CI` names as proof that tests ran (often named like
`ci/<provider>: test`), and don't treat its absence as failure while `build`
is still running.

On a **failed** check:

1. Pull the failure logs the way the adapter's `## CI` says — a CI provider's
   MCP tools, where available, are faster and more precise than scraping
   logs. Default: `gh run view --log-failed`.
2. Diagnose the root cause and fix it in the working tree.
3. Commit, push, and resume polling — don't exit the loop.
4. Track failures per check. If the **same** check fails again after a fix
   attempt, try once more; on a third consecutive failure of the same check,
   stop and escalate to the user with the failure detail rather than
   thrashing indefinitely.

Poll on an interval (e.g. every 30–60s via a backgrounded loop), not tight —
CI runs take minutes.

## Phase 5: Merge

Once every check is green (test check specifically passed, nothing pending)
and no unresolved review threads remain:

Use the merge method the adapter's `## Merge` allows; default:

```bash
gh pr merge --merge || gh pr merge --rebase
```

Never `--squash`, whatever an adapter says. No approval is requested before merging — that's the
point of this skill. If the merge itself is rejected by branch protection
(e.g. "review required"), that's a repo policy decision, not something to
bypass with `--admin` — stop and tell the user what blocked it instead of
forcing it through.

## Invariants

- Never squash-merge.
- Never force-bypass branch protection (`--admin`) to push a blocked merge
  through — surface it instead.
- Only interrupt the operator for T1–T3 decisions (conflicts with documented
  decisions, contract or schema changes, contested suggestions) — everything
  else, proceed autonomously.
- Re-check for new review comments after every push; re-check CI after every
  push. A push can invalidate both.
