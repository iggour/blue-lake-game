#!/bin/bash
# Opens the prologue picture book (序章一) in a window, to play it.
cd "$(dirname "$0")/.."
G=/Users/zhangtongyang/Downloads/Godot.app/Contents/MacOS/Godot
[ -x "$G" ] || G="$(mdfind "kMDItemCFBundleIdentifier == 'org.godotengine.godot'" | head -1)/Contents/MacOS/Godot"
"$G" --path . res://scenes/prologue/prologue_book.tscn
