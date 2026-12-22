class_name NeoEarthMap
extends RefCounted
## T08 "Neo Earth" map: night sky with planet, fog, neon skyline, lit towers,
## the arena floor/emblem, neon barriers and two city blocks (with collision).

const SKY_SHADER: Shader = preload("res://assets/shaders/sky.gdshader")
const FONT_TITLE: Font = preload("res://assets/fonts/Bungee-Regular.ttf")
const COLOR_VOID: Color = Color(0.105882, 0.0588235, 0.231373, 1.0)


static func build_environment(root: Node3D, data: Dictionary) -> void:
	var sky_data: Dictionary = data.get("sky", {})
	var environment := Environment.new()
	environment.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_material := ShaderMaterial.new()
	sky_material.shader = SKY_SHADER
	for key in ["top_color", "horizon_color", "bottom_color", "glow_color", "planet_color"]:
		sky_material.set_shader_parameter(key, Color.from_string(String(sky_data.get(key, "#000000")), Color.BLACK))
	var planet: Array = sky_data.get("planet_dir", [-0.36, 0.34, -0.87])
	sky_material.set_shader_parameter("planet_dir", Vector3(float(planet[0]), float(planet[1]), float(planet[2])))
	sky_material.set_shader_parameter("star_density", float(sky_data.get("star_density", 0.9972)))
	sky.sky_material = sky_material
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color.from_string(String(data.get("ambient_color", "#8E7BFF")), Color.PURPLE)
	environment.ambient_light_energy = float(data.get("ambient_energy", 0.5))
	var fog: Dictionary = data.get("fog", {})
	if bool(fog.get("enabled", false)):
		environment.fog_enabled = true
		environment.fog_light_color = Color.from_string(String(fog.get("color", "#241046")), Color.PURPLE)
		environment.fog_density = float(fog.get("density", 0.004))
		environment.fog_sky_affect = 0.0

	var world_env := WorldEnvironment.new()
	world_env.name = "Environment"
	world_env.environment = environment
	root.add_child(world_env)

	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.light_color = Color.from_string(String(data.get("sun_color", "#FFF1E0")), Color.WHITE)
	sun.light_energy = float(data.get("sun_energy", 0.95))
	var rotation: Array = data.get("sun_rotation_degrees", [-48.0, -35.0, 0.0])
	sun.rotation_degrees = Vector3(float(rotation[0]), float(rotation[1]), float(rotation[2]))
	sun.shadow_enabled = true
	var lighting: Dictionary = data.get("lighting", {})
	sun.directional_shadow_max_distance = float(lighting.get("shadow_max_distance", 34.0))
	var shadow_splits: int = int(lighting.get("shadow_splits", 2))
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS if shadow_splits <= 2 else DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	root.add_child(sun)


static func build_arena(root: Node3D, data: Dictionary) -> void:
	var arena := Node3D.new()
	arena.name = "Arena"
	root.add_child(arena)
	var size: Vector3 = _vec3(data.get("size", [40.0, 1.0, 40.0]))
	_build_floor(arena, data, size)
	_build_grid(arena, data, size)
	_build_border(arena, data, size)
	_build_obstacles(arena, data)
	_build_city(arena, data)


static func _build_floor(arena: Node3D, data: Dictionary, size: Vector3) -> void:
	var body := StaticBody3D.new()
	body.name = "Floor"
	body.position = Vector3(0.0, -size.y * 0.5, 0.0)
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collision.shape = shape
	body.add_child(collision)
	var mesh := BoxMesh.new()
	mesh.size = size
	var floor_instance := MeshInstance3D.new()
	floor_instance.name = "FloorMesh"
	floor_instance.mesh = mesh
	floor_instance.material_override = ToonFactory.toon_material(
		Color.from_string(String(data.get("floor_color", "#120A2A")), Color.BLACK),
		Color.BLACK,
		0.0,
		0.0
	)
	body.add_child(floor_instance)
	arena.add_child(body)


