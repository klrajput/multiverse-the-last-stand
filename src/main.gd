extends Node3D
## Boot scene and flow controller (T10): main menu -> hero select (rotating 3D
## hero) -> run (HUD, pause, settings, break reminder) -> results -> Run Again /
## Daily Rift / Main Menu. Headless runs and `--hero=<id>` jump straight to a run.

const ARENA_DATA_PATH: String = "res://data/arena.json"
const PLAYER_DATA_PATH: String = "res://data/player.json"
const FEEL_DATA_PATH: String = "res://data/feel.json"
const STAGE_HERO_POSITION: Vector3 = Vector3(2.0, 0.06, 3.4)
const STAGE_CAMERA_POSITION: Vector3 = Vector3(0.4, 2.0, 10.4)
const STAGE_CAMERA_TARGET: Vector3 = Vector3(1.25, 1.35, 3.2)
const STAGE_ROTATION_SPEED: float = 0.6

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
var _main_menu: MainMenu
var _hero_select: HeroSelect
var _collection_page: CollectionPage
var _pause_menu: PauseMenu
var _break_reminder: BreakReminder
var _survival: SurvivalMode
var _arena_mode: ArenaMode
var _enemies_root: Node3D
var _stage_hero: Hero
var _stage_camera: Camera3D
var _run_options: Dictionary = {}
var _requested_hero: String = ""
var _state: String = "run"
var _selected_hero: String = "volt"
var _daily_selection: bool = false
var _pending_mode: String = "survival"
var _paused: bool = false
var _play_time: float = 0.0
var _hitstop_end_ms: int = 0
var _slowmo_end_ms: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	GameSettings.ensure_defaults()
	Progression.instance.setup()
	var args: PackedStringArray = OS.get_cmdline_user_args()
	_run_options = {"daily": args.has("--daily")}
	for argument in args:
		if argument.begins_with("--hero="):
			_requested_hero = argument.trim_prefix("--hero=")
	_arena_data = _load_json(ARENA_DATA_PATH, "arena")
	_feel = _load_json(FEEL_DATA_PATH, "feel")
	NeoEarthMap.build_environment(self, _arena_data)
	NeoEarthMap.build_arena(self, _arena_data)
	_build_input()
	_build_feedback()
	_build_menus()
	EventBus.instance.damage_dealt.connect(_on_damage_dealt)
	EventBus.instance.ability_used.connect(_on_ability_used)
	EventBus.instance.game_finished.connect(_on_game_finished)
	EventBus.instance.game_restarted.connect(_on_game_restarted)
	EventBus.instance.draft_opened.connect(_on_draft_opened)
	EventBus.instance.draft_closed.connect(_on_draft_closed)
	_apply_audio_settings()
	_apply_graphics_preset()
	if _requested_hero != "":
		_start_run(_requested_hero, bool(_run_options.get("daily", false)))
	elif DisplayServer.get_name() == "headless":
		_start_run("volt", bool(_run_options.get("daily", false)))
	else:
		_open_main_menu()


func _physics_process(delta: float) -> void:
	var command: InputCommand = _poll_command(delta)
	if command == null:
		return
	if _state == "menu":
		if _collection_page != null and _collection_page.is_open():
			if command.pause:
				_collection_page.close()
			return
		if _settings_panel != null and _settings_panel.is_open():
			if command.pause:
				_close_settings()
			return
		if _main_menu != null:
			_main_menu.handle_command(command)
		return
	if _state == "hero_select":
		if command.pause:
			_open_main_menu()
			return
		if _hero_select != null:
			_hero_select.handle_command(command)
		return
	# Run state.
	if _hero == null or _camera_rig == null:
		return
	if _settings_panel != null and _settings_panel.is_open():
		if command.pause:
			_close_settings()
		_hero.apply_command(InputCommand.new())
		return
	if _break_reminder != null and _break_reminder.is_open():
		if command.pause:
			_on_break_continue()
		return
	if _paused:
		if command.pause:
			_resume_run()
		return
	if _arena_mode != null:
		if command.pause and _arena_mode.accepts_input():
			_open_pause()
			return
		if not _arena_mode.accepts_input():
			_camera_rig.apply_look(Vector2.ZERO)
			_hero.camera_yaw = _camera_rig.yaw
			_hero.apply_command(InputCommand.new())
			return
	elif _survival != null:
		_survival.handle_ui_command(command)
		if command.pause and _survival.accepts_input():
			_open_pause()
			return
		if not _survival.accepts_input():
			_camera_rig.apply_look(Vector2.ZERO)
			_hero.camera_yaw = _camera_rig.yaw
			_hero.apply_command(InputCommand.new())
			return
	_camera_rig.apply_look(command.look * GameSettings.look_sensitivity)
	_hero.camera_yaw = _camera_rig.yaw
	_hero.apply_command(command)


