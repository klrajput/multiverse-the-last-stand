extends "res://tests/suite.gd"
## T07 checks: Titan and Phantom data, all eight new abilities via the shared
## Ability base, decoy taunt/retargeting, hero picker and HUD hero names.

var _floor: StaticBody3D
var _hero: Hero
var _enemies_root: Node3D
var _extras: Array[Node] = []


func test_heroes_data_and_shared_ability_base() -> void:
	var heroes: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/heroes.json"))
	var expected: Dictionary = {
		"volt": [100.0, 8.0, 8.0],
		"titan": [180.0, 12.0, 4.0],
		"phantom": [90.0, 11.0, 10.0],
	}
	for hero_id: String in expected:
		check(heroes.get(hero_id) is Dictionary, "hero defined: " + hero_id)
		var definition: Dictionary = heroes[hero_id]
		check_eq(float(definition["hp"]), expected[hero_id][0], hero_id + " hp matches docs/02")
		check_eq(float(definition["damage"]), expected[hero_id][1], hero_id + " damage matches docs/02")
		check_eq(float(definition["move_speed"]), expected[hero_id][2], hero_id + " speed matches docs/02")
		for slot in ["basic", "special", "defensive", "ultimate"]:
			check(definition["abilities"].get(slot) is Dictionary, hero_id + " has " + slot)
			var type_name: String = String(definition["abilities"][slot]["type"])
			check(Hero.ABILITY_SCRIPTS.has(type_name), hero_id + " ability type mapped: " + type_name)

	var script_expectations: Dictionary = {
		"titan": ["TitanComboAbility", "GroundSlamAbility", "PlatedGuardAbility", "UnstoppableChargeAbility"],
		"phantom": ["TwinBladesAbility", "BlinkBehindAbility", "DecoyAbility", "ShadowDimensionAbility"],
	}
	for hero_id: String in script_expectations:
		await _spawn_world(hero_id)
		check_eq(_hero.get_stats()["name"], hero_id.capitalize(), hero_id + " stats loaded")
		var slots: Array[String] = ["basic", "special", "defensive", "ultimate"]
		for i in slots.size():
			var ability: Ability = _hero.get_ability(slots[i])
			check(ability != null, hero_id + " " + slots[i] + " exists")
			if ability != null:
				check(ability is Ability, hero_id + " " + slots[i] + " uses shared Ability base")
				check_eq(ability.get_script().get_global_name(), script_expectations[hero_id][i], hero_id + " " + slots[i] + " script")
		await _free()


func test_titan_combo_three_hits_and_timeout() -> void:
	await _spawn_world("titan")
	var dummy: TrainingDummy = _add_dummy(Vector3(0.0, 0.05, 1.6))
	for _i in 3:
		await _tree().physics_frame
	var health: Health = dummy.get_health()
	await _wait_frames(3)
	_hero.apply_command(_attack_command())
	await _wait_frames(2)
	check_eq(health.current_hp, 48.0, "combo hit 1 deals 12")
	await _wait_frames(60)
	_hero.apply_command(_attack_command())
	await _wait_frames(2)
	check_eq(health.current_hp, 36.0, "combo resets after the reset window")
	await _wait_frames(20)
	_hero.apply_command(_attack_command())
	await _wait_frames(2)
	check_eq(health.current_hp, 24.0, "combo hit 2 deals 12")
	await _wait_frames(20)
	_hero.apply_command(_attack_command())
	await _wait_frames(2)
	check_eq(health.current_hp, 6.0, "combo finisher deals 18")
	await _free()


func test_titan_ground_slam() -> void:
	await _spawn_world("titan")
	var near: TrainingDummy = _add_dummy(Vector3(1.8, 0.05, 1.4))
	var far: TrainingDummy = _add_dummy(Vector3(10.0, 0.05, 3.0))
	for _i in 4:
		await _tree().physics_frame
	var special: Ability = _hero.get_ability("special")
	_hero.apply_command(_ability_command("ability_1"))
	await _wait_frames(2)
	check_eq(near.get_health().current_hp, 40.0, "ground slam deals 20 in a 3.6 m radius")
	check(near.is_stunned(), "ground slam stuns")
	check_eq(far.get_health().current_hp, 60.0, "ground slam does not hit far targets")
	check(not special.is_ready() and special.cooldown.remaining > 7.5, "ground slam has an 8 s cooldown")
	await _free()


