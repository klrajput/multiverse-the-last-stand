class_name Hero
extends CharacterBody3D
## Third-person hero: movement, jump, dodge and the ability set loaded from
## data/heroes.json (Volt in T03). Reads only InputCommand; damage goes through
## CombatSystem; ultimate charge builds from damage dealt and taken.

const PLAYER_DATA_PATH: String = "res://data/player.json"
const HEROES_DATA_PATH: String = "res://data/heroes.json"
const COMBAT_DATA_PATH: String = "res://data/combat.json"
const FEEL_DATA_PATH: String = "res://data/feel.json"
const ABILITY_ORDER: Array[String] = ["basic", "special", "defensive", "ultimate"]
const ABILITY_SCRIPTS: Dictionary = {
	"arc_bolt": "res://src/abilities/arc_bolt.gd",
	"chain_lightning": "res://src/abilities/chain_lightning.gd",
	"static_dash": "res://src/abilities/static_dash.gd",
	"city_block_storm": "res://src/abilities/city_block_storm.gd",
	"titan_combo": "res://src/abilities/titan_combo.gd",
	"ground_slam": "res://src/abilities/ground_slam.gd",
	"plated_guard": "res://src/abilities/plated_guard.gd",
	"unstoppable_charge": "res://src/abilities/unstoppable_charge.gd",
	"twin_blades": "res://src/abilities/twin_blades.gd",
	"blink_behind": "res://src/abilities/blink_behind.gd",
	"decoy": "res://src/abilities/decoy_ability.gd",
	"shadow_dimension": "res://src/abilities/shadow_dimension.gd",
}

var hero_id: String = "volt"
var camera_yaw: float = 0.0
var replica_mode: bool = false

var _movement: Dictionary = {}
var _stats: Dictionary = {}
var _combat: Dictionary = {}
var _feel: Dictionary = {}
var _ult_config: Dictionary = {}
var _abilities: Dictionary = {}
var _command: InputCommand = InputCommand.new()
var _health: Health
var _run_upgrades: RunUpgrades
var _dead: bool = false
var _ultimate_charge: float = 0.0
var _shield_hp: float = 0.0
var _shield_time_left: float = 0.0
var _iframe_time_left: float = 0.0
var _guard_time_left: float = 0.0
var _guard_scale: float = 1.0
var _speed_bonus_multiplier: float = 1.0
var _speed_bonus_time_left: float = 0.0

var _ability_dash_direction: Vector3 = Vector3.ZERO
var _ability_dash_speed: float = 0.0
var _ability_dash_time_left: float = 0.0
var _ability_dash_invulnerable: bool = false
var _dash_exceptions: Array[Node] = []

var _dodge_direction: Vector3 = Vector3.ZERO
var _dodge_time_left: float = 0.0
var _dodge_cooldown_left: float = 0.0
var _jump_buffer_left: float = 0.0
var _coyote_left: float = 0.0


func _ready() -> void:
	var player_doc: Dictionary = _load_data(PLAYER_DATA_PATH, "player")
	if player_doc.get("movement") is Dictionary:
		_movement = player_doc["movement"]
	var heroes_doc: Dictionary = _load_data(HEROES_DATA_PATH, "heroes")
	if heroes_doc.get(hero_id) is Dictionary:
		_stats = heroes_doc[hero_id]
	elif heroes_doc.get("volt") is Dictionary:
		push_error("hero: unknown hero_id '" + hero_id + "', falling back to volt")
		hero_id = "volt"
		_stats = heroes_doc["volt"]
	_combat = _load_data(COMBAT_DATA_PATH, "combat")
	_feel = _load_data(FEEL_DATA_PATH, "feel")
	if _movement.is_empty() or _stats.is_empty() or _combat.is_empty() or _feel.is_empty():
		return
	if _stats.get("abilities") is Dictionary and _stats["abilities"].get("ultimate") is Dictionary:
		_ult_config = _stats["abilities"]["ultimate"]
	_run_upgrades = RunUpgrades.new()
	_run_upgrades.setup()
	_build_body()
	_build_health()
	_build_abilities()
	EventBus.instance.damage_dealt.connect(_on_damage_dealt)
	var spawn: Array = _movement["spawn_position"]
	position = Vector3(float(spawn[0]), float(spawn[1]), float(spawn[2]))


func apply_command(command: InputCommand) -> void:
	_command = command


func get_stats() -> Dictionary:
	return _stats


func get_display_name() -> String:
	return String(_stats.get("name", "Hero"))


