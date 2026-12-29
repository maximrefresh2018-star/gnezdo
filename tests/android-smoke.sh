#!/usr/bin/env bash
# Run only against the isolated CI emulator (never a personal phone).
set -euo pipefail
APK="${1:-build/arena-fps-debug.apk}"
PKG=com.arenafps.harborshift
mkdir -p build/evidence
adb shell getprop ro.kernel.qemu | tr -d '\r' | grep -qx 1
adb shell wm size 540x960
# Disable Android first-run fullscreen tutorial, but do not suppress ANR or crashes.
adb shell settings put secure immersive_mode_confirmations confirmed
adb logcat -c
adb install --no-streaming -r "$APK"
adb shell monkey -p "$PKG" -c android.intent.category.LAUNCHER 1
# A transient cold-launch Activity recreation can end before engine startup.
# Retry at most once only if no engine scene was started and no app process exists.
sleep 8
adb logcat -d > build/evidence/logcat.txt
if ! grep -q 'ARENA_SCENE_READY' build/evidence/logcat.txt && ! adb shell pidof "$PKG" >/dev/null; then
  adb shell monkey -p "$PKG" -c android.intent.category.LAUNCHER 1
fi
for i in {1..60}; do
  adb logcat -d > build/evidence/logcat.txt
  if grep -q 'ARENA_LOBBY_RENDERED' build/evidence/logcat.txt; then break; fi
  sleep 2
done
grep -q 'ARENA_SCENE_READY actors=8' build/evidence/logcat.txt
grep -q 'FRONTIER_WORLD_READY' build/evidence/logcat.txt
grep 'ARENA_RENDERER' build/evidence/logcat.txt > build/evidence/renderer.txt
cat build/evidence/renderer.txt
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
# UI menu controls are verified with real Android taps and log callbacks.
tap_menu() {
  local xp="$1" yp="$2" action="$3"
  for i in {1..5}; do
    adb shell input tap "$((W*xp/100))" "$((H*yp/100))"
    sleep 3
    adb logcat -d > build/evidence/logcat.txt
    if grep -q "ARENA_MENU $action" build/evidence/logcat.txt; then return; fi
  done
  echo "Missing menu action: $action"; return 1
}
tap_menu 30 40 mode_team
tap_menu 12 40 mode_control
tap_menu 86 7 operative_next
tap_menu 20 74 arsenal
sleep 3
adb exec-out screencap -p > build/evidence/arsenal.png
tap_menu 20 22 weapon_0
tap_menu 32 67 skin_1
sleep 3
adb exec-out screencap -p > build/evidence/arsenal-skin.png
tap_menu 20 94 back
tap_menu 20 84 settings
sleep 3
adb exec-out screencap -p > build/evidence/settings.png
tap_menu 78 50 sensitivity_plus
# Back has been used once already, wait visibly rather than rely on old log.
adb shell input tap "$((W*15/100))" "$((H*93/100))"
sleep 4
# Persistence: restart the isolated test app (not any personal device).
adb shell am force-stop "$PKG"
adb shell monkey -p "$PKG" -c android.intent.category.LAUNCHER 1
for i in {1..20}; do
  sleep 3
  adb logcat -d > build/evidence/logcat.txt
  if grep -q 'ARENA_PREFS_LOADED weapon=0 skin=1 sensitivity=1.1 mode=0 operative=1' build/evidence/logcat.txt; then break; fi
done
grep -q 'ARENA_PREFS_LOADED weapon=0 skin=1 sensitivity=1.1 mode=0 operative=1' build/evidence/logcat.txt
sleep 5
for i in {1..10}; do
  adb shell input tap "$((W*20/100))" "$((H*64/100))"
  sleep 3
  adb logcat -d > build/evidence/logcat.txt
  if grep -q 'ARENA_MATCH_STARTED' build/evidence/logcat.txt; then break; fi
done
grep -q 'ARENA_MATCH_STARTED' build/evidence/logcat.txt
echo 'Match started on Android'
sleep 4
adb exec-out screencap -p > build/evidence/match-before.png
# Advance from the much larger map's spawn toward the real central plaza.
adb shell input swipe "$((W*11/100))" "$((H*75/100))" "$((W*11/100))" "$((H*50/100))" 16000
sleep 2
adb exec-out screencap -p > build/evidence/central-approach.png
adb shell input swipe "$((W*11/100))" "$((H*75/100))" "$((W*11/100))" "$((H*51/100))" 1500
adb shell input swipe "$((W*68/100))" "$((H*50/100))" "$((W*78/100))" "$((H*48/100))" 500
# Verify actual Android touch controls for aiming and switching emitter slot.
adb shell input tap "$((W*1180/1280))" "$((H*460/720))"
sleep 2
adb shell input tap "$((W*1050/1280))" "$((H*475/720))"
sleep 2
adb exec-out screencap -p > build/evidence/match-after.png
# Full view of the central square, plus additional movement to validate the rebuilt map.
adb shell input swipe "$((W*11/100))" "$((H*75/100))" "$((W*11/100))" "$((H*50/100))" 1800
sleep 3
adb exec-out screencap -p > build/evidence/plaza.png
# Inspect the same actual match at full render scale too, without claiming
# the software emulator's frame rate represents physical mobile hardware.
adb shell input tap "$((W*3/100))" "$((H*5/100))"
sleep 4
adb shell input tap "$((W*50/100))" "$((H*54/100))"
sleep 4
tap_menu 83 25 graphics_2
adb shell input tap "$((W*15/100))" "$((H*93/100))"
sleep 4
tap_menu 50 42 resume
sleep 5
adb exec-out screencap -p > build/evidence/plaza-detail.png
adb shell pidof "$PKG"
adb logcat -d > build/evidence/logcat.txt
grep -q 'ARENA_PREFS_SAVED weapon=0 skin=1' build/evidence/logcat.txt
grep -q 'ARENA_AIM_CHANGED true' build/evidence/logcat.txt
grep -q 'ARENA_WEAPON_SLOT 1' build/evidence/logcat.txt
# Check game/runtime errors (not unrelated emulator/system app messages).
if grep -E 'ANR in com\.arenafps\.harborshift|godot.*(SCRIPT ERROR|Parse Error|Failed to load script|Failed loading resource|Failed to load resource|Resource file not found|Program linking failed)' build/evidence/logcat.txt; then exit 1; fi
grep 'ARENA_PROFILE fps=' build/evidence/logcat.txt > build/evidence/frame-profile.txt
echo 'ARENA_ANDROID_SMOKE PASS'

