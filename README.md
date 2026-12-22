# Multiverse: The Last Stand

**Three heroes. Five waves. One Void Beast.**
A fast third-person arena brawler: survive the swarm on Neo Earth, draft upgrades between waves, bring down the Void Beast — or jump into a 4-fighter free-for-all against bots or friends on your local network.

Built with Godot 4.8. Windows and Android.

![Arena free-for-all on Neo Earth](docs/screenshots/arena.png)

## Where to play

| Platform | Download | Notes |
|---|---|---|
| **Android 7.0+ (arm64)** | [**multiverse-debug.apk**](https://github.com/klrajput/multiverse-the-last-stand/releases/latest) | Debug-signed APK. Allow "install unknown apps" for your browser/file manager, then tap the downloaded APK to install. |
| **Windows 10/11 (64-bit)** | [**MultiverseTheLastStand-windows-x86_64.zip**](https://github.com/klrajput/multiverse-the-last-stand/releases/latest) | Unzip, keep `MultiverseTheLastStand.exe` and `.pck` together, run the exe. Unsigned: if SmartScreen warns, choose **More info → Run anyway**. |
| From source | [docs/BUILD.md](docs/BUILD.md) | `tools/export_windows.sh` / `tools/export_android.sh` ([Android setup](docs/ANDROID_SETUP.md)). |

**Downloads are on the [Releases page](https://github.com/klrajput/multiverse-the-last-stand/releases/latest).** Builds are not committed to git (`build/` is ignored); the release assets are the playable files. The game needs no account, no internet connection and no installer.

## Modes

- **Survival** — 5 waves of shards, spitters, splitters and bulwarks, then the **Void Beast** boss. Clear a wave to draft one of several upgrades; certain upgrade pairs unlock **fusions** (e.g. Storm Herald). Difficulty comes from the waves themselves; there is no difficulty selector.
- **Daily Rift** — one seeded Survival run per day with its own best score and daily missions (shown in Collection). Same seed = same waves for everyone that day.
- **Arena · 4 Player FFA** — you vs 3 bots, 4 minutes, respawns after 2.5 s, most KOs wins. Pick **EASY / NORMAL / HARD** bots. Ties break on fewer deaths, then slot order.
- **LAN Arena** — host or join a 4-fighter free-for-all on your local network. Empty slots become bots, a dropped player is replaced by a bot, and the host is authoritative.

### Heroes

| Hero | Style | Basic | Q | E | R (Ultimate) |
|---|---|---|---|---|---|
| **Volt** | Ranged glass cannon (100 HP) | Arc bolt | Chain lightning | Static dash | City-block storm |
| **Titan** | Slow tank (180 HP) | Three-hit combo | Ground slam (stun) | Plated guard | Unstoppable charge |
| **Phantom** | Fast assassin (90 HP) | Twin blades | Blink behind | Decoy | Shadow dimension |

Ultimate charge builds from dealing and taking damage. Dodge has brief invulnerability frames.

## Controls

**Keyboard + mouse**

| Action | Key |
|---|---|
| Move | `WASD` (or arrow keys) |
| Look / aim | Mouse |
| Attack | `LMB` (left mouse button) |
| Abilities | `Q`, `E`, `R` |
| Jump / Dodge | `Space` / `Shift` |
| Collection (Survival) | `Tab` |
| Pause / back | `Esc` (Escape) |
| Menus | Mouse, or `1` PLAY · `2` ARENA · `3` DAILY RIFT · `Enter` select |

**Touch (Android / touchscreen)**

- Left half: floating movement stick.
- Right half: drag to look.
- Buttons: **ATK**, **Q**, **E**, **R**, **JUMP**, **DODGE**. **PAUSE** is top-right.
- **Aim assist** is always on for touch: when a target is inside the forward cone (38°, 16 m), the camera gently turns toward it. Mouse and keyboard play is unaffected.
- Touch controls are hidden in menus and while paused.

## Settings you should know

**SETTINGS** on the main menu (or from the pause menu):

- **Graphics preset** — **LOW / MEDIUM / HIGH**. Low = 70% 3D resolution, no shadows, 50% particles and a **30 FPS cap** (best for weaker phones); Medium = 85% resolution, shadows, 75% particles, 60 FPS cap (the default on phones); High = full resolution, shadows, full particles, uncapped (default on PC).
- **Master volume**, **look sensitivity**, **camera shake**, **break reminder** (default: every 60 minutes of play).

An **FPS counter** sits at the top-right of the HUD (left of PAUSE). It turns orange below 27 FPS. If it is orange on a phone, switch to **LOW**.

## Progression (Survival)

- Win or lose, a run grants **XP** (levels), **credits** and hero **mastery** (5 levels per hero, shown in hero select).
- **Daily missions** (3 per day) pay credits and XP; progress and totals are saved.
- The **Collection** page tracks level, credits, mastery, today's missions, every upgrade/fusion you have ever picked, and daily bests.
- Progress is saved locally to `user://save.json` (Windows: `%APPDATA%\Godot\app_userdata\Multiverse- The Last Stand\`, Android: the app's private data, Linux/macOS: `~/.local/share/godot/app_userdata/` or `~/Library/Application Support/Godot/app_userdata/`). Delete that file to start a fresh profile.

## LAN Arena (two or more devices)

1. Both devices on the **same Wi-Fi**.
2. Host: **LAN ARENA → HOST GAME**. The lobby shows the host's **LAN IP** and port (default **7777**).
3. Other players: **LAN ARENA**, enter that IP (and port) → **JOIN GAME**.
4. Everyone picks a hero; clients press **READY**; the host presses **START MATCH** (empty slots become bots — the host can also start alone with 3 bots).
5. After the match: **PLAY AGAIN** restarts for everyone; **MAIN MENU** leaves the session.

Notes: the host's firewall must allow **UDP 7777** (macOS/Windows may ask the first time). If a client drops mid-match, a bot takes over that fighter. If the host closes the game, clients return to the menu. Pause and settings are local to each device; the match keeps running on the host.

## Tips

- Clear a wave, then draft an upgrade that matches your hero (Volt likes chain/extra projectiles, Titan likes damage + max HP, Phantom likes speed/cooldowns).
- Keep moving: most enemy attacks are telegraphed on the floor or by a glow — watch the red warning shapes.
- Use **DODGE** (Shift) through big hits; it grants brief invulnerability.
- In the Arena, third place is still a loss: chase KOs, but avoid feeding — deaths cost you tie-breaks.
- On touch, drag the camera near enemies and aim assist will help you stay on target; use the left stick to strafe around them.

## Troubleshooting

| Problem | Try this |
|---|---|
| Windows SmartScreen warning | The build is unsigned: **More info → Run anyway**. |
| Game doesn't start / black screen | Update your graphics drivers; the game uses Godot's Mobile renderer (Vulkan on Windows, OpenGL/Metal on macOS). Try `--rendering-driver opengl3` from a terminal if Vulkan is unavailable. |
| Low FPS | SETTINGS → Graphics preset **LOW**. Close other GPU-heavy apps. |
| LAN players can't connect | Same Wi-Fi network, correct LAN IP shown in the host lobby, allow **UDP 7777** through the host's firewall/router; guest Wi-Fi / AP isolation blocks device-to-device traffic. |
| Android won't install the APK | Allow "install unknown apps" for your file manager/browser; the APK is arm64 and needs Android 7.0+. Uninstall older copies first. |
| Touch controls missing | Controls appear once a run starts (Play / Arena / LAN); they are hidden in menus and while paused. |
| No sound | Check the in-game Master volume and your device's media volume. |
| Progress lost | Progress is stored on the device; deleting the app/save file clears it. LAN Arena and Arena do not grant XP/credits. |
| Gamepad | Not supported yet — keyboard/mouse or touch only. |

## Credits

Open **CREDITS** on the main menu for every asset, font, sound and model with its licence and source (generated from [ASSETS.md](ASSETS.md)). Only CC0, CC BY and self-made assets are used. Special thanks to Quaternius (Universal Animation Library, CC0), Google Fonts (Bungee and Chakra Petch, SIL Open Font License 1.1) and the Godot Engine team.

## For builders

- Build: [docs/BUILD.md](docs/BUILD.md) — Windows and Android export with the committed presets and helper scripts.
- Android toolchain setup: [docs/ANDROID_SETUP.md](docs/ANDROID_SETUP.md).
- Tests: `godot --headless --path . --script tests/run_tests.gd` (and `--import` first).
- Two-instance LAN smoke test: `tools/lan_selftest.sh`; bot match tuning: `tools/arena_sim.gd`.
- Frame-cost profiler and current numbers: [docs/PERF.md](docs/PERF.md), `tools/profile.gd`.
- Task history / current state: [docs/STATUS.md](docs/STATUS.md).
