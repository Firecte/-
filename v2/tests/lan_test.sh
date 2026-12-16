#!/usr/bin/env bash
# LAN 협동 검사: 호스트와 참가자를 함께 띄워 루프백으로 잇는다.
# 사용: GODOT=/path/to/godot tests/lan_test.sh   (v2 폴더에서)
set -u
GODOT="${GODOT:-godot}"
cd "$(dirname "$0")/.."
"$GODOT" --headless --path . --script res://tests/lan_test.gd -- host > /tmp/ember_lan_host.log 2>&1 &
HOST=$!
sleep 2
"$GODOT" --headless --path . --script res://tests/lan_test.gd -- client > /tmp/ember_lan_client.log 2>&1
CLIENT=$?
wait $HOST
HOST_RC=$?
grep -E "^(ok|FAIL)|checks" /tmp/ember_lan_host.log /tmp/ember_lan_client.log
if [ $CLIENT -ne 0 ] || [ $HOST_RC -ne 0 ]; then
  echo "LAN test failed (host $HOST_RC, client $CLIENT)"
  exit 1
fi
echo "LAN test passed"
