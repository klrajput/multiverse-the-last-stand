class_name LanArenaClient
extends Node
## T13 LAN client side of the Arena: renders the host's authoritative match.
## The local hero predicts its own movement/actions from local input and is
## reconciled to host snapshots; other fighters are interpolated replicas.
## Damage, health, respawns, timer and results all come from the host.

signal menu_requested
signal match_finished_local(victory: bool)

const ARENA_MATCH_DATA_PATH: String = "res://data/arena_match.json"
const REPLICA_INTERPOLATION_RATE: float = 14.0
const REPLICA_YAW_RATE: float = 16.0
const HUD_REFRESH_INTERVAL: float = 0.1

var session: LanSession
var _local_hero: Hero
var _local_slot: int = 0
var _config: Dictionary = {}
var _match: Dictionary = {}
var _difficulty: String = "normal"
var _replicas_root: Node3D
var _replicas: Dictionary = {}
var _slots: Dictionary = {}
var _fighters: Dictionary = {}
var _targets: Dictionary = {}
var _spawn_points: Array[Vector3] = []
var _arena_hud: ArenaHud
var _overlay: ResultOverlay
var _time_left: float = 240.0
var _duration: float = 240.0
var _finished: bool = false
var _overlay_shown: bool = false
var _local_dead: bool = false
var _respawn_left: float = 0.0
var _kill_feed: Array[String] = []
var _input_sequence: int = 0
var _snapshot_count: int = 0
var _results_announced: bool = false
var _hud_refresh_left: float = 0.0


func setup(local_hero: Hero, local_slot: int, config: Dictionary, lan_session: LanSession) -> void:
	session = lan_session
	_local_hero = local_hero
	_local_slot = local_slot
	_config = config
	_match = _load_json(ARENA_MATCH_DATA_PATH, "arena_match")
	_difficulty = String(config.get("difficulty", "normal"))
	var configured_duration: float = float(config.get("duration", -1.0))
	_duration = configured_duration if configured_duration > 0.0 else float(_match.get("duration", 240.0))
	_time_left = _duration
	_spawn_points = []
	for point: Array in _match.get("spawn_points", []):
		var values: Array = point
		_spawn_points.append(Vector3(float(values[0]), float(values[1]), float(values[2])))
	if _spawn_points.is_empty():
		_spawn_points.append(Vector3(0.0, 0.06, 15.0))

	_replicas_root = Node3D.new()
	_replicas_root.name = "Replicas"
	add_child(_replicas_root)
	_arena_hud = ArenaHud.new()
	_arena_hud.name = "ArenaHud"
	add_child(_arena_hud)
	_overlay = ResultOverlay.new()
	_overlay.name = "ArenaOverlay"
	add_child(_overlay)
	_overlay.restart_requested.connect(_on_play_again)
	_overlay.menu_requested.connect(_on_menu)

	# Roster metadata + zeroed fighter table until the first snapshot arrives.
	_slots.clear()
	_fighters.clear()
	var roster_slots: Variant = config.get("slots", [])
	if roster_slots is Array:
		for entry: Variant in roster_slots:
			if not (entry is Dictionary):
				continue
			var slot: int = int((entry as Dictionary).get("slot", 0))
			var hero_id: String = String((entry as Dictionary).get("hero_id", "volt"))
			_slots[slot] = {
				"slot": slot,
				"hero_id": hero_id,
				"is_bot": bool((entry as Dictionary).get("is_bot", false)),
				"is_host": bool((entry as Dictionary).get("is_host", slot == 0)),
				"peer_id": int((entry as Dictionary).get("peer_id", 0)),
				"name": String((entry as Dictionary).get("name", "P%d" % (slot + 1))),
			}
			_fighters[slot] = {
				"slot": slot, "hero_id": hero_id,
				"is_bot": bool(_slots[slot]["is_bot"]), "is_host": bool(_slots[slot]["is_host"]),
				"name": String(_slots[slot]["name"]),
				"kills": 0, "deaths": 0, "alive": true, "respawn_left": 0.0,
				"pos": _spawn_for_slot(slot), "yaw": 0.0, "velocity": Vector3.ZERO,
				"hp": 1.0, "max_hp": 1.0, "invulnerable": false,
			}

	# Replicas for every slot except our own predicted hero.
	for slot: int in _slots.keys():
		if slot == _local_slot:
			continue
		_create_replica(slot, String(_slots[slot]["hero_id"]))
	_local_hero.add_to_group("arena_fighters")
	_local_hero.global_position = _spawn_for_slot(_local_slot)
	_local_hero.rotation.y = _spawn_yaw(_local_slot)
	_local_hero.camera_yaw = _spawn_yaw(_local_slot)
	_local_hero.visible = true
	_local_hero.set_replica_dead(false)
	_local_hero.set_physics_process(true)
	_apply_local_dead(false)
	_update_hud()


