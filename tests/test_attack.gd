extends "res://tests/suite.gd"
## T02 checks: basic attack hitbox, cooldown gating, 150 ms input buffer,
## dummy death + respawn, and main-scene input -> damage -> HUD wiring.

var _hero: Hero
var _dummy: TrainingDummy
var _floor: StaticBody3D
var _idle: InputCommand = InputCommand.new()


func test_attack_hits_dummy_and_respects_cooldown() -> void:
	await _spawn()
	var health: Health = _dummy.get_health()
	check_eq(health.current_hp, 60.0, "dummy starts full hp")
	var damage: float = _attack_damage()
	_hero.apply_command(_attack_command())
	await _tree().physics_frame
	await _tree().physics_frame
	check_eq(health.current_hp, 60.0 - damage, "first attack deals configured damage")
	for _i in 8:
		_hero.apply_command(_attack_command())
		await _tree().physics_frame
	for _i in 10:
		_hero.apply_command(_idle)
		await _tree().physics_frame
	check_eq(health.current_hp, 60.0 - damage, "cooldown blocks attack spam")
	await _free()


func test_attack_buffer_fires_after_cooldown() -> void:
	await _spawn()
	var health: Health = _dummy.get_health()
	var damage: float = _attack_damage()
	_hero.apply_command(_attack_command())
	await _tree().physics_frame
	await _tree().physics_frame
	check_eq(health.current_hp, 60.0 - damage, "first hit landed")
	for _i in 15:
		_hero.apply_command(_idle)
		await _tree().physics_frame
	_hero.apply_command(_attack_command())
	await _tree().physics_frame
	check_eq(health.current_hp, 60.0 - damage, "buffered press waits for cooldown")
	for _i in 10:
		_hero.apply_command(_idle)
		await _tree().physics_frame
	check_eq(health.current_hp, 60.0 - damage * 2.0, "buffered attack fires when cooldown ends")
	await _free()


func test_dummy_dies_and_respawns() -> void:
	await _spawn()
	var health: Health = _dummy.get_health()
	var attacks: int = 0
	while not health.is_dead and attacks < 12:
		_hero.apply_command(_attack_command())
		await _tree().physics_frame
		attacks += 1
		for _i in 23:
			_hero.apply_command(_idle)
			await _tree().physics_frame
	check_eq(attacks, 8, "dummy dies in 8 basic hits")
	check(health.is_dead, "dummy health is dead")
	check(_dummy.is_dead(), "dummy reports dead")
	check_eq(CombatSystem.apply_damage(_dummy, 8.0, _hero), 0.0, "dead dummy takes no damage")

	var respawn_events: Array = []
	var listener := func(actor: Node) -> void:
		respawn_events.append(actor)
	EventBus.instance.combatant_respawned.connect(listener)
	var frames_waited: int = 0
	while health.is_dead and frames_waited < 140:
		await _tree().physics_frame
		frames_waited += 1
	EventBus.instance.combatant_respawned.disconnect(listener)
	check(not health.is_dead, "dummy respawns")
	check_eq(health.current_hp, 60.0, "respawned dummy is full hp")
	check_eq(respawn_events.size(), 1, "respawn event emitted")

	_hero.apply_command(_attack_command())
	await _tree().physics_frame
	await _tree().physics_frame
	check_eq(health.current_hp, 60.0 - _attack_damage(), "respawned dummy can be hit again")
	await _free()


func test_main_scene_attack_reaches_dummy_and_hud() -> void:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	_tree().root.add_child(main)
	for _i in 10:
		await _tree().physics_frame
	var hero := main.get_node_or_null("Hero") as Hero
	var dummy := main.get_node_or_null("TrainingDummy") as TrainingDummy
	var hud := main.get_node_or_null("Hud") as Hud
	check(hero != null and dummy != null and hud != null, "main scene has hero, dummy and HUD")
	if hero == null or dummy == null or hud == null:
		main.queue_free()
		await _tree().process_frame
		return
	Input.action_press("move_forward")
	for _i in 30:
		await _tree().physics_frame
	Input.action_release("move_forward")
	for _i in 6:
		await _tree().physics_frame
	Input.action_press("attack")
	await _tree().physics_frame
	await _tree().physics_frame
	Input.action_release("attack")
	await _tree().process_frame
	check(dummy.get_health().current_hp < dummy.get_health().max_hp, "attack via input hits dummy")
	check(hud.get_bar_value("dummy") < dummy.get_health().max_hp, "HUD bar follows dummy damage")
	main.queue_free()
	await _tree().process_frame


func _spawn() -> void:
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
	_hero.position = Vector3(0.0, 0.1, 3.0)

	_dummy = TrainingDummy.new()
	_dummy.name = "TestDummy"
	_tree().root.add_child(_dummy)

	for _i in 12:
		await _tree().physics_frame


func _free() -> void:
	_hero.queue_free()
	_dummy.queue_free()
	_floor.queue_free()
	await _tree().process_frame


func _attack_command() -> InputCommand:
	var command := InputCommand.new()
	command.attack = true
	return command


func _attack_damage() -> float:
	var combat: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/combat.json"))
	return float(combat["player_attack"]["damage"])
