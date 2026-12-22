class_name ResultOverlay
extends CanvasLayer
## Minimal win/lose overlay with a large "Run again" button (T05).
## Full results screen with stats is T10.

signal restart_requested
signal daily_requested

const VOID: Color = Color(0.105882, 0.0588235, 0.231373, 1.0)
const PAPER: Color = Color(0.968627, 0.956863, 1.0, 1.0)
const VOLT: Color = Color(1.0, 0.898039, 0.0, 1.0)
const TITAN: Color = Color(1.0, 0.419608, 0.101961, 1.0)
const FRACTURE: Color = Color(0.0980392, 0.941176, 0.847059, 1.0)

var _root: Control
var _title: Label
var _subtitle: Label
var _button: Button
var _daily_button: Button
var _shown: bool = false


func _ready() -> void:
	layer = 30
	_build()
	hide_result()


func show_result(victory: bool, subtitle: String) -> void:
	_title.text = "VICTORY" if victory else "DEFEATED"
	_title.add_theme_color_override("font_color", VOLT if victory else TITAN)
	_subtitle.text = subtitle
	_root.visible = true
	_shown = true
	_button.grab_focus()


func hide_result() -> void:
	_shown = false
	if _root != null:
		_root.visible = false


func is_shown() -> bool:
	return _shown


func get_title_text() -> String:
	return _title.text


func get_subtitle_text() -> String:
	return _subtitle.text


func _on_button_pressed() -> void:
	restart_requested.emit()


func _on_daily_pressed() -> void:
	daily_requested.emit()


func _build() -> void:
	_root = Control.new()
	_root.name = "Root"
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.theme = UiTheme.get_theme()
	add_child(_root)

	var dim := ColorRect.new()
	dim.name = "Dim"
	dim.color = Color(VOID, 0.62)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.add_child(dim)

	var center := CenterContainer.new()
	center.name = "Center"
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.add_child(center)

	var panel := PanelContainer.new()
	panel.name = "Panel"
	panel.custom_minimum_size = Vector2(580.0, 420.0)
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color(0.16, 0.09, 0.34, 0.98)
	panel_style.border_color = FRACTURE
	panel_style.set_border_width_all(2)
	panel_style.set_corner_radius_all(10)
	panel_style.set_content_margin_all(32)
	panel.add_theme_stylebox_override("panel", panel_style)
	center.add_child(panel)

	var column := VBoxContainer.new()
	column.name = "Column"
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", 20)
	panel.add_child(column)

	_title = Label.new()
	_title.name = "Title"
	_title.text = "VICTORY"
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.add_theme_font_size_override("font_size", 64)
	_title.add_theme_font_override("font", UiTheme.title_font())
	_title.add_theme_color_override("font_color", VOLT)
	_title.add_theme_color_override("font_outline_color", VOID)
	_title.add_theme_constant_override("outline_size", 10)
	column.add_child(_title)

	_subtitle = Label.new()
	_subtitle.name = "Subtitle"
	_subtitle.text = ""
	_subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_subtitle.add_theme_font_size_override("font_size", 20)
	_subtitle.add_theme_color_override("font_color", PAPER)
	column.add_child(_subtitle)

	_button = Button.new()
	_button.name = "RunAgain"
	_button.text = "RUN AGAIN"
	_button.custom_minimum_size = Vector2(420.0, 84.0)
	_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_button.add_theme_font_size_override("font_size", 32)
	_button.add_theme_stylebox_override("normal", _button_box(VOLT, VOID))
	_button.add_theme_stylebox_override("hover", _button_box(PAPER, FRACTURE))
	_button.add_theme_stylebox_override("pressed", _button_box(FRACTURE, VOID))
	_button.add_theme_stylebox_override("focus", _button_box(VOLT, PAPER))
	_button.add_theme_color_override("font_color", VOID)
	_button.add_theme_color_override("font_hover_color", VOID)
	_button.add_theme_color_override("font_pressed_color", VOID)
	_button.add_theme_color_override("font_focus_color", VOID)
	column.add_child(_button)
	_button.pressed.connect(_on_button_pressed)

	_daily_button = Button.new()
	_daily_button.name = "DailyRift"
	_daily_button.text = "DAILY RIFT"
	_daily_button.custom_minimum_size = Vector2(420.0, 56.0)
	_daily_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_daily_button.add_theme_font_size_override("font_size", 22)
	_daily_button.add_theme_stylebox_override("normal", _button_box(Color(0.16, 0.09, 0.34, 0.98), FRACTURE))
	_daily_button.add_theme_stylebox_override("hover", _button_box(Color(0.22, 0.13, 0.44, 1.0), VOLT))
	_daily_button.add_theme_stylebox_override("pressed", _button_box(Color(0.12, 0.07, 0.28, 1.0), VOLT))
	_daily_button.add_theme_stylebox_override("focus", _button_box(Color(0.16, 0.09, 0.34, 0.98), VOLT))
	for color_name in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		_daily_button.add_theme_color_override(color_name, PAPER)
	column.add_child(_daily_button)
	_daily_button.pressed.connect(_on_daily_pressed)


func _button_box(fill: Color, border: Color) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = border
	box.set_border_width_all(3)
	box.set_corner_radius_all(8)
	box.set_content_margin_all(16)
	return box
