#!/bin/bash
# Cross-build the 64-bit Windows game. Runs on this Mac.
set -eu
cd "$(dirname "$0")/.."
godot=${GODOT:-.tools/Godot.app/Contents/MacOS/Godot}
out=build/windows
log=.tools/windows-export.log
mkdir -p "$out"
rm -f "$out/Wreckmates.exe" build/Wreckmates-Windows.zip
"$godot" --headless --path game --import
status=0
"$godot" --headless --path game --export-release "Windows Desktop" "../$out/Wreckmates.exe" > "$log" 2>&1 || status=$?
cat "$log"
# Godot can exit successfully after an export error, so check its output too.
if [ "$status" -ne 0 ] || grep -q 'ERROR:' "$log"; then exit 1; fi
file "$out/Wreckmates.exe" | grep -q 'PE32+ executable.*x86-64'
# -X leaves out macOS metadata that Windows users would see as extra files.
(cd "$out" && zip -X -q "../Wreckmates-Windows.zip" "Wreckmates.exe")
unzip -tq build/Wreckmates-Windows.zip
