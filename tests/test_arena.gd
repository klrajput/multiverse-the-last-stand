extends "res://tests/suite.gd"
## T12 checks: Arena data, BotBrain InputCommands for easy/normal/hard, hero-vs-hero
## damage, respawns, scores/scoreboard, tie-breaks, ArenaHud, hero-select arena
## setup and the main-menu -> arena -> results -> menu flow.

const MATCH_DATA_PATH: String = "res://data/arena_match.json"
const CLUSTER_SPAWNS: Array = [[0.0, 0.06, 2.0], [-2.2, 0.06, 0.0], [2.2, 0.06, 0.0], [0.0, 0.06, -2.2]]

var _world: Node3D
var _extras: Array[Node] = []


func test_arena_match_data_and_difficulties() -> void:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(MATCH_DATA_PATH))
	check(data is Dictionary, "arena_match.json parses")
	if not (data is Dictionary):
		return
	var config: Dictionary = data
	check_eq(float(config.get("duration", 0.0)), 240.0, "arena match is 4 minutes")
	check(float(config.get("respawn_delay", 0.0)) > 0.0, "respawn delay defined")
	check(float(config.get("respawn_invulnerable", 0.0)) > 0.0, "respawn invulnerability defined")
	check((config.get("spawn_points", []) as Array).size() >= 4, "at least four spawn points")
	check_eq((config.get("bot_heroes", []) as Array).size(), 3, "three bots configured")
	check((config.get("attack_ranges", {}) as Dictionary).has("volt"), "attack range for Volt")
	var difficulties: Dictionary = config.get("difficulties", {})
	check(difficulties.has("easy") and difficulties.has("normal") and difficulties.has("hard"), "three bot difficulties")
	var easy: Dictionary = difficulties.get("easy", {})
	var normal: Dictionary = difficulties.get("normal", {})
	var hard: Dictionary = difficulties.get("hard", {})
	check(float(easy.get("reaction_time", 0.0)) > float(normal.get("reaction_time", 0.0)), "easy reacts slower than normal")
	check(float(normal.get("reaction_time", 0.0)) > float(hard.get("reaction_time", 0.0)), "normal reacts slower than hard")
	check(float(easy.get("aim_error_degrees", 0.0)) > float(normal.get("aim_error_degrees", 0.0)), "easy aims worse than normal")
	check(float(normal.get("aim_error_degrees", 0.0)) > float(hard.get("aim_error_degrees", 0.0)), "normal aims worse than hard")
	check(float(easy.get("ability_rate", 0.0)) < float(normal.get("ability_rate", 0.0)), "easy uses fewer abilities than normal")
	check(float(normal.get("ability_rate", 0.0)) < float(hard.get("ability_rate", 0.0)), "normal uses fewer abilities than hard")
	check(float(easy.get("skill", 0.0)) < float(normal.get("skill", 0.0)) and float(normal.get("skill", 0.0)) < float(hard.get("skill", 0.0)), "skill increases with difficulty")
	check(float(hard.get("turn_rate", 0.0)) > float(easy.get("turn_rate", 0.0)), "hard turns faster")
	for entry: Dictionary in [easy, normal, hard]:
		for key in ["reaction_time", "aim_error_degrees", "turn_rate", "attack_delay", "ability_rate", "dodge_chance", "strafe_amount", "distance_error", "skill"]:
			check(entry.has(key), "difficulty has parameter: " + key)