func get_color() -> Color:
	return Color.from_string(String(_stats.get("color", "#FFE500")), Color.YELLOW)


func get_health() -> Health:
	return _health


# ------------------------------- network replicas (T13 LAN) -------------------------------


func set_replica_mode(enabled: bool) -> void:
	replica_mode = enabled
	if enabled:
		collision_layer = 0
		collision_mask = 0
		velocity = Vector3.ZERO
		apply_command(InputCommand.new())
		set_physics_process(false)
	else:
		collision_layer = CollisionLayers.COMBATANT
		collision_mask = CollisionLayers.WORLD
		set_physics_process(true)


func set_replica_dead(dead: bool) -> void:
	_dead = dead
	if dead:
		velocity = Vector3.ZERO
		apply_command(InputCommand.new())


func set_network_hp(current: float, maximum: float) -> void:
	if _health == null:
		return
	_health.max_hp = maxf(maximum, 1.0)
	_health.current_hp = clampf(current, 0.0, _health.max_hp)
	_health.is_dead = _health.current_hp <= 0.0


func set_replica_state(world_position: Vector3, yaw: float, velocity_hint: Vector3, dead: bool) -> void:
	global_position = world_position
	rotation.y = yaw
	camera_yaw = yaw
	velocity = Vector3.ZERO if dead else velocity_hint
	set_replica_dead(dead)
	visible = not dead


func get_ability(slot: String) -> Ability:
	return _abilities.get(slot) as Ability


func set_run_upgrades(upgrades: RunUpgrades) -> void:
	_run_upgrades = upgrades


func get_run_upgrades() -> RunUpgrades:
	return _run_upgrades


func get_upgrade_stat(key: String) -> float:
	if _run_upgrades == null:
		return 0.0
	return _run_upgrades.get_stat(key)


func get_fusion_effect(fusion_id: String, key: String, default_value: float = 0.0) -> float:
	if _run_upgrades == null:
		return default_value
	return _run_upgrades.get_fusion_effect(fusion_id, key, default_value)


func has_fusion(fusion_id: String) -> bool:
	return _run_upgrades != null and _run_upgrades.has_fusion(fusion_id)


func refresh_upgrade_stats() -> void:
	if _health != null:
		_health.set_max_hp(float(_stats["hp"]) + get_upgrade_stat("max_hp_bonus"))


func get_shield_hp() -> float:
	return _shield_hp


func add_shield(amount: float, duration: float) -> void:
	if _dead or amount <= 0.0:
		return
	_shield_hp = maxf(_shield_hp, amount)
	_shield_time_left = maxf(_shield_time_left, duration)


func absorb_damage(amount: float, _source: Node, _info: Dictionary) -> float:
	if _shield_hp <= 0.0:
		return amount
	var absorbed: float = minf(_shield_hp, amount)
	_shield_hp -= absorbed
	return amount - absorbed


func roll_outgoing_hit(base_damage: float, info: Dictionary) -> Dictionary:
	var attack_name: String = String(info.get("attack", ""))
	if attack_name == "burn":
		return {"damage_scale": 1.0, "crit": false}
	var scale: float = get_upgrade_stat("damage_multiplier")
	var is_crit: bool = false
	var crit_chance: float = get_upgrade_stat("crit_chance")
	if crit_chance > 0.0 and base_damage > 0.0 and randf() < crit_chance:
		is_crit = true
		scale *= maxf(get_upgrade_stat("crit_multiplier"), 1.0)
	return {"damage_scale": scale, "crit": is_crit}


func get_knockback_multiplier() -> float:
	return maxf(get_upgrade_stat("knockback_multiplier"), 0.0)


func is_dead() -> bool:
	return _dead


func is_dodging() -> bool:
	return _dodge_time_left > 0.0


func is_ability_dashing() -> bool:
	return _ability_dash_time_left > 0.0


func is_invulnerable() -> bool:
	if _iframe_time_left > 0.0:
		return true
	if _dodge_time_left > 0.0:
		return true
	return _ability_dash_time_left > 0.0 and _ability_dash_invulnerable


func start_invulnerability(duration: float) -> void:
	if duration > 0.0:
		_iframe_time_left = maxf(_iframe_time_left, duration)


func start_guard(duration: float, damage_scale: float) -> void:
	if duration <= 0.0:
		return
	_guard_time_left = maxf(_guard_time_left, duration)
	_guard_scale = minf(_guard_scale, clampf(damage_scale, 0.0, 1.0))


