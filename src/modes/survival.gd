class_name SurvivalMode
extends Node
## T05 Survival: spawns 5 waves from data/waves.json, tracks enemies, wins when all
## waves are cleared and loses when the hero dies. Restart resets in place.

const WAVES_DATA_PATH: String = "res://data/waves.json"
const ENEMIES_DATA_PATH: String = "res://data/enemies.json"
const ENEMY_SCRIPTS: Dictionary = {
	"shard": "res://src/actors/shard.gd",
	"spitter": "res://src/actors/spitter.gd",
	"bulwark": "res://src/actors/bulwark.gd",
	"splitter": "res://src/actors/splitter.gd",
}

var _hero: Hero
var _enemy_parent: Node3D
var _arena_data: Dictionary = {}
var _waves_data: Dictionary = {}
var _enemies_data: Dictionary = {}
var _overlay: ResultOverlay
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()

var _started: bool = false
var _phase: String = "intermission"
var _wave_index: int = -1
var _timer: float = 0.0
var _wave_elapsed: float = 0.0
var _pending_spawns: Array[Dictionary] = []
var _enemies_alive: int = 0
var _max_alive: int = 30


func setup(hero: Hero, enemy_parent: Node3D, arena_data: Dictionary, waves_override: Dictionary = {}) -> void:
	_hero = hero
	_enemy_parent = enemy_parent
	_arena_data = arena_data
	_waves_data = _load_json(WAVES_DATA_PATH, "waves")
	_enemies_data = _load_json(ENEMIES_DATA_PATH, "enemies")
	if not waves_override.is_empty():
		_waves_data = waves_override
	_max_alive = int(_enemies_data.get("max_alive", 30))
	_rng.randomize()
	_overlay = ResultOverlay.new()
	_overlay.name = "ResultOverlay"
	add_child(_overlay)
	_overlay.restart_requested.connect(restart)
	EventBus.instance.enemy_spawned.connect(_on_enemy_spawned)
	EventBus.instance.combatant_died.connect(_on_combatant_died)
	_started = true
	_enter_intermission(float(_waves_data.get("first_wave_delay", 2.0)))


func accepts_input() -> bool:
	return _phase == "intermission" or _phase == "combat"


func get_phase() -> String:
	return _phase


func get_wave_index() -> int:
	return _wave_index


func get_wave_total() -> int:
	var waves: Array = _waves_data.get("waves", [])
	return maxi(waves.size(), 1)


func get_wave_number() -> int:
	return clampi(_wave_index + 1, 1, get_wave_total())


func get_enemies_alive() -> int:
	return _enemies_alive


func get_overlay() -> ResultOverlay:
	return _overlay


func get_phase_text() -> String:
	match _phase:
		"intermission":
			return "NEXT WAVE IN %.1fs" % maxf(_timer, 0.0)
		"combat":
			return "HOSTILES %d" % _enemies_alive
		"victory":
			return "ALL WAVES CLEARED"
		"defeat":
			return "YOU FELL"
	return ""


func restart() -> void:
	_clear_enemies()
	_pending_spawns.clear()
	_enemies_alive = 0
	_wave_index = -1
	_wave_elapsed = 0.0
	if _overlay != null:
		_overlay.hide_result()
	if _hero != null:
		_hero.reset_for_new_run()
	EventBus.instance.game_restarted.emit()
	_enter_intermission(float(_waves_data.get("first_wave_delay", 2.0)))


func _physics_process(delta: float) -> void:
	if not _started or _hero == null:
		return
	if _hero.is_dead():
		if _phase != "defeat" and _phase != "victory":
			_lose()
		return
	match _phase:
		"intermission":
			_timer -= delta
			if _timer <= 0.0:
				_start_next_wave()
		"combat":
			_wave_elapsed += delta
			_spawn_due()
			if _pending_spawns.is_empty() and _enemies_alive <= 0:
				_on_wave_cleared()
		_:
			pass


func _enter_intermission(duration: float) -> void:
	_phase = "intermission"
	_timer = duration
	_pending_spawns.clear()


func _start_next_wave() -> void:
	var waves: Array = _waves_data.get("waves", [])
	_wave_index += 1
	if _wave_index >= waves.size():
		_win()
		return
	var wave: Dictionary = waves[_wave_index]
	_build_spawn_queue(wave)
	_phase = "combat"
	_wave_elapsed = 0.0


