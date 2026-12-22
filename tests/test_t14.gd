extends "res://tests/suite.gd"
## T14 checks: touch layout data + provider gating, aim assist math + main
## integration (survival + arena), data-driven graphics presets, particle density,
## HUD FPS counter, Android export preset / icons / setup docs.

class FakeTarget extends Node3D:
	var dead: bool = false
	func is_dead() -> bool:
		return dead


func test_touch_layout_data_and_buttons() -> void:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/input.json"))
	check(parsed is Dictionary, "input.json parses")
	if not (parsed is Dictionary):
		return
	var data: Dictionary = parsed
	var assist: Dictionary = data.get("aim_assist", {})
	check(bool(assist.get("enabled", false)), "aim assist enabled for touch")
	check(float(assist.get("range", 0.0)) >= 8.0, "aim assist range configured")
	check(float(assist.get("cone_degrees", 0.0)) > 0.0 and float(assist.get("cone_degrees", 0.0)) < 90.0, "aim assist cone configured")
	check(float(assist.get("turn_rate_degrees", 0.0)) > 0.0, "aim assist turn rate configured")
	check(float(assist.get("target_height", 0.0)) > 0.5, "aim assist target height configured")
	check(float(data.get("touch_stick_radius", 0.0)) >= 70.0, "stick radius is finger friendly")
	var buttons: Dictionary = data.get("touch_buttons", {})
	var size := Vector2(1280.0, 720.0)
	var actions: Array[String] = ["attack", "ability_1", "ability_2", "ultimate", "jump", "dodge"]
	for action: String in actions:
		check(buttons.has(action), "touch button exists: " + action)
		if not buttons.has(action):
			continue
		var entry: Dictionary = buttons[action]
		var pos: Array = entry.get("position", [0.0, 0.0])
		var center := Vector2(float(pos[0]) * size.x, float(pos[1]) * size.y)
		var radius: float = float(entry.get("radius", 0.0))
		check(radius >= 38.0, action + " button is at least 38 px radius")
		check(center.x > size.x * 0.5, action + " button sits on the right half")
		check(center.x - radius >= 8.0 and center.x + radius <= size.x - 8.0, action + " button fits horizontally")
		check(center.y - radius >= 8.0 and center.y + radius <= size.y - 8.0, action + " button fits vertically")
		check(String(entry.get("label", "")) != "", action + " button has a label")
	var attack_radius: float = float((buttons.get("attack", {}) as Dictionary).get("radius", 0.0))
	check(attack_radius >= 60.0, "primary attack button is the largest")
	var centers: Dictionary = {}
	for action: String in actions:
		if not buttons.has(action):
			continue
		var entry: Dictionary = buttons[action]
		var pos: Array = entry["position"]
		centers[action] = Vector2(float(pos[0]) * size.x, float(pos[1]) * size.y)
	for i in actions.size():
		for j in range(i + 1, actions.size()):
			if not centers.has(actions[i]) or not centers.has(actions[j]):
				continue
			var ra: float = float((buttons[actions[i]] as Dictionary)["radius"])
			var rb: float = float((buttons[actions[j]] as Dictionary)["radius"])
			var distance: float = (centers[actions[i]] as Vector2).distance_to(centers[actions[j]] as Vector2)
			check(distance >= ra + rb - 0.5, "touch buttons do not overlap: %s / %s" % [actions[i], actions[j]])
	var idle: Array = data.get("touch_idle_stick_position", [0.0, 0.0])
	var stick_center := Vector2(float(idle[0]) * size.x, float(idle[1]) * size.y)
	check(stick_center.x < size.x * 0.5, "idle stick sits on the left half")
	check(stick_center.y > size.y * 0.5, "idle stick sits in the lower half")
	# Provider geometry matches the data at the 1280x720 reference.
	var layer := CanvasLayer.new()
	_tree().root.add_child(layer)
	var provider := TouchProvider.new()
	layer.add_child(provider)
	await _tree().process_frame
	for action: String in actions:
		if not buttons.has(action):
			continue
		var radius: float = provider.get_button_radius(action)
		var center: Vector2 = provider.get_button_center(action)
		check(radius > 0.0, "provider exposes radius for " + action)
		check(center.x + radius <= provider.size.x and center.y + radius <= provider.size.y, action + " hit area stays on screen")
	layer.queue_free()
	await _tree().process_frame


