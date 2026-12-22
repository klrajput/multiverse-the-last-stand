class_name SurvivalMode
extends Node
## T05/T06 Survival: 5 waves from data/waves.json, upgrade draft between waves,
## fusion reveals, seeded Daily Rift, win/lose and in-place restart.

const WAVES_DATA_PATH: String = "res://data/waves.json"
const ENEMIES_DATA_PATH: String = "res://data/enemies.json"
const BOSS_DATA_PATH: String = "res://data/boss.json"
const BOSS_SCRIPT_PATH: String = "res://src/actors/void_beast.gd"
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
var _draft_ui: UpgradeDraft
var _collection_panel: CollectionPanel
var _upgrades: RunUpgrades
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()

var _started: bool = false
var _phase: String = "intermission"
var _wave_index: int = -1
var _timer: float = 0.0
var _wave_elapsed: float = 0.0
var _pending_spawns: Array[Dictionary] = []
var _enemies_alive: int = 0
var _max_alive: int = 30
var _daily: bool = false
var _run_seed: int = 0
var _fixed_seed: int = 0
var _reveal_active: bool = false
var _draft_wave_number: int = 0
var _boss_data: Dictionary = {}
var _boss: VoidBeast
var _boss_pending: bool = false
var _boss_after_draft: bool = false
var _run_time: float = 0.0
var _kills: int = 0
var _ultimates_used: int = 0
var _last_rewards: Dictionary = {}


func setup(hero: Hero, enemy_parent: Node3D, arena_data: Dictionary, waves_override: Dictionary = {}, run_options: Dictionary = {}) -> void:
	_hero = hero
	_enemy_parent = enemy_parent
	_arena_data = arena_data
	_waves_data = _load_json(WAVES_DATA_PATH, "waves")
	_enemies_data = _load_json(ENEMIES_DATA_PATH, "enemies")
	_boss_data = _load_json(BOSS_DATA_PATH, "boss")
	if not waves_override.is_empty():
		_waves_data = waves_override
	_max_alive = int(_enemies_data.get("max_alive", 30))
	_daily = bool(run_options.get("daily", false))
	_fixed_seed = int(run_options.get("seed", 0))
	if _daily:
		_run_seed = DailyRift.seed_for_today()
	elif _fixed_seed != 0:
		_run_seed = _fixed_seed
	else:
		_run_seed = 0

	_upgrades = RunUpgrades.new()
	_upgrades.setup()
	if _hero != null:
		_hero.set_run_upgrades(_upgrades)
		_hero.refresh_upgrade_stats()

	_overlay = ResultOverlay.new()
	_overlay.name = "ResultOverlay"
	add_child(_overlay)
	_overlay.restart_requested.connect(restart)
	_overlay.daily_requested.connect(restart_as_daily)

	_draft_ui = UpgradeDraft.new()
	_draft_ui.name = "UpgradeDraft"
	add_child(_draft_ui)
	_draft_ui.upgrade_picked.connect(_choose_upgrade)
	_draft_ui.continue_pressed.connect(_on_reveal_continue)

	_collection_panel = CollectionPanel.new()
	_collection_panel.name = "CollectionPanel"
	add_child(_collection_panel)
	_collection_panel.setup(_upgrades)

	EventBus.instance.enemy_spawned.connect(_on_enemy_spawned)
	EventBus.instance.combatant_died.connect(_on_combatant_died)
	EventBus.instance.ability_used.connect(_on_ability_used)
	_started = true
	_start_run_seed()
	_enter_intermission(float(_waves_data.get("first_wave_delay", 2.0)))


func accepts_input() -> bool:
	return _phase == "intermission" or _phase == "combat" or _phase == "boss"


func is_boss_phase() -> bool:
	return _phase == "boss"


func is_boss_pending() -> bool:
	return _boss_pending


func get_boss() -> VoidBeast:
	if _boss != null and is_instance_valid(_boss):
		return _boss
	return null


func is_drafting() -> bool:
	return _phase == "draft"


func is_reveal_active() -> bool:
	return _reveal_active


func is_daily() -> bool:
	return _daily


func get_run_seed() -> int:
	return _run_seed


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


func get_run_time() -> float:
	return _run_time


func get_kills() -> int:
	return _kills


func get_ultimates_used() -> int:
	return _ultimates_used


