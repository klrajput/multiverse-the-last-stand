extends "res://tests/suite.gd"
## T01 checks: InputCommand, keyboard/mouse provider, touch provider.

func test_command_defaults() -> void:
	var command := InputCommand.new()
	check_eq(command.move, Vector2.ZERO, "default move")
	check_eq(command.look, Vector2.ZERO, "default look")
	check(not command.attack and not command.jump and not command.dodge, "default actions are off")
	check(not command.collection, "default collection toggle is off")
	check_eq(command.choice, 0, "default choice is 0")


func test_keyboard_mouse_provider() -> void:
	var provider := KeyboardMouseProvider.new()
	_tree().root.add_child(provider)
	await _tree().process_frame

	Input.action_press("move_forward")
	Input.action_press("move_right")
	var command: InputCommand = provider.poll(0.016)
	Input.action_release("move_forward")
	Input.action_release("move_right")
	check(command.move.is_equal_approx(Vector2(1.0, 1.0).normalized()), "WASD maps to move (forward is +Y)")

	Input.action_press("jump")
	Input.action_press("attack")
	var action_command: InputCommand = provider.poll(0.016)
	Input.action_release("jump")
	Input.action_release("attack")
	check(action_command.jump, "jump maps to command")
	check(action_command.attack, "attack maps to command")

	var motion := InputEventMouseMotion.new()
	motion.relative = Vector2(100.0, -50.0)
	provider._input(motion)
	var look_command: InputCommand = provider.poll(0.016)
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/input.json"))
	var sensitivity: float = float(data["mouse_look_sensitivity"])
	check(look_command.look.is_equal_approx(Vector2(100.0, -50.0) * sensitivity), "mouse motion maps to look")
	var idle: InputCommand = provider.poll(0.016)
	check_eq(idle.look, Vector2.ZERO, "look resets after poll")

	Input.action_press("choice_2")
	Input.action_press("collection")
	var ui_command: InputCommand = provider.poll(0.016)
	Input.action_release("choice_2")
	Input.action_release("collection")
	check_eq(ui_command.choice, 2, "number key maps to draft choice")
	check(ui_command.collection, "Tab maps to collection toggle")

	provider.queue_free()
	await _tree().process_frame


func test_touch_provider() -> void:
	var layer := CanvasLayer.new()
	_tree().root.add_child(layer)
	var provider := TouchProvider.new()
	layer.add_child(provider)
	await _tree().process_frame

	var size: Vector2 = provider.size
	check(size.x > 0.0 and size.y > 0.0, "touch provider has viewport size")

	var stick_start := Vector2(size.x * 0.2, size.y * 0.7)
	_touch(provider, 0, stick_start, true)
	_drag(provider, 0, stick_start + Vector2(80.0, -80.0), Vector2(80.0, -80.0))
	var move_command: InputCommand = provider.poll(0.016)
	check(move_command.move.x > 0.0 and move_command.move.y > 0.0, "left stick maps to move")
	_touch(provider, 0, stick_start, false)
	var released: InputCommand = provider.poll(0.016)
	check_eq(released.move, Vector2.ZERO, "stick release stops move")

	var look_start := Vector2(size.x * 0.6, size.y * 0.3)
	_touch(provider, 1, look_start, true)
	_drag(provider, 1, look_start + Vector2(40.0, 10.0), Vector2(40.0, 10.0))
	var look_command: InputCommand = provider.poll(0.016)
	check(look_command.look.length() > 0.0, "right drag maps to look")
	_touch(provider, 1, look_start, false)

	var jump_center: Vector2 = provider.get_button_center("jump")
	_touch(provider, 2, jump_center, true)
	var jump_command: InputCommand = provider.poll(0.016)
	check(jump_command.jump, "jump button maps to jump")
	_touch(provider, 2, jump_center, false)
	var after: InputCommand = provider.poll(0.016)
	check(not after.jump, "jump is edge-triggered")

	var attack_center: Vector2 = provider.get_button_center("attack")
	_touch(provider, 3, attack_center, true)
	var attack_command: InputCommand = provider.poll(0.016)
	check(attack_command.attack, "attack button maps to attack")
	_touch(provider, 3, attack_center, false)

	layer.queue_free()
	await _tree().process_frame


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
