#!/bin/bash
# Claude's full check: import, parse check, every test headless, then every test with a window
# (screenshots -> .artifacts/screenshots/). Log: .artifacts/test_log_claude.txt
cd "$(dirname "$0")/.."
G=/Users/zhangtongyang/Downloads/Godot.app/Contents/MacOS/Godot
[ -x "$G" ] || G="$(mdfind "kMDItemCFBundleIdentifier == 'org.godotengine.godot'" | head -1)/Contents/MacOS/Godot"
LOG=.artifacts/test_log_claude.txt
mkdir -p .artifacts/screenshots
{
  echo "== $(date) =="
  echo "== import =="
  "$G" --headless --path . --import 2>&1 | grep -E "ERROR|WARNING" | grep -v "custom project font" | head -30 || true
  echo "== parse check =="
  for s in scripts/*.gd scripts/*/*.gd; do "$G" --headless --path . --check-only --script "$s"; done 2>&1 | grep -E "SCRIPT ERROR|Parse Error|ERROR" || echo "no script errors"
  echo "== main scene 120 frames =="
  "$G" --headless --path . --quit-after 120 2>&1 | grep -E "SCRIPT ERROR|ERROR" || echo "no runtime errors"
  for t in tests/test_*.gd; do
    echo "== headless $t =="
    "$G" --headless --path . --script "$t" 2>&1 | grep -E "TEST PASS|TEST FAIL|SCRIPT ERROR|ERROR|Invalid" | head -40
  done
  for t in tests/test_prologue_book.gd tests/test_s01_enter.gd tests/test_s01_future.gd tests/test_s02_lost.gd tests/test_s03_mirror.gd tests/test_s04_visitor.gd tests/test_s05_window.gd tests/test_s06_shadow.gd tests/test_s07_red_house.gd tests/test_s08_escape.gd; do
    echo "== windowed $t =="
    "$G" --path . --script "$t" 2>&1 | grep -E "TEST PASS|TEST FAIL|SCRIPT ERROR|ERROR|Invalid" | head -40
  done
  echo "== done $(date) =="
} > "$LOG" 2>&1
echo "Done. Results: $LOG"