func test_touch_provider_active_gating_and_reset() -> void:
	var layer := CanvasLayer.new()
	_tree().root.add_child(layer)
	var provider := TouchProvider.new()
	layer.add_child(provider)
	await _tree().process_frame
	check(provider.is_active(), "touch provider starts active")
	var attack_center: Vector2 = provider.get_button_center("attack")
	var stick_start := Vector2(provider.size.x * 0.2, provider.size.y * 0.7)
	# Inactive: inputs are ignored and polls are empty.
	provider.set_active(false)
	check(not provider.is_active(), "provider can be deactivated")
	_touch(provider, 0, attack_center, true)
	_touch(provider, 1, stick_start, true)
	_drag(provider, 1, stick_start + Vector2(80.0, -80.0), Vector2(80.0, -80.0))
	var inactive_command: InputCommand = provider.poll(0.016)
	check(not inactive_command.attack, "inactive provider ignores attack touches")
	check_eq(inactive_command.move, Vector2.ZERO, "inactive provider ignores stick touches")
	check_eq(inactive_command.look, Vector2.ZERO, "inactive provider ignores look drags")
	_touch(provider, 0, attack_center, false)
	_touch(provider, 1, stick_start, false)
	# Reactivating must not replay stale presses.
	provider.set_active(true)
	var after_reactivate: InputCommand = provider.poll(0.016)
	check(not after_reactivate.attack, "reactivating clears stale button presses")
	check_eq(after_reactivate.move, Vector2.ZERO, "reactivating clears stale stick state")
	# Active again: controls work.
	_touch(provider, 2, attack_center, true)
	var attack_command: InputCommand = provider.poll(0.016)
	check(attack_command.attack, "active provider fires the attack button")
	_touch(provider, 2, attack_center, false)
	_touch(provider, 3, stick_start, true)
	_drag(provider, 3, stick_start + Vector2(60.0, 0.0), Vector2(60.0, 0.0))
	var stick_command: InputCommand = provider.poll(0.016)
	check(stick_command.move.x > 0.0, "active provider reads the stick")
	# Deactivating mid-press clears held state and pending actions.
	_touch(provider, 4, provider.get_button_center("jump"), true)
	provider.set_active(false)
	provider.set_active(true)
	var reset_command: InputCommand = provider.poll(0.016)
	check(not reset_command.jump, "deactivating mid-press clears pending actions")
	check_eq(reset_command.move, Vector2.ZERO, "deactivating mid-press clears the stick")
	_touch(provider, 3, stick_start, false)
	layer.queue_free()
	await _tree().process_frame


