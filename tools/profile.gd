extends SceneTree
## T15 frame-cost profiler. Run windowed for frame rate + draw data, headless for CPU:
##   godot --path . --windowed --rendering-driver opengl3 --script tools/profile.gd -- --mode=windowed
##   godot --headless --path . --script tools/profile.gd -- --mode=headless
## Scenarios: menu, survival wave 1, the heaviest wave, final boss, arena (4 fighters).
## Reports wall-clock frame times measured in this script's _process callback.

var _mode: String = "windowed"
var _quality: String = ""
var _no_cap: bool = false
var _only: String = ""
var _last_physics_frames: int = 0
var _frame_has_physics: Array[bool] = []
var _frame_ms_all: Array[float] = []
var _main: Node
var _recording: bool = false
var _frame_ms: Array[float] = []
var _last_usec: int = 0


func _initialize() -> void:
	_run.call_deferred()


func _process(_delta: float) -> bool:
	var now: int = Time.get_ticks_usec()
	var physics_frames: int = Engine.get_physics_frames()
	if _last_usec > 0 and _recording:
		var ms: float = float(now - _last_usec) / 1000.0
		_frame_ms.append(ms)
		_frame_ms_all.append(ms)
		_frame_has_physics.append(physics_frames != _last_physics_frames)
	_last_usec = now
	_last_physics_frames = physics_frames
	return false


func _run() -> void:
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--mode="):
			_mode = argument.trim_prefix("--mode=")
		elif argument.begins_with("--quality="):
			_quality = argument.trim_prefix("--quality=")
		elif argument == "--nocap":
			_no_cap = true
		elif argument.begins_with("--only="):
			_only = argument.trim_prefix("--only=")
	_main = load("res://scenes/main.tscn").instantiate()
	root.add_child(_main)
	if _quality != "":
		GameSettings.graphics_preset = _quality
		_main.call("_apply_graphics_preset")
	if _no_cap:
		Engine.max_fps = 0
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	await _wait(1.2)
	if _only == "" or _only == "menu":
		await _scenario_menu()
	if _only == "" or _only == "wave1":
		await _scenario_wave(1, "wave1")
	if _only == "" or _only == "heavy":
		await _scenario_heavy()
	if _only == "" or _only == "boss":
		await _scenario_boss()
	if _only == "" or _only == "arena":
		await _scenario_arena()
	quit(0)


func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func _sample(label: String, seconds: float) -> void:
	_frame_ms.clear()
	_frame_ms_all.clear()
	_frame_has_physics.clear()
	_last_usec = 0
	_last_physics_frames = Engine.get_physics_frames()
	_recording = true
	if _mode == "windowed":
		DisplayServer.window_move_to_foreground()
		root.grab_focus()
	await create_timer(seconds).timeout
	_recording = false
	var frames: Array[float] = _frame_ms.duplicate()
	if frames.is_empty():
		return
	var phys_ms: float = 0.0
	var phys_count: int = 0
	var idle_ms: float = 0.0
	var idle_count: int = 0
	for i in frames.size():
		if _frame_has_physics[i]:
			phys_ms += _frame_ms_all[i]
			phys_count += 1
		else:
			idle_ms += _frame_ms_all[i]
			idle_count += 1
	frames.sort()
	var total: float = 0.0
	for value: float in frames:
		total += value
	var avg: float = total / float(frames.size())
	var p95: float = frames[clampi(int(float(frames.size()) * 0.95), 0, frames.size() - 1)]
	var worst: float = frames[frames.size() - 1]
	var pool: ParticlePool = _main.get("_particle_pool") as ParticlePool
	var enemies: int = get_nodes_in_group("enemies").size()
	var nodes: int = int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	var parts: Array[String] = []
	parts.append("fps=%.1f" % (1000.0 / avg))
	parts.append("frame_avg=%.2fms p95=%.2fms max=%.2fms" % [avg, p95, worst])
	if phys_count > 0 and idle_count > 0:
		parts.append("phys_frames=%.2fms(n=%d)" % [phys_ms / float(phys_count), phys_count])
		parts.append("idle_frames=%.2fms(n=%d)" % [idle_ms / float(idle_count), idle_count])
	if _mode == "windowed":
		parts.append("draws=%.0f" % Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
		parts.append("prims=%.0f" % Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
		parts.append("objects=%.0f" % Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME))
	parts.append("nodes=%d" % nodes)
	parts.append("enemies=%d" % enemies)
	parts.append("particles=%d" % (pool.active_count() if pool != null else 0))
	print("PROFILE mode=%s scenario=%s frames=%d %s" % [_mode, label, frames.size(), " ".join(parts)])


func _scenario_menu() -> void:
	_main.call("_return_to_menu")
	await _wait(0.6)
	await _sample("menu", 2.5)


func _scenario_wave(wave_index: int, label: String) -> void:
	_main.call("_start_run", "volt", false)
	if _no_cap:
		Engine.max_fps = 0
	await _wait(0.4)
	var start_hero: Hero = _main.get("_hero")
	if start_hero != null:
		start_hero.start_invulnerability(60.0)
	await _wait(2.5)
	var survival: SurvivalMode = _main.get("_survival")
	if survival != null:
		var waves: Array = survival._waves_data.get("waves", [])
		if wave_index > 0 and wave_index < waves.size():
			survival.set("_wave_index", wave_index - 1)
			survival.call("_start_next_wave")
	await _wait(0.8)
	await _sample(label, 3.0)


func _scenario_heavy() -> void:
	var survival: SurvivalMode = _main.get("_survival")
	if survival == null:
		return
	var waves: Array = survival._waves_data.get("waves", [])
	var best: int = 0
	var best_count: int = -1
	for i in waves.size():
		var wave: Dictionary = waves[i]
		var count: int = 0
		for spawn: Dictionary in wave.get("spawns", []):
			count += int(spawn.get("count", 1))
		if count > best_count:
			best_count = count
			best = i
	if best > 0:
		survival.set("_wave_index", best - 1)
		survival.call("_start_next_wave")
	await _wait(1.2)
	await _sample("heaviest_wave", 3.0)


func _scenario_boss() -> void:
	_main.call("_return_to_menu")
	await _wait(0.6)
	_main.call("_start_run", "titan", false)
	if _no_cap:
		Engine.max_fps = 0
	await _wait(0.4)
	var hero: Hero = _main.get("_hero")
	if hero != null:
		hero.start_invulnerability(60.0)
	await _wait(2.4)
	var survival: SurvivalMode = _main.get("_survival")
	if survival == null:
		return
	survival.set("_wave_index", 99)
	survival.call("_start_boss")
	await _wait(3.2)
	await _sample("boss", 3.0)


func _scenario_arena() -> void:
	_main.call("_return_to_menu")
	await _wait(0.6)
	_main.call("_start_arena", "titan", "hard")
	if _no_cap:
		Engine.max_fps = 0
	await _wait(5.0)
	await _sample("arena4", 3.0)
