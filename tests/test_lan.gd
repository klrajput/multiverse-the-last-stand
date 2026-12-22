extends "res://tests/suite.gd"
## T13 LAN checks: lobby roster + bot fill, protocol helpers (input, display
## names, reconciliation, standings/results), host ArenaMode remote fighters /
## snapshots / bot takeover, client snapshot prediction, interpolation, death,
# events and results, lobby UI, and main host-only LAN flow (bots fill slots).

const MATCH_DATA_PATH: String = "res://data/arena_match.json"

var _world: Node3D


func test_lan_roster_lobby_rules_and_bot_fill() -> void:
	var roster := LanRoster.new()
	check(roster.slots.size() == 4, "four arena slots")
	check(not roster.can_start(), "empty roster cannot start")
	roster.host(1, "titan")
	check_eq(roster.slot_of(1), 0, "host is slot 0")
	check(roster.can_start(), "host alone can start (empty slots become bots)")
	check_eq(roster.peer_count(), 1, "host counts as a player")
	check_eq(roster.join(101, "phantom"), 1, "first client gets slot 1")
	check_eq(roster.join(102, "volt"), 2, "second client gets slot 2")
	check_eq(roster.join(103, "titan"), 3, "third client gets slot 3")
	check_eq(roster.join(104, "volt"), -1, "fifth player is rejected")
	check_eq(roster.slot_of(101), 1, "slot lookup by peer id")
	check_eq(roster.slot_of(999), -1, "unknown peer has no slot")
	check_eq(roster.join(101, "volt"), 1, "re-joining peer keeps its slot")
	check(not roster.can_join(), "full lobby cannot be joined")
	check(not roster.can_start(), "lobby waits for clients to ready up")
	check(roster.set_ready(101, true), "client 1 can ready")
	check(not roster.all_ready(), "client 2 not ready yet")
	check(roster.set_ready(102, true), "client 2 can ready")
	check(roster.set_ready(103, true), "client 3 can ready")
	check(roster.can_start(), "all connected players ready")
	check(roster.set_hero(102, "phantom"), "client can change hero")
	check(not roster.set_hero(102, "dragon"), "unknown hero rejected")
	check(roster.set_difficulty("hard"), "difficulty changes")
	check(not roster.set_difficulty("insane"), "unknown difficulty rejected")
	check_eq(roster.slot_of(103), 3, "slot 3 peer tracked")
	check(roster.leave(102) == 2, "leaving frees the slot")
	check_eq(roster.slot_of(102), -1, "left peer has no slot")
	check_eq(roster.peer_count(), 3, "three players after leaving")
	check(roster.can_start(), "remaining ready players keep the lobby startable")
	roster.leave(101)
	roster.leave(103)
	check(roster.can_start(), "host alone ready again")
	var config: Dictionary = roster.build_match_config(4242, 12.0)
	check_eq(int(config.get("seed", 0)), 4242, "match config carries the seed")
	check_eq(float(config.get("duration", 0.0)), 12.0, "match config carries the duration")
	var slots: Array = config.get("slots", [])
	check_eq(slots.size(), 4, "match config has four slots")
	check(not bool(slots[0]["is_bot"]) and bool(slots[0]["is_host"]), "host slot is human host")
	check(bool(slots[1]["is_bot"]), "empty slot 1 is a bot")
	check(bool(slots[2]["is_bot"]), "empty slot 2 is a bot")
	check(bool(slots[3]["is_bot"]), "empty slot 3 is a bot")
	check_eq(String(slots[1]["hero_id"]), "volt", "slot 1 bot uses Volt")
	check_eq(String(slots[2]["hero_id"]), "titan", "slot 2 bot uses Titan")
	check_eq(String(slots[3]["hero_id"]), "phantom", "slot 3 bot uses Phantom")
	check_eq(String(config.get("difficulty", "")), "hard", "chosen difficulty carried into the config")
	# One client + two bots.
	roster.join(201, "phantom")
	roster.set_ready(201, true)
	var mixed: Dictionary = roster.build_match_config(7, -1.0)
	var mixed_slots: Array = mixed.get("slots", [])
	check(not bool(mixed_slots[1]["is_bot"]), "joined slot 1 is human")
	check_eq(int(mixed_slots[1]["peer_id"]), 201, "slot 1 carries the peer id")
	check_eq(String(mixed_slots[1]["hero_id"]), "phantom", "slot 1 carries the chosen hero")
	check(bool(mixed_slots[2]["is_bot"]) and bool(mixed_slots[3]["is_bot"]), "empty slots 2-3 are bots")
	check_eq(float(mixed.get("duration", 0.0)), -1.0, "default duration encoded as -1")
	# Round-trip for lobby sync.
	var copy := LanRoster.new()
	copy.from_dict(roster.to_dict())
	check_eq(copy.peer_count(), 2, "roster round-trips players")
	check_eq(copy.slot_of(201), 1, "roster round-trips peer slots")
	check_eq(String(copy.slots[1]["hero_id"]), "phantom", "roster round-trips hero choice")
	# Bots fill disconnected players' slots in the next config.
	roster.leave(201)
	check(bool((roster.build_match_config(1, -1.0).get("slots", []) as Array)[1]["is_bot"]), "left client's slot becomes a bot")
	check_eq(LanSession.local_ip().split(".").size(), 4, "local_ip returns an IPv4 address")


