---
name: godot-build
description: Use when writing or debugging Godot 4 GDScript, scenes, tests or exports in this project.
---
- Godot 4 syntax only: @export, @onready, signal.connect(callable), await, CharacterBody3D.move_and_slide() with no arguments.
- Type every variable and function. Prefer composition and signals through event_bus.
- After creating a class_name or adding assets, run --import before tests.
- Tests: tests/run_tests.gd extends SceneTree, runs every test_*.gd, calls quit(1) on failure.
- Headless mode renders nothing. For visuals use tools/screenshot.gd in a windowed run.
- Unsure of an API? Check the official docs for 4.8 rather than guessing.
