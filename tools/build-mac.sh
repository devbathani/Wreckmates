#!/bin/bash
set -eu
cd "$(dirname "$0")/.."
godot=${GODOT:-.tools/Godot.app/Contents/MacOS/Godot}
mkdir -p build
"$godot" --headless --path game --import
"$godot" --headless --path game --export-release macOS "../build/Wreckmates.app"
codesign --verify --deep --strict --verbose=2 "build/Wreckmates.app"
ditto -c -k --keepParent "build/Wreckmates.app" "build/Wreckmates-macOS.zip"
