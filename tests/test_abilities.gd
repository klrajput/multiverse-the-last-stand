extends "res://tests/suite.gd"
## T03 checks: Volt stats, chain lightning, static dash, ultimate charge,
## warning shape before the storm, and HUD cooldown/charge display.

var _floor: StaticBody3D
var _hero: Hero
var _idle: InputCommand = InputCommand.new()
var _extras: Array[Node] = []


func test_volt_stats_and_abilities_from_heroes_json() -> void:
	await _spawn()
	var heroes: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/heroes.json"))
	var volt: Dictionary = heroes["volt"]
	var stats: Dictionary = _hero.get_stats()
	check_eq(float(stats["hp"]), float(volt["hp"]), "hp comes from heroes.json")
	check_eq(float(stats["move_speed"]), float(volt["move_speed"]), "move speed comes from heroes.json")
	check_eq(_hero.get_health().max_hp, float(volt["hp"]), "health max uses heroes.json hp")
	for slot in ["basic", "special", "defensive", "ultimate"]:
		check(_hero.get_ability(slot) != null, "ability exists: " + slot)
	check(_hero.get_ability("basic").config["type"] == "arc_bolt", "basic is arc bolt")
	check(_hero.get_ability("special").config["type"] == "chain_lightning", "special is chain lightning")
	check(_hero.get_ability("defensive").config["type"] == "static_dash", "defensive is static dash")
	check(_hero.get_ability("ultimate").config["type"] == "city_block_storm", "ultimate is city-block storm")
	await _free()


func test_chain_lightning_chains_stuns_and_starts_cooldown() -> void:
	await _spawn()
	var dummies: Array[TrainingDummy] = [
		_add_dummy(Vector3(0.0, 0.05, 1.0)),
		_add_dummy(Vector3(2.0, 0.05, 0.0)),
		_add_dummy(Vector3(0.0, 0.05, -0.8)),
	]
	for _i in 3:
		await _tree().physics_frame
	var special: Ability = _hero.get_ability("special")
	check(special.is_ready(), "chain lightning ready at start")
	_hero.apply_command(_ability_command("ability_1"))
	await _tree().physics_frame
	await _tree().physics_frame
	for dummy in dummies:
		check(dummy.get_health().current_hp < dummy.get_health().max_hp, "chain lightning hit every chained target")
		check(dummy.is_stunned(), "chain lightning stuns targets")
	check(not special.is_ready(), "chain lightning is on cooldown")
	check(special.cooldown.remaining > 7.5 and special.cooldown.remaining <= 8.0, "chain lightning cooldown is 8 seconds")
	await _free()


func test_chain_lightning_without_target_keeps_cooldown() -> void:
	await _spawn()
	var special: Ability = _hero.get_ability("special")
	_hero.apply_command(_ability_command("ability_1"))
	await _tree().physics_frame
	await _tree().physics_frame
	check_eq(special.cooldown.remaining, 0.0, "no target: cooldown not spent")
	check(special.is_ready(), "no target: ability stays ready")
	await _free()


func test_static_dash_moves_fast_grants_iframes_and_cooldown() -> void:
	await _spawn()
	var defensive: Ability = _hero.get_ability("defensive")
	var start: Vector3 = _hero.global_position
	_hero.apply_command(_ability_command("ability_2"))
	await _tree().physics_frame
	await _tree().physics_frame
	check(_hero.is_ability_dashing(), "dash is active")
	check(_hero.is_invulnerable(), "dash grants invulnerability frames")
	check(absf(_hero.velocity.z) > 20.0, "dash speed exceeds run speed")
	check_eq(CombatSystem.apply_damage(_hero, 10.0, null, {"knockback": 0.0}), 0.0, "damage ignored during dash i-frames")
	for _i in 15:
		_hero.apply_command(_idle)
		await _tree().physics_frame
	check(not _hero.is_ability_dashing(), "dash ends")
	check(_hero.global_position.z < start.z - 2.0, "dash moved hero forward")
	check(not defensive.is_ready(), "dash is on cooldown")
	check(defensive.cooldown.remaining > 10.0, "dash cooldown is 12 seconds base")
	await _free()


func test_ultimate_charge_from_damage_taken() -> void:
	await _spawn()
	check_eq(_hero.get_ultimate_charge(), 0.0, "ultimate starts uncharged")
	var dealt: float = CombatSystem.apply_damage(_hero, 10.0, null, {"knockback": 0.0})
	check_eq(dealt, 10.0, "hero took 10 damage")
	var heroes: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/heroes.json"))
	var expected: float = 10.0 * float(heroes["volt"]["abilities"]["ultimate"]["charge_per_damage_taken"])
	check(absf(_hero.get_ultimate_charge() - expected) < 0.001, "damage taken charges the ultimate")
	await _free()


