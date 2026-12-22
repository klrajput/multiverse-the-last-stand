class_name BreakReminder
extends CanvasLayer
## T10 break reminder: shown after the configured play time (data/settings.json,
## 60 min by default). Switchable off in Settings. Offers KEEP PLAYING or MAIN MENU.

signal continue_requested
signal menu_requested

var _root: Control
var _body: Label
var _open: bool = false
var _buttons: Dictionary = {}


func _ready() -> void:
	layer = 74
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()
	hide_reminder()


func open(minutes: float) -> void:
	_body.text = "You've been playing for %s. Stretch, hydrate and look away from the screen for a moment." % _format_minutes(minutes)
	_open = true
	_root.visible = true
	if _buttons.has("keep"):
		(_buttons["keep"] as ShardButton).grab_focus()


func hide_reminder() -> void:
	_open = false
	if _root != null:
		_root.visible = false


func is_open() -> bool:
	return _open


func get_button(which: String) -> ShardButton:
	return _buttons.get(which) as ShardButton


func _format_minutes(minutes: float) -> String:
	if minutes >= 1.0:
		return "%d minutes" % int(round(minutes))
	return "%d seconds" % int(round(minutes * 60.0))


func _build() -> void:
	_root = Control.new()
	_root.name = "Root"
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.theme = UiTheme.get_theme()
	add_child(_root)
	_root.add_child(UiTheme.dim_rect(0.68))

	var center := CenterContainer.new()
	center.name = "Center"
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.add_child(center)

	var panel := PanelContainer.new()
	panel.name = "Panel"
	panel.custom_minimum_size = Vector2(580.0, 0.0)
	panel.add_theme_stylebox_override("panel", UiTheme.panel_style(UiTheme.VOLT, UiTheme.PANEL_BG_SOLID, 2, 30))
	center.add_child(panel)

	var column := VBoxContainer.new()
	column.name = "Column"
	column.add_theme_constant_override("separation", 16)
	panel.add_child(column)

	column.add_child(UiTheme.label("HEALTHY HEROES PLAY LONGER", 14, UiTheme.FRACTURE, false, 4))
	var title := UiTheme.label("TAKE A BREAK?", 42, UiTheme.VOLT, true, 8)
	title.name = "Title"
	column.add_child(title)
	_body = UiTheme.label("", 19, UiTheme.PAPER)
	_body.name = "Body"
	_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_body)

	_buttons["keep"] = _make_button(column, "KeepPlaying", "KEEP PLAYING", "primary", UiTheme.VOLT, 24, 58.0)
	(_buttons["keep"] as ShardButton).pressed.connect(func() -> void: continue_requested.emit())
	_buttons["menu"] = _make_button(column, "MainMenu", "MAIN MENU", "secondary", UiTheme.FRACTURE, 19, 48.0)
	(_buttons["menu"] as ShardButton).pressed.connect(func() -> void: menu_requested.emit())

	var hint := UiTheme.label("You can switch this reminder off in Settings.", 14, UiTheme.DIM)
	hint.name = "Hint"
	column.add_child(hint)


func _make_button(parent: Control, key: String, text: String, variant: String, accent: Color, font_size: int, height: float) -> ShardButton:
	var button := ShardButton.new()
	button.name = "Button_" + key
	button.configure(text, variant, accent, font_size, Vector2(0.0, height))
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(button)
	return button
