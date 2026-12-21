extends SceneTree
## Saves a PNG of the running game after N frames.
## Usage: godot --path . --windowed --resolution 1280x720 --script tools/screenshot.gd -- --out=res://artifacts/shot.png --frames=30

const DEFAULT_OUTPUT: String = "res://artifacts/screenshot.png"
const DEFAULT_FRAMES: int = 30


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var output: String = DEFAULT_OUTPUT
	var frames: int = DEFAULT_FRAMES
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--out="):
			output = argument.trim_prefix("--out=")
		elif argument.begins_with("--frames="):
			frames = int(argument.trim_prefix("--frames="))

	var packed: PackedScene = load("res://scenes/main.tscn")
	if packed == null:
		push_error("screenshot: failed to load main scene")
		quit(1)
		return
	root.add_child(packed.instantiate())
	for _frame in maxi(frames, 1):
		await process_frame
	await RenderingServer.frame_post_draw

	var image: Image = root.get_texture().get_image()
	if image == null:
		push_error("screenshot: viewport image is null")
		quit(1)
		return
	var absolute_output: String = output
	if output.begins_with("res://") or output.begins_with("user://"):
		absolute_output = ProjectSettings.globalize_path(output)
	DirAccess.make_dir_recursive_absolute(absolute_output.get_base_dir())
	var save_error: Error = image.save_png(absolute_output)
	if save_error == OK:
		print("screenshot saved: ", absolute_output, " (", image.get_width(), "x", image.get_height(), ")")
		quit(0)
	else:
		push_error("screenshot: save_png failed with error %d" % save_error)
		quit(1)
