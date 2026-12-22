# Status
Tasks: T00-T15 complete (release build). Open hardware/people gates: G3 two-device LAN, T14 "APK 30+ FPS on weakest phone", T15 "a friend installs and plays with no help" — builds and docs are ready for all three.
## Done (T15 Release)
- Profile: tools/profile.gd (menu, wave1, heaviest wave of 24 enemies, boss, arena4; windowed frame-time/draws/prims/objects + headless CPU + `--only/--quality/--nocap`); docs/PERF.md has method, before/after, causes and next steps.
- Frame-cost fixes (high preset, 1280x720 M3): heaviest wave FPS 90 -> 103-108, prims 346k -> 65k, draws 481 -> ~280, objects 1052 -> ~530; arena draws 603 -> ~270-330, prims 145k -> ~60k (FPS stays 80-93: four hero visuals/render submission dominate, not shadows/fill); menu/wave1 draws -24%/-36%, prims -24%/-67%.
- Shadow pass: only main bodies + arena cover cast shadows (city blocks, border posts, hero costumes/visors/pixels, enemy extras/fins/shields are OFF): shadow casters menu 51->8, wave1 63->12, heaviest 94->22, arena 118->14; data/arena.json `lighting` = shadow distance 34 m (was 65), 2 PSSM splits.
- Enemy body capsule now data-driven low-poly (16 radial x 4 rings vs 64x8; data/enemies.json) and only the body casts a shadow -> heaviest-wave prims -81%.
- CPU/UI churn: Hud caches label strings; ArenaHud dirty-checks labels/timer/feed and ArenaMode + LanArenaClient refresh it at 10 Hz (was 60); Enemy decoy lookup skipped unless Decoy.active_count > 0 (immediate taunt kept); dead `glow` graphics key removed.
- Windows release export: "Windows Desktop" preset (x86_64, release, separate .pck, ASSETS.md shipped, dev folders excluded, no Wine/rcedit dependency, unsigned) + tools/export_windows.sh; export exits 0 -> build/windows/MultiverseTheLastStand.exe (100 MB PE32+ x86-64) + .pck (1.8 MB, has ASSETS.md, 0 dev files). Not launched on Windows here (no Windows/Wine).
- Android rebuilt with credits/perf: build/android/multiverse-debug.apk (28 MB, signed, landscape, INTERNET, assets/ASSETS.md inside, dev folders excluded); build/ stays git-ignored.
- Credits: src/ui/credits_page.gd parses res://ASSETS.md at runtime and lists every row (asset, licence, source, use) in a scrollable page; MainMenu CREDITS button; Esc/BACK returns to menu; ASSETS.md included in both presets; docs/screenshots/arena.png added + logged.
- Player README rewritten for players (modes, heroes, keyboard/touch controls, Windows/Android install, settings/FPS/graphics, progression/save, LAN steps, tips, troubleshooting, credits, builder links); new docs/BUILD.md (Windows+Android export, verification); README links BUILD/ANDROID_SETUP/PERF.
- Bug sweep: daily-mission tests were real-date dependent (failed when the clock passed 2026-12-22) -> Progression.pin_date()/clear_date_pin(), pins survive setup, tests pin + clean up (game logic unchanged); arena showed the "Tab · COLLECTION" hint without a collection panel -> hidden outside Survival; dead glow key removed; ArenaHud labels named; LAN selftest + arena_sim + full suite green after all changes.
- Tests: tests/test_t15.gd (6: credits page covers every ASSETS.md row, menu credits/Esc/BACK flow, arena collection hint, Android+Windows presets, perf data + enemy low-poly + hero shadow budget + Decoy counter + ArenaHud dirty checks, README/PERF/BUILD docs); total 152 passing. Screenshots: artifacts/t15_menu.png, t15_credits.png, t15_survival.png, t15_arena.png.
## Verify
- godot --headless --path . --import ; godot --headless --path . --script tests/run_tests.gd  (152 tests, 0 failed)
- GODOT=<godot> tools/export_windows.sh ; GODOT=<godot> tools/export_android.sh  (see docs/BUILD.md / docs/ANDROID_SETUP.md)
- tools/lan_selftest.sh (LAN_SELFTEST PASS) ; tools/arena_sim.gd ; tools/profile.gd (docs/PERF.md)
- Builds (git-ignored): build/windows/MultiverseTheLastStand.exe + .pck ; build/android/multiverse-debug.apk
## Known
- No Windows machine, Android device or second person here: exe/pck and APK are built + statically validated only; two-device LAN, phone FPS and "friend installs and plays" remain for real hardware/people.
- Windows exe keeps default Godot icon/version metadata (modify_resources=false avoids Wine/rcedit) and is unsigned -> SmartScreen "More info -> Run anyway"; ship exe + pck together.
- Arena FPS 80-93 on this 120 Hz Mac; four hero visuals (~35-56 meshes each incl. outlines) dominate; no LOD/merged costumes yet; weak phones rely on LOW preset (30 FPS cap).
- Boss profiled only with Void Beast + 4 minions; headless CPU flat at 6.9 ms/frame; windowed profile numbers are +/-10-15% under ProMotion.
- Out of scope/unchanged: no gamepad, rebinding or accessibility menu, no cloud saves/accounts/internet play.
