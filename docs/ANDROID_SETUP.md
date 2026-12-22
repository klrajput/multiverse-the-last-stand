# Android debug APK — step-by-step setup (T14)

The repo ships the export preset (`export_presets.cfg` → **Android Debug**) and the
touch layout / aim assist / graphics presets / FPS counter. Building the APK needs
the Android toolchain on the build machine; nothing secret is stored in the repo.

**Never commit keystores or passwords.** `.gitignore` already excludes
`*.keystore`, `*.jks`, `*.p12`, `.env`, `build/` and `artifacts/`. Debug builds use
Godot's automatic debug keystore under the user profile (see step 7); release
keystores belong outside the repo (see T15 later).

## 1. Install Java (JDK 17 or 21 recommended)

- macOS: `brew install --cask temurin@17` (or download Temurin 17/21).
- Check: `java -version` should print 17+.

## 2. Install the Android SDK

Install Android Studio **or** the command-line tools, then make sure these exist
under one SDK folder (e.g. `~/Library/Android/sdk` on macOS, `%LOCALAPPDATA%\Android\Sdk` on Windows):

- `platform-tools` (`adb`)
- `build-tools;36.0.0` (or newer; Godot also runs `apksigner` from it)
- `platforms;android-36` — **the folder name must be exactly `platforms/android-36`**; a phone SDK
  that only ships `platforms/android-36.1` fails with "Unable to find Android SDK package
  'platforms/android-36'" (install `platforms;android-36` or link `android-36` → `android-36.1`)
