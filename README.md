# droid-crash-recovery

A Droid plugin that detects and logs interrupted sessions, so you can resume after a crash, computer restart, or unexpected terminal closure.

## How it works

- On every session start, the plugin records that session to its own file at `~/.factory/droid-tracker/sessions/<session_id>.json`, tagged with the current OS **boot id** (boot timestamp)
- On clean exit, that session's file is marked `"exited"` (with `exit_reason` and `ended_at`)
- On the next session start, the plugin scans every session file still marked `"running"`. A session is treated as interrupted only if it is still `"running"` **and** belongs to an *earlier boot* — meaning its process could not have survived the last shutdown/restart
- Sessions still `"running"` from the **current** boot are left alone: those are legitimately open in other terminals, even if idle
- Detected crashes are added to a persistent queue at `~/.factory/droid-tracker/pending.json` and re-surfaced on **every** session start until an *interactive* session sees them. Headless automation sessions (which export `DROID_AUTOMATION=1`) surface the alert but never clear the queue, so a background job that runs first after a boot cannot silently consume your only notification
- A `UserPromptSubmit` heartbeat refreshes each session's `last_seen`, so crash records reflect how long a session was actually active

This per-session + boot-aware design fixes the old single-slot tracker, which falsely flagged any concurrently-open session as crashed and could not distinguish "idle but still open" from "closed."

## What you'll see

When interrupted sessions are detected, Droid is given context like:

> Note: one or more previous Droid sessions did not survive the last shutdown/restart (no clean exit was recorded).
> Interrupted sessions:
> - Session `abc123-...` (dir: `/Users/you/code/myapp`, last active 2026-03-23T10:00:00Z) -> resume with: `droid -r abc123-...`

## Crash log

All interrupted sessions are appended to `~/.factory/droid-tracker/crashes.log`:

```
2026-03-23T14:30:00Z | abc123-... | /Users/you/code/myapp | started 2026-03-23T10:00:00Z | last_seen 2026-03-23T13:55:00Z
```

## Limitations

- Detection is **boot-scoped**: it identifies sessions that did not survive a reboot/crash. A session you simply close cleanly is marked `"exited"` and never flagged.
- A **graceful** shutdown/restart (e.g. a forced OS update) sends open sessions a termination signal, so Droid's `SessionEnd` hook usually fires and those sessions are recorded as `"exited"` — indistinguishable from a normal quit. Only sessions that never got a clean `SessionEnd` are flagged as crashed. The raw `SessionEnd` reason is logged to `~/.factory/droid-tracker/exits.log` to help refine this distinction over time.
- `last_seen` is refreshed on each user prompt via the heartbeat hook; a session with no prompts keeps its start time.

## Requirements

- `jq` — install with `brew install jq`

## Installation

```bash
droid plugin marketplace add https://github.com/jwharrow/droid-crash-recovery
droid plugin install crash-recovery@droid-crash-recovery
```

## Updates

```bash
droid plugin update crash-recovery
```
