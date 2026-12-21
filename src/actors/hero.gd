class_name Hero
extends CharacterBody3D
## T01/T02 third-person hero: camera-relative movement, jump, dodge and a basic
## attack. Reads only InputCommand; all damage goes through CombatSystem.

const PLAYER_DATA_PATH: String = "res://data/player.json"
const COMBAT_DATA_PATH: String = "res://data/combat.json"
const FEEL_DATA_PATH: String = "res://data/feel.json"
const HIT_QUERY_LIMIT: int = 8

var camera_yaw: float = 0.0

var _movement: Dictionary = {}
var _combat: Dictionary = {}
var _feel: Dictionary = {}
var _attack: Dictionary = {}
var _command: InputCommand = InputCommand.new()
var _health: Health
var _attack_cooldown: Cooldown = Cooldown.new()
var _attack_buffer_left: float = 0.0
var _dead: bool = false
var _dodge_direction: Vector3 = Vector3.ZERO
var _dodge_time_left: float = 0.0
var _dodge_cooldown_left: float = 0.0
var _jump_buffer_left: float = 0.0
var _coyote_left: float = 0.0


func _ready() -> void:
	var player_doc: Dictionary = _load_data(PLAYER_DATA_PATH, "player")
	if player_doc.get("movement") is Dictionary:
		_movement = player_doc["movement"]
	_combat = _load_data(COMBAT_DATA_PATH, "combat")
	_feel = _load_data(FEEL_DATA_PATH, "feel")
	if _movement.is_empty() or _combat.is_empty() or _feel.is_empty():
		return
	_attack = _combat["player_attack"]
	_build_body()
	_build_health()
	var spawn: Array = _movement["spawn_position"]
	position = Vector3(float(spawn[0]), float(spawn[1]), float(spawn[2]))


func apply_command(command: InputCommand) -> void:
	_command = command


func get_health() -> Health:
	return _health


func is_dead() -> bool:
	return _dead


func is_dodging() -> bool:
	return _dodge_time_left > 0.0


func is_invulnerable() -> bool:
	return _dodge_time_left > 0.0


func get_dodge_cooldown_left() -> float:
	return _dodge_cooldown_left


func _physics_process(delta: float) -> void:
	if _movement.is_empty() or _dead:
		return
	var on_floor: bool = is_on_floor()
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

	if _dodge_time_left > 0.0:
		velocity.x = _dodge_direction.x * float(_movement["dodge_speed"])
		velocity.z = _dodge_direction.z * float(_movement["dodge_speed"])
		_dodge_time_left = maxf(0.0, _dodge_time_left - delta)
	else:
		var target: Vector3 = wish * float(_movement["move_speed"])
		var rate: float = float(_movement["ground_acceleration"]) if on_floor else float(_movement["air_acceleration"])
		if on_floor and wish.is_zero_approx():
			rate = float(_movement["friction"])
		velocity.x = move_toward(velocity.x, target.x, rate * delta)
		velocity.z = move_toward(velocity.z, target.z, rate * delta)

	if not on_floor:
		velocity.y -= float(_movement["gravity"]) * delta
	if _jump_buffer_left > 0.0 and _coyote_left > 0.0 and _dodge_time_left <= 0.0:
		velocity.y = float(_movement["jump_velocity"])
		_jump_buffer_left = 0.0
		_coyote_left = 0.0

	move_and_slide()

	var facing: Vector3 = _dodge_direction if _dodge_time_left > 0.0 else wish
	if not facing.is_zero_approx():
		var target_yaw: float = atan2(-facing.x, -facing.z)
		rotation.y = lerp_angle(rotation.y, target_yaw, clampf(float(_movement["turn_speed"]) * delta, 0.0, 1.0))

	_update_attack(delta)
	_command = InputCommand.new()


func _update_attack(delta: float) -> void:
	_attack_cooldown.tick(delta)
	if _command.attack:
		_attack_buffer_left = float(_feel["attack_buffer"])
	elif _attack_buffer_left > 0.0:
		_attack_buffer_left = maxf(0.0, _attack_buffer_left - delta)
	if _attack_buffer_left > 0.0 and _attack_cooldown.is_ready():
		_attack_buffer_left = 0.0
		_perform_attack()


func _perform_attack() -> void:
	_attack_cooldown.start(float(_attack["cooldown"]))
	var forward: Vector3 = -global_transform.basis.z
	forward.y = 0.0
	forward = forward.normalized()
	var center: Vector3 = global_position + forward * float(_attack["reach"]) + Vector3(0.0, float(_attack["height_offset"]), 0.0)
	var shape := SphereShape3D.new()
	shape.radius = float(_attack["radius"])
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.transform = Transform3D(Basis.IDENTITY, center)
	query.collision_mask = CollisionLayers.HURTBOX
	query.exclude = [get_rid()]
	var hits: Array = get_world_3d().direct_space_state.intersect_shape(query, HIT_QUERY_LIMIT)
	var seen: Array[Node] = []
	for hit: Dictionary in hits:
		var collider: Variant = hit["collider"]
		if not (collider is Node):
			continue
		var target: Node = collider as Node
		if target in seen:
			continue
		seen.append(target)
		CombatSystem.apply_damage(target, float(_attack["damage"]), self, {
			"knockback": float(_attack["knockback"]),
			"knockback_up": float(_attack["knockback_up"]),
			"stun": float(_attack["stun"]),
			"hitstop": float(_attack["hitstop"]),
			"attack": "basic",
		})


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


func _build_health() -> void:
	_health = Health.new()
	_health.name = "Health"
	add_child(_health)
	_health.setup(float(_combat["hero_max_hp"]))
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

	var mesh_instance := MeshInstance3D.new()
	mesh_instance.name = "Body"
	var mesh := CapsuleMesh.new()
	mesh.radius = radius
	mesh.height = height
	mesh_instance.mesh = mesh
	mesh_instance.position = Vector3(0.0, height * 0.5, 0.0)
	var material := StandardMaterial3D.new()
	material.albedo_color = Color.from_string(String(_movement["body_color"]), Color.MAGENTA)
	mesh_instance.material_override = material
	visual.add_child(mesh_instance)

	var visor := MeshInstance3D.new()
	visor.name = "Visor"
	var visor_mesh := BoxMesh.new()
	visor_mesh.size = _vec3(_movement["visor_size"])
	visor.mesh = visor_mesh
	visor.position = _vec3(_movement["visor_position"])
	var visor_material := StandardMaterial3D.new()
	visor_material.albedo_color = Color.from_string(String(_movement["visor_color"]), Color.MAGENTA)
	visor.material_override = visor_material
	visual.add_child(visor)


func _load_data(path: String, label: String) -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if parsed is Dictionary:
		return parsed
	push_error("hero: failed to parse %s data in %s" % [label, path])
	return {}


func _vec3(value: Variant) -> Vector3:
	var array: Array = value
	return Vector3(float(array[0]), float(array[1]), float(array[2]))