func test_aim_assist_math() -> void:
	var config: Dictionary = AimAssist.load_config()
	check(not config.is_empty(), "aim assist config loads from data/input.json")
	check(bool(config.get("enabled", false)), "aim assist enabled in data")
	check(is_equal_approx(AimAssist.desired_yaw(Vector3.ZERO, Vector3(0.0, 0.0, -5.0)), 0.0), "target ahead needs yaw 0")
	check(is_equal_approx(AimAssist.desired_yaw(Vector3.ZERO, Vector3(5.0, 0.0, 0.0)), -PI * 0.5), "target to the right needs yaw -90 degrees")
	check(absf(angle_difference(AimAssist.desired_yaw(Vector3.ZERO, Vector3(0.0, 0.0, 5.0)), PI)) < 0.0001, "target behind needs yaw 180 degrees")
	var origin := Vector3(0.0, 0.0, 0.0)
	var ahead: Array[Vector3] = [Vector3(0.0, 1.15, -6.0)]
	var picked: Variant = AimAssist.pick_target_yaw(deg_to_rad(20.0), origin, ahead, config)
	check(picked != null and absf(float(picked)) < 0.001, "target inside the cone is picked")
	check(AimAssist.pick_target_yaw(0.0, origin, [Vector3(0.0, 0.0, 8.0)] as Array[Vector3], config) == null, "target behind is ignored")
	check(AimAssist.pick_target_yaw(0.0, origin, [Vector3(0.0, 0.0, -30.0)] as Array[Vector3], config) == null, "target out of range is ignored")
	check(AimAssist.pick_target_yaw(0.0, origin, [Vector3(0.0, 0.0, -0.2)] as Array[Vector3], config) == null, "target inside minimum range is ignored")
	# Cone edges: target at 30 degrees is inside, 45 degrees is outside.
	var angle_in: float = deg_to_rad(30.0)
	var target_in := Vector3(6.0 * sin(angle_in), 0.0, -6.0 * cos(angle_in))
	var target_out := Vector3(6.0 * sin(deg_to_rad(45.0)), 0.0, -6.0 * cos(deg_to_rad(45.0)))
	check(AimAssist.pick_target_yaw(0.0, origin, [target_in] as Array[Vector3], config) != null, "30 degree target is inside the cone")
	check(AimAssist.pick_target_yaw(0.0, origin, [target_out] as Array[Vector3], config) == null, "45 degree target is outside the cone")
	# Turn rate limit per frame, then convergence to the target yaw.
	var start_yaw: float = deg_to_rad(20.0)
	var one_tick: float = AimAssist.assist_yaw(start_yaw, origin, ahead, 1.0 / 60.0, config)
	var max_step: float = deg_to_rad(float(config.get("turn_rate_degrees", 240.0))) / 60.0
	check(start_yaw - one_tick > 0.0 and start_yaw - one_tick <= max_step + 0.0001, "one frame turns at most the turn rate")
	var yaw: float = start_yaw
	for _i in 20:
		yaw = AimAssist.assist_yaw(yaw, origin, ahead, 1.0 / 60.0, config)
	check(absf(angle_difference(yaw, 0.0)) < 0.005, "repeated ticks converge on the target yaw")
	# Discrete frame-rate independence: larger delta turns further but never past the target.
	var half_second: float = AimAssist.assist_yaw(start_yaw, origin, ahead, 0.5, config)
	check(absf(angle_difference(half_second, 0.0)) < 0.0001, "large delta reaches the target without overshoot")
	# Closest-angle target wins when two are inside the cone.
	var targets: Array[Vector3] = [Vector3(6.0 * sin(deg_to_rad(25.0)), 0.0, -6.0 * cos(deg_to_rad(25.0))), Vector3(6.0 * sin(deg_to_rad(5.0)), 0.0, -6.0 * cos(deg_to_rad(5.0)))]
	var multi: Variant = AimAssist.pick_target_yaw(0.0, origin, targets, config)
	check(multi != null and absf(float(multi) - deg_to_rad(-5.0)) < 0.01, "assist prefers the target closest to the current aim")
	# Disabled config / zero delta / empty targets never change the yaw.
	var disabled: Dictionary = config.duplicate()
	disabled["enabled"] = false
	check(is_equal_approx(AimAssist.assist_yaw(start_yaw, origin, ahead, 1.0 / 60.0, disabled), start_yaw), "disabled aim assist leaves the yaw alone")
	check(is_equal_approx(AimAssist.assist_yaw(start_yaw, origin, ahead, 0.0, config), start_yaw), "zero delta leaves the yaw alone")
	check(is_equal_approx(AimAssist.assist_yaw(start_yaw, origin, [] as Array[Vector3], 1.0 / 60.0, config), start_yaw), "no targets leaves the yaw alone")
	# Height differences are ignored (flat aiming).
	check(AimAssist.pick_target_yaw(0.0, origin, [Vector3(0.0, 9.0, -6.0)] as Array[Vector3], config) != null, "target height does not block assist")