func start_speed_boost(multiplier: float, duration: float) -> void:
	if duration <= 0.0:
		return
	_speed_bonus_multiplier = maxf(_speed_bonus_multiplier, multiplier)
	_speed_bonus_time_left = maxf(_speed_bonus_time_left, duration)


func cancel_ability_dash() -> void:
	_ability_dash_time_left = 0.0
	_ability_dash_speed = 0.0
	_clear_dash_exceptions()


func get_incoming_damage_scale(_source: Node, _info: Dictionary) -> float:
	if _guard_time_left > 0.0:
		return _guard_scale
	return 1.0


func get_dodge_cooldown_left() -> float:
	return _dodge_cooldown_left


func get_ultimate_charge() -> float:
	return _ultimate_charge


func get_ultimate_charge_max() -> float:
	if _ult_config.is_empty():
		return 100.0
	return float(_ult_config["charge_max"])


func get_ultimate_charge_ratio() -> float:
	var maximum: float = get_ultimate_charge_max()
	if maximum <= 0.0:
		return 0.0
	return clampf(_ultimate_charge / maximum, 0.0, 1.0)


func is_ultimate_charged() -> bool:
	return _ultimate_charge >= get_ultimate_charge_max() - 0.001


func add_ultimate_charge(amount: float) -> void:
	if _dead or amount <= 0.0:
		return
	_ultimate_charge = clampf(_ultimate_charge + amount, 0.0, get_ultimate_charge_max())


func spend_ultimate_charge() -> void:
	_ultimate_charge = 0.0


func apply_knockback(impulse: Vector3) -> void:
	if _dead:
		return
	velocity.x += impulse.x
	velocity.z += impulse.z
	if impulse.y > 0.0:
		velocity.y = maxf(velocity.y, impulse.y)


func reset_for_new_run() -> void:
	_dead = false
	_command = InputCommand.new()
	velocity = Vector3.ZERO
	_dodge_time_left = 0.0
	_dodge_cooldown_left = 0.0
	_jump_buffer_left = 0.0
	_coyote_left = 0.0
	_ability_dash_time_left = 0.0
	_ability_dash_speed = 0.0
	_clear_dash_exceptions()
	_ultimate_charge = 0.0
	_shield_hp = 0.0
	_shield_time_left = 0.0
	_iframe_time_left = 0.0
	_guard_time_left = 0.0
	_guard_scale = 1.0
	_speed_bonus_multiplier = 1.0
	_speed_bonus_time_left = 0.0
	rotation = Vector3.ZERO
	if _movement.get("spawn_position") is Array:
		var spawn: Array = _movement["spawn_position"]
		position = Vector3(float(spawn[0]), float(spawn[1]), float(spawn[2]))
	if _health != null:
		_health.set_max_hp(float(_stats["hp"]) + get_upgrade_stat("max_hp_bonus"))
		_health.reset()
	for slot in ABILITY_ORDER:
		var ability: Ability = _abilities.get(slot) as Ability
		if ability != null:
			ability.reset()


func get_aim_direction() -> Vector3:
	return Vector3(-sin(camera_yaw), 0.0, -cos(camera_yaw)).normalized()


func get_move_world_direction() -> Vector3:
	return _wish_direction()


func face_direction(direction: Vector3) -> void:
	var flat: Vector3 = Vector3(direction.x, 0.0, direction.z)
	if flat.length() < 0.001:
		return
	rotation.y = atan2(-flat.x, -flat.z)


func start_ability_dash(direction: Vector3, speed: float, duration: float, invulnerable: bool) -> void:
	_ability_dash_direction = Vector3(direction.x, 0.0, direction.z).normalized()
	_ability_dash_speed = speed
	_ability_dash_time_left = duration
	_ability_dash_invulnerable = invulnerable
	velocity.x = _ability_dash_direction.x * speed
	velocity.z = _ability_dash_direction.z * speed
	_add_dash_exceptions()


func _add_dash_exceptions() -> void:
	_clear_dash_exceptions()
	if not is_inside_tree():
		return
	for group_name in ["enemies", "training_dummies"]:
		for body in get_tree().get_nodes_in_group(group_name):
			if body is PhysicsBody3D and body != self:
				add_collision_exception_with(body as PhysicsBody3D)
				_dash_exceptions.append(body)


func _clear_dash_exceptions() -> void:
	for body in _dash_exceptions:
		if is_instance_valid(body) and body is PhysicsBody3D:
			remove_collision_exception_with(body as PhysicsBody3D)
	_dash_exceptions.clear()


