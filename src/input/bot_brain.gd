class_name BotBrain
extends RefCounted
## T12 bot input: produces an InputCommand per physics tick for an arena fighter.
## Tuning lives in data/arena_match.json ("difficulties": easy / normal / hard).
## The brain owns its camera yaw, aims at the current opponent and moves/attacks
## using the same InputCommand fields as keyboard, touch and network players.

var difficulty_name: String = "normal"
var camera_yaw: float = 0.0

var _hero: Hero
var _config: Dictionary = {}
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _target: Hero
var _reaction_left: float = 0.0
var _attack_delay_left: float = 0.0
var _ability_left: float = 0.0
var _dodge_left: float = 0.0
var _strafe_left: float = 0.0
var _strafe_sign: float = 1.0
var _aim_left: float = 0.0
var _aim_offset: float = 0.0
var _prefer_offset: float = 0.0
var _stuck_time: float = 0.0
var _detour_left: float = 0.0
var _last_position: Vector3 = Vector3.ZERO
var _last_command: InputCommand = InputCommand.new()


func setup(hero: Hero, match_config: Dictionary, difficulty: String = "normal", seed_value: int = 0) -> void:
	_hero = hero
	_config = match_config
	var difficulties: Dictionary = _config.get("difficulties", {})
	difficulty_name = difficulty if difficulties.has(difficulty) else "normal"
	_rng.seed = seed_value if seed_value != 0 else int(Time.get_ticks_usec())
	_reaction_left = _param("reaction_time", 0.3)
	_attack_delay_left = 0.0
	_ability_left = _rng.randf_range(0.2, 0.6)
	_dodge_left = 0.0
	_strafe_left = 0.0
	_strafe_sign = 1.0 if _rng.randf() < 0.5 else -1.0
	_aim_left = 0.0
	_aim_offset = 0.0
	_prefer_offset = 0.0
	_stuck_time = 0.0
	_detour_left = 0.0
	_target = null
	if _hero != null:
		camera_yaw = _hero.camera_yaw
		_last_position = _hero.global_position


func reset_for_respawn(hero: Hero) -> void:
	_hero = hero
	_target = null
	_reaction_left = _param("reaction_time", 0.3)
	_attack_delay_left = 0.0
	_ability_left = _rng.randf_range(0.25, 0.6)
	_dodge_left = 0.0
	_strafe_left = 0.0
	_aim_left = 0.0
	_aim_offset = 0.0
	_prefer_offset = 0.0
	_stuck_time = 0.0
	_detour_left = 0.0
	if _hero != null:
		camera_yaw = _hero.camera_yaw
		_last_position = _hero.global_position


func get_difficulty_name() -> String:
	return difficulty_name


func get_target() -> Hero:
	return _target


func get_camera_yaw() -> float:
	return camera_yaw


func get_last_command() -> InputCommand:
	return _last_command


func get_difficulty() -> Dictionary:
	var difficulties: Dictionary = _config.get("difficulties", {})
	return difficulties.get(difficulty_name, difficulties.get("normal", {}))


