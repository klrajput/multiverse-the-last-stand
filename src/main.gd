extends Node3D
## Boot scene for T00: builds the flat test arena in code, tuned by data/arena.json.

const ARENA_DATA_PATH: String = "res://data/arena.json"


func _ready() -> void:
	var data: Dictionary = _load_arena_data()
	_build_environment(data)
	_build_arena(data)
	_build_camera(data)


func _load_arena_data() -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(ARENA_DATA_PATH))
	if parsed is Dictionary:
		return parsed
	push_error("main: failed to parse %s" % ARENA_DATA_PATH)
	return {}


func _build_environment(data: Dictionary) -> void:
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = _color(data, "background_color")
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = _color(data, "ambient_color")
	environment.ambient_light_energy = float(data["ambient_energy"])

	var world_environment := WorldEnvironment.new()
	world_environment.name = "Environment"
	world_environment.environment = environment
	add_child(world_environment)

	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.light_color = _color(data, "sun_color")
	sun.light_energy = float(data["sun_energy"])
	var rotation: Array = data["sun_rotation_degrees"]
	sun.rotation_degrees = Vector3(float(rotation[0]), float(rotation[1]), float(rotation[2]))
	sun.shadow_enabled = true
	add_child(sun)


func _build_arena(data: Dictionary) -> void:
	var arena := Node3D.new()
	arena.name = "Arena"
	add_child(arena)
	var size: Vector3 = _vec3(data["size"])
	_build_floor(arena, data, size)
	_build_grid(arena, data, size)
	_build_border(arena, data, size)


func _build_floor(arena: Node3D, data: Dictionary, size: Vector3) -> void:
	var body := StaticBody3D.new()
	body.name = "Floor"
	body.position = Vector3(0.0, -size.y * 0.5, 0.0)

	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collision.shape = shape
	body.add_child(collision)

	var mesh_instance := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh_instance.mesh = mesh
	var material := StandardMaterial3D.new()
	material.albedo_color = _color(data, "floor_color")
	material.roughness = float(data["floor_roughness"])
	mesh_instance.material_override = material
	body.add_child(mesh_instance)
	arena.add_child(body)


func _build_grid(arena: Node3D, data: Dictionary, size: Vector3) -> void:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = _color(data, "grid_color")

	var mesh := ImmediateMesh.new()
	mesh.surface_begin(Mesh.PRIMITIVE_LINES, material)
	var half_x: float = size.x * 0.5
	var half_z: float = size.z * 0.5
	var spacing: float = float(data["grid_spacing"])
	var y: float = float(data["grid_y"])
	var x: float = -half_x
	while x <= half_x + 0.001:
		mesh.surface_add_vertex(Vector3(x, y, -half_z))
		mesh.surface_add_vertex(Vector3(x, y, half_z))
		x += spacing
	var z: float = -half_z
	while z <= half_z + 0.001:
		mesh.surface_add_vertex(Vector3(-half_x, y, z))
		mesh.surface_add_vertex(Vector3(half_x, y, z))
		z += spacing
	mesh.surface_end()

	var grid := MeshInstance3D.new()
	grid.name = "Grid"
	grid.mesh = mesh
	grid.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	arena.add_child(grid)


func _build_border(arena: Node3D, data: Dictionary, size: Vector3) -> void:
	var border := Node3D.new()
	border.name = "Border"
	arena.add_child(border)
	var width: float = float(data["border_width"])
	var height: float = float(data["border_height"])
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = _color(data, "border_color")
	var half_x: float = size.x * 0.5
	var half_z: float = size.z * 0.5
	var strips: Array[Dictionary] = [
		{"name": "North", "size": Vector3(size.x, height, width), "pos": Vector3(0.0, height * 0.5, -(half_z - width * 0.5))},
		{"name": "South", "size": Vector3(size.x, height, width), "pos": Vector3(0.0, height * 0.5, half_z - width * 0.5)},
		{"name": "West", "size": Vector3(width, height, size.z), "pos": Vector3(-(half_x - width * 0.5), height * 0.5, 0.0)},
		{"name": "East", "size": Vector3(width, height, size.z), "pos": Vector3(half_x - width * 0.5, height * 0.5, 0.0)},
	]
	for strip: Dictionary in strips:
		var mesh_instance := MeshInstance3D.new()
		mesh_instance.name = String(strip["name"])
		var mesh := BoxMesh.new()
		mesh.size = strip["size"]
		mesh_instance.mesh = mesh
		mesh_instance.material_override = material
		mesh_instance.position = strip["pos"]
		mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		border.add_child(mesh_instance)


func _build_camera(data: Dictionary) -> void:
	var camera := Camera3D.new()
	camera.name = "Camera"
	camera.fov = float(data["camera_fov"])
	camera.position = _vec3(data["camera_position"])
	add_child(camera)
	camera.look_at(_vec3(data["camera_target"]), Vector3.UP)
	camera.current = true


func _color(data: Dictionary, key: String) -> Color:
	return Color.from_string(String(data.get(key, "")), Color.MAGENTA)


func _vec3(value: Variant) -> Vector3:
	var array: Array = value
	return Vector3(float(array[0]), float(array[1]), float(array[2]))
