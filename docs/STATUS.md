# Status
Tasks: T00-T13 complete. Next: T14 Android (prompts/TASKS.md). Gate G3 (two devices finish a match) still needs a manual run on two physical devices; the two-instance local ENet check passes.

## Done (T13 LAN multiplayer)
- src/net/lan_roster.gd: lobby rules (4 slots, host slot 0 + 3 clients, hero choice, ready flags, difficulty, join/leave); empty or left slots become bots in the match config.
- src/net/lan_session.gd: ENet host/join by IP + UDP port (default 7777); lobby RPCs, client input (unreliable ordered), 20 Hz snapshots (unreliable ordered), reliable events/final snapshot, restart request+broadcast, peer_left/host_left, LAN IP helper.
- src/net/lan_protocol.gd: InputCommand encode/decode, per-player display names (YOU / HOST / Pn / BOT Pn · HERO), compact snapshot wire format under the ENet MTU, client reconciliation (ignore <0.35 m, blend, snap >2.5 m), standings/results from host snapshots.
- Host-authoritative Arena: host keeps running ArenaMode (damage, kills, respawns, timer, results); remote fighters are driven by networked InputCommands; clients never simulate damage (CombatSystem.local_authority=false) or bots.
- src/net/lan_arena_client.gd: local hero movement/own-ability prediction + reconciliation; other fighters are Hero replicas interpolated from snapshots; HP/alive/respawn/timer/scores from host; replicated damage/ability/action events drive local VFX, audio, HUD numbers; ArenaHud + results overlay built from snapshots; PLAY AGAIN requests a host restart.
- Disconnect handling: client drop mid-match -> host swaps that fighter to a "BOT Pn · HERO" without stopping the match; lobby drop frees the slot; host drop -> clients return to Main Menu with "Host disconnected — the LAN match ended."; full lobby / match in progress rejects joins.
- UI: MainMenu LAN ARENA button + notice line; src/ui/lan_lobby_ui.gd: host/join screen (IP, port, LAN IP hint), live 4-slot lobby (YOU/HOST/Pn/BOT rows, READY/NOT READY/BOT FILL), hero pick, host bot difficulty, client READY toggle, host START MATCH, LEAVE/BACK.
- CLI flags: --lan-host[=port], --lan-join=<ip>[:port], --lan-auto, --lan-hero=<id>, --lan-difficulty=<d>, --lan-duration=<s>, --lan-selftest; existing --hero/--daily/headless survival paths unchanged.
- Tests: tests/test_lan.gd (7: roster/bot fill, protocol wire + names + reconciliation + results, client no authority, host remote input/snapshot/damage/bot takeover/restart, client prediction/interpolation/death/events/results, lobby UI, main host LAN match + pause + menu return); total 138 passing.
- Two-process ENet smoke: tools/lan_selftest.sh -> LAN_SELFTEST PASS (host + client report matching kills/ranks; client predicted P2 position 19.55,0,19.55 equals host's remote P2 position after a forward walk).
- Screenshots: artifacts/t13_menu.png, t13_lobby_host.png, t13_lobby_client.png, t13_host_match.png, t13_client_match.png, t13_host_results.png, t13_client_results.png.

## Verify
- godot --headless --path . --import
- godot --headless --path . --script tests/run_tests.gd
- GODOT=<godot> tools/lan_selftest.sh
- Two-instance local: godot --path . --windowed -- --lan-host=7777   and   godot --path . --windowed -- --lan-join=127.0.0.1:7777  (host: START MATCH; client: pick hero + READY). Auto: add --lan-auto to both.
- Two devices: same Wi-Fi, host shows its LAN IP in the lobby, client enters it, allow UDP 7777 through the host firewall.

## Known
- Local two-instance ENet is verified; two physical devices (Gate G3) and Wi-Fi firewall/router behaviour were not tested here.
- LAN only (no internet matchmaking/NAT traversal); host-authoritative so the host can cheat; no reconnect/resume — a dropped client's slot is a bot and cannot be reclaimed; no LAN Survival/co-op, Arena only.
- Client pause/settings are local-only (the host keeps simulating); break reminder counts LAN match time.
- Remote ability telegraphs/projectiles/decoys are not replicated; damage events, kills, HP, respawns, timer, scoreboard and results are. Client ability/ultimate cooldowns and ult charge are predicted locally; input/snapshots are unreliable (a lost attack press can be missed); snapshots are 20 Hz compact.
- LAN matches grant no XP/credits/missions; bots are the T12 host-side heuristic; up to 3 clients; duplicate hero picks allowed; bot takeover keeps the fighter's existing KOs/deaths.
