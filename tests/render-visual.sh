#!/usr/bin/env bash
# Real rendered desktop QA views for iteration, separate from Android evidence.
set -euo pipefail
mkdir -p build/evidence
touch build/.gdignore
export LIBGL_ALWAYS_SOFTWARE=1
timeout 240 xvfb-run -a -s '-screen 0 1280x720x24' godot --path . --rendering-method gl_compatibility --resolution 1280x720 --audio-driver Dummy -- --visual-test > build/visual.log 2>&1
cat build/visual.log
grep -q 'ARENA_VISUAL_TEST PASS' build/visual.log
! grep -Eq 'SCRIPT ERROR|Parse Error|ARENA_VISUAL_TEST FAIL' build/visual.log
test -s build/evidence/visual-staged-plaza.png
test -s build/evidence/visual-live-plaza.png
