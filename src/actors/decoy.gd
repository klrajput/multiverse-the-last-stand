class_name Decoy
extends Node3D
## Phantom's Decoy: taunts nearby enemies, has its own health, expires after a
## lifetime. It has no hurtbox layer, so hero attacks never hit it.

## T15: enemies skip the "decoys" group query entirely while this is 0, which is
## the common case; a live decoy still retargets on the very next physics tick.
static var active_count: int = 0

var _health: Health
var _dead: bool = false
var _lifetime: float = 4.0
var _radius: float = 0.45
var _height: float = 1.8
var _color: Color = Color.MAGENTA
var _alpha: float = 0.55


func setup(max_hp: float, lifetime: float, radius: float, height: float, color: Color, alpha: float) -> void:
	_lifetime = lifetime
	_radius = radius
	_height = height
	_color = color
	_alpha = alpha
	_health = Health.new()
	_health.name = "Health"
	add_child(_health)
	_health.setup(max_hp)
	_health.died.connect(_on_died)


func _ready() -> void:
	add_to_group("decoys")
	active_count += 1
	if _health == null:
		_health = Health.new()
		add_child(_health)
		_health.setup(30.0)
		_health.died.connect(_on_died)
	_build_visual()


func _exit_tree() -> void:
	if active_count > 0:
		active_count -= 1


func get_health() -> Health:
	return _health


func is_dead() -> bool:
	return _dead


func is_invulnerable() -> bool:
	return false


func get_color() -> Color:
	return _color


func apply_knockback(_impulse: Vector3) -> void:
	pass


func apply_stun(_duration: float) -> void:
	pass


func _physics_process(delta: float) -> void:
	if _dead:
		return
	_lifetime -= delta
	if _lifetime <= 0.0:
		_expire()


func _on_died() -> void:
	if _dead:
		return
	_dead = true
	EventBus.instance.combatant_died.emit(self)
	_expire()


func _expire() -> void:
	remove_from_group("decoys")
	queue_free()


func _build_visual() -> void:
	var mesh_instance := MeshInstance3D.new()
	mesh_instance.name = "Body"
	var mesh := CapsuleMesh.new()
	mesh.radius = _radius
	mesh.height = _height
	mesh_instance.mesh = mesh
	mesh_instance.position = Vector3(0.0, _height * 0.5, 0.0)
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(_color.r, _color.g, _color.b, _alpha)
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.emission_enabled = true
	material.emission = _color
	material.emission_energy_multiplier = 0.5
	mesh_instance.material_override = material
	add_child(mesh_instance)
