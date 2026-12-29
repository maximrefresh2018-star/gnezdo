#!/usr/bin/env bash
set -euo pipefail
engine="${GODOT:-godot}"
"$engine" --headless --editor --quit --path .
for case in self-test sim-test; do
  "$engine" --headless --path . --fixed-fps 60 -- "--$case" 2>&1 | tee "tests/$case.log"
  ! grep -Eq '(^FAIL |SCRIPT ERROR|ARENA_(SELF|SIM)_TEST FAIL)' "tests/$case.log"
  grep -Eq 'ARENA_(SELF|SIM)_TEST PASS' "tests/$case.log"
done
