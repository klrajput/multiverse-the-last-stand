# Status
Tasks: T00-T08 complete. Next: T09 (see prompts/TASKS.md).

## Done (T08 Look)
- Shared toon shader (2 light bands, rim, emission) + inverted-hull outline (`assets/shaders/`), built through `src/fx/toon_factory.gd`. Applied to heroes, enemies, dummy, arena, skyline.
- CC0 rigged heroes: Quaternius Universal Animation Library (`assets/characters/quaternius/AnimationLibrary.glb`, 46 clips) mannequin body via `src/actors/hero_visual.gd`; clips mapped per ability in `data/heroes.json` ("anim"), locomotion/jump/roll/death switching, hint/attack one-shots.
- Hero designs with costume parts attached through BoneAttachment3D and silhouette check (`tools/silhouette_check.gd`): Volt tall zigzag arc hair + pulsing boombox battery; Titan wide shoulders + traffic-cone crown + wrecking ball and chain; Phantom cracked porcelain mask + trailing scarf + glitching pixel half.
- Neo Earth map (`src/fx/neo_earth_map.gd`, data in `data/arena.json`): night sky shader with stars/planet glow, fog, 23 neon-window towers, 9 neon strips, 3 Bungee signs (NEO EARTH, SECTOR 07, LAST STAND), emblem rings, neon barriers + corner posts, window-lit city blocks.
- Enemies and dummy restyled dark + warning colour with outlines; hit flash on toon materials.
- Screen-crack ultimate rewritten: 4 impacts, cracks + branches, rift wedges showing "another dimension" (hero colour + Fracture + rift purple), darkening overlay; tinted per hero in main. Per-hero ultimate SFX added (ultimate_charge, ultimate_shadow); AudioManager picks by hero.
- Fonts/theme: Bungee + Chakra Petch (OFL) in `assets/fonts/`; `src/ui/ui_theme.gd` builds one Theme; titles Bungee, HUD/body Chakra Petch, HUD names bold.
- Tests: `tests/test_look.gd` (8); total 86. Credits updated in `ASSETS.md`; unused downloaded character files pruned.
- Screenshots: artifacts/t08_map.png, t08_hero_volt|titan|phantom.png, t08_crack.png, t08_enemies.png, t08_titan_slam.png, t08_phantom_blink.png, t08_silhouette_volt|titan|phantom.png.

## Verify
- godot --headless --path . --import
- godot --headless --path . --script tests/run_tests.gd
- godot --path . --windowed --resolution 1280x720   (or `-- --hero=titan`)

## Known
- Costume parts are rigid primitives on the CC0 rig (no skinned hero-specific costumes); clips are generic (no bespoke ability animations, no facial/mood changes, Volt's "neon skeleton" not a separate mesh; Blink trail is the only afterimage).
- City props are self-made primitives + shaders (no CC0 city kit imported); planet is often hidden by the default skyline framing.
- Enemy silhouettes are still capsules/shapes with toon + outlines (no skeletal animation).
- UI theme/typography only; slanted shard buttons and 2400x1080 check wait for T10. Screenshots at 1280x720.
- Windowed previews used `--rendering-driver opengl3` (Metal windowed still hangs here); headless suite unaffected.
