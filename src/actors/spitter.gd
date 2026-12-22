class_name SpitterEnemy
extends Enemy
## Spitter: ranged. Keeps its distance, strafes, and calls down a telegraphed shot
## at the hero's position.

var _strafe_sign: float = 1.0


func _ready() -> void:
	super._ready()
	_strafe_sign = -1.0 if randf() < 0.5 else 1.0


func _think(_delta: float) -> void:
	if target == null:
		return
	var to_target: Vector3 = _direction_to_target()
	var distance: float = _flat_distance(target.global_position)
	if _attack_cooldown.is_ready() and distance <= float(config["attack_range"]):
		_move_dir = Vector3.ZERO
		_begin_telegraph(target.global_position, float(config["attack_radius"]), float(config["telegraph_time"]), "ranged")
		return
	if distance < float(config["preferred_distance_min"]):
		_move_dir = -to_target
	elif distance > float(config["preferred_distance_max"]):
		_move_dir = to_target
	else:
		var side := Vector3(-to_target.z, 0.0, to_target.x) * _strafe_sign
		_move_dir = side * float(config.get("strafe_speed_factor", 0.5))


func _build_extras(visual: Node3D) -> void:
	var mesh := SphereMesh.new()
	mesh.radius = _radius * 0.55
	mesh.height = _radius * 1.1
	mesh.radial_segments = 14
	mesh.rings = 8
	ToonFactory.add_mesh(visual, mesh, _warning_color, _warning_color, 1.2, 0.02, Vector3(0.0, _height + 0.2, 0.0), Vector3.ZERO, ToonFactory.DEFAULT_OUTLINE_COLOR, "Orb")
	var snout := BoxMesh.new()
	snout.size = Vector3(_radius * 0.5, _radius * 0.35, _radius * 0.7)
	ToonFactory.add_mesh(visual, snout, _warning_color, _warning_color, 0.7, 0.016, Vector3(0.0, _height * 0.8, -_radius * 0.9), Vector3.ZERO, ToonFactory.DEFAULT_OUTLINE_COLOR, "Snout")