func test_touch_aim_assist_in_survival_main() -> void:
	GameSettings.reset_defaults()
	var main: Node = load("res://scenes/main.tscn").instantiate()
	_tree().root.add_child(main)
	for _i in 4:
		await _tree().physics_frame
	var hero := main.get("_hero") as Hero
	var rig := main.get("_camera_rig") as ThirdPersonCamera
	var hud := main.get("_hud") as Hud
	check(hero != null and rig != null and hud != null, "headless start creates hero, camera and HUD")
	if hero == null or rig == null or hud == null:
		main.queue_free()
		return
	check(main.get("_touch_provider") == null, "desktop input does not create a touch provider")
	var layer := CanvasLayer.new()
	_tree().root.add_child(layer)
	var provider := TouchProvider.new()
	layer.add_child(provider)
	await _tree().process_frame
	main.set("_touch_provider", provider)
	check_eq((main.get("_aim_assist_config") as Dictionary).size() > 0, true, "main loads aim assist config")
	# Fake enemy ahead of the hero.
	var target := FakeTarget.new()
	target.name = "FakeAimTarget"
	_tree().root.add_child(target)
	target.add_to_group("enemies")
	target.global_position = hero.global_position + Vector3(0.0, 0.0, -6.0)
	var dead_target := FakeTarget.new()
	dead_target.name = "DeadAimTarget"
	dead_target.dead = true
	_tree().root.add_child(dead_target)
	dead_target.add_to_group("enemies")
	dead_target.global_position = hero.global_position + Vector3(0.0, 0.0, -3.0)
	var targets: Array[Vector3] = main.call("_collect_aim_targets") as Array[Vector3]
	check(targets.size() >= 1, "survival aim targets include living enemies")
	check(targets.size() == 1, "dead enemies are skipped as aim targets")
	# Camera starts 26 degrees off the target; touch aim assist pulls it in.
	rig.yaw = deg_to_rad(26.0)
	hero.camera_yaw = rig.yaw
	for _i in 24:
		await _tree().physics_frame
	check(absf(angle_difference(rig.yaw, 0.0)) < deg_to_rad(3.0), "aim assist turns the camera onto the target within the cone")
	check(is_equal_approx(hero.camera_yaw, rig.yaw), "hero aim yaw follows the assisted camera")
	# Target behind: no assist, camera stays where the player aimed.
	target.global_position = hero.global_position + Vector3(0.0, 0.0, 8.0)
	rig.yaw = deg_to_rad(10.0)
	for _i in 10:
		await _tree().physics_frame
	check(absf(angle_difference(rig.yaw, deg_to_rad(10.0))) < deg_to_rad(1.0), "aim assist does not pull toward targets outside the cone")
	# Touch controls are active while running, hidden while paused / in menus.
	check(provider.is_active(), "touch provider active during a run")
	main.call("_open_pause")
	for _i in 3:
		await _tree().physics_frame
	check(not provider.is_active(), "touch provider deactivates while paused")
	main.call("_resume_run")
	for _i in 3:
		await _tree().physics_frame
	check(provider.is_active(), "touch provider reactivates after resume")
	# FPS counter in the HUD.
	for _i in 24:
		await _tree().process_frame
	var fps_text: String = hud.get_fps_text()
	check(fps_text.ends_with(" FPS"), "HUD shows an FPS counter (got '%s')" % fps_text)
	check(fps_text.replace(" FPS", "").is_valid_int(), "FPS counter starts with a number")
	check_eq(hud.get_fps_label().name, "FpsLabel", "FPS label has a stable node name")
	main.call("_return_to_menu")
	for _i in 3:
		await _tree().physics_frame
	check(not provider.is_active(), "touch provider deactivates in menus")
	target.queue_free()
	dead_target.queue_free()
	layer.queue_free()
	main.queue_free()
	await _tree().process_frame
	Engine.max_fps = 0
	GameSettings.reset_defaults()