func _physics_process(delta: float) -> void:
	if _movement.is_empty() or _dead:
		return
	var on_floor: bool = is_on_floor()
	if _shield_time_left > 0.0:
		_shield_time_left = maxf(0.0, _shield_time_left - delta)
		if _shield_time_left <= 0.0:
			_shield_hp = 0.0
	if _iframe_time_left > 0.0:
		_iframe_time_left = maxf(0.0, _iframe_time_left - delta)
	if _guard_time_left > 0.0:
		_guard_time_left = maxf(0.0, _guard_time_left - delta)
		if _guard_time_left <= 0.0:
			_guard_scale = 1.0
	if _speed_bonus_time_left > 0.0:
		_speed_bonus_time_left = maxf(0.0, _speed_bonus_time_left - delta)
		if _speed_bonus_time_left <= 0.0:
			_speed_bonus_multiplier = 1.0
	_dodge_cooldown_left = maxf(0.0, _dodge_cooldown_left - delta)
	if on_floor:
		_coyote_left = float(_movement["coyote_time"])
	else:
		_coyote_left = maxf(0.0, _coyote_left - delta)
	if _command.jump:
		_jump_buffer_left = float(_movement["jump_buffer"])
	else:
		_jump_buffer_left = maxf(0.0, _jump_buffer_left - delta)

	var wish: Vector3 = _wish_direction()
	if _command.dodge and _dodge_cooldown_left <= 0.0 and _dodge_time_left <= 0.0:
		_start_dodge(wish)

	if _ability_dash_time_left > 0.0:
		velocity.x = _ability_dash_direction.x * _ability_dash_speed
		velocity.z = _ability_dash_direction.z * _ability_dash_speed
		_ability_dash_time_left = maxf(0.0, _ability_dash_time_left - delta)
		if _ability_dash_time_left <= 0.0:
			_clear_dash_exceptions()
	elif _dodge_time_left > 0.0:
		velocity.x = _dodge_direction.x * float(_movement["dodge_speed"])
		velocity.z = _dodge_direction.z * float(_movement["dodge_speed"])
		_dodge_time_left = maxf(0.0, _dodge_time_left - delta)
	else:
		var target: Vector3 = wish * float(_stats["move_speed"]) * get_upgrade_stat("move_speed_multiplier") * _speed_bonus_multiplier
		var rate: float = float(_movement["ground_acceleration"]) if on_floor else float(_movement["air_acceleration"])
		if on_floor and wish.is_zero_approx():
			rate = float(_movement["friction"])
		velocity.x = move_toward(velocity.x, target.x, rate * delta)
		velocity.z = move_toward(velocity.z, target.z, rate * delta)

	if not on_floor:
		velocity.y -= float(_movement["gravity"]) * delta
	if _jump_buffer_left > 0.0 and _coyote_left > 0.0 and _dodge_time_left <= 0.0 and _ability_dash_time_left <= 0.0:
		velocity.y = float(_movement["jump_velocity"])
		_jump_buffer_left = 0.0
		_coyote_left = 0.0
		EventBus.instance.hero_action.emit(self, "jump")

	move_and_slide()

	var facing: Vector3 = _dodge_direction if _dodge_time_left > 0.0 else wish
	if _ability_dash_time_left > 0.0:
		facing = _ability_dash_direction
	if not facing.is_zero_approx():
		var target_yaw: float = atan2(-facing.x, -facing.z)
		rotation.y = lerp_angle(rotation.y, target_yaw, clampf(float(_movement["turn_speed"]) * delta, 0.0, 1.0))

	_update_abilities(delta)
	_command = InputCommand.new()


func _update_abilities(delta: float) -> void:
	var buffer_time: float = float(_feel["attack_buffer"])
	if _command.attack:
		_request("basic", buffer_time)
	if _command.ability_1:
		_request("special", buffer_time)
	if _command.ability_2:
		_request("defensive", buffer_time)
	if _command.ultimate:
		_request("ultimate", buffer_time)
	for slot in ABILITY_ORDER:
		var ability: Ability = _abilities.get(slot) as Ability
		if ability != null:
			ability.update(delta)


func _request(slot: String, buffer_time: float) -> void:
	var ability: Ability = _abilities.get(slot) as Ability
	if ability != null:
		ability.request_activation(buffer_time)


func _wish_direction() -> Vector3:
	var move: Vector2 = _command.move.limit_length(1.0)
	if move.is_zero_approx():
		return Vector3.ZERO
	var forward := Vector3(-sin(camera_yaw), 0.0, -cos(camera_yaw))
	var right := Vector3(cos(camera_yaw), 0.0, -sin(camera_yaw))
	return right * move.x + forward * move.y


