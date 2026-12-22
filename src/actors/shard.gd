class_name ShardEnemy
extends Enemy
## Shard: fast rusher. Runs at the hero and lunges with a short telegraphed strike.


func _think(_delta: float) -> void:
	_move_dir = _direction_to_target()
	if _attack_cooldown.is_ready() and target != null:
		if _flat_distance(target.global_position) <= float(config["attack_range"]):
			_move_dir = Vector3.ZERO
			_begin_telegraph(target.global_position, float(config["attack_radius"]), float(config["telegraph_time"]), "melee")


func _build_extras(visual: Node3D) -> void:
	var mesh := SphereMesh.new()
	mesh.radius = _radius * 0.32
	mesh.height = _radius * 0.64
	mesh.radial_segments = 12
	mesh.rings = 6
	ToonFactory.add_mesh(visual, mesh, _warning_color, _warning_color, 1.1, 0.018, Vector3(0.0, _height * 0.78, -_radius * 0.85), Vector3.ZERO, ToonFactory.DEFAULT_OUTLINE_COLOR, "Eye")
	# Top fin for a sharper rusher silhouette.
	var fin := PrismMesh.new()
	fin.size = Vector3(_radius * 0.5, _height * 0.5, _radius * 0.9)
	ToonFactory.add_mesh(visual, fin, _warning_color, _warning_color, 0.5, 0.018, Vector3(0.0, _height * 0.95, _radius * 0.1), Vector3.ZERO, ToonFactory.DEFAULT_OUTLINE_COLOR, "Fin")