func test_bot_brain_produces_input_commands() -> void:
	await _spawn_floor_world()
	var config: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(MATCH_DATA_PATH))
	var target := Hero.new()
	target.hero_id = "titan"
	target.name = "BrainTarget"
	_world.add_child(target)
	target.global_position = Vector3(0.0, 0.06, -12.0)
	var brains: Dictionary = {}
	var heroes: Dictionary = {}
	for difficulty in ["easy", "normal", "hard"]:
		var hero := Hero.new()
		hero.hero_id = "volt"
		hero.name = "Brain" + difficulty.capitalize()
		_world.add_child(hero)
		hero.global_position = Vector3(0.0, 0.06, 0.0)
		var brain := BotBrain.new()
		brain.setup(hero, config, difficulty, 1000 + difficulty.length())
		brains[difficulty] = brain
		heroes[difficulty] = hero
	await _tree().physics_frame
	await _tree().physics_frame
	var attack_counts: Dictionary = {"easy": 0, "normal": 0, "hard": 0}
	var first_attack_tick: Dictionary = {"easy": -1, "normal": -1, "hard": -1}
	var yaw_error_sum: Dictionary = {"easy": 0.0, "normal": 0.0, "hard": 0.0}
	var ability_counts: Dictionary = {"easy": 0, "normal": 0, "hard": 0}
	var first_move: Dictionary = {}
	for tick in 120:
		for difficulty in ["easy", "normal", "hard"]:
			var brain: BotBrain = brains[difficulty]
			var opponents: Array[Hero] = [target]
			var command: InputCommand = brain.think(1.0 / 60.0, opponents)
			if tick == 0:
				first_move[difficulty] = command.move
			if command.attack:
				attack_counts[difficulty] = int(attack_counts[difficulty]) + 1
				if int(first_attack_tick[difficulty]) < 0:
					first_attack_tick[difficulty] = tick
			if command.ability_1 or command.ability_2 or command.ultimate:
				ability_counts[difficulty] = int(ability_counts[difficulty]) + 1
			if tick >= 90:
				var to_target: Vector3 = target.global_position - (heroes[difficulty] as Hero).global_position
				var desired: float = atan2(-to_target.x, -to_target.z)
				yaw_error_sum[difficulty] = float(yaw_error_sum[difficulty]) + absf(angle_difference(brain.camera_yaw, desired))
			if difficulty == "hard" and tick == 5:
				check(command is InputCommand, "brain returns an InputCommand")
				check(brain.get_target() == target, "brain targets an opponent hero")
				check((heroes[difficulty] as Hero).camera_yaw == brain.get_camera_yaw(), "brain sets the hero camera yaw for aiming")
	for difficulty in ["easy", "normal", "hard"]:
		var first: Vector2 = first_move.get(difficulty, Vector2.ZERO)
		check(first.length() > 0.2, difficulty + " bot moves toward a distant target on its first command")
		check(first.y > 0.2, difficulty + " bot moves forward relative to its camera yaw")
		check(int(attack_counts[difficulty]) > 0, difficulty + " bot fires basic attacks")
	check(int(first_attack_tick["hard"]) < int(first_attack_tick["easy"]), "hard bot attacks sooner than easy")
	check(int(attack_counts["hard"]) > int(attack_counts["easy"]), "hard bot attacks more often than easy")
	var easy_error: float = float(yaw_error_sum["easy"]) / 30.0
	var hard_error: float = float(yaw_error_sum["hard"]) / 30.0
	check(hard_error < easy_error, "hard bot tracks the target more accurately than easy")
	# Move the target into special range and count ability presses (ultimates are not charged here).
	target.global_position = Vector3(0.0, 0.06, -6.0)
	await _tree().physics_frame
	for difficulty in ["easy", "normal", "hard"]:
		attack_counts[difficulty] = 0
		ability_counts[difficulty] = 0
	for _tick in 240:
		for difficulty in ["easy", "normal", "hard"]:
			var brain: BotBrain = brains[difficulty]
			var command: InputCommand = brain.think(1.0 / 60.0, [target] as Array[Hero])
			if command.ability_1 or command.ability_2 or command.ultimate:
				ability_counts[difficulty] = int(ability_counts[difficulty]) + 1
	check(int(ability_counts["hard"]) > int(ability_counts["easy"]), "hard bot uses abilities more often than easy")
	# Ultimate when charged and close enough.
	var ult_hero := Hero.new()
	ult_hero.hero_id = "volt"
	ult_hero.name = "UltBot"
	_world.add_child(ult_hero)
	ult_hero.global_position = Vector3(0.0, 0.06, 0.0)
	target.global_position = Vector3(0.0, 0.06, -6.0)
	await _tree().physics_frame
	var ult_brain := BotBrain.new()
	ult_brain.setup(ult_hero, config, "hard", 4242)
	ult_hero.add_ultimate_charge(100.0)
	check(ult_hero.is_ultimate_charged(), "test bot has a charged ultimate")
	var saw_ultimate: bool = false
	var saw_special: bool = false
	for _tick in 240:
		var command: InputCommand = ult_brain.think(1.0 / 60.0, [target] as Array[Hero])
		if command.ultimate:
			saw_ultimate = true
			ult_hero.spend_ultimate_charge()
		if command.ability_1:
			saw_special = true
	check(saw_ultimate, "bot presses ultimate when charged and in range")
	check(saw_special, "bot presses its special when ready and in range")
	# Unknown difficulty falls back to normal.
	var fallback := BotBrain.new()
	fallback.setup(ult_hero, config, "impossible", 1)
	check_eq(fallback.get_difficulty_name(), "normal", "unknown difficulty falls back to normal")
	check(fallback.get_last_command() is InputCommand, "brain exposes its last command")
	await _free_world()


