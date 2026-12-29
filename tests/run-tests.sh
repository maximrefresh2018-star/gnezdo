#!/usr/bin/env bash
set -euo pipefail
engine="${GODOT:-godot}"
python3 tests/check_visual_assets.py
"$engine" --headless --editor --quit --path .
python3 tools/configure_texture_imports.py
"$engine" --headless --editor --quit --path .
python3 tools/configure_texture_imports.py --verify
for case in self-test sim-test team-sim-test; do
  "$engine" --headless --path . --fixed-fps 60 -- "--$case" | tee "tests/$case.log"
  ! grep -Eq '(^FAIL |SCRIPT ERROR|Missing kit part|ARENA_(SELF|SIM|TEAM_SIM)_TEST FAIL)' "tests/$case.log"
  grep -Eq 'ARENA_(SELF|SIM|TEAM_SIM)_TEST PASS' "tests/$case.log"
  grep -q 'FRONTIER_WORLD_READY' "tests/$case.log"
done
