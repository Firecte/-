#!/usr/bin/env bash
# 2.15 온라인 방 검사: 방장과 참가자를 함께 띄워 검사용 중계(같은 PC)와 방 코드로 잇는다.
# 사용: GODOT=/path/to/godot tests/online_test.sh   (v2 폴더에서)
set -u
GODOT="${GODOT:-godot}"
cd "$(dirname "$0")/.."
"$GODOT" --headless --path . --script res://tests/lan_test.gd -- host online > /tmp/ember_online_host.log 2>&1 &
HOST=$!
sleep 2
"$GODOT" --headless --path . --script res://tests/lan_test.gd -- client online > /tmp/ember_online_client.log 2>&1
CLIENT=$?
wait $HOST
HOST_RC=$?
grep -E "^(ok|FAIL)|checks" /tmp/ember_online_host.log /tmp/ember_online_client.log
if [ $CLIENT -ne 0 ] || [ $HOST_RC -ne 0 ]; then
  echo "online test failed (host $HOST_RC, client $CLIENT)"
  exit 1
fi
echo "online test passed"
