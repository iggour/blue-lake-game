#!/bin/bash
# S01 only: parse check, the two S01 tests headless, then one windowed run for screenshots.
cd "$(dirname "$0")/.."
G=/Users/zhangtongyang/Downloads/Godot.app/Contents/MacOS/Godot
[ -x "$G" ] || G="$(mdfind "kMDItemCFBundleIdentifier == 'org.godotengine.godot'" | head -1)/Contents/MacOS/Godot"
LOG=.artifacts/test_log_s01.txt
mkdir -p .artifacts
{
  echo "== $(date) =="
  "$G" --headless --path . --import 2>&1 | grep -E "ERROR" || echo "import ok"
  "$G" --headless --path . --check-only --script scripts/main.gd 2>&1 | grep -E "SCRIPT ERROR|Parse Error|ERROR" || echo "no script errors"
  for t in tests/test_s01_enter.gd tests/test_s01_future.gd tests/test_s02_lost.gd tests/test_s03_mirror.gd tests/test_s04_visitor.gd tests/test_s05_window.gd tests/test_s06_shadow.gd tests/test_s07_red_house.gd tests/test_s08_escape.gd tests/test_prologue_book.gd; do
    echo "== headless $t =="
    "$G" --headless --path . --script "$t" 2>&1 | grep -E "TEST PASS|TEST FAIL|SCRIPT ERROR|ERROR|Invalid" | head -30
  done
  echo "== windowed tests/test_s01_enter.gd =="
  for w in tests/test_s04_visitor.gd tests/test_s05_window.gd tests/test_s06_shadow.gd tests/test_s08_escape.gd tests/test_prologue_book.gd; do "$G" --path . --script "$w" 2>&1 | grep -E "TEST PASS|TEST FAIL|SCRIPT ERROR" | head -30; done  | grep -E "TEST PASS|TEST FAIL|SCRIPT ERROR" | head -30
  echo "== done =="
} > "$LOG" 2>&1
