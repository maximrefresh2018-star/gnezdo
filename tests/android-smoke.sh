#!/usr/bin/env bash
# Run only against the isolated CI emulator (never a personal phone).
set -euo pipefail
APK="${1:-build/arena-fps-debug.apk}"
PKG=com.arenafps.harborshift
mkdir -p build/evidence
adb shell getprop ro.kernel.qemu | tr -d '\r' | grep -qx 1
adb shell wm size 540x960
adb logcat -c
adb install --no-streaming -r "$APK"
adb shell monkey -p "$PKG" -c android.intent.category.LAUNCHER 1
for i in {1..60}; do
  adb logcat -d > build/evidence/logcat.txt
  if grep -q 'ARENA_LOBBY_RENDERED' build/evidence/logcat.txt; then break; fi
  sleep 2
done
grep -q 'ARENA_SCENE_READY actors=6' build/evidence/logcat.txt
grep -q 'FRONTIER_WORLD_READY' build/evidence/logcat.txt
grep -q 'ARENA_LOBBY_RENDERED' build/evidence/logcat.txt
echo 'Lobby rendered; waiting for splash/transition to settle'
sleep 5
adb shell pidof "$PKG"
adb exec-out screencap -p > build/evidence/lobby.png
# Full-screen landscape test. Infer the actual screenshot dimensions.
read -r W H < <(python3 - <<'PY'
import struct
with open('build/evidence/lobby.png','rb') as f:
 b=f.read(24)
 print(*struct.unpack('>II',b[16:24]))
PY
)
test "$W" -gt "$H"
echo "Lobby dimensions: $W x $H"
for i in {1..10}; do
  adb shell input tap "$((W/2))" "$((H*62/100))"
  sleep 3
  adb logcat -d > build/evidence/logcat.txt
  if grep -q 'ARENA_MATCH_STARTED' build/evidence/logcat.txt; then break; fi
done
grep -q 'ARENA_MATCH_STARTED' build/evidence/logcat.txt
echo 'Match started on Android'
sleep 4
adb exec-out screencap -p > build/evidence/match-before.png
adb shell input swipe "$((W*11/100))" "$((H*75/100))" "$((W*11/100))" "$((H*51/100))" 1500
adb shell input swipe "$((W*68/100))" "$((H*50/100))" "$((W*78/100))" "$((H*48/100))" 500
adb exec-out screencap -p > build/evidence/match-after.png
adb shell pidof "$PKG"
adb logcat -d > build/evidence/logcat.txt
# Check game/runtime errors (not unrelated emulator/system app messages).
if grep -E 'godot.*(SCRIPT ERROR|Parse Error|Failed to load script|Program linking failed)' build/evidence/logcat.txt; then exit 1; fi
echo 'ARENA_ANDROID_SMOKE PASS'

