#!/bin/bash
# Puppets only: import (new part textures), parse check, test headless + windowed.
# Log: .artifacts/test_log_claude_puppet.txt   Sheets: .artifacts/screenshots/puppet_*.png
cd "$(dirname "$0")/.."
G=/Users/zhangtongyang/Downloads/Godot.app/Contents/MacOS/Godot
[ -x "$G" ] || G="$(mdfind "kMDItemCFBundleIdentifier == 'org.godotengine.godot'" | head -1)/Contents/MacOS/Godot"
LOG=.artifacts/test_log_claude_puppet.txt
mkdir -p .artifacts/screenshots
{
  echo "== $(date) =="
  "$G" --headless --path . --import 2>&1 | grep -E "ERROR|WARNING" | grep -v "custom project font" | head -30 || true
  "$G" --headless --path . --check-only --script scripts/puppet.gd 2>&1 | grep -E "SCRIPT ERROR|Parse Error|ERROR" || echo "puppet.gd parses"
  echo "== headless =="
  "$G" --headless --path . --script tests/test_puppet.gd 2>&1 | grep -E "TEST PASS|TEST FAIL|  - |SCRIPT ERROR|ERROR|Invalid" | head -40
  echo "== windowed =="
  "$G" --path . --script tests/test_puppet.gd 2>&1 | grep -E "TEST PASS|TEST FAIL|  - |SCRIPT ERROR|ERROR|Invalid" | head -40
  echo "== done $(date) =="
} > "$LOG" 2>&1
echo "Done. Results: $LOG"