func test_titan_plated_guard() -> void:
	await _spawn_world("titan")
	var hp_before: float = _hero.get_health().current_hp
	_hero.apply_command(_ability_command("ability_2"))
	await _wait_frames(2)
	check(absf(_hero.get_shield_hp() - 40.0) < 0.01, "plated guard grants a 40 HP shield")
	var first: float = CombatSystem.apply_damage(_hero, 20.0, null, {"knockback": 0.0})
	check_eq(first, 0.0, "guarded damage is halved then absorbed by the shield")
	check_eq(_hero.get_health().current_hp, hp_before, "HP untouched while shield holds")
	check(absf(_hero.get_shield_hp() - 30.0) < 0.01, "shield loses only the halved damage")
	var second: float = CombatSystem.apply_damage(_hero, 100.0, null, {"knockback": 0.0})
	check(absf(second - 20.0) < 0.01, "100 damage becomes 50; 30 absorbed, 20 reaches HP")
	check(absf(_hero.get_health().current_hp - (hp_before - 20.0)) < 0.01, "overflow damage hits HP")
	check_eq(_hero.get_shield_hp(), 0.0, "shield breaks")
	await _free()


func test_titan_unstoppable_charge() -> void:
	await _spawn_world("titan")
	var dummy: TrainingDummy = _add_dummy(Vector3(0.0, 0.05, 0.5))
	for _i in 3:
		await _tree().physics_frame
	_hero.add_ultimate_charge(100.0)
	var ultimate := _hero.get_ability("ultimate") as UnstoppableChargeAbility
	check(ultimate != null, "ultimate is unstoppable charge")
	if ultimate == null:
		await _free()
		return
	check(ultimate.is_ready(), "ultimate ready when charged")
	_hero.apply_command(_ability_command("ultimate"))
	await _wait_frames(2)
	check(ultimate.is_warning_active(), "charge shows a warning lane first")
	check(not ultimate.is_charging(), "dash waits for the warning")
	check_eq(dummy.get_health().current_hp, 60.0, "no damage during the warning")
	check(not _hero.is_invulnerable(), "not invulnerable during the warning")
	var charge_started: bool = false
	for _i in 45:
		await _tree().physics_frame
		if ultimate.is_charging():
			charge_started = true
			break
	check(charge_started, "charge starts after the warning")
	check(_hero.is_invulnerable(), "charge grants invulnerability")
	var steps: int = 0
	while ultimate.is_charging() and steps < 70:
		await _tree().physics_frame
		steps += 1
	check(dummy.get_health().current_hp < 60.0, "charge damages enemies in its lane")
	check(_hero.global_position.z < -4.0, "Titan travelled far with the charge")
	check(ultimate.cooldown.remaining > 40.0, "ultimate base cooldown is 45 s")
	check_eq(_hero.get_ultimate_charge(), 0.0, "ultimate charge spent")
	await _free()


func test_phantom_twin_blades() -> void:
	await _spawn_world("phantom")
	var dummy: TrainingDummy = _add_dummy(Vector3(0.0, 0.05, 1.6))
	for _i in 3:
		await _tree().physics_frame
	var hits: Array[int] = [0]
	var listener := func(_t: Node, _amount: float, info: Dictionary) -> void:
		if info.get("attack", "") == "basic":
			hits[0] += 1
	EventBus.instance.damage_dealt.connect(listener)
	_hero.apply_command(_attack_command())
	await _wait_frames(2)
	EventBus.instance.damage_dealt.disconnect(listener)
	check_eq(hits[0], 2, "twin blades strike twice")
	check(absf(dummy.get_health().current_hp - 49.0) < 0.01, "twin blades deal 11 total")
	var basic: Ability = _hero.get_ability("basic")
	check(not basic.is_ready(), "twin blades on cooldown")
	await _free()


func test_phantom_blink_behind() -> void:
	await _spawn_world("phantom")
	var dummy: TrainingDummy = _add_dummy(Vector3(0.0, 0.05, 1.0))
	for _i in 3:
		await _tree().physics_frame
	var special: Ability = _hero.get_ability("special")
	_hero.apply_command(_ability_command("ability_1"))
	await _wait_frames(2)
	check(_hero.global_position.z < dummy.global_position.z, "Phantom blinks behind the target")
	check(absf(dummy.get_health().current_hp - 44.0) < 0.01, "blink strike deals 16")
	check(dummy.is_stunned(), "blink strike stuns")
	check(_hero.is_invulnerable(), "blink grants brief i-frames")
	check(not special.is_ready() and special.cooldown.remaining > 7.5, "blink has an 8 s cooldown")
	await _free()


