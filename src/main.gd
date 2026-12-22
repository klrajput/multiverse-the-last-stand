extends Node3D
## Boot scene: builds the arena, hero, camera, HUD, feedback and Survival mode in code.

const ARENA_DATA_PATH: String = "res://data/arena.json"
const PLAYER_DATA_PATH: String = "res://data/player.json"
const FEEL_DATA_PATH: String = "res://data/feel.json"

var _feel: Dictionary = {}
var _arena_data: Dictionary = {}
var _hero: Hero
var _camera_rig: ThirdPersonCamera
var _hud: Hud
var _keyboard_provider: KeyboardMouseProvider
var _touch_provider: TouchProvider
var _audio: AudioManager
var _particle_pool: ParticlePool
var _screen_crack: ScreenCrack
var _settings_panel: SettingsPanel
var _survival: SurvivalMode
var _enemies_root: Node3D
var _run_options: Dictionary = {}
var _hero_picker: HeroPicker
var _run_started: bool = false
var _requested_hero: String = ""
var _hitstop_end_ms: int = 0
var _slowmo_end_ms: int = 0


func _ready() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	_run_options = {"daily": args.has("--daily")}
	for argument in args:
		if argument.begins_with("--hero="):
			_requested_hero = argument.trim_prefix("--hero=")
	_arena_data = _load_json(ARENA_DATA_PATH, "arena")
	_feel = _load_json(FEEL_DATA_PATH, "feel")
	_build_environment(_arena_data)
	_build_arena(_arena_data)
	_build_input()
	_build_feedback()
	EventBus.instance.damage_dealt.connect(_on_damage_dealt)
	EventBus.instance.ability_used.connect(_on_ability_used)
	EventBus.instance.game_finished.connect(_on_game_finished)
	EventBus.instance.game_restarted.connect(_on_game_restarted)
	EventBus.instance.draft_opened.connect(_on_draft_opened)
	EventBus.instance.draft_closed.connect(_on_draft_closed)
	if _requested_hero != "":
		_start_run(_requested_hero)
	elif DisplayServer.get_name() == "headless":
		_start_run("volt")
	else:
		_build_hero_picker()


func _physics_process(delta: float) -> void:
	var command: InputCommand = _poll_command(delta)
	if command == null:
		return
	if _hero == null or _camera_rig == null:
		if _hero_picker != null and _hero_picker.is_open():
			_hero_picker.handle_command(command)
		return
	if command.pause and _settings_panel != null:
		_toggle_settings()
		return
	if _settings_panel != null and _settings_panel.is_open():
		_hero.apply_command(InputCommand.new())
		return
	if _survival != null:
		_survival.handle_ui_command(command)
		if not _survival.accepts_input():
			_camera_rig.apply_look(Vector2.ZERO)
			_hero.camera_yaw = _camera_rig.yaw
			_hero.apply_command(InputCommand.new())
			return
	_camera_rig.apply_look(command.look)
	_hero.camera_yaw = _camera_rig.yaw
	_hero.apply_command(command)


func _poll_command(delta: float) -> InputCommand:
	if _touch_provider != null:
		return _touch_provider.poll(delta)
	if _keyboard_provider != null:
		return _keyboard_provider.poll(delta)
	return null


func _build_hero_picker() -> void:
	_hero_picker = HeroPicker.new()
	_hero_picker.name = "HeroPicker"
	add_child(_hero_picker)
	_hero_picker.hero_selected.connect(_start_run)
	_hero_picker.open()
	if _keyboard_provider != null:
		_keyboard_provider.release_mouse()


func _start_run(selected_hero: String) -> void:
	if _run_started:
		return
	_run_started = true
	if _hero_picker != null:
		_hero_picker.hide_picker()
	_build_hero(selected_hero)
	_build_camera()
	_build_hud()
	_build_survival()
	if _keyboard_provider != null:
		_keyboard_provider.capture_mouse()


func _build_hero(selected_hero: String) -> void:
	_hero = Hero.new()
	_hero.hero_id = selected_hero
	_hero.name = "Hero"
	add_child(_hero)


func _build_camera() -> void:
	_camera_rig = ThirdPersonCamera.new()
	_camera_rig.name = "CameraRig"
	add_child(_camera_rig)
	_camera_rig.set_target(_hero)


func _build_hud() -> void:
	_hud = Hud.new()
	_hud.name = "Hud"
	add_child(_hud)
	_hud.bind(_hero, null, _camera_rig.get_camera())


