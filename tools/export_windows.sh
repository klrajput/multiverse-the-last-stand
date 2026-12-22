#!/usr/bin/env bash
# T15: build the Windows x86_64 release (exe + pck) with the committed preset.
# Needs the Godot 4.8 export templates (windows_release_x86_64.exe) installed.
# Output: build/windows/MultiverseTheLastStand.exe and .pck (both git-ignored).
# Usage: tools/export_windows.sh   (set GODOT=/path/to/godot if it is not on PATH)
set -euo pipefail
cd "$(dirname "$0")/.."
GODOT_BIN="${GODOT:-godot}"
mkdir -p build/windows
"$GODOT_BIN" --headless --path . --import
"$GODOT_BIN" --headless --path . --export-release "Windows Desktop" build/windows/MultiverseTheLastStand.exe
ls -lh build/windows/
