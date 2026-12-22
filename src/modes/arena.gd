class_name ArenaMode
extends Node
## T12 Arena: 4-fighter free-for-all deathmatch (player + 3 bots), fixed match
## time, respawns, kill scoreboard and a results overlay. Bots drive their heroes
## through BotBrain -> InputCommand; every hit still goes through CombatSystem.

signal menu_requested
## T13 LAN: the host broadcasts snapshots/events through LanSession and can swap a
## disconnected client's fighter to a bot without restarting the match.
signal snapshot_ready(payload: Dictionary)
signal event_occurred(event: Dictionary)
signal restarted()

const MATCH_DATA_PATH: String = "res://data/arena_match.json"
const HEROES_DATA_PATH: String = "res://data/heroes.json"
const KILL_FEED_LIFETIME: float = 3.5
const KILL_FEED_LIMIT: int = 3
const HUD_REFRESH_INTERVAL: float = 0.1

var _player: Hero
var _config: Dictionary = {}
var _heroes: Dictionary = {}
var _options: Dictionary = {}
var _fighters: Array[Dictionary] = []
var _player_fighter: Dictionary = {}
var _fight_root: Node3D
var _arena_hud: ArenaHud
var _overlay: ResultOverlay
var _spawn_points: Array[Vector3] = []
var _elapsed: float = 0.0
var _duration: float = 240.0
var _respawn_delay: float = 2.5
var _respawn_invulnerable: float = 1.5
var _first_spawn_invulnerable: float = 1.0
var _difficulty: String = "normal"
var _finished: bool = false
var _auto_player: bool = false
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _kill_feed: Array[Dictionary] = []
var _seed_base: int = 0
var _networked: bool = false
var _remote_move: Dictionary = {}
var _remote_yaw: Dictionary = {}
var _remote_actions: Dictionary = {}
var _snapshot_left: float = 0.0
var _hud_refresh_left: float = 0.0