func _exit_tree() -> void:
	if _local_hero != null and is_instance_valid(_local_hero):
		_local_hero.remove_from_group("arena_fighters")
		_local_hero.visible = true
		_local_hero.collision_layer = CollisionLayers.COMBATANT
		_local_hero.collision_mask = CollisionLayers.WORLD
		_local_hero.set_physics_process(true)


func accepts_input() -> bool:
	return not _finished and not _local_dead


func is_finished() -> bool:
	return _finished


func get_local_slot() -> int:
	return _local_slot


func get_difficulty() -> String:
	return _difficulty


func get_difficulty_label() -> String:
	var difficulties: Dictionary = _match.get("difficulties", {})
	return String((difficulties.get(_difficulty, {}) as Dictionary).get("label", _difficulty.to_upper()))


func get_time_left() -> float:
	return _time_left


func get_duration() -> float:
	return _duration


func get_arena_hud() -> ArenaHud:
	return _arena_hud


func get_overlay() -> ResultOverlay:
	return _overlay


func get_local_hero() -> Hero:
	return _local_hero


func get_snapshot_count() -> int:
	return _snapshot_count


func is_local_dead() -> bool:
	return _local_dead


func get_local_spawn() -> Vector3:
	return _spawn_for_slot(_local_slot)


func get_local_spawn_yaw() -> float:
	return _spawn_yaw(_local_slot)


func get_last_snapshot() -> Dictionary:
	return {
		"time_left": _time_left,
		"duration": _duration,
		"finished": _finished,
		"fighters": _sorted_fighters(),
		"kill_feed": _kill_feed.duplicate(),
	}


func get_hero_for_slot(slot: int) -> Hero:
	if slot == _local_slot:
		return _local_hero
	var replica: Variant = _replicas.get(slot)
	if replica is Hero and is_instance_valid(replica):
		return replica as Hero
	return null


func get_current_standings() -> Array[Dictionary]:
	return LanProtocol.build_standings(_sorted_fighters(), _local_slot)


func get_current_rank() -> int:
	return LanProtocol.player_rank(get_current_standings())


func get_current_results() -> Dictionary:
	var snapshot: Dictionary = {
		"fighters": _sorted_fighters(),
		"duration": _duration,
	}
	return LanProtocol.build_results(snapshot, _local_slot, _duration)


# ------------------------------- input -------------------------------


func send_input(command: InputCommand, yaw: float) -> void:
	if session == null or _finished or _local_dead or not session.in_match:
		return
	_input_sequence += 1
	session.send_input(LanProtocol.command_to_dict(command, yaw, _input_sequence))


func request_restart() -> void:
	if session != null and is_instance_valid(session):
		session.request_restart()
	else:
		apply_restart()


# ------------------------------- host data in -------------------------------


