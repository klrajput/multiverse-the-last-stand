class_name BulwarkEnemy
extends Enemy
## Bulwark: slow shielded tank. Damage from the front is heavily reduced;
## flank it and hit from behind for full damage.


func _think(_delta: float) -> void:
	_move_dir = _direction_to_target()
	if _attack_cooldown.is_ready() and target != null:
		if _flat_distance(target.global_position) <= float(config["attack_range"]):
			_move_dir = Vector3.ZERO
			_begin_telegraph(target.global_position, float(config["attack_radius"]), float(config["telegraph_time"]), "melee")


func get_incoming_damage_scale(source: Node, _info: Dictionary) -> float:
	if _dead or not (source is Node3D):
		return 1.0
	var to_source: Vector3 = (source as Node3D).global_position - global_position
	to_source.y = 0.0
	if to_source.length() < 0.001:
		return 1.0
	var facing: Vector3 = -global_transform.basis.z
	facing.y = 0.0
	if facing.length() < 0.001:
		return 1.0
	var half_arc: float = deg_to_rad(float(config.get("shield_front_arc_degrees", 110.0)) * 0.5)
	if facing.normalized().dot(to_source.normalized()) >= cos(half_arc):
		return float(config.get("shield_damage_scale", 0.15))
	return 1.0


func _build_extras(visual: Node3D) -> void:
	var mesh := BoxMesh.new()
	mesh.size = Vector3(_radius * 2.2, _height * 0.68, 0.14)
	ToonFactory.add_mesh(visual, mesh, _warning_color, _warning_color, 0.35, 0.024, Vector3(0.0, _height * 0.55, -(_radius + 0.06)), Vector3.ZERO, ToonFactory.DEFAULT_OUTLINE_COLOR, "Shield")
	var band := BoxMesh.new()
	band.size = Vector3(_radius * 2.24, _height * 0.12, 0.18)
	ToonFactory.add_mesh(visual, band, Color("#F7F4FF"), Color("#F7F4FF"), 0.3, 0.016, Vector3(0.0, _height * 0.62, -(_radius + 0.06)), Vector3.ZERO, ToonFactory.DEFAULT_OUTLINE_COLOR, "ShieldBand")
	var eye_mesh := SphereMesh.new()
	eye_mesh.radius = _radius * 0.22
	eye_mesh.height = _radius * 0.44
	eye_mesh.radial_segments = 12
	eye_mesh.rings = 6
	ToonFactory.add_mesh(visual, eye_mesh, Color("#F7F4FF"), Color("#F7F4FF"), 0.8, 0.016, Vector3(0.0, _height * 0.85, -_radius * 0.8), Vector3.ZERO, ToonFactory.DEFAULT_OUTLINE_COLOR, "Eye")
