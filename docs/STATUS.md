# Status
Tasks: T00-T14 complete. Next: T15 Release (prompts/TASKS.md). Open device gates: G3 two-device LAN and T14 "APK runs at 30+ FPS on weakest phone" (no phone/emulator attached here; APK build + local checks pass).

## Done (T14 Android)
- export_presets.cfg: "Android Debug" preset — package com.multiverse.laststand, arm64-v8a, prebuilt (non-gradle) template, landscape/immersive, adaptive icons, INTERNET permission for LAN Arena, output build/android/multiverse-debug.apk; excludes artifacts/tools/tests/docs/prompts/build; no keystore or password values in the repo.
- docs/ANDROID_SETUP.md: step-by-step JDK 17/21 + Android SDK (platform-tools, build-tools, platforms/android-36, cmdline-tools/latest) + export templates 4.8.stable + editor SDK/JDK paths + adb/install + keystore safety + on-phone checks + perf tuning + troubleshooting; tools/export_android.sh helper; .gitignore adds *.jks/*.p12 (build/, *.keystore already ignored).
- Built here: Android debug export template installed outside the repo (Godot user export_templates/4.8.stable), `tools/export_android.sh` exits 0 -> build/android/multiverse-debug.apk (~28 MB, git-ignored); apksigner verify OK (Godot's automatic debug cert; keystore only in Godot user data); aapt: package/version 0.1.0/label/minSdk 24/targetSdk 36/arm64-v8a/launcher activity (landscape)/INTERNET/debuggable/adaptive icons. Not launched on a phone.
- project.godot: config/icon, handheld landscape orientation, ETC2/ASTC texture import enabled (Godot refuses Android export without it); self-made icons assets/icon.png, icon_192.png, icon_adaptive_{fg,bg}_432.png logged in ASSETS.md.
- Touch layout + aim assist: data/input.json larger non-overlapping buttons (ATK/Q/E/R/JUMP/DODGE, radii 40-62), stick radius 84 + idle position, aim_assist tuning; src/input/aim_assist.gd (nearest target in 38° cone, 16 m range, 240°/s turn, flat aiming); main applies assist only for touch input (survival "enemies" group; arena/LAN other fighters; dead skipped); works for LAN host and client (assisted yaw is sent to the host); TouchProvider only active during live runs (hidden/ignored in menus, pause, settings, break reminder, results; stale presses cleared); HUD touch mode hides keyboard ability bar/hints; `--touch` forces touch UI on desktop for previews/tests.
- Graphics presets: data/graphics.json low/medium/high (3D render scale 0.7/0.85/1.0, shadows, particle density 0.5/0.75/1.0, FPS cap 30/60/0, glow), mobile default medium; main applies render scale, sun shadows, Engine.max_fps and ParticlePool density; desktop default stays high.
- FPS counter: Hud top-right "NN FPS" (updates 4×/s, turns orange under 27 FPS) in survival, arena and LAN matches.
- Tests: tests/test_t14.gd (8: touch layout geometry/non-overlap, provider active gating/reset, aim assist math, main survival aim assist + FPS + gating, arena aim assist, graphics presets + particle density, FPS HUD + touch mode, export preset/icons/docs/keystore hygiene); total 146 passing.
- Screenshots: artifacts/t14_touch_survival.png, artifacts/t14_touch_arena.png.

## Verify
- godot --headless --path . --import
- godot --headless --path . --script tests/run_tests.gd
- GODOT=<godot> tools/export_android.sh (needs templates + SDK + JDK per docs/ANDROID_SETUP.md; APK in build/android/)
- Desktop touch preview: godot --path . --windowed -- --touch --hero=titan
- Phone: adb install -r build/android/multiverse-debug.apk; check touch controls, aim assist, FPS counter, SETTINGS -> LOW on weak phones; LAN Arena across two phones (UDP 7777).

## Known
- No Android device/emulator attached: APK is built + statically validated only; on-device 30+ FPS and touch feel are unverified (gate open).
- Godot requires platforms/android-36 exactly (36.1-only SDK fails), cmdline-tools/latest, export templates 4.8.stable and ETC2/ASTC enabled; all documented.
- Aim assist is always on for touch (no UI toggle), only horizontal angle/range (no line-of-sight check), and intentionally off for keyboard/mouse/bots; LAN clients assist only against other fighters.
- Touch layout is fixed to the 1280×720 reference with no safe-area/notch insets, custom remapping or haptics; touch buttons show action labels (Q/E/R/ATK/JUMP/DODGE) without cooldown numbers (cooldown state is not shown on touch).
- FPS counter is a number only (no frame-time graph); release APK/signing and Windows export are T15.