func test_phantom_blink_without_target_keeps_cooldown() -> void:
	await _spawn_world("phantom")
	var start: Vector3 = _hero.global_position
	var special: Ability = _hero.get_ability("special")
	_hero.apply_command(_ability_command("ability_1"))
	await _wait_frames(2)
	check_eq(special.cooldown.remaining, 0.0, "no target: cooldown not spent")
	check(_hero.global_position.distance_to(start) < 0.01, "no target: Phantom stays put")
	await _free()


func test_phantom_decoy_taunts_and_retargets() -> void:
	await _spawn_world("phantom")
	var enemy: Enemy = (load("res://src/actors/shard.gd") as GDScript).new() as Enemy
	enemy.enemy_type = "shard"
	enemy.target = _hero
	_enemies_root.add_child(enemy)
	enemy.global_position = Vector3(0.0, 0.05, 0.0)
	for _i in 3:
		await _tree().physics_frame
	_hero.apply_command(_ability_command("ability_2"))
	await _wait_frames(3)
	var decoys: Array = _tree().get_nodes_in_group("decoys")
	check_eq(decoys.size(), 1, "decoy spawns")
	var decoy: Decoy = decoys[0] as Decoy
	check(enemy.target == decoy, "enemy retargets to the decoy")
	check(_hero.is_invulnerable(), "decoy grants brief i-frames")
	var hero_hp: float = _hero.get_health().current_hp
	await _wait_frames(45)
	check(decoy.get_health().current_hp < 30.0, "decoy soaks the enemy attack")
	check_eq(_hero.get_health().current_hp, hero_hp, "hero is untouched while the decoy lives")
	CombatSystem.apply_damage(decoy, 999.0, _hero, {"knockback": 0.0})
	await _wait_frames(3)
	check(enemy.target == _hero, "enemy retargets to the hero after the decoy dies")
	enemy.queue_free()
	await _free()


func test_phantom_shadow_dimension() -> void:
	await _spawn_world("phantom")
	var dummy: TrainingDummy = _add_dummy(Vector3(1.5, 0.05, 1.0))
	for _i in 3:
		await _tree().physics_frame
	_hero.add_ultimate_charge(100.0)
	var ultimate := _hero.get_ability("ultimate") as ShadowDimensionAbility
	check(ultimate != null, "ultimate is shadow dimension")
	if ultimate == null:
		await _free()
		return
	_hero.apply_command(_ability_command("ultimate"))
	await _wait_frames(2)
	check(ultimate.is_warning_active(), "shadow dimension telegraphs first")
	check_eq(dummy.get_health().current_hp, 60.0, "no damage during the warning")
	check(not _hero.is_invulnerable(), "not invulnerable during the warning")
	var active: bool = false
	for _i in 45:
		await _tree().physics_frame
		if ultimate.is_dimension_active():
			active = true
			break
	check(active, "shadow dimension opens after the warning")
	check(_hero.is_invulnerable(), "Phantom is invulnerable inside the dimension")
	var hp_before: float = _hero.get_health().current_hp
	check_eq(CombatSystem.apply_damage(_hero, 20.0, null, {"knockback": 0.0}), 0.0, "damage is ignored inside the dimension")
	check_eq(_hero.get_health().current_hp, hp_before, "HP unchanged inside the dimension")
	var move := InputCommand.new()
	move.move = Vector2(0.0, 1.0)
	for _i in 18:
		_hero.apply_command(move)
		await _tree().physics_frame
	check(absf(_hero.velocity.z) > 13.0, "shadow dimension boosts move speed (10 x 1.5)")
	check(dummy.get_health().current_hp < 60.0, "shadow aura damages enemies in range")
	await _free()


func test_hero_picker() -> void:
	var picker := HeroPicker.new()
	_tree().root.add_child(picker)
	await _tree().process_frame
	check_eq(picker.get_options(), ["volt", "titan", "phantom"] as Array[String], "picker offers all three heroes")
	check(not picker.is_open(), "picker starts closed")
	var picked: Array[String] = []
	var on_pick := func(id: String) -> void:
		picked.append(id)
	picker.hero_selected.connect(on_pick)
	picker.open()
	check(picker.is_open(), "picker opens")
	var card1 := picker.find_child("Card1", true, false) as Button
	var card3 := picker.find_child("Card3", true, false) as Button
	check(card1 != null and card3 != null, "three hero cards exist")
	check(card1 != null and card1.text.contains("VOLT"), "Volt card labelled")
	check(card3 != null and card3.text.contains("PHANTOM"), "Phantom card labelled")
	if card1 != null and card3 != null:
		check(card1.text.contains("Arc Bolt") and card3.text.contains("Twin Blades"), "cards list abilities")
	picker.handle_command(_choice_command(2))
	check_eq(picked, ["titan"] as Array[String], "key 2 picks Titan")
	check(not picker.is_open(), "picker closes after a pick")
	picker.open()
	if card3 != null:
		card3.pressed.emit()
	check_eq(picked, ["titan", "phantom"] as Array[String], "clicking a card picks Phantom")
	picker.hero_selected.disconnect(on_pick)
	picker.queue_free()
	await _tree().process_frame


