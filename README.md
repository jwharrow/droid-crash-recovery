# droid-crash-recovery

A Droid plugin that detects and logs interrupted sessions, so you can resume after a crash, computer restart, or unexpected terminal closure.

## How it works

- On every session start, the plugin records the session ID and working directory to `~/.factory/droid-tracker/state.json`
- On clean exit, the state is updated to `"exited"`
- If the next session starts and the previous state is still `"running"`, a crash is detected — the session is logged and Droid is told about it so it can prompt you to resume

## What you'll see

When a crash is detected, Droid will say something like:

> Your previous Droid session was interrupted unexpectedly. Session ID: `abc123-...` | Directory: `/Users/you/code/myapp` | To resume: `droid -r abc123-...`

## Crash log

All interrupted sessions are appended to `~/.factory/droid-tracker/crashes.log`:

```
2026-03-23T14:30:00Z | abc123-... | /Users/you/code/myapp | started 2026-03-23T10:00:00Z
```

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