func test_lan_protocol_commands_names_and_results() -> void:
	var command := InputCommand.new()
	command.move = Vector2(0.6, -0.8)
	command.attack = true
	command.ability_1 = true
	command.ultimate = true
	command.jump = true
	var payload: Dictionary = LanProtocol.command_to_dict(command, 1.25, 9)
	check_eq(int(payload.get("seq", 0)), 9, "input payload carries the sequence")
	var decoded: InputCommand = LanProtocol.dict_to_command(payload)
	check(is_equal_approx(decoded.move.x, 0.6) and is_equal_approx(decoded.move.y, -0.8), "input move round-trips")
	check(decoded.attack and decoded.ability_1 and decoded.ultimate and decoded.jump, "input actions round-trip")
	check(not decoded.ability_2 and not decoded.dodge, "unset actions stay false")
	check(is_equal_approx(LanProtocol.payload_yaw(payload), 1.25), "input yaw round-trips")
	var clamped: Vector2 = LanProtocol.dict_to_command({"mx": 9.0, "my": 9.0}).move
	check(is_equal_approx(clamped.length(), 1.0), "input move is clamped to unit length")
	check_eq(LanProtocol.hero_name("titan"), "TITAN", "hero display name")
	check_eq(LanProtocol.display_name(1, 1, "phantom", false, false), "YOU · PHANTOM", "own perspective display name")
	check_eq(LanProtocol.display_name(0, 1, "titan", false, true), "HOST · TITAN", "host display name from a client")
	check_eq(LanProtocol.display_name(2, 1, "volt", false, false), "P3 · VOLT", "other client display name")
	check_eq(LanProtocol.display_name(2, 0, "titan", true, false), "BOT P3 · TITAN", "bot display name")
	check_eq(LanProtocol.display_name(0, 0, "titan", false, true), "YOU · TITAN", "host sees itself as YOU")
	# Position reconciliation: ignore tiny errors, blend medium, snap large.
	var origin := Vector3(0.0, 0.0, 0.0)
	var tiny: Dictionary = LanProtocol.reconcile_position(origin, Vector3(0.1, 0.0, 0.0), 0.05)
	check(not bool(tiny["snapped"]) and (tiny["position"] as Vector3).is_equal_approx(origin), "small prediction error is kept")
	var medium: Dictionary = LanProtocol.reconcile_position(origin, Vector3(0.8, 0.0, 0.0), 0.05)
	check(not bool(medium["snapped"]), "medium error blends instead of snapping")
	var medium_pos: Vector3 = medium["position"] as Vector3
	check(medium_pos.x > 0.0 and medium_pos.x < 0.8, "medium blend moves part way toward the host")
	var large: Dictionary = LanProtocol.reconcile_position(origin, Vector3(4.0, 0.0, 0.0), 0.05)
	check(bool(large["snapped"]) and (large["position"] as Vector3).is_equal_approx(Vector3(4.0, 0.0, 0.0)), "large error snaps to the host")
	# Compact snapshot wire round-trip stays below the ENet MTU.
	var verbose: Dictionary = {
		"time_left": 12.5, "duration": 240.0, "finished": false, "difficulty": "hard",
		"kill_feed": ["BOT P3 · TITAN KO'd HOST · TITAN"] as Array[String],
		"fighters": [
			{"slot": 0, "hero_id": "titan", "is_bot": false, "is_host": true, "is_remote": false, "peer_id": 1, "name": "HOST", "display": "HOST", "kills": 2, "deaths": 1, "alive": true, "respawn_left": 0.0, "pos": Vector3(1.0, 0.06, 2.0), "yaw": 0.5, "velocity": Vector3(0.0, 0.0, -3.0), "hp": 120.0, "max_hp": 180.0, "invulnerable": true},
			{"slot": 1, "hero_id": "phantom", "is_bot": false, "is_host": false, "is_remote": true, "peer_id": 42, "name": "P2", "display": "P2", "kills": 0, "deaths": 2, "alive": false, "respawn_left": 1.25, "pos": Vector3(-14.0, 0.06, -12.0), "yaw": -2.2, "velocity": Vector3.ZERO, "hp": 0.0, "max_hp": 100.0, "invulnerable": false},
			{"slot": 2, "hero_id": "volt", "is_bot": true, "is_host": false, "is_remote": false, "peer_id": 0, "name": "BOT", "display": "BOT", "kills": 1, "deaths": 0, "alive": true, "respawn_left": 0.0, "pos": Vector3(4.0, 0.06, 4.0), "yaw": 1.0, "velocity": Vector3(1.0, 0.0, 0.0), "hp": 100.0, "max_hp": 100.0, "invulnerable": false},
			{"slot": 3, "hero_id": "titan", "is_bot": true, "is_host": false, "is_remote": false, "peer_id": 0, "name": "BOT", "display": "BOT", "kills": 0, "deaths": 0, "alive": true, "respawn_left": 0.0, "pos": Vector3(8.0, 0.06, 8.0), "yaw": 0.0, "velocity": Vector3.ZERO, "hp": 180.0, "max_hp": 180.0, "invulnerable": false},
		],
	}
	var wire: Dictionary = LanProtocol.encode_snapshot(verbose)
	check_eq(int(wire.get("v", 0)), 2, "snapshot wire format versioned")
	check(JSON.stringify(wire).length() < 1300, "encoded snapshot fits a single ENet packet")
	var snap_back: Dictionary = LanProtocol.decode_snapshot(wire)
	check_eq(float(snap_back.get("time_left", 0.0)), 12.5, "snapshot time round-trips")
	check_eq(float(snap_back.get("duration", 0.0)), 240.0, "snapshot duration round-trips")
	check(not bool(snap_back.get("finished", true)), "snapshot finish flag round-trips")
	check_eq((snap_back.get("fighters", []) as Array).size(), 4, "snapshot fighters round-trip")
	var d0: Dictionary = (snap_back["fighters"] as Array)[0]
	check_eq(String(d0["hero_id"]), "titan", "snapshot hero id round-trips")
	check(bool(d0["is_host"]) and not bool(d0["is_bot"]), "snapshot host flag round-trips")
	check(bool(d0["invulnerable"]), "snapshot invulnerability flag round-trips")
	check((d0["pos"] as Vector3).is_equal_approx(Vector3(1.0, 0.06, 2.0)), "snapshot position round-trips")
	check((d0["velocity"] as Vector3).is_equal_approx(Vector3(0.0, 0.0, -3.0)), "snapshot velocity round-trips")
	check_eq(float(d0["hp"]), 120.0, "snapshot hp round-trips")
	var d1: Dictionary = (snap_back["fighters"] as Array)[1]
	check(not bool(d1["alive"]) and is_equal_approx(float(d1["respawn_left"]), 1.25), "snapshot death + respawn countdown round-trip")
	check(not bool(d1["is_bot"]) and not bool(d1["is_host"]), "snapshot human flags round-trip")
	var d2: Dictionary = (snap_back["fighters"] as Array)[2]
	check(bool(d2["is_bot"]), "snapshot bot flag round-trips")
	check((snap_back.get("kill_feed", []) as Array)[0].contains("KO'd"), "snapshot kill feed round-trips")
	check_eq(String(snap_back.get("difficulty", "")), "hard", "snapshot difficulty round-trips")
	check_eq(LanProtocol.decode_snapshot(verbose), verbose, "verbose snapshots pass through decode unchanged")
	# Standings and results are built from the host snapshot, local = YOU.
	var fighters: Array = [
		{"slot": 2, "hero_id": "titan", "is_bot": true, "is_host": false, "name": "BOT", "kills": 3, "deaths": 1, "alive": true},
		{"slot": 0, "hero_id": "volt", "is_bot": false, "is_host": true, "name": "HOST", "kills": 3, "deaths": 2, "alive": true},
		{"slot": 1, "hero_id": "phantom", "is_bot": false, "is_host": false, "name": "P2", "kills": 3, "deaths": 2, "alive": true},
		{"slot": 3, "hero_id": "phantom", "is_bot": true, "is_host": false, "name": "BOT", "kills": 1, "deaths": 4, "alive": false},
	]
	var standings: Array[Dictionary] = LanProtocol.build_standings(fighters, 1)
	check_eq(standings.size(), 4, "standings include all fighters")
	check_eq(int(standings[0]["slot"]), 2, "kills rank first")
	check_eq(String(standings[0]["display"]), "BOT P3 · TITAN", "bot display in standings")
	check_eq(String(standings[1]["display"]), "HOST · VOLT", "host outranks on fewer deaths")
	check_eq(String(standings[2]["display"]), "YOU · PHANTOM", "local player display in standings")
	check(bool(standings[2]["is_player"]), "local player highlighted")
	check(not bool(standings[1]["is_player"]), "host not highlighted on the client")
	check_eq(LanProtocol.player_rank(standings), 3, "client rank 3 from local slot")
	var snapshot: Dictionary = {"fighters": fighters, "duration": 240.0}
	var results: Dictionary = LanProtocol.build_results(snapshot, 1, 240.0)
	check(not bool(results["victory"]), "rank 3 is not a victory")
	check_eq(int(results["rank"]), 3, "results carry rank")
	check(String(results["subtitle"]).contains("3rd place"), "subtitle shows placement")
	check(String(results["subtitle"]).contains("3 KO"), "subtitle shows local kills")
	check(String(results["stats"]).contains("RANK #3 / 4"), "stats show rank")
	var score_text: String = String(results["score_text"])
	check(score_text.contains("YOU · PHANTOM"), "score text has the local player")
	check(score_text.contains("BOT P4 · PHANTOM"), "score text has the fourth slot bot")
	check(score_text.find("YOU · PHANTOM") < score_text.find("BOT P4 · PHANTOM"), "score text is sorted")
	var host_view: Dictionary = LanProtocol.build_results(snapshot, 0, 240.0)
	check(String(host_view["subtitle"]).contains("2nd place"), "host sees itself as 2nd place")
	check(not bool(host_view["victory"]), "host rank 2 is not a victory")
	var win_snapshot: Dictionary = {"fighters": [
		{"slot": 0, "hero_id": "volt", "is_bot": false, "is_host": true, "kills": 5, "deaths": 1, "alive": true},
		{"slot": 1, "hero_id": "phantom", "is_bot": false, "is_host": false, "kills": 2, "deaths": 3, "alive": true},
	], "duration": 240.0}
	var win: Dictionary = LanProtocol.build_results(win_snapshot, 0, 240.0)
	check(bool(win["victory"]), "first place is a victory")
	check(String(win["subtitle"]).contains("1st place"), "victory subtitle")
	check(String(win["stats"]).contains("RANK #1 / 2"), "victory stats")


