class_name MainMenu
extends CanvasLayer
## T10 main menu: PLAY, DAILY RIFT, SETTINGS, QUIT over the rotating stage hero.
## Mouse / touch buttons; keys 1 / 2 / 3 also trigger the first three actions.

signal play_requested
signal arena_requested
signal lan_requested
signal daily_requested
signal collection_requested
signal settings_requested
signal credits_requested
signal quit_requested

var _root: Control
var _open: bool = false
var _buttons: Dictionary = {}
var _profile_label: Label
var _notice_label: Label


func _ready() -> void:
	layer = 60
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()
	hide_menu()


func open() -> void:
	_refresh_profile()
	_open = true
	_root.visible = true
	if _buttons.has("play"):
		(_buttons["play"] as ShardButton).grab_focus()


func _refresh_profile() -> void:
	if _profile_label == null:
		return
	Progression.instance.ensure_loaded()
	var player: Dictionary = Progression.instance.get_player_progress()
	var missions: Array[Dictionary] = Progression.instance.get_missions()
	_profile_label.text = "LV %d  ·  %d CREDITS  ·  MISSIONS %d / %d" % [int(player["level"]), Progression.instance.get_credits(), Progression.instance.get_completed_mission_count(), missions.size()]


func get_profile_text() -> String:
	return _profile_label.text if _profile_label != null else ""


func show_notice(text: String) -> void:
	if _notice_label == null:
		return
	_notice_label.text = text
	_notice_label.visible = text != ""


func clear_notice() -> void:
	show_notice("")


func get_notice_text() -> String:
	return _notice_label.text if _notice_label != null else ""


func hide_menu() -> void:
	_open = false
	if _root != null:
		_root.visible = false


func is_open() -> bool:
	return _open


func get_button(which: String) -> ShardButton:
	return _buttons.get(which) as ShardButton


func handle_command(command: InputCommand) -> void:
	if not _open:
		return
	if command.choice == 1:
		play_requested.emit()
	elif command.choice == 2:
		arena_requested.emit()
	elif command.choice == 3:
		daily_requested.emit()


func _build() -> void:
	_root = Control.new()
	_root.name = "Root"
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.theme = UiTheme.get_theme()
	add_child(_root)
	_root.add_child(UiTheme.dim_rect(0.2))

	var panel := PanelContainer.new()
	panel.name = "Panel"
	panel.anchor_left = 0.0
	panel.anchor_right = 0.0
	panel.anchor_top = 0.0
	panel.anchor_bottom = 1.0
	panel.offset_left = 48.0
	panel.offset_right = 512.0
	panel.offset_top = 20.0
	panel.offset_bottom = -20.0
	panel.add_theme_stylebox_override("panel", UiTheme.panel_style(UiTheme.FRACTURE, UiTheme.PANEL_BG, 2, 20))
	_root.add_child(panel)

	var column := VBoxContainer.new()
	column.name = "Column"
	column.add_theme_constant_override("separation", 6)
	panel.add_child(column)

	var tag := UiTheme.label("NEO EARTH · LAST STAND", 14, UiTheme.FRACTURE, false, 4)
	tag.name = "Tag"
	column.add_child(tag)

	var title := UiTheme.label("MULTIVERSE", 46, UiTheme.VOLT, true, 10)
	title.name = "Title"
	column.add_child(title)

	var subtitle := UiTheme.label("THE LAST STAND", 24, UiTheme.FRACTURE, true, 8)
	subtitle.name = "Subtitle"
	column.add_child(subtitle)

	var tagline := UiTheme.label("Three heroes. Five waves. One Void Beast.\nSurvive Neo Earth's last stand - or fight 3 bots in the Arena.", 14, UiTheme.DIM)
	tagline.name = "Tagline"
	tagline.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(tagline)

	_profile_label = UiTheme.label("LV 1  ·  0 CREDITS  ·  MISSIONS 0 / 3", 14, UiTheme.FRACTURE, false, 4)
	_profile_label.name = "ProfileLine"
	_profile_label.add_theme_font_override("font", UiTheme.bold_font())
	column.add_child(_profile_label)

	_notice_label = UiTheme.label("", 14, UiTheme.VOLT, false, 4)
	_notice_label.name = "NoticeLine"
	_notice_label.add_theme_font_override("font", UiTheme.bold_font())
	_notice_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_notice_label.visible = false
	column.add_child(_notice_label)

	var spacer := Control.new()
	spacer.name = "Spacer"
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(spacer)

	_buttons["play"] = _make_button(column, "Play", "PLAY", "primary", UiTheme.VOLT, 23, 46.0)
	(_buttons["play"] as ShardButton).pressed.connect(func() -> void: play_requested.emit())
	_buttons["arena"] = _make_button(column, "Arena", "ARENA · 4 PLAYER FFA", "secondary", UiTheme.FRACTURE, 19, 40.0)
	(_buttons["arena"] as ShardButton).pressed.connect(func() -> void: arena_requested.emit())
	_buttons["lan"] = _make_button(column, "Lan", "LAN ARENA · HOST / JOIN", "secondary", UiTheme.VOLT, 18, 40.0)
	(_buttons["lan"] as ShardButton).pressed.connect(func() -> void: lan_requested.emit())
	_buttons["daily"] = _make_button(column, "Daily", "DAILY RIFT", "secondary", UiTheme.PHANTOM, 19, 40.0)
	(_buttons["daily"] as ShardButton).pressed.connect(func() -> void: daily_requested.emit())
	_buttons["collection"] = _make_button(column, "Collection", "COLLECTION", "secondary", UiTheme.FRACTURE, 19, 40.0)
	(_buttons["collection"] as ShardButton).pressed.connect(func() -> void: collection_requested.emit())
	_buttons["settings"] = _make_button(column, "Settings", "SETTINGS", "secondary", UiTheme.FRACTURE, 19, 40.0)
	(_buttons["settings"] as ShardButton).pressed.connect(func() -> void: settings_requested.emit())
	_buttons["credits"] = _make_button(column, "Credits", "CREDITS", "ghost", UiTheme.FRACTURE, 17, 36.0)
	(_buttons["credits"] as ShardButton).pressed.connect(func() -> void: credits_requested.emit())
	_buttons["quit"] = _make_button(column, "Quit", "QUIT", "ghost", UiTheme.FRACTURE, 16, 32.0)
	(_buttons["quit"] as ShardButton).pressed.connect(func() -> void: quit_requested.emit())
	var mobile: bool = OS.has_feature("mobile") or DisplayServer.is_touchscreen_available()
	(_buttons["quit"] as ShardButton).visible = not mobile

	var hint := UiTheme.label("1 · PLAY   2 · ARENA   3 · DAILY RIFT   ENTER · SELECT", 11, UiTheme.DIM)
	hint.name = "Hint"
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(hint)


func _make_button(parent: Control, key: String, text: String, variant: String, accent: Color, font_size: int, height: float) -> ShardButton:
	var button := ShardButton.new()
	button.name = "Button_" + key
	button.configure(text, variant, accent, font_size, Vector2(0.0, height))
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(button)
	return button
