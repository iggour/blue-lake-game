#!/bin/bash
# Opens the S01 style sample on its own (A/D walk, W/S nearer/back, Tab grey checks, Esc quits).
cd "$(dirname "$0")/.."
G=/Users/zhangtongyang/Downloads/Godot.app/Contents/MacOS/Godot
[ -x "$G" ] || G="$(mdfind "kMDItemCFBundleIdentifier == 'org.godotengine.godot'" | head -1)/Contents/MacOS/Godot"
"$G" --headless --path . --import > /dev/null 2>&1
"$G" --path . res://scenes/style_sample/s01_style_sample.tscn