func _build_spawn_queue(wave: Dictionary) -> void:
	_pending_spawns.clear()
	for group: Dictionary in wave.get("spawns", []):
		var type_name: String = String(group["type"])
		var count: int = int(group["count"])
		var delay: float = float(group.get("delay", 0.0))
		var interval: float = float(group.get("interval", 0.0))
		for i in count:
			_pending_spawns.append({"time": delay + float(i) * interval, "type": type_name})
	_pending_spawns.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a["time"]) < float(b["time"])
	)


func _spawn_due() -> void:
	while not _pending_spawns.is_empty() and float(_pending_spawns[0]["time"]) <= _wave_elapsed:
		if _enemies_alive >= _max_alive:
			break
		var entry: Dictionary = _pending_spawns.pop_front()
		_spawn_enemy(String(entry["type"]))


func _spawn_enemy(type_name: String) -> void:
	var script_path: String = String(ENEMY_SCRIPTS.get(type_name, ""))
	if script_path == "" or not ResourceLoader.exists(script_path):
		push_error("survival: unknown enemy type " + type_name)
		return
	if _enemy_parent == null:
		return
	var script: GDScript = load(script_path) as GDScript
	var enemy: Enemy = script.new() as Enemy
	enemy.enemy_type = type_name
	enemy.target = _hero
	_enemy_parent.add_child(enemy)
	enemy.global_position = _pick_spawn_position()


func _pick_spawn_position() -> Vector3:
	var size: Array = _arena_data.get("size", [40.0, 1.0, 40.0])
	var inset: float = float(_waves_data.get("spawn_ring_inset", 2.5))
	var half_x: float = float(size[0]) * 0.5 - inset
	var half_z: float = float(size[2]) * 0.5 - inset
	var min_distance: float = float(_waves_data.get("min_spawn_distance_from_hero", 9.0))
	var hero_position: Vector3 = _hero.global_position if _hero != null else Vector3.ZERO
	var candidate := Vector3.ZERO
	for _attempt in 16:
		candidate = _perimeter_point(half_x, half_z)
		var offset := Vector2(candidate.x - hero_position.x, candidate.z - hero_position.z)
		if offset.length() >= min_distance:
			return candidate
	return candidate


func _perimeter_point(half_x: float, half_z: float) -> Vector3:
	var side: int = _rng.randi_range(0, 3)
	var x: float = 0.0
	var z: float = 0.0
	match side:
		0:
			x = _rng.randf_range(-half_x, half_x)
			z = -half_z
		1:
			x = half_x
			z = _rng.randf_range(-half_z, half_z)
		2:
			x = _rng.randf_range(-half_x, half_x)
			z = half_z
		_:
			x = -half_x
			z = _rng.randf_range(-half_z, half_z)
	return Vector3(x, 0.05, z)


func _on_wave_cleared() -> void:
	var waves: Array = _waves_data.get("waves", [])
	if _wave_index >= waves.size() - 1:
		_win()
	else:
		_enter_intermission(float(_waves_data.get("intermission", 3.0)))


func _win() -> void:
	if _phase == "victory" or _phase == "defeat":
		return
	_phase = "victory"
	EventBus.instance.game_finished.emit(true)
	_overlay.show_result(true, "All %d waves cleared" % get_wave_total())


func _lose() -> void:
	if _phase == "victory" or _phase == "defeat":
		return
	_phase = "defeat"
	EventBus.instance.game_finished.emit(false)
	_overlay.show_result(false, "The horde overwhelmed you")


func _on_enemy_spawned(_enemy: Node) -> void:
	_enemies_alive += 1


func _on_combatant_died(actor: Node) -> void:
	if actor is Enemy:
		_enemies_alive = maxi(0, _enemies_alive - 1)


func _clear_enemies() -> void:
	if is_inside_tree():
		for enemy in get_tree().get_nodes_in_group("enemies"):
			enemy.queue_free()
	if _enemy_parent != null:
		for child in _enemy_parent.get_children():
			child.queue_free()


func _load_json(path: String, label: String) -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if parsed is Dictionary:
		return parsed
	push_error("survival: failed to parse %s data at %s" % [label, path])
	return {}
