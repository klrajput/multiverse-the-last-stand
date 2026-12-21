class_name LightningFx
extends Node3D
## Short-lived jagged line effect for chain lightning.

const SEGMENTS: int = 8
const JITTER: float = 0.35

var _lifetime: float = 0.18
var _age: float = 0.0
var _material: StandardMaterial3D


func setup(from: Vector3, to: Vector3, color: Color, lifetime: float) -> void:
	_lifetime = maxf(lifetime, 0.01)
	_material = StandardMaterial3D.new()
	_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_material.emission_enabled = true
	_material.emission = color
	_material.emission_energy_multiplier = 2.0
	_material.albedo_color = color

	var mesh := ImmediateMesh.new()
	mesh.surface_begin(Mesh.PRIMITIVE_LINE_STRIP, _material)
	for point in _jagged(from, to):
		mesh.surface_add_vertex(point)
	mesh.surface_end()

	var mesh_instance := MeshInstance3D.new()
	mesh_instance.name = "Bolt"
	mesh_instance.mesh = mesh
	mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mesh_instance)


func _process(delta: float) -> void:
	_age += delta
	if _age >= _lifetime:
		queue_free()
		return
	if _material != null:
		var color: Color = _material.albedo_color
		color.a = 1.0 - _age / _lifetime
		_material.albedo_color = color


func _jagged(from: Vector3, to: Vector3) -> Array[Vector3]:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(absf(from.x) * 7919.0) ^ int(absf(to.z) * 104729.0) ^ 12345
	var points: Array[Vector3] = [from]
	var direction: Vector3 = to - from
	var perpendicular: Vector3 = direction.cross(Vector3.UP)
	if perpendicular.length() < 0.001:
		perpendicular = Vector3.RIGHT
	perpendicular = perpendicular.normalized()
	for i in range(1, SEGMENTS):
		var t: float = float(i) / float(SEGMENTS)
		var jitter: float = rng.randf_range(-JITTER, JITTER)
		var vertical: float = rng.randf_range(-JITTER * 0.5, JITTER * 0.5)
		points.append(from.lerp(to, t) + perpendicular * jitter + Vector3.UP * vertical)
	points.append(to)
	return points