func setup(player_hero: Hero, options: Dictionary = {}) -> void:
	_player = player_hero
	_options = options
	_config = _load_json(MATCH_DATA_PATH, "arena_match")
	_heroes = _load_json(HEROES_DATA_PATH, "heroes")
	_duration = maxf(float(options.get("duration", _config.get("duration", 240.0))), 0.1)
	_difficulty = String(options.get("difficulty", "normal"))
	if not (_config.get("difficulties", {}) as Dictionary).has(_difficulty):
		_difficulty = "normal"
	_respawn_delay = float(options.get("respawn_delay", _config.get("respawn_delay", 2.5)))
	_respawn_invulnerable = float(options.get("respawn_invulnerable", _config.get("respawn_invulnerable", 1.5)))
	_first_spawn_invulnerable = float(options.get("first_spawn_invulnerable", _config.get("first_spawn_invulnerable", 1.0)))
	_auto_player = bool(options.get("auto_player", false))
	_networked = bool(options.get("networked", false))
	_seed_base = int(options.get("seed", 0))
	if _seed_base != 0:
		_rng.seed = _seed_base
	else:
		_rng.randomize()
	_spawn_points = []
	var points: Array = options.get("spawn_points", _config.get("spawn_points", []))
	for point: Array in points:
		var values: Array = point
		_spawn_points.append(Vector3(float(values[0]), float(values[1]), float(values[2])))
	if _spawn_points.is_empty():
		_spawn_points.append(Vector3(0.0, 0.06, 15.0))

	_fight_root = Node3D.new()
	_fight_root.name = "Fighters"
	add_child(_fight_root)
	_arena_hud = ArenaHud.new()
	_arena_hud.name = "ArenaHud"
	add_child(_arena_hud)
	_overlay = ResultOverlay.new()
	_overlay.name = "ArenaOverlay"
	add_child(_overlay)
	_overlay.restart_requested.connect(restart_match)
	_overlay.menu_requested.connect(_on_overlay_menu)

	_fighters.clear()
	_player_fighter = _make_player_fighter()
	_fighters.append(_player_fighter)
	# Slot 1..3: remote humans from the LAN lobby list, otherwise bots fill the slot.
	var remote_by_slot: Dictionary = {}
	var remote_entries: Variant = options.get("remote_fighters", [])
	if remote_entries is Array:
		for entry: Variant in remote_entries:
			if entry is Dictionary:
				remote_by_slot[int((entry as Dictionary).get("slot", -1))] = entry
	var bot_heroes: Array = _config.get("bot_heroes", ["volt", "titan", "phantom"])
	var bot_names: Array = _config.get("bot_names", ["BOT VOLT", "BOT TITAN", "BOT PHANTOM"])
	for slot in range(1, 4):
		if remote_by_slot.has(slot):
			var remote: Dictionary = remote_by_slot[slot]
			var remote_hero_id: String = String(remote.get("hero_id", "volt"))
			var remote_hero := Hero.new()
			remote_hero.hero_id = remote_hero_id
			remote_hero.name = "Remote_%d" % slot
			_fight_root.add_child(remote_hero)
			var remote_name: String = String(remote.get("name", "P%d" % (slot + 1)))
			var remote_display: String = "P%d · %s" % [slot + 1, LanProtocol.hero_name(remote_hero_id)]
			var remote_fighter: Dictionary = _make_fighter(remote_hero, remote_name, remote_display, false, slot, false, false, int(remote.get("peer_id", 0)), true)
			_fighters.append(remote_fighter)
		else:
			var bot_index: int = (slot - 1) % bot_heroes.size()
			var hero_id: String = String(bot_heroes[bot_index])
			var bot := Hero.new()
			bot.name = "Bot_" + hero_id.capitalize()
			bot.hero_id = hero_id
			_fight_root.add_child(bot)
			var display_name: String = String(bot_names[bot_index]) if bot_index < bot_names.size() else "BOT " + hero_id.to_upper()
			if _networked:
				display_name = "BOT P%d · %s" % [slot + 1, LanProtocol.hero_name(hero_id)]
			var fighter: Dictionary = _make_fighter(bot, display_name, display_name, false, slot, false, true, 0, false)
			_fighters.append(fighter)
	_place_all_at_spawns(_first_spawn_invulnerable)
	_elapsed = 0.0
	_finished = false
	_kill_feed.clear()
	if _overlay != null:
		_overlay.hide_result()
	EventBus.instance.damage_dealt.connect(_on_damage_dealt)
	EventBus.instance.combatant_died.connect(_on_combatant_died)
	if _networked:
		EventBus.instance.ability_used.connect(_on_ability_used)
		EventBus.instance.hero_action.connect(_on_hero_action)
	_update_hud(_duration)


func _exit_tree() -> void:
	if _player != null and is_instance_valid(_player):
		_player.remove_from_group("arena_fighters")
		_player.visible = true
		_player.collision_layer = CollisionLayers.COMBATANT
		_player.collision_mask = CollisionLayers.WORLD
		_player.set_physics_process(true)


func _make_player_fighter() -> Dictionary:
	var hero_name: String = String(_heroes.get(_player.hero_id, {}).get("name", _player.hero_id)).to_upper()
	return _make_fighter(_player, "YOU", "YOU · " + hero_name, true, 0, true, false, int(_options.get("host_peer_id", 1)), false)