func test_touch_aim_assist_in_arena_main() -> void:
	GameSettings.reset_defaults()
	var main: Node = load("res://scenes/main.tscn").instantiate()
	_tree().root.add_child(main)
	for _i in 4:
		await _tree().physics_frame
	main.call("_return_to_menu")
	for _i in 3:
		await _tree().process_frame
	main.call("_start_arena", "titan", "normal")
	for _i in 5:
		await _tree().physics_frame
	var hero := main.get("_hero") as Hero
	var rig := main.get("_camera_rig") as ThirdPersonCamera
	var arena := main.get("_arena_mode") as ArenaMode
	check(hero != null and rig != null and arena != null, "arena run created")
	if hero == null or rig == null or arena == null:
		main.queue_free()
		return
	var layer := CanvasLayer.new()
	_tree().root.add_child(layer)
	var provider := TouchProvider.new()
	layer.add_child(provider)
	await _tree().process_frame
	main.set("_touch_provider", provider)
	var targets: Array[Vector3] = main.call("_collect_aim_targets") as Array[Vector3]
	check_eq(targets.size(), 3, "arena aim targets are the three other fighters")
	var height: float = float((main.get("_aim_assist_config") as Dictionary).get("target_height", 1.15))
	var heroes: Array[Hero] = arena.get_fighter_heroes()
	var bot: Hero = heroes[2]
	# Put one bot inside range and inside the cone, the others stay far away.
	bot.global_position = hero.global_position + Vector3(4.0, 0.0, -5.0)
	var desired: float = AimAssist.desired_yaw(hero.global_position, bot.global_position + Vector3(0.0, height, 0.0))
	rig.yaw = desired + 0.3
	var before: float = absf(angle_difference(rig.yaw, desired))
	main.call("_apply_player_look", Vector2.ZERO, 1.0 / 60.0)
	var after_one: float = absf(angle_difference(rig.yaw, desired))
	check(after_one < before, "touch aim assist turns toward the nearest arena fighter in the cone")
	check(before - after_one <= deg_to_rad(240.0) / 60.0 + 0.001, "one arena assist tick respects the turn rate")
	check(is_equal_approx(hero.camera_yaw, rig.yaw), "arena hero aim yaw follows the assisted camera")
	for _i in 12:
		main.call("_apply_player_look", Vector2.ZERO, 1.0 / 60.0)
	check(absf(angle_difference(rig.yaw, desired)) < 0.01, "arena aim assist converges on the target")
	# Outside the forward cone: no pull.
	rig.yaw = desired + deg_to_rad(60.0)
	main.call("_apply_player_look", Vector2.ZERO, 1.0 / 60.0)
	check(absf(angle_difference(rig.yaw, desired + deg_to_rad(60.0))) < 0.0001, "arena aim assist ignores targets outside the cone")
	# With no touch provider, the look helper never assists (keyboard/mouse path).
	main.set("_touch_provider", null)
	rig.yaw = desired + 0.3
	main.call("_apply_player_look", Vector2.ZERO, 1.0 / 60.0)
	check(absf(angle_difference(rig.yaw, desired + 0.3)) < 0.0001, "no aim assist without touch input")
	layer.queue_free()
	main.queue_free()
	await _tree().process_frame
	Engine.max_fps = 0
	GameSettings.reset_defaults()


