extends Node3D
## Boot scene: builds the test arena, hero, camera and input provider in code.

const ARENA_DATA_PATH: String = "res://data/arena.json"
const PLAYER_DATA_PATH: String = "res://data/player.json"

var _hero: Hero
var _dummy: TrainingDummy
var _camera_rig: ThirdPersonCamera
var _hud: Hud
var _keyboard_provider: KeyboardMouseProvider
var _touch_provider: TouchProvider
var _hitstop_end_ms: int = 0


func _ready() -> void:
	var arena_data: Dictionary = _load_json(ARENA_DATA_PATH, "arena")
	_build_environment(arena_data)
	_build_arena(arena_data)
	_build_hero()
	_build_dummy()
	_build_camera()
	_build_input()
	_build_hud()
	EventBus.instance.damage_dealt.connect(_on_damage_dealt)


func _physics_process(delta: float) -> void:
	if _hero == null or _camera_rig == null:
		return
	var command: InputCommand
	if _touch_provider != null:
		command = _touch_provider.poll(delta)
	elif _keyboard_provider != null:
		command = _keyboard_provider.poll(delta)
	else:
		return
	_camera_rig.apply_look(command.look)
	_hero.camera_yaw = _camera_rig.yaw
	_hero.apply_command(command)


func _build_hero() -> void:
	_hero = Hero.new()
	_hero.name = "Hero"
	add_child(_hero)


func _build_dummy() -> void:
	_dummy = TrainingDummy.new()
	_dummy.name = "TrainingDummy"
	add_child(_dummy)


func _build_camera() -> void:
	_camera_rig = ThirdPersonCamera.new()
	_camera_rig.name = "CameraRig"
	add_child(_camera_rig)
	_camera_rig.set_target(_hero)


func _build_hud() -> void:
	_hud = Hud.new()
	_hud.name = "Hud"
	add_child(_hud)
	_hud.bind(_hero, _dummy, _camera_rig.get_camera())


func _process(_delta: float) -> void:
	if Engine.time_scale < 1.0 and Time.get_ticks_msec() >= _hitstop_end_ms:
		Engine.time_scale = 1.0


func _exit_tree() -> void:
	Engine.time_scale = 1.0


func _on_damage_dealt(_target: Node, _amount: float, info: Dictionary) -> void:
	var hitstop: float = float(info.get("hitstop", 0.0))
	if hitstop <= 0.0 or DisplayServer.get_name() == "headless":
		return
	Engine.time_scale = 0.05
	_hitstop_end_ms = maxi(_hitstop_end_ms, Time.get_ticks_msec() + int(hitstop * 1000.0))


func _build_input() -> void:
	if DisplayServer.is_touchscreen_available() or OS.has_feature("mobile"):
		var layer := CanvasLayer.new()
		layer.name = "TouchLayer"
		layer.layer = 10
		add_child(layer)
		_touch_provider = TouchProvider.new()
		_touch_provider.name = "TouchProvider"
		layer.add_child(_touch_provider)
	else:
		_keyboard_provider = KeyboardMouseProvider.new()
		_keyboard_provider.name = "KeyboardMouseProvider"
		add_child(_keyboard_provider)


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
	_build_obstacles(arena, data)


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


func _build_obstacles(arena: Node3D, data: Dictionary) -> void:
	var obstacles: Array = data.get("obstacles", [])
	if obstacles.is_empty():
		return
	var group := Node3D.new()
	group.name = "Obstacles"
	arena.add_child(group)
	var material := StandardMaterial3D.new()
	material.albedo_color = _color(data, "obstacle_color")
	material.roughness = float(data["obstacle_roughness"])
	for entry: Dictionary in obstacles:
		var body := StaticBody3D.new()
		body.name = String(entry["name"])
		body.position = _vec3(entry["position"])
		var collision := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = _vec3(entry["size"])
		collision.shape = shape
		body.add_child(collision)
		var mesh_instance := MeshInstance3D.new()
		var mesh := BoxMesh.new()
		mesh.size = _vec3(entry["size"])
		mesh_instance.mesh = mesh
		mesh_instance.material_override = material
		body.add_child(mesh_instance)
		group.add_child(body)


func _load_json(path: String, label: String) -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if parsed is Dictionary:
		return parsed
	push_error("main: failed to parse %s data at %s" % [label, path])
	return {}


func _color(data: Dictionary, key: String) -> Color:
	return Color.from_string(String(data.get(key, "")), Color.MAGENTA)


func _vec3(value: Variant) -> Vector3:
	var array: Array = value
	return Vector3(float(array[0]), float(array[1]), float(array[2]))
