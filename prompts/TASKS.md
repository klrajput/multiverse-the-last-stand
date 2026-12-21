# Task prompts
One task per new session. Do them in order.

## Kickoff (first session only)
```
Read AGENTS.md and every file in docs/ and .dsh/skills/. Do not write code. List contradictions, risks and anything that will not work in Godot 4.8, in under 40 lines.
```
Send that list to Claude before T00.

## T00 Skeleton
```
Read AGENTS.md. Task T00: Create the Godot 4.8 project with the folder layout in docs/04. Add the input map, a flat test arena, tests/run_tests.gd with one test, and tools/screenshot.gd (saves a PNG after N frames). Mobile renderer, landscape.
First show a plan of at most 10 lines, then build it, verify as AGENTS.md says, and print the REPORT.
```
You check: Project opens and Play shows the arena.

## T01 Movement
```
Read AGENTS.md. Task T01: Third-person CharacterBody3D with camera that avoids walls, jump and dodge. Implement InputCommand with keyboard/mouse and touch providers.
First show a plan of at most 10 lines, then build it, verify as AGENTS.md says, and print the REPORT.
```
You check: Moving feels responsive with mouse and keyboard.

## T02 Combat core
```
Read AGENTS.md. Task T02: CombatSystem, health, damage, hitboxes, knockback, stun, death, training dummy, minimal health bar. Unit tests for damage and cooldowns. Use skill game-feel.
First show a plan of at most 10 lines, then build it, verify as AGENTS.md says, and print the REPORT.
```
You check: Hit the dummy until it dies.

## T03 Volt
```
Read AGENTS.md. Task T03: Implement Volt's four abilities from docs/02 with cooldowns, ultimate charge and warning shapes. Stats from data/heroes.json.
First show a plan of at most 10 lines, then build it, verify as AGENTS.md says, and print the REPORT.
```
You check: All four abilities work and cooldowns show.

## T04 Juice
```
Read AGENTS.md. Task T04: Apply every rule in skill game-feel to Volt and the dummy. Add CC0 sounds and pooled particles. Add shake slider.
First show a plan of at most 10 lines, then build it, verify as AGENTS.md says, and print the REPORT.
```
You check: Hitting the dummy is satisfying by itself.

## T05 Survival
```
Read AGENTS.md. Task T05: Four enemy types with simple steering AI, 5 waves from data/waves.json, win and lose states, restart button.
First show a plan of at most 10 lines, then build it, verify as AGENTS.md says, and print the REPORT.
```
You check: You can lose, and you can win.

## T06 Upgrade draft
```
Read AGENTS.md. Task T06: Between waves offer 3 random upgrades from docs/02. Add 3 fusions, a collection list, and a seeded Daily Rift.
First show a plan of at most 10 lines, then build it, verify as AGENTS.md says, and print the REPORT.
```
You check: Two runs feel clearly different.

## T07 Titan and Phantom
```
Read AGENTS.md. Task T07: Add both heroes through the same ability base class, with a temporary hero picker.
First show a plan of at most 10 lines, then build it, verify as AGENTS.md says, and print the REPORT.
```
You check: Each hero needs a different tactic.

## T08 Look
```
Read AGENTS.md. Task T08: Use skill crazy-visuals. Toon shader, outlines, the three hero designs on CC0 rigged bodies with animations, Neo Earth map, screen-crack ultimate effect. Screenshot each hero and fix readability. Tell me exactly which asset files to download if you cannot fetch them.
First show a plan of at most 10 lines, then build it, verify as AGENTS.md says, and print the REPORT.
```
You check: Heroes are recognisable from across the map.

## T09 Void Beast
```
Read AGENTS.md. Task T09: Four-phase boss from docs/02 with telegraphed attacks and a boss health bar, after wave 5.
First show a plan of at most 10 lines, then build it, verify as AGENTS.md says, and print the REPORT.
```
You check: Every death feels avoidable.

## T10 UI
```
Read AGENTS.md. Task T10: Main menu, hero select with rotating 3D hero, HUD, pause, settings (volume, sensitivity, graphics preset, break reminder), results with a large Run again button. Use skill crazy-visuals.
First show a plan of at most 10 lines, then build it, verify as AGENTS.md says, and print the REPORT.
```
You check: Menu to results without help.

## T11 Progression
```
Read AGENTS.md. Task T11: XP, player level, 5 mastery levels, daily missions, credits, collection page, versioned local save with tests.
First show a plan of at most 10 lines, then build it, verify as AGENTS.md says, and print the REPORT.
```
You check: Close and reopen: progress is still there.

## T12 Arena
```
Read AGENTS.md. Task T12: 4-player free-for-all, 4 minutes, scoreboard, bots producing InputCommand with three difficulties.
First show a plan of at most 10 lines, then build it, verify as AGENTS.md says, and print the REPORT.
```
You check: A bot match is close and fun.

## T13 LAN multiplayer
```
Read AGENTS.md. Task T13: Host/join by IP for Arena. Host-authoritative as in docs/04, client movement prediction, interpolation, disconnect handling, bots fill empty slots. Give me a two-instance local test command. Plan first and wait for my OK.
First show a plan of at most 10 lines, then build it, verify as AGENTS.md says, and print the REPORT.
```
You check: Two devices finish a match.

## T14 Android
```
Read AGENTS.md. Task T14: Export preset and step-by-step setup for a debug APK, touch layout with aim assist, graphics presets, FPS counter. Never commit keystores.
First show a plan of at most 10 lines, then build it, verify as AGENTS.md says, and print the REPORT.
```
You check: APK runs at 30+ FPS on your weakest phone.

## T15 Release
```
Read AGENTS.md. Task T15: Profile and fix the worst frame costs, Windows export, credits screen including every ASSETS.md entry, bug sweep, README for players.
First show a plan of at most 10 lines, then build it, verify as AGENTS.md says, and print the REPORT.
```
You check: A friend installs and plays with no help.

## Bug fix (any time)
```
Read AGENTS.md. Bug: <what I did> / <what I expected> / <what happened>. Error text: <paste>.
Reproduce it, find the root cause and explain it in 3 lines, make the smallest fix, add a test if possible, print the REPORT. Change nothing else.
```
## Gate review (switch model to deepseek-v4-pro, after T06, T11, T13, T15)
```
Read AGENTS.md and the code in src/. Do not edit. List the 10 most serious problems (bugs, architecture, performance), worst first, with file and line and a suggested fix.
```
