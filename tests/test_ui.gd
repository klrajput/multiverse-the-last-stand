extends "res://tests/suite.gd"
## T10 checks: settings data + GameSettings, shard button, main menu, hero select
## (cards/stats/abilities/confirm), pause menu, break reminder, full settings panel,
## HUD pause button, and the main flow menu -> hero select -> run -> pause -> results -> menu.

const MENU_KEYS_SCREENSHOT_ACTIONS: Array[String] = ["ui_accept", "pause"]


func test_t10_settings_data_and_defaults() -> void:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/settings.json"))
	check(data is Dictionary, "settings.json parses")
	if data is Dictionary:
		for key in ["master_volume", "look_sensitivity", "camera_shake_scale", "graphics_preset", "break_reminder_enabled", "break_reminder_minutes"]:
			check((data as Dictionary).has(key), "settings key defined: " + key)
		check_eq(float((data as Dictionary).get("break_reminder_minutes", 0.0)), 60.0, "break reminder defaults to 60 minutes")
		check_eq(String((data as Dictionary).get("graphics_preset", "")), "high", "graphics preset default")
	GameSettings.reset_defaults()
	check_eq(GameSettings.GRAPHICS_PRESETS, ["low", "medium", "high"] as Array[String], "three graphics presets")
	check(absf(GameSettings.master_volume - 0.8) < 0.001, "default volume")
	check(absf(GameSettings.look_sensitivity - 1.0) < 0.001, "default sensitivity")
	check(GameSettings.break_reminder_enabled, "break reminder enabled by default")
	check(absf(GameSettings.break_reminder_minutes - 60.0) < 0.001, "default break minutes")
	GameSettings.reset_defaults()


func test_input_confirm_flag() -> void:
	var command := InputCommand.new()
	check(not command.confirm, "confirm defaults off")
	command.confirm = true
	command.clear_actions()
	check(not command.confirm, "clear_actions resets confirm")
	var provider := KeyboardMouseProvider.new()
	_tree().root.add_child(provider)
	await _tree().process_frame
	Input.action_press("ui_accept")
	var confirm_command: InputCommand = provider.poll(0.016)
	Input.action_release("ui_accept")
	check(confirm_command.confirm, "ui_accept maps to confirm")
	provider.queue_free()
	await _tree().process_frame


func test_shard_button_variants() -> void:
	var button := ShardButton.new()
	button.name = "TestShard"
	button.configure("PRESS ME", "primary", UiTheme.VOLT, 24, Vector2(220.0, 60.0))
	_tree().root.add_child(button)
	await _tree().process_frame
	check(button is Button, "shard button is a Button")
	check_eq(button.get_label_text(), "PRESS ME", "custom label text")
	var label := button.get_node_or_null("Label") as Label
	check(label != null and label.text == "PRESS ME", "label child carries the text")
	if label != null:
		check_eq(label.get_theme_color("font_color"), UiTheme.VOID, "primary variant uses dark text on the accent fill")
	button.set_variant("secondary")
	check_eq(button.variant, "secondary", "variant switch")
	if label != null:
		check_eq(label.get_theme_color("font_color"), UiTheme.PAPER, "secondary variant uses paper text")
	button.set_variant("card")
	button.set_selected(true)
	check(button.selected, "card can be selected")
	button.set_selected(false)
	var pressed: Array[bool] = [false]
	button.pressed.connect(func() -> void: pressed[0] = true)
	button.pressed.emit()
	check(pressed[0], "pressed signal fires")
	check(button.size.x > 0.0 and button.size.y >= 60.0, "button has a drawable size")
	button.queue_free()
	await _tree().process_frame