static func _unlit_material(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = color
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	return material


static func _build_grid(arena: Node3D, data: Dictionary, size: Vector3) -> void:
	var grid_color: Color = Color.from_string(String(data.get("grid_color", "#19F0D8")), Color.CYAN)
	var material := _unlit_material(grid_color)
	var mesh := ImmediateMesh.new()
	mesh.surface_begin(Mesh.PRIMITIVE_LINES, material)
	var half_x: float = size.x * 0.5
	var half_z: float = size.z * 0.5
	var spacing: float = float(data.get("grid_spacing", 2.5))
	var y: float = float(data.get("grid_y", 0.02)) + 0.02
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

	# Center emblem: two glowing rings.
	var emblem := Node3D.new()
	emblem.name = "Emblem"
	arena.add_child(emblem)
	var ring_color: Color = Color.from_string(String(data.get("border_color", "#FF2E88")), Color.MAGENTA)
	var rings: Array[Dictionary] = [
		{"inner": 3.25, "outer": 3.45, "color": grid_color, "y": 0.04},
		{"inner": 3.75, "outer": 3.85, "color": Color(ring_color, 0.8), "y": 0.038},
		{"inner": 8.6, "outer": 8.7, "color": Color(ring_color, 0.35), "y": 0.036},
	]
	for entry: Dictionary in rings:
		var torus := TorusMesh.new()
		torus.inner_radius = float(entry["inner"])
		torus.outer_radius = float(entry["outer"])
		torus.rings = 48
		torus.ring_segments = 6
		var instance := MeshInstance3D.new()
		instance.mesh = torus
		instance.material_override = _unlit_material(entry["color"])
		instance.position = Vector3(0.0, float(entry["y"]), 0.0)
		instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		emblem.add_child(instance)


static func _build_border(arena: Node3D, data: Dictionary, size: Vector3) -> void:
	var border := Node3D.new()
	border.name = "Border"
	arena.add_child(border)
	var width: float = float(data.get("border_width", 0.25))
	var height: float = float(data.get("border_height", 0.1))
	var material := _unlit_material(Color.from_string(String(data.get("border_color", "#FF2E88")), Color.MAGENTA))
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
	# Corner posts with neon caps.
	var neon: Color = Color.from_string(String(data.get("grid_color", "#19F0D8")), Color.CYAN)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var post := ToonFactory.add_mesh(
				border,
				_box_mesh(Vector3(0.8, 0.9, 0.8)),
				Color.from_string(String(data.get("obstacle_color", "#2A1A56")), Color.BLACK),
				neon,
				0.05,
				0.045,
				Vector3(half_x * sx, 0.45, half_z * sz)
			)
			post.name = "Post"
			post.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var cap := MeshInstance3D.new()
			cap.name = "NeonCap"
			cap.mesh = _box_mesh(Vector3(0.9, 0.12, 0.9))
			cap.material_override = _unlit_material(neon)
			cap.position = Vector3(half_x * sx, 0.96, half_z * sz)
			cap.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			border.add_child(cap)


static func _build_obstacles(arena: Node3D, data: Dictionary) -> void:
	var obstacles: Array = data.get("obstacles", [])
	if obstacles.is_empty():
		return
	var group := Node3D.new()
	group.name = "Obstacles"
	arena.add_child(group)
	var obstacle_color: Color = Color.from_string(String(data.get("obstacle_color", "#2A1A56")), Color.BLACK)
	var neon: Color = Color.from_string(String(data.get("grid_color", "#19F0D8")), Color.CYAN)
	var city: Dictionary = data.get("city", {})
	for entry: Dictionary in obstacles:
		var body := StaticBody3D.new()
		body.name = String(entry["name"])
		body.position = _vec3(entry["position"])
		var dims: Vector3 = _vec3(entry["size"])
		var collision := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = dims
		collision.shape = shape
		body.add_child(collision)
		var kind: String = String(entry.get("kind", "building"))
		if kind == "barrier":
			ToonFactory.add_mesh(body, _box_mesh(dims), obstacle_color, neon, 0.04, 0.05, Vector3.ZERO, Vector3.ZERO, ToonFactory.DEFAULT_OUTLINE_COLOR, "Base")
			var cap := MeshInstance3D.new()
			cap.name = "NeonTop"
			cap.mesh = _box_mesh(Vector3(dims.x + 0.08, 0.1, dims.z + 0.08))
			cap.material_override = _unlit_material(neon)
			cap.position = Vector3(0.0, dims.y * 0.5 + 0.03, 0.0)
			cap.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			body.add_child(cap)
		else:
			var block_city: Dictionary = city.duplicate()
			block_city["window_emission"] = float(city.get("window_emission", 1.45)) * 0.65
			_add_building_visual(body, dims, Vector3.ZERO, String(entry["name"]), float(entry.get("seed", 0)), block_city, Vector2(4.0, 4.0))
		group.add_child(body)


static func _build_city(arena: Node3D, data: Dictionary) -> void:
	var city_data: Dictionary = data.get("city", {})
	var city := Node3D.new()
	city.name = "City"
	arena.add_child(city)

	var ground_size: float = float(city_data.get("ground_size", 260.0))
	var ground := ToonFactory.add_mesh(
		city,
		_box_mesh(Vector3(ground_size, 0.12, ground_size)),
		Color.from_string(String(city_data.get("ground_color", "#140B2E")), Color.BLACK),
		Color.from_string(String(data.get("grid_color", "#19F0D8")), Color.CYAN),
		0.02,
		0.0,
		Vector3(0.0, -0.09, 0.0),
		Vector3.ZERO,
		ToonFactory.DEFAULT_OUTLINE_COLOR,
		"CityGround"
	)
	ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	for entry: Dictionary in city_data.get("buildings", []):
		var dims: Vector3 = _vec3(entry["size"])
		var position: Vector3 = _vec3(entry["position"])
		# Background city blocks never cast shadows: only gameplay bodies and arena
		# cover do, which keeps the shadow pass small (T15 profile).
		_add_building_visual(city, dims, position, String(entry["name"]), float(entry.get("seed", 0)), city_data, Vector2.ZERO, false)

	for entry: Dictionary in city_data.get("neon", []):
		var neon_mesh := MeshInstance3D.new()
		var mesh := _box_mesh(_vec3(entry["size"]))
		neon_mesh.mesh = mesh
		neon_mesh.material_override = _unlit_material(Color.from_string(String(entry["color"]), Color.WHITE))
		neon_mesh.position = _vec3(entry["position"])
		neon_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		city.add_child(neon_mesh)

	var sign_index: int = 0
	for entry: Dictionary in city_data.get("signs", []):
		var label := Label3D.new()
		label.name = "Sign%d" % sign_index
		sign_index += 1
		label.text = String(entry["text"])
		label.font = FONT_TITLE
		label.font_size = int(entry.get("font_size", 96))
		label.pixel_size = float(entry.get("pixel_size", 0.03))
		label.modulate = Color.from_string(String(entry.get("color", "#19F0D8")), Color.CYAN)
		label.outline_modulate = Color.from_string(String(entry.get("outline_color", "#1B0F3B")), COLOR_VOID)
		label.outline_size = int(entry.get("outline_size", 12))
		label.shaded = false
		label.double_sided = false
		label.no_depth_test = false
		label.position = _vec3(entry["position"])
		label.rotation.y = float(entry.get("rotation_y", 0.0))
		city.add_child(label)


static func _add_building_visual(parent: Node3D, dims: Vector3, position: Vector3, node_name: String, seed_value: float, city: Dictionary, grid_override: Vector2 = Vector2.ZERO, cast_shadow: bool = true) -> void:
	var mesh_instance := MeshInstance3D.new()
	mesh_instance.name = node_name
	if not cast_shadow:
		mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mesh := BoxMesh.new()
	mesh.size = dims
	mesh_instance.mesh = mesh
	var windows: Array = city.get("window_colors", [])
	var window_colors: Array[Color] = []
	for hex in windows:
		window_colors.append(Color.from_string(String(hex), Color.WHITE))
	var grid := Vector2(clampf(round(dims.x / 2.2), 2.0, 9.0), clampf(round(dims.y / 1.8), 3.0, 18.0))
	if grid_override != Vector2.ZERO:
		grid = grid_override
	mesh_instance.material_override = ToonFactory.building_material(
		Color.from_string(String(city.get("wall_color", "#1D103F")), Color.BLACK),
		window_colors,
		float(city.get("window_emission", 1.45)),
		grid,
		seed_value,
		float(city.get("window_lit_ratio", 0.42))
	)
	mesh_instance.position = position
	ToonFactory.add_outline_child(
		mesh_instance,
		float(city.get("outline_width", 0.06)),
		Color.from_string(String(city.get("outline_color", "#0A0518")), Color.BLACK)
	)
	parent.add_child(mesh_instance)


static func _box_mesh(size: Vector3) -> BoxMesh:
	var mesh := BoxMesh.new()
	mesh.size = size
	return mesh


static func _vec3(value: Variant) -> Vector3:
	var array: Array = value
	return Vector3(float(array[0]), float(array[1]), float(array[2]))