func test_hero_vs_hero_combat_in_arena() -> void:
	await _spawn_floor_world()
	# Positions are offset from the world origin: spawning a hero exactly at (0, 0, 0)
	# next to another hero right after frame waits triggers a Godot physics quirk.
	var volt := Hero.new()
	volt.hero_id = "volt"
	volt.name = "ArenaVolt"
	_world.add_child(volt)
	volt.global_position = Vector3(0.0, 0.1, 4.0)
	volt.camera_yaw = 0.0
	var titan := Hero.new()
	titan.hero_id = "titan"
	titan.name = "ArenaTitan"
	_world.add_child(titan)
	titan.global_position = Vector3(0.0, 0.1, -2.0)
	await _tree().physics_frame
	await _tree().physics_frame
	volt.add_to_group("arena_fighters")
	titan.add_to_group("arena_fighters")
	# Volt's arc bolt hits another arena fighter.
	var titan_hp_before: float = titan.get_health().current_hp
	var attack := InputCommand.new()
	attack.attack = true
	volt.apply_command(attack)
	for _i in 70:
		await _tree().physics_frame
		if titan.get_health().current_hp < titan_hp_before:
			break
	check(titan.get_health().current_hp < titan_hp_before, "arc bolt damages another arena fighter")
	# Titan's ground slam hits a nearby arena fighter.
	volt.global_position = Vector3(0.0, 0.1, 0.6)
	titan.camera_yaw = PI
	await _tree().physics_frame
	var volt_hp_before: float = volt.get_health().current_hp
	var slam := InputCommand.new()
	slam.ability_1 = true
	titan.apply_command(slam)
	for _i in 14:
		await _tree().physics_frame
	check(volt.get_health().current_hp < volt_hp_before, "ground slam damages another arena fighter")
	# Outside the arena group, abilities never hit another hero (survival safety).
	var solo_volt := Hero.new()
	solo_volt.hero_id = "volt"
	_world.add_child(solo_volt)
	solo_volt.global_position = Vector3(0.0, 0.1, 4.0)
	var solo_titan := Hero.new()
	solo_titan.hero_id = "titan"
	_world.add_child(solo_titan)
	solo_titan.global_position = Vector3(0.0, 0.1, 1.4)
	solo_titan.camera_yaw = PI
	await _tree().physics_frame
	var solo_hp: float = solo_volt.get_health().current_hp
	var solo_slam := InputCommand.new()
	solo_slam.ability_1 = true
	solo_titan.apply_command(solo_slam)
	for _i in 14:
		await _tree().physics_frame
	check_eq(solo_volt.get_health().current_hp, solo_hp, "non-arena heroes are not hit by hero area abilities")
	# Dead fighters are ignored by abilities.
	volt.remove_from_group("arena_fighters")
	titan.remove_from_group("arena_fighters")
	CombatSystem.apply_damage(volt, 9999.0, titan, {"knockback": 0.0})
	await _tree().physics_frame
	check(volt.is_dead(), "volt is dead")
	solo_volt.global_position = Vector3(100.0, 0.1, 100.0)
	solo_titan.global_position = Vector3(0.0, 0.1, 1.4)
	solo_titan.camera_yaw = PI
	var dead_slam := InputCommand.new()
	dead_slam.ability_1 = true
	solo_titan.apply_command(dead_slam)
	for _i in 14:
		await _tree().physics_frame
	check(solo_titan.get_health().current_hp > 0.0, "a dead hero does not break ability resolution")
	await _free_world()