func test_main_menu_buttons_and_keys() -> void:
	var menu := MainMenu.new()
	_tree().root.add_child(menu)
	await _tree().process_frame
	check(not menu.is_open(), "menu starts hidden")
	var events: Array[String] = []
	menu.play_requested.connect(func() -> void: events.append("play"))
	menu.arena_requested.connect(func() -> void: events.append("arena"))
	menu.lan_requested.connect(func() -> void: events.append("lan"))
	menu.daily_requested.connect(func() -> void: events.append("daily"))
	menu.collection_requested.connect(func() -> void: events.append("collection"))
	menu.settings_requested.connect(func() -> void: events.append("settings"))
	menu.credits_requested.connect(func() -> void: events.append("credits"))
	menu.quit_requested.connect(func() -> void: events.append("quit"))
	menu.open()
	check(menu.is_open(), "menu opens")
	for key in ["play", "arena", "lan", "daily", "collection", "settings", "credits", "quit"]:
		check(menu.get_button(key) != null, "menu button exists: " + key)
	check_eq(menu.get_button("play").get_label_text(), "PLAY", "play button label")
	check_eq(menu.get_button("arena").get_label_text(), "ARENA · 4 PLAYER FFA", "arena button label")
	check_eq(menu.get_button("lan").get_label_text(), "LAN ARENA · HOST / JOIN", "lan button label")
	check_eq(menu.get_button("daily").get_label_text(), "DAILY RIFT", "daily button label")
	check_eq(menu.get_button("collection").get_label_text(), "COLLECTION", "collection button label")
	check_eq(menu.get_button("credits").get_label_text(), "CREDITS", "credits button label")
	check(menu.get_button("quit").visible, "quit is visible on desktop")
	check(menu.get_profile_text().contains("CREDITS"), "menu shows the profile credits line")
	menu.get_button("play").pressed.emit()
	menu.get_button("arena").pressed.emit()
	menu.get_button("lan").pressed.emit()
	menu.get_button("daily").pressed.emit()
	menu.get_button("collection").pressed.emit()
	menu.get_button("settings").pressed.emit()
	menu.get_button("credits").pressed.emit()
	menu.get_button("quit").pressed.emit()
	check_eq(events, ["play", "arena", "lan", "daily", "collection", "settings", "credits", "quit"] as Array[String], "menu buttons emit their requests")
	events.clear()
	for choice in [1, 2, 3]:
		var command := InputCommand.new()
		command.choice = choice
		menu.handle_command(command)
	check_eq(events, ["play", "arena", "daily"] as Array[String], "keys 1/2/3 trigger play, arena and daily")
	menu.hide_menu()
	check(not menu.is_open(), "menu hides")
	menu.queue_free()
	await _tree().process_frame


func test_hero_select_cards_stats_and_confirm() -> void:
	var select := HeroSelect.new()
	_tree().root.add_child(select)
	await _tree().process_frame
	check_eq(select.get_options(), ["volt", "titan", "phantom"] as Array[String], "hero select offers all three heroes")
	check(not select.is_open(), "hero select starts closed")
	var previews: Array[String] = []
	var confirmed: Array[String] = []
	var backs: Array[bool] = [false]
	select.hero_preview_changed.connect(func(id: String) -> void: previews.append(id))
	select.hero_confirmed.connect(func(id: String) -> void: confirmed.append(id))
	select.back_requested.connect(func() -> void: backs[0] = true)
	select.open("volt", false)
	check(select.is_open(), "hero select opens")
	check_eq(select.get_selected_hero(), "volt", "default selection is Volt")
	check_eq(select.get_name_text(), "VOLT", "hero name shown")
	var card_titan := select.get_card("titan")
	check(card_titan != null, "Titan card exists")
	if card_titan != null:
		check(card_titan.get_label_text().contains("TITAN"), "Titan card labelled")
		check(card_titan.get_label_text().contains("180 HP"), "Titan card lists HP from data")
		check(card_titan.get_label_text().contains("SPD"), "Titan card lists speed")
		check(card_titan.get_label_text().contains("2 ·"), "Titan card shows its hotkey")
	var card_volt := select.get_card("volt")
	check(card_volt != null and card_volt.selected, "selected card is highlighted")
	card_titan.pressed.emit()
	await _tree().process_frame
	check_eq(select.get_selected_hero(), "titan", "clicking a card selects Titan")
	check_eq(previews, ["titan"] as Array[String], "preview change is announced for the rotating 3D hero")
	check_eq(select.get_name_text(), "TITAN", "hero file updates to Titan")
	check(not card_volt.selected and card_titan.selected, "card selection swaps")
	var ability_row := select.find_child("Ability_special", true, false)
	check(ability_row != null, "special ability row exists")
	if ability_row != null:
		check_eq((ability_row.get_child(0) as Label).text, "Q", "ability hotkey shown")
		check_eq((ability_row.get_child(1).get_child(0) as Label).text, "GROUND SLAM", "ability name shown")
		check((ability_row.get_child(1).get_child(1) as Label).text.length() > 5, "ability description shown")
	check_eq(select.get_start_button().get_label_text(), "START RUN", "start button label")
	select.get_start_button().pressed.emit()
	check_eq(confirmed, ["titan"] as Array[String], "START RUN confirms the selected hero")
	check(not select.is_open(), "hero select closes after confirming")
	select.open("phantom", true)
	check_eq(select.get_selected_hero(), "phantom", "reopening keeps the requested hero")
	var badge := select.find_child("DailyBadge", true, false) as Label
	check(badge != null and badge.visible, "daily badge shows in a daily hero select")
	check_eq(select.get_start_button().get_label_text(), "START DAILY RUN", "daily start button label")
	var command := InputCommand.new()
	command.choice = 1
	select.handle_command(command)
	check_eq(select.get_selected_hero(), "volt", "key 1 selects Volt")
	command = InputCommand.new()
	command.confirm = true
	select.handle_command(command)
	check_eq(confirmed, ["titan", "volt"] as Array[String], "Enter confirms the selection")
	check(not select.is_open(), "handling confirm closes the overlay")
	select.open("volt", false)
	select.get_back_button().pressed.emit()
	check(backs[0], "BACK emits back_requested")
	select.queue_free()
	await _tree().process_frame


