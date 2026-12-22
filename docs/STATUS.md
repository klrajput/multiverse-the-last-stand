# Status
Tasks: T00-T06 complete. Next: T07 Titan and Phantom.

## Done (T06)
- data/upgrades.json: 12 upgrades from docs/02 + 3 fusions; draft_count 3.
- Fusions: Storm Herald (extra_projectile + chain_target), Supernova Guard (shield_after_dash + cooldown), Eternal Tempest (ult_charge + damage).
- src/core/run_upgrades.gd: owned list, stat aggregation, seeded 3-choice draft rolls, fusion detection, reset.
- Upgrade effects: +15% dmg, +20% speed, -12% cooldowns, +25 max HP, +1 arc bolt (spread), chain +1 target, 4% lifesteal, burn 2x2 over 1 s (BurnEffect), +50% knockback, +25% ult charge, 15 HP / 3 s shield after Static Dash, 10% crit x1.5 (crit numbers styled in HUD).
- Fusion effects: Storm Herald = chain +2 targets & +40% dmg; Supernova Guard = dash radius/dmg +50% & shield x2; Eternal Tempest = storm radius +25%, duration +50%, dmg +25%.
- Flow: wave cleared -> draft (player frozen, mouse released) -> pick card (click or 1/2/3) -> fusion reveal (CONTINUE) if any -> 3 s intermission. 4 drafts/run; restart resets build.
- src/ui/upgrade_draft.gd, src/ui/collection_panel.gd; HUD hint "Tab - COLLECTION"; ResultOverlay gains a DAILY RIFT button.
- Seeded Daily Rift (src/core/daily_rift.gd): YYYYMMDD seed, deterministic spawns/drafts/crit, in-memory best per seed; start with `-- --daily` or DAILY RIFT on the result screen; HUD shows DAILY - WAVE n/5 and BEST.
- Input: added collection (Tab), choice_1..3 (1/2/3) actions + InputCommand fields.
- Tests: tests/test_upgrades.gd (19); updated test_input / test_skeleton / test_survival; 65 total.
- Screenshots: artifacts/t06_draft.png, t06_fusion.png, t06_collection.png, t06_daily.png.

## Verify
- godot --headless --path . --import
- godot --headless --path . --script tests/run_tests.gd
- godot --path . --windowed --resolution 1280x720   (Play; add `-- --daily` for Daily Rift)

## Known
- Daily bests and collection are in memory / in-run only; versioned save + collection page are T11.
- Fusion effects are logic/stat transforms; bespoke fusion VFX are not added (T08).
- Burn refreshes per target instead of stacking.
- Fusions need an exact pair; after wave 1 there are 4 drafts for 12 upgrades, so not every run reaches one.