func apply_snapshot(payload: Dictionary) -> void:
	if payload.is_empty():
		return
	_snapshot_count += 1
	_time_left = float(payload.get("time_left", _time_left))
	_duration = float(payload.get("duration", _duration))
	_finished = bool(payload.get("finished", _finished))
	_kill_feed = []
	var feed_raw: Variant = payload.get("kill_feed", [])
	if feed_raw is Array:
		for line: Variant in feed_raw:
			_kill_feed.append(String(line))
	var incoming: Array = payload.get("fighters", []) if payload.get("fighters", []) is Array else []
	for entry_raw: Variant in incoming:
		if not (entry_raw is Dictionary):
			continue
		var entry: Dictionary = entry_raw
		var slot: int = int(entry.get("slot", 0))
		_fighters[slot] = entry.duplicate()
		if _slots.has(slot):
			_slots[slot]["hero_id"] = String(entry.get("hero_id", _slots[slot]["hero_id"]))
			_slots[slot]["is_bot"] = bool(entry.get("is_bot", _slots[slot]["is_bot"]))
			_slots[slot]["is_host"] = bool(entry.get("is_host", _slots[slot]["is_host"]))
		if slot == _local_slot:
			_apply_local_entry(entry)
		else:
			_apply_replica_entry(slot, entry)
	_update_hud()
	if _finished:
		_show_results(payload)


func apply_event(event: Dictionary) -> void:
	if event.is_empty():
		return
	match String(event.get("kind", "")):
		"damage":
			var target_slot: int = int(event.get("target_slot", -1))
			var target: Hero = get_hero_for_slot(target_slot)
			if target == null:
				return
			var source_slot: int = int(event.get("source_slot", -1))
			var source: Hero = get_hero_for_slot(source_slot) if source_slot >= 0 else null
			var info: Dictionary = {
				"source": source,
				"position": target.global_position,
				"hitstop": float(event.get("hitstop", 0.0)),
				"is_kill": bool(event.get("is_kill", false)),
				"crit": bool(event.get("crit", false)),
				"attack": String(event.get("attack", "")),
			}
			EventBus.instance.damage_dealt.emit(target, float(event.get("amount", 0.0)), info)
		"ability":
			var slot: int = int(event.get("slot", -1))
			if slot == _local_slot:
				return
			var caster: Hero = get_hero_for_slot(slot)
			if caster != null:
				EventBus.instance.ability_used.emit(caster, String(event.get("ability_slot", "")))
		"action":
			var slot: int = int(event.get("slot", -1))
			if slot == _local_slot:
				return
			var actor: Hero = get_hero_for_slot(slot)
			if actor != null:
				EventBus.instance.hero_action.emit(actor, String(event.get("action", "")))
		"final":
			var snapshot: Variant = event.get("snapshot", {})
			if snapshot is Dictionary:
				apply_snapshot(snapshot as Dictionary)


func apply_restart() -> void:
	_finished = false
	_overlay_shown = false
	_results_announced = false
	if _overlay != null:
		_overlay.hide_result()
	_kill_feed.clear()
	_time_left = _duration
	_local_dead = false
	_respawn_left = 0.0
	_apply_local_dead(false)
	_local_hero.reset_for_new_run()
	_local_hero.visible = true
	_local_hero.collision_layer = CollisionLayers.COMBATANT
	_local_hero.collision_mask = CollisionLayers.WORLD
	_local_hero.set_physics_process(true)
	_local_hero.global_position = _spawn_for_slot(_local_slot)
	_local_hero.rotation.y = _spawn_yaw(_local_slot)
	_local_hero.camera_yaw = _spawn_yaw(_local_slot)
	for slot: int in _replicas.keys():
		var replica: Hero = _replicas[slot]
		replica.set_replica_dead(false)
		replica.visible = true
		replica.set_physics_process(false)
		replica.global_position = _spawn_for_slot(slot)
		replica.rotation.y = _spawn_yaw(slot)
		replica.camera_yaw = _spawn_yaw(slot)
		replica.velocity = Vector3.ZERO
		_targets[slot] = {"pos": _spawn_for_slot(slot), "yaw": _spawn_yaw(slot), "vel": Vector3.ZERO, "alive": true}
	for slot: int in _fighters.keys():
		_fighters[slot]["kills"] = 0
		_fighters[slot]["deaths"] = 0
		_fighters[slot]["alive"] = true
		_fighters[slot]["respawn_left"] = 0.0
		_fighters[slot]["hp"] = float(_fighters[slot].get("max_hp", 1.0))
	_update_hud()
	EventBus.instance.game_restarted.emit()