func test_pause_menu_buttons() -> void:
	var pause := PauseMenu.new()
	_tree().root.add_child(pause)
	await _tree().process_frame
	check(not pause.is_open(), "pause starts hidden")
	var events: Array[String] = []
	pause.resume_requested.connect(func() -> void: events.append("resume"))
	pause.settings_requested.connect(func() -> void: events.append("settings"))
	pause.restart_requested.connect(func() -> void: events.append("restart"))
	pause.menu_requested.connect(func() -> void: events.append("menu"))
	pause.open("TITAN · WAVE 2 / 5")
	check(pause.is_open(), "pause opens")
	check_eq(pause.get_subtitle_text(), "TITAN · WAVE 2 / 5", "pause subtitle")
	check_eq(pause.get_button("resume").get_label_text(), "RESUME", "resume label")
	pause.get_button("resume").pressed.emit()
	pause.get_button("settings").pressed.emit()
	pause.get_button("restart").pressed.emit()
	pause.get_button("menu").pressed.emit()
	check_eq(events, ["resume", "settings", "restart", "menu"] as Array[String], "pause buttons emit their requests")
	pause.hide_menu()
	check(not pause.is_open(), "pause hides")
	pause.queue_free()
	await _tree().process_frame


func test_break_reminder_panel() -> void:
	var reminder := BreakReminder.new()
	_tree().root.add_child(reminder)
	await _tree().process_frame
	check(not reminder.is_open(), "break reminder starts hidden")
	var events: Array[String] = []
	reminder.continue_requested.connect(func() -> void: events.append("keep"))
	reminder.menu_requested.connect(func() -> void: events.append("menu"))
	reminder.open(60.0)
	check(reminder.is_open(), "break reminder opens")
	var body := reminder.find_child("Body", true, false) as Label
	check(body != null and body.text.contains("60 minutes"), "reminder states the play time")
	check_eq(reminder.get_button("keep").get_label_text(), "KEEP PLAYING", "keep playing label")
	reminder.get_button("keep").pressed.emit()
	reminder.get_button("menu").pressed.emit()
	check_eq(events, ["keep", "menu"] as Array[String], "reminder buttons emit their requests")
	reminder.open(0.5)
	if body != null:
		check(body.text.contains("30 seconds"), "short reminders format in seconds")
	reminder.hide_reminder()
	check(not reminder.is_open(), "reminder hides")
	reminder.queue_free()
	await _tree().process_frame