- `cmdline-tools;latest` (Godot's SDK check expects `cmdline-tools/latest`)
- Accept all licences: `sdkmanager --licenses`

Quick command-line install (macOS/Linux, with `sdkmanager` on PATH):
```
sdkmanager "platform-tools" "platforms;android-36" "build-tools;36.0.0" "cmdline-tools;latest"
sdkmanager --licenses
```

## 3. Install Godot 4.8 export templates

The engine alone cannot export APKs. In Godot: **Editor → Manage Export Templates →
Download and Install** (must match the editor version, here `4.8.stable`), or
download `Godot_v4.8-stable_export_templates.tpz` from the Godot releases page and
install it from the same dialog. Templates land in the user's Godot data folder
(`export_templates/4.8.stable/`), **not** in the repo.

Check: the folder must contain `android_debug.apk`, `android_release.apk` and
`android_source.zip`.

## 4. Point Godot at the SDK and JDK

**Editor → Editor Settings → Export → Android**:

- `Android SDK Path` → the SDK folder from step 2 (e.g. `/Users/you/Library/Android/sdk`)
- `Java SDK Path` → the JDK folder from step 1 (e.g. `/Library/Java/JavaVirtualMachines/temurin-17.jdk/Contents/Home`)

Restart the editor (or reopen the project) after changing these.

## 4b. Texture import (already committed)

`project.godot` enables **Rendering → Textures → VRAM Compression → Import ETC2 ASTC**
(`rendering/textures/vram_compression/import_etc2_astc=true`). Godot refuses to export
Android without it. The app icon + launcher icons live in `assets/` and are imported;
run `godot --headless --path . --import` once after cloning.

## 5. Connect the phone

- On the phone: **Settings → About phone → tap Build number 7×**, then
  **Developer options → USB debugging** (and "Install via USB" if offered).
- Connect by USB, accept the RSA prompt on the phone, then:
  `adb devices` → the device must show as `device` (not `unauthorized`).
- Alternative: copy the APK to the phone and install it manually (allow "install
  unknown apps" for the file manager).

## 6. Export the debug APK

The preset is already in the repo: **Android Debug**, package
`com.multiverse.laststand`, arm64-v8a, debug (non-gradle) build, landscape,
INTERNET permission (needed for LAN Arena), output `build/android/multiverse-debug.apk`.
`tools/export_android.sh` runs the import + export below for you (`GODOT=/path/to/godot tools/export_android.sh`).

The preset excludes `artifacts/`, `tools/`, `tests/`, `docs/`, `prompts/` and `build/`
from the APK, so dev screenshots and test scripts are not shipped.

Editor: **Project → Export… → Android Debug → Export Project** (uncheck "Export
PCK only"), save to `build/android/multiverse-debug.apk`.

Command line (from the project root):
```
mkdir -p build/android
godot --headless --path . --export-debug "Android Debug" build/android/multiverse-debug.apk
```
`build/` is git-ignored, so the APK is never committed.

## 7. Install and run

```
adb install -r build/android/multiverse-debug.apk
adb shell monkey -p com.multiverse.laststand 1
```
or tap the new **Multiverse** icon on the phone.

First run creates a debug keystore automatically in the user profile
(`~/.android/debug.keystore` on macOS/Linux, `%USERPROFILE%\.android\debug.keystore`
on Windows) on first export; that file must never be copied into the repo. If
export complains about a missing debug keystore, let Godot create it, or make one
outside the repo:
```
keytool -keyalg RSA -genkeypair -alias androiddebugkey -keypass android \
  -keystore ~/.android/debug.keystore -storepass android -dname "CN=Android Debug,O=Android,C=US" \
  -validity 9999 -deststoretype pkcs12
```

For device logs while testing:
```
adb logcat -s godot:V
```

**Verified in this repo (T14):** with the templates installed and the SDK/JDK above,
`godot --headless --path . --export-debug "Android Debug" build/android/multiverse-debug.apk`
exits 0 and produces a ~30 MB APK (`build/android/`, git-ignored) that `apksigner verify`
accepts; `aapt dump` shows package `com.multiverse.laststand`, version 0.1.0, label
"Multiverse: The Last Stand", minSdk 24, targetSdk 36, arm64-v8a native libs, launcher
activity `com.godot.game.GodotApp` (landscape), adaptive icons, debuggable, and
`android.permission.INTERNET`. The debug certificate is Godot's automatic debug key
(stored in the Godot user data folder, `godot/keystores/debug.keystore`; on older
setups `~/.android/debug.keystore`) — no keystore file is committed or placed in the
repo. The APK has **not** been run on a physical phone in this environment (no device
attached), so the 30+ FPS on-device check is still yours to do in step 8.

## 8. What to check on the phone

- The game opens in **landscape**, shows the main menu, and the touch controls
  appear in a run (left floating stick, right look-drag, ATK / Q / E / R / JUMP /
  DODGE buttons). Touch controls are hidden in menus and while paused.
- **Aim assist**: drag the camera near an enemy and it gently turns toward the
  nearest target inside the forward cone (mouse/keyboard play is unchanged).
- **FPS counter**: top-right of the HUD (left of PAUSE), updates about 4× per
  second and turns orange below 27 FPS. On a weak phone, pick **SETTINGS →
  Graphics preset → LOW** (70% 3D resolution, no shadows, 50% particles, 30 FPS cap).
- **LAN Arena** on phones: host shows its LAN IP in the lobby; the other phone
  joins with it; both need to be on the same Wi-Fi and UDP 7777 allowed. The APK
  requests the Android INTERNET permission for this.
- **Touch aim + movement** together: stick in the left half, look-drag anywhere
  else, buttons on the right; multi-touch is supported.

## 9. Performance target (T14 check)

Target: **30+ FPS on the weakest supported phone**. Measure with the HUD FPS
counter on the LOW preset; if it dips, the next knobs are `data/graphics.json`
(`low.render_scale`, `low.particle_scale`, `low.max_fps`) and `data/input.json`
(aim-assist turn rate / cone). Keep tuning numbers in `data/*.json`, never in code.

## 10. Troubleshooting

| Symptom | Fix |
|---|---|
| "Export templates for platform Android are not installed" | Step 3: install templates matching the editor version (4.8.stable). |
| "Android SDK path is not configured" / "Invalid Android SDK path" | Step 4: set the SDK path in Editor Settings; ensure `platform-tools`, `build-tools` and `platforms` exist. |
| "Java SDK path is not configured" / `keytool` errors | Step 4: point Java SDK Path at a JDK 17/21 folder (not just a JRE). |
| `adb devices` shows `unauthorized` | Accept the USB-debugging prompt on the phone; try another cable/port. |
| Install fails with `INSTALL_FAILED_UPDATE_INCOMPATIBLE` | Uninstall the old app first: `adb uninstall com.multiverse.laststand`. |
| App opens but no touch controls | Controls only exist during a run; start PLAY/ARENA. Check `--touch` was not required (real phones enable touch automatically). |
| LAN cannot connect between phones | Same Wi-Fi, host's LAN IP entered on the client, UDP 7777 allowed on the host/router; INTERNET permission is enabled in the preset. |
| Export succeeded but text/icon missing | Ensure templates + `assets/icon*.png` were imported; run `godot --headless --path . --import` before exporting. |