func _make_fighter(hero: Hero, display_name: String, display_text: String, is_player: bool, slot: int, is_host: bool = false, is_bot: bool = true, peer_id: int = 0, is_remote: bool = false) -> Dictionary:
	hero.add_to_group("arena_fighters")
	var brain: BotBrain = null
	if is_bot or (is_player and _auto_player):
		brain = BotBrain.new()
		var brain_seed: int = 0
		if _seed_base != 0:
			brain_seed = _seed_base + 7919 * (slot + 1)
		brain.setup(hero, _config, _difficulty, brain_seed)
	return {
		"hero": hero,
		"name": display_name,
		"display": display_text,
		"is_player": is_player,
		"is_host": is_host,
		"is_bot": is_bot,
		"is_remote": is_remote,
		"peer_id": peer_id,
		"slot": slot,
		"hero_id": hero.hero_id,
		"color": hero.get_color(),
		"kills": 0,
		"deaths": 0,
		"alive": true,
		"respawn_left": 0.0,
		"brain": brain,
	}


func _place_all_at_spawns(invulnerable: float) -> void:
	for fighter: Dictionary in _fighters:
		var slot: int = int(fighter["slot"])
		var spawn_index: int = slot % _spawn_points.size()
		_place_fighter(fighter, _spawn_points[spawn_index], invulnerable, false)


func _place_fighter(fighter: Dictionary, spawn: Vector3, invulnerable: float, from_respawn: bool) -> void:
	var hero: Hero = fighter["hero"]
	hero.visible = true
	hero.collision_layer = CollisionLayers.COMBATANT
	hero.collision_mask = CollisionLayers.WORLD
	hero.set_physics_process(true)
	if from_respawn or hero.is_dead():
		hero.reset_for_new_run()
	hero.global_position = spawn
	var yaw: float = 0.0
	if Vector2(spawn.x, spawn.z).length() > 0.5:
		yaw = atan2(spawn.x, spawn.z)
	hero.rotation = Vector3(0.0, yaw, 0.0)
	hero.camera_yaw = yaw
	hero.velocity = Vector3.ZERO
	hero.apply_command(InputCommand.new())
	var brain: BotBrain = fighter.get("brain") as BotBrain
	if brain != null:
		brain.reset_for_respawn(hero)
		brain.camera_yaw = yaw
	var slot: int = int(fighter["slot"])
	if bool(fighter.get("is_remote", false)):
		_remote_actions.erase(slot)
		_remote_move[slot] = Vector2.ZERO
		_remote_yaw[slot] = yaw
	if invulnerable > 0.0:
		hero.start_invulnerability(invulnerable)
	fighter["alive"] = true
	fighter["respawn_left"] = 0.0
	_hud_refresh_left = 0.0


func _physics_process(delta: float) -> void:
	if _finished or _fighters.is_empty():
		return
	_elapsed += delta
	# Kill feed ageing.
	var feed_index: int = _kill_feed.size() - 1
	while feed_index >= 0:
		var entry: Dictionary = _kill_feed[feed_index]
		entry["age"] = float(entry["age"]) + delta
		if float(entry["age"]) > KILL_FEED_LIFETIME:
			_kill_feed.remove_at(feed_index)
		feed_index -= 1
	# Bots (and an optional auto-controlled player for simulations/tests) think.
	for fighter: Dictionary in _fighters:
		var hero: Hero = fighter["hero"]
		var brain: BotBrain = fighter.get("brain") as BotBrain
		if not bool(fighter["alive"]) or hero.is_dead():
			continue
		if brain != null:
			var opponents: Array[Hero] = []
			for other: Dictionary in _fighters:
				if other == fighter:
					continue
				if bool(other["alive"]) and not (other["hero"] as Hero).is_dead():
					opponents.append(other["hero"] as Hero)
			var command: InputCommand = brain.think(delta, opponents)
			hero.camera_yaw = brain.get_camera_yaw()
			hero.apply_command(command)
		elif bool(fighter.get("is_remote", false)):
			var slot: int = int(fighter["slot"])
			var remote_command := InputCommand.new()
			remote_command.move = _remote_move.get(slot, Vector2.ZERO) as Vector2
			var actions: InputCommand = _remote_actions.get(slot) as InputCommand
			if actions != null:
				remote_command.attack = actions.attack
				remote_command.ability_1 = actions.ability_1
				remote_command.ability_2 = actions.ability_2
				remote_command.ultimate = actions.ultimate
				remote_command.jump = actions.jump
				remote_command.dodge = actions.dodge
				_remote_actions[slot] = InputCommand.new()
			hero.camera_yaw = float(_remote_yaw.get(slot, hero.camera_yaw))
			hero.apply_command(remote_command)
	# Respawns.
	for fighter: Dictionary in _fighters:
		if bool(fighter["alive"]):
			continue
		fighter["respawn_left"] = maxf(float(fighter["respawn_left"]) - delta, 0.0)
		if float(fighter["respawn_left"]) <= 0.0:
			_respawn(fighter)
	if _elapsed >= _duration:
		finish_match()
		return
	_hud_refresh_left -= delta
	if _hud_refresh_left <= 0.0 or _elapsed >= _duration:
		_hud_refresh_left = HUD_REFRESH_INTERVAL
		_update_hud(maxf(_duration - _elapsed, 0.0))
	if _networked:
		_snapshot_left -= delta
		if _snapshot_left <= 0.0:
			_snapshot_left = LanProtocol.SNAPSHOT_INTERVAL
			_emit_snapshot()