func test_settings_panel_all_controls() -> void:
	GameSettings.reset_defaults()
	var panel := SettingsPanel.new()
	_tree().root.add_child(panel)
	await _tree().process_frame
	check(not panel.is_open(), "settings start closed")
	var changed: Array[String] = []
	var closed: Array[bool] = [false]
	panel.setting_changed.connect(func(key: String) -> void: changed.append(key))
	panel.closed.connect(func() -> void: closed[0] = true)
	panel.show_panel()
	check(panel.is_open(), "settings open")
	check_eq(panel.get_volume_percent(), 80.0, "volume starts at the data default")
	check_eq(panel.get_sensitivity_percent(), 100.0, "sensitivity starts at 100%")
	check_eq(panel.get_shake_percent(), 100.0, "shake slider starts at 100%")
	check_eq(panel.get_graphics_preset(), "high", "graphics preset starts at high")
	check(panel.is_break_reminder_enabled(), "break reminder starts enabled")
	var shake_slider := panel.get_node_or_null("Root/Center/Panel/Column/ShakeRow/ShakeSlider") as HSlider
	check(shake_slider != null, "shake slider keeps its old node path")
	var volume_slider := panel.get_node_or_null("Root/Center/Panel/Column/VolumeRow/VolumeSlider") as HSlider
	check(volume_slider != null, "volume slider exists")
	if volume_slider != null:
		check_eq(volume_slider.min_value, 0.0, "volume minimum 0")
		check_eq(volume_slider.max_value, 100.0, "volume maximum 100")
	var sensitivity_slider := panel.get_node_or_null("Root/Center/Panel/Column/SensitivityRow/SensitivitySlider") as HSlider
	check(sensitivity_slider != null, "sensitivity slider exists")
	if sensitivity_slider != null:
		check_eq(sensitivity_slider.min_value, 25.0, "sensitivity minimum 25%")
		check_eq(sensitivity_slider.max_value, 200.0, "sensitivity maximum 200%")
	var graphics_option := panel.get_node_or_null("Root/Center/Panel/Column/GraphicsRow/GraphicsOption") as OptionButton
	check(graphics_option != null and graphics_option.item_count == 3, "graphics preset dropdown has 3 entries")
	check_eq(graphics_option.get_item_text(0), "LOW", "preset entry low")
	check_eq(graphics_option.get_item_text(2), "HIGH", "preset entry high")
	panel.set_volume_percent(35.0)
	check(absf(GameSettings.master_volume - 0.35) < 0.001, "volume slider writes GameSettings")
	panel.set_sensitivity_percent(150.0)
	check(absf(GameSettings.look_sensitivity - 1.5) < 0.001, "sensitivity slider writes GameSettings")
	panel.set_shake_percent(0.0)
	check_eq(GameSettings.camera_shake_scale, 0.0, "shake slider can disable shake")
	panel.set_graphics_preset("medium")
	check_eq(GameSettings.graphics_preset, "medium", "graphics preset setter writes GameSettings")
	panel.set_graphics_preset("low")
	check_eq(GameSettings.graphics_preset, "low", "graphics preset low")
	if graphics_option != null:
		check_eq(graphics_option.selected, 0, "dropdown reflects manual selection")
	panel.set_break_reminder_enabled(false)
	check(not GameSettings.break_reminder_enabled, "break reminder toggle writes GameSettings")
	var break_value := panel.get_node_or_null("Root/Center/Panel/Column/BreakRow/BreakValue") as Label
	check(break_value != null and break_value.text == "off", "break value shows off")
	panel.set_break_reminder_enabled(true)
	check(GameSettings.break_reminder_enabled, "break reminder can be re-enabled")
	check(break_value != null and break_value.text.contains("min"), "break value shows minutes")
	for key in ["volume", "sensitivity", "shake", "graphics", "break"]:
		check(changed.has(key), "setting_changed emitted for " + key)
	panel.toggle()
	check(not panel.is_open(), "toggle closes settings")
	check(closed[0], "closed signal fires")
	panel.toggle()
	check(panel.is_open(), "toggle reopens settings")
	var done := panel.find_child("Done", true, false) as ShardButton
	check(done != null, "DONE button exists")
	if done != null:
		done.pressed.emit()
	check(not panel.is_open(), "DONE closes settings")
	panel.queue_free()
	GameSettings.reset_defaults()
	await _tree().process_frame


func test_hud_pause_button_and_hint() -> void:
	var hud := Hud.new()
	_tree().root.add_child(hud)
	await _tree().process_frame
	var pause_button := hud.get_node_or_null("Root/PauseButton") as ShardButton
	check(pause_button != null, "HUD has a pause button")
	if pause_button != null:
		check_eq(pause_button.get_label_text(), "PAUSE", "pause button label")
	var hint := hud.get_node_or_null("Root/PauseHint") as Label
	check(hint != null and hint.text.contains("Esc · PAUSE"), "HUD hint names pause")
	var requested: Array[bool] = [false]
	hud.pause_requested.connect(func() -> void: requested[0] = true)
	if pause_button != null:
		pause_button.pressed.emit()
	check(requested[0], "HUD pause button requests pause")
	hud.queue_free()
	await _tree().process_frame


