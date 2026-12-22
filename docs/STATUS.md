# Status
Tasks: T00-T07 complete. Next: T08 Look.

## Done (T07)
- data/heroes.json: added Titan (HP 180, DMG 12, SPEED 4) and Phantom (HP 90, DMG 11, SPEED 10) with 4 abilities each. Hero capsule uses the hero colour.
- Eight new abilities on the shared Ability base: Titan Combo (12/12/18, 0.9 s reset), Ground Slam (20 dmg, 3.6 m, stun), Plated Guard (40 shield, 50% damage taken for 3 s), Unstoppable Charge (0.5 s lane warning, 14 m invulnerable dash, 30 dmg); Phantom Twin Blades (2 hits, 11 total), Blink Behind (teleport behind nearest target, 16 dmg + stun + i-frames), Decoy (30 HP, 4 s taunt, no hurtbox), Shadow Dimension (0.5 s warning, 2.4 s invulnerable + 1.5x speed + 3.2 m DoT aura).
- Ability base helpers (_query_targets, _deal_area_damage), WarningShape.show_rect for lane telegraphs, src/actors/decoy.gd, Enemy retargeting to decoys (falls back to hero when the decoy dies).
- Hero: selectable hero_id, i-frames / guard / speed-boost buffs, get_incoming_damage_scale guard hook, display name; ability dashes pass through enemies and dummies via collision exceptions.
- src/ui/hero_picker.gd: launch hero picker (cards, click or 1/2/3); skipped in headless tests and with `--hero=volt|titan|phantom`; main now starts the run after the pick.
- HUD shows hero name and that hero's ability names; hint moved above the ability row.
- Tests: tests/test_heroes.gd (13); 78 total.
- Screenshots: artifacts/t07_picker.png, t07_titan.png, t07_titan_slam.png, t07_titan_ult.png, t07_phantom.png.

## Verify
- godot --headless --path . --import
- godot --headless --path . --script tests/run_tests.gd
- godot --path . --windowed --resolution 1280x720   (pick a hero; or `-- --hero=titan`)

## Known
- Hero models are still placeholder capsules (T08 art pass) and abilities share a few generic VFX; per-hero ultimate sounds are not split yet.
- All ultimates currently trigger the same screen-crack overlay and storm sound.
- Hero picker is launch-only (T10 main menu); Run Again keeps the chosen hero.
- Decoy taunts all enemies globally; Blink clamps teleports to the arena bounds from config.
