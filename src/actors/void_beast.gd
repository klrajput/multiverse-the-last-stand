class_name VoidBeast
extends Enemy
## T09 final boss: four phases from data/boss.json (ground strikes -> summons ->
## energy zones -> enraged at 25% HP). Every attack is scheduled as a visible
## warning shape first and only damages the hero on resolve; hazards are cleared
## when the boss dies, the hero dies, or a restart happens. Ignores decoys and
## immune to stun/knockback so phases always play out.

const BOSS_DATA_PATH: String = "res://data/boss.json"
const DARK_ARMOR: Color = Color(0.141176, 0.0705882, 0.278431, 1.0)
const PAPER: Color = Color(0.968627, 0.956863, 1.0, 1.0)

var arena_size: Vector3 = Vector3(40.0, 1.0, 40.0)
var blockers: Array[Dictionary] = []

var _phase: int = 1
var _cycle_index: int = 0
var _attack_timer: float = 0.0
var _last_attack: String = ""
var _hazards: Array[Dictionary] = []
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _summon_callback: Callable
var _age: float = 0.0
var _phase_flash: float = 0.0
var _accent_meshes: Array[MeshInstance3D] = []
var _eyes: Array[MeshInstance3D] = []
var _core: MeshInstance3D
var _ring: MeshInstance3D
var _runes_root: Node3D


func set_summon_callback(callback: Callable) -> void:
	_summon_callback = callback


func configure_arena(size: Vector3, obstacle_blockers: Array[Dictionary]) -> void:
	arena_size = size
	blockers = obstacle_blockers


func _ready() -> void:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(BOSS_DATA_PATH))
	if not (parsed is Dictionary):
		push_error("void_beast: failed to parse " + BOSS_DATA_PATH)
		return
	config = parsed
	var enemies_parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(ENEMIES_DATA_PATH))
	if enemies_parsed is Dictionary:
		_global_config = enemies_parsed
	var feel_parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(FEEL_DATA_PATH))
	if feel_parsed is Dictionary:
		_feel = feel_parsed
	_global_config["turn_speed"] = float(config.get("turn_speed", 3.5))
	_global_config["death_linger"] = 0.35
	_configure()
	if target == null:
		target = hero_target
	collision_layer = CollisionLayers.COMBATANT
	collision_mask = CollisionLayers.WORLD
	_build_body()
	_health = Health.new()
	_health.name = "Health"
	add_child(_health)
	_health.setup(float(config["hp"]))
	_health.changed.connect(_on_health_changed)
	_health.died.connect(_on_died)
	add_to_group("enemies")
	add_to_group("boss")
	var boss_seed: int = int(config.get("seed", 0))
	if boss_seed != 0:
		_rng.seed = boss_seed
	else:
		_rng.randomize()
	_attack_timer = float(config.get("first_attack_delay", 1.3))
	_apply_phase_visuals()
	EventBus.instance.enemy_spawned.emit(self)
	EventBus.instance.boss_spawned.emit(self)


func _physics_process(delta: float) -> void:
	if config.is_empty():
		return
	if _dead:
		_death_left -= delta
		if _death_left <= 0.0:
			queue_free()
		return
	if not _target_alive():
		_clear_hazards()
		return
	_update_target()
	_tick_hazards(delta)
	_attack_timer -= delta
	if _attack_timer <= 0.0:
		_start_attack(_next_attack())
	_move_body(delta)
	_face_target(delta)


func _process(delta: float) -> void:
	_age += delta
	_phase_flash = maxf(0.0, _phase_flash - delta)
	if _visual != null:
		_visual.position.y = 0.06 + 0.09 * sin(_age * 1.7)
		_visual.scale = Vector3.ONE * (1.0 + 0.12 * _phase_flash + 0.02 * sin(_age * 3.1))
	if _ring != null:
		_ring.rotation.y = _age * 0.65
	if _runes_root != null:
		_runes_root.rotation.y = -_age * 0.45
	if _core != null:
		_core.scale = Vector3.ONE * (1.0 + 0.14 * sin(_age * 4.2))
	for eye in _eyes:
		if is_instance_valid(eye):
			eye.scale = Vector3.ONE * (1.0 + 0.12 * sin(_age * 5.0))
	super._process(delta)