func test_main_flow_menu_to_run_to_pause_to_menu() -> void:
	GameSettings.reset_defaults()
	var main: Node = load("res://scenes/main.tscn").instantiate()
	_tree().root.add_child(main)
	for _i in 6:
		await _tree().physics_frame
	check(main.get_node_or_null("Hero") != null, "headless main auto-starts in a run")
	main.call("_return_to_menu")
	for _i in 3:
		await _tree().process_frame
	var menu := main.get_node_or_null("MainMenu") as MainMenu
	var select := main.get_node_or_null("HeroSelect") as HeroSelect
	check(menu != null and menu.is_open(), "returning to menu opens the main menu")
	check(menu != null and not menu.get_button("play").visible == false, "main menu play button is visible")
	check(main.get_node_or_null("Hero") == null, "run hero is torn down in the menu")
	check(main.get_node_or_null("Survival") == null, "survival is torn down in the menu")
	check(main.get_node_or_null("Hud") == null, "HUD is torn down in the menu")
	check(main.get_node_or_null("StageCamera") != null, "stage camera exists in the menu")
	var stage_hero := main.get_node_or_null("StageHero") as Hero
	check(stage_hero != null, "stage hero exists in the menu")
	if stage_hero != null:
		check_eq(stage_hero.hero_id, "volt", "stage hero defaults to Volt")
		var rotation_before: float = stage_hero.rotation.y
		for _i in 6:
			await _tree().process_frame
		check(absf(stage_hero.rotation.y - rotation_before) > 0.01, "stage hero rotates in the menu")
	# Menu -> hero select with key 1.
	await _press_action("choice_1")
	check(menu != null and not menu.is_open(), "PLAY hides the main menu")
	check(select != null and select.is_open(), "PLAY opens hero select")
	check(main.get_node_or_null("StageHero") != null, "stage hero stays for hero select")
	# Pick Titan with key 2 and start with Enter.
	await _press_action("choice_2")
	await _tree().process_frame
	stage_hero = main.get_node_or_null("StageHero") as Hero
	check(stage_hero != null and stage_hero.hero_id == "titan", "selecting Titan swaps the rotating 3D stage hero")
	await _press_action("ui_accept")
	for _i in 4:
		await _tree().physics_frame
	check(select != null and not select.is_open(), "confirming closes hero select")
	var hero := main.get_node_or_null("Hero") as Hero
	check(hero != null and hero.hero_id == "titan", "confirmed hero starts the run")
	check(main.get_node_or_null("StageHero") == null, "stage hero is removed for the run")
	check(main.get_node_or_null("Hud") != null and main.get_node_or_null("Survival") != null, "run nodes are rebuilt")
	check(not _tree().paused, "run starts unpaused")
	# Pause with Esc, verify frozen, resume with Esc.
	await _press_action("pause")
	var pause := main.get_node_or_null("PauseMenu") as PauseMenu
	check(pause != null and pause.is_open(), "Esc opens the pause menu in a run")
	check(_tree().paused, "pause menu pauses the scene tree")
	check(pause != null and pause.get_subtitle_text().contains("TITAN"), "pause subtitle names the hero")
	var frozen: Vector3 = hero.global_position
	Input.action_press("move_forward")
	for _i in 10:
		await _tree().physics_frame
	Input.action_release("move_forward")
	check(hero.global_position.distance_to(frozen) < 0.05, "hero is frozen while paused")
	await _press_action("pause")
	check(pause != null and not pause.is_open(), "Esc resumes from pause")
	check(not _tree().paused, "resuming unpauses the tree")
	# HUD pause button opens pause; resume button resumes.
	var hud := main.get_node_or_null("Hud") as Hud
	check(hud != null, "HUD exists in the run")
	if hud != null:
		var pause_button := hud.get_node_or_null("Root/PauseButton") as ShardButton
		check(pause_button != null, "HUD pause button exists in the run")
		if pause_button != null:
			pause_button.pressed.emit()
			await _tree().process_frame
			check(pause != null and pause.is_open(), "HUD pause button opens pause")
			if pause != null:
				pause.get_button("resume").pressed.emit()
				await _tree().process_frame
			check(pause != null and not pause.is_open(), "RESUME closes pause")
			check(not _tree().paused, "RESUME unpauses")
	# Results -> Run Again -> results -> Main Menu.
	var survival := main.get_node_or_null("Survival") as SurvivalMode
	check(survival != null, "survival exists")
	if survival != null:
		survival.call("_win", "Test victory")
		for _i in 2:
			await _tree().physics_frame
		var overlay: ResultOverlay = survival.get_overlay()
		check(overlay != null and overlay.is_shown(), "victory shows the results overlay")
		if overlay != null:
			check_eq(overlay.get_title_text(), "VICTORY", "results title")
			check(overlay.get_stats_text().contains("WAVE"), "results show run stats")
			var run_again := overlay.get_run_again_button()
			check(run_again != null, "Run Again button exists")
			if run_again != null:
				check(run_again.custom_minimum_size.y >= 80.0, "Run Again is the large button")
				check_eq(run_again.get_label_text(), "RUN AGAIN", "Run Again label")
				run_again.pressed.emit()
			for _i in 4:
				await _tree().physics_frame
			check(not overlay.is_shown(), "Run Again hides the results")
			check(survival.get_phase() == "intermission" or survival.get_phase() == "combat", "Run Again restarts the run")
			check(not hero.is_dead(), "Run Again revives the hero")
			survival.call("_win", "Test victory again")
			for _i in 2:
				await _tree().physics_frame
			var menu_button := overlay.get_node_or_null("Root/Center/Panel/Column/MainMenu") as ShardButton
			check(menu_button != null, "results have a MAIN MENU button")
			if menu_button != null:
				menu_button.pressed.emit()
			for _i in 3:
				await _tree().process_frame
			check(main.get_node_or_null("MainMenu") != null and (main.get_node("MainMenu") as MainMenu).is_open(), "MAIN MENU returns to the menu from results")
			check(main.get_node_or_null("Hero") == null and main.get_node_or_null("Survival") == null, "run nodes are cleaned up after Main Menu")
	check(not _tree().paused, "tree is unpaused in the menu")
	main.queue_free()
	await _tree().process_frame
	GameSettings.reset_defaults()


