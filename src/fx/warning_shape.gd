class_name WarningShape
extends Node3D
## Ground warning shape shown before an ultimate or enemy attack lands.
## Call show_circle(radius, duration, color) with duration 0 for a held shape.

var _disc: MeshInstance3D
var _ring: MeshInstance3D
var _disc_material: StandardMaterial3D
var _ring_material: StandardMaterial3D
var _time_left: float = 0.0
var _age: float = 0.0
var _active: bool = false
var _active_look: bool = false


func _ready() -> void:
	_disc = MeshInstance3D.new()
	_disc.name = "Disc"
	_disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_disc.position = Vector3(0.0, 0.06, 0.0)
	_disc_material = _make_material()
	_disc.material_override = _disc_material
	add_child(_disc)

	_ring = MeshInstance3D.new()
	_ring.name = "Ring"
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ring.position = Vector3(0.0, 0.09, 0.0)
	_ring_material = _make_material()
	_ring.material_override = _ring_material
	add_child(_ring)
	visible = false


func show_circle(radius: float, duration: float, color: Color) -> void:
	if _disc == null:
		_ready()
	visible = true
	_age = 0.0
	_time_left = duration
	_active = duration > 0.0
	_active_look = false

	var disc_mesh := CylinderMesh.new()
	disc_mesh.top_radius = radius
	disc_mesh.bottom_radius = radius
	disc_mesh.height = 0.04
	disc_mesh.radial_segments = 48
	_disc.mesh = disc_mesh
	_disc.position = Vector3(0.0, 0.06, 0.0)

	var ring_mesh := TorusMesh.new()
	ring_mesh.inner_radius = maxf(radius - 0.15, 0.01)
	ring_mesh.outer_radius = radius + 0.15
	ring_mesh.rings = 48
	ring_mesh.ring_segments = 6
	_ring.mesh = ring_mesh
	_ring.position = Vector3(0.0, 0.09, 0.0)

	_disc_material.albedo_color = Color(color.r, color.g, color.b, 0.22)
	_disc_material.emission = color
	_ring_material.albedo_color = Color(color.r, color.g, color.b, 0.95)
	_ring_material.emission = color


func show_rect(length: float, width: float, duration: float, color: Color) -> void:
	if _disc == null:
		_ready()
	visible = true
	_age = 0.0
	_time_left = duration
	_active = duration > 0.0
	_active_look = false

	var outer := BoxMesh.new()
	outer.size = Vector3(width + 0.3, 0.03, length + 0.3)
	_ring.mesh = outer
	_ring.position = Vector3(0.0, 0.05, -length * 0.5)

	var inner := BoxMesh.new()
	inner.size = Vector3(width, 0.04, length)
	_disc.mesh = inner
	_disc.position = Vector3(0.0, 0.075, -length * 0.5)

	_ring_material.albedo_color = Color(color.r, color.g, color.b, 0.9)
	_ring_material.emission = color
	_disc_material.albedo_color = Color(color.r, color.g, color.b, 0.18)
	_disc_material.emission = color


func set_active_look(active: bool) -> void:
	_active_look = active
	if _ring_material != null:
		_ring_material.emission_energy_multiplier = 2.4 if active else 1.2


func hide_shape() -> void:
	_active = false
	visible = false


func _process(delta: float) -> void:
	if not visible:
		return
	_age += delta
	var pulse: float = 0.5 + 0.5 * sin(_age * 14.0)
	if _active_look:
		_disc_material.albedo_color.a = 0.3 + 0.16 * pulse
	else:
		_disc_material.albedo_color.a = 0.16 + 0.12 * pulse
	if _active:
		_time_left -= delta
		if _time_left <= 0.0:
			hide_shape()


func _make_material() -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.emission_enabled = true
	material.emission_energy_multiplier = 1.2
	return material