func _update_target() -> void:
	var hero: Hero = _hero_target_node()
	if hero != null:
		target = hero


func _find_decoy() -> Node3D:
	return null


func apply_knockback(_impulse: Vector3) -> void:
	pass


func apply_stun(_duration: float) -> void:
	pass


func get_boss_name() -> String:
	return String(config.get("name", "VOID BEAST"))


func get_phase() -> int:
	return _phase


func get_phase_count() -> int:
	var colors: Array = config.get("phase_colors", [])
	return maxi(colors.size(), 1)


func get_phase_name() -> String:
	var names: Array = config.get("phase_names", [])
	var index: int = clampi(_phase - 1, 0, maxi(names.size() - 1, 0))
	if names.is_empty():
		return ""
	return String(names[index])


func get_phase_color() -> Color:
	var colors: Array = config.get("phase_colors", [])
	if colors.is_empty():
		return Color("#FFB000")
	return Color.from_string(String(colors[clampi(_phase - 1, 0, colors.size() - 1)]), Color("#FFB000"))


func get_phase_thresholds() -> Array:
	var thresholds: Array = config.get("phase_thresholds", [1.0, 0.75, 0.5, 0.25])
	return thresholds


func is_enraged() -> bool:
	return _phase >= get_phase_count()


func get_last_attack() -> String:
	return _last_attack


func get_hazard_count() -> int:
	return _hazards.size()


func get_active_warning_count() -> int:
	var count: int = 0
	for hazard: Dictionary in _hazards:
		var kind: String = String(hazard["kind"])
		if kind == "strike" or kind == "summon":
			count += 1
		elif kind == "zone" and float(hazard["warning_left"]) > 0.0:
			count += 1
	return count


func has_hazard_kind(kind: String) -> bool:
	for hazard: Dictionary in _hazards:
		if String(hazard["kind"]) == kind:
			return true
	return false


func force_attack(attack_name: String) -> void:
	_attack_timer = 0.0
	_start_attack(attack_name)


func _warning_scale() -> float:
	if is_enraged():
		var enrage: Dictionary = config.get("enrage", {})
		return float(enrage.get("warning_scale", 1.0))
	return 1.0


func _next_attack() -> String:
	var cycles: Dictionary = config.get("cycles", {})
	var cycle: Array = cycles.get(str(_phase), cycles.get("1", ["ground_strikes"]))
	if cycle.is_empty():
		return "ground_strikes"
	if _cycle_index >= cycle.size():
		_cycle_index = 0
	var attack_name: String = String(cycle[_cycle_index])
	_cycle_index = (_cycle_index + 1) % cycle.size()
	return attack_name


func _start_attack(attack_name: String) -> void:
	var attacks: Dictionary = config.get("attacks", {})
	if not attacks.has(attack_name):
		_attack_timer = 1.0
		return
	var attack_config: Dictionary = attacks[attack_name]
	_last_attack = attack_name
	match attack_name:
		"ground_strikes":
			_cast_ground_strikes(attack_config)
		"summon":
			_cast_summon(attack_config)
		"energy_zones":
			_cast_energy_zones(attack_config)
	var recovery: float = float(attack_config.get("recovery", 2.2))
	if is_enraged():
		recovery = float(attack_config.get("enraged_recovery", recovery))
	_attack_timer = recovery


