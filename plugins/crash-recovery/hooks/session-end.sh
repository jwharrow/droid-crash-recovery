#!/usr/bin/env bash
set -euo pipefail

STATE_FILE="$HOME/.factory/droid-tracker/state.json"
[ -f "$STATE_FILE" ] || exit 0

INPUT=$(cat)
SESSION_ID=$(echo "$INPUT" | jq -r '.session_id')
REASON=$(echo "$INPUT" | jq -r '.reason')

# Only update if this is still the same session (guards against multi-terminal edge cases)
CURRENT=$(jq -r '.session_id' "$STATE_FILE")
if [ "$CURRENT" = "$SESSION_ID" ]; then
  jq \
    --arg status "exited" \
    --arg reason "$REASON" \
    --arg ended_at "$(date -u +"%Y-%m-%dT%H:%M:%SZ")" \
    '.status = $status | .exit_reason = $reason | .ended_at = $ended_at' \
    "$STATE_FILE" > "${STATE_FILE}.tmp" && mv "${STATE_FILE}.tmp" "$STATE_FILE"
fi
