# Status
Tasks: T00-T11 complete. Next: T12 Arena (prompts/TASKS.md).

## Done (T11 Progression)
- `src/core/save_system.gd`: versioned local save (`user://save.json`, version 1, JSON), atomic temp+rename write, defaults/normalisation, v0->v1 migration, corrupt/future-version backup (.bak) + fallback; configurable path for tests.
- `src/core/progression.gd`: player XP + 30-level curve, credits, 5 mastery levels/titles per hero, persistent ever-collected upgrades/fusions, daily missions (3 per local day, seeded 50 deterministic pool, progress, one-time rewards, reset on new day), Daily Rift bests, totals, near-miss line, run recording (`record_run`), saved settings apply/capture; all persisted.
- `data/progression.json`: XP curve, mastery thresholds/titles, run XP/credit/mastery rewards, daily mission pool (7 missions).
- Survival: counts ultimates, builds run summary (hero, waves, kills, boss, upgrades, fusions, ultimates, time, daily), records rewards on win/loss/boss, persists daily bests via DailyRift -> Progression, shows rewards + "NEXT:" near-miss on results; `get_last_rewards()`.
- `src/core/daily_rift.gd` now persists bests through Progression (same static API; tests kept).
- UI: `src/ui/collection_page.gd` (Collection from main menu: player level/credits, hero mastery bars, daily missions, discovered upgrades/fusions, CLOSE); MainMenu profile line + COLLECTION button (keys 1 PLAY, 2 DAILY RIFT, 3 COLLECTION); HeroSelect mastery line; ResultOverlay rewards block; settings now saved in the profile and restored on launch.
- Tests: new `tests/test_t11.gd` (12); test_ui updated for collection/settings persistence; runner isolates the save (`user://test_save.json`); total 122 passing.
- Verified persistence across two separate processes on the real save path: write -> reopen -> XP 388 / credits 202 / level 3 / Phantom mastery 2 ADEPT / 3 upgrades / version 1 all intact (`PERSIST_OK=true`; save cleaned after check).
- Screenshots: artifacts/t11_menu.png, t11_collection.png, t11_hero_select.png, t11_results.png.

## Verify
- godot --headless --path . --import
- godot --headless --path . --script tests/run_tests.gd
- godot --path . --windowed --resolution 1280x720 (play a run, quit, relaunch: menu/Collection show the same XP, credits, mastery, missions, collection)

## Known
- Credits have no spending sink yet (shop is out of 0.1 scope); they accumulate and display.
- Daily missions progress is credited at run end (not live during a run) and rewards auto-grant; no manual claim button; day rollover uses local calendar date.
- Mastery levels are XP/title only (no per-hero unlock rewards); weekly hero challenge not included in T11.
- Save is local JSON only (no cloud/anti-cheat); migration exists for v0->v1; no "erase progress" button in UI (API only); tests use an isolated save path.
- Balance numbers in data/progression.json are test-driven only, not playtested; in-run Tab collection still shows the current run build only.