func _build_survival() -> void:
	_enemies_root = Node3D.new()
	_enemies_root.name = "Enemies"
	add_child(_enemies_root)
	_survival = SurvivalMode.new()
	_survival.name = "Survival"
	add_child(_survival)
	_survival.setup(_hero, _enemies_root, _arena_data, {}, _run_options)
	_hud.set_survival(_survival)


func _build_feedback() -> void:
	_audio = AudioManager.new()
	_audio.name = "AudioManager"
	add_child(_audio)
	_particle_pool = ParticlePool.new()
	_particle_pool.name = "Particles"
	add_child(_particle_pool)
	_particle_pool.setup(_feel.get("particles", {}))
	var overlay := CanvasLayer.new()
	overlay.name = "OverlayLayer"
	overlay.layer = 20
	add_child(overlay)
	_screen_crack = ScreenCrack.new()
	_screen_crack.name = "ScreenCrack"
	overlay.add_child(_screen_crack)
	_settings_panel = SettingsPanel.new()
	_settings_panel.name = "SettingsPanel"
	add_child(_settings_panel)


func _toggle_settings() -> void:
	if _settings_panel == null:
		return
	_settings_panel.toggle()
	if _keyboard_provider != null:
		if _settings_panel.is_open():
			_keyboard_provider.release_mouse()
		else:
			_keyboard_provider.capture_mouse()


func _process(_delta: float) -> void:
	_apply_time_scale()


func _exit_tree() -> void:
	Engine.time_scale = 1.0


func _apply_time_scale() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var now: int = Time.get_ticks_msec()
	var desired: float = 1.0
	if now < _hitstop_end_ms:
		desired = minf(desired, float(_feel.get("hitstop_scale", 0.05)))
	if now < _slowmo_end_ms:
		desired = minf(desired, float(_feel.get("slowmo_scale", 0.35)))
	if not is_equal_approx(Engine.time_scale, desired):
		Engine.time_scale = desired


func _on_damage_dealt(_target: Node, _amount: float, info: Dictionary) -> void:
	var heavy: bool = float(info.get("hitstop", 0.0)) >= float(_feel.get("hitstop_heavy", 0.065))
	if _particle_pool != null:
		var source: Variant = info.get("source")
		var color: Color = Color.from_string(String(_feel.get("particle_default_color", "#FFE500")), Color.YELLOW)
		if source is Hero:
			color = (source as Hero).get_color()
		elif source is Node and (source as Node).has_method("get_color"):
			color = (source as Node).get_color()
		var particle_config: Dictionary = _feel.get("particles", {})
		var params: Dictionary = particle_config.get("heavy" if heavy else "light", {})
		if not params.is_empty():
			var burst_position: Vector3 = info.get("position", Vector3.ZERO) + Vector3(0.0, 1.0, 0.0)
			_particle_pool.burst(burst_position, color, params)
	if _camera_rig != null:
		var shake: Dictionary = _feel.get("camera_shake", {})
		if heavy:
			_camera_rig.apply_shake(float(shake.get("hit_heavy", 0.55)), float(shake.get("heavy_duration", 0.18)))
		else:
			_camera_rig.apply_shake(float(shake.get("hit_light", 0.3)), float(shake.get("hit_duration", 0.12)))
	var hitstop: float = float(info.get("hitstop", 0.0))
	if hitstop <= 0.0 or DisplayServer.get_name() == "headless":
		return
	_hitstop_end_ms = maxi(_hitstop_end_ms, Time.get_ticks_msec() + int(hitstop * 1000.0))
	_apply_time_scale()


func _on_game_finished(_victory: bool) -> void:
	if _keyboard_provider != null:
		_keyboard_provider.release_mouse()


func _on_draft_opened() -> void:
	if _keyboard_provider != null:
		_keyboard_provider.release_mouse()


func _on_draft_closed() -> void:
	if _keyboard_provider != null and (_settings_panel == null or not _settings_panel.is_open()):
		_keyboard_provider.capture_mouse()


func _on_game_restarted() -> void:
	if _keyboard_provider != null and (_settings_panel == null or not _settings_panel.is_open()):
		_keyboard_provider.capture_mouse()


func _on_ability_used(_hero: Node, slot: String) -> void:
	if slot != "ultimate":
		return
	if _screen_crack != null:
		_screen_crack.trigger()
	if _camera_rig != null:
		var shake: Dictionary = _feel.get("camera_shake", {})
		_camera_rig.apply_shake(float(shake.get("ultimate", 0.9)), float(shake.get("ultimate_duration", 0.45)))
	if DisplayServer.get_name() != "headless":
		_slowmo_end_ms = maxi(_slowmo_end_ms, Time.get_ticks_msec() + int(float(_feel.get("slowmo_duration", 0.6)) * 1000.0))
		_apply_time_scale()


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
