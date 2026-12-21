# Status
Tasks: T00 Skeleton — complete. T01 Movement — complete. Next: T02 Combat core.

## Done (T01)
- InputCommand + KeyboardMouseProvider + TouchProvider (floating stick, right-drag look, buttons ATK/Q/E/R/JUMP/DODGE); tuning in data/input.json.
- Hero CharacterBody3D: camera-relative movement, accel/friction, jump (0.15 s buffer, 0.1 s coyote), dodge (0.18 s i-frames, 0.9 s cooldown); tuning data/player.json.
- ThirdPersonCamera: yaw/pitch, mouse capture on desktop (Esc toggles), raycast wall avoidance with 0.25 margin; camera tuning in data/player.json.
- Arena: boundary walls + 2 blocks added to data/arena.json (camera collision targets).
- main.gd selects touch provider on mobile/touchscreen, keyboard/mouse otherwise; polls once per physics tick and feeds camera + hero.
- Tests: test_input.gd, test_movement.gd, test_camera.gd, test_skeleton.gd (15 total).
- Screenshots: artifacts/t01_hero.png, artifacts/t01_touch.png (touch HUD preview).

## Verify
- godot --headless --path . --import
- godot --headless --path . --script tests/run_tests.gd
- godot --path . --windowed --resolution 1280x720   (Play)

## Known
- Local Godot 4.8: ../.tools/Godot.app, wrapper ../.tools/bin/godot (not on system PATH).
- Touch HUD rendered and unit-tested on desktop; not yet run on a real Android device.
- Touch attack/ability buttons emit InputCommand flags; no gameplay consumes them until T02/T03.
- Hero is a placeholder capsule; real models/shaders are T08.