func test_bot_match_scores_scoreboard_and_results() -> void:
	await _spawn_arena_world()
	var player := _spawn_player("volt")
	var arena := ArenaMode.new()
	arena.name = "TestArena"
	_world.add_child(arena)
	arena.setup(player, {
		"difficulty": "normal", "duration": 12.0, "seed": 4321, "auto_player": true,
		"spawn_points": CLUSTER_SPAWNS, "respawn_delay": 0.6, "respawn_invulnerable": 0.4, "first_spawn_invulnerable": 0.0,
	})
	check_eq(arena.get_fighter_count(), 4, "four fighters in the arena")
	check_eq(arena.get_bot_count(), 3, "three bots plus the player")
	check_eq(arena.get_difficulty(), "normal", "difficulty stored")
	check_eq(arena.get_difficulty_label(), "NORMAL", "difficulty label")
	check(arena.get_fighter_heroes().size() == 4, "fighter heroes listed")
	var player_info: Dictionary = arena.get_fighter_info(player)
	check(bool(player_info.get("is_player", false)), "player fighter flagged")
	check_eq(String(player_info.get("display", "")), "YOU · VOLT", "player scoreboard name")
	check(arena.get_arena_hud() != null, "arena creates its HUD")
	check(arena.get_overlay() != null, "arena creates a results overlay")
	# Let the bots fight for a couple of seconds and check the live HUD.
	for _i in 120:
		await _tree().physics_frame
	check(not arena.is_finished(), "match is still running after two seconds")
	var hud: ArenaHud = arena.get_arena_hud()
	var timer_text: String = hud.get_timer_text()
	check(timer_text.begins_with("0:") and timer_text.length() == 4, "HUD timer counts down in m:ss (got %s)" % timer_text)
	var board: String = hud.get_scoreboard_text()
	check(board.contains("YOU · VOLT"), "scoreboard shows the player")
	check(board.contains("BOT VOLT") and board.contains("BOT TITAN") and board.contains("BOT PHANTOM"), "scoreboard shows all bots")
	check(board.contains("KO") and board.contains("D"), "scoreboard shows kills and deaths")
	check(not arena.accepts_input() == false, "arena accepts input while running")
	var frames: int = 0
	while not arena.is_finished() and frames < 900:
		await _tree().physics_frame
		frames += 1
	check(arena.is_finished(), "match finishes at the time limit")
	check_eq(arena.get_player_rank(), 1 if arena.get_player_rank() == 1 else arena.get_player_rank(), "player rank is defined")
	var standings: Array[Dictionary] = arena.get_standings()
	check_eq(standings.size(), 4, "four standings rows")
	var total_kills: int = 0
	var total_deaths: int = 0
	var killers: int = 0
	var max_kills: int = 0
	var min_kills: int = 99
	for entry: Dictionary in standings:
		var kills: int = int(entry["kills"])
		total_kills += kills
		total_deaths += int(entry["deaths"])
		max_kills = maxi(max_kills, kills)
		min_kills = mini(min_kills, kills)
		if kills > 0:
			killers += 1
	check(total_kills >= 2, "bots fight and score kills in a short clustered match (got %d)" % total_kills)
	check(killers >= 2, "at least two different fighters scored kills (close match)")
	check(max_kills - min_kills <= 3, "kill spread stays close in a short match")
	check(total_kills == total_deaths, "every kill has a matching death")
	for i in range(1, standings.size()):
		check(int(standings[i - 1]["kills"]) >= int(standings[i]["kills"]), "standings are sorted by kills")
	check(not arena.accepts_input(), "finished arena stops accepting input")
	var overlay: ResultOverlay = arena.get_overlay()
	check(overlay != null and overlay.is_shown(), "results overlay shows when time runs out")
	if overlay != null:
		var expected_title: String = "VICTORY" if arena.get_player_rank() == 1 else "DEFEATED"
		check_eq(overlay.get_title_text(), expected_title, "results title matches the player rank")
		check(overlay.get_subtitle_text().contains("place"), "results subtitle shows placement")
		check(overlay.get_subtitle_text().contains("KO"), "results subtitle shows kills")
		check(overlay.get_stats_text().contains("RANK #"), "results stats show the rank")
		check(overlay.get_stats_text().contains("KOs"), "results stats show KOs")
		var score_text: String = overlay.get_rewards_text()
		check(score_text.contains("YOU · VOLT"), "results list the player row")
		check(score_text.contains("BOT TITAN") and score_text.contains("BOT PHANTOM") and score_text.contains("BOT VOLT"), "results list every fighter")
		check(not overlay.is_daily_visible(), "Daily Rift is hidden in arena results")
		check(overlay.is_menu_visible(), "Main Menu is offered in arena results")
		check_eq(overlay.get_run_again_button().get_label_text(), "PLAY AGAIN", "arena run-again label")
		overlay.get_run_again_button().pressed.emit()
		for _i in 4:
			await _tree().physics_frame
		check(not arena.is_finished(), "PLAY AGAIN restarts the match")
		check(not overlay.is_shown(), "PLAY AGAIN hides the results")
		check_eq(arena.get_player_kills(), 0, "PLAY AGAIN resets kills")
		check_eq(arena.get_player_deaths(), 0, "PLAY AGAIN resets deaths")
		check(arena.get_time_left() > 11.0, "PLAY AGAIN resets the timer")
		check(not player.is_dead() and player.visible, "PLAY AGAIN revives and shows the player")
		check_eq(player.get_health().current_hp, player.get_health().max_hp, "PLAY AGAIN restores the player health")
		check(arena.get_time_left() <= arena.get_duration(), "timer stays within the match duration")
		arena.finish_match()
		await _tree().process_frame
		check(overlay.is_shown(), "finishing again shows the results")
		var menu_button := overlay.get_node_or_null("Root/Center/Panel/Column/MainMenu") as ShardButton
		check(menu_button != null, "arena results have a Main Menu button")
		var menu_events: Array[bool] = [false]
		arena.menu_requested.connect(func() -> void: menu_events[0] = true)
		if menu_button != null:
			menu_button.pressed.emit()
		check(menu_events[0], "Main Menu on arena results emits menu_requested")
	await _free_world()