func test_main_menu_daily_flow() -> void:
	GameSettings.reset_defaults()
	var main: Node = load("res://scenes/main.tscn").instantiate()
	_tree().root.add_child(main)
	for _i in 4:
		await _tree().physics_frame
	main.call("_return_to_menu")
	for _i in 3:
		await _tree().process_frame
	var menu := main.get_node("MainMenu") as MainMenu
	menu.get_button("daily").pressed.emit()
	for _i in 2:
		await _tree().process_frame
	var select := main.get_node("HeroSelect") as HeroSelect
	check(select != null and select.is_open(), "DAILY RIFT opens hero select")
	var badge := select.find_child("DailyBadge", true, false) as Label
	check(badge != null and badge.visible, "daily hero select shows the daily badge")
	select.select_hero("phantom")
	await _tree().process_frame
	select.confirm_selected()
	for _i in 4:
		await _tree().physics_frame
	var hero := main.get_node_or_null("Hero") as Hero
	check(hero != null and hero.hero_id == "phantom", "daily run starts the chosen hero")
	var survival := main.get_node_or_null("Survival") as SurvivalMode
	check(survival != null and survival.is_daily(), "daily run is flagged daily")
	check(survival != null and survival.get_run_seed() == DailyRift.seed_for_today(), "daily run uses today's seed")
	var wave_label := main.get_node("Hud/Root/WaveLabel") as Label
	check(wave_label != null and wave_label.text.contains("DAILY"), "HUD shows the daily wave label")
	main.queue_free()
	await _tree().process_frame
	DailyRift.clear_bests()
	GameSettings.reset_defaults()


