class_name Enemy
extends CharacterBody3D
## Base enemy (T05): stats from data/enemies.json, shared Health, knockback/stun,
## hit flash, telegraphed ground attacks and simple steering. Subclasses implement
## _think() and can add visuals in _build_extras().

const ENEMIES_DATA_PATH: String = "res://data/enemies.json"
const FEEL_DATA_PATH: String = "res://data/feel.json"

var enemy_type: String = ""
var target: Node3D
var hero_target: Hero
var config: Dictionary = {}

var _global_config: Dictionary = {}
var _feel: Dictionary = {}
var _health: Health
var _dead: bool = false
var _death_left: float = 0.0
var _radius: float = 0.5
var _height: float = 1.6
var _body_material: ShaderMaterial
var _base_color: Color = Color.WHITE
var _flash_color: Color = Color.WHITE
var _warning_color: Color = Color.RED
var _flash_left: float = 0.0
var _stun_left: float = 0.0
var _attack_cooldown: Cooldown = Cooldown.new()
var _telegraph_total: float = 0.0
var _telegraph_left: float = 0.0
var _telegraph_center: Vector3 = Vector3.ZERO
var _telegraph_radius: float = 1.5
var _telegraph_kind: String = ""
var _telegraph_shape: WarningShape
var _visual: Node3D
var _collision: CollisionShape3D
var _move_dir: Vector3 = Vector3.ZERO


func _ready() -> void:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(ENEMIES_DATA_PATH))
	if not (parsed is Dictionary):
		push_error("enemy: failed to parse " + ENEMIES_DATA_PATH)
		return
	_global_config = parsed
	var types: Dictionary = _global_config.get("types", {})
	if not (types.get(enemy_type) is Dictionary):
		push_error("enemy: unknown enemy type " + enemy_type)
		return
	config = types[enemy_type]
	var feel_parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(FEEL_DATA_PATH))
	if feel_parsed is Dictionary:
		_feel = feel_parsed
	_configure()
	if target != null and target is Hero and hero_target == null:
		hero_target = target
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
	EventBus.instance.enemy_spawned.emit(self)


func get_health() -> Health:
	return _health


func get_enemy_type() -> String:
	return enemy_type


func get_color() -> Color:
	return _warning_color


func is_dead() -> bool:
	return _dead


func is_stunned() -> bool:
	return _stun_left > 0.0


func get_stun_left() -> float:
	return _stun_left


func is_telegraphing() -> bool:
	return _telegraph_total > 0.0


func apply_knockback(impulse: Vector3) -> void:
	if _dead:
		return
	velocity.x += impulse.x
	velocity.z += impulse.z
	if impulse.y > 0.0:
		velocity.y = maxf(velocity.y, impulse.y)


func apply_stun(duration: float) -> void:
	if _dead:
		return
	_stun_left = maxf(_stun_left, duration)


func get_incoming_damage_scale(_source: Node, _info: Dictionary) -> float:
	return 1.0


func _configure() -> void:
	_radius = float(config["body_radius"])
	_height = float(config["body_height"])


func _physics_process(delta: float) -> void:
	if config.is_empty():
		return
	if _dead:
		_death_left -= delta
		if _death_left <= 0.0:
			queue_free()
		return

	_attack_cooldown.tick(delta)
	_stun_left = maxf(0.0, _stun_left - delta)
	_move_dir = Vector3.ZERO
	_update_target()

	var busy: bool = false
	if _telegraph_total > 0.0:
		busy = true
		_telegraph_left -= delta
		if _telegraph_left <= 0.0:
			_resolve_telegraph()
			_telegraph_total = 0.0
			_telegraph_left = 0.0
			if _telegraph_shape != null:
				_telegraph_shape.queue_free()
				_telegraph_shape = null

	if not busy and _stun_left <= 0.0 and _target_alive():
		_think(delta)

	var desired: Vector3 = _move_dir * float(config["move_speed"])
	var rate: float = float(config.get("knockback_damping", 12.0))
	if not _move_dir.is_zero_approx():
		rate = float(config.get("acceleration", 20.0))
	velocity.x = move_toward(velocity.x, desired.x, rate * delta)
	velocity.z = move_toward(velocity.z, desired.z, rate * delta)
	if not is_on_floor():
		velocity.y -= float(_global_config.get("gravity", 24.0)) * delta
	move_and_slide()
	_face_target(delta)


func _think(_delta: float) -> void:
	_move_dir = _direction_to_target()


func _resolve_telegraph() -> void:
	if _telegraph_kind == "ranged":
		_spawn_ranged_trace()
	if not _target_alive():
		return
	var hero_position: Vector3 = target.global_position
	var offset := Vector2(hero_position.x - _telegraph_center.x, hero_position.z - _telegraph_center.z)
	if offset.length() > _telegraph_radius:
		return
	CombatSystem.apply_damage(target, float(config["damage"]), self, {
		"knockback": float(config.get("attack_knockback", 0.0)),
		"knockback_up": float(config.get("attack_knockback_up", 0.0)),
		"stun": float(config.get("attack_stun", 0.0)),
		"hitstop": float(config.get("hitstop", _global_config.get("default_hitstop", 0.035))),
		"attack": "enemy_" + enemy_type,
	})


func _begin_telegraph(center: Vector3, radius: float, duration: float, kind: String) -> void:
	_telegraph_center = Vector3(center.x, 0.0, center.z)
	_telegraph_radius = radius
	_telegraph_total = duration
	_telegraph_left = duration
	_telegraph_kind = kind
	_attack_cooldown.start(float(config["attack_cooldown"]))
	if _telegraph_shape != null:
		_telegraph_shape.queue_free()
	_telegraph_shape = WarningShape.new()
	_telegraph_shape.name = "Telegraph"
	_telegraph_shape.top_level = true
	add_child(_telegraph_shape)
	_telegraph_shape.global_position = _telegraph_center
	_telegraph_shape.show_circle(radius, duration, _warning_color)


