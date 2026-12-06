#!/bin/bash
# Commit everything not ignored and push to GitHub (iggour/blue-lake-game). Message: .artifacts/commit_msg.txt
# Log: .artifacts/push_log.txt
cd "$(dirname "$0")/.."
{
  echo "== $(date) =="
  git add -A
  git status --short | head -20; echo "... $(git status --short | wc -l) files"
  git commit -q -F .artifacts/commit_msg.txt && git log --oneline -1
  git push origin main 2>&1
  echo "== exit $? =="
} > .artifacts/push_log.txt 2>&1
cat .artifacts/push_log.txt | tail -8