func test_main_collection_page_flow() -> void:
	GameSettings.reset_defaults()
	Progression.instance.reset_profile()
	var main: Node = load("res://scenes/main.tscn").instantiate()
	_tree().root.add_child(main)
	for _i in 4:
		await _tree().physics_frame
	main.call("_return_to_menu")
	for _i in 3:
		await _tree().process_frame
	var menu := main.get_node("MainMenu") as MainMenu
	var page := main.get_node_or_null("CollectionPage") as CollectionPage
	check(page != null, "main has a collection page")
	check(page != null and not page.is_open(), "collection page starts closed")
	if menu != null:
		menu.get_button("collection").pressed.emit()
		await _tree().process_frame
	check(page != null and page.is_open(), "COLLECTION opens the collection page from the menu")
	if page != null:
		var text: String = page.get_text()
		check(text.contains("COLLECTION"), "collection page title")
		check(text.contains("HEROES & MASTERY"), "collection page has hero mastery")
		check(text.contains("DAILY MISSIONS"), "collection page lists daily missions")
		check(text.contains("UPGRADES"), "collection page lists upgrades")
		check(text.contains("FUSIONS"), "collection page lists fusions")
	await _press_action("pause")
	check(page != null and not page.is_open(), "Esc closes the collection page")
	await _tree().process_frame
	check(menu != null and menu.is_open(), "closing the collection page returns to the menu")
	main.queue_free()
	await _tree().process_frame
	Progression.instance.reset_profile()
	GameSettings.reset_defaults()


func test_main_settings_apply_audio_graphics_sensitivity() -> void:
	GameSettings.reset_defaults()
	var main: Node = load("res://scenes/main.tscn").instantiate()
	_tree().root.add_child(main)
	for _i in 6:
		await _tree().physics_frame
	var settings := main.get_node_or_null("SettingsPanel") as SettingsPanel
	var pause := main.get_node_or_null("PauseMenu") as PauseMenu
	var rig := main.get_node_or_null("CameraRig") as ThirdPersonCamera
	var sun := main.get_node_or_null("Sun") as DirectionalLight3D
	var provider := main.get_node_or_null("KeyboardMouseProvider") as KeyboardMouseProvider
	check(settings != null and rig != null and sun != null and provider != null, "settings, camera, sun and input exist")
	if settings == null or rig == null or sun == null or provider == null:
		main.queue_free()
		await _tree().process_frame
		return
	await _press_action("pause")
	check(pause != null and pause.is_open(), "pause opens")
	if pause != null:
		pause.get_button("settings").pressed.emit()
		await _tree().process_frame
	check(settings.is_open(), "settings open from pause")
	# Volume.
	settings.set_volume_percent(50.0)
	check(absf(GameSettings.master_volume - 0.5) < 0.001, "volume setting stored")
	var bus: int = AudioServer.get_bus_index("Master")
	check(bus >= 0, "master audio bus exists")
	if bus >= 0:
		check(absf(AudioServer.get_bus_volume_db(bus) - linear_to_db(0.5)) < 0.1, "master bus volume follows the slider")
		check(not AudioServer.is_bus_mute(bus), "bus unmuted at 50%")
	settings.set_volume_percent(0.0)
	if bus >= 0:
		check(AudioServer.is_bus_mute(bus), "0% volume mutes the master bus")
	settings.set_volume_percent(80.0)
	if bus >= 0:
		check(not AudioServer.is_bus_mute(bus), "restoring volume unmutes")
		check(absf(AudioServer.get_bus_volume_db(bus) - linear_to_db(0.8)) < 0.1, "bus volume restored")
	# Graphics presets.
	settings.set_graphics_preset("low")
	await _tree().process_frame
	check(absf(main.get_viewport().scaling_3d_scale - 0.7) < 0.001, "low preset scales 3D resolution to 70%")
	check(not sun.shadow_enabled, "low preset turns shadows off")
	check_eq(String(Progression.instance.get_saved_settings().get("graphics_preset", "")), "low", "graphics preset is saved in the profile")
	check(absf(float(Progression.instance.get_saved_settings().get("master_volume", 0.0)) - 0.8) < 0.001, "volume change is saved in the profile")
	settings.set_graphics_preset("medium")
	await _tree().process_frame
	check(absf(main.get_viewport().scaling_3d_scale - 0.85) < 0.001, "medium preset scales 3D resolution to 85%")
	check(sun.shadow_enabled, "medium preset keeps shadows")
	settings.set_graphics_preset("high")
	await _tree().process_frame
	check(absf(main.get_viewport().scaling_3d_scale - 1.0) < 0.001, "high preset uses full 3D resolution")
	check(sun.shadow_enabled, "high preset keeps shadows")
	# Back out to the run: Esc closes settings (pause stays), Esc resumes.
	await _press_action("pause")
	check(not settings.is_open(), "Esc closes settings")
	check(pause != null and pause.is_open(), "pause is shown again after settings")
	await _press_action("pause")
	check(pause != null and not pause.is_open(), "Esc resumes the run")
	check(not _tree().paused, "run unpaused for the sensitivity check")
	# Sensitivity scales mouse look.
	settings.set_sensitivity_percent(200.0)
	check(absf(float(Progression.instance.get_saved_settings().get("look_sensitivity", 0.0)) - 2.0) < 0.001, "look sensitivity is saved in the profile")
	var yaw_before: float = rig.yaw
	var motion := InputEventMouseMotion.new()
	motion.relative = Vector2(100.0, 0.0)
	provider._input(motion)
	for _i in 3:
		await _tree().physics_frame
	var look_data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/input.json"))
	var expected: float = 100.0 * float(look_data["mouse_look_sensitivity"]) * 2.0
	check(absf((yaw_before - rig.yaw) - expected) < 0.05, "look sensitivity scales mouse look in main")
	settings.set_sensitivity_percent(100.0)
	settings.hide_panel()
	main.queue_free()
	await _tree().process_frame
	GameSettings.reset_defaults()


