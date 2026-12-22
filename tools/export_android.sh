#!/usr/bin/env bash
# T14: build the Android debug APK with the committed "Android Debug" preset.
# Needs Godot 4.8 export templates, Android SDK (platform-tools, build-tools,
# platforms/android-36, cmdline-tools/latest) and JDK 17/21 configured in the
# editor settings — see docs/ANDROID_SETUP.md. Output: build/android/*.apk (ignored).
# Usage: tools/export_android.sh   (set GODOT=/path/to/godot if it is not on PATH)
set -euo pipefail
cd "$(dirname "$0")/.."
GODOT_BIN="${GODOT:-godot}"
mkdir -p build/android
"$GODOT_BIN" --headless --path . --import
"$GODOT_BIN" --headless --path . --export-debug "Android Debug" build/android/multiverse-debug.apk
ls -lh build/android/multiverse-debug.apk