func _cast_ground_strikes(attack_config: Dictionary) -> void:
	var hero: Hero = _hero_target_node()
	if hero == null:
		return
	var warning: float = float(attack_config["warning_time"]) * _warning_scale()
	var count: int = int(attack_config["count_enraged"]) if is_enraged() else int(attack_config["count"])
	var radius: float = float(attack_config["radius"])
	var spread: float = float(attack_config["spread"])
	var interval: float = float(attack_config["interval"])
	var hero_position: Vector3 = _safe_point(hero.global_position)
	for i in count:
		var center: Vector3 = hero_position
		if i > 0:
			var angle: float = TAU * float(i - 1) / float(maxi(count - 1, 1)) + _rng.randf_range(-0.3, 0.3)
			center = _safe_point(hero_position + Vector3(cos(angle), 0.0, sin(angle)) * spread)
		var delay: float = warning + float(i) * interval
		var shape: WarningShape = _make_warning(center, radius, delay, _warning_color)
		_hazards.append({
			"kind": "strike",
			"shape": shape,
			"center": center,
			"radius": radius,
			"time_left": delay,
			"damage": float(attack_config["damage"]),
			"knockback": float(attack_config.get("knockback", 0.0)),
			"knockback_up": float(attack_config.get("knockback_up", 0.0)),
			"stun": float(attack_config.get("stun", 0.0)),
			"hitstop": float(attack_config.get("hitstop", _global_config.get("default_hitstop", 0.035))),
		})


func _cast_summon(attack_config: Dictionary) -> void:
	var count: int = int(attack_config["count_enraged"]) if is_enraged() else int(attack_config["count"])
	var max_adds: int = int(attack_config.get("max_adds", 6))
	var room: int = maxi(0, max_adds - _adds_alive())
	var to_spawn: int = mini(count, room)
	if to_spawn <= 0:
		return
	var types: Array = attack_config.get("types", ["shard"])
	var spread: float = float(attack_config["spread"])
	var radius: float = float(attack_config["radius"])
	var warning: float = float(attack_config["warning_time"]) * _warning_scale()
	for i in to_spawn:
		var angle: float = TAU * float(i) / float(maxi(to_spawn, 1)) + _rng.randf_range(-0.35, 0.35)
		var center: Vector3 = _safe_point(global_position + Vector3(cos(angle), 0.0, sin(angle)) * spread)
		var type_name: String = String(types[i % types.size()])
		var shape: WarningShape = _make_warning(center, radius, warning, _warning_color)
		_hazards.append({
			"kind": "summon",
			"shape": shape,
			"center": center,
			"radius": radius,
			"time_left": warning,
			"type": type_name,
		})


func _cast_energy_zones(attack_config: Dictionary) -> void:
	var hero: Hero = _hero_target_node()
	if hero == null:
		return
	var warning: float = float(attack_config["warning_time"]) * _warning_scale()
	var active: float = float(attack_config["duration"])
	var count: int = int(attack_config["count_enraged"]) if is_enraged() else int(attack_config["count"])
	var radius: float = float(attack_config["radius"])
	var spread: float = float(attack_config["spread"])
	var hero_position: Vector3 = _safe_point(hero.global_position)
	for i in count:
		var center: Vector3 = hero_position
		if i > 0:
			var angle: float = TAU * float(i - 1) / float(maxi(count - 1, 1)) + _rng.randf_range(-0.3, 0.3)
			center = _safe_point(hero_position + Vector3(cos(angle), 0.0, sin(angle)) * spread)
		var shape: WarningShape = _make_warning(center, radius, warning + active + 0.15, _warning_color)
		_hazards.append({
			"kind": "zone",
			"shape": shape,
			"center": center,
			"radius": radius,
			"warning_left": warning,
			"active_left": active,
			"tick_timer": 0.0,
			"tick_interval": float(attack_config["tick_interval"]),
			"damage": float(attack_config["damage"]),
			"hitstop": float(attack_config.get("hitstop", 0.0)),
		})


