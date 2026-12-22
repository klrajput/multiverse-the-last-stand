extends SceneTree
## T08 verification tool: renders one hero as a pure black silhouette on white so
## the silhouette reads clearly (crazy-visuals rule).
## Usage: godot --path . --windowed --resolution 1280x720 --script tools/silhouette_check.gd -- --hero=volt --out=res://artifacts/t08_silhouette_volt.png

func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var hero_id: String = "volt"
	var output: String = "res://artifacts/t08_silhouette.png"
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--hero="):
			hero_id = argument.trim_prefix("--hero=")
		elif argument.begins_with("--out="):
			output = argument.trim_prefix("--out=")
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var survival: SurvivalMode = main.get_node_or_null("Survival")
	if survival != null:
		survival.set_physics_process(false)
	for node in main.find_children("*", "CanvasLayer", true, false):
		(node as CanvasLayer).visible = false
	var arena := main.get_node_or_null("Arena")
	if arena != null:
		arena.visible = false
	var particles := main.get_node_or_null("Particles")
	if particles != null:
		particles.visible = false
	var sun := main.get_node_or_null("Sun")
	if sun != null:
		sun.visible = false
	var world_env := main.get_node_or_null("Environment") as WorldEnvironment
	if world_env != null and world_env.environment != null:
		world_env.environment.background_mode = Environment.BG_COLOR
		world_env.environment.background_color = Color.WHITE
		world_env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		world_env.environment.ambient_light_color = Color.WHITE
		world_env.environment.ambient_light_energy = 1.0
		world_env.environment.fog_enabled = false
		world_env.environment.sky = null
	var rig := main.get_node_or_null("CameraRig") as ThirdPersonCamera
	if rig != null:
		rig.yaw = PI + 0.5
		rig.pitch = 0.08
		rig.configured_distance = 5.2
	var black := StandardMaterial3D.new()
	black.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	black.albedo_color = Color.BLACK
	var hero := main.get_node_or_null("Hero")
	if hero != null:
		for node in hero.find_children("*", "MeshInstance3D", true, false):
			var mesh_instance := node as MeshInstance3D
			mesh_instance.material_override = black
			for surface in mesh_instance.get_surface_override_material_count():
				mesh_instance.set_surface_override_material(surface, black)
	for _i in 25:
		await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	image.save_png(ProjectSettings.globalize_path(output))
	print("silhouette saved: ", output, " (hero=", hero_id, ")")
	quit(0)
