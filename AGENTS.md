# Rules for the coding agent
Project: Multiverse: The Last Stand. Godot 4.8, GDScript (typed), third-person 3D, Android + Windows.

## Before work
Read this file, docs/04-architecture.md, docs/STATUS.md (create if missing) and only the doc your task names. Load the matching skill from .dsh/skills.

## Hard rules
- Do only the current task. No extra features, no refactors outside it.
- Build scenes and nodes in GDScript. Keep .tscn files tiny; do not hand-write complex ones.
- All tuning numbers live in data/*.json. No magic numbers in logic.
- All damage goes through CombatSystem.apply_damage(). Player code reads an InputCommand, never Input directly (only input/ reads Input).
- Only CC0, CC BY or self-made assets. Log each one in ASSETS.md (name, URL, licence).
- No marketplace characters, names, logos or music from existing franchises.
- Never claim something works unless you ran it.

## Verify before reporting
    godot --headless --path . --import
    godot --headless --path . --script tests/run_tests.gd
Both must exit 0 with no SCRIPT ERROR in output. For visual tasks, also run the game windowed with the screenshot tool and look at the image.

## Stop rule
If the same error survives 3 fix attempts, stop and report. Do not keep trying.

## End every task with
Update docs/STATUS.md (max 30 lines), then print:
REPORT
- Task:
- Files changed:
- Commands run and results:
- How to test by hand:
- Not done / known problems:
