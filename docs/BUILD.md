# Building Multiverse: The Last Stand

All builds go into the git-ignored `build/` folder. Never commit builds, keystores or passwords.
The repo ships two export presets in `export_presets.cfg`: **Windows Desktop** (release, x86_64) and
**Android Debug** (arm64, debug). Both include `ASSETS.md` (the in-game CREDITS page reads it) and
exclude `artifacts/`, `tools/`, `tests/`, `docs/`, `prompts/` and `build/`.

Requirements: Godot 4.8 (standard build, not .NET) and the matching **4.8.stable export templates**
(Editor → Manage Export Templates → Download and Install). The templates are stored outside the repo.

## Windows (x86_64 release)

```
GODOT=/path/to/godot tools/export_windows.sh
```
Equivalent to:
```
godot --headless --path . --import
godot --headless --path . --export-release "Windows Desktop" build/windows/MultiverseTheLastStand.exe
```
Output: `build/windows/MultiverseTheLastStand.exe` + `build/windows/MultiverseTheLastStand.pck`.
Distribute both files together; the game reads the `.pck` next to the executable.

- The preset uses `application/modify_resources=false` so it builds on macOS/Linux without Wine or
  `rcedit`; the exe keeps the default Godot icon/version metadata. If you want a custom exe icon and
  version block on Windows, install `rcedit` (or Wine) and set `application/modify_resources=true`
  plus `application/icon="res://assets/icon_192.png"` in the Windows preset (editor: Export → Windows
  Desktop → Application → Icon).
- Unsigned: Windows SmartScreen will show "More info → Run anyway" on first launch. For a public
  release, code-sign the exe; never store the certificate or password in the repo.
- The build was verified on macOS: export exits 0, the exe is a PE32+ x86-64 executable and the pck
  contains the game resources + `ASSETS.md`; it was not launched on Windows in this environment.
- `--export-debug "Windows Desktop"` works too and adds the debug console wrapper.

## Android (debug APK)

See [ANDROID_SETUP.md](ANDROID_SETUP.md) for the JDK/SDK/templates setup. Short version:
```
GODOT=/path/to/godot tools/export_android.sh
# or: godot --headless --path . --export-debug "Android Debug" build/android/multiverse-debug.apk
```
Install with `adb install -r build/android/multiverse-debug.apk`, or copy the APK to the phone.

## Verifying a build

```
unzip -l build/android/multiverse-debug.apk | grep -E "assets/|lib/"      # pck + arm64 libs + ASSETS.md
strings build/windows/MultiverseTheLastStand.pck | grep -m1 "ASSETS.md"   # credits file shipped
```
(Exact `aapt`/`apksigner` checks for the APK are in [ANDROID_SETUP.md](ANDROID_SETUP.md).)

## Tests and tools

```
godot --headless --path . --import
godot --headless --path . --script tests/run_tests.gd
GODOT=/path/to/godot tools/lan_selftest.sh       # two-process LAN match
godot --headless --path . --script tools/arena_sim.gd -- --difficulty=normal --duration=90
godot --path . --windowed --rendering-driver opengl3 --script tools/profile.gd -- --mode=windowed   # frame costs, see PERF.md
```