func test_combat_system_client_has_no_authority() -> void:
	await _spawn_arena_world()
	var hero := _spawn_hero("titan", 0, Vector3(0.0, 0.06, 15.0))
	var attacker := _spawn_hero("volt", 1, Vector3(0.0, 0.06, 12.0))
	await _tree().physics_frame
	var before: float = hero.get_health().current_hp
	CombatSystem.local_authority = false
	var dealt: float = CombatSystem.apply_damage(hero, 50.0, attacker, {"knockback": 0.0})
	check_eq(dealt, 0.0, "client apply_damage is a no-op")
	check_eq(hero.get_health().current_hp, before, "client health does not change from local damage")
	check(not hero.is_dead(), "client hero is not killed by local damage")
	CombatSystem.local_authority = true
	var dealt_host: float = CombatSystem.apply_damage(hero, 10.0, attacker, {"knockback": 0.0})
	check(dealt_host > 0.0, "authority restored: damage applies again")
	await _free_world()


func test_lan_arena_host_mode_remote_input_snapshot_and_bot_takeover() -> void:
	await _spawn_arena_world()
	var player := _spawn_hero("titan", 0, Vector3(0.0, 0.06, 15.0))
	var arena := ArenaMode.new()
	arena.name = "LanHostArena"
	_world.add_child(arena)
	var snapshots: Array[Dictionary] = []
	var events: Array[Dictionary] = []
	arena.snapshot_ready.connect(func(payload: Dictionary) -> void: snapshots.append(payload))
	arena.event_occurred.connect(func(event: Dictionary) -> void: events.append(event))
	arena.setup(player, {
		"difficulty": "hard", "duration": 20.0, "seed": 555, "networked": true, "host_peer_id": 1,
		"first_spawn_invulnerable": 0.0,
		"remote_fighters": [{"slot": 1, "peer_id": 42, "hero_id": "phantom", "name": "P2"}],
	})
	check(arena.is_networked(), "arena runs in networked host mode")
	check_eq(arena.get_fighter_count(), 4, "host + remote + 2 bots = 4 fighters")
	var heroes: Array[Hero] = arena.get_fighter_heroes()
	var remote_info: Dictionary = arena.get_fighter_info(heroes[1])
	check(bool(remote_info["is_remote"]) and not bool(remote_info["is_bot"]), "slot 1 is remote human")
	check_eq(int(remote_info["peer_id"]), 42, "remote fighter keeps the peer id")
	check_eq(String(remote_info["display"]), "P2 · PHANTOM", "remote fighter display name")
	var bot_info: Dictionary = arena.get_fighter_info(heroes[2])
	check(bool(bot_info["is_bot"]) and not bool(bot_info["is_remote"]), "slot 2 is a bot filling the empty slot")
	check_eq(String(bot_info["display"]), "BOT P3 · TITAN", "networked bot display name")
	check_eq(String(arena.get_fighter_info(heroes[3])["display"]), "BOT P4 · PHANTOM", "second bot display name")
	check(arena.get_fighter_brain(heroes[1]) == null, "remote fighter has no bot brain")
	check(arena.get_fighter_brain(heroes[2]) != null, "bot fighter has a brain")
	# Remote input drives the remote fighter (move + yaw) and snapshots go out at ~20 Hz.
	var remote: Hero = heroes[1]
	var start_pos: Vector3 = remote.global_position
	arena.apply_remote_input(1, {"mx": 0.0, "my": 1.0, "yaw": 0.0, "seq": 1})
	for _i in 30:
		await _tree().physics_frame
	check(remote.global_position.distance_to(start_pos) > 0.5, "remote input moves the remote fighter")
	check(remote.camera_yaw < 0.2 and remote.camera_yaw > -0.2, "remote yaw is applied to the remote fighter")
	check(snapshots.size() >= 2, "host broadcasts snapshots (~20 Hz)")
	var snapshot: Dictionary = snapshots[snapshots.size() - 1]
	check_eq((snapshot.get("fighters", []) as Array).size(), 4, "snapshot has all four fighters")
	check(snapshot.has("time_left") and snapshot.has("duration") and snapshot.has("finished"), "snapshot has timer and finish flag")
	check(snapshot.has("kill_feed"), "snapshot has the kill feed")
	var snap_remote: Dictionary = (snapshot["fighters"] as Array)[1]
	check(bool(snap_remote["is_remote"]) and not bool(snap_remote["is_bot"]), "snapshot marks remote fighter")
	check((snap_remote["pos"] as Vector3).distance_to(remote.global_position) < 0.6, "snapshot position matches the host hero")
	check(snap_remote.has("hp") and snap_remote.has("max_hp") and snap_remote.has("velocity") and snap_remote.has("alive"), "snapshot has fighter state")
	check(not arena.apply_remote_input(0, {"mx": 1.0}), "host player slot rejects remote input")
	check(not arena.apply_remote_input(2, {"mx": 1.0}), "bot slot rejects remote input")
	# Host damage events and kill attribution.
	events.clear()
	CombatSystem.apply_damage(player, 9999.0, remote, {"knockback": 0.0, "attack": "special"})
	for _i in 3:
		await _tree().physics_frame
	var damage_event: Dictionary = {}
	var final_found: bool = false
	for event: Dictionary in events:
		if String(event.get("kind", "")) == "damage":
			damage_event = event
	check(not damage_event.is_empty(), "host emits damage events for clients")
	check_eq(int(damage_event.get("target_slot", -1)), 0, "damage event names the target slot")
	check_eq(int(damage_event.get("source_slot", -1)), 1, "damage event names the source slot")
	check(bool(damage_event.get("is_kill", false)), "damage event marks kills")
	check_eq(arena.get_fighter_info(remote)["kills"], 1, "remote killer gets the kill")
	check_eq(arena.get_fighter_info(player)["deaths"], 1, "host player death recorded")
	# Disconnect mid-match: the host swaps the remote fighter to a bot.
	events.clear()
	arena.apply_remote_input(1, {"mx": 0.0, "my": 1.0, "yaw": 0.0, "seq": 2})
	check(arena.replace_remote_with_bot(1), "remote fighter can be replaced by a bot")
	var replaced: Dictionary = arena.get_fighter_info(remote)
	check(bool(replaced["is_bot"]) and not bool(replaced["is_remote"]), "replacement fighter is a bot")
	check_eq(int(replaced["peer_id"]), 0, "replacement bot has no peer")
	check_eq(String(replaced["display"]), "BOT P2 · PHANTOM", "replacement bot is named after its slot")
	check(arena.get_fighter_brain(remote) != null, "replacement bot has a brain")
	check(not arena.replace_remote_with_bot(1), "already replaced slot cannot be replaced again")
	check(not arena.replace_remote_with_bot(0), "host player cannot be replaced")
	check(not arena.apply_remote_input(1, {"mx": 1.0}), "replaced slot no longer accepts remote input")
	var before_bot: Vector3 = remote.global_position
	for _i in 40:
		await _tree().physics_frame
	check(remote.global_position.distance_to(before_bot) > 0.3 or remote.is_dead(), "replacement bot keeps moving/fighting")
	snapshots.clear()
	for _i in 30:
		await _tree().physics_frame
	check(snapshots.size() >= 1, "snapshots continue after bot takeover")
	var last_snap: Dictionary = snapshots[snapshots.size() - 1]
	var slot1_snap: Dictionary = (last_snap["fighters"] as Array)[1]
	check(bool(slot1_snap["is_bot"]) and not bool(slot1_snap["is_remote"]), "snapshot shows the bot takeover")
	check_eq(String(slot1_snap["display"]), "BOT P2 · PHANTOM", "snapshot bot display name")
	# Restart resets remote inputs and emits restarted + a fresh snapshot.
	var restarted_count: Array[int] = [0]
	arena.restarted.connect(func() -> void: restarted_count[0] += 1)
	snapshots.clear()
	events.clear()
	arena.finish_match()
	for _i in 2:
		await _tree().physics_frame
	var final_event: Dictionary = {}
	for event: Dictionary in events:
		if String(event.get("kind", "")) == "final":
			final_event = event
	check(not final_event.is_empty(), "host sends a reliable final snapshot event")
	check(bool((final_event.get("snapshot", {}) as Dictionary).get("finished", false)), "final snapshot is finished")
	arena.restart_match()
	check_eq(restarted_count[0], 1, "restart emits restarted for LAN notification")
	check(snapshots.size() >= 1, "restart broadcasts a fresh snapshot")
	check(not bool((snapshots[snapshots.size() - 1]).get("finished", true)), "restart snapshot is running")
	check_eq(arena.get_player_kills(), 0, "restart clears scores")
	await _free_world()


