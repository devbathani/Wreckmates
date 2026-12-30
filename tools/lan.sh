#!/bin/bash
set -eu
cd "$(dirname "$0")/.."
mkdir -p .tools
godot=${GODOT:-.tools/Godot.app/Contents/MacOS/Godot}
port=${PORT:-24725}
driver=(--path game --script res://tests/lan.gd --)
if [[ "${1:-}" == "--packaged" ]]; then
  godot="build/Wreckmates.app/Contents/MacOS/Wreckmates"
  driver=(-- --loopback-check)
fi
run_peer() {
  "$godot" --headless --verbose --log-file "$PWD/.tools/peer$1.log" "${driver[@]}" "$1" "$port" > ".tools/out$1.log" 2>&1
}
run_peer 1 & host=$!
sleep 1
run_peer 2 & guest=$!
run_peer 3 & third=$!
failed=0
for pid in "$host" "$guest" "$third"; do wait "$pid" || failed=1; done
grep -hE "^(Godot Engine|Three drivers|Rematch|RESULTS |PASS |WARNING:|ERROR:|SCRIPT ERROR:|Leaked instance|Resource still in use|Timeout|Unexpected exit|Check failed)" .tools/out{1,2,3}.log || true
for log in .tools/out{1,2,3}.log; do
  grep -q '^PASS ' "$log" || failed=1
  if grep -Eq 'ERROR:|^WARNING:' "$log"; then failed=1; fi
done
exit "$failed"
