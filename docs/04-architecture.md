# Architecture
    data/        heroes.json, upgrades.json, enemies.json, waves.json
    src/core/    game_state, combat_system, save, event_bus
    src/input/   input_command, keyboard_mouse, touch, bot_brain
    src/actors/  actor, hero, enemy, boss
    src/abilities/ one script per ability, shared base
    src/modes/   survival, arena
    src/net/     lobby, sync
    src/fx/ src/ui/ src/audio/
    assets/  tests/  tools/screenshot.gd

## Decisions
- Keyboard, touch, bots and network players all produce an InputCommand. That is why bots and multiplayer do not need a rewrite.
- The host is the authority: it computes damage, deaths, waves and rewards. Clients send input and render. ENet via Godot's high-level multiplayer.
- A player-hosted match can be cheated by the host. Fine for friends; a public ranked mode needs dedicated servers.
- Mobile renderer, object pools for projectiles and effects, max 30 enemies alive.
- Save: user://save.json with a version number.
