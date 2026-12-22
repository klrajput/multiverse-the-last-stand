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
	var eye := MeshInstance3D.new()
	eye.name = "Eye"
	var mesh := SphereMesh.new()
	mesh.radius = _radius * 0.3
	mesh.height = _radius * 0.6
	eye.mesh = mesh
	eye.position = Vector3(0.0, _height * 0.78, -_radius * 0.85)
	eye.material_override = _make_accent_material(_warning_color, 0.7)
	visual.add_child(eye)