func _respawn(fighter: Dictionary) -> void:
	var spawn: Vector3 = _pick_respawn_point()
	_place_fighter(fighter, spawn, _respawn_invulnerable, true)


func _pick_respawn_point() -> Vector3:
	var best: Vector3 = _spawn_points[0]
	var best_score: float = -1.0
	for point: Vector3 in _spawn_points:
		var nearest: float = 999.0
		for fighter: Dictionary in _fighters:
			if not bool(fighter["alive"]):
				continue
			var hero: Hero = fighter["hero"]
			nearest = minf(nearest, Vector2(hero.global_position.x - point.x, hero.global_position.z - point.z).length())
		var score: float = nearest + _rng.randf_range(0.0, 0.5)
		if score > best_score:
			best_score = score
			best = point
	return best


func _on_damage_dealt(target: Node, amount: float, info: Dictionary) -> void:
	if _finished:
		return
	var victim: Dictionary = _find_fighter(target)
	if victim.is_empty():
		return
	var source: Variant = info.get("source")
	var killer: Dictionary = {}
	if source is Node and is_instance_valid(source):
		killer = _find_fighter(source as Node)
	if _networked:
		event_occurred.emit({
			"kind": "damage",
			"target_slot": int(victim["slot"]),
			"source_slot": int(killer["slot"]) if not killer.is_empty() else -1,
			"amount": amount,
			"attack": String(info.get("attack", "")),
			"is_kill": bool(info.get("is_kill", false)),
			"crit": bool(info.get("crit", false)),
			"hitstop": float(info.get("hitstop", 0.0)),
		})
	if not bool(info.get("is_kill", false)):
		return
	victim["deaths"] = int(victim["deaths"]) + 1
	if not killer.is_empty() and killer != victim:
		killer["kills"] = int(killer["kills"]) + 1
		_add_kill_feed(killer, victim)


func _on_combatant_died(actor: Node) -> void:
	if _finished:
		return
	var fighter: Dictionary = _find_fighter(actor)
	if fighter.is_empty():
		return
	_mark_dead(fighter)


func _mark_dead(fighter: Dictionary) -> void:
	var hero: Hero = fighter["hero"]
	fighter["alive"] = false
	fighter["respawn_left"] = _respawn_delay
	_hud_refresh_left = 0.0
	_remote_actions.erase(int(fighter["slot"]))
	hero.visible = false
	hero.collision_layer = 0
	hero.collision_mask = 0
	hero.velocity = Vector3.ZERO
	hero.apply_command(InputCommand.new())


func _add_kill_feed(killer: Dictionary, victim: Dictionary) -> void:
	_kill_feed.append({"text": "%s KO'd %s" % [String(killer["name"]), String(victim["name"])], "age": 0.0})
	while _kill_feed.size() > KILL_FEED_LIMIT:
		_kill_feed.remove_at(0)