func test_main_break_reminder_flow() -> void:
	GameSettings.reset_defaults()
	var main: Node = load("res://scenes/main.tscn").instantiate()
	_tree().root.add_child(main)
	for _i in 4:
		await _tree().physics_frame
	GameSettings.break_reminder_enabled = true
	GameSettings.break_reminder_minutes = 0.02
	var reminder := main.get_node_or_null("BreakReminder") as BreakReminder
	var hero := main.get_node_or_null("Hero") as Hero
	check(reminder != null and hero != null, "break reminder and hero exist")
	if reminder == null or hero == null:
		main.queue_free()
		await _tree().process_frame
		return
	var opened: bool = false
	for _i in 260:
		await _tree().process_frame
		if reminder.is_open():
			opened = true
			break
	check(opened, "break reminder opens after the configured play time")
	check(_tree().paused, "break reminder pauses the run")
	var frozen: Vector3 = hero.global_position
	Input.action_press("move_forward")
	for _i in 8:
		await _tree().physics_frame
	Input.action_release("move_forward")
	check(hero.global_position.distance_to(frozen) < 0.05, "hero is frozen while the break reminder is open")
	await _press_action("pause")
	check(not reminder.is_open(), "Esc / keep playing closes the break reminder")
	check(not _tree().paused, "closing the reminder unpauses the run")
	# Wait for the next reminder and pick MAIN MENU.
	var reopened: bool = false
	for _i in 260:
		await _tree().process_frame
		if reminder.is_open():
			reopened = true
			break
	check(reopened, "reminder returns after the timer resets")
	reminder.get_button("menu").pressed.emit()
	for _i in 3:
		await _tree().process_frame
	check(main.get_node_or_null("Hero") == null, "MAIN MENU from the reminder tears down the run")
	var menu := main.get_node_or_null("MainMenu") as MainMenu
	check(menu != null and menu.is_open(), "MAIN MENU from the reminder opens the menu")
	check(not _tree().paused, "menu is unpaused")
	main.queue_free()
	await _tree().process_frame
	GameSettings.reset_defaults()


func test_break_reminder_switch_off_skips() -> void:
	GameSettings.reset_defaults()
	var main: Node = load("res://scenes/main.tscn").instantiate()
	_tree().root.add_child(main)
	for _i in 4:
		await _tree().physics_frame
	GameSettings.break_reminder_enabled = false
	GameSettings.break_reminder_minutes = 0.01
	for _i in 120:
		await _tree().process_frame
	var reminder := main.get_node_or_null("BreakReminder") as BreakReminder
	check(reminder != null and not reminder.is_open(), "disabled break reminder never opens")
	check(not _tree().paused, "run stays unpaused when the reminder is off")
	main.queue_free()
	await _tree().process_frame
	GameSettings.reset_defaults()


func _press_action(action: String) -> void:
	Input.action_press(action)
	for _i in 2:
		await _tree().physics_frame
	Input.action_release(action)
	for _i in 2:
		await _tree().physics_frame