func _tick_hazards(delta: float) -> void:
	var index: int = _hazards.size() - 1
	while index >= 0:
		var hazard: Dictionary = _hazards[index]
		var remove: bool = false
		var kind: String = String(hazard["kind"])
		if kind == "strike":
			hazard["time_left"] = float(hazard["time_left"]) - delta
			if float(hazard["time_left"]) <= 0.0:
				_resolve_strike(hazard)
				remove = true
		elif kind == "summon":
			hazard["time_left"] = float(hazard["time_left"]) - delta
			if float(hazard["time_left"]) <= 0.0:
				_resolve_summon(hazard)
				remove = true
		elif kind == "zone":
			if float(hazard["warning_left"]) > 0.0:
				hazard["warning_left"] = float(hazard["warning_left"]) - delta
				if float(hazard["warning_left"]) <= 0.0:
					var zone_shape: WarningShape = hazard["shape"]
					if is_instance_valid(zone_shape):
						zone_shape.set_active_look(true)
					hazard["tick_timer"] = 0.0
			else:
				hazard["active_left"] = float(hazard["active_left"]) - delta
				hazard["tick_timer"] = float(hazard["tick_timer"]) - delta
				if float(hazard["tick_timer"]) <= 0.0:
					hazard["tick_timer"] = float(hazard["tick_interval"])
					var hero: Hero = _hero_target_node()
					if hero != null and _within_radius(hero.global_position, hazard["center"], float(hazard["radius"])):
						CombatSystem.apply_damage(hero, float(hazard["damage"]), self, {
							"knockback": 0.0,
							"knockback_up": 0.0,
							"stun": 0.0,
							"hitstop": float(hazard["hitstop"]),
							"attack": "boss_zone",
						})
				if float(hazard["active_left"]) <= 0.0:
					remove = true
		elif kind == "flash":
			hazard["time_left"] = float(hazard["time_left"]) - delta
			if float(hazard["time_left"]) <= 0.0:
				remove = true
		if remove:
			var shape: WarningShape = hazard["shape"]
			if is_instance_valid(shape):
				shape.queue_free()
			_hazards.remove_at(index)
		index -= 1


func _resolve_strike(hazard: Dictionary) -> void:
	var hero: Hero = _hero_target_node()
	var center: Vector3 = hazard["center"]
	var radius: float = float(hazard["radius"])
	if hero != null and _within_radius(hero.global_position, center, radius):
		CombatSystem.apply_damage(hero, float(hazard["damage"]), self, {
			"knockback": float(hazard["knockback"]),
			"knockback_up": float(hazard["knockback_up"]),
			"stun": float(hazard["stun"]),
			"hitstop": float(hazard["hitstop"]),
			"attack": "boss_strike",
		})
	_spawn_flash(center, radius, 0.24)


func _resolve_summon(hazard: Dictionary) -> void:
	var attacks: Dictionary = config.get("attacks", {})
	var summon_config: Dictionary = attacks.get("summon", {})
	var max_adds: int = int(summon_config.get("max_adds", 6))
	if _adds_alive() < max_adds and _summon_callback.is_valid():
		_summon_callback.call(String(hazard["type"]), (hazard["center"] as Vector3) + Vector3(0.0, 0.05, 0.0))
	_spawn_flash(hazard["center"], float(hazard["radius"]), 0.24)


func _spawn_flash(center: Vector3, radius: float, duration: float) -> void:
	var shape: WarningShape = _make_warning(center, radius, duration, _warning_color)
	_hazards.append({"kind": "flash", "shape": shape, "time_left": duration})


func _make_warning(center: Vector3, radius: float, duration: float, color: Color) -> WarningShape:
	var shape := WarningShape.new()
	shape.name = "BossWarning"
	shape.top_level = true
	add_child(shape)
	shape.global_position = Vector3(center.x, 0.0, center.z)
	shape.show_circle(radius, duration, color)
	return shape


func _clear_hazards() -> void:
	for hazard: Dictionary in _hazards:
		var shape: WarningShape = hazard["shape"]
		if is_instance_valid(shape):
			shape.queue_free()
	_hazards.clear()


func _within_radius(point: Vector3, center: Vector3, radius: float) -> bool:
	var offset := Vector2(point.x - center.x, point.z - center.z)
	return offset.length() <= radius


func _adds_alive() -> int:
	var count: int = 0
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if enemy != self and is_instance_valid(enemy):
			count += 1
	return count


