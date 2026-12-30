#!/bin/bash
# Godot can exit successfully after a script error, so check its output too.
set -eu
cd "$(dirname "$0")/.."
godot=${GODOT:-.tools/Godot.app/Contents/MacOS/Godot}
mkdir -p .tools/tests
for test in regression test practice runtime close; do
  log=".tools/tests/$test.log"
  if ! "$godot" --headless --path game --script "res://tests/$test.gd" > "$log" 2>&1; then
    cat "$log"
    exit 1
  fi
  cat "$log"
  if grep -Eq 'ERROR:|^FAIL|^WARNING:' "$log"; then exit 1; fi
done
