# Status
Tasks: T00, T01, T02 complete. Next: T03 Volt.

## Done (T02)
- src/core: event_bus.gd (static signal hub), health.gd, cooldown.gd, combat_system.gd, collision_layers.gd.
- CombatSystem.apply_damage(target, amount, source, info): health, knockback, stun, invulnerability, hitstop info, EventBus.damage_dealt.
- TrainingDummy: 60 HP, hurtbox layer 2, white flash, knockback/stun, death, auto-respawn 1.5 s, died/respawned events.
- Hero: basic attack on LMB with sphere hitbox (reach 1.6, radius 1.2, 8 dmg, 0.35 s cooldown, 0.15 s input buffer), 100 HP, death event.
- Hud: player + dummy health bars and floating damage numbers.
- data/feel.json: hitstop 40/65 ms, 80 ms white flash, damage numbers, attack buffer. data/combat.json: HP, attack, dummy tuning.
- Tests: test_combat.gd (5), test_attack.gd (4), plus T00/T01 suites: 24 total.
- Screenshots: artifacts/t02_combat.png, artifacts/t02_hit.png (white flash + damage number + bar 52/60).

## Verify
- godot --headless --path . --import
- godot --headless --path . --script tests/run_tests.gd
- godot --path . --windowed --resolution 1280x720   (Play)

## Known
- Sounds, pooled particles, camera shake + slider: T04.
- Hero attack is a generic placeholder; Volt's arc bolt and abilities: T03.
- HUD is minimal placeholder; full UI/theme: T10.
- Hitstop uses Engine.time_scale (single player only) and is skipped in headless tests.
