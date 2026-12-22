#!/usr/bin/env bash
# T13 two-instance LAN smoke test (headless): host + client join, bots fill the
# two empty slots, a short match runs, and both sides must report the result.
# Usage: tools/lan_selftest.sh   (set GODOT=/path/to/godot if it is not on PATH)
# Optional: LAN_PORT=7790 LAN_DURATION=18 LAN_DIFFICULTY=normal
set -u
cd "$(dirname "$0")/.."
GODOT_BIN="${GODOT:-godot}"
PORT="${LAN_PORT:-7790}"
DURATION="${LAN_DURATION:-18}"
DIFFICULTY="${LAN_DIFFICULTY:-normal}"
HOST_LOG="$(mktemp -t lan_host.XXXXXX)"
CLIENT_LOG="$(mktemp -t lan_client.XXXXXX)"
"$GODOT_BIN" --headless --path . -- --lan-host="$PORT" --lan-auto --lan-selftest --lan-duration="$DURATION" --lan-hero=titan --lan-difficulty="$DIFFICULTY" >"$HOST_LOG" 2>&1 &
HOST_PID=$!
sleep 1
"$GODOT_BIN" --headless --path . -- --lan-join="127.0.0.1:$PORT" --lan-auto --lan-selftest --lan-hero=phantom >"$CLIENT_LOG" 2>&1 &
CLIENT_PID=$!
for _i in $(seq 1 "$((DURATION + 22))"); do
  if ! kill -0 "$HOST_PID" 2>/dev/null && ! kill -0 "$CLIENT_PID" 2>/dev/null; then
    break
  fi
  sleep 1
done
kill "$HOST_PID" "$CLIENT_PID" 2>/dev/null
wait "$HOST_PID" 2>/dev/null
wait "$CLIENT_PID" 2>/dev/null
fail=0
for side in host client; do
  if [ "$side" = "host" ]; then log="$HOST_LOG"; else log="$CLIENT_LOG"; fi
  echo "=== $side ==="
  grep -E "LAN_(STARTED|RESULT|POS|PEER_LEFT|BOT_TAKEOVER)" "$log" || true
  if ! grep -q "LAN_STARTED" "$log" || ! grep -q "LAN_RESULT" "$log"; then
    fail=1
  fi
  if grep -qE "SCRIPT ERROR|Failed to load" "$log"; then
    fail=1
  fi
done
rm -f "$HOST_LOG" "$CLIENT_LOG"
if [ "$fail" -eq 0 ]; then
  echo "LAN_SELFTEST PASS"
else
  echo "LAN_SELFTEST FAIL"
fi
exit "$fail"
