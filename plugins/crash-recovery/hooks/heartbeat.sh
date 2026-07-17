#!/usr/bin/env bash
set -euo pipefail

# Refresh a session's last_seen on every user prompt. Without this, last_seen
# is frozen at session start, so a crash record cannot show how long a session
# was actually active before it was interrupted.
TRACKER_DIR="$HOME/.factory/droid-tracker"
SESSIONS_DIR="$TRACKER_DIR/sessions"

INPUT=$(cat 2>/dev/null || true)
SESSION_ID=$(echo "$INPUT" | jq -r '.session_id // empty' 2>/dev/null || true)
[ -n "$SESSION_ID" ] || exit 0

SESSION_FILE="$SESSIONS_DIR/$SESSION_ID.json"
[ -f "$SESSION_FILE" ] || exit 0

NOW=$(date -u +"%Y-%m-%dT%H:%M:%SZ")
jq --arg last "$NOW" '.last_seen = $last' \
  "$SESSION_FILE" > "$SESSION_FILE.tmp" && mv "$SESSION_FILE.tmp" "$SESSION_FILE"