func get_last_rewards() -> Dictionary:
	return _last_rewards


func get_overlay() -> ResultOverlay:
	return _overlay


func get_draft_ui() -> UpgradeDraft:
	return _draft_ui


func get_collection_panel() -> CollectionPanel:
	return _collection_panel


func get_upgrades() -> RunUpgrades:
	return _upgrades


func get_draft_choices() -> Array[Dictionary]:
	if _draft_ui == null:
		return []
	return _draft_ui.get_choices()


func get_phase_text() -> String:
	var text: String = ""
	match _phase:
		"intermission":
			text = "NEXT WAVE IN %.1fs" % maxf(_timer, 0.0)
		"combat":
			text = "HOSTILES %d" % _enemies_alive
		"draft":
			text = "CHOOSE AN UPGRADE"
		"boss":
			var boss: VoidBeast = get_boss()
			if boss != null:
				if boss.is_enraged():
					text = "ENRAGED · PHASE %d / %d" % [boss.get_phase(), boss.get_phase_count()]
				else:
					text = "PHASE %d / %d · %s" % [boss.get_phase(), boss.get_phase_count(), boss.get_phase_name()]
			else:
				text = "THE VOID BEAST AWAKENS"
		"victory":
			text = "ALL WAVES CLEARED"
		"defeat":
			text = "YOU FELL"
	if _daily:
		var best: Dictionary = DailyRift.get_best(_run_seed)
		if bool(best.get("victory", false)):
			text += " · BEST WON"
		elif int(best.get("wave", 0)) > 0:
			text += " · BEST W%d" % int(best["wave"])
	return text


func handle_ui_command(command: InputCommand) -> void:
	if _phase == "draft" and _draft_ui != null:
		_draft_ui.handle_command(command)
		return
	if command.collection and _collection_panel != null and (_phase == "intermission" or _phase == "victory" or _phase == "defeat"):
		_collection_panel.toggle()


func choose_upgrade(id: String) -> bool:
	return _choose_upgrade(id)


func restart() -> void:
	if _daily:
		_run_seed = DailyRift.seed_for_today()
	elif _fixed_seed != 0:
		_run_seed = _fixed_seed
	else:
		_run_seed = 0
	_restart_common()


func restart_as_daily() -> void:
	_daily = true
	_run_seed = DailyRift.seed_for_today()
	_restart_common()


func _restart_common() -> void:
	_clear_enemies()
	_pending_spawns.clear()
	_enemies_alive = 0
	_wave_index = -1
	_wave_elapsed = 0.0
	_reveal_active = false
	_boss = null
	_boss_pending = false
	_boss_after_draft = false
	_run_time = 0.0
	_kills = 0
	_ultimates_used = 0
	_last_rewards = {}
	if _draft_ui != null:
		_draft_ui.hide_all()
	if _collection_panel != null:
		_collection_panel.hide_collection()
	if _overlay != null:
		_overlay.hide_result()
	_upgrades.reset()
	if _hero != null:
		_hero.set_run_upgrades(_upgrades)
		_hero.reset_for_new_run()
	_start_run_seed()
	EventBus.instance.game_restarted.emit()
	_enter_intermission(float(_waves_data.get("first_wave_delay", 2.0)))


func _start_run_seed() -> void:
	if _run_seed != 0:
		_rng.seed = _run_seed
		seed(_run_seed)
	else:
		_rng.randomize()


func _physics_process(delta: float) -> void:
	if not _started or _hero == null:
		return
	if _hero.is_dead():
		if _phase != "defeat" and _phase != "victory":
			_lose()
		return
	if _phase != "victory" and _phase != "defeat":
		_run_time += delta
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
		"boss":
			_timer -= delta
			if _boss_pending and _timer <= 0.0:
				_spawn_boss()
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
		_start_boss()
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
	enemy.hero_target = _hero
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
	_boss_after_draft = _wave_index >= waves.size() - 1
	_open_draft()


func _start_boss() -> void:
	_phase = "boss"
	_pending_spawns.clear()
	_boss = null
	_boss_pending = true
	_timer = float(_boss_data.get("intro_delay", 1.4))


