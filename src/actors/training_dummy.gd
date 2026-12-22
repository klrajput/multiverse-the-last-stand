class_name TrainingDummy
extends CharacterBody3D
## Stationary target for combat testing: takes damage through CombatSystem,
## flashes white, gets knocked back/stunned, dies and respawns after a delay.

const COMBAT_DATA_PATH: String = "res://data/combat.json"
const FEEL_DATA_PATH: String = "res://data/feel.json"

var _health: Health
var _combat: Dictionary = {}
var _feel: Dictionary = {}
var _body_material: ShaderMaterial
var _base_color: Color = Color.WHITE
var _flash_color: Color = Color.WHITE
var _flash_left: float = 0.0
var _stun_left: float = 0.0
var _respawn_left: float = 0.0
var _spawn_position: Vector3 = Vector3.ZERO
var _dead: bool = false
var _collision: CollisionShape3D
var _visual: Node3D


func _ready() -> void:
	add_to_group("training_dummies")
	_combat = _load_data(COMBAT_DATA_PATH, "combat")
	_feel = _load_data(FEEL_DATA_PATH, "feel")
	if _combat.is_empty() or _feel.is_empty():
		return
	var spawn: Array = _combat["dummy_spawn_position"]
	_spawn_position = Vector3(float(spawn[0]), float(spawn[1]), float(spawn[2]))
	position = _spawn_position
	collision_layer = CollisionLayers.COMBATANT
	collision_mask = CollisionLayers.WORLD
	_build_body()
	_health = Health.new()
	_health.name = "Health"
	add_child(_health)
	_health.setup(float(_combat["dummy_max_hp"]))
	_health.changed.connect(_on_health_changed)
	_health.died.connect(_on_died)


func get_health() -> Health:
	return _health


func is_stunned() -> bool:
	return _stun_left > 0.0


func get_stun_left() -> float:
	return _stun_left


func is_dead() -> bool:
	return _dead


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


func _physics_process(delta: float) -> void:
	if _combat.is_empty():
		return
	if _dead:
		_respawn_left -= delta
		if _respawn_left <= 0.0:
			_respawn()
		return
	_stun_left = maxf(0.0, _stun_left - delta)
	if not is_on_floor():
		velocity.y -= float(_combat["dummy_gravity"]) * delta
	var damping: float = float(_combat["dummy_knockback_damping"])
	velocity.x = move_toward(velocity.x, 0.0, damping * delta)
	velocity.z = move_toward(velocity.z, 0.0, damping * delta)
	move_and_slide()


func _process(delta: float) -> void:
	if _flash_left > 0.0:
		_flash_left = maxf(0.0, _flash_left - delta)
		if _flash_left <= 0.0 and _body_material != null:
			_body_material.set_shader_parameter("base_color", _base_color)
			_body_material.set_shader_parameter("emission_color", Color.from_string(String(_combat["dummy_target_color"]), Color.ORANGE))
			_body_material.set_shader_parameter("emission_energy", 0.05)


func _on_health_changed(_current: float, _maximum: float) -> void:
	if _dead or _body_material == null:
		return
	_flash_left = float(_feel["hit_flash_duration"])
	_body_material.set_shader_parameter("base_color", _flash_color)
	_body_material.set_shader_parameter("emission_color", _flash_color)
	_body_material.set_shader_parameter("emission_energy", 1.5)


func _on_died() -> void:
	_dead = true
	_respawn_left = float(_combat["dummy_respawn_delay"])
	velocity = Vector3.ZERO
	if _collision != null:
		_collision.set_deferred("disabled", true)
	if _visual != null:
		_visual.visible = false
	EventBus.instance.combatant_died.emit(self)


func _respawn() -> void:
	_stun_left = 0.0
	_flash_left = 0.0
	velocity = Vector3.ZERO
	global_position = _spawn_position
	if _collision != null:
		_collision.set_deferred("disabled", false)
	if _visual != null:
		_visual.visible = true
	if _body_material != null:
		_body_material.set_shader_parameter("base_color", _base_color)
		_body_material.set_shader_parameter("emission_color", Color.from_string(String(_combat["dummy_target_color"]), Color.ORANGE))
		_body_material.set_shader_parameter("emission_energy", 0.05)
	_health.reset()
	_dead = false
	EventBus.instance.combatant_respawned.emit(self)


func _build_body() -> void:
	_collision = CollisionShape3D.new()
	_collision.name = "Collision"
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.5
	capsule.height = 2.0
	_collision.shape = capsule
	_collision.position = Vector3(0.0, 1.0, 0.0)
	add_child(_collision)

	_visual = Node3D.new()
	_visual.name = "Visual"
	add_child(_visual)

	_base_color = Color.from_string(String(_combat["dummy_color"]), Color.MAGENTA)
	_flash_color = Color.from_string(String(_feel["hit_flash_color"]), Color.WHITE)
	var target_color: Color = Color.from_string(String(_combat["dummy_target_color"]), Color.ORANGE)
	_body_material = ToonFactory.toon_material(_base_color, target_color, 0.05, 0.6, target_color)

	var body := MeshInstance3D.new()
	body.name = "Body"
	var body_mesh := CapsuleMesh.new()
	body_mesh.radius = 0.42
	body_mesh.height = 1.7
	body.mesh = body_mesh
	body.position = Vector3(0.0, 0.85, 0.0)
	body.material_override = _body_material
	ToonFactory.add_outline_child(body, 0.03)
	_visual.add_child(body)

	var head := MeshInstance3D.new()
	head.name = "Head"
	var head_mesh := SphereMesh.new()
	head_mesh.radius = 0.28
	head_mesh.height = 0.56
	head.mesh = head_mesh
	head.position = Vector3(0.0, 1.88, 0.0)
	head.material_override = _body_material
	ToonFactory.add_outline_child(head, 0.03)
	_visual.add_child(head)

	var disc_mesh := CylinderMesh.new()
	disc_mesh.top_radius = 0.28
	disc_mesh.bottom_radius = 0.28
	disc_mesh.height = 0.08
	disc_mesh.radial_segments = 16
	ToonFactory.add_mesh(_visual, disc_mesh, target_color, target_color, 0.9, 0.02, Vector3(0.0, 1.2, 0.44), Vector3(deg_to_rad(90.0), 0.0, 0.0), ToonFactory.DEFAULT_OUTLINE_COLOR, "Target")
	# Shoulder posts make the dummy read as a training target silhouette.
	var post_mesh := BoxMesh.new()
	post_mesh.size = Vector3(1.15, 0.12, 0.14)
	ToonFactory.add_mesh(_visual, post_mesh, _base_color, target_color, 0.08, 0.022, Vector3(0.0, 1.44, 0.0), Vector3.ZERO, ToonFactory.DEFAULT_OUTLINE_COLOR, "Arms")


func _load_data(path: String, label: String) -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if parsed is Dictionary:
		return parsed
	push_error("training_dummy: failed to parse %s data" % label)
	return {}