func _process(delta: float) -> void:
	if not _finished:
		_time_left = maxf(_time_left - delta, 0.0)
		if _local_dead:
			_respawn_left = maxf(_respawn_left - delta, 0.0)
	# Interpolate remote fighters toward the newest host snapshot.
	for slot: int in _replicas.keys():
		var replica: Hero = _replicas[slot]
		var target: Dictionary = _targets.get(slot, {})
		if target.is_empty() or not bool(target.get("alive", true)):
			continue
		var target_pos: Vector3 = target.get("pos", replica.global_position) as Vector3
		var separation: float = replica.global_position.distance_to(target_pos)
		if separation > 4.0:
			replica.global_position = target_pos
		else:
			replica.global_position = replica.global_position.lerp(target_pos, clampf(REPLICA_INTERPOLATION_RATE * delta, 0.0, 1.0))
		var target_yaw: float = float(target.get("yaw", replica.rotation.y))
		replica.rotation.y = lerp_angle(replica.rotation.y, target_yaw, clampf(REPLICA_YAW_RATE * delta, 0.0, 1.0))
		replica.camera_yaw = replica.rotation.y
		replica.velocity = target.get("vel", Vector3.ZERO) as Vector3
	_hud_refresh_left -= delta
	if _hud_refresh_left <= 0.0:
		_hud_refresh_left = HUD_REFRESH_INTERVAL
		_update_hud()


# ------------------------------- internals -------------------------------


func _apply_local_entry(entry: Dictionary) -> void:
	var alive: bool = bool(entry.get("alive", true))
	var host_pos: Vector3 = entry.get("pos", _local_hero.global_position) as Vector3
	var host_yaw: float = float(entry.get("yaw", _local_hero.rotation.y))
	_local_hero.set_network_hp(float(entry.get("hp", 0.0)), float(entry.get("max_hp", 1.0)))
	if not alive:
		if not _local_dead:
			_local_dead = true
			_local_hero.set_replica_dead(true)
			_local_hero.visible = false
			_local_hero.collision_layer = 0
			_local_hero.collision_mask = 0
			_local_hero.velocity = Vector3.ZERO
			_local_hero.apply_command(InputCommand.new())
			_local_hero.set_physics_process(false)
		_respawn_left = float(entry.get("respawn_left", _respawn_left))
		_local_hero.global_position = host_pos
		return
	_respawn_left = 0.0
	if _local_dead or _local_hero.is_dead():
		_local_dead = false
		_local_hero.reset_for_new_run()
		_local_hero.visible = true
		_local_hero.collision_layer = CollisionLayers.COMBATANT
		_local_hero.collision_mask = CollisionLayers.WORLD
		_local_hero.set_physics_process(true)
		_local_hero.global_position = host_pos
		_local_hero.rotation.y = host_yaw
		_local_hero.camera_yaw = host_yaw
		_local_hero.set_network_hp(float(entry.get("hp", 0.0)), float(entry.get("max_hp", 1.0)))
		return
	# Small prediction errors are ignored; medium ones blend; big ones snap.
	var reconciled: Dictionary = LanProtocol.reconcile_position(_local_hero.global_position, host_pos, LanProtocol.SNAPSHOT_INTERVAL)
	if bool(reconciled.get("snapped", false)):
		_local_hero.global_position = reconciled.get("position", host_pos) as Vector3
	else:
		var corrected: Vector3 = reconciled.get("position", _local_hero.global_position) as Vector3
		if corrected != _local_hero.global_position:
			_local_hero.global_position = corrected