func test_lan_client_prediction_interpolation_death_events_and_results() -> void:
	await _spawn_arena_world()
	var config: Dictionary = {
		"difficulty": "normal", "duration": 30.0, "seed": 99,
		"slots": [
			{"slot": 0, "peer_id": 1, "hero_id": "titan", "is_bot": false, "is_host": true, "name": "HOST"},
			{"slot": 1, "peer_id": 42, "hero_id": "phantom", "is_bot": false, "is_host": false, "name": "P2"},
			{"slot": 2, "peer_id": 0, "hero_id": "volt", "is_bot": true, "is_host": false, "name": "BOT"},
			{"slot": 3, "peer_id": 0, "hero_id": "titan", "is_bot": true, "is_host": false, "name": "BOT"},
		],
	}
	var local := _spawn_hero("phantom", 1, Vector3(0.0, 0.06, 15.0))
	var client := LanArenaClient.new()
	client.name = "LanClientTest"
	_world.add_child(client)
	client.setup(local, 1, config, null)
	check_eq(client.get_local_slot(), 1, "client knows its slot")
	check_eq(client.get_local_hero(), local, "local hero is the predicted hero")
	check(client.get_hero_for_slot(0) != null and client.get_hero_for_slot(2) != null and client.get_hero_for_slot(3) != null, "replicas exist for other slots")
	check(client.get_hero_for_slot(1) == local, "slot lookup returns the local hero")
	var initial_standings: Array[Dictionary] = client.get_current_standings()
	check_eq(initial_standings.size(), 4, "initial standings from roster")
	var you_index: int = -1
	for i in initial_standings.size():
		if bool(initial_standings[i]["is_player"]):
			you_index = i
	check(you_index >= 0, "local player is highlighted before the first snapshot")
	check_eq(String(initial_standings[you_index]["display"]), "YOU · PHANTOM", "initial own display name")
	check(client.accepts_input() and not client.is_finished(), "client accepts input before the match ends")
	# First snapshot: local hero gets host position; replicas move toward host targets.
	var host_positions: Dictionary = {
		0: Vector3(4.0, 0.06, 6.0), 1: Vector3(6.0, 0.06, 8.0), 2: Vector3(-4.0, 0.06, 4.0), 3: Vector3(8.0, 0.06, 10.0),
	}
	var damage_seen: Array[Dictionary] = []
	var ability_seen: Array[String] = []
	var action_seen: Array[String] = []
	var finished_local: Array[bool] = []
	var on_damage := func(target: Node, amount: float, info: Dictionary) -> void:
		damage_seen.append({"target": target, "amount": amount, "info": info})
	var on_ability := func(hero: Node, slot: String) -> void:
		ability_seen.append("%s:%s" % [(hero as Hero).hero_id, slot])
	var on_action := func(hero: Node, action: String) -> void:
		action_seen.append("%s:%s" % [(hero as Hero).hero_id, action])
	EventBus.instance.damage_dealt.connect(on_damage)
	EventBus.instance.ability_used.connect(on_ability)
	EventBus.instance.hero_action.connect(on_action)
	client.match_finished_local.connect(func(victory: bool) -> void: finished_local.append(victory))
	client.apply_snapshot(_make_snapshot(28.0, 30.0, false, host_positions, {0: [0, 0, true], 1: [0, 0, true], 2: [1, 0, true], 3: [0, 1, true]}, [1, 2, 3, 0], {0: 180.0, 1: 90.0, 2: 100.0, 3: 180.0}))
	check_eq(client.get_snapshot_count(), 1, "snapshot counted")
	check_eq(client.get_time_left(), 28.0, "timer from snapshot")
	check_eq(client.get_duration(), 30.0, "duration from snapshot")
	check_eq(String(client.get_arena_hud().get_scoreboard_text()).contains("YOU · PHANTOM"), true, "HUD scoreboard shows local player")
	check(client.get_arena_hud().get_scoreboard_text().contains("BOT P3 · VOLT"), "HUD scoreboard shows bots")
	check(client.get_arena_hud().get_timer_text().begins_with("0:"), "HUD timer text")
	# Local hero: a 6.3 m error is snapped to the host position.
	check(local.global_position.distance_to(host_positions[1]) < 0.6, "large local prediction error snaps toward the host position")
	# Replicas interpolate toward their target positions.
	for _i in 40:
		await _tree().process_frame
	check(client.get_hero_for_slot(0).global_position.distance_to(host_positions[0]) < 0.6, "replica interpolates to host position")
	check(client.get_hero_for_slot(2).global_position.distance_to(host_positions[2]) < 0.6, "second replica interpolates")
	check(client.get_current_rank() >= 1, "rank computed from snapshots")
	# Small local error (below the blend threshold) is left untouched.
	local.global_position = host_positions[1] + Vector3(0.05, 0.0, 0.0)
	client.apply_snapshot(_make_snapshot(27.5, 30.0, false, host_positions, {0: [0, 0, true], 1: [0, 0, true], 2: [1, 0, true], 3: [0, 1, true]}, [1, 2, 3, 0], {0: 180.0, 1: 80.0, 2: 100.0, 3: 180.0}))
	check(absf(local.global_position.x - (host_positions[1].x + 0.05)) < 0.001, "small prediction error is kept (smooth movement)")
	check_eq(local.get_health().current_hp, 80.0, "snapshot drives local health")
	# Remote events drive local VFX/audio signals and ult charge, not health changes.
	client.apply_event({"kind": "damage", "target_slot": 0, "source_slot": 1, "amount": 12.0, "attack": "arc_bolt", "is_kill": false, "crit": false, "hitstop": 0.03})
	check_eq(damage_seen.size(), 1, "damage event emitted locally")
	check_eq(damage_seen[0]["target"], client.get_hero_for_slot(0), "damage event targets the replica")
	check_eq(damage_seen[0]["info"].get("source"), local, "damage event carries the local source")
	var host_replica_hp: float = client.get_hero_for_slot(0).get_health().current_hp
	check_eq(host_replica_hp, 180.0, "remote damage event does not mutate replica health locally")
	client.apply_event({"kind": "ability", "slot": 0, "ability_slot": "ultimate"})
	check(ability_seen.has("titan:ultimate"), "remote ability event triggers visuals/audio locally")
	ability_seen.clear()
	client.apply_event({"kind": "ability", "slot": 1, "ability_slot": "special"})
	check(ability_seen.is_empty(), "own-slot ability events are ignored (already predicted locally)")
	client.apply_event({"kind": "action", "slot": 2, "action": "jump"})
	check(action_seen.has("volt:jump"), "remote action event triggers jump visuals")
	# Local death from a snapshot: hidden, no input, respawn countdown, then revived.
	client.apply_snapshot(_make_snapshot(20.0, 30.0, false, host_positions, {0: [0, 0, true], 1: [0, 1, false], 2: [1, 0, true], 3: [0, 1, true]}, [1, 2, 3, 0], {0: 180.0, 1: 0.0, 2: 100.0, 3: 180.0}))
	check(client.is_local_dead() and not client.accepts_input(), "client local hero death from snapshot")
	check(not local.visible and local.collision_layer == 0, "dead local hero hidden and non-collidable")
	check_eq(client.get_arena_hud().is_respawn_visible(), true, "respawn countdown visible")
	check(client.get_arena_hud().get_respawn_text().contains("RESPAWNING"), "respawn text shown")
	for _i in 5:
		await _tree().process_frame
	check(client.get_arena_hud().get_respawn_text().contains("RESPAWNING"), "respawn countdown continues between snapshots")
	client.apply_snapshot(_make_snapshot(18.5, 30.0, false, host_positions, {0: [0, 0, true], 1: [1, 0, true], 2: [1, 0, true], 3: [0, 1, true]}, [1, 2, 3, 0], {0: 180.0, 1: 90.0, 2: 100.0, 3: 180.0}))
	check(not client.is_local_dead() and client.accepts_input(), "local hero revives from snapshot")
	check(local.visible and local.collision_layer == CollisionLayers.COMBATANT, "revived local hero is visible and collidable")
	check_eq(local.get_health().current_hp, 90.0, "revived local hero health from snapshot")
	check(local.global_position.distance_to(host_positions[1]) < 1.0, "revived local hero snapped to host position")
	check(not client.get_arena_hud().is_respawn_visible(), "respawn countdown hidden after reviving")
	# Replica death/respawn.
	var replica2: Hero = client.get_hero_for_slot(2)
	client.apply_snapshot(_make_snapshot(18.0, 30.0, false, host_positions, {0: [0, 0, true], 1: [1, 0, true], 2: [1, 0, false], 3: [0, 1, true]}, [1, 2, 3, 0], {0: 180.0, 1: 90.0, 2: 0.0, 3: 180.0}))
	check(not replica2.visible and replica2.is_dead(), "dead replica hidden with death pose state")
	client.apply_snapshot(_make_snapshot(17.5, 30.0, false, host_positions, {0: [0, 0, true], 1: [1, 0, true], 2: [1, 0, true], 3: [0, 1, true]}, [1, 2, 3, 0], {0: 180.0, 1: 90.0, 2: 100.0, 3: 180.0}))
	check(replica2.visible and not replica2.is_dead(), "revived replica visible again")
	# Final snapshot: results overlay, local perspective, input frozen.
	client.apply_event({"kind": "final", "snapshot": _make_snapshot(0.0, 30.0, true, host_positions, {0: [2, 1, true], 1: [4, 2, true], 2: [1, 3, true], 3: [0, 4, true]}, [1, 2, 3, 0], {0: 20.0, 1: 90.0, 2: 100.0, 3: 180.0})})
	check(client.is_finished() and not client.accepts_input(), "final snapshot finishes the client match")
	check_eq(finished_local.size(), 1, "client emits match_finished_local once")
	check(finished_local[0], "client rank 1 is a victory")
	var overlay: ResultOverlay = client.get_overlay()
	check(overlay.is_shown(), "client shows the results overlay")
	check_eq(overlay.get_title_text(), "VICTORY", "client results title")
	check(overlay.get_subtitle_text().contains("1st place"), "client results subtitle")
	check(overlay.get_subtitle_text().contains("4 KO"), "client results local kills")
	check(overlay.get_stats_text().contains("RANK #1 / 4"), "client results rank")
	check(overlay.get_rewards_text().contains("YOU · PHANTOM"), "client score text local name")
	check(overlay.get_rewards_text().contains("BOT P3 · VOLT"), "client score text bot name")
	check(overlay.get_rewards_text().contains("HOST · TITAN"), "client score text host name")
	check(not overlay.is_daily_visible(), "client arena results hide Daily Rift")
	check_eq(overlay.get_run_again_button().get_label_text(), "PLAY AGAIN", "client run-again label")
	# Duplicate final snapshot does not re-announce results.
	client.apply_snapshot(_make_snapshot(0.0, 30.0, true, host_positions, {0: [2, 1, true], 1: [4, 2, true], 2: [1, 3, true], 3: [0, 4, true]}, [1, 2, 3, 0], {0: 20.0, 1: 90.0, 2: 100.0, 3: 180.0}))
	check_eq(finished_local.size(), 1, "results announced only once")
	# Play Again on a session-less client restarts locally.
	overlay.get_run_again_button().pressed.emit()
	for _i in 2:
		await _tree().process_frame
	check(not client.is_finished() and not overlay.is_shown(), "local restart hides results and resumes")
	check(client.accepts_input(), "local restart accepts input again")
	for entry: Dictionary in client.get_current_standings():
		check_eq(int(entry["kills"]), 0, "scores reset after restart")
	EventBus.instance.damage_dealt.disconnect(on_damage)
	EventBus.instance.ability_used.disconnect(on_ability)
	EventBus.instance.hero_action.disconnect(on_action)
	await _free_world()


