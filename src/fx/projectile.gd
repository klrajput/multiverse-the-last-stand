class_name Projectile
extends Node3D
## Pooled straight-line projectile. Moves with a segment ray each physics tick so it
## cannot tunnel through targets; applies damage only through CombatSystem.

const HIT_MASK: int = CollisionLayers.HURTBOX | CollisionLayers.WORLD

var active: bool = false

var _source: Node3D
var _direction: Vector3 = Vector3.FORWARD
var _speed: float = 0.0
var _range: float = 0.0
var _radius: float = 0.2
var _traveled: float = 0.0
var _damage: float = 0.0
var _knockback: float = 0.0
var _knockback_up: float = 0.0
var _stun: float = 0.0
var _hitstop: float = 0.0
var _attack_name: String = "basic"
var _last_position: Vector3 = Vector3.ZERO
var _mesh_instance: MeshInstance3D
var _material: StandardMaterial3D


func _ready() -> void:
	_build_visual()
	visible = false
	set_physics_process(false)


func launch(source: Node3D, start: Vector3, direction: Vector3, params: Dictionary) -> void:
	if _mesh_instance == null:
		_build_visual()
	_source = source
	_direction = direction.normalized()
	_speed = float(params["projectile_speed"])
	_range = float(params["range"])
	_radius = float(params["projectile_radius"])
	_damage = float(params["damage"])
	_knockback = float(params.get("knockback", 0.0))
	_knockback_up = float(params.get("knockback_up", 0.0))
	_stun = float(params.get("stun", 0.0))
	_hitstop = float(params.get("hitstop", 0.0))
	_attack_name = String(params.get("type", "arc_bolt"))
	_traveled = 0.0
	_last_position = start
	global_position = start
	_apply_visual(params)
	active = true
	visible = true
	set_physics_process(true)


func deactivate() -> void:
	active = false
	visible = false
	set_physics_process(false)


func _physics_process(delta: float) -> void:
	if not active:
		return
	var step: float = _speed * delta
	var next_position: Vector3 = global_position + _direction * step
	_traveled += step
	var hit: Dictionary = _cast(_last_position, next_position)
	if not hit.is_empty():
		_apply_hit(hit)
		deactivate()
		return
	if _traveled >= _range:
		deactivate()
		return
	_last_position = next_position
	global_position = next_position


func _cast(from: Vector3, to: Vector3) -> Dictionary:
	var space := get_world_3d().direct_space_state
	if space == null:
		return {}
	var query := PhysicsRayQueryParameters3D.create(from, to, HIT_MASK)
	query.hit_from_inside = true
	if _source != null and is_instance_valid(_source) and _source is CollisionObject3D:
		query.exclude = [(_source as CollisionObject3D).get_rid()]
	return space.intersect_ray(query)


func _apply_hit(hit: Dictionary) -> void:
	var collider: Variant = hit.get("collider")
	if not (collider is Node):
		return
	var target: Node = collider as Node
	if not target.has_method("get_health"):
		return
	if target.has_method("is_dead") and target.is_dead():
		return
	CombatSystem.apply_damage(target, _damage, _source, {
		"knockback": _knockback,
		"knockback_up": _knockback_up,
		"stun": _stun,
		"hitstop": _hitstop,
		"attack": _attack_name,
	})


func _build_visual() -> void:
	_mesh_instance = MeshInstance3D.new()
	_mesh_instance.name = "Visual"
	var mesh := SphereMesh.new()
	mesh.radius = 0.22
	mesh.height = 0.44
	mesh.radial_segments = 12
	mesh.rings = 6
	_mesh_instance.mesh = mesh
	_mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_material = StandardMaterial3D.new()
	_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_material.emission_enabled = true
	_material.emission_energy_multiplier = 2.0
	_mesh_instance.material_override = _material
	add_child(_mesh_instance)


func _apply_visual(params: Dictionary) -> void:
	var color: Color = Color.from_string(String(params.get("color", "#FFE500")), Color.YELLOW)
	_material.albedo_color = color
	_material.emission = color
	var mesh := SphereMesh.new()
	mesh.radius = _radius
	mesh.height = _radius * 2.0
	mesh.radial_segments = 12
	mesh.rings = 6
	_mesh_instance.mesh = mesh