func test_ultimate_charge_warning_and_storm() -> void:
	await _spawn()
	var dummy: TrainingDummy = _add_dummy(Vector3(0.0, 0.05, 1.0))
	for _i in 3:
		await _tree().physics_frame
	var ultimate := _hero.get_ability("ultimate") as CityBlockStormAbility
	check(ultimate != null, "ultimate is a city-block storm")
	if ultimate == null:
		await _free()
		return
	check_eq(_hero.get_ultimate_charge(), 0.0, "ultimate starts uncharged")
	check(not ultimate.is_ready(), "ultimate not ready at zero charge")

	for _i in 7:
		_hero.apply_command(_attack_command())
		await _tree().physics_frame
		for _j in 22:
			_hero.apply_command(_idle)
			await _tree().physics_frame
	check(_hero.get_ultimate_charge() > 0.0, "dealing damage charges the ultimate")
	check(_hero.is_ultimate_charged(), "7 basic hits fully charge the ultimate")
	check(ultimate.is_ready(), "ultimate ready at full charge")
	var hp_before: float = dummy.get_health().current_hp
	check(hp_before > 0.0, "dummy survived the charge hits")

	_hero.apply_command(_ability_command("ultimate"))
	await _tree().physics_frame
	await _tree().physics_frame
	check(ultimate.is_warning_active(), "warning shape is active before the storm")
	check(not ultimate.is_storm_active(), "storm waits for the warning shape")
	check_eq(_hero.get_ultimate_charge(), 0.0, "ultimate charge is spent")
	check(not ultimate.cooldown.is_ready(), "ultimate cooldown started")
	check(ultimate.cooldown.remaining > 40.0, "ultimate base cooldown is 45 seconds")

	for _i in 10:
		_hero.apply_command(_idle)
		await _tree().physics_frame
	check_eq(dummy.get_health().current_hp, hp_before, "no storm damage during the warning")
	for _i in 70:
		_hero.apply_command(_idle)
		await _tree().physics_frame
	check(dummy.get_health().is_dead, "storm kills the dummy after the warning")
	await _free()


func test_hud_shows_cooldowns_and_ultimate_charge() -> void:
	await _spawn()
	var dummy: TrainingDummy = _add_dummy(Vector3(0.0, 0.05, 1.0))
	var camera := Camera3D.new()
	_tree().root.add_child(camera)
	camera.position = Vector3(0.0, 4.0, 8.0)
	camera.look_at(Vector3(0.0, 1.0, 2.0))
	camera.current = true
	var hud := Hud.new()
	_tree().root.add_child(hud)
	hud.bind(_hero, dummy, camera)
	_extras.append(camera)
	_extras.append(hud)
	for _i in 3:
		await _tree().process_frame
	check(hud.get_ability_text("special").contains("READY"), "HUD shows special as READY")
	check(hud.get_ability_text("ultimate").contains("%"), "HUD shows ultimate charge percent")
	check_eq(hud.get_ultimate_bar_value(), 0.0, "ultimate bar starts empty")

	_hero.apply_command(_ability_command("ability_1"))
	await _tree().physics_frame
	await _tree().physics_frame
	await _tree().process_frame
	var text: String = hud.get_ability_text("special")
	check(text.contains("s"), "HUD shows special cooldown seconds: " + text)
	check(not text.contains("READY"), "HUD cooldown state is not READY")
	check(hud.get_ultimate_bar_value() > 0.0, "HUD ultimate bar fills from damage dealt")
	check(hud.get_ability_text("ultimate").contains("%"), "HUD ultimate percent updates with charge")
	await _free()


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
	for _i in 12:
		await _tree().physics_frame


func _add_dummy(position: Vector3) -> TrainingDummy:
	var dummy := TrainingDummy.new()
	dummy.name = "TestDummy"
	_tree().root.add_child(dummy)
	dummy.position = position
	_extras.append(dummy)
	return dummy


func _free() -> void:
	for node in _extras:
		node.queue_free()
	_extras.clear()
	_hero.queue_free()
	_floor.queue_free()
	await _tree().process_frame


func _attack_command() -> InputCommand:
	var command := InputCommand.new()
	command.attack = true
	return command


func _ability_command(action: String) -> InputCommand:
	var command := InputCommand.new()
	command.set(action, true)
	return command
