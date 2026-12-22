class_name KeyboardMouseProvider
extends Node
## Keyboard + mouse provider. Only this file (and touch_provider.gd) reads Input.

const INPUT_DATA_PATH: String = "res://data/input.json"
const CAPTURE_SETTLE_MS: int = 150

var _look_sensitivity: float = 0.0
var _move_deadzone: float = 0.0
var _look_accum: Vector2 = Vector2.ZERO
var _data: Dictionary = {}
var _ignore_look_until_ms: int = 0


func _ready() -> void:
	_data = _load_data()
	_look_sensitivity = float(_data["mouse_look_sensitivity"])
	_move_deadzone = float(_data["move_deadzone"])
	if not _is_headless():
		_capture_mouse()


func _input(event: InputEvent) -> void:
	if not (event is InputEventMouseMotion):
		return
	if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED and not _is_headless():
		return
	if not _is_headless() and Time.get_ticks_msec() < _ignore_look_until_ms:
		return
	_look_accum += (event as InputEventMouseMotion).relative * _look_sensitivity


func poll(_delta: float) -> InputCommand:
	var command := InputCommand.new()
	var vector: Vector2 = Input.get_vector("move_left", "move_right", "move_forward", "move_back", _move_deadzone)
	command.move = Vector2(vector.x, -vector.y)
	command.look = _look_accum
	_look_accum = Vector2.ZERO
	command.attack = Input.is_action_just_pressed("attack")
	command.ability_1 = Input.is_action_just_pressed("ability_1")
	command.ability_2 = Input.is_action_just_pressed("ability_2")
	command.ultimate = Input.is_action_just_pressed("ultimate")
	command.jump = Input.is_action_just_pressed("jump")
	command.dodge = Input.is_action_just_pressed("dodge")
	command.pause = Input.is_action_just_pressed("pause")
	command.collection = Input.is_action_just_pressed("collection")
	command.confirm = Input.is_action_just_pressed("ui_accept")
	if Input.is_action_just_pressed("choice_1"):
		command.choice = 1
	elif Input.is_action_just_pressed("choice_2"):
		command.choice = 2
	elif Input.is_action_just_pressed("choice_3"):
		command.choice = 3
	return command


func capture_mouse() -> void:
	if _is_headless():
		return
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_ignore_look_until_ms = Time.get_ticks_msec() + CAPTURE_SETTLE_MS


func release_mouse() -> void:
	if _is_headless():
		return
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _capture_mouse() -> void:
	capture_mouse()


func _load_data() -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(INPUT_DATA_PATH))
	if parsed is Dictionary:
		return parsed
	push_error("keyboard_mouse: failed to parse " + INPUT_DATA_PATH)
	return {}


func _is_headless() -> bool:
	return DisplayServer.get_name() == "headless"