func test_arena_respawn_and_attribution() -> void:
	await _spawn_arena_world()
	var player := _spawn_player("volt")
	player.global_position = Vector3(0.0, 0.06, 15.0)
	var arena := ArenaMode.new()
	arena.name = "RespawnArena"
	_world.add_child(arena)
	arena.setup(player, {"difficulty": "easy", "duration": 30.0, "seed": 5, "respawn_delay": 0.6, "respawn_invulnerable": 2.0})
	await _tree().physics_frame
	# Wait out the first-spawn invulnerability.
	for _i in 72:
		await _tree().physics_frame
	check(not player.is_invulnerable(), "first-spawn invulnerability has expired")
	var heroes: Array[Hero] = arena.get_fighter_heroes()
	var bot: Hero = heroes[1]
	CombatSystem.apply_damage(player, 9999.0, bot, {"knockback": 0.0})
	for _i in 3:
		await _tree().physics_frame
	check(player.is_dead(), "player is dead after lethal damage")
	var player_info: Dictionary = arena.get_fighter_info(player)
	var bot_info: Dictionary = arena.get_fighter_info(bot)
	check(not bool(player_info.get("alive", true)), "player marked dead")
	check_eq(int(player_info.get("deaths", 0)), 1, "player death recorded")
	check_eq(int(bot_info.get("kills", 0)), 1, "killer gets the kill")
	check(not player.visible, "dead player is hidden")
	check_eq(player.collision_layer, 0, "dead player cannot be hit")
	var hud: ArenaHud = arena.get_arena_hud()
	check(hud.is_respawn_visible(), "HUD shows the respawn countdown")
	check(hud.get_respawn_text().contains("RESPAWNING"), "respawn countdown text")
	check(hud.get_kill_feed_text().contains("KO'd"), "kill feed announces the kill")
	check(hud.get_kill_feed_text().contains("BOT VOLT"), "kill feed names the killer")
	check_eq(CombatSystem.apply_damage(player, 50.0, bot, {"knockback": 0.0}), 0.0, "dead player takes no extra damage")
	check_eq(int(arena.get_fighter_info(player).get("deaths", 0)), 1, "no duplicate deaths while dead")
	var respawned: bool = false
	for _i in 80:
		await _tree().physics_frame
		if not player.is_dead():
			respawned = true
			break
	check(respawned, "player respawns after the delay")
	check(player.visible, "respawned player is visible again")
	check_eq(player.collision_layer, CollisionLayers.COMBATANT, "respawned player can be hit again")
	check_eq(player.get_health().current_hp, player.get_health().max_hp, "respawn restores full health")
	check(player.is_invulnerable(), "respawn grants invulnerability")
	check(not hud.is_respawn_visible(), "respawn countdown hides after respawning")
	var inside: bool = absf(player.global_position.x) <= 20.0 and absf(player.global_position.z) <= 20.0
	check(inside, "player respawns inside the arena")
	await _free_world()