func _hero_target_node() -> Hero:
	if hero_target != null and is_instance_valid(hero_target) and not hero_target.is_dead():
		return hero_target
	if target is Hero and is_instance_valid(target) and not (target as Hero).is_dead():
		return target as Hero
	return null


func _safe_point(point: Vector3) -> Vector3:
	var result: Vector3 = _clamp_to_arena(point)
	for blocker: Dictionary in blockers:
		var center: Vector3 = blocker["center"]
		var radius: float = float(blocker["radius"])
		var offset := Vector2(result.x - center.x, result.z - center.z)
		if offset.length() < radius:
			if offset.length() < 0.001:
				offset = Vector2(1.0, 0.0)
			var pushed: Vector2 = offset.normalized() * radius
			result.x = center.x + pushed.x
			result.z = center.z + pushed.y
	return _clamp_to_arena(result)


func _clamp_to_arena(point: Vector3) -> Vector3:
	var inset: float = float(config.get("arena_inset", 3.0))
	var half_x: float = maxf(arena_size.x * 0.5 - inset, 1.0)
	var half_z: float = maxf(arena_size.z * 0.5 - inset, 1.0)
	return Vector3(clampf(point.x, -half_x, half_x), 0.0, clampf(point.z, -half_z, half_z))


func _move_body(delta: float) -> void:
	var hero: Hero = _hero_target_node()
	if hero == null:
		return
	var to_hero := Vector3(hero.global_position.x - global_position.x, 0.0, hero.global_position.z - global_position.z)
	var distance: float = to_hero.length()
	var direction := Vector3.ZERO
	var keep: float = float(config.get("keep_distance", 8.0))
	var retreat: float = float(config.get("retreat_distance", 4.6))
	if distance > keep:
		direction = to_hero.normalized()
	elif distance < retreat:
		direction = -to_hero.normalized() * 0.7
	else:
		var side := Vector3(-to_hero.z, 0.0, to_hero.x).normalized()
		direction = side * sin(_age * 0.45) * float(config.get("strafe_factor", 0.38))
	var speed: float = float(config["move_speed"])
	if is_enraged():
		var enrage: Dictionary = config.get("enrage", {})
		speed *= float(enrage.get("speed_scale", 1.25))
	var desired: Vector3 = direction * speed
	var rate: float = float(config.get("acceleration", 10.0))
	velocity.x = move_toward(velocity.x, desired.x, rate * delta)
	velocity.z = move_toward(velocity.z, desired.z, rate * delta)
	if not is_on_floor():
		velocity.y -= float(_global_config.get("gravity", 24.0)) * delta
	move_and_slide()


func _on_health_changed(current: float, maximum: float) -> void:
	super._on_health_changed(current, maximum)
	_update_phase()


func _update_phase() -> void:
	if _health == null or _dead:
		return
	var ratio: float = _health.current_hp / maxf(_health.max_hp, 1.0)
	var thresholds: Array = config.get("phase_thresholds", [1.0, 0.75, 0.5, 0.25])
	var target_phase: int = 1
	for i in range(1, thresholds.size()):
		if ratio <= float(thresholds[i]):
			target_phase = i + 1
	if target_phase <= _phase:
		return
	_phase = target_phase
	_cycle_index = 0
	_phase_flash = 0.7
	_attack_timer = minf(_attack_timer, float(config.get("phase_transition_delay", 0.9)))
	_apply_phase_visuals()
	EventBus.instance.boss_phase_changed.emit(_phase)


func _apply_phase_visuals() -> void:
	_warning_color = get_phase_color()
	_phase_flash = maxf(_phase_flash, 0.5)
	var energy: float = 1.3 + 0.35 * float(_phase - 1)
	var accent_material: ShaderMaterial = ToonFactory.toon_material(_warning_color, _warning_color, energy, 1.0, Color.WHITE)
	for mesh in _accent_meshes:
		if is_instance_valid(mesh):
			mesh.material_override = accent_material
	if _body_material != null:
		_body_material.set_shader_parameter("emission_color", _warning_color)


