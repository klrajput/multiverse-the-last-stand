# Status
Tasks: T00-T04 complete. Next: T05 Survival.

## Done (T04)
- 10 self-made CC0 SFX in assets/audio (tools/gen_sfx.py), logged in ASSETS.md; mapping/volumes in data/audio.json.
- src/audio/audio_manager.gd: 12-player pool, EventBus-driven, random pitch +-6% per play; hits, abilities, jump/dodge, dummy death/respawn, unique ultimate storm sound.
- src/fx/particle_pool.gd: 12 pooled CPUParticles3D bursts on every hit in the hero's colour; light/heavy configs in data/feel.json.
- Camera shake (third_person_camera.gd): light/heavy/ultimate strengths, falloff, offset + roll; GameSettings.camera_shake_scale (0..1) turns it off.
- src/ui/settings_panel.gd: Esc opens minimal Settings with Camera shake slider (0-100%), mouse release/recapture, player input frozen while open; HUD hint "Esc - SETTINGS".
- src/ui/screen_crack.gd: procedural glass-crack overlay on ultimate; slow-mo 0.6 s at 0.35 scale (single player, real time, unified with hitstop); ultimate also shakes camera and plays unique sound.
- Retained: same-frame attack response + 150 ms buffer, dodge i-frames, 0.8 s ultimate warning shape.
- Tests: tests/test_juice.gd (5), main node checks updated; 36 total.
- Screenshots: artifacts/t04_base.png, t04_hit.png, t04_ultimate_crack.png, t04_settings.png.

## Verify
- godot --headless --path . --import
- godot --headless --path . --script tests/run_tests.gd
- godot --path . --windowed --resolution 1280x720   (Play)

## Known
- Shake setting is in memory only (save is T11); Esc slider is keyboard-only until T10/T14 touch UI.
- Screen-crack overlay is a procedural placeholder; the art pass is T08.
- Audio output was not heard in automation; WAVs load and non-zero lengths are tested.
