# Status
Tasks: T00-T12 complete. Next: T13 LAN multiplayer (prompts/TASKS.md).

## Done (T12 Arena)
- data/arena_match.json: 4:00 FFA, 2.5 s respawn + 1.5 s invulnerability, 6 spawn points, 3 bots (Volt/Titan/Phantom), attack ranges and three bot difficulties (easy/normal/hard: reaction, aim error, turn rate, attack delay, ability rate, dodge chance, strafe, distance error, skill).
- src/input/bot_brain.gd: per-tick InputCommand bot (target pick, aim with error + turn rate, ranged kiting / melee rush / strafe / stuck detour, basic attacks, special, defensive, charged ultimate, dodge); three difficulties + fallback.
- src/modes/arena.gd (ArenaMode): player + 3 bots free-for-all; spawns, bot thinking, respawn at farthest safe spawn, kill/death attribution from damage events, kill feed, standings (kills desc, deaths asc, slot), countdown, finish -> results (PLAY AGAIN / MAIN MENU, no Daily Rift), restart; `auto_player` option drives the player hero with a bot too (simulations/tests).
- src/ui/arena_hud.gd: BIG countdown (turns red under 30 s), 4-row scoreboard (hero colour chips, YOU highlighted, KO / D counts), "RESPAWNING IN x.xs" label, 3-line kill feed.
- FFA combat support: abilities hit other heroes only inside group `arena_fighters` (survival heroes still immune to area abilities); dead targets skipped in ability queries/projectiles; HeroVisual clears its death pose on respawn; screen-crack/slow-mo/camera shake/hitstop only react to the player's own ultimate/hits in the arena.
- UI/flow: MainMenu ARENA button (keys: 1 PLAY, 2 ARENA, 3 DAILY RIFT); HeroSelect arena mode with BOT DIFFICULTY EASY/NORMAL/HARD and START ARENA; ResultOverlay options (button text, hide Daily Rift/Menu); main `_start_arena`, pause subtitle "ARENA · m:ss LEFT · HARD BOTS", Play Again restarts, Main Menu tears down ArenaMatch, break reminder counts arena time.
- Tests: new tests/test_arena.gd (10: data/difficulties, BotBrain commands/aim/abilities/ultimate, hero-vs-hero damage + non-arena immunity + dead targets, bot match scoreboard/results/Play Again, respawn + attribution, ranking/tie-break, ArenaHud, hero-select arena mode, main menu->arena->results->menu); total 131 passing.
- Bot-match closeness (`tools/arena_sim.gd`, 90 s normal, player bot-driven): 7/5/4/4, 6/4/3/3, 7/4/3/2 (all four fighters score, top spread 2-5).
- Screenshots: artifacts/t12_menu.png, t12_arena_select.png, t12_arena.png, t12_arena_results.png, t12_arena_respawn.png.

## Verify
- godot --headless --path . --import
- godot --headless --path . --script tests/run_tests.gd
- godot --path . --windowed --resolution 1280x720  (ARENA -> pick hero + difficulty -> START ARENA; Esc pause; finish -> PLAY AGAIN / MAIN MENU)
- godot --headless --path . --script tools/arena_sim.gd -- --difficulty=normal --duration=90  (bot scoreboard tuning)

## Known
- Local player + 3 bots only; LAN/network play is T13. No matchmaking, teams, pickups or arena-specific upgrades.
- Arena matches do not grant XP/credits/daily-mission progress yet (Progression only records Survival runs).
- Bots use a simple heuristic (no navmesh; they strafe/detour around cover); all three share the chosen difficulty; no human playtest tuning yet.
- Ties break on fewer deaths, then slot order (player is slot 0); fixed 4:00 length, no sudden death.
- `arena_fighters`-only hero-vs-hero rules and the player-only ultimate feedback are Arena-specific; Survival behaviour is unchanged.
- Tab collection hint is shown in the arena but has no panel there; mobile arena layout waits for T14.
