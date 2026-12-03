# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## What this repo is

A personal [Claude Code plugin marketplace](https://docs.claude.com/en/docs/claude-code/plugins) — a place to build, install, and experiment with plugins. There is no build/lint/test tooling; plugins are POSIX `sh` scripts plus markdown command/skill files, developed by editing and reinstalling.

```
.claude-plugin/marketplace.json   # marketplace manifest, lists all plugins
plugins/<name>/
  .claude-plugin/plugin.json       # plugin manifest (name, version, description)
  hooks/  commands/  agents/  skills/   # whatever the plugin ships
```

## Working with plugins locally

```
/plugin marketplace add .
/plugin install comms@plugboard
/plugin install slog@plugboard
/plugin install autoland@plugboard
/plugin install cleanup@plugboard
/plugin install simple-english@plugboard
/plugin install ask-queue@plugboard
```

After editing a plugin's shipped files, reinstall/reload it in a running session to pick up changes. Every plugin script that needs its own root resolves it from `$0`'s location rather than assuming `CLAUDE_PLUGIN_ROOT` is set, since that variable is only exported to hooks, not to the shell running a slash command's `!` bash block — see the `script_dir=$(cd -- "$(dirname -- "$0")" ...)` pattern in `plugins/*/scripts/*.sh`. New plugin scripts should follow the same pattern.

## Plugins

### `comms` — communication styles

Shapes *how* Claude communicates (response format, tone, register), independent of task content. At most one style is active at a time. Controlled via `/comms:style [<style>|default|list]`.

Architecture:

- **Features** (`plugins/comms/features/<id>/feature.sh`), each one a style, declare `FEATURE_NAME`, `FEATURE_DESC`, `FEATURE_EVENT`, and a `feature_run()` that prints the feature's text contribution to stdout. Sourced by both the dispatcher and the control CLI — must have no side effects at source time.
- **Dispatcher** (`hooks/dispatch.sh <Event>`), wired once per event in `hooks/hooks.json`, reads the active style, runs its `feature_run()` if its `FEATURE_EVENT` matches the firing event, and emits a single hook JSON envelope (`hookSpecificOutput.additionalContext`).
- **State** lives outside the plugin at `${CLAUDE_CONFIG_DIR:-~/.claude}/comms/style`, so it survives plugin reinstalls/updates — one file holding the active feature id, or `default` for no override. `comms-ctl.sh <name>` overwrites it; switching is exclusive by construction, no group bookkeeping needed.
- `lib/comms.sh` is the one shared helper, sourced by both `hooks/dispatch.sh` and `scripts/comms-ctl.sh` — the only place that should read/write this state.

Current styles are `bullets` and `checklist`.

To add a style: create `plugins/comms/features/<id>/feature.sh` following the contract above; if its `FEATURE_EVENT` isn't already wired, add one line to `hooks/hooks.json` pointing that event at `dispatch.sh <Event>`. No other wiring needed — it's auto-listed and auto-selectable.

### `slog` — long-horizon work through a living document

Drives work too large for one chat exchange through a single markdown doc per feature (`docs/work/<slug>.md`) instead of chat back-and-forth. Command-only plugin — no hooks, no toggles.

- `/slog:start <slug>` — scaffold `docs/work/<slug>.md` from `plugins/slog/slog/template.md`, status `draft`.
- `/slog:resume` — find the doc that isn't `done`, report status + next actionable item, continue working it.
- `/slog:list` — list docs under `docs/work/` with their status.

`plugins/slog/scripts/slog.sh` does only the mechanical parts (scaffold, list); each command's markdown inlines the actual working protocol from `plugins/slog/slog/protocol.md` (doc structure, evidence model, lifecycle `draft → agreed → building → done`). Design rationale and the decisions behind the doc format are in `docs/discussion.md` — read it before changing the template or protocol.

### `autoland` — unattended commit-to-merge

`plugins/autoland/skills/autoland/SKILL.md`, `disable-model-invocation: true` — only fires on explicit invocation ("land this PR", or `/autoland:autoland` — skills get auto slash-invocation as `<plugin>:<skill-name>`, so this can't be shortened to a bare `/autoland`), never auto-triggered by the model. No separate `commands/*.md` wrapper: commands and skills are the same underlying mechanism now (a command file and a same-named skill both resolve to the identical slash target), so a wrapper here would just be a second, redundant definition of `/autoland:autoland` with no precedence rule documented between them. The skill's own opening line ("begin at phase 1 immediately, no confirmation needed") carries the "just run it" push instead. Five phases (commit/push/PR → request Copilot review → resolve comments → watch CI and fix breaks → merge), looping back into phases 3/4 whenever a push produces new review comments or new CI results. No hooks, no state.

Self-contained: phase 3 uses its own bundled scripts at `plugins/autoland/skills/autoland/scripts/*.sh` (fetch comments, list review threads, reply, resolve via GraphQL) — no dependency on any personal `~/.claude/skills/` content.

### `cleanup` — dry-run-then-confirm worktree tidying

Single skill (`plugins/cleanup/skills/cleanup/SKILL.md`). Scoped to the current worktree only — never enumerates or touches other worktrees. Phase 1 inventories (read-only): merged remote branch, per-worktree Docker containers, stale dev processes, implemented `plans/*.md`, scratch/secrets files. Phase 2 reports and calls `AskUserQuestion` (multi-select) — nothing is proposed without an explicit action a user can pick. Phase 3 applies only the confirmed categories. Never deletes the worktree itself or its checked-out local branch — that's left to whatever coordinates worktrees at the box level.

### `simple-english` — writing style, layered over the others

Unlike `comms`' styles, this constrains wording/sentence construction, not reply structure — designed to compose with whichever `comms` style is active, not compete with it. Deliberately **not** a `comms` axis: `comms`' redesign collapsed multi-axis complexity into one active-style file on purpose, and this would have undone that; plugins already compose per-event without a shared dispatcher, so there was no need to couple them.

Delivered via `hooks/hooks.json` on `SessionStart`, matcher `startup|resume|clear|fork|compact` — not `UserPromptSubmit`. `SessionStart`'s `compact` matcher exists specifically to re-inject content lost to context summarization, so wiring all 5 matchers gets the same durability as a per-turn hook at a fraction of the repeated cost (checked against the official hooks docs before building this, not assumed). `hooks/session-start.sh` just `cat`s `skills/simple-english/SKILL.md` and JSON-escapes it into `additionalContext` — same pattern as `superpowers`' own `session-start` hook. That SKILL.md is also independently reachable as a model-invoked Skill (no `disable-model-invocation`), so it's one source of truth serving both the ambient injection and on-demand reinforcement.

No on/off toggle — ambient once installed. Rule set is a condensed paraphrase of ASD-STE100 (not the full 53-rule spec) by design; full design rationale, the rejected alternatives (comms axis, `UserPromptSubmit`, Skill-only), and why a bare "use ASD-STE100" name-drop doesn't work are in `docs/work/simple-english.md`.

### `ask-queue` — one inbox for questions from every session

Two hooks plus a local daemon. The `PreToolUse` hook on `AskUserQuestion` (`hooks/pre-ask.sh`) passes the hook input to the daemon, which queues the question, sends a desktop notification, and returns a `deny` whose reason tells the session to keep working on independent work and end its turn when blocked. The `Stop` hook (`hooks/stop-wait.sh`, `asyncRewake: true`) long-polls the daemon in the background; when an answer arrives it prints the answer to stderr and exits 2, which wakes the idle session.

- Daemon: `server/askqd.py`, Python 3 standard library only (the macOS system python3 is 3.9, so no 3.10+ syntax). It listens on `127.0.0.1:${ASKQ_PORT:-7788}`, and also on the machine's tailnet address (from `tailscale ip -4`, else a `100.64.0.0/10` address in `ifconfig`) so the inbox works from a phone. On the tailnet listener, `/hook/*` accepts only peers that `tailscale whois` reports as owned by the same Tailscale user as the daemon. The tailnet address is read at daemon start; if Tailscale is down then, the daemon retries every 30 s. The first hook call starts the daemon. Hooks are thin `sh` wrappers around `server/askq_client.py`, which builds the context, branch, and host on the session's machine and talks to the daemon.
- State: `${CLAUDE_CONFIG_DIR:-~/.claude}/ask-queue/queue.db` (SQLite), outside the plugin.
- Logs: `${CLAUDE_CONFIG_DIR:-~/.claude}/ask-queue/ask-queue.log` holds one line per event and error from the hooks and the daemon (queued, spooled, delivered, hub errors, fallbacks, crashes with tracebacks). It rotates to `ask-queue.log.1` at 5 MB. Check it first when a question or answer goes missing. `askqd.log` has the daemon's raw stderr and HTTP access log.
- Inbox: `server/inbox.html`, served at `/`. `/ask-queue:inbox` opens it.
- Autostart (macOS): `/ask-queue:autostart on` (`scripts/autostart.sh`) installs the LaunchAgent `plugboard.ask-queue`, which starts the hub at login and after a crash. It runs `<state>/launch-hub.sh`, which finds the installed plugin through `installed_plugins.json` at each start. `askqd.py --launchd` exits 0 if a hub already answers on the port. If Tailscale is not up when the daemon starts, the daemon tries the tailnet listener again every 30 s. With autostart on, restart the hub with `launchctl kickstart -k gui/$(id -u)/plugboard.ask-queue`.
- If the daemon cannot start, `pre-ask.sh` prints nothing and the native picker shows as usual.
- Remote sessions: on another tailnet machine, install the plugin, then write the hub URL (for example `http://<laptop-magicdns-name>:7788`, the laptop's Tailscale MagicDNS name) as the only line of `~/.claude/ask-queue/hub`. Questions from that machine then go to the laptop inbox. If the hub is unreachable, questions wait in `~/.claude/ask-queue/spool/` on that machine, and the next `Stop` hook sends them.

Design, spikes, and decisions are in `docs/work/ask-queue.md`.

## Add a plugin

1. `mkdir -p plugins/<name>/.claude-plugin`
2. Write `plugins/<name>/.claude-plugin/plugin.json` (`name`, `version`, `description`).
3. Add its components (`hooks/hooks.json`, `commands/*.md`, `agents/*.md`, `skills/*`). Use `${CLAUDE_PLUGIN_ROOT}` for paths inside the plugin.
4. Register it in `.claude-plugin/marketplace.json` under `plugins`.