func _start_dodge(wish: Vector3) -> void:
	var direction: Vector3 = wish
	if direction.is_zero_approx():
		direction = -global_transform.basis.z
		direction.y = 0.0
		direction = direction.normalized()
	_dodge_direction = direction
	_dodge_time_left = float(_movement["dodge_duration"])
	_dodge_cooldown_left = float(_movement["dodge_cooldown"])
	EventBus.instance.hero_action.emit(self, "dodge")


func _build_abilities() -> void:
	var abilities_config: Dictionary = _stats.get("abilities", {})
	for slot in ABILITY_ORDER:
		var ability_config: Variant = abilities_config.get(slot)
		if not (ability_config is Dictionary):
			push_error("hero: missing ability config for slot " + slot)
			continue
		var type_name: String = String(ability_config.get("type", ""))
		var script_path: String = String(ABILITY_SCRIPTS.get(type_name, ""))
		if script_path == "" or not ResourceLoader.exists(script_path):
			push_error("hero: unknown ability type '%s' for slot %s" % [type_name, slot])
			continue
		var script: GDScript = load(script_path) as GDScript
		var ability: Ability = script.new() as Ability
		ability.name = slot.capitalize() + "Ability"
		add_child(ability)
		ability.setup(self, ability_config, slot)
		_abilities[slot] = ability


func _on_damage_dealt(target: Node, amount: float, info: Dictionary) -> void:
	if _ult_config.is_empty():
		return
	var source: Variant = info.get("source")
	var attack_name: String = String(info.get("attack", ""))
	var charge_multiplier: float = get_upgrade_stat("ult_charge_multiplier")
	if source == self and attack_name != "burn":
		if attack_name != "ultimate":
			add_ultimate_charge(amount * float(_ult_config["charge_per_damage"]) * charge_multiplier)
		var lifesteal: float = get_upgrade_stat("lifesteal")
		if lifesteal > 0.0 and _health != null and not _dead:
			_health.heal(amount * lifesteal)
	if target == self:
		add_ultimate_charge(amount * float(_ult_config["charge_per_damage_taken"]) * charge_multiplier)
	if source == self and attack_name != "burn" and attack_name != "ultimate" and get_upgrade_stat("burn_on_hit") > 0.0:
		_apply_burn(target)


func _apply_burn(target: Node) -> void:
	if not (target is Node3D) or not target.has_method("get_health"):
		return
	if target.has_meta("burn_effect"):
		var existing: Variant = target.get_meta("burn_effect")
		if existing != null and is_instance_valid(existing):
			(existing as BurnEffect).refresh()
			return
	var effect := BurnEffect.new()
	effect.name = "BurnEffect"
	target.add_child(effect)
	effect.setup(
		target,
		self,
		get_upgrade_stat("burn_damage_per_tick"),
		get_upgrade_stat("burn_interval"),
		int(round(get_upgrade_stat("burn_ticks")))
	)
	target.set_meta("burn_effect", effect)


func _build_health() -> void:
	_health = Health.new()
	_health.name = "Health"
	add_child(_health)
	_health.setup(float(_stats["hp"]) + get_upgrade_stat("max_hp_bonus"))
	_health.died.connect(_on_died)


func _on_died() -> void:
	_dead = true
	velocity = Vector3.ZERO
	EventBus.instance.combatant_died.emit(self)


func _build_body() -> void:
	if _movement.is_empty():
		return
	var radius: float = float(_movement["body_radius"])
	var height: float = float(_movement["body_height"])
	collision_layer = CollisionLayers.COMBATANT
	collision_mask = CollisionLayers.WORLD

	var collision := CollisionShape3D.new()
	collision.name = "Collision"
	var capsule := CapsuleShape3D.new()
	capsule.radius = radius
	capsule.height = height
	collision.shape = capsule
	collision.position = Vector3(0.0, height * 0.5, 0.0)
	add_child(collision)

	var visual := Node3D.new()
	visual.name = "Visual"
	add_child(visual)
	var hero_visual := HeroVisual.new()
	hero_visual.name = "HeroVisual"
	hero_visual.configure(self, hero_id)
	visual.add_child(hero_visual)


func _load_data(path: String, label: String) -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if parsed is Dictionary:
		return parsed
	push_error("hero: failed to parse %s data in %s" % [label, path])
	return {}


func _vec3(value: Variant) -> Vector3:
	var array: Array = value
	return Vector3(float(array[0]), float(array[1]), float(array[2]))