func _find_fighter(node: Variant) -> Dictionary:
	if node == null or not (node is Node):
		return {}
	for fighter: Dictionary in _fighters:
		if fighter["hero"] == node:
			return fighter
	return {}


func _update_hud(time_left: float) -> void:
	if _arena_hud == null:
		return
	var feed_lines: Array[String] = []
	for entry: Dictionary in _kill_feed:
		feed_lines.append(String(entry["text"]))
	var player_alive: bool = bool(_player_fighter.get("alive", false))
	_arena_hud.update_match(time_left, _duration, get_standings(), player_alive, float(_player_fighter.get("respawn_left", 0.0)), feed_lines)


# ------------------------------- LAN (T13) -------------------------------


func is_networked() -> bool:
	return _networked


func get_player_slot() -> int:
	return 0


func apply_remote_input(slot: int, payload: Dictionary) -> bool:
	var fighter: Dictionary = _find_fighter_by_slot(slot)
	if fighter.is_empty() or not bool(fighter.get("is_remote", false)):
		return false
	if not bool(fighter["alive"]):
		return false
	var move: Vector2 = Vector2(float(payload.get("mx", 0.0)), float(payload.get("my", 0.0))).limit_length(1.0)
	_remote_move[slot] = move
	_remote_yaw[slot] = float(payload.get("yaw", float(_remote_yaw.get(slot, 0.0))))
	var actions := InputCommand.new()
	actions.attack = bool(payload.get("attack", false))
	actions.ability_1 = bool(payload.get("ability_1", false))
	actions.ability_2 = bool(payload.get("ability_2", false))
	actions.ultimate = bool(payload.get("ultimate", false))
	actions.jump = bool(payload.get("jump", false))
	actions.dodge = bool(payload.get("dodge", false))
	_remote_actions[slot] = actions
	return true


func replace_remote_with_bot(slot: int) -> bool:
	var fighter: Dictionary = _find_fighter_by_slot(slot)
	if fighter.is_empty() or not bool(fighter.get("is_remote", false)):
		return false
	var hero: Hero = fighter["hero"]
	var brain := BotBrain.new()
	var brain_seed: int = 0
	if _seed_base != 0:
		brain_seed = _seed_base + 9973 * (slot + 1)
	brain.setup(hero, _config, _difficulty, brain_seed)
	brain.reset_for_respawn(hero)
	brain.camera_yaw = hero.camera_yaw
	fighter["brain"] = brain
	fighter["is_remote"] = false
	fighter["is_bot"] = true
	fighter["is_host"] = false
	fighter["peer_id"] = 0
	var bot_name: String = "BOT P%d · %s" % [slot + 1, LanProtocol.hero_name(String(fighter["hero_id"]))]
	fighter["name"] = bot_name
	fighter["display"] = bot_name
	_remote_move.erase(slot)
	_remote_yaw.erase(slot)
	_remote_actions.erase(slot)
	return true


func build_snapshot() -> Dictionary:
	var fighters: Array[Dictionary] = []
	for fighter: Dictionary in _fighters:
		var hero: Hero = fighter["hero"]
		var health: Health = hero.get_health()
		fighters.append({
			"slot": int(fighter["slot"]),
			"hero_id": String(fighter["hero_id"]),
			"peer_id": int(fighter.get("peer_id", 0)),
			"is_bot": bool(fighter.get("is_bot", false)),
			"is_remote": bool(fighter.get("is_remote", false)),
			"is_host": bool(fighter.get("is_host", false)),
			"name": String(fighter["name"]),
			"display": String(fighter["display"]),
			"kills": int(fighter["kills"]),
			"deaths": int(fighter["deaths"]),
			"alive": bool(fighter["alive"]),
			"respawn_left": float(fighter["respawn_left"]),
			"pos": hero.global_position,
			"yaw": hero.rotation.y,
			"velocity": hero.velocity,
			"hp": health.current_hp,
			"max_hp": health.max_hp,
			"invulnerable": hero.is_invulnerable(),
		})
	var feed: Array[String] = []
	for entry: Dictionary in _kill_feed:
		feed.append(String(entry["text"]))
	return {
		"time_left": get_time_left(),
		"duration": _duration,
		"finished": _finished,
		"fighters": fighters,
		"kill_feed": feed,
		"difficulty": _difficulty,
	}