func _spawn_ranged_trace() -> void:
	var parent := get_parent()
	if parent == null:
		return
	var from: Vector3 = global_position + Vector3(0.0, _height * 0.8, 0.0)
	var to: Vector3 = _telegraph_center + Vector3(0.0, 0.9, 0.0)
	var fx := LightningFx.new()
	fx.name = "SpitTrace"
	fx.top_level = true
	parent.add_child(fx)
	fx.setup(from, to, _warning_color, 0.16)


func _update_target() -> void:
	var decoy: Node3D = _find_decoy()
	if decoy != null:
		target = decoy
		return
	if target == null or not is_instance_valid(target) or (target.has_method("is_dead") and target.is_dead()):
		if hero_target != null and is_instance_valid(hero_target) and not hero_target.is_dead():
			target = hero_target


func _find_decoy() -> Node3D:
	if Decoy.active_count <= 0:
		return null
	var tree := get_tree()
	if tree == null:
		return null
	for node in tree.get_nodes_in_group("decoys"):
		if node is Node3D and is_instance_valid(node):
			if node.has_method("is_dead") and node.is_dead():
				continue
			return node as Node3D
	return null


func _target_alive() -> bool:
	if target == null or not is_instance_valid(target):
		return false
	if target.has_method("is_dead") and target.is_dead():
		return false
	return true


func _direction_to_target() -> Vector3:
	if not _target_alive():
		return Vector3.ZERO
	var direction: Vector3 = target.global_position - global_position
	direction.y = 0.0
	if direction.length() < 0.001:
		return Vector3.ZERO
	return direction.normalized()


func _flat_distance(point: Vector3) -> float:
	return Vector2(point.x - global_position.x, point.z - global_position.z).length()


func _face_target(delta: float) -> void:
	var direction: Vector3 = _direction_to_target()
	if direction.is_zero_approx():
		return
	var target_yaw: float = atan2(-direction.x, -direction.z)
	rotation.y = lerp_angle(rotation.y, target_yaw, clampf(float(_global_config.get("turn_speed", 10.0)) * delta, 0.0, 1.0))


func _on_health_changed(_current: float, _maximum: float) -> void:
	if _dead or _body_material == null:
		return
	_flash_left = float(_feel.get("hit_flash_duration", 0.08))
	_body_material.set_shader_parameter("base_color", _flash_color)
	_body_material.set_shader_parameter("emission_color", _flash_color)
	_body_material.set_shader_parameter("emission_energy", 1.4)


func _on_died() -> void:
	if _dead:
		return
	_dead = true
	_death_left = float(_global_config.get("death_linger", 0.15))
	velocity = Vector3.ZERO
	remove_from_group("enemies")
	if _telegraph_shape != null:
		_telegraph_shape.queue_free()
		_telegraph_shape = null
	if _collision != null:
		_collision.set_deferred("disabled", true)
	if _visual != null:
		_visual.visible = false
	EventBus.instance.combatant_died.emit(self)


func _process(delta: float) -> void:
	if _flash_left > 0.0:
		_flash_left = maxf(0.0, _flash_left - delta)
		if _flash_left <= 0.0 and _body_material != null:
			_body_material.set_shader_parameter("base_color", _base_color)
			_body_material.set_shader_parameter("emission_color", _warning_color)
			_body_material.set_shader_parameter("emission_energy", 0.05)


func _build_body() -> void:
	_collision = CollisionShape3D.new()
	_collision.name = "Collision"
	var capsule := CapsuleShape3D.new()
	capsule.radius = _radius
	capsule.height = maxf(_height, _radius * 2.0)
	_collision.shape = capsule
	_collision.position = Vector3(0.0, _height * 0.5, 0.0)
	add_child(_collision)

	_visual = Node3D.new()
	_visual.name = "Visual"
	add_child(_visual)

	_base_color = Color.from_string(String(config["body_color"]), Color.MAGENTA)
	_warning_color = Color.from_string(String(config["warning_color"]), Color.RED)
	_flash_color = Color.from_string(String(_feel.get("hit_flash_color", "#FFFFFF")), Color.WHITE)
	_body_material = ToonFactory.toon_material(_base_color, _warning_color, 0.05, 0.6, _warning_color)

	var body := MeshInstance3D.new()
	body.name = "Body"
	var mesh := CapsuleMesh.new()
	mesh.radius = _radius * 0.9
	mesh.height = _height
	# Low-poly capsule: enemies are small and numerous; 64x8 segments are wasted.
	mesh.radial_segments = maxi(int(_global_config.get("body_radial_segments", 16)), 6)
	mesh.rings = maxi(int(_global_config.get("body_rings", 4)), 2)
	body.mesh = mesh
	body.position = Vector3(0.0, _height * 0.5, 0.0)
	body.material_override = _body_material
	ToonFactory.add_outline_child(body, 0.028)
	_visual.add_child(body)
	_build_extras(_visual)
	# Only the main body casts a shadow; eyes, fins, shields, orbs and outlines don't.
	for child in _visual.get_children():
		if child is MeshInstance3D and child.name != "Body":
			(child as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _build_extras(_visual: Node3D) -> void:
	pass


func _make_accent_material(color: Color, emission_energy: float = 0.5) -> ShaderMaterial:
	return ToonFactory.toon_material(color, color, emission_energy, 0.8, Color.WHITE)