func test_graphics_presets_and_particle_density() -> void:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/graphics.json"))
	check(parsed is Dictionary, "graphics.json parses")
	if not (parsed is Dictionary):
		return
	var data: Dictionary = parsed
	var presets: Dictionary = data.get("presets", {})
	for name in ["low", "medium", "high"]:
		check(presets.has(name), "graphics preset exists: " + name)
		if presets.has(name):
			var cfg: Dictionary = presets[name]
			for key in ["render_scale", "shadows", "particle_scale", "max_fps", "glow"]:
				check(cfg.has(key), "preset %s has %s" % [name, key])
	check(float((presets["low"] as Dictionary)["render_scale"]) < float((presets["high"] as Dictionary)["render_scale"]), "low renders fewer 3D pixels than high")
	check(float((presets["low"] as Dictionary)["particle_scale"]) < float((presets["high"] as Dictionary)["particle_scale"]), "low uses fewer particles than high")
	check(not bool((presets["low"] as Dictionary)["shadows"]), "low turns shadows off")
	check(int((presets["low"] as Dictionary)["max_fps"]) >= 30, "low preset still targets at least 30 FPS")
	check(GameSettings.GRAPHICS_PRESETS.has(String(data.get("mobile_default_preset", ""))), "mobile default preset is valid")
	var fps_cfg: Dictionary = GameSettings.fps_config()
	check(float(fps_cfg.get("update_interval", 0.0)) > 0.0, "FPS counter update interval configured")
	check(int(fps_cfg.get("warning_fps", 0)) > 0, "FPS warning threshold configured")
	GameSettings.reset_defaults()
	check_eq(GameSettings.graphics_preset, "high", "desktop default preset stays high")
	# Apply each preset to a live main scene.
	var main: Node = load("res://scenes/main.tscn").instantiate()
	_tree().root.add_child(main)
	for _i in 4:
		await _tree().physics_frame
	await _tree().process_frame
	var viewport: Viewport = main.get_viewport()
	var sun := main.get_node_or_null("Sun") as DirectionalLight3D
	var pool := main.get("_particle_pool") as ParticlePool
	check(sun != null, "sun exists")
	check(pool != null, "particle pool exists")
	for name in ["low", "medium", "high"]:
		GameSettings.graphics_preset = name
		main.call("_apply_graphics_preset")
		var cfg: Dictionary = GameSettings.preset_config(name)
		check(absf(viewport.scaling_3d_scale - float(cfg["render_scale"])) < 0.001, "%s preset applies 3D render scale from data" % name)
		if sun != null:
			check_eq(sun.shadow_enabled, bool(cfg["shadows"]), "%s preset applies shadows from data" % name)
		check_eq(Engine.max_fps, int(cfg["max_fps"]), "%s preset applies the FPS cap from data" % name)
		if pool != null:
			check(absf(pool.get_density_scale() - float(cfg["particle_scale"])) < 0.001, "%s preset applies particle density from data" % name)
	# Particle burst amounts follow the density scale.
	GameSettings.graphics_preset = "low"
	main.call("_apply_graphics_preset")
	var low_burst: CPUParticles3D = pool.burst(Vector3.ZERO, Color.WHITE, {"amount": 12})
	check(low_burst != null and low_burst.amount <= 8, "low preset thins out particle bursts")
	GameSettings.graphics_preset = "high"
	main.call("_apply_graphics_preset")
	var high_burst: CPUParticles3D = pool.burst(Vector3(0.0, 0.0, 1.0), Color.WHITE, {"amount": 12})
	check(high_burst != null and high_burst.amount == 12, "high preset uses the full particle amount")
	GameSettings.reset_defaults()
	main.call("_apply_graphics_preset")
	check_eq(Engine.max_fps, 0, "high preset uncaps FPS")
	main.queue_free()
	await _tree().process_frame
	Engine.max_fps = 0
	GameSettings.reset_defaults()