func _apply_replica_entry(slot: int, entry: Dictionary) -> void:
	var replica: Hero = _replicas.get(slot) as Hero
	if replica == null:
		return
	var alive: bool = bool(entry.get("alive", true))
	var host_pos: Vector3 = entry.get("pos", replica.global_position) as Vector3
	var host_yaw: float = float(entry.get("yaw", replica.rotation.y))
	_targets[slot] = {"pos": host_pos, "yaw": host_yaw, "vel": entry.get("velocity", Vector3.ZERO), "alive": alive}
	if not alive:
		replica.visible = false
		replica.set_replica_dead(true)
		replica.global_position = host_pos
		replica.velocity = Vector3.ZERO
		return
	var was_dead: bool = replica.is_dead()
	replica.set_replica_dead(false)
	replica.visible = true
	replica.set_physics_process(false)
	if was_dead or replica.global_position.distance_to(host_pos) > 4.0:
		replica.global_position = host_pos
		replica.rotation.y = host_yaw


func _apply_local_dead(dead: bool) -> void:
	_local_dead = dead
	if dead:
		_local_hero.visible = false
		_local_hero.collision_layer = 0
		_local_hero.collision_mask = 0
		_local_hero.set_physics_process(false)
	else:
		_local_hero.set_replica_dead(false)
		_local_hero.visible = true
		_local_hero.collision_layer = CollisionLayers.COMBATANT
		_local_hero.collision_mask = CollisionLayers.WORLD


func _create_replica(slot: int, hero_id: String) -> void:
	var replica := Hero.new()
	replica.name = "Replica_%d" % slot
	replica.hero_id = hero_id
	replica.process_mode = Node.PROCESS_MODE_PAUSABLE
	_replicas_root.add_child(replica)
	replica.set_replica_mode(true)
	replica.add_to_group("arena_fighters")
	replica.global_position = _spawn_for_slot(slot)
	replica.rotation.y = _spawn_yaw(slot)
	replica.camera_yaw = _spawn_yaw(slot)
	replica.visible = true
	replica.set_replica_dead(false)
	_replicas[slot] = replica
	_targets[slot] = {"pos": _spawn_for_slot(slot), "yaw": _spawn_yaw(slot), "vel": Vector3.ZERO, "alive": true}


func _show_results(payload: Dictionary) -> void:
	if _overlay_shown:
		return
	_overlay_shown = true
	var results: Dictionary = LanProtocol.build_results(payload, _local_slot, _duration)
	var victory: bool = bool(results.get("victory", false))
	if _overlay != null:
		_overlay.show_result(victory, String(results.get("subtitle", "")), String(results.get("stats", "")), String(results.get("score_text", "")), "PLAY AGAIN", false, true)
	_local_hero.apply_command(InputCommand.new())
	_local_hero.set_physics_process(false)
	EventBus.instance.game_finished.emit(victory)
	if not _results_announced:
		_results_announced = true
		match_finished_local.emit(victory)


func _update_hud() -> void:
	if _arena_hud == null:
		return
	var standings: Array[Dictionary] = LanProtocol.build_standings(_sorted_fighters(), _local_slot)
	var local_entry: Dictionary = _fighters.get(_local_slot, {})
	_arena_hud.update_match(_time_left, _duration, standings, bool(local_entry.get("alive", true)), _respawn_left, _kill_feed)


func _sorted_fighters() -> Array[Dictionary]:
	var slots: Array = _fighters.keys()
	slots.sort()
	var result: Array[Dictionary] = []
	for slot: int in slots:
		result.append(_fighters[slot])
	return result


func _spawn_for_slot(slot: int) -> Vector3:
	return _spawn_points[slot % _spawn_points.size()]


func _spawn_yaw(slot: int) -> float:
	var spawn: Vector3 = _spawn_for_slot(slot)
	if Vector2(spawn.x, spawn.z).length() <= 0.5:
		return 0.0
	return atan2(spawn.x, spawn.z)


func _on_play_again() -> void:
	request_restart()


func _on_menu() -> void:
	menu_requested.emit()


func _load_json(path: String, label: String) -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if parsed is Dictionary:
		return parsed
	push_error("lan client: failed to parse %s data at %s" % [label, path])
	return {}