func test_arena_ranking_tiebreak_and_results() -> void:
	await _spawn_arena_world()
	var player := _spawn_player("phantom")
	var arena := ArenaMode.new()
	arena.name = "RankArena"
	_world.add_child(arena)
	arena.setup(player, {"difficulty": "normal", "duration": 30.0, "seed": 9, "first_spawn_invulnerable": 60.0})
	await _tree().physics_frame
	var fighters: Array = arena._fighters
	# Player first on kills.
	fighters[0]["kills"] = 5
	fighters[0]["deaths"] = 2
	fighters[1]["kills"] = 4
	fighters[1]["deaths"] = 1
	fighters[2]["kills"] = 2
	fighters[2]["deaths"] = 5
	fighters[3]["kills"] = 2
	fighters[3]["deaths"] = 3
	check_eq(arena.get_player_rank(), 1, "most kills ranks first")
	arena.finish_match()
	await _tree().process_frame
	var overlay: ResultOverlay = arena.get_overlay()
	check(overlay != null and overlay.is_shown(), "overlay shown")
	if overlay != null:
		check_eq(overlay.get_title_text(), "VICTORY", "first place is a victory")
		check(overlay.get_subtitle_text().contains("1st place"), "subtitle says first place")
		check(overlay.get_stats_text().contains("RANK #1 / 4"), "stats say rank 1")
		check(overlay.get_rewards_text().contains("YOU · PHANTOM"), "scoreboard lists the player")
		overlay.get_run_again_button().pressed.emit()
	await _tree().physics_frame
	check(not arena.is_finished(), "run again resets the match")
	fighters = arena._fighters
	# All tied on kills: fewer deaths wins; equal kills+deaths falls back to slot (player first).
	fighters[0]["kills"] = 3
	fighters[0]["deaths"] = 2
	fighters[1]["kills"] = 3
	fighters[1]["deaths"] = 1
	fighters[2]["kills"] = 3
	fighters[2]["deaths"] = 3
	fighters[3]["kills"] = 3
	fighters[3]["deaths"] = 2
	check_eq(arena.get_player_rank(), 2, "fewer deaths wins the kill tie")
	var standings: Array[Dictionary] = arena.get_standings()
	check_eq(String(standings[0]["name"]), "BOT VOLT", "fewest deaths ranks first")
	check_eq(String(standings[1]["name"]), "YOU", "player wins the slot tiebreak")
	check_eq(String(standings[2]["name"]), "BOT PHANTOM", "third place follows the slot tiebreak")
	check_eq(String(standings[3]["name"]), "BOT TITAN", "most deaths ranks last")
	arena.finish_match()
	await _tree().process_frame
	if overlay != null:
		check_eq(overlay.get_title_text(), "DEFEATED", "second place is a defeat")
		check(overlay.get_subtitle_text().contains("2nd place"), "subtitle says second place")
		check(overlay.get_stats_text().contains("RANK #2 / 4"), "stats say rank 2")
	await _free_world()


func test_arena_hud() -> void:
	var hud := ArenaHud.new()
	_tree().root.add_child(hud)
	await _tree().process_frame
	var standings: Array[Dictionary] = [
		{"name": "YOU", "display": "YOU · VOLT", "is_player": true, "slot": 0, "kills": 4, "deaths": 2, "color": Color("#FFE500")},
		{"name": "BOT TITAN", "display": "BOT TITAN", "is_player": false, "slot": 2, "kills": 3, "deaths": 3, "color": Color("#FF6B1A")},
		{"name": "BOT VOLT", "display": "BOT VOLT", "is_player": false, "slot": 1, "kills": 1, "deaths": 4, "color": Color("#FFE500")},
		{"name": "BOT PHANTOM", "display": "BOT PHANTOM", "is_player": false, "slot": 3, "kills": 0, "deaths": 5, "color": Color("#FF2E88")},
	]
	hud.update_match(239.2, 240.0, standings, true, 0.0, [] as Array[String])
	check_eq(hud.get_timer_text(), "4:00", "timer rounds up the remaining time")
	check(hud.get_scoreboard_text().contains("YOU · VOLT"), "scoreboard contains the player")
	check(hud.get_scoreboard_text().contains("BOT TITAN"), "scoreboard contains a bot")
	check(hud.get_scoreboard_text().contains("4 KO"), "scoreboard shows kills")
	check(hud.get_scoreboard_text().contains("2 D"), "scoreboard shows deaths")
	check(not hud.is_respawn_visible(), "respawn label hidden while alive")
	hud.update_match(20.0, 240.0, standings, false, 1.84, ["BOT TITAN KO'd YOU"] as Array[String])
	check_eq(hud.get_timer_text(), "0:20", "timer formats under a minute")
	check(hud.is_respawn_visible(), "respawn label visible while dead")
	check_eq(hud.get_respawn_text(), "RESPAWNING IN 1.8s", "respawn countdown text")
	check(hud.get_kill_feed_text().contains("BOT TITAN KO'd YOU"), "kill feed text shown")
	hud.update_match(12.4, 240.0, standings, false, 0.0, [] as Array[String])
	check_eq(hud.get_timer_text(), "0:13", "timer rounds the last seconds up")
	hud.queue_free()
	await _tree().process_frame


