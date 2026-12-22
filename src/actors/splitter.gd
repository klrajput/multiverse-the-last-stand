class_name SplitterEnemy
extends Enemy
## Splitter: melee enemy that splits into two smaller copies the first time it dies.

var is_child: bool = false


func _configure() -> void:
	if is_child:
		config = config.duplicate()
		config["hp"] = float(config["child_hp"])
		config["move_speed"] = float(config["child_move_speed"])
		config["damage"] = float(config["child_damage"])
		config["attack_radius"] = float(config["attack_radius"]) * float(config["child_scale"])
		config["attack_range"] = float(config["attack_range"]) * float(config["child_scale"])
	super._configure()
	if is_child:
		var scale_factor: float = float(config["child_scale"])
		_radius *= scale_factor
		_height *= scale_factor


func _think(_delta: float) -> void:
	_move_dir = _direction_to_target()
	if _attack_cooldown.is_ready() and target != null:
		if _flat_distance(target.global_position) <= float(config["attack_range"]):
			_move_dir = Vector3.ZERO
			_begin_telegraph(target.global_position, float(config["attack_radius"]), float(config["telegraph_time"]), "melee")


func _on_died() -> void:
	if not is_child:
		_spawn_children()
	super._on_died()


func _spawn_children() -> void:
	var parent := get_parent()
	if parent == null:
		return
	var max_alive: int = int(_global_config.get("max_alive", 30))
	var alive: int = 0
	var tree := get_tree()
	if tree != null:
		alive = tree.get_nodes_in_group("enemies").size()
	var count: int = int(config.get("child_count", 2))
	var spread: float = float(config.get("child_spawn_spread", 1.0))
	var side: Vector3 = global_transform.basis.x
	for i in range(count):
		if alive + 1 > max_alive:
			break
		var child: SplitterEnemy = SplitterEnemy.new()
		child.enemy_type = enemy_type
		child.is_child = true
		child.target = target
		child.hero_target = hero_target
		parent.add_child(child)
		var offset: float = spread * (float(i) - float(count - 1) * 0.5)
		child.global_position = global_position + side * offset
		alive += 1


func _build_extras(visual: Node3D) -> void:
	var mesh := SphereMesh.new()
	mesh.radius = _radius * 0.45
	mesh.height = _radius * 0.9
	mesh.radial_segments = 12
	mesh.rings = 6
	ToonFactory.add_mesh(visual, mesh, _warning_color, _warning_color, 0.9, 0.018, Vector3(_radius * 0.7, _height * 0.55, 0.0), Vector3.ZERO, ToonFactory.DEFAULT_OUTLINE_COLOR, "Blob")
	var mesh_b := SphereMesh.new()
	mesh_b.radius = _radius * 0.34
	mesh_b.height = _radius * 0.68
	mesh_b.radial_segments = 12
	mesh_b.rings = 6
	ToonFactory.add_mesh(visual, mesh_b, _warning_color, _warning_color, 0.9, 0.018, Vector3(-_radius * 0.65, _height * 0.72, 0.0), Vector3.ZERO, ToonFactory.DEFAULT_OUTLINE_COLOR, "BlobB")