func test_hud_names_for_each_hero() -> void:
	var expected: Dictionary = {
		"titan": ["TITAN", "THREE-HIT COMBO", "GROUND SLAM", "PLATED GUARD", "UNSTOPPABLE CHARGE"],
		"phantom": ["PHANTOM", "TWIN BLADES", "BLINK BEHIND", "DECOY", "SHADOW DIMENSION"],
	}
	for hero_id: String in expected:
		await _spawn_world(hero_id)
		var hud := Hud.new()
		_tree().root.add_child(hud)
		hud.bind(_hero, null, null)
		await _tree().process_frame
		await _tree().process_frame
		var player_label := hud.get_node_or_null("Root/PlayerLabel") as Label
		check(player_label != null and player_label.text.contains(String(expected[hero_id][0])), hero_id + " name shown on HUD")
		check(hud.get_ability_text("basic").contains(String(expected[hero_id][1])), hero_id + " basic shown on HUD")
		check(hud.get_ability_text("special").contains(String(expected[hero_id][2])), hero_id + " special shown on HUD")
		check(hud.get_ability_text("defensive").contains(String(expected[hero_id][3])), hero_id + " defensive shown on HUD")
		check(hud.get_ability_text("ultimate").contains(String(expected[hero_id][4])), hero_id + " ultimate shown on HUD")
		hud.queue_free()
		await _free()


func test_ultimate_sounds_per_hero() -> void:
	var audio := AudioManager.new()
	_tree().root.add_child(audio)
	await _tree().process_frame
	var expected: Dictionary = {"volt": "ultimate_storm", "titan": "ultimate_charge", "phantom": "ultimate_shadow"}
	for hero_id: String in expected:
		var hero := Hero.new()
		hero.hero_id = hero_id
		_tree().root.add_child(hero)
		await _tree().process_frame
		EventBus.instance.ability_used.emit(hero, "ultimate")
		check_eq(audio.last_event, String(expected[hero_id]), hero_id + " ultimate plays its own sound")
		EventBus.instance.ability_used.emit(hero, "basic")
		check(audio.last_event != String(expected[hero_id]), hero_id + " basic does not play the ultimate sound")
		hero.queue_free()
		await _tree().process_frame
	audio.queue_free()
	await _tree().process_frame


func test_main_headless_autopicks_volt() -> void:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	_tree().root.add_child(main)
	await _tree().process_frame
	var hero := main.get_node_or_null("Hero") as Hero
	check(hero != null, "main starts a hero without a picker in headless tests")
	if hero != null:
		check_eq(hero.hero_id, "volt", "headless default hero is Volt")
	check(main.get_node_or_null("HeroPicker") == null, "no picker overlay in headless")
	main.queue_free()
	await _tree().process_frame


# ------------------------------- helpers -------------------------------

func _spawn_world(hero_id: String) -> void:
	_floor = StaticBody3D.new()
	_floor.name = "TestFloor"
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(40.0, 1.0, 40.0)
	collision.shape = shape
	_floor.add_child(collision)
	_floor.position = Vector3(0.0, -0.5, 0.0)
	_tree().root.add_child(_floor)
	_enemies_root = Node3D.new()
	_enemies_root.name = "TestEnemies"
	_tree().root.add_child(_enemies_root)
	_hero = Hero.new()
	_hero.hero_id = hero_id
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


func _wait_frames(count: int) -> void:
	for _i in count:
		await _tree().physics_frame


func _attack_command() -> InputCommand:
	var command := InputCommand.new()
	command.attack = true
	return command


func _ability_command(action: String) -> InputCommand:
	var command := InputCommand.new()
	command.set(action, true)
	return command


func _choice_command(choice: int) -> InputCommand:
	var command := InputCommand.new()
	command.choice = choice
	return command


func _free() -> void:
	for node in _extras:
		if is_instance_valid(node):
			node.queue_free()
	_extras.clear()
	for node in _tree().get_nodes_in_group("decoys"):
		node.queue_free()
	if _hero != null and is_instance_valid(_hero):
		_hero.queue_free()
	if _floor != null and is_instance_valid(_floor):
		_floor.queue_free()
	if _enemies_root != null and is_instance_valid(_enemies_root):
		_enemies_root.queue_free()
	await _tree().process_frame