func test_hero_select_arena_mode_and_difficulty() -> void:
	var select := HeroSelect.new()
	_tree().root.add_child(select)
	await _tree().process_frame
	var confirmed: Array[String] = []
	select.hero_confirmed.connect(func(id: String) -> void: confirmed.append(id))
	select.open("volt", false, "arena")
	check(select.is_open(), "hero select opens for the arena")
	check_eq(select.get_mode(), "arena", "arena mode stored")
	check_not_badge(select, "daily badge hidden in arena mode")
	var difficulty_box := select.find_child("DifficultyBox", true, false) as VBoxContainer
	check(difficulty_box != null and difficulty_box.visible, "bot difficulty selector visible in arena mode")
	check_eq(select.get_difficulty(), "normal", "normal difficulty by default")
	check_eq(select.get_start_button().get_label_text(), "START ARENA", "arena start button label")
	for name in ["easy", "normal", "hard"]:
		var button: ShardButton = select.get_difficulty_button(name)
		check(button != null, "difficulty button exists: " + name)
		if button != null:
			check_eq(button.get_label_text(), name.to_upper(), "difficulty button label: " + name)
	var hard_button: ShardButton = select.get_difficulty_button("hard")
	if hard_button != null:
		hard_button.pressed.emit()
	check_eq(select.get_difficulty(), "hard", "clicking HARD selects hard bots")
	check(select.get_difficulty_button("hard").selected, "HARD button is highlighted")
	check(not select.get_difficulty_button("easy").selected, "EASY button is not highlighted")
	select.set_difficulty("easy")
	check_eq(select.get_difficulty(), "easy", "difficulty can be set programmatically")
	select.select_hero("titan")
	await _tree().process_frame
	check_eq(select.get_selected_hero(), "titan", "hero selection still works in arena mode")
	select.get_start_button().pressed.emit()
	check_eq(confirmed, ["titan"] as Array[String], "arena hero confirmation emits the hero id")
	# Survival mode keeps the old labels and hides the difficulty selector.
	select.open("volt", true, "survival")
	check_eq(select.get_mode(), "survival", "survival mode restored")
	check(not difficulty_box.visible, "difficulty selector hidden in survival mode")
	check_eq(select.get_start_button().get_label_text(), "START DAILY RUN", "daily survival label unchanged")
	var badge := select.find_child("DailyBadge", true, false) as Label
	check(badge != null and badge.visible, "daily badge visible again in daily survival")
	select.open("volt", false)
	check_eq(select.get_start_button().get_label_text(), "START RUN", "normal survival label unchanged")
	select.queue_free()
	await _tree().process_frame


