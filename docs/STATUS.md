# Status
Tasks: T00-T05 complete. Next: T06 Upgrade draft.

## Done (T05)
- data/enemies.json: 4 types (Shard rusher, Spitter ranged, Bulwark frontal shield, Splitter 2 children) + shared tuning; max 30 alive.
- data/waves.json: 5 waves with spawn schedules, 2 s start delay, 3 s intermission, perimeter spawns >= 9 m from hero.
- src/actors/enemy.gd base + shard.gd, spitter.gd, bulwark.gd, splitter.gd: steering, knockback/stun, hit flash, death, >=0.5 s WarningShape telegraphs, hero damage through CombatSystem.
- CombatSystem: get_incoming_damage_scale hook; Bulwark front arc 110 deg takes 15% damage, back takes 100%.
- src/modes/survival.gd: wave scheduling, intermissions, win/lose, in-place restart, alive tracking (events), ResultOverlay.
- src/ui/result_overlay.gd: VICTORY/DEFEATED panel with large RUN AGAIN button; mouse released on finish, recaptured on restart.
- HUD: WAVE n / 5 + HOSTILES / NEXT WAVE / ALL WAVES CLEARED / YOU FELL; dummy bar hidden when no dummy (TrainingDummy now test-only, out of main).
- Hero: apply_knockback(), reset_for_new_run(); abilities reset on restart.
- Tests: tests/test_survival.gd (9), updated test_attack/test_juice/test_skeleton; 45 total.
- Screenshots: artifacts/t05_enemies.png, t05_telegraph.png, t05_defeat.png, t05_victory.png.

## Verify
- godot --headless --path . --import
- godot --headless --path . --script tests/run_tests.gd
- godot --path . --windowed --resolution 1280x720   (Play)

## Known
- Spitter is a telegraphed ranged strike + red trace FX, not a physical pooled projectile.
- Enemy art is placeholder primitives; real models/shaders are T08.
- Wave 5 win/lose flow is tested with accelerated timings; full 5-wave data is validated separately.
- No wave/win/lose audio yet; shake setting still in memory until T11.
