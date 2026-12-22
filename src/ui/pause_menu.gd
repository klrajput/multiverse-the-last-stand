class_name PauseMenu
extends CanvasLayer
## T10 pause overlay: RESUME, SETTINGS, RESTART RUN, MAIN MENU. Esc resumes
## (handled by main.gd); Enter activates the focused button.

signal resume_requested
signal settings_requested
signal restart_requested
signal menu_requested

var _root: Control
var _subtitle: Label
var _open: bool = false
var _buttons: Dictionary = {}


func _ready() -> void:
	layer = 70
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()
	hide_menu()


func open(subtitle: String) -> void:
	_subtitle.text = subtitle
	_open = true
	_root.visible = true
	if _buttons.has("resume"):
		(_buttons["resume"] as ShardButton).grab_focus()


func hide_menu() -> void:
	_open = false
	if _root != null:
		_root.visible = false


func is_open() -> bool:
	return _open


func get_button(which: String) -> ShardButton:
	return _buttons.get(which) as ShardButton


func get_subtitle_text() -> String:
	return _subtitle.text


func _build() -> void:
	_root = Control.new()
	_root.name = "Root"
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.theme = UiTheme.get_theme()
	add_child(_root)
	_root.add_child(UiTheme.dim_rect(0.64))

	var center := CenterContainer.new()
	center.name = "Center"
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.add_child(center)

	var panel := PanelContainer.new()
	panel.name = "Panel"
	panel.custom_minimum_size = Vector2(480.0, 0.0)
	panel.add_theme_stylebox_override("panel", UiTheme.panel_style(UiTheme.VOLT, UiTheme.PANEL_BG_SOLID, 2, 28))
	center.add_child(panel)

	var column := VBoxContainer.new()
	column.name = "Column"
	column.add_theme_constant_override("separation", 12)
	panel.add_child(column)

	column.add_child(UiTheme.label("RUN PAUSED", 14, UiTheme.FRACTURE, false, 4))
	var title := UiTheme.label("PAUSED", 46, UiTheme.PAPER, true, 8)
	title.name = "Title"
	column.add_child(title)
	_subtitle = UiTheme.label("", 16, UiTheme.DIM)
	_subtitle.name = "Subtitle"
	column.add_child(_subtitle)

	_buttons["resume"] = _make_button(column, "Resume", "RESUME", "primary", UiTheme.VOLT, 28, 62.0)
	(_buttons["resume"] as ShardButton).pressed.connect(func() -> void: resume_requested.emit())
	_buttons["settings"] = _make_button(column, "Settings", "SETTINGS", "secondary", UiTheme.FRACTURE, 20, 52.0)
	(_buttons["settings"] as ShardButton).pressed.connect(func() -> void: settings_requested.emit())
	_buttons["restart"] = _make_button(column, "Restart", "RESTART RUN", "secondary", UiTheme.TITAN, 20, 52.0)
	(_buttons["restart"] as ShardButton).pressed.connect(func() -> void: restart_requested.emit())
	_buttons["menu"] = _make_button(column, "MainMenu", "MAIN MENU", "ghost", UiTheme.FRACTURE, 18, 46.0)
	(_buttons["menu"] as ShardButton).pressed.connect(func() -> void: menu_requested.emit())

	var hint := UiTheme.label("ESC · RESUME    ENTER · SELECT", 13, UiTheme.DIM)
	hint.name = "Hint"
	column.add_child(hint)


func _make_button(parent: Control, key: String, text: String, variant: String, accent: Color, font_size: int, height: float) -> ShardButton:
	var button := ShardButton.new()
	button.name = "Button_" + key
	button.configure(text, variant, accent, font_size, Vector2(0.0, height))
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(button)
	return button
