class_name SettingsPanel
extends CanvasLayer
## Minimal T04 settings overlay with the camera shake slider (full settings: T10).
## Open/close with Esc (handled by main.gd).

const VOID: Color = Color(0.105882, 0.0588235, 0.231373, 1.0)
const PAPER: Color = Color(0.968627, 0.956863, 1.0, 1.0)
const FRACTURE: Color = Color(0.0980392, 0.941176, 0.847059, 1.0)
const DIM: Color = Color(0.62, 0.58, 0.78, 1.0)

var _root: Control
var _slider: HSlider
var _value_label: Label
var _open: bool = false


func _ready() -> void:
	layer = 15
	_build()
	hide_panel()


func toggle() -> void:
	if _open:
		hide_panel()
	else:
		show_panel()


func show_panel() -> void:
	_open = true
	_root.visible = true
	_slider.value = roundf(clampf(GameSettings.camera_shake_scale, 0.0, 1.0) * 100.0)
	_update_label()


func hide_panel() -> void:
	_open = false
	if _root != null:
		_root.visible = false


func is_open() -> bool:
	return _open


func set_shake_percent(percent: float) -> void:
	_slider.value = clampf(percent, 0.0, 100.0)
	_on_shake_changed(_slider.value)


func get_shake_percent() -> float:
	return _slider.value


func _on_shake_changed(value: float) -> void:
	GameSettings.camera_shake_scale = clampf(value / 100.0, 0.0, 1.0)
	_update_label()


func _update_label() -> void:
	_value_label.text = "%d%%" % int(round(_slider.value))


func _build() -> void:
	_root = Control.new()
	_root.name = "Root"
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.theme = UiTheme.get_theme()
	add_child(_root)

	var dim := ColorRect.new()
	dim.name = "Dim"
	dim.color = Color(VOID, 0.55)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.add_child(dim)

	var center := CenterContainer.new()
	center.name = "Center"
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.add_child(center)

	var panel := PanelContainer.new()
	panel.name = "Panel"
	panel.custom_minimum_size = Vector2(460.0, 240.0)
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color(0.16, 0.09, 0.34, 0.98)
	panel_style.border_color = FRACTURE
	panel_style.set_border_width_all(2)
	panel_style.set_corner_radius_all(8)
	panel_style.set_content_margin_all(24)
	panel.add_theme_stylebox_override("panel", panel_style)
	center.add_child(panel)

	var column := VBoxContainer.new()
	column.name = "Column"
	column.add_theme_constant_override("separation", 18)
	panel.add_child(column)

	var title := Label.new()
	title.name = "Title"
	title.text = "SETTINGS"
	title.add_theme_color_override("font_color", PAPER)
	title.add_theme_font_size_override("font_size", 28)
	title.add_theme_font_override("font", UiTheme.title_font())
	column.add_child(title)

	var row := HBoxContainer.new()
	row.name = "ShakeRow"
	row.add_theme_constant_override("separation", 14)
	column.add_child(row)

	var shake_label := Label.new()
	shake_label.name = "ShakeLabel"
	shake_label.text = "Camera shake"
	shake_label.custom_minimum_size = Vector2(150.0, 0.0)
	shake_label.add_theme_color_override("font_color", PAPER)
	shake_label.add_theme_font_size_override("font_size", 20)
	row.add_child(shake_label)

	_slider = HSlider.new()
	_slider.name = "ShakeSlider"
	_slider.min_value = 0.0
	_slider.max_value = 100.0
	_slider.step = 1.0
	_slider.value = 100.0
	_slider.custom_minimum_size = Vector2(200.0, 28.0)
	_slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(_slider)
	_slider.value_changed.connect(_on_shake_changed)

	_value_label = Label.new()
	_value_label.name = "ShakeValue"
	_value_label.text = "100%"
	_value_label.custom_minimum_size = Vector2(56.0, 0.0)
	_value_label.add_theme_color_override("font_color", FRACTURE)
	_value_label.add_theme_font_size_override("font_size", 20)
	row.add_child(_value_label)

	var hint := Label.new()
	hint.name = "Hint"
	hint.text = "0% turns camera shake off.   Esc: close"
	hint.add_theme_color_override("font_color", DIM)
	hint.add_theme_font_size_override("font_size", 16)
	column.add_child(hint)