func test_lan_lobby_ui_host_and_client_states() -> void:
	var ui := LanLobbyUI.new()
	_tree().root.add_child(ui)
	await _tree().process_frame
	var events: Array[String] = []
	ui.host_requested.connect(func(port: int, hero: String) -> void: events.append("host:%d:%s" % [port, hero]))
	ui.join_requested.connect(func(address: String, port: int, hero: String) -> void: events.append("join:%s:%d:%s" % [address, port, hero]))
	ui.leave_requested.connect(func() -> void: events.append("leave"))
	ui.start_requested.connect(func() -> void: events.append("start"))
	ui.hero_changed.connect(func(hero: String) -> void: events.append("hero:" + hero))
	ui.difficulty_changed.connect(func(difficulty: String) -> void: events.append("difficulty:" + difficulty))
	ui.ready_changed.connect(func(ready: bool) -> void: events.append("ready:" + str(ready)))
	ui.back_requested.connect(func() -> void: events.append("back"))
	ui.open()
	check(ui.is_open(), "lobby UI opens")
	check_eq(ui.get_state(), "connect", "starts on the connect screen")
	check(ui.get_lan_ip_text().contains("Your LAN IP:"), "shows the host LAN IP hint")
	check(ui.get_host_button().visible and ui.get_join_button().visible, "host/join buttons visible")
	ui.set_connect_fields("192.168.1.20", 7800)
	ui.get_host_button().pressed.emit()
	check_eq(events.pop_back(), "host:7800:volt", "host button emits port + hero")
	ui.select_hero("titan")
	ui.get_join_button().pressed.emit()
	check_eq(events.pop_back(), "join:192.168.1.20:7800:titan", "join button emits address + port + hero")
	ui.get_back_button().pressed.emit()
	check_eq(events.pop_back(), "back", "back button emits back")
	# Host lobby with one un-ready client.
	var state: Dictionary = {
		"difficulty": "normal",
		"slots": [
			{"occupied": true, "peer_id": 1, "hero_id": "titan", "ready": true, "is_host": true},
			{"occupied": true, "peer_id": 42, "hero_id": "phantom", "ready": false, "is_host": false},
			{"occupied": false, "peer_id": 0, "hero_id": "", "ready": false, "is_host": false},
			{"occupied": false, "peer_id": 0, "hero_id": "", "ready": false, "is_host": false},
		],
	}
	ui.apply_lobby(state, 0, true)
	check_eq(ui.get_state(), "lobby", "lobby state shown")
	check_eq(ui.get_slot_text(0), "YOU · TITAN", "host row is YOU")
	check_eq(ui.get_slot_state(0), "HOST", "host row state")
	check_eq(ui.get_slot_text(1), "P2 · PHANTOM", "client row shows player")
	check_eq(ui.get_slot_state(1), "NOT READY", "unready client state")
	check_eq(ui.get_slot_text(2), "BOT P3 · TITAN", "empty slot 2 previews its match bot name")
	check_eq(ui.get_slot_state(2), "BOT FILL", "empty slot state")
	check_eq(ui.get_slot_text(3), "BOT P4 · PHANTOM", "empty slot 3 previews its match bot name")
	check(ui.get_start_button().visible, "host sees START MATCH")
	check(not ui.get_ready_button().visible, "host has no READY button")
	check(ui.get_difficulty_row().visible, "host can choose bot difficulty")
	check(ui.get_start_button().disabled, "start disabled while a client is not ready")
	check(ui.get_start_button().get_label_text().contains("WAITING"), "start button explains the wait")
	ui.get_difficulty_button("hard").pressed.emit()
	check_eq(events.pop_back(), "difficulty:hard", "difficulty button emits")
	check(ui.get_difficulty_button("hard").selected, "difficulty button highlights")
	ui.get_hero_button("volt").pressed.emit()
	check_eq(events.pop_back(), "hero:volt", "hero button emits hero change")
	check(ui.get_hero_button("volt").selected, "hero button highlights")
	ui.get_leave_button().pressed.emit()
	check_eq(events.pop_back(), "leave", "leave button emits leave")
	# Client lobby where everyone is ready.
	var ready_state: Dictionary = {
		"difficulty": "hard",
		"slots": [
			{"occupied": true, "peer_id": 1, "hero_id": "titan", "ready": true, "is_host": true},
			{"occupied": true, "peer_id": 42, "hero_id": "phantom", "ready": true, "is_host": false},
			{"occupied": false, "peer_id": 0, "hero_id": "", "ready": false, "is_host": false},
			{"occupied": false, "peer_id": 0, "hero_id": "", "ready": false, "is_host": false},
		],
	}
	ui.apply_lobby(ready_state, 1, false)
	check_eq(ui.get_slot_text(0), "HOST · TITAN", "client sees the host row")
	check_eq(ui.get_slot_text(1), "YOU · PHANTOM", "client sees itself as YOU")
	check_eq(ui.get_slot_state(1), "READY", "ready client state")
	check(ui.get_ready_button().visible, "client sees READY toggle")
	check(not ui.get_start_button().visible, "client cannot start the match")
	check(not ui.get_difficulty_row().visible, "client cannot change bot difficulty")
	check_eq(ui.get_ready_button().get_label_text(), "CANCEL READY", "ready toggle shows current state")
	check(ui.get_lobby_info_text().contains("P2"), "lobby info names the local slot")
	ui.get_ready_button().pressed.emit()
	check_eq(events.pop_back(), "ready:false", "ready toggle emits the new state")
	ui.get_ready_button().pressed.emit()
	check_eq(events.pop_back(), "ready:true", "ready toggle emits ready again")
	# Host lobby once ready: start enabled.
	ready_state["slots"][1]["ready"] = true
	ui.apply_lobby(ready_state, 0, true)
	check(not ui.get_start_button().disabled, "start enabled when all connected players are ready")
	check_eq(ui.get_start_button().get_label_text(), "START MATCH", "start label when enabled")
	ui.get_start_button().pressed.emit()
	check_eq(events.pop_back(), "start", "start button emits start")
	ui.set_status("Could not reach host", true)
	check_eq(ui.get_status_text(), "Could not reach host", "status text shown")
	ui.open()
	check_eq(ui.get_state(), "connect", "re-opening returns to the connect screen")
	check_eq(ui.get_status_text(), "", "re-opening clears the status")
	ui.close()
	check(not ui.is_open(), "lobby UI closes")
	ui.queue_free()
	await _tree().process_frame


