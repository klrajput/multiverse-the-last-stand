class_name SettingsPanel
extends CanvasLayer
## T10 settings: master volume, look sensitivity, camera shake, graphics preset
## and the break reminder toggle. Values apply immediately through GameSettings.

signal closed
signal setting_changed(key: String)

const VOID: Color = Color(0.105882, 0.0588235, 0.231373, 1.0)
const PAPER: Color = Color(0.968627, 0.956863, 1.0, 1.0)
const FRACTURE: Color = Color(0.0980392, 0.941176, 0.847059, 1.0)
const DIM: Color = Color(0.72, 0.68, 0.88, 1.0)

var _root: Control
var _open: bool = false
var _volume_slider: HSlider
var _volume_label: Label
var _sensitivity_slider: HSlider
var _sensitivity_label: Label
var _slider: HSlider
var _value_label: Label
var _graphics_option: OptionButton
var _break_toggle: CheckButton
var _break_value: Label
var _done_button: ShardButton


func _ready() -> void:
	layer = 72
	process_mode = Node.PROCESS_MODE_ALWAYS
	GameSettings.ensure_defaults()
	_build()
	hide_panel()


func toggle() -> void:
	if _open:
		hide_panel()
	else:
		show_panel()


func show_panel() -> void:
	GameSettings.ensure_defaults()
	_open = true
	_root.visible = true
	_volume_slider.value = roundf(GameSettings.master_volume * 100.0)
	_sensitivity_slider.value = roundf(GameSettings.look_sensitivity * 100.0)
	_slider.value = roundf(clampf(GameSettings.camera_shake_scale, 0.0, 1.0) * 100.0)
	var preset_index: int = GameSettings.GRAPHICS_PRESETS.find(GameSettings.graphics_preset)
	_graphics_option.select(maxi(preset_index, 0))
	_break_toggle.button_pressed = GameSettings.break_reminder_enabled
	_update_volume_label()
	_update_sensitivity_label()
	_update_shake_label()
	_update_break_label()
	_done_button.grab_focus()


func hide_panel() -> void:
	var was_open: bool = _open
	_open = false
	if _root != null:
		_root.visible = false
	if was_open:
		closed.emit()


func is_open() -> bool:
	return _open


func get_volume_percent() -> float:
	return _volume_slider.value


func set_volume_percent(percent: float) -> void:
	_volume_slider.value = clampf(percent, 0.0, 100.0)
	_on_volume_changed(_volume_slider.value)


func get_sensitivity_percent() -> float:
	return _sensitivity_slider.value


func set_sensitivity_percent(percent: float) -> void:
	_sensitivity_slider.value = clampf(percent, 25.0, 200.0)
	_on_sensitivity_changed(_sensitivity_slider.value)


func get_shake_percent() -> float:
	return _slider.value


func set_shake_percent(percent: float) -> void:
	_slider.value = clampf(percent, 0.0, 100.0)
	_on_shake_changed(_slider.value)


func get_graphics_preset() -> String:
	return GameSettings.graphics_preset


func set_graphics_preset(preset_name: String) -> void:
	var preset_index: int = GameSettings.GRAPHICS_PRESETS.find(preset_name)
	if preset_index < 0:
		return
	_graphics_option.select(preset_index)
	_on_graphics_selected(preset_index)


func is_break_reminder_enabled() -> bool:
	return GameSettings.break_reminder_enabled


func set_break_reminder_enabled(enabled: bool) -> void:
	_break_toggle.button_pressed = enabled
	_on_break_toggled(enabled)


func _on_volume_changed(value: float) -> void:
	GameSettings.master_volume = clampf(value / 100.0, 0.0, 1.0)
	_update_volume_label()
	setting_changed.emit("volume")


func _on_sensitivity_changed(value: float) -> void:
	GameSettings.look_sensitivity = clampf(value / 100.0, 0.25, 2.0)
	_update_sensitivity_label()
	setting_changed.emit("sensitivity")


func _on_shake_changed(value: float) -> void:
	GameSettings.camera_shake_scale = clampf(value / 100.0, 0.0, 1.0)
	_update_shake_label()
	setting_changed.emit("shake")


func _on_graphics_selected(index: int) -> void:
	if index < 0 or index >= GameSettings.GRAPHICS_PRESETS.size():
		return
	GameSettings.graphics_preset = GameSettings.GRAPHICS_PRESETS[index]
	setting_changed.emit("graphics")


func _on_break_toggled(enabled: bool) -> void:
	GameSettings.break_reminder_enabled = enabled
	_update_break_label()
	setting_changed.emit("break")


func _on_done_pressed() -> void:
	hide_panel()


func _update_volume_label() -> void:
	_volume_label.text = "%d%%" % int(round(_volume_slider.value))


func _update_sensitivity_label() -> void:
	_sensitivity_label.text = "%d%%" % int(round(_sensitivity_slider.value))


func _update_shake_label() -> void:
	_value_label.text = "%d%%" % int(round(_slider.value))


