extends "res://tests/suite.gd"
## T00 checks: project settings, input map, arena data, boot scene builds.

const REQUIRED_ACTIONS: Array[String] = [
	"move_forward", "move_back", "move_left", "move_right",
	"attack", "ability_1", "ability_2", "ultimate", "jump", "dodge", "pause",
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
		for key in ["size", "grid_spacing", "camera_position", "camera_target"]:
			check(parsed.has(key), "data/arena.json has key: " + key)


func test_main_scene_builds() -> void:
	var packed: PackedScene = load("res://scenes/main.tscn")
	check(packed != null, "main scene loads")
	if packed == null:
		return
	var main: Node = packed.instantiate()
	Engine.get_main_loop().root.add_child(main)
	await Engine.get_main_loop().process_frame
	check(main.get_node_or_null("Arena/Floor") != null, "arena floor exists")
	check(main.get_node_or_null("Arena/Grid") != null, "arena grid exists")
	check(main.get_node_or_null("Arena/Border") != null, "arena border exists")
	check(main.get_node_or_null("Camera") != null, "camera exists")
	check(main.get_node_or_null("Environment") != null, "world environment exists")
	var floor_body := main.get_node_or_null("Arena/Floor") as StaticBody3D
	check(floor_body != null and floor_body.get_child_count() >= 2, "floor has collision and mesh")
	main.queue_free()