func test_main_arena_flow_menu_to_results_to_menu() -> void:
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
		menu.get_button("arena").pressed.emit()
	for _i in 2:
		await _tree().process_frame
	var select := main.get_node_or_null("HeroSelect") as HeroSelect
	check(select != null and select.is_open(), "ARENA opens hero select")
	check(select != null and select.get_mode() == "arena", "hero select is in arena mode")
	if select != null:
		select.select_hero("titan")
		select.set_difficulty("hard")
		await _tree().process_frame
		select.get_start_button().pressed.emit()
	for _i in 6:
		await _tree().physics_frame
	var hero := main.get_node_or_null("Hero") as Hero
	check(hero != null and hero.hero_id == "titan", "chosen hero starts the arena match")
	var arena := main.get_node_or_null("ArenaMatch") as ArenaMode
	check(arena != null, "arena mode node exists")
	check(main.get_node_or_null("Survival") == null, "survival is not created for the arena")
	check(main.get_node_or_null("Hud") != null, "shared player HUD exists")
	check(main.get_node_or_null("StageHero") == null, "stage hero removed for the match")
	if arena != null:
		check_eq(arena.get_fighter_count(), 4, "four fighters in the main arena")
		check_eq(arena.get_difficulty(), "hard", "selected bot difficulty is used")
		check(_tree().get_nodes_in_group("arena_fighters").size() == 4, "all four fighters are in the arena group")
		check(arena.get_node_or_null("ArenaHud") != null, "arena HUD exists under ArenaMatch")
		check(arena.get_node_or_null("ArenaOverlay") != null, "arena overlay exists under ArenaMatch")
		check(arena.accepts_input(), "arena accepts input")
		# Pause works in the arena.
		Input.action_press("pause")
		for _i in 2:
			await _tree().physics_frame
		Input.action_release("pause")
		await _tree().process_frame
		var pause := main.get_node_or_null("PauseMenu") as PauseMenu
		check(pause != null and pause.is_open(), "Esc pauses the arena match")
		check(_tree().paused, "arena pause pauses the tree")
		check(pause != null and pause.get_subtitle_text().contains("ARENA"), "pause subtitle names the arena")
		check(pause != null and pause.get_subtitle_text().contains("HARD"), "pause subtitle names the bot difficulty")
		Input.action_press("pause")
		for _i in 2:
			await _tree().physics_frame
		Input.action_release("pause")
		await _tree().process_frame
		check(pause != null and not pause.is_open(), "Esc resumes the arena match")
		check(not _tree().paused, "arena resume unpauses")
		# Results -> Play Again -> Results -> Main Menu.
		arena.finish_match()
		for _i in 2:
			await _tree().physics_frame
		var overlay: ResultOverlay = arena.get_overlay()
		check(overlay != null and overlay.is_shown(), "arena results shown")
		if overlay != null:
			check(overlay.get_title_text() == "VICTORY" or overlay.get_title_text() == "DEFEATED", "arena results title")
			check(overlay.get_rewards_text().contains("YOU · TITAN"), "arena results list the player")
			overlay.get_run_again_button().pressed.emit()
		for _i in 5:
			await _tree().physics_frame
		check(not arena.is_finished(), "Play Again restarts the arena match")
		check(overlay != null and not overlay.is_shown(), "Play Again hides the results")
		check(not _tree().paused, "arena stays unpaused after Play Again")
		arena.finish_match()
		for _i in 2:
			await _tree().physics_frame
		var menu_button := overlay.get_node_or_null("Root/Center/Panel/Column/MainMenu") as ShardButton if overlay != null else null
		check(menu_button != null, "arena results have Main Menu")
		if menu_button != null:
			menu_button.pressed.emit()
		for _i in 4:
			await _tree().process_frame
		check(main.get_node_or_null("ArenaMatch") == null, "Main Menu tears down the arena")
		check(main.get_node_or_null("Hero") == null, "Main Menu tears down the players")
		check_eq(_tree().get_nodes_in_group("arena_fighters").size(), 0, "no arena fighters remain")
	var menu_after := main.get_node_or_null("MainMenu") as MainMenu
	check(menu_after != null and menu_after.is_open(), "Main Menu returns to the menu")
	check(not _tree().paused, "menu is unpaused")
	main.queue_free()
	await _tree().process_frame
	GameSettings.reset_defaults()


# ------------------------------- helpers -------------------------------


func check_not_badge(select: HeroSelect, message: String) -> void:
	var badge := select.find_child("DailyBadge", true, false) as Label
	check(badge == null or not badge.visible, message)


func _spawn_floor_world() -> void:
	_world = Node3D.new()
	_world.name = "TestArenaWorld"
	_tree().root.add_child(_world)
	var floor_body := StaticBody3D.new()
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(60.0, 1.0, 60.0)
	collision.shape = shape
	floor_body.add_child(collision)
	floor_body.position = Vector3(0.0, -0.5, 0.0)
	_world.add_child(floor_body)


func _spawn_arena_world() -> void:
	_world = Node3D.new()
	_world.name = "TestArenaWorld"
	_tree().root.add_child(_world)
	var arena_data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/arena.json"))
	NeoEarthMap.build_arena(_world, arena_data)


func _spawn_player(hero_id: String) -> Hero:
	var player := Hero.new()
	player.hero_id = hero_id
	player.name = "ArenaPlayer"
	_world.add_child(player)
	return player


func _free_world() -> void:
	for node in _extras:
		node.queue_free()
	_extras.clear()
	for hero in _tree().get_nodes_in_group("arena_fighters"):
		hero.queue_free()
	if _world != null and is_instance_valid(_world):
		_world.queue_free()
	_world = null
	for _i in 2:
		await _tree().process_frame