func _poll_command(delta: float) -> InputCommand:
	if _touch_provider != null:
		return _touch_provider.poll(delta)
	if _keyboard_provider != null:
		return _keyboard_provider.poll(delta)
	return null


# ------------------------------- menus / flow -------------------------------


func _build_menus() -> void:
	_main_menu = MainMenu.new()
	_main_menu.name = "MainMenu"
	add_child(_main_menu)
	_main_menu.play_requested.connect(_on_menu_play)
	_main_menu.arena_requested.connect(_on_menu_arena)
	_main_menu.daily_requested.connect(_on_menu_daily)
	_main_menu.collection_requested.connect(_on_menu_collection)
	_main_menu.settings_requested.connect(_on_menu_settings)
	_main_menu.quit_requested.connect(_on_menu_quit)

	_hero_select = HeroSelect.new()
	_hero_select.name = "HeroSelect"
	add_child(_hero_select)
	_hero_select.hero_confirmed.connect(_on_hero_confirmed)
	_hero_select.back_requested.connect(_open_main_menu)
	_hero_select.hero_preview_changed.connect(_show_stage_hero)

	_collection_page = CollectionPage.new()
	_collection_page.name = "CollectionPage"
	add_child(_collection_page)
	_collection_page.closed.connect(_on_collection_closed)

	_pause_menu = PauseMenu.new()
	_pause_menu.name = "PauseMenu"
	add_child(_pause_menu)
	_pause_menu.resume_requested.connect(_resume_run)
	_pause_menu.settings_requested.connect(_on_pause_settings)
	_pause_menu.restart_requested.connect(_restart_from_pause)
	_pause_menu.menu_requested.connect(_return_to_menu)

	_break_reminder = BreakReminder.new()
	_break_reminder.name = "BreakReminder"
	add_child(_break_reminder)
	_break_reminder.continue_requested.connect(_on_break_continue)
	_break_reminder.menu_requested.connect(_return_to_menu)


func _ensure_stage() -> void:
	if _stage_camera == null or not is_instance_valid(_stage_camera):
		_stage_camera = Camera3D.new()
		_stage_camera.name = "StageCamera"
		_stage_camera.fov = 42.0
		_stage_camera.position = STAGE_CAMERA_POSITION
		add_child(_stage_camera)
		_stage_camera.look_at(STAGE_CAMERA_TARGET, Vector3.UP)
		_stage_camera.current = true
	if _stage_hero == null or not is_instance_valid(_stage_hero):
		_show_stage_hero(_selected_hero)


func _show_stage_hero(hero_id: String) -> void:
	_detach(_stage_hero)
	_stage_hero = null
	_selected_hero = hero_id
	_stage_hero = Hero.new()
	_stage_hero.name = "StageHero"
	_stage_hero.hero_id = hero_id
	_stage_hero.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(_stage_hero)
	_stage_hero.position = STAGE_HERO_POSITION
	_stage_hero.rotation.y = PI + 0.35


func _open_main_menu() -> void:
	_state = "menu"
	_paused = false
	_pending_mode = "survival"
	_play_time = 0.0
	_unpause_tree()
	if _pause_menu != null:
		_pause_menu.hide_menu()
	if _break_reminder != null:
		_break_reminder.hide_reminder()
	if _hero_select != null:
		_hero_select.hide_select()
	if _collection_page != null:
		_collection_page.hide_page()
	if _main_menu != null:
		_main_menu.hide_menu()
	if _settings_panel != null and _settings_panel.is_open():
		_settings_panel.hide_panel()
	_ensure_stage()
	_main_menu.open()
	_release_mouse()


