#!/usr/bin/env bash
set -euo pipefail

TRACKER_DIR="$HOME/.factory/droid-tracker"
SESSIONS_DIR="$TRACKER_DIR/sessions"
STATE_FILE="$TRACKER_DIR/state.json"
CRASH_LOG="$TRACKER_DIR/crashes.log"
PENDING_FILE="$TRACKER_DIR/pending.json"
mkdir -p "$SESSIONS_DIR"
[ -f "$PENDING_FILE" ] || echo '[]' > "$PENDING_FILE"

INPUT=$(cat)
SESSION_ID=$(echo "$INPUT" | jq -r '.session_id')
CWD=$(echo "$INPUT" | jq -r '.cwd')
NOW=$(date -u +"%Y-%m-%dT%H:%M:%SZ")

# Automation sessions (standup, health-check, other headless `droid exec` runs)
# export DROID_AUTOMATION=1. They may SURFACE pending crashes but must never
# CLEAR them, otherwise a headless job that starts before your interactive
# session would silently consume the only notification you ever get.
IS_AUTOMATION=0
[ -n "${DROID_AUTOMATION:-}" ] && IS_AUTOMATION=1

# Identify the current OS boot. Any session whose recorded boot differs from
# this one cannot still be alive: its process was killed at shutdown/crash.
boot_epoch() {
  if command -v sysctl >/dev/null 2>&1 && sysctl -n kern.boottime >/dev/null 2>&1; then
    # Match " sec = N"; the leading space avoids matching "usec = N".
    sysctl -n kern.boottime | sed -E -n 's/.* sec = ([0-9]+).*/\1/p'
  elif [ -r /proc/stat ]; then
    awk '/^btime/{print $2}' /proc/stat
  else
    echo "unknown"
  fi
}
BOOT_ID=$(boot_epoch)

# Detect sessions that did not survive the previous boot. These are genuine
# interruptions (crash, restart, terminal closed) because no SessionEnd fired
# AND they belong to an earlier boot. Sessions still "running" from the CURRENT
# boot are legitimately open in other terminals and are left untouched.
for f in "$SESSIONS_DIR"/*.json; do
  [ -e "$f" ] || continue
  STATUS=$(jq -r '.status // "running"' "$f")
  [ "$STATUS" = "running" ] || continue

  S_BOOT=$(jq -r '.boot_id // "unknown"' "$f")
  [ "$S_BOOT" = "$BOOT_ID" ] && continue   # same boot -> still open, skip

  S_ID=$(jq -r '.session_id' "$f")
  [ "$S_ID" = "$SESSION_ID" ] && continue

  S_CWD=$(jq -r '.cwd' "$f")
  S_START=$(jq -r '.started_at' "$f")
  S_LAST=$(jq -r '.last_seen // .started_at' "$f")

  echo "$NOW | $S_ID | $S_CWD | started $S_START | last_seen $S_LAST" >> "$CRASH_LOG"

  # Mark the session file so it is not detected again.
  jq --arg status "crashed" --arg ended_at "$NOW" \
    '.status = $status | .ended_at = $ended_at' \
    "$f" > "$f.tmp" && mv "$f.tmp" "$f"

  # Add to the persistent pending queue (dedup by session_id). The queue
  # survives across sessions until an interactive session acknowledges it.
  jq --arg id "$S_ID" --arg cwd "$S_CWD" --arg start "$S_START" \
     --arg last "$S_LAST" --arg detected "$NOW" \
     'if any(.[]; .session_id == $id) then .
      else . + [{session_id:$id, cwd:$cwd, started_at:$start, last_seen:$last, detected_at:$detected}] end' \
     "$PENDING_FILE" > "$PENDING_FILE.tmp" && mv "$PENDING_FILE.tmp" "$PENDING_FILE"
done

# Prune finished session files (exited/crashed) older than 60 days. Running
# sessions are never pruned, regardless of age, so an open idle session is kept.
RETENTION_DAYS=60
while IFS= read -r f; do
  [ -e "$f" ] || continue
  STATUS=$(jq -r '.status // "running"' "$f")
  [ "$STATUS" = "running" ] && continue
  rm -f "$f"
done < <(find "$SESSIONS_DIR" -maxdepth 1 -name '*.json' -type f -mtime +"$RETENTION_DAYS" 2>/dev/null)

# Record the current session as running for this boot.
jq -n \
  --arg session_id "$SESSION_ID" \
  --arg cwd "$CWD" \
  --arg started_at "$NOW" \
  --arg boot_id "$BOOT_ID" \
  '{session_id: $session_id, cwd: $cwd, status: "running", started_at: $started_at, last_seen: $started_at, boot_id: $boot_id}' \
  > "$SESSIONS_DIR/$SESSION_ID.json"

# Keep a pointer to the most recent session for backward compatibility.
cp "$SESSIONS_DIR/$SESSION_ID.json" "$STATE_FILE"

# Surface ALL pending interrupted sessions (not just ones detected this run), so
# a notification is never lost to a headless automation that happened to start
# first. Interactive sessions clear the queue once shown; automation sessions
# leave it intact for the next human-driven session.
PENDING_COUNT=$(jq 'length' "$PENDING_FILE")
if [ "$PENDING_COUNT" -gt 0 ]; then
  CTX=$(jq -r '.[] | "- Session \(.session_id) (dir: \(.cwd), last active \(.last_seen)) -> resume with: droid -r \(.session_id)"' "$PENDING_FILE")
  jq -n --arg ctx "$CTX" '{
    hookSpecificOutput: {
      hookEventName: "SessionStart",
      additionalContext: ("IMPORTANT: Before doing anything else, tell the user directly that one or more previous Droid sessions did not survive the last shutdown/restart (no clean exit was recorded). List each interrupted session and its resume command exactly as given here:\n" + $ctx)
    }
  }'

  if [ "$IS_AUTOMATION" -eq 0 ]; then
    echo '[]' > "$PENDING_FILE"
  fi
fi
