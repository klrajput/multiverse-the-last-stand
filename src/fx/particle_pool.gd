class_name ParticlePool
extends Node3D
## Pooled one-shot CPUParticles3D bursts. A burst is reused as soon as it stops
## emitting, so hits never allocate particles at runtime.

var _config: Dictionary = {}
var _particles: Array[CPUParticles3D] = []
var _next: int = 0
var density_scale: float = 1.0


func setup(config: Dictionary) -> void:
	_config = config
	var quad := QuadMesh.new()
	quad.size = Vector2(1.0, 1.0)
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	material.billboard_keep_scale = true
	material.vertex_color_use_as_albedo = true
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	quad.material = material
	for i in int(_config.get("pool_size", 12)):
		var particles := CPUParticles3D.new()
		particles.name = "Burst%d" % i
		particles.mesh = quad
		particles.emitting = false
		particles.one_shot = true
		particles.local_coords = false
		particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(particles)
		_particles.append(particles)


func burst(position: Vector3, color: Color, params: Dictionary) -> CPUParticles3D:
	if _particles.is_empty():
		return null
	var chosen: CPUParticles3D = null
	for i in _particles.size():
		var candidate: CPUParticles3D = _particles[(_next + i) % _particles.size()]
		if not candidate.emitting:
			chosen = candidate
			_next = (_next + i + 1) % _particles.size()
			break
	if chosen == null:
		chosen = _particles[_next]
		_next = (_next + 1) % _particles.size()
	chosen.global_position = position
	chosen.amount = maxi(1, int(round(float(params.get("amount", 12)) * density_scale)))
	chosen.lifetime = float(params.get("lifetime", 0.32))
	chosen.explosiveness = float(params.get("explosiveness", 1.0))
	chosen.randomness = 1.0
	chosen.direction = Vector3.UP
	chosen.spread = float(params.get("spread", 75.0))
	chosen.gravity = _vec3(params.get("gravity", [0.0, -9.0, 0.0]))
	chosen.initial_velocity_min = float(params.get("speed_min", 2.5))
	chosen.initial_velocity_max = float(params.get("speed_max", 5.0))
	var size: float = float(params.get("size", 0.16))
	chosen.scale_amount_min = size * 0.6
	chosen.scale_amount_max = size * 1.2
	chosen.color = color
	chosen.restart()
	chosen.emitting = true
	return chosen


func set_density_scale(scale: float) -> void:
	density_scale = clampf(scale, 0.1, 2.0)


func get_density_scale() -> float:
	return density_scale


func active_count() -> int:
	var count: int = 0
	for particles in _particles:
		if particles.emitting:
			count += 1
	return count


func get_pool_size() -> int:
	return _particles.size()


func get_active_colors() -> Array[Color]:
	var colors: Array[Color] = []
	for particles in _particles:
		if particles.emitting:
			colors.append(particles.color)
	return colors


func _vec3(value: Variant) -> Vector3:
	var array: Array = value
	return Vector3(float(array[0]), float(array[1]), float(array[2]))