func _on_menu_play() -> void:
	_open_hero_select(false, "survival")


func _on_menu_arena() -> void:
	_open_hero_select(false, "arena")


func _on_menu_daily() -> void:
	_open_hero_select(true, "survival")


func _on_menu_collection() -> void:
	if _collection_page != null:
		_collection_page.open()
	_release_mouse()


func _on_collection_closed() -> void:
	if _main_menu != null:
		_main_menu.open()
	_release_mouse()


func _on_menu_settings() -> void:
	_open_settings("menu")


func _on_menu_quit() -> void:
	if DisplayServer.get_name() != "headless":
		get_tree().quit()


func _open_hero_select(daily: bool, mode: String = "survival") -> void:
	_daily_selection = daily and mode == "survival"
	_pending_mode = mode if mode == "arena" else "survival"
	_state = "hero_select"
	if _main_menu != null:
		_main_menu.hide_menu()
	_ensure_stage()
	if _hero_select != null:
		_hero_select.open(_selected_hero, _daily_selection, _pending_mode)
	_release_mouse()


func _on_hero_confirmed(hero_id: String) -> void:
	if _pending_mode == "arena":
		_start_arena(hero_id, _hero_select.get_difficulty() if _hero_select != null else "normal")
	else:
		_start_run(hero_id, _daily_selection)


func _start_arena(selected_hero: String, difficulty: String) -> void:
	if _state == "run" and _hero != null and is_instance_valid(_hero):
		return
	_state = "run"
	_paused = false
	_play_time = 0.0
	if _main_menu != null:
		_main_menu.hide_menu()
	if _hero_select != null:
		_hero_select.hide_select()
	if _collection_page != null:
		_collection_page.hide_page()
	if _stage_hero != null and is_instance_valid(_stage_hero):
		_detach(_stage_hero)
		_stage_hero = null
	if _stage_camera != null and is_instance_valid(_stage_camera):
		_detach(_stage_camera)
		_stage_camera = null
	_run_options = {"daily": false, "arena": true}
	_build_hero(selected_hero)
	_build_camera()
	_build_hud()
	_arena_mode = ArenaMode.new()
	_arena_mode.name = "ArenaMatch"
	add_child(_arena_mode)
	_arena_mode.setup(_hero, {"difficulty": difficulty})
	_arena_mode.menu_requested.connect(_return_to_menu)
	_apply_run_process_modes()
	_apply_graphics_preset()
	_capture_mouse()


# ------------------------------- run lifecycle -------------------------------


func _start_run(selected_hero: String, daily: bool = false) -> void:
	if _state == "run" and _hero != null and is_instance_valid(_hero):
		return
	_state = "run"
	_paused = false
	_play_time = 0.0
	if _main_menu != null:
		_main_menu.hide_menu()
	if _hero_select != null:
		_hero_select.hide_select()
	if _collection_page != null:
		_collection_page.hide_page()
	if _stage_hero != null and is_instance_valid(_stage_hero):
		_detach(_stage_hero)
		_stage_hero = null
	if _stage_camera != null and is_instance_valid(_stage_camera):
		_detach(_stage_camera)
		_stage_camera = null
	_run_options = {"daily": daily}
	_build_hero(selected_hero)
	_build_camera()
	_build_hud()
	_build_survival()
	_apply_run_process_modes()
	_apply_graphics_preset()
	_capture_mouse()


func _teardown_run() -> void:
	_unpause_tree()
	_paused = false
	_detach(_arena_mode)
	_arena_mode = null
	_detach(_survival)
	_survival = null
	_detach(_enemies_root)
	_enemies_root = null
	_detach(_hud)
	_hud = null
	_detach(_camera_rig)
	_camera_rig = null
	_detach(_hero)
	_hero = null
	if _screen_crack != null:
		_screen_crack.cancel()
	_hitstop_end_ms = 0
	_slowmo_end_ms = 0
	Engine.time_scale = 1.0


func _return_to_menu() -> void:
	_teardown_run()
	_open_main_menu()


func _detach(node: Node) -> void:
	if node == null or not is_instance_valid(node):
		return
	if node.get_parent() != null:
		node.get_parent().remove_child(node)
	node.queue_free()


