# Status
Tasks: T00-T03 complete. Next: T04 Juice.

## Done (T03)
- data/heroes.json: Volt stats (hp 100, damage 8, speed 8) + four ability configs. Hero HP, speed and abilities now read from it.
- src/abilities/ability.gd base class: cooldown, 150 ms input buffer, update/execute hooks.
- arc_bolt.gd (LMB): pooled projectile (src/fx/projectile.gd), 8 dmg, 0.35 s cd, 18 m range, fires along camera aim.
- chain_lightning.gd (Q, 8 s): nearest target in 9 m, chains to up to 4 targets in 6 m, 6 dmg + 0.8 s stun, jagged LightningFx; no target = no cooldown spent.
- static_dash.gd (E, 12 s): 6 m / 0.16 s dash with i-frames, zaps targets passed (4 dmg + 0.2 s stun).
- city_block_storm.gd (R, 45 s + full charge): 9 m ground WarningShape for 0.8 s, then 5 ticks of 12 dmg over 2 s.
- Ultimate charge in Hero: +2.0 per damage dealt (ultimate ticks excluded), +2.0 per damage taken, 100 max.
- HUD: ability row (LMB/Q/E/R) showing READY, cooldown seconds or ult charge %, plus ult charge bar.
- Mouse capture ignores motion for 150 ms to prevent a startup camera jump.
- Tests: test_abilities.gd (7), updated test_attack.gd; 31 total.
- Screenshots: artifacts/t03_base.png, t03_chain.png, t03_ultimate_warning.png, t03_ultimate_storm.png.

## Verify
- godot --headless --path . --import
- godot --headless --path . --script tests/run_tests.gd
- godot --path . --windowed --resolution 1280x720   (Play)

## Known
- Only one training dummy exists in the scene until T05 enemies; chain lightning chaining is tested with 3 dummies.
- Warning/storm visuals are simple discs; screen-crack is T08, slow-mo/sounds/particles/shake are T04.
- Dodge (Shift) has its own 0.9 s cooldown separate from Static Dash (E, 12 s).
- Titan/Phantom are T07; heroes.json currently has Volt only.