func _on_died() -> void:
	if _dead:
		return
	_clear_hazards()
	remove_from_group("boss")
	EventBus.instance.boss_defeated.emit()
	super._on_died()


func _build_extras(visual: Node3D) -> void:
	# Skull head with horns and three glowing eyes, pushed forward of the body.
	_sphere(visual, 0.62, Vector3(0.0, 2.75, -0.95), DARK_ARMOR, 0.035, Vector3(1.05, 0.95, 0.95), "Head")
	_horn(visual, Vector3(-0.62, 3.4, -0.9), 0.45, "HornL")
	_horn(visual, Vector3(0.62, 3.4, -0.9), -0.45, "HornR")
	_eyes.append(_accent_sphere(visual, 0.15, Vector3(-0.3, 2.8, -1.5), "EyeL"))
	_eyes.append(_accent_sphere(visual, 0.15, Vector3(0.3, 2.8, -1.5), "EyeR"))
	_eyes.append(_accent_sphere(visual, 0.1, Vector3(0.0, 3.12, -1.2), "EyeTop"))
	# Maw with paper teeth.
	_accent_box(visual, Vector3(0.85, 0.2, 0.22), Vector3(0.0, 2.26, -1.55), "Maw")
	for i in 5:
		var tooth_mesh := CylinderMesh.new()
		tooth_mesh.top_radius = 0.0
		tooth_mesh.bottom_radius = 0.06
		tooth_mesh.height = 0.2
		tooth_mesh.radial_segments = 8
		ToonFactory.add_mesh(visual, tooth_mesh, PAPER, PAPER, 0.5, 0.012, Vector3(-0.28 + float(i) * 0.14, 2.18, -1.68), Vector3(PI, 0.0, 0.0), ToonFactory.DEFAULT_OUTLINE_COLOR, "Tooth%d" % i)
	# Bulky shoulder armor with spikes.
	_sphere(visual, 0.58, Vector3(-1.15, 2.35, -0.05), DARK_ARMOR, 0.035, Vector3(1.0, 0.9, 1.0), "ShoulderL")
	_sphere(visual, 0.58, Vector3(1.15, 2.35, -0.05), DARK_ARMOR, 0.035, Vector3(1.0, 0.9, 1.0), "ShoulderR")
	_horn(visual, Vector3(-1.3, 2.95, -0.1), 0.95, "SpikeL", 0.16, 0.75)
	_horn(visual, Vector3(1.3, 2.95, -0.1), -0.95, "SpikeR", 0.16, 0.75)
	# Dark claws/arms with glowing talons.
	_box(visual, Vector3(0.3, 1.0, 0.34), Vector3(-1.55, 2.05, -0.1), DARK_ARMOR, 0.03, Vector3(0.0, 0.0, 0.15), "ArmL")
	_box(visual, Vector3(0.3, 1.0, 0.34), Vector3(1.55, 2.05, -0.1), DARK_ARMOR, 0.03, Vector3(0.0, 0.0, -0.15), "ArmR")
	_box(visual, Vector3(0.38, 0.95, 0.42), Vector3(-1.78, 1.2, -0.4), DARK_ARMOR, 0.03, Vector3(-0.5, 0.0, 0.0), "ForearmL")
	_box(visual, Vector3(0.38, 0.95, 0.42), Vector3(1.78, 1.2, -0.4), DARK_ARMOR, 0.03, Vector3(-0.5, 0.0, 0.0), "ForearmR")
	for side in [-1.0, 1.0]:
		for claw in 2:
			_horn(visual, Vector3(1.88 * side + 0.14 * float(claw) * side, 0.62, -0.95), 0.0, "Claw", 0.09, 0.55, Vector3(-1.15, 0.0, 0.0))
	# Exposed core.
	_core = _accent_sphere(visual, 0.36, Vector3(0.0, 1.72, -1.52), "Core")
	# Two glowing ribs.
	_accent_box(visual, Vector3(1.3, 0.12, 0.24), Vector3(0.0, 1.3, -1.44), "RibA")
	_accent_box(visual, Vector3(1.0, 0.1, 0.22), Vector3(0.0, 1.03, -1.42), "RibB")
	# Hovering rune ring and orbiting shards.
	var ring_mesh := TorusMesh.new()
	ring_mesh.inner_radius = 2.3
	ring_mesh.outer_radius = 2.55
	ring_mesh.rings = 40
	ring_mesh.ring_segments = 8
	var ring_mesh_instance := ToonFactory.add_mesh(visual, ring_mesh, _warning_color, _warning_color, 1.1, 0.025, Vector3(0.0, 0.2, 0.0), Vector3.ZERO, ToonFactory.DEFAULT_OUTLINE_COLOR, "RuneRing")
	_ring = ring_mesh_instance
	_accent_meshes.append(ring_mesh_instance)
	_runes_root = Node3D.new()
	_runes_root.name = "Runes"
	visual.add_child(_runes_root)
	for i in 6:
		var angle: float = TAU * float(i) / 6.0
		var rune_mesh := PrismMesh.new()
		rune_mesh.size = Vector3(0.22, 0.22, 0.22)
		var rune := ToonFactory.add_mesh(_runes_root, rune_mesh, _warning_color, _warning_color, 1.7, 0.018, Vector3(cos(angle) * 2.75, 1.65 + 0.4 * sin(float(i) * 1.9), sin(angle) * 2.75), Vector3(0.5, angle, 0.3), ToonFactory.DEFAULT_OUTLINE_COLOR, "Rune%d" % i)
		_accent_meshes.append(rune)


