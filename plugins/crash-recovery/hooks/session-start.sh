#!/usr/bin/env bash
set -euo pipefail

TRACKER_DIR="$HOME/.factory/droid-tracker"
STATE_FILE="$TRACKER_DIR/state.json"
CRASH_LOG="$TRACKER_DIR/crashes.log"
mkdir -p "$TRACKER_DIR"

INPUT=$(cat)
SESSION_ID=$(echo "$INPUT" | jq -r '.session_id')
CWD=$(echo "$INPUT" | jq -r '.cwd')

# Check if the previous session ended cleanly
if [ -f "$STATE_FILE" ]; then
  PREV_STATUS=$(jq -r '.status' "$STATE_FILE")

  if [ "$PREV_STATUS" = "running" ]; then
    PREV_SESSION=$(jq -r '.session_id' "$STATE_FILE")
    PREV_CWD=$(jq -r '.cwd' "$STATE_FILE")
    STARTED_AT=$(jq -r '.started_at' "$STATE_FILE")
    TIMESTAMP=$(date -u +"%Y-%m-%dT%H:%M:%SZ")

    # Append to crash log
    echo "$TIMESTAMP | $PREV_SESSION | $PREV_CWD | started $STARTED_AT" >> "$CRASH_LOG"

    # Inject context so Droid surfaces this to the user at session start
    jq -n \
      --arg sid "$PREV_SESSION" \
      --arg cwd "$PREV_CWD" \
      --arg started "$STARTED_AT" '{
        hookSpecificOutput: {
          hookEventName: "SessionStart",
          additionalContext: ("Note: your previous Droid session was interrupted unexpectedly (crash, restart, or terminal closed).\nSession ID: " + $sid + "\nDirectory: " + $cwd + "\nStarted: " + $started + "\nTo resume it, run: droid -r " + $sid)
        }
      }'
  fi
fi

# Record current session as running (no SessionEnd has fired yet)
jq -n \
  --arg session_id "$SESSION_ID" \
  --arg cwd "$CWD" \
  --arg started_at "$(date -u +"%Y-%m-%dT%H:%M:%SZ")" \
  '{session_id: $session_id, cwd: $cwd, status: "running", started_at: $started_at}' \
  > "$STATE_FILE"