func _emit_snapshot() -> void:
	snapshot_ready.emit(build_snapshot())


func _on_ability_used(hero: Node, slot: String) -> void:
	if not _networked:
		return
	var fighter: Dictionary = _find_fighter(hero)
	if fighter.is_empty() or bool(fighter["is_player"]):
		return
	event_occurred.emit({"kind": "ability", "slot": int(fighter["slot"]), "ability_slot": slot})


func _on_hero_action(hero: Node, action: String) -> void:
	if not _networked:
		return
	var fighter: Dictionary = _find_fighter(hero)
	if fighter.is_empty() or bool(fighter["is_player"]):
		return
	event_occurred.emit({"kind": "action", "slot": int(fighter["slot"]), "action": action})


func _find_fighter_by_slot(slot: int) -> Dictionary:
	for fighter: Dictionary in _fighters:
		if int(fighter["slot"]) == slot:
			return fighter
	return {}


# ------------------------------- public API -------------------------------


func accepts_input() -> bool:
	return not _finished


func is_finished() -> bool:
	return _finished


func get_difficulty() -> String:
	return _difficulty


func get_difficulty_label() -> String:
	var difficulties: Dictionary = _config.get("difficulties", {})
	return String((difficulties.get(_difficulty, {}) as Dictionary).get("label", _difficulty.to_upper()))


func get_time_left() -> float:
	return maxf(_duration - _elapsed, 0.0)


func get_elapsed() -> float:
	return _elapsed


func get_duration() -> float:
	return _duration


func get_fighter_count() -> int:
	return _fighters.size()


func get_fighter_heroes() -> Array[Hero]:
	var heroes: Array[Hero] = []
	for fighter: Dictionary in _fighters:
		heroes.append(fighter["hero"] as Hero)
	return heroes


func get_fighter_info(hero: Hero) -> Dictionary:
	var fighter: Dictionary = _find_fighter(hero)
	if fighter.is_empty():
		return {}
	return {
		"name": String(fighter["name"]),
		"display": String(fighter["display"]),
		"is_player": bool(fighter["is_player"]),
		"is_bot": bool(fighter.get("is_bot", false)),
		"is_remote": bool(fighter.get("is_remote", false)),
		"is_host": bool(fighter.get("is_host", false)),
		"peer_id": int(fighter.get("peer_id", 0)),
		"slot": int(fighter["slot"]),
		"hero_id": String(fighter["hero_id"]),
		"kills": int(fighter["kills"]),
		"deaths": int(fighter["deaths"]),
		"alive": bool(fighter["alive"]),
		"respawn_left": float(fighter["respawn_left"]),
	}


func get_bot_count() -> int:
	var count: int = 0
	for fighter: Dictionary in _fighters:
		if not bool(fighter["is_player"]):
			count += 1
	return count


func get_player_kills() -> int:
	return int(_player_fighter.get("kills", 0))


func get_player_deaths() -> int:
	return int(_player_fighter.get("deaths", 0))


func get_arena_hud() -> ArenaHud:
	return _arena_hud


func get_overlay() -> ResultOverlay:
	return _overlay


func get_fighter_brain(hero: Hero) -> BotBrain:
	var fighter: Dictionary = _find_fighter(hero)
	if fighter.is_empty():
		return null
	return fighter.get("brain") as BotBrain


