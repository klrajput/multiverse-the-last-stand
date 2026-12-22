extends "res://tests/suite.gd"
## T00/T01 checks: project settings, input map, arena data, boot scene builds.

const REQUIRED_ACTIONS: Array[String] = [
	"move_forward", "move_back", "move_left", "move_right",
	"attack", "ability_1", "ability_2", "ultimate", "jump", "dodge", "pause",
	"collection", "choice_1", "choice_2", "choice_3",
]


func test_project_settings() -> void:
	check_eq(ProjectSettings.get_setting("application/run/main_scene"), "res://scenes/main.tscn", "main scene path")
	check_eq(ProjectSettings.get_setting("rendering/renderer/rendering_method"), "mobile", "mobile renderer")
	check_eq(ProjectSettings.get_setting("display/window/handheld/orientation"), 0, "landscape orientation")
	check_eq(ProjectSettings.get_setting("display/window/size/viewport_width"), 1280, "viewport width")
	check_eq(ProjectSettings.get_setting("display/window/size/viewport_height"), 720, "viewport height")


func test_input_map() -> void:
	for action in REQUIRED_ACTIONS:
		check(InputMap.has_action(action), "input action exists: " + action)
		check(not InputMap.action_get_events(action).is_empty(), "input action has events: " + action)


func test_arena_data() -> void:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/arena.json"))
	check(parsed is Dictionary, "data/arena.json parses to a dictionary")
	if parsed is Dictionary:
		for key in ["size", "grid_spacing", "camera_position", "camera_target", "obstacles"]:
			check(parsed.has(key), "data/arena.json has key: " + key)


func test_main_scene_builds() -> void:
	var packed: PackedScene = load("res://scenes/main.tscn")
	check(packed != null, "main scene loads")
	if packed == null:
		return
	var main: Node = packed.instantiate()
	_tree().root.add_child(main)
	await _tree().process_frame
	for path in ["Arena/Floor", "Arena/Grid", "Arena/Border", "Arena/Obstacles/WallWest", "Arena/Obstacles/BlockA", "Hero", "CameraRig", "CameraRig/Camera3D", "Environment", "Survival", "Survival/ResultOverlay", "Survival/UpgradeDraft", "Survival/CollectionPanel", "Enemies", "Hud", "AudioManager", "Particles", "OverlayLayer/ScreenCrack", "SettingsPanel", "KeyboardMouseProvider"]:
		check(main.get_node_or_null(path) != null, "node exists: " + path)
	var hero := main.get_node_or_null("Hero") as Hero
	if hero != null:
		for _i in 12:
			await _tree().physics_frame
		check(hero.is_on_floor(), "hero settles on the arena floor")
	main.queue_free()
	await _tree().process_frame


func test_main_scene_moves_hero_from_input() -> void:
	var packed: PackedScene = load("res://scenes/main.tscn")
	var main: Node = packed.instantiate()
	_tree().root.add_child(main)
	for _i in 12:
		await _tree().physics_frame
	var hero := main.get_node_or_null("Hero") as Hero
	check(hero != null, "hero exists for input wiring test")
	if hero == null:
		main.queue_free()
		return
	var start_z: float = hero.global_position.z
	Input.action_press("move_forward")
	for _i in 20:
		await _tree().physics_frame
	Input.action_release("move_forward")
	check(hero.global_position.z < start_z - 0.5, "W key moves hero through main input wiring")
	main.queue_free()
	await _tree().process_frame
