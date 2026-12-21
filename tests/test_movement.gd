extends "res://tests/suite.gd"
## T01 checks: camera-relative movement, jump, dodge with cooldown and i-frames.

var _hero: Hero
var _floor: StaticBody3D


func test_moves_forward_relative_to_camera() -> void:
	await _spawn_hero()
	check(_hero.is_on_floor(), "hero settles on floor")
	var start: Vector3 = _hero.global_position
	var command := InputCommand.new()
	command.move = Vector2(0.0, 1.0)
	for _i in 30:
		_hero.apply_command(command)
		await _tree().physics_frame
	check(_hero.global_position.z < start.z - 1.0, "forward input moves along -Z at yaw 0")
	check(absf(_hero.velocity.z) > 7.0, "reaches configured move speed")

	var idle := InputCommand.new()
	for _i in 20:
		_hero.apply_command(idle)
		await _tree().physics_frame
	check(_hero.velocity.length() < 0.5, "stops when input is released")
	await _free_hero()


func test_moves_relative_to_camera_yaw() -> void:
	await _spawn_hero()
	_hero.camera_yaw = PI * 0.5
	var start: Vector3 = _hero.global_position
	var command := InputCommand.new()
	command.move = Vector2(0.0, 1.0)
	for _i in 30:
		_hero.apply_command(command)
		await _tree().physics_frame
	check(_hero.global_position.x < start.x - 1.0, "camera yaw rotates forward direction")
	await _free_hero()


func test_jump_and_landing() -> void:
	await _spawn_hero()
	var start_y: float = _hero.global_position.y
	var jump := InputCommand.new()
	jump.jump = true
	_hero.apply_command(jump)
	for _i in 6:
		await _tree().physics_frame
	check(_hero.global_position.y > start_y + 0.3, "jump lifts hero")
	check(not _hero.is_on_floor(), "hero is airborne")
	for _i in 60:
		await _tree().physics_frame
	check(_hero.is_on_floor(), "hero lands after jump")
	await _free_hero()


func test_dodge_burst_cooldown_and_iframes() -> void:
	await _spawn_hero()
	var dodge := InputCommand.new()
	dodge.move = Vector2(1.0, 0.0)
	dodge.dodge = true
	_hero.apply_command(dodge)
	await _tree().physics_frame
	var run := InputCommand.new()
	run.move = Vector2(1.0, 0.0)
	_hero.apply_command(run)
	await _tree().physics_frame
	check(_hero.is_dodging(), "dodge activates")
	check(_hero.is_invulnerable(), "dodge grants invulnerability frames")
	check(_hero.velocity.x > 15.0, "dodge burst is faster than run speed")
	check(_hero.get_dodge_cooldown_left() > 0.0, "dodge starts cooldown")

	var idle := InputCommand.new()
	for _i in 20:
		_hero.apply_command(idle)
		await _tree().physics_frame
	check(not _hero.is_dodging(), "dodge ends")
	check(_hero.get_dodge_cooldown_left() > 0.0, "cooldown still running")

	_hero.apply_command(dodge)
	await _tree().physics_frame
	await _tree().physics_frame
	check(not _hero.is_dodging(), "cooldown blocks a second dodge")

	for _i in 60:
		_hero.apply_command(idle)
		await _tree().physics_frame
	_hero.apply_command(dodge)
	await _tree().physics_frame
	await _tree().physics_frame
	check(_hero.is_dodging(), "dodge works again after cooldown")
	await _free_hero()


func _spawn_hero() -> void:
	_floor = StaticBody3D.new()
	_floor.name = "TestFloor"
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(40.0, 1.0, 40.0)
	collision.shape = shape
	_floor.add_child(collision)
	_floor.position = Vector3(0.0, -0.5, 0.0)
	_tree().root.add_child(_floor)

	_hero = Hero.new()
	_hero.name = "TestHero"
	_tree().root.add_child(_hero)
	_hero.position = Vector3(0.0, 0.1, 0.0)
	for _i in 12:
		await _tree().physics_frame


func _free_hero() -> void:
	_hero.queue_free()
	_floor.queue_free()
	await _tree().process_frame