func get_standings() -> Array[Dictionary]:
	var sorted: Array[Dictionary] = []
	for fighter: Dictionary in _fighters:
		sorted.append({
			"name": String(fighter["name"]),
			"display": String(fighter["display"]),
			"is_player": bool(fighter["is_player"]),
			"is_bot": bool(fighter.get("is_bot", false)),
			"is_host": bool(fighter.get("is_host", false)),
			"peer_id": int(fighter.get("peer_id", 0)),
			"slot": int(fighter["slot"]),
			"hero_id": String(fighter["hero_id"]),
			"color": fighter["color"],
			"kills": int(fighter["kills"]),
			"deaths": int(fighter["deaths"]),
			"alive": bool(fighter["alive"]),
		})
	sorted.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if int(a["kills"]) != int(b["kills"]):
			return int(a["kills"]) > int(b["kills"])
		if int(a["deaths"]) != int(b["deaths"]):
			return int(a["deaths"]) < int(b["deaths"])
		return int(a["slot"]) < int(b["slot"])
	)
	return sorted


func get_player_rank() -> int:
	var standings: Array[Dictionary] = get_standings()
	for i in standings.size():
		if bool(standings[i]["is_player"]):
			return i + 1
	return standings.size()


func finish_match() -> void:
	if _finished:
		return
	_finished = true
	for fighter: Dictionary in _fighters:
		var hero: Hero = fighter["hero"]
		hero.apply_command(InputCommand.new())
		hero.set_physics_process(false)
	_update_hud(0.0)
	var standings: Array[Dictionary] = get_standings()
	var rank: int = get_player_rank()
	var victory: bool = rank == 1
	var player_kills: int = get_player_kills()
	var player_deaths: int = get_player_deaths()
	var subtitle: String = "%s place  ·  %d KO  ·  %d deaths" % [_ordinal(rank), player_kills, player_deaths]
	if victory:
		subtitle = "1st place  ·  %d KO  ·  %d deaths" % [player_kills, player_deaths]
	var total_seconds: int = int(round(_duration))
	var stats: String = "TIME %02d:%02d  ·  KOs %d  ·  DEATHS %d  ·  RANK #%d / %d" % [total_seconds / 60, total_seconds % 60, player_kills, player_deaths, rank, standings.size()]
	var score_lines: Array[String] = []
	for i in standings.size():
		var entry: Dictionary = standings[i]
		score_lines.append("%d. %s  ·  %d KO  ·  %d D%s" % [i + 1, String(entry["display"]), int(entry["kills"]), int(entry["deaths"]), "   <-- YOU" if bool(entry["is_player"]) else ""])
	if _overlay != null:
		_overlay.show_result(victory, subtitle, stats, "\n".join(score_lines), "PLAY AGAIN", false, true)
	EventBus.instance.game_finished.emit(victory)
	if _networked:
		event_occurred.emit({"kind": "final", "snapshot": build_snapshot()})


func restart_match() -> void:
	if _overlay != null:
		_overlay.hide_result()
	_finished = false
	_elapsed = 0.0
	_kill_feed.clear()
	_remote_move.clear()
	_remote_yaw.clear()
	_remote_actions.clear()
	for fighter: Dictionary in _fighters:
		fighter["kills"] = 0
		fighter["deaths"] = 0
		fighter["alive"] = true
		fighter["respawn_left"] = 0.0
	_place_all_at_spawns(_first_spawn_invulnerable)
	_update_hud(_duration)
	EventBus.instance.game_restarted.emit()
	restarted.emit()
	if _networked:
		_emit_snapshot()


func _on_overlay_menu() -> void:
	menu_requested.emit()


func _ordinal(value: int) -> String:
	match value:
		1:
			return "1st"
		2:
			return "2nd"
		3:
			return "3rd"
		_:
			return "%dth" % value


func _load_json(path: String, label: String) -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if parsed is Dictionary:
		return parsed
	push_error("arena: failed to parse %s data at %s" % [label, path])
	return {}