func _spawn_boss() -> void:
	_boss_pending = false
	if _enemy_parent == null:
		return
	if not ResourceLoader.exists(BOSS_SCRIPT_PATH):
		push_error("survival: missing boss script " + BOSS_SCRIPT_PATH)
		return
	var blockers: Array[Dictionary] = []
	for obstacle: Dictionary in _arena_data.get("obstacles", []):
		if String(obstacle.get("kind", "building")) != "building":
			continue
		var obstacle_position: Array = obstacle["position"]
		var obstacle_size: Array = obstacle["size"]
		blockers.append({
			"center": Vector3(float(obstacle_position[0]), 0.0, float(obstacle_position[2])),
			"radius": maxf(float(obstacle_size[0]), float(obstacle_size[2])) * 0.5 * 1.4142 + 0.8,
		})
	var boss := VoidBeast.new()
	boss.name = "VoidBeast"
	boss.enemy_type = "void_beast"
	boss.target = _hero
	boss.hero_target = _hero
	var arena_size: Array = _arena_data.get("size", [40.0, 1.0, 40.0])
	boss.configure_arena(Vector3(float(arena_size[0]), float(arena_size[1]), float(arena_size[2])), blockers)
	boss.set_summon_callback(Callable(self, "_spawn_boss_add"))
	_enemy_parent.add_child(boss)
	var spawn: Array = _boss_data.get("spawn_position", [0.0, 0.05, -1.5])
	boss.global_position = Vector3(float(spawn[0]), float(spawn[1]), float(spawn[2]))
	_boss = boss


func _spawn_boss_add(type_name: String, position: Vector3) -> void:
	var script_path: String = String(ENEMY_SCRIPTS.get(type_name, ""))
	if script_path == "" or not ResourceLoader.exists(script_path) or _enemy_parent == null:
		return
	var script: GDScript = load(script_path) as GDScript
	var enemy: Enemy = script.new() as Enemy
	enemy.enemy_type = type_name
	enemy.target = _hero
	enemy.hero_target = _hero
	_enemy_parent.add_child(enemy)
	enemy.global_position = position


func _on_boss_defeated() -> void:
	if _phase == "victory" or _phase == "defeat":
		return
	_boss = null
	_boss_pending = false
	_kills += 1
	_clear_boss_adds()
	_win("Void Beast vanquished", true)


func _clear_boss_adds() -> void:
	_pending_spawns.clear()
	if is_inside_tree():
		for enemy in get_tree().get_nodes_in_group("enemies"):
			if enemy is VoidBeast:
				continue
			enemy.queue_free()
	_enemies_alive = 0


func _open_draft() -> void:
	_phase = "draft"
	_reveal_active = false
	_draft_wave_number = _wave_index + 1
	var choices: Array[Dictionary] = _upgrades.roll_draft(_rng, _upgrades.get_draft_count())
	if _draft_ui != null:
		_draft_ui.show_draft(choices, _draft_wave_number)
	EventBus.instance.draft_opened.emit()


func _choose_upgrade(id: String) -> bool:
	if _phase != "draft" or _reveal_active:
		return false
	if not _upgrades.apply(id):
		return false
	if _hero != null:
		_hero.refresh_upgrade_stats()
	var unlocked: Array[Dictionary] = _upgrades.check_fusions()
	if not unlocked.is_empty():
		_reveal_active = true
		if _draft_ui != null:
			_draft_ui.show_fusion_reveal(unlocked)
		EventBus.instance.fusion_unlocked.emit(String(unlocked[0]["id"]))
	else:
		_finish_draft()
	return true


func _on_reveal_continue() -> void:
	if _phase == "draft" and _reveal_active:
		_finish_draft()


func _finish_draft() -> void:
	_reveal_active = false
	if _draft_ui != null:
		_draft_ui.hide_all()
	EventBus.instance.draft_closed.emit()
	if _boss_after_draft:
		_boss_after_draft = false
		_start_boss()
	else:
		_enter_intermission(float(_waves_data.get("intermission", 3.0)))


func _win(subtitle: String = "", boss_defeated: bool = false) -> void:
	if _phase == "victory" or _phase == "defeat":
		return
	_phase = "victory"
	_record_daily(true)
	var rewards: Dictionary = _record_run_rewards(true, boss_defeated)
	EventBus.instance.game_finished.emit(true)
	var message: String = subtitle if subtitle != "" else "All %d waves cleared" % get_wave_total()
	_overlay.show_result(true, message, _run_stats(), _format_rewards(rewards))