func test_fps_counter_hud_and_touch_mode() -> void:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/graphics.json"))
	var warning_fps: int = 27
	if parsed is Dictionary:
		warning_fps = int((parsed as Dictionary).get("fps_counter", {}).get("warning_fps", 27))
	var layer := CanvasLayer.new()
	_tree().root.add_child(layer)
	var hero := Hero.new()
	hero.hero_id = "volt"
	layer.add_child(hero)
	var hud := Hud.new()
	layer.add_child(hud)
	await _tree().process_frame
	hud.bind(hero, null, null)
	for _i in 26:
		await _tree().process_frame
	var fps_label := hud.get_fps_label()
	check(fps_label != null, "HUD builds an FPS label")
	check_eq(fps_label.name, "FpsLabel", "FPS label node name")
	var text: String = hud.get_fps_text()
	check(text.ends_with(" FPS"), "FPS text ends with FPS (got '%s')" % text)
	check(text.replace(" FPS", "").is_valid_int(), "FPS text starts with the frame rate")
	var value: int = int(text.replace(" FPS", ""))
	check_eq(value, hud.get_fps_value(), "FPS value matches the label")
	check(fps_label.offset_right <= -136.0, "FPS label sits left of the pause button")
	check(fps_label.offset_top >= 78.0 and fps_label.offset_bottom <= 126.0, "FPS label stays above the arena scoreboard row")
	check(warning_fps > 0 and warning_fps <= 30, "FPS warning threshold is near 30")
	var pause_button := hud.find_child("PauseButton", true, false) as ShardButton
	check(pause_button != null and pause_button.visible, "pause button visible in desktop HUD")
	var ability_row := hud.find_child("AbilityRow", true, false) as HBoxContainer
	var hint := hud.find_child("PauseHint", true, false) as Label
	check(ability_row != null and ability_row.visible, "ability bar visible in desktop HUD")
	check(hint != null and hint.visible, "keyboard hint visible in desktop HUD")
	hud.set_touch_mode(true)
	check(hud.is_touch_mode(), "touch mode flag set")
	check(not ability_row.visible, "touch mode hides the keyboard ability bar")
	check(not hint.visible, "touch mode hides keyboard hints")
	check(fps_label.visible, "FPS counter stays visible on touch")
	check(pause_button.visible, "pause button stays visible on touch")
	hud.set_touch_mode(false)
	check(ability_row.visible and hint.visible, "leaving touch mode restores keyboard HUD")
	layer.queue_free()
	await _tree().process_frame


