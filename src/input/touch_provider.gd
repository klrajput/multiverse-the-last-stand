class_name TouchProvider
extends Control
## Touch provider + minimal on-screen controls: floating left stick, right-drag look,
## and action buttons. It draws in canvas coordinates and emits the same InputCommand.

const INPUT_DATA_PATH: String = "res://data/input.json"
const COLOR_STICK: Color = Color(0.098, 0.059, 0.231, 0.55)
const COLOR_STICK_EDGE: Color = Color(0.098, 0.941, 0.847, 0.9)
const COLOR_BUTTON: Color = Color(0.098, 0.059, 0.231, 0.6)
const COLOR_BUTTON_EDGE: Color = Color(0.969, 0.957, 1.0, 0.75)
const COLOR_BUTTON_HELD: Color = Color(0.098, 0.941, 0.847, 0.85)
const COLOR_TEXT: Color = Color(0.969, 0.957, 1.0, 1.0)
const BUTTON_HIT_SCALE: float = 1.1

var active: bool = true
var _data: Dictionary = {}
var _buttons: Dictionary = {}
var _stick_radius: float = 0.0
var _stick_deadzone: float = 0.0
var _touch_look_sensitivity: float = 0.0

var _stick_touch: int = -1
var _stick_origin: Vector2 = Vector2.ZERO
var _stick_current: Vector2 = Vector2.ZERO
var _look_touch: int = -1
var _look_accum: Vector2 = Vector2.ZERO
var _button_touches: Dictionary = {}
var _pending: Dictionary = {}
var _held: Dictionary = {}


func _ready() -> void:
	_data = _load_data()
	_buttons = _data["touch_buttons"]
	_stick_radius = float(_data["touch_stick_radius"])
	_stick_deadzone = float(_data["touch_stick_deadzone"])
	_touch_look_sensitivity = float(_data["touch_look_sensitivity"])
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var viewport := get_viewport()
	if viewport != null and not viewport.size_changed.is_connected(_sync_size):
		viewport.size_changed.connect(_sync_size)
	_sync_size()


func _input(event: InputEvent) -> void:
	if not active:
		return
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed:
			_on_touch_down(touch.index, touch.position)
		else:
			_on_touch_up(touch.index)
	elif event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		_on_touch_drag(drag.index, drag.position, drag.relative)


func set_active(value: bool) -> void:
	if active == value:
		return
	active = value
	if not active:
		reset_state()
	queue_redraw()


func is_active() -> bool:
	return active


func reset_state() -> void:
	_stick_touch = -1
	_stick_origin = Vector2.ZERO
	_stick_current = Vector2.ZERO
	_look_touch = -1
	_look_accum = Vector2.ZERO
	_button_touches.clear()
	_pending.clear()
	_held.clear()


func poll(_delta: float) -> InputCommand:
	var command := InputCommand.new()
	if not active:
		return command
	if _stick_touch != -1:
		var offset: Vector2 = (_stick_current - _stick_origin) / _stick_radius
		if offset.length() > 1.0:
			offset = offset.normalized()
		if offset.length() >= _stick_deadzone:
			command.move = Vector2(offset.x, -offset.y)
	command.look = _look_accum * _touch_look_sensitivity
	_look_accum = Vector2.ZERO
	command.attack = _consume("attack")
	command.ability_1 = _consume("ability_1")
	command.ability_2 = _consume("ability_2")
	command.ultimate = _consume("ultimate")
	command.jump = _consume("jump")
	command.dodge = _consume("dodge")
	return command


func get_button_center(action: String) -> Vector2:
	var button: Dictionary = _buttons[action]
	var fraction: Array = button["position"]
	return Vector2(float(fraction[0]) * size.x, float(fraction[1]) * size.y)


func get_button_radius(action: String) -> float:
	var button: Dictionary = _buttons[action]
	return float(button["radius"])


func _consume(action: String) -> bool:
	if not _pending.get(action, false):
		return false
	_pending.erase(action)
	return true


func _on_touch_down(index: int, position: Vector2) -> void:
	var button: String = _button_at(position)
	if button != "":
		_button_touches[index] = button
		_pending[button] = true
		_held[button] = true
		queue_redraw()
		return
	if position.x < size.x * 0.5 and _stick_touch == -1:
		_stick_touch = index
		_stick_origin = position
		_stick_current = position
		queue_redraw()
	elif _look_touch == -1:
		_look_touch = index


func _on_touch_drag(index: int, position: Vector2, relative: Vector2) -> void:
	if index == _stick_touch:
		_stick_current = position
		queue_redraw()
	elif index == _look_touch:
		_look_accum += relative


func _on_touch_up(index: int) -> void:
	if _button_touches.has(index):
		var action: String = _button_touches[index]
		_button_touches.erase(index)
		_held.erase(action)
		queue_redraw()
	if index == _stick_touch:
		_stick_touch = -1
		queue_redraw()
	if index == _look_touch:
		_look_touch = -1


func _button_at(position: Vector2) -> String:
	for action: String in _buttons:
		if position.distance_to(get_button_center(action)) <= get_button_radius(action) * BUTTON_HIT_SCALE:
			return action
	return ""


func _sync_size() -> void:
	if get_viewport() == null:
		return
	size = get_viewport_rect().size
	queue_redraw()


func _draw() -> void:
	if _data.is_empty() or not active:
		return
	var font: Font = ThemeDB.fallback_font

	var base_center: Vector2
	var knob_center: Vector2
	if _stick_touch != -1:
		base_center = _stick_origin
		var offset: Vector2 = _stick_current - _stick_origin
		if offset.length() > _stick_radius:
			offset = offset.normalized() * _stick_radius
		knob_center = base_center + offset
	else:
		var idle: Array = _data["touch_idle_stick_position"]
		base_center = Vector2(float(idle[0]) * size.x, float(idle[1]) * size.y)
		knob_center = base_center
	draw_circle(base_center, _stick_radius, COLOR_STICK)
	draw_arc(base_center, _stick_radius, 0.0, TAU, 48, COLOR_STICK_EDGE, 3.0, true)
	draw_circle(knob_center, _stick_radius * 0.42, COLOR_STICK_EDGE)

	for action: String in _buttons:
		var center: Vector2 = get_button_center(action)
		var radius: float = get_button_radius(action)
		var held: bool = _held.get(action, false)
		draw_circle(center, radius, COLOR_BUTTON_HELD if held else COLOR_BUTTON)
		draw_arc(center, radius, 0.0, TAU, 40, COLOR_BUTTON_EDGE, 2.5, true)
		var label: String = String(_buttons[action]["label"])
		var font_size: int = 18 if radius >= 45.0 else 14
		var text_size: Vector2 = font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
		draw_string(font, center - text_size * 0.5 + Vector2(0.0, text_size.y * 0.35), label, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, COLOR_TEXT)


func _load_data() -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(INPUT_DATA_PATH))
	if parsed is Dictionary:
		return parsed
	push_error("touch_provider: failed to parse " + INPUT_DATA_PATH)
	return {}
