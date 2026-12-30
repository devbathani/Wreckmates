#!/bin/bash
# Wreckmates on a Mac: fetch the right Godot once, import the game, then play.
#   bash play.sh           set up if needed, then start the game
#   bash play.sh --setup   set up only
set -euo pipefail
cd "$(dirname "$0")"
release=https://github.com/godotengine/godot/releases/download/4.8-stable
godot=${GODOT:-.tools/Godot.app/Contents/MacOS/Godot}

if [ "$(uname -s)" != Darwin ]; then
  echo "This script is for macOS. On Windows, use play.ps1." >&2
  exit 1
fi

if [ ! -x "$godot" ]; then
  if [ -n "${GODOT:-}" ]; then
    echo "GODOT is set, but there is no program at: $GODOT" >&2
    exit 1
  fi
  if [ "$(sysctl -n hw.optional.arm64 2>/dev/null || echo 0)" = 1 ]; then
    file=Godot_v4.8-stable_macos.arm64.zip
    sum=dfeed8673bc0795672fd895cec7ec0b0a7fe11185b1bff75cfe9883af6f1868a
  else
    file=Godot_v4.8-stable_macos.x86_64.zip
    sum=257f25b6b488a922db01ada7bb417284d77b8655cde27bb7f52a2835db39fdde
  fi
  mkdir -p .tools
  echo "Downloading Godot 4.8 (about 70 MB, first run only)..."
  curl -fL --retry 3 --progress-bar -o .tools/godot.zip "$release/$file"
  if ! echo "$sum  .tools/godot.zip" | shasum -a 256 -c - >/dev/null 2>&1; then
    rm -f .tools/godot.zip
    echo "The Godot download did not match its published checksum, so it was removed. Try again." >&2
    exit 1
  fi
  ditto -x -k .tools/godot.zip .tools
  rm -f .tools/godot.zip
fi

echo "Preparing the arenas. The first time can take a minute..."
"$godot" --headless --path game --import
if [ "${1:-}" = --setup ]; then
  echo "Ready. Start the game with: bash play.sh"
  exit 0
fi
exec "$godot" --path game
