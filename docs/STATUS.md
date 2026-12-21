# Status
Task: T00 Skeleton — complete. Next: T01 Movement.

## Done (T00)
- Godot 4.8 project, mobile renderer, 1280x720, landscape, stretch canvas_items/expand.
- Input map in project.godot: move_* (WASD + arrows), attack (LMB), ability_1 (Q), ability_2 (E), ultimate (R), jump (Space), dodge (Shift), pause (Esc).
- Flat 40x40 test arena built in GDScript from data/arena.json (floor + collision, grid, border, light, camera).
- Small main.tscn; boot logic in src/main.gd.
- Test runner tests/run_tests.gd + tests/suite.gd + tests/test_skeleton.gd (4 tests: settings, input map, arena data, scene builds).
- tools/screenshot.gd: saves viewport PNG after N frames.
- ASSETS.md: no third-party assets used yet.

## Verify
- godot --headless --path . --import
- godot --headless --path . --script tests/run_tests.gd
- godot --path . --windowed --resolution 1280x720 --script tools/screenshot.gd -- --out=res://artifacts/t00_arena.png --frames=30
- Play: cd multiverse-kit && godot --path .

## Known
- Local Godot 4.8 is at ../.tools/Godot.app (wrapper ../.tools/bin/godot); not on system PATH.
- Test runner awaits each test, so async tests work. Test base file is tests/suite.gd (not test_*.gd).