func _sphere(parent: Node3D, radius: float, position: Vector3, color: Color, outline_width: float, scale: Vector3 = Vector3.ONE, node_name: String = "") -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 20
	mesh.rings = 10
	var instance: MeshInstance3D = ToonFactory.add_mesh(parent, mesh, color, color, 0.05, outline_width, position, Vector3.ZERO, ToonFactory.DEFAULT_OUTLINE_COLOR, node_name)
	instance.scale = scale
	return instance


func _accent_sphere(parent: Node3D, radius: float, position: Vector3, node_name: String) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 16
	mesh.rings = 8
	var instance: MeshInstance3D = ToonFactory.add_mesh(parent, mesh, _warning_color, _warning_color, 2.0, 0.025, position, Vector3.ZERO, ToonFactory.DEFAULT_OUTLINE_COLOR, node_name)
	_accent_meshes.append(instance)
	return instance


func _accent_box(parent: Node3D, size: Vector3, position: Vector3, node_name: String, rotation: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var instance: MeshInstance3D = ToonFactory.add_mesh(parent, mesh, _warning_color, _warning_color, 1.7, 0.025, position, rotation, ToonFactory.DEFAULT_OUTLINE_COLOR, node_name)
	_accent_meshes.append(instance)
	return instance


func _box(parent: Node3D, size: Vector3, position: Vector3, color: Color, outline_width: float, rotation: Vector3 = Vector3.ZERO, node_name: String = "") -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return ToonFactory.add_mesh(parent, mesh, color, _warning_color, 0.08, outline_width, position, rotation, ToonFactory.DEFAULT_OUTLINE_COLOR, node_name)


func _horn(parent: Node3D, position: Vector3, tilt_z: float, node_name: String, bottom_radius: float = 0.24, height: float = 1.5, rotation: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.02
	mesh.bottom_radius = bottom_radius
	mesh.height = height
	mesh.radial_segments = 10
	var combined := Vector3(rotation.x, rotation.y, rotation.z + tilt_z)
	var instance: MeshInstance3D = ToonFactory.add_mesh(parent, mesh, _warning_color, _warning_color, 1.2, 0.03, position, combined, ToonFactory.DEFAULT_OUTLINE_COLOR, node_name)
	_accent_meshes.append(instance)
	return instance