func think(delta: float, opponents: Array[Hero]) -> InputCommand:
	var command := InputCommand.new()
	_last_command = command
	if _hero == null or not is_instance_valid(_hero) or _hero.is_dead():
		return command
	var alive: Array[Hero] = []
	for opponent in opponents:
		if opponent != null and is_instance_valid(opponent) and not opponent.is_dead():
			alive.append(opponent)
	if alive.is_empty():
		_hero.camera_yaw = camera_yaw
		return command
	_reaction_left = maxf(0.0, _reaction_left - delta)
	_attack_delay_left = maxf(0.0, _attack_delay_left - delta)
	_ability_left = maxf(0.0, _ability_left - delta)
	_dodge_left = maxf(0.0, _dodge_left - delta)
	_detour_left = maxf(0.0, _detour_left - delta)
	var target: Hero = _pick_target(alive)
	if target != _target:
		_target = target
		_reaction_left = maxf(_reaction_left, _param("reaction_time", 0.3) * _rng.randf_range(0.85, 1.2))
	var to_target: Vector3 = _target.global_position - _hero.global_position
	to_target.y = 0.0
	var distance: float = to_target.length()
	var desired_yaw: float = camera_yaw
	if distance > 0.05:
		desired_yaw = atan2(-to_target.x, -to_target.z)
	# Aim: turn toward the target with a re-rolled error that shrinks with difficulty.
	_aim_left -= delta
	if _aim_left <= 0.0:
		_aim_left = _rng.randf_range(0.25, 0.65)
		var aim_scale: float = 1.0
		if _hero.hero_id == "volt":
			aim_scale = float(_config.get("ranged_aim_error_scale", 0.55))
		_aim_offset = deg_to_rad(_param("aim_error_degrees", 6.0) * _rng.randf_range(-1.0, 1.0) * aim_scale)
	var want_yaw: float = desired_yaw + _aim_offset
	camera_yaw = lerp_angle(camera_yaw, want_yaw, clampf(_param("turn_rate", 5.5) * delta, 0.0, 1.0))
	_hero.camera_yaw = camera_yaw
	var yaw_error: float = absf(angle_difference(camera_yaw, desired_yaw))
	# Movement.
	var forward := Vector3(-sin(camera_yaw), 0.0, -cos(camera_yaw))
	var right := Vector3(cos(camera_yaw), 0.0, -sin(camera_yaw))
	var direction: Vector3 = to_target / maxf(distance, 0.001)
	var side := Vector3(-direction.z, 0.0, direction.x)
	var ranged: bool = _hero.hero_id == "volt"
	var base_prefer: float = float(_config.get("ranged_prefer_distance", 8.0)) if ranged else float(_config.get("melee_prefer_distance", 2.1))
	_strafe_left -= delta
	if _strafe_left <= 0.0:
		_strafe_left = _rng.randf_range(1.0, 2.4)
		if _rng.randf() < 0.45:
			_strafe_sign = -_strafe_sign
		_prefer_offset = _rng.randf_range(-1.0, 1.0) * _param("distance_error", 1.8)
	var preferred: float = maxf(base_prefer + _prefer_offset, 1.2)
	var strafe: float = _param("strafe_amount", 0.4)
	var wish := Vector3.ZERO
	if distance > preferred + 1.2:
		wish = direction + side * _strafe_sign * strafe * 0.4
	elif distance < preferred - 1.0:
		wish = -direction * 0.8 + side * _strafe_sign * strafe
	else:
		wish = side * _strafe_sign * strafe + direction * 0.1
	# Stuck against cover -> strafe the other way for a moment (and hop if blocked).
	var moved: float = Vector2(_hero.global_position.x - _last_position.x, _hero.global_position.z - _last_position.z).length()
	_last_position = _hero.global_position
	if moved < 0.012 and distance > 3.0:
		_stuck_time += delta
		if _stuck_time > 0.32 and _detour_left <= 0.0:
			_detour_left = 0.7
			_strafe_sign = -_strafe_sign
			_stuck_time = 0.0
	else:
		_stuck_time = 0.0
	if _detour_left > 0.0:
		wish = side * _strafe_sign + direction * 0.2
	if not wish.is_zero_approx():
		wish = wish.normalized()
		command.move = Vector2(wish.dot(right), wish.dot(forward)).limit_length(1.0)
	var in_aim: bool = yaw_error <= deg_to_rad(20.0 + 18.0 * (1.0 - _param("skill", 0.6)))
	var attack_range: float = float((_config.get("attack_ranges", {}) as Dictionary).get(_hero.hero_id, 2.6))
	if in_aim and distance <= attack_range and _reaction_left <= 0.0 and _attack_delay_left <= 0.0:
		command.attack = true
		_attack_delay_left = _param("attack_delay", 0.3) * _rng.randf_range(0.85, 1.25)
	if not ranged and _detour_left > 0.0 and distance < 3.0 and _hero.is_on_floor():
		command.jump = true
	if _reaction_left <= 0.0 and _ability_left <= 0.0:
		_ability_left = _rng.randf_range(0.3, 0.8) * (1.6 - _param("skill", 0.6))
		if _rng.randf() <= _param("ability_rate", 0.6):
			_choose_ability(command, distance, in_aim, yaw_error)
	if _dodge_left <= 0.0 and distance <= 4.5 and _reaction_left <= 0.0:
		if _rng.randf() < _param("dodge_chance", 0.25) * 1.5 * delta:
			command.dodge = true
			_dodge_left = 1.4
	_last_command = command
	return command


func _pick_target(opponents: Array[Hero]) -> Hero:
	var best: Hero = null
	var best_distance: float = INF
	for opponent in opponents:
		var distance: float = _hero.global_position.distance_squared_to(opponent.global_position)
		if distance < best_distance:
			best_distance = distance
			best = opponent
	return best


func _choose_ability(command: InputCommand, distance: float, in_aim: bool, yaw_error: float) -> void:
	var hero_id: String = _hero.hero_id
	var skill_error: float = deg_to_rad(26.0 + 20.0 * (1.0 - _param("skill", 0.6)))
	if _hero.is_ultimate_charged() and in_aim:
		var ult_ok: bool = false
		match hero_id:
			"volt":
				ult_ok = distance <= 8.0 and yaw_error < skill_error
			"titan":
				ult_ok = distance <= 11.0 and yaw_error < skill_error
			_:
				ult_ok = distance <= 6.0
		if ult_ok:
			command.ultimate = true
			return
	var special: Ability = _hero.get_ability("special")
	if special != null and special.is_ready() and in_aim:
		var use_special: bool = false
		match hero_id:
			"volt":
				use_special = distance <= 9.0 and yaw_error < skill_error
			"titan":
				use_special = distance <= 3.4
			_:
				use_special = distance <= 10.0 and yaw_error < skill_error
		if use_special:
			command.ability_1 = true
	var defensive: Ability = _hero.get_ability("defensive")
	if not command.ability_1 and defensive != null and defensive.is_ready():
		var health: Health = _hero.get_health()
		var health_ratio: float = 1.0
		if health != null:
			health_ratio = health.current_hp / maxf(health.max_hp, 1.0)
		var use_defensive: bool = false
		match hero_id:
			"volt":
				use_defensive = distance <= 3.8 and health_ratio < 0.8
			"titan":
				use_defensive = distance <= 4.5 and health_ratio < 0.65
			_:
				use_defensive = distance <= 7.0 and (health_ratio < 0.7 or _rng.randf() < 0.25)
		if use_defensive:
			command.ability_2 = true


func _param(key: String, default_value: float) -> float:
	return float(get_difficulty().get(key, default_value))