func test_export_preset_icons_and_android_docs() -> void:
	var preset_path: String = "res://export_presets.cfg"
	check(FileAccess.file_exists(preset_path), "export_presets.cfg exists")
	var presets := ConfigFile.new()
	check_eq(presets.load(preset_path), OK, "export_presets.cfg parses")
	check(presets.has_section("preset.0"), "Android preset section exists")
	check_eq(String(presets.get_value("preset.0", "name", "")), "Android Debug", "Android debug preset name")
	check_eq(String(presets.get_value("preset.0", "platform", "")), "Android", "preset targets Android")
	check(bool(presets.get_value("preset.0", "runnable", false)), "Android debug preset is runnable")
	var export_path: String = String(presets.get_value("preset.0", "export_path", ""))
	check(export_path.begins_with("build/"), "APK output goes to git-ignored build/ (got '%s')" % export_path)
	check(export_path.ends_with(".apk"), "export path is an APK")
	var exclude_filter: String = String(presets.get_value("preset.0", "exclude_filter", ""))
	for excluded in ["artifacts/*", "tools/*", "tests/*", "docs/*"]:
		check(exclude_filter.contains(excluded), "APK excludes dev-only content: " + excluded)
	check(bool(presets.get_value("preset.0.options", "architectures/arm64-v8a", false)), "arm64-v8a architecture enabled")
	check(not bool(presets.get_value("preset.0.options", "gradle_build/use_gradle_build", true)), "prebuilt export template (no gradle build) for debug APK")
	check_eq(bool(presets.get_value("preset.0.options", "permissions/internet", false)), true, "INTERNET permission enabled for LAN Arena")
	var package_name: String = String(presets.get_value("preset.0.options", "package/unique_name", ""))
	check(package_name.begins_with("com.") and package_name.count(".") >= 2, "Android package name is reverse-domain (got '%s')" % package_name)
	check(bool(presets.get_value("preset.0.options", "package/signed", false)), "debug APK is signed with the debug keystore")
	check(String(presets.get_value("preset.0.options", "package/name", "")) != "", "Android app label set")
	check(bool(presets.get_value("preset.0.options", "screen/immersive_mode", false)), "immersive fullscreen enabled")
	check(not bool(presets.get_value("preset.0.options", "xr_features/xr_mode", 0) != 0), "no XR mode")
	# Never commit keystores: no keystore/password values in the preset.
	var secret_keys: int = 0
	for key: String in presets.get_section_keys("preset.0.options"):
		var lower: String = key.to_lower()
		if lower.contains("keystore") or lower.contains("password"):
			secret_keys += 1
			check_eq(String(presets.get_value("preset.0.options", key, "")), "", "keystore/password option stays empty in the repo: " + key)
	check_eq(secret_keys, 0, "debug preset stores no keystore or password")
	var preset_text: String = FileAccess.get_file_as_string(preset_path)
	check(not preset_text.contains(".keystore") and not preset_text.contains(".jks"), "preset does not reference a committed keystore file")
	var gitignore: String = FileAccess.get_file_as_string("res://.gitignore")
	check(gitignore.contains("*.keystore"), ".gitignore excludes *.keystore")
	check(gitignore.contains("*.jks"), ".gitignore excludes *.jks")
	check(gitignore.contains("*.p12"), ".gitignore excludes *.p12")
	check(gitignore.contains("build/"), ".gitignore excludes build/")
	# No keystore files at the repo root.
	for file_name: String in DirAccess.get_files_at("res://"):
		var lower_name: String = file_name.to_lower()
		check(not lower_name.ends_with(".keystore") and not lower_name.ends_with(".jks") and not lower_name.ends_with(".p12"), "no keystore committed at repo root: " + file_name)
	# Icons and project settings.
	var icon_files: Dictionary = {"res://assets/icon.png": Vector2i(512, 512), "res://assets/icon_192.png": Vector2i(192, 192), "res://assets/icon_adaptive_fg_432.png": Vector2i(432, 432), "res://assets/icon_adaptive_bg_432.png": Vector2i(432, 432)}
	for path: String in icon_files.keys():
		check(FileAccess.file_exists(path), "icon asset exists: " + path)
		var image := Image.new()
		var err: int = image.load(ProjectSettings.globalize_path(path))
		check_eq(err, OK, "icon decodes: " + path)
		if err == OK:
			check_eq(Vector2i(image.get_width(), image.get_height()), icon_files[path], "icon has the expected size: " + path)
	var project_text: String = FileAccess.get_file_as_string("res://project.godot")
	check(project_text.contains("config/icon=\"res://assets/icon.png\""), "project uses the new icon")
	check(project_text.contains("window/handheld/orientation=0"), "project locks handheld orientation to landscape")
	check(project_text.contains("renderer/rendering_method=\"mobile\""), "project uses the mobile renderer")
	var assets: String = FileAccess.get_file_as_string("res://ASSETS.md")
	check(assets.contains("icon.png") and assets.contains("CC0 (self-made)"), "icons are credited in ASSETS.md as self-made CC0")
	check(not FileAccess.file_exists("res://.env"), "no .env secrets file in the repo")
	# Step-by-step Android setup doc.
	var docs_path: String = "res://docs/ANDROID_SETUP.md"
	check(FileAccess.file_exists(docs_path), "docs/ANDROID_SETUP.md exists")
	var docs: String = FileAccess.get_file_as_string(docs_path).to_lower()
	for needle in ["android debug", "export templates", "android sdk", "java", "adb install", "--export-debug", "keystore", "udp 7777", "internet permission", "fps counter", "30", "aim assist", "landscape", "android-36", "cmdline-tools", "etc2", "export_android.sh"]:
		check(docs.contains(needle), "Android setup doc covers: " + needle)


func _touch(provider: TouchProvider, index: int, position: Vector2, pressed: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.index = index
	event.position = position
	event.pressed = pressed
	provider._input(event)


func _drag(provider: TouchProvider, index: int, position: Vector2, relative: Vector2) -> void:
	var event := InputEventScreenDrag.new()
	event.index = index
	event.position = position
	event.relative = relative
	provider._input(event)
