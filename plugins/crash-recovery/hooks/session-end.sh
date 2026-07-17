#!/usr/bin/env bash
set -euo pipefail

TRACKER_DIR="$HOME/.factory/droid-tracker"
SESSIONS_DIR="$TRACKER_DIR/sessions"
STATE_FILE="$TRACKER_DIR/state.json"

INPUT=$(cat)
SESSION_ID=$(echo "$INPUT" | jq -r '.session_id')
REASON=$(echo "$INPUT" | jq -r '.reason')
NOW=$(date -u +"%Y-%m-%dT%H:%M:%SZ")

SESSION_FILE="$SESSIONS_DIR/$SESSION_ID.json"
[ -f "$SESSION_FILE" ] || exit 0

# Record the raw SessionEnd reason verbatim. A graceful shutdown/restart still
# fires SessionEnd, so its reason is the only signal that could distinguish a
# "killed at shutdown" exit from a deliberate user quit. Log it so we can learn
# what reason a real shutdown produces and refine detection later.
echo "$NOW | $SESSION_ID | reason=$REASON" >> "$TRACKER_DIR/exits.log"

# Mark this specific session as cleanly exited.
jq \
  --arg status "exited" \
  --arg reason "$REASON" \
  --arg ended_at "$NOW" \
  '.status = $status | .exit_reason = $reason | .ended_at = $ended_at' \
  "$SESSION_FILE" > "$SESSION_FILE.tmp" && mv "$SESSION_FILE.tmp" "$SESSION_FILE"

# Keep the global pointer in sync if it referred to this session.
if [ -f "$STATE_FILE" ] && [ "$(jq -r '.session_id' "$STATE_FILE")" = "$SESSION_ID" ]; then
  cp "$SESSION_FILE" "$STATE_FILE"
fi
