extends "res://tests/suite.gd"
## T04 checks: pooled particles, pooled SFX with pitch variation, camera shake +
## slider, screen-crack overlay, and main-scene wiring of hit feedback.

func test_particle_pool_reuses_bursts() -> void:
	var feel: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/feel.json"))
	var pool := ParticlePool.new()
	_tree().root.add_child(pool)
	pool.setup(feel["particles"])
	check_eq(pool.get_pool_size(), int(feel["particles"]["pool_size"]), "pool size from feel.json")
	var light: Dictionary = feel["particles"]["light"]
	var first: CPUParticles3D = pool.burst(Vector3(0.0, 1.0, 0.0), Color(1.0, 0.898, 0.0), light)
	check(first != null, "burst returns a particle node")
	check_eq(pool.active_count(), 1, "one burst active after one hit")
	check(pool.get_active_colors()[0].is_equal_approx(Color(1.0, 0.898, 0.0)), "burst uses requested colour")
	for _i in 20:
		pool.burst(Vector3(0.0, 1.0, 0.0), Color.WHITE, light)
	check(pool.active_count() <= int(feel["particles"]["pool_size"]), "pool never exceeds its size")
	var particle_deadline: int = Time.get_ticks_msec() + 2000
	while pool.active_count() > 0 and Time.get_ticks_msec() < particle_deadline:
		await _tree().process_frame
	check_eq(pool.active_count(), 0, "bursts free themselves after their lifetime")
	pool.queue_free()
	await _tree().process_frame


func test_audio_manager_events_pitch_and_bus() -> void:
	var audio := AudioManager.new()
	_tree().root.add_child(audio)
	await _tree().process_frame
	check_eq(audio.get_loaded_events().size(), 12, "all 12 sounds load")
	check(audio.has_event("hit_light") and audio.has_event("ultimate_storm"), "expected events exist")
	check(audio.get_pool_size() >= 8, "audio uses a player pool")
	check(audio.get_pitch_variation() > 0.0, "pitch variation configured")
	for event_name in audio.get_loaded_events():
		check(audio.get_stream_length(event_name) > 0.05, "sound has audio data: " + event_name)
	var variation: float = audio.get_pitch_variation()
	var pitches: Array[float] = []
	for _i in 8:
		check(audio.play_event("hit_light"), "play_event succeeds")
		pitches.append(audio.last_pitch)
		check(audio.last_pitch >= 1.0 - variation - 0.0001 and audio.last_pitch <= 1.0 + variation + 0.0001, "pitch stays in variation range")
	var distinct: Dictionary = {}
	for pitch in pitches:
		distinct[snappedf(pitch, 0.0001)] = true
	check(distinct.size() > 1, "pitch varies between plays")
	check(not audio.play_event("does_not_exist"), "unknown event is ignored")

	EventBus.instance.hero_action.emit(null, "jump")
	check_eq(audio.last_event, "jump", "hero_action plays a sound")
	EventBus.instance.damage_dealt.emit(null, 8.0, {"hitstop": 0.03})
	check_eq(audio.last_event, "hit_light", "light hit plays light sound")
	EventBus.instance.damage_dealt.emit(null, 30.0, {"hitstop": 0.08})
	check_eq(audio.last_event, "hit_heavy", "heavy hit plays heavy sound")
	EventBus.instance.ability_used.emit(null, "ultimate")
	check_eq(audio.last_event, "ultimate_storm", "ultimate plays its unique sound")
	audio.queue_free()
	await _tree().process_frame


func test_camera_shake_and_slider() -> void:
	GameSettings.reset_defaults()
	var target := Node3D.new()
	_tree().root.add_child(target)
	var rig := ThirdPersonCamera.new()
	_tree().root.add_child(rig)
	rig.set_target(target)
	for _i in 20:
		await _tree().physics_frame
	var camera: Camera3D = rig.get_camera()
	var baseline: Vector3 = camera.global_position
	check(not rig.is_colliding(), "camera is clear")

	rig.apply_shake(1.0, 0.2)
	await _tree().physics_frame
	await _tree().physics_frame
	check(camera.global_position.distance_to(baseline) > 0.0005, "shake offsets the camera")
	for _i in 25:
		await _tree().physics_frame
	check(camera.global_position.distance_to(baseline) < 0.0005, "shake settles back to baseline")

	GameSettings.camera_shake_scale = 0.0
	rig.apply_shake(1.0, 0.2)
	await _tree().physics_frame
	await _tree().physics_frame
	check(camera.global_position.distance_to(baseline) < 0.0005, "slider at 0 turns shake off")
	GameSettings.reset_defaults()
	rig.queue_free()
	target.queue_free()
	await _tree().process_frame


