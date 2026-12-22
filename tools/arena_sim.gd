extends SceneTree
## T12 tuning/verification tool: simulates 4-bot Arena matches (the player hero is
## driven by a BotBrain too) and prints the final scoreboard for each seed.
## Usage: godot --headless --path . --script tools/arena_sim.gd -- --difficulty=normal --duration=90

func _initialize() -> void:
	_run.call_deferred()
func _run() -> void:
	var world := Node3D.new()
	root.add_child(world)
	var arena_data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/arena.json"))
	NeoEarthMap.build_environment(world, arena_data)
	NeoEarthMap.build_arena(world, arena_data)
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var difficulty: String = "normal"
	var duration: float = 90.0
	var seeds: Array[int] = [11, 22, 33]
	var verbose: bool = false
	for argument in args:
		if argument.begins_with("--difficulty="):
			difficulty = argument.trim_prefix("--difficulty=")
		elif argument.begins_with("--duration="):
			duration = float(argument.trim_prefix("--duration="))
		elif argument == "--verbose":
			verbose = true
	Engine.time_scale = 4.0 if not verbose else 1.0
	for seed_value in seeds:
		var player := Hero.new()
		player.hero_id = ["volt", "titan", "phantom"][seed_value % 3]
		world.add_child(player)
		var arena := ArenaMode.new()
		arena.name = "SimArena"
		world.add_child(arena)
		arena.setup(player, {"difficulty": difficulty, "duration": duration, "seed": seed_value, "auto_player": true})
		var start_ms: int = Time.get_ticks_msec()
		while not arena.is_finished():
			await physics_frame
		var real_seconds: float = float(Time.get_ticks_msec() - start_ms) / 1000.0
		var standings: Array[Dictionary] = arena.get_standings()
		var parts: Array[String] = []
		for entry: Dictionary in standings:
			parts.append("%s %dK/%dD" % [String(entry["display"]), int(entry["kills"]), int(entry["deaths"])])
		print("SIM seed=", seed_value, " diff=", difficulty, " player=", player.hero_id, " real=", snappedf(real_seconds, 0.1), "s  ", " | ".join(parts))
		arena.queue_free()
		await process_frame
		player.queue_free()
		await process_frame
	quit(0)