func test_main_lan_lobby_host_match_with_bot_fill_and_menu_return() -> void:
	GameSettings.reset_defaults()
	var main: Node = load("res://scenes/main.tscn").instantiate()
	_tree().root.add_child(main)
	for _i in 5:
		await _tree().physics_frame
	main.call("_return_to_menu")
	for _i in 3:
		await _tree().process_frame
	var menu := main.get_node("MainMenu") as MainMenu
	check(menu != null and menu.is_open(), "main menu open")
	if menu != null:
		menu.get_button("lan").pressed.emit()
	for _i in 2:
		await _tree().process_frame
	var lobby := main.get_node("LanLobbyUI") as LanLobbyUI
	check(lobby != null and lobby.is_open(), "LAN button opens the lobby UI")
	check(not menu.is_open(), "main menu hidden behind the lobby")
	if lobby != null:
		lobby.set_connect_fields("127.0.0.1", 7811)
		lobby.get_host_button().pressed.emit()
	for _i in 3:
		await _tree().process_frame
	var session := main.get_node_or_null("LanSession") as LanSession
	check(session != null and session.is_host, "hosting creates a LAN session")
	if session != null:
		check_eq(session.get_port(), 7811, "host uses the chosen port")
		check(session.roster.slot_of(1) == 0, "host occupies slot 0")
		check(lobby.get_state() == "lobby", "host goes to the lobby screen")
		check_eq(lobby.get_slot_text(0), "YOU · VOLT", "host row in lobby")
		check_eq(lobby.get_slot_state(2), "BOT FILL", "empty slots preview bots")
		check(not lobby.get_start_button().disabled, "host can start alone (bots fill slots)")
		lobby.get_difficulty_button("hard").pressed.emit()
		for _i in 2:
			await _tree().process_frame
		check_eq(session.roster.difficulty, "hard", "host difficulty applied to the lobby")
		check_eq(lobby.get_difficulty_button("hard").selected, true, "difficulty shown selected")
		lobby.get_start_button().pressed.emit()
	for _i in 8:
		await _tree().physics_frame
	check(main.get_node_or_null("Survival") == null, "LAN arena is not survival")
	var arena := main.get_node_or_null("ArenaMatch") as ArenaMode
	check(arena != null and arena.is_networked(), "host match runs a networked ArenaMode")
	check(main.get_node_or_null("LanArena") == null, "host has no client renderer")
	check(lobby != null and not lobby.is_open(), "lobby hidden during the match")
	check(not _tree().paused, "match unpaused")
	if arena != null:
		check_eq(arena.get_fighter_count(), 4, "host + 3 bots = 4 fighters")
		check_eq(arena.get_difficulty(), "hard", "selected difficulty used")
		check(_tree().get_nodes_in_group("arena_fighters").size() == 4, "four arena fighters")
		for slot in [1, 2, 3]:
			check(bool(arena.get_fighter_info(arena.get_fighter_heroes()[slot])["is_bot"]), "empty slot %d is a bot" % slot)
		# Pause works and names the LAN host.
		Input.action_press("pause")
		for _i in 2:
			await _tree().physics_frame
		Input.action_release("pause")
		await _tree().process_frame
		var pause := main.get_node_or_null("PauseMenu") as PauseMenu
		check(pause != null and pause.is_open(), "Esc pauses the LAN match")
		check(pause != null and pause.get_subtitle_text().contains("LAN ARENA"), "pause subtitle names LAN")
		check(pause != null and pause.get_subtitle_text().contains("HOST"), "pause subtitle names the host role")
		Input.action_press("pause")
		for _i in 2:
			await _tree().physics_frame
		Input.action_release("pause")
		await _tree().process_frame
		check(not _tree().paused, "Esc resumes the LAN match")
		# Pause restart keeps the LAN match running.
		Input.action_press("pause")
		for _i in 2:
			await _tree().physics_frame
		Input.action_release("pause")
		await _tree().process_frame
		pause = main.get_node_or_null("PauseMenu") as PauseMenu
		if pause != null:
			pause.get_button("restart").pressed.emit()
		for _i in 6:
			await _tree().physics_frame
		check(not _tree().paused, "LAN pause restart resumes")
		check(arena != null and not arena.is_finished(), "LAN pause restart resets the match")
		# Finish, results, Main Menu tears the LAN session down.
		arena.finish_match()
		for _i in 3:
			await _tree().physics_frame
		var overlay: ResultOverlay = arena.get_overlay()
		check(overlay != null and overlay.is_shown(), "LAN host results shown")
		var menu_button := overlay.get_node_or_null("Root/Center/Panel/Column/MainMenu") as ShardButton
		check(menu_button != null, "LAN results have Main Menu")
		if menu_button != null:
			menu_button.pressed.emit()
	for _i in 5:
		await _tree().process_frame
	check(main.get_node_or_null("ArenaMatch") == null, "LAN host arena torn down")
	check(main.get_node_or_null("LanSession") == null, "LAN session closed on return to menu")
	check(main.get_node_or_null("ArenaMatch") == null and main.get_node_or_null("Hero") == null, "run nodes freed")
	var menu_after := main.get_node_or_null("MainMenu") as MainMenu
	check(menu_after != null and menu_after.is_open(), "returns to the main menu")
	check(not _tree().paused, "menu unpaused")
	main.queue_free()
	await _tree().process_frame
	GameSettings.reset_defaults()