func test_settings_panel_shake_slider() -> void:
	GameSettings.reset_defaults()
	var panel := SettingsPanel.new()
	_tree().root.add_child(panel)
	await _tree().process_frame
	check(not panel.is_open(), "settings start closed")
	panel.show_panel()
	check(panel.is_open(), "settings can open")
	check_eq(panel.get_shake_percent(), 100.0, "slider starts at 100%")
	var slider := panel.get_node_or_null("Root/Center/Panel/Column/ShakeRow/ShakeSlider") as HSlider
	check(slider != null, "shake slider exists")
	if slider != null:
		check_eq(slider.min_value, 0.0, "slider minimum 0")
		check_eq(slider.max_value, 100.0, "slider maximum 100")
	panel.set_shake_percent(0.0)
	check_eq(GameSettings.camera_shake_scale, 0.0, "slider at 0 disables shake")
	panel.set_shake_percent(37.0)
	check(absf(GameSettings.camera_shake_scale - 0.37) < 0.001, "slider maps percent to scale")
	panel.hide_panel()
	check(not panel.is_open(), "settings can close")
	panel.toggle()
	check(panel.is_open(), "toggle opens settings")
	panel.queue_free()
	GameSettings.reset_defaults()
	await _tree().process_frame


func test_main_scene_hit_feedback_and_settings() -> void:
	GameSettings.reset_defaults()
	var main: Node = load("res://scenes/main.tscn").instantiate()
	_tree().root.add_child(main)
	var dummy := TrainingDummy.new()
	dummy.name = "JuiceTestDummy"
	_tree().root.add_child(dummy)
	for _i in 10:
		await _tree().physics_frame
	var hero := main.get_node_or_null("Hero") as Hero
	var particles := main.get_node_or_null("Particles") as ParticlePool
	var audio := main.get_node_or_null("AudioManager") as AudioManager
	var crack := main.get_node_or_null("OverlayLayer/ScreenCrack") as ScreenCrack
	var panel := main.get_node_or_null("SettingsPanel") as SettingsPanel
	check(hero != null and particles != null and audio != null and crack != null and panel != null, "feedback nodes exist in main")
	if hero == null or particles == null or audio == null or crack == null or panel == null:
		main.queue_free()
		await _tree().process_frame
		return

	Input.action_press("move_forward")
	for _i in 30:
		await _tree().physics_frame
	Input.action_release("move_forward")
	for _i in 6:
		await _tree().physics_frame
	Input.action_press("attack")
	for _i in 4:
		await _tree().physics_frame
	Input.action_release("attack")
	check(particles.active_count() > 0, "a hit spawns pooled particles")
	var colors: Array[Color] = particles.get_active_colors()
	if not colors.is_empty():
		check(colors[0].is_equal_approx(hero.get_color()), "hit particles use the hero colour")
	check(audio.last_event == "hit_light" or audio.last_event == "hit_heavy", "a hit plays a sound")

	Input.action_press("pause")
	await _tree().physics_frame
	await _tree().physics_frame
	Input.action_release("pause")
	await _tree().process_frame
	var pause_menu := main.get_node_or_null("PauseMenu") as PauseMenu
	check(pause_menu != null and pause_menu.is_open(), "Esc opens the pause menu")
	var frozen_position: Vector3 = hero.global_position
	Input.action_press("move_forward")
	for _i in 10:
		await _tree().physics_frame
	Input.action_release("move_forward")
	check(hero.global_position.distance_to(frozen_position) < 0.05, "player input is frozen while paused")
	if pause_menu != null:
		pause_menu.get_button("settings").pressed.emit()
		await _tree().process_frame
		check(panel.is_open(), "settings open from the pause menu")
		Input.action_press("move_forward")
		for _i in 8:
			await _tree().physics_frame
		Input.action_release("move_forward")
		check(hero.global_position.distance_to(frozen_position) < 0.05, "player input stays frozen inside settings")
		Input.action_press("pause")
		await _tree().physics_frame
		await _tree().physics_frame
		Input.action_release("pause")
		await _tree().process_frame
		check(not panel.is_open(), "Esc closes settings")
		check(pause_menu.is_open(), "closing settings returns to the pause menu")
		Input.action_press("pause")
		await _tree().physics_frame
		await _tree().physics_frame
		Input.action_release("pause")
		await _tree().process_frame
		check(not pause_menu.is_open(), "Esc resumes from the pause menu")
		check(not _tree().paused, "resuming unpauses the scene tree")

	EventBus.instance.ability_used.emit(hero, "ultimate")
	await _tree().process_frame
	check(crack.is_active(), "ultimate triggers the screen-crack overlay")
	check_eq(audio.last_event, "ultimate_storm", "ultimate plays its unique sound")
	var crack_deadline: int = Time.get_ticks_msec() + 2000
	while crack.is_active() and Time.get_ticks_msec() < crack_deadline:
		await _tree().process_frame
	check(not crack.is_active(), "screen crack fades out")

	main.queue_free()
	dummy.queue_free()
	GameSettings.reset_defaults()
	await _tree().process_frame
