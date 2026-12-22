# Status
Tasks: T00-T10 complete. Next: T11 Progression (prompts/TASKS.md).

## Done (T10 UI)
- Flow in `src/main.gd`: windowed launch -> MainMenu -> HeroSelect -> run -> results (Run Again / Daily Rift / Main Menu); headless and `--hero=<id>` still jump straight into a run. HeroPicker removed.
- `src/ui/main_menu.gd`: MULTIVERSE / THE LAST STAND over the rotating stage hero; PLAY (primary), DAILY RIFT, SETTINGS, QUIT (hidden on mobile); keys 1/2/3; Bungee + Chakra Petch, slanted shard buttons.
- `src/ui/hero_select.gd`: rotating 3D hero on the arena stage (rebuilt per hero), hero file (role, HP/DMG/SPEED, tagline, 4 abilities with hotkey + description from data/heroes.json), three hero cards, START RUN / BACK, daily badge; keys 1/2/3 select, Enter start, Esc back.
- `src/ui/shard_button.gd` + `src/ui/ui_theme.gd` helpers: parallelogram buttons (primary/secondary/ghost/card, selected, hover/focus/pressed, drop shadow) and shard panels from one code-built Theme.
- `src/ui/pause_menu.gd`: RESUME, SETTINGS, RESTART RUN, MAIN MENU; Esc resumes; tree is paused (process_mode split: game nodes PAUSABLE, menus/settings/reminder ALWAYS); HUD PAUSE button + "Esc · PAUSE" hint.
- `src/ui/settings_panel.gd` + `data/settings.json` + `src/core/game_settings.gd`: master volume (Master bus), look sensitivity (scales mouse look in main), camera shake (existing slider), graphics preset LOW/MEDIUM/HIGH (3D scale 70/85/100% + shadows), break reminder toggle; values apply immediately; old node paths kept.
- `src/ui/break_reminder.gd`: TAKE A BREAK? after 60 min of active run time (configurable, switchable off), pauses the run; KEEP PLAYING or MAIN MENU; timer resets after dismissal.
- `src/ui/result_overlay.gd` + Survival run stats: VICTORY/DEFEATED, subtitle, "WAVE x/5 · TIME mm:ss · UPGRADES n · ENEMIES n", large RUN AGAIN (88 px, focused), DAILY RIFT, MAIN MENU.
- InputCommand.confirm (ui_accept) in input/; tests: new tests/test_ui.gd (17); updated test_heroes/test_juice; total 109 passing.
- Screenshots: artifacts/t10_menu.png, t10_hero_select_volt|titan.png, t10_run_hud.png, t10_pause.png, t10_settings.png, t10_break_reminder.png, t10_results_victory|defeat.png, t10_menu_after_run.png, t10_*_2400.png.

## Verify
- godot --headless --path . --import
- godot --headless --path . --script tests/run_tests.gd
- godot --path . --windowed --resolution 1280x720   (menu -> Play -> hero -> Start; Esc pause; results)

## Known
- Settings live in memory only and reset on restart (versioned save arrives in T11); no key rebinding.
- Graphics presets only change 3D resolution scale + sun shadows on the mobile renderer; no MSAA/texture tiers.
- Menus/pause/settings use normal Godot Buttons so touch taps work, but there is no dedicated touch menu layout (T14); HUD PAUSE button is the mobile pause entry.
- Only main flow + stats in tests; XP/credits/collection persistence and hero-specific daily bests wait for T11.
- 2400x1080 verified through a 2104x1080 window capture (macOS clamps the window); layout anchors/expand correctly.
- Known T08/T09 gaps unchanged (generic boss audio, primitive boss/enemy rigs).