func _apply_run_process_modes() -> void:
	for node in [_hero, _camera_rig, _hud, _survival, _arena_mode, _enemies_root, _audio, _particle_pool]:
		if node != null and is_instance_valid(node):
			node.process_mode = Node.PROCESS_MODE_PAUSABLE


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
	_hud.pause_requested.connect(_open_pause)


func _build_survival() -> void:
	_enemies_root = Node3D.new()
	_enemies_root.name = "Enemies"
	add_child(_enemies_root)
	_survival = SurvivalMode.new()
	_survival.name = "Survival"
	add_child(_survival)
	_survival.setup(_hero, _enemies_root, _arena_data, {}, _run_options)
	_hud.set_survival(_survival)
	_survival.get_overlay().menu_requested.connect(_return_to_menu)


# ------------------------------- pause / settings / break -------------------------------


func _pause_subtitle() -> String:
	if _hero == null:
		return ""
	if _arena_mode != null:
		var seconds_left: int = int(ceil(_arena_mode.get_time_left()))
		return "ARENA · %d:%02d LEFT · %s BOTS" % [seconds_left / 60, seconds_left % 60, _arena_mode.get_difficulty_label()]
	if _survival == null:
		return ""
	var parts: Array[String] = [_hero.get_display_name().to_upper()]
	if _survival.is_daily():
		parts.append("DAILY RIFT")
	if _survival.is_boss_phase():
		parts.append("FINAL BOSS")
	else:
		parts.append("WAVE %d / %d" % [_survival.get_wave_number(), _survival.get_wave_total()])
	return " · ".join(parts)


func _open_pause() -> void:
	if _state != "run" or _paused or _hero == null or not is_instance_valid(_hero):
		return
	var can_pause: bool = false
	if _arena_mode != null:
		can_pause = _arena_mode.accepts_input()
	elif _survival != null:
		can_pause = _survival.accepts_input()
	if not can_pause:
		return
	_paused = true
	get_tree().paused = true
	_pause_menu.open(_pause_subtitle())
	_release_mouse()


func _resume_run() -> void:
	_paused = false
	_pause_menu.hide_menu()
	get_tree().paused = false
	_capture_mouse()


func _restart_from_pause() -> void:
	_paused = false
	get_tree().paused = false
	_pause_menu.hide_menu()
	_play_time = 0.0
	if _arena_mode != null:
		_arena_mode.restart_match()
	elif _survival != null:
		_survival.restart()


func _on_pause_settings() -> void:
	_open_settings("pause")


func _open_settings(return_to: String) -> void:
	if _settings_panel == null:
		return
	if return_to == "pause" and _pause_menu != null:
		_pause_menu.hide_menu()
	_settings_panel.show_panel()
	_release_mouse()


func _close_settings() -> void:
	if _settings_panel != null and _settings_panel.is_open():
		_settings_panel.hide_panel()


func _on_settings_closed() -> void:
	if _state == "run" and _paused:
		if _pause_menu != null:
			_pause_menu.open(_pause_subtitle())
		_release_mouse()
	elif _state == "menu":
		if _main_menu != null:
			_main_menu.open()
		_release_mouse()
	elif _state == "hero_select":
		if _hero_select != null:
			_hero_select.open(_selected_hero, _daily_selection, _pending_mode)
		_release_mouse()


func _on_setting_changed(key: String) -> void:
	if key == "volume":
		_apply_audio_settings()
	elif key == "graphics":
		_apply_graphics_preset()
	Progression.instance.save_settings()


func _apply_audio_settings() -> void:
	var bus: int = AudioServer.get_bus_index("Master")
	if bus < 0:
		return
	AudioServer.set_bus_mute(bus, GameSettings.master_volume <= 0.001)
	AudioServer.set_bus_volume_db(bus, linear_to_db(clampf(GameSettings.master_volume, 0.0001, 1.0)))


func _apply_graphics_preset() -> void:
	var preset: String = GameSettings.graphics_preset
	var scale: float = 1.0
	match preset:
		"low":
			scale = 0.7
		"medium":
			scale = 0.85
	var viewport: Viewport = get_viewport()
	if viewport != null:
		viewport.scaling_3d_scale = scale
	var sun := get_node_or_null("Sun") as DirectionalLight3D
	if sun != null:
		sun.shadow_enabled = preset != "low"