func _update_break_label() -> void:
	if _break_toggle.button_pressed:
		_break_value.text = "%d min" % int(round(GameSettings.break_reminder_minutes))
	else:
		_break_value.text = "off"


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
	panel.custom_minimum_size = Vector2(620.0, 0.0)
	panel.add_theme_stylebox_override("panel", UiTheme.panel_style(FRACTURE, Color(0.16, 0.09, 0.34, 0.985), 2, 28))
	center.add_child(panel)

	var column := VBoxContainer.new()
	column.name = "Column"
	column.add_theme_constant_override("separation", 14)
	panel.add_child(column)

	var title := UiTheme.label("SETTINGS", 36, PAPER, true, 8)
	title.name = "Title"
	column.add_child(title)

	_volume_slider = HSlider.new()
	_volume_label = Label.new()
	_build_slider_row(column, "Volume", "VolumeRow", "VolumeSlider", "VolumeValue", 0.0, 100.0, 1.0, _volume_slider, _volume_label, _on_volume_changed)
	_sensitivity_slider = HSlider.new()
	_sensitivity_label = Label.new()
	_build_slider_row(column, "Look sensitivity", "SensitivityRow", "SensitivitySlider", "SensitivityValue", 25.0, 200.0, 5.0, _sensitivity_slider, _sensitivity_label, _on_sensitivity_changed)
	_slider = HSlider.new()
	_value_label = Label.new()
	_build_slider_row(column, "Camera shake", "ShakeRow", "ShakeSlider", "ShakeValue", 0.0, 100.0, 1.0, _slider, _value_label, _on_shake_changed)

	# Graphics preset.
	var graphics_row := HBoxContainer.new()
	graphics_row.name = "GraphicsRow"
	graphics_row.add_theme_constant_override("separation", 14)
	column.add_child(graphics_row)
	var graphics_label := UiTheme.label("Graphics preset", 20, PAPER)
	graphics_label.name = "GraphicsLabel"
	graphics_label.custom_minimum_size = Vector2(190.0, 0.0)
	graphics_row.add_child(graphics_label)
	_graphics_option = OptionButton.new()
	_graphics_option.name = "GraphicsOption"
	_graphics_option.custom_minimum_size = Vector2(210.0, 38.0)
	_graphics_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_graphics_option.add_theme_font_override("font", UiTheme.bold_font())
	_graphics_option.add_theme_font_size_override("font_size", 16)
	for preset_name: String in GameSettings.GRAPHICS_PRESETS:
		_graphics_option.add_item(preset_name.to_upper())
	graphics_row.add_child(_graphics_option)
	_graphics_option.item_selected.connect(_on_graphics_selected)
	graphics_row.add_child(UiTheme.label("shadows / 3D resolution / particles / FPS cap", 13, DIM))

	# Break reminder.
	var break_row := HBoxContainer.new()
	break_row.name = "BreakRow"
	break_row.add_theme_constant_override("separation", 14)
	column.add_child(break_row)
	var break_label := UiTheme.label("Break reminder", 20, PAPER)
	break_label.name = "BreakLabel"
	break_label.custom_minimum_size = Vector2(190.0, 0.0)
	break_row.add_child(break_label)
	_break_toggle = CheckButton.new()
	_break_toggle.name = "BreakToggle"
	_break_toggle.text = "Enabled"
	_break_toggle.add_theme_font_override("font", UiTheme.bold_font())
	_break_toggle.add_theme_font_size_override("font_size", 16)
	_break_toggle.add_theme_color_override("font_color", PAPER)
	_break_toggle.add_theme_color_override("font_pressed_color", FRACTURE)
	_break_toggle.add_theme_color_override("font_hover_color", PAPER)
	break_row.add_child(_break_toggle)
	_break_toggle.toggled.connect(_on_break_toggled)
	_break_value = UiTheme.label("60 min", 18, FRACTURE, false, 0)
	_break_value.name = "BreakValue"
	_break_value.custom_minimum_size = Vector2(70.0, 0.0)
	break_row.add_child(_break_value)

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(spacer)

	var footer := HBoxContainer.new()
	footer.name = "Footer"
	footer.add_theme_constant_override("separation", 16)
	column.add_child(footer)
	var hint := UiTheme.label("Changes apply immediately.   Esc: close", 14, DIM)
	hint.name = "Hint"
	hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.add_child(hint)
	_done_button = ShardButton.new()
	_done_button.name = "Done"
	_done_button.configure("DONE", "primary", FRACTURE, 20, Vector2(190.0, 50.0))
	footer.add_child(_done_button)
	_done_button.pressed.connect(_on_done_pressed)


func _build_slider_row(parent: Control, title: String, row_name: String, slider_name: String, value_name: String, minimum: float, maximum: float, step: float, slider: HSlider, value_label: Label, callback: Callable) -> void:
	var row := HBoxContainer.new()
	row.name = row_name
	row.add_theme_constant_override("separation", 14)
	parent.add_child(row)
	var label := UiTheme.label(title, 20, PAPER)
	label.name = row_name.replace("Row", "Label")
	label.custom_minimum_size = Vector2(190.0, 0.0)
	row.add_child(label)
	slider.name = slider_name
	slider.min_value = minimum
	slider.max_value = maximum
	slider.step = step
	slider.custom_minimum_size = Vector2(260.0, 28.0)
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(slider)
	slider.value_changed.connect(callback)
	value_label.name = value_name
	value_label.text = ""
	value_label.custom_minimum_size = Vector2(64.0, 0.0)
	value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	value_label.add_theme_color_override("font_color", FRACTURE)
	value_label.add_theme_font_size_override("font_size", 20)
	value_label.add_theme_font_override("font", UiTheme.bold_font())
	row.add_child(value_label)