func _lose() -> void:
	if _phase == "victory" or _phase == "defeat":
		return
	var boss_fight: bool = _phase == "boss"
	_phase = "defeat"
	_record_daily(false)
	var rewards: Dictionary = _record_run_rewards(false, false)
	EventBus.instance.game_finished.emit(false)
	_overlay.show_result(false, "The Void Beast claimed you" if boss_fight else "The horde overwhelmed you", _run_stats(), _format_rewards(rewards))


func _record_run_rewards(victory: bool, boss_defeated: bool) -> Dictionary:
	var summary: Dictionary = _build_run_summary(victory, boss_defeated)
	var rewards: Dictionary = Progression.instance.record_run(summary)
	_last_rewards = rewards
	return rewards


func _build_run_summary(victory: bool, boss_defeated: bool) -> Dictionary:
	return {
		"victory": victory,
		"hero": String(_hero.hero_id) if _hero != null else "volt",
		"wave_reached": get_wave_number(),
		"waves_cleared": get_wave_total() if victory else maxi(_wave_index, 0),
		"kills": _kills,
		"boss": boss_defeated,
		"upgrades": _upgrades.get_owned_ids().duplicate(),
		"upgrades_picked": _upgrades.get_owned_ids().size(),
		"fusions": _upgrades.get_fusion_ids().duplicate(),
		"ultimates": _ultimates_used,
		"time": _run_time,
		"daily": _daily,
		"seed": _run_seed,
	}


func _format_rewards(rewards: Dictionary) -> String:
	if rewards.is_empty():
		return ""
	var lines: Array[String] = []
	var xp_gain: int = int(rewards.get("xp", 0))
	var credit_gain: int = int(rewards.get("credits", 0))
	var level_after: int = int(rewards.get("player_level_after", 1))
	var level_before: int = int(rewards.get("player_level_before", level_after))
	var level_text: String = "PLAYER LEVEL %d" % level_after
	if level_after > level_before:
		level_text += "  ·  LEVEL UP!"
	lines.append("REWARDS  +%d XP  ·  +%d CREDITS  ·  %s" % [xp_gain, credit_gain, level_text])
	var hero_name: String = String(rewards.get("hero", "")).to_upper()
	var mastery_after: int = int(rewards.get("mastery_level_after", 1))
	var mastery_before: int = int(rewards.get("mastery_level_before", mastery_after))
	var mastery_text: String = "%s MASTERY LV %d · %s" % [hero_name, mastery_after, String(rewards.get("mastery_title_after", "ROOKIE"))]
	if mastery_after > mastery_before:
		mastery_text += "  ·  LEVEL UP!"
	else:
		mastery_text += "  ·  +%d XP" % int(rewards.get("mastery_xp", 0))
	lines.append(mastery_text)
	for mission: Dictionary in rewards.get("missions_completed", []):
		lines.append("DAILY MISSION DONE: %s  (+%d CREDITS, +%d XP)" % [String(mission.get("name", "")), int(mission.get("credits", 0)), int(mission.get("xp", 0))])
	if String(rewards.get("near_miss", "")) != "":
		lines.append("NEXT: %s" % String(rewards.get("near_miss", "")))
	return "\n".join(lines)


func _on_ability_used(hero: Node, slot: String) -> void:
	if slot == "ultimate" and hero != null and hero == _hero:
		_ultimates_used += 1


func _record_daily(victory: bool) -> void:
	if _daily:
		DailyRift.record(_run_seed, victory, get_wave_number())


func _on_enemy_spawned(_enemy: Node) -> void:
	_enemies_alive += 1


func _on_combatant_died(actor: Node) -> void:
	if actor is VoidBeast:
		_enemies_alive = maxi(0, _enemies_alive - 1)
		_on_boss_defeated()
		return
	if actor is Enemy:
		_kills += 1
		_enemies_alive = maxi(0, _enemies_alive - 1)


func _run_stats() -> String:
	var seconds: int = int(round(_run_time))
	var time_text: String = "%02d:%02d" % [seconds / 60, seconds % 60]
	var wave_text: String = "WAVE %d / %d" % [get_wave_number(), get_wave_total()]
	return "%s · TIME %s · UPGRADES %d · ENEMIES %d" % [wave_text, time_text, _upgrades.get_owned_ids().size(), _kills]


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