func _open_break_reminder() -> void:
	_paused = true
	get_tree().paused = true
	_play_time = 0.0
	_break_reminder.open(GameSettings.break_reminder_minutes)
	_release_mouse()


func _on_break_continue() -> void:
	if _break_reminder != null:
		_break_reminder.hide_reminder()
	_paused = false
	get_tree().paused = false
	_play_time = 0.0
	_capture_mouse()


func _unpause_tree() -> void:
	if is_inside_tree() and get_tree().paused:
		get_tree().paused = false


func _capture_mouse() -> void:
	if _keyboard_provider == null:
		return
	if _state == "run" and not _paused and (_settings_panel == null or not _settings_panel.is_open()) and (_break_reminder == null or not _break_reminder.is_open()):
		_keyboard_provider.capture_mouse()


func _release_mouse() -> void:
	if _keyboard_provider != null:
		_keyboard_provider.release_mouse()


# ------------------------------- feedback / misc -------------------------------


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
	overlay.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(overlay)
	_screen_crack = ScreenCrack.new()
	_screen_crack.name = "ScreenCrack"
	overlay.add_child(_screen_crack)
	_settings_panel = SettingsPanel.new()
	_settings_panel.name = "SettingsPanel"
	add_child(_settings_panel)
	_settings_panel.setting_changed.connect(_on_setting_changed)
	_settings_panel.closed.connect(_on_settings_closed)


func _process(delta: float) -> void:
	_apply_time_scale()
	if _state != "run" and _stage_hero != null and is_instance_valid(_stage_hero) and not _stage_hero.is_dead():
		_stage_hero.rotation.y += STAGE_ROTATION_SPEED * delta
	if _state == "run" and not _paused:
		var active: bool = false
		if _arena_mode != null and is_instance_valid(_arena_mode):
			active = _arena_mode.accepts_input()
		elif _survival != null and is_instance_valid(_survival):
			var phase: String = _survival.get_phase()
			active = phase != "victory" and phase != "defeat"
		if active:
			_play_time += delta
			if GameSettings.break_reminder_enabled and _play_time >= GameSettings.break_reminder_minutes * 60.0:
				if _break_reminder != null and not _break_reminder.is_open():
					_open_break_reminder()


func _exit_tree() -> void:
	Engine.time_scale = 1.0
	if is_inside_tree() and get_tree().paused:
		get_tree().paused = false


func _apply_time_scale() -> void:
	if DisplayServer.get_name() == "headless":
		return
	if _state != "run" or _paused:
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
	var player_involved: bool = true
	if _arena_mode != null and _hero != null and is_instance_valid(_hero):
		player_involved = _target == _hero or info.get("source") == _hero
	if _camera_rig != null and player_involved:
		var shake: Dictionary = _feel.get("camera_shake", {})
		if heavy:
			_camera_rig.apply_shake(float(shake.get("hit_heavy", 0.55)), float(shake.get("heavy_duration", 0.18)))
		else:
			_camera_rig.apply_shake(float(shake.get("hit_light", 0.3)), float(shake.get("hit_duration", 0.12)))
	if not player_involved:
		return
	var hitstop: float = float(info.get("hitstop", 0.0))
	if hitstop <= 0.0 or DisplayServer.get_name() == "headless":
		return
	_hitstop_end_ms = maxi(_hitstop_end_ms, Time.get_ticks_msec() + int(hitstop * 1000.0))
	_apply_time_scale()


func _on_game_finished(_victory: bool) -> void:
	_release_mouse()


func _on_draft_opened() -> void:
	_release_mouse()


func _on_draft_closed() -> void:
	_capture_mouse()


func _on_game_restarted() -> void:
	_play_time = 0.0
	_capture_mouse()


func _on_ability_used(hero: Node, slot: String) -> void:
	if slot != "ultimate":
		return
	if _hero == null or not is_instance_valid(_hero) or hero != _hero:
		return
	if _screen_crack != null:
		var crack_color: Color = Color(0.098, 0.941, 0.847)
		if hero is Hero and is_instance_valid(hero):
			crack_color = (hero as Hero).get_color()
		_screen_crack.trigger(crack_color)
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
