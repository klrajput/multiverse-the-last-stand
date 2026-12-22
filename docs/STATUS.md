# Status
Tasks: T00-T09 complete. Next: T10 UI (prompts/TASKS.md).

## Done (T09 Void Beast)
- data/boss.json: Void Beast (750 HP), 4 phase thresholds [1, .75, .5, .25], phase colours/names, cycles per phase, and 3 telegraphed attacks: ground_strikes (sequence of circles under/around the hero), summon (warning spots -> shards/spitters, capped adds), energy_zones (telegraphed lingering circles that tick while the hero stands in them); enraged variants (more, faster, shorter warnings, quicker recovery).
- src/actors/void_beast.gd (extends Enemy): stalk/strafe hover, phase switching on HP (events on EventBus), scheduled hazards that only damage on resolve, hazard/body-blocker safe points, ignores decoys, immune to stun/knockback, clears all hazards on death; dark void design with phase-coloured horns, eyes, maw, core, claws, ribs, rune ring + shards (toon + outlines).
- Survival: upgrade draft after each of waves 1-5, then boss intro ("THE VOID BEAST AWAKENS"), boss fight, summoned adds, boss death clears adds/hazards and wins ("Void Beast vanquished"); defeat in the boss phase uses "The Void Beast claimed you"; restart/daily flows reset the boss; input accepted during the boss phase.
- src/ui/boss_bar.gd: top-centre boss health bar (Bungee name, phase/attack/ENRAGED label, phase tick markers, enrage glow, phase flash); HUD shows/hides it via new EventBus boss_spawned/boss_phase_changed/boss_defeated signals, wave label switches to FINAL BOSS, hostile label shows boss phase/attack name.
- WarningShape.set_active_look() so live energy zones read brighter than their telegraph; EventBus signals; ResultOverlay.get_subtitle_text(); minor boss bar layout fix.
- Tests: new tests/test_boss.gd (10); updated test_survival/test_upgrades win loops for the boss; total 96 passing.
- Screenshots: artifacts/t09_boss_strikes.png, t09_boss_summon.png, t09_boss_zones.png, t09_boss_enraged.png.

## Verify
- godot --headless --path . --import
- godot --headless --path . --script tests/run_tests.gd
- godot --path . --windowed --resolution 1280x720   (play 5 waves + drafts, or `-- --hero=titan`)

## Known
- Boss reuses existing combat feedback/audio (no bespoke boss music, roar or attack stings); intro is a 1.4 s delay + phase text, not a cutscene.
- Boss is intentionally immune to stun/knockback and ignores Phantom's decoy (phases always play out); no per-attack damage scaling with player upgrades.
- Boss HP/attack timings are data-tuned but only test-driven, not playtested with players; summons reuse existing enemy AI.
- Windowed previews used `--rendering-driver opengl3` (Metal windowed still hangs here); screenshots staged via a temporary preview script.
