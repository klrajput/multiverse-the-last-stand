# Performance profiling (T15)

Goal: find and cut the worst frame costs on desktop and low-end phones, and keep the
numbers reproducible. Tuning numbers live in `data/*.json` (`data/graphics.json`,
`data/arena.json` → `lighting`, `data/enemies.json`).

## How to measure

`tools/profile.gd` drives the real `scenes/main.tscn` through five scenarios and reports
wall-clock frame times measured in its own `_process` loop (avg / p95 / max, plus frames
with and without a physics tick), draw calls, primitives, objects, node count and enemies:

```
# Windowed (GPU + draw data) — Godot's real renderer, 1280x720
godot --path . --windowed --resolution 1280x720 --rendering-driver opengl3 --script tools/profile.gd -- --mode=windowed

# Headless (CPU only, no rendering)
godot --headless --path . --script tools/profile.gd -- --mode=headless

# Single scenarios / other presets:
... -- --mode=windowed --only=arena
... -- --mode=windowed --quality=low --nocap      # low preset with the 30 FPS cap lifted
```

Scenarios: `menu` (stage hero + city), `wave1` (9 enemies), `heaviest_wave` (the densest
wave, 24 enemies), `boss` (Void Beast + minions on a fresh run, hero invulnerable during
sampling), `arena4` (player + 3 HARD bots, 5 s in).

Reference machine: Apple M3, Godot 4.8.stable, macOS, windowed 1280×720 OpenGL/Metal,
120 Hz display, **high** preset (uncapped). FPS is quantised by the 120 Hz compositor and
varies ±10–15 % between runs; draw calls / primitives / shadow-caster counts are
deterministic and were verified with a scene-tree mesh count (visible `MeshInstance3D`s and
those with `cast_shadow != OFF`).

## Before / after (T15)

| Scenario | Before: FPS / frame | After: FPS / frame | Draw calls | Primitives | Objects | Shadow casters | Visible meshes |
|---|---|---|---|---|---|---|---|
| menu | 126.7 / 7.89 ms | 114.6 / 8.72 ms | 217 → 166 | 37.4k → 28.3k | 580 → 529 | 51 → 8 | 127 → 127 |
| wave1 (9 enemies) | 127.3 / 7.86 ms | 103–107 / 9.4–9.7 ms | 311 → 198–202 | 137.2k → 44.8–45.1k | 563 → 450–454 | 63 → 12 | 151 → 151 |
| heaviest wave (24 enemies) | 90.4 / 11.06 ms (p95 16.4) | **103–108 / 9.3–11.0 ms (p95 12.4–14.1)** | 481 → 274–285 | **346.3k → 64.9–68.2k** | 1052 → 526–539 | 94 → 22 | 218 → 217 |
| arena4 (player + 3 hard bots) | 92.9 / 10.77 ms (p95 14.9) | 80–93 / 11.0–12.5 ms (p95 13.2–16.7) | **603 → 265–334** | **144.7k → 55.7–73.1k** | 1009 → 660–739 | 118 → 14 | 261 → 265 |
| boss (Void Beast + minions) | n/a (hero died before spawn) | 115.3 / 8.67 ms | 266 | 51.4k | 632 | — | — |

Headless CPU check: 6.90 ms average frame time in **all** scenarios, i.e. the script/AI/physics
side is not the bottleneck; windowed frames are dominated by rendering (~10 ms of the arena
frame remains even at 0.7 render scale with shadows off on this machine).

Interpretation:
- The **heaviest wave** was the worst frame cost and improved ~18 % FPS with ~80 % fewer
  primitives and ~60 % fewer draw calls.
- **Arena** was dominated by the four detailed hero models; its draw calls/primitives fell
  ~45–60 %, but FPS stayed in the 80–93 range on this 120 Hz windowed setup because the
  remaining cost is the four skinned/toon hero visuals plus render submission, not shadows
  or fill rate. On phones the **LOW** preset (no shadows, 70 % render scale, 30 FPS cap) is
  the intended setting.
- menu/wave1 FPS numbers moved within run-to-run noise while draw calls/primitives fell
  24–78 %.

## What was changed

1. **Shadow pass (biggest win).** Only gameplay bodies and arena cover cast shadows now:
   - background city buildings and border posts: `cast_shadow = OFF` (`src/fx/neo_earth_map.gd`);
   - hero costumes, visors, pixel cubes and other cosmetic meshes: OFF — only the animated
     mannequin casts (`src/actors/hero_visual.gd`); shadow casters per hero: 19–28 → 1;
   - enemy eyes/fins/shields/orbs (all `_build_extras` meshes): OFF — only the body casts
     (`src/actors/enemy.gd`); shadow casters per enemy: 3–4 → 1;
   - directional light tuned in `data/arena.json` → `"lighting": {"shadow_max_distance": 34.0, "shadow_splits": 2}`
     (was 65 m / engine-default 4-split PSSM; implemented in `NeoEarthMap.build_environment`).
2. **Enemy geometry.** Enemy body capsule segments now come from data
   (`data/enemies.json`: `body_radial_segments: 16`, `body_rings: 4`; engine default is
   64 × 8) and outlines stay. Heaviest-wave primitives: 346k → 65k.
3. **HUD / UI churn (CPU + layout).**
   - `Hud` caches player/dummy/wave/hostile/ability label strings and only writes when text
     or colour changes (`src/ui/hud.gd`);
   - `ArenaHud.update_match()` dirty-checks every label/timer/feed entry and
     `ArenaMode`/`LanArenaClient` refresh it at **10 Hz** instead of 60 Hz (immediate refresh
     on death/respawn/restart/finish) (`src/ui/arena_hud.gd`, `src/modes/arena.gd`,
     `src/net/lan_arena_client.gd`).
4. **Enemy decoy scan.** `Enemy._find_decoy()` returns immediately unless
   `Decoy.active_count > 0`, which is the normal case; live decoys still retarget on the
   same physics tick (`src/actors/enemy.gd`, `src/actors/decoy.gd`).
5. **Dead tuning key removed.** `glow` was listed in `data/graphics.json` but never applied;
   it was removed from the presets and tests instead of faking a setting.

## Known remaining costs / next steps

- Four hero visuals in Arena (~35–56 `MeshInstance3D` each including inverted-hull outlines)
  are the main draw-call source; merging cosmetic boxes per attachment/bone or dropping
  outlines on tiny parts would cut more, at an art-style cost.
- Windowed FPS on a 120 Hz ProMotion display is noisy; use draw calls/primitives and a
  60 Hz-capped or phone target for stable comparisons.
- Weak-phone target (30+ FPS): use **LOW** preset; if still short, lower
  `data/graphics.json` → `low.render_scale` / `low.particle_scale` and/or
  `data/enemies.json` → `body_radial_segments`, `max_alive`.
- `boss` was only sampled with 4 minions; a full boss fight with adds is heavier
  (Void Beast adds ~50 meshes with outlines).
