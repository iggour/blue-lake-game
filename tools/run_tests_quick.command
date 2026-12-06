#!/bin/bash
# Headless only, no screenshots: import + parse check + every test. Writes .artifacts/test_log_quick.txt.
cd "$(dirname "$0")/.."
G=/Users/zhangtongyang/Downloads/Godot.app/Contents/MacOS/Godot
[ -x "$G" ] || G="$(mdfind "kMDItemCFBundleIdentifier == 'org.godotengine.godot'" | head -1)/Contents/MacOS/Godot"
LOG=.artifacts/test_log_quick.txt
mkdir -p .artifacts
{
  echo "== $(date) =="
  "$G" --headless --path . --import 2>&1 | grep -E "ERROR" | grep -v "custom project font" || echo "import ok"
  echo "== parse check =="
  for s in scripts/*.gd; do "$G" --headless --path . --check-only --script "$s"; done 2>&1 | grep -E "SCRIPT ERROR|Parse Error|ERROR" || echo "no script errors"
  for t in tests/test_*.gd; do
    echo "== headless $t =="
    "$G" --headless --path . --script "$t" 2>&1 | grep -E "TEST PASS|TEST FAIL|SCRIPT ERROR|ERROR|Invalid" | head -40
  done
  echo "== done =="
} > "$LOG" 2>&1