# ------------------------------- helpers -------------------------------


func _make_snapshot(time_left: float, duration: float, finished: bool, positions: Dictionary, stats: Dictionary, alive_order: Array, hp: Dictionary) -> Dictionary:
	var slots: Array = [
		{"slot": 0, "hero_id": "titan", "is_bot": false, "is_host": true, "name": "HOST"},
		{"slot": 1, "hero_id": "phantom", "is_bot": false, "is_host": false, "name": "P2"},
		{"slot": 2, "hero_id": "volt", "is_bot": true, "is_host": false, "name": "BOT"},
		{"slot": 3, "hero_id": "titan", "is_bot": true, "is_host": false, "name": "BOT"},
	]
	var fighters: Array[Dictionary] = []
	for slot in 4:
		var st: Array = stats.get(slot, [0, 0, true])
		var pos: Vector3 = positions.get(slot, Vector3(0.0, 0.06, 15.0))
		fighters.append({
			"slot": slot, "hero_id": String(slots[slot]["hero_id"]),
			"is_bot": bool(slots[slot]["is_bot"]), "is_host": bool(slots[slot]["is_host"]),
			"peer_id": 0 if bool(slots[slot]["is_bot"]) else slot + 40,
			"name": String(slots[slot]["name"]),
			"kills": int(st[0]), "deaths": int(st[1]), "alive": bool(st[2]),
			"respawn_left": 1.5 if not bool(st[2]) else 0.0,
			"pos": pos, "yaw": 0.0, "velocity": Vector3.ZERO,
			"hp": float(hp.get(slot, 100.0)), "max_hp": 180.0 if String(slots[slot]["hero_id"]) == "titan" else 100.0,
			"invulnerable": false,
		})
	return {"time_left": time_left, "duration": duration, "finished": finished, "fighters": fighters, "kill_feed": ["BOT P3 · VOLT KO'd HOST · TITAN"] as Array[String], "difficulty": "normal"}


func _spawn_arena_world() -> void:
	_world = Node3D.new()
	_world.name = "TestLanWorld"
	_tree().root.add_child(_world)
	var arena_data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/arena.json"))
	NeoEarthMap.build_arena(_world, arena_data)


func _spawn_hero(hero_id: String, slot: int, world_position: Vector3) -> Hero:
	var hero := Hero.new()
	hero.hero_id = hero_id
	hero.name = "LanHero_%d" % slot
	_world.add_child(hero)
	hero.global_position = world_position
	return hero


func _free_world() -> void:
	CombatSystem.local_authority = true
	for hero in _tree().get_nodes_in_group("arena_fighters"):
		if hero != null and is_instance_valid(hero):
			hero.remove_from_group("arena_fighters")
	if _world != null and is_instance_valid(_world):
		_world.queue_free()
	_world = null
	for _i in 3:
		await _tree().process_frame
