#!/bin/bash
# Prologue only: import, parse check, the prologue test headless and with a window (screenshots p_*).
cd "$(dirname "$0")/.."
G=/Users/zhangtongyang/Downloads/Godot.app/Contents/MacOS/Godot
[ -x "$G" ] || G="$(mdfind "kMDItemCFBundleIdentifier == 'org.godotengine.godot'" | head -1)/Contents/MacOS/Godot"
LOG=.artifacts/test_log_claude_prologue.txt
{
  echo "== $(date) =="
  "$G" --headless --path . --import 2>&1 | grep -E "ERROR" | head -20 || true
  "$G" --headless --path . --check-only --script scripts/prologue_book.gd 2>&1 | grep -E "SCRIPT ERROR|Parse Error|ERROR" || echo "no script errors"
  "$G" --headless --path . --script tests/test_prologue_book.gd 2>&1 | grep -E "TEST PASS|TEST FAIL|SCRIPT ERROR|ERROR" | head -20
  "$G" --path . --script tests/test_prologue_book.gd 2>&1 | grep -E "TEST PASS|TEST FAIL|SCRIPT ERROR|ERROR" | head -20
  echo "== done $(date) =="
} > "$LOG" 2>&1
