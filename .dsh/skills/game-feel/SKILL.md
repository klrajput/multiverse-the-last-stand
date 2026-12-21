---
name: game-feel
description: Use when adding or tuning combat, abilities, enemies, camera, effects or sound.
---
Every hit gives: 40-80 ms hitstop on heavy hits, white flash on target, knockback, particles in the hero's colour, a damage number, a sound with slight pitch variation.
- Camera shake small and short; a slider turns it off. No rapid full-screen flashing.
- Attack responds on the frame of input; buffer the next attack 150 ms.
- Dodge has invulnerability frames. Enemies telegraph for at least 0.5 s.
- Ultimate: 0.6 s slow motion (single player only), screen-crack effect, unique sound.
- Put every value in data/feel.json.
