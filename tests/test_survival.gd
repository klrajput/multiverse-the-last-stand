extends "res://tests/suite.gd"
## T05 checks: waves data, four enemy types, telegraphs, Bulwark shield,
## Splitter children, Survival win/lose/restart and main-scene wiring.

const ENEMY_SCRIPTS: Dictionary = {
	"shard": "res://src/actors/shard.gd",
	"spitter": "res://src/actors/spitter.gd",
	"bulwark": "res://src/actors/bulwark.gd",
	"splitter": "res://src/actors/splitter.gd",
}

var _floor: StaticBody3D
var _hero: Hero
var _enemies_root: Node3D
var _extras: Array[Node] = []
var _enemies_config: Dictionary = {}


func test_waves_data_has_five_waves() -> void:
	var waves: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/waves.json"))
	check(waves is Dictionary and waves.has("waves"), "waves.json parses")
	var wave_list: Array = waves.get("waves", [])
	check_eq(wave_list.size(), 5, "exactly 5 waves")
	check(float(waves.get("first_wave_delay", 0.0)) > 0.0, "first wave has a start delay")
	check(float(waves.get("intermission", 0.0)) > 0.0, "waves have an intermission")
	var enemies: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/enemies.json"))
	var types: Dictionary = enemies.get("types", {})
	for type_name in ["shard", "spitter", "bulwark", "splitter"]:
		check(types.has(type_name), "enemy type defined: " + type_name)
	for wave: Dictionary in wave_list:
		var spawns: Array = wave.get("spawns", [])
		check(not spawns.is_empty(), "wave has spawns")
		for group: Dictionary in spawns:
			check(types.has(String(group["type"])), "wave uses known enemy type: " + String(group["type"]))
			check(int(group["count"]) > 0, "spawn count is positive")


func test_four_enemy_types_spawn() -> void:
	await _spawn_world()
	var positions: Array[Vector3] = [Vector3(-6.0, 0.05, 0.0), Vector3(6.0, 0.05, 0.0), Vector3(0.0, 0.05, -6.0), Vector3(0.0, 0.05, -3.0)]
	var types: Array[String] = ["shard", "spitter", "bulwark", "splitter"]
	for i in types.size():
		var enemy: Enemy = _add_enemy(types[i], positions[i])
		check_eq(enemy.get_enemy_type(), types[i], "type set: " + types[i])
		check(enemy.is_in_group("enemies"), "in enemies group: " + types[i])
		check_eq(enemy.get_health().max_hp, float(_enemies_config["types"][types[i]]["hp"]), "hp from data: " + types[i])
	check_eq(_tree().get_nodes_in_group("enemies").size(), 4, "four enemy types alive")
	await _free()


func test_shard_telegraphs_then_hits() -> void:
	await _spawn_world()
	var shard: Enemy = _add_enemy("shard", Vector3(0.0, 0.05, 1.6))
	await _tree().physics_frame
	await _tree().physics_frame
	check(shard is ShardEnemy, "shard uses ShardEnemy")
	check(shard.is_telegraphing(), "shard started a telegraph")
	var warning := shard.get_node_or_null("Telegraph") as WarningShape
	check(warning != null and warning.visible, "telegraph shows a warning shape")
	var hp_before: float = _hero.get_health().current_hp
	for _i in 18:
		await _tree().physics_frame
	check_eq(_hero.get_health().current_hp, hp_before, "no damage before the telegraph completes")
	for _i in 30:
		await _tree().physics_frame
	check(_hero.get_health().current_hp < hp_before, "telegraphed attack damages the hero")
	await _free()


func test_spitter_ranged_telegraph() -> void:
	await _spawn_world()
	var spitter: Enemy = _add_enemy("spitter", Vector3(0.0, 0.05, 9.0))
	await _tree().physics_frame
	await _tree().physics_frame
	check(spitter.is_telegraphing(), "spitter telegraphs a ranged shot")
	var warning := spitter.get_node_or_null("Telegraph") as WarningShape
	check(warning != null and warning.visible, "ranged shot shows a warning shape")
	var hp_before: float = _hero.get_health().current_hp
	for _i in 20:
		await _tree().physics_frame
	check_eq(_hero.get_health().current_hp, hp_before, "no damage during the ranged telegraph")
	for _i in 30:
		await _tree().physics_frame
	check(_hero.get_health().current_hp < hp_before, "ranged shot damages a stationary hero")
	await _free()


func test_bulwark_shield_front_and_back() -> void:
	await _spawn_world()
	var bulwark: Enemy = _add_enemy("bulwark", Vector3(0.0, 0.05, 0.0))
	_hero.global_position = Vector3(0.0, 0.1, 3.0)
	for _i in 10:
		await _tree().physics_frame
	check(bulwark.rotation.y > 1.0, "bulwark faces the hero")
	var front_damage: float = CombatSystem.apply_damage(bulwark, 10.0, _hero, {"knockback": 0.0})
	check(front_damage > 0.0 and front_damage < 3.0, "front hits are heavily reduced")
	_hero.global_position = Vector3(0.0, 0.1, -3.0)
	var back_damage: float = CombatSystem.apply_damage(bulwark, 10.0, _hero, {"knockback": 0.0})
	check_eq(back_damage, 10.0, "back hits deal full damage")
	await _free()


func test_splitter_spawns_two_children() -> void:
	await _spawn_world()
	var splitter: Enemy = _add_enemy("splitter", Vector3(0.0, 0.05, 1.0))
	await _tree().physics_frame
	await _tree().physics_frame
	check_eq(_tree().get_nodes_in_group("enemies").size(), 1, "one splitter alive")
	CombatSystem.apply_damage(splitter, 999.0, _hero, {"knockback": 0.0})
	await _tree().process_frame
	var enemies: Array = _tree().get_nodes_in_group("enemies")
	check_eq(enemies.size(), 2, "splitter becomes two children")
	var child_count: int = 0
	for enemy in enemies:
		if enemy is SplitterEnemy and (enemy as SplitterEnemy).is_child:
			child_count += 1
			check_eq((enemy as Enemy).get_health().max_hp, float(_enemies_config["types"]["splitter"]["child_hp"]), "child hp from data")
	check_eq(child_count, 2, "both children are marked as children")
	var child: Enemy = enemies[0] as Enemy
	CombatSystem.apply_damage(child, 999.0, _hero, {"knockback": 0.0})
	await _tree().process_frame
	check_eq(_tree().get_nodes_in_group("enemies").size(), 1, "children do not split again")
	for enemy in _tree().get_nodes_in_group("enemies"):
		CombatSystem.apply_damage(enemy as Node, 999.0, _hero, {"knockback": 0.0})
	await _tree().process_frame
	await _free()


func test_survival_win_flow_and_restart() -> void:
	await _spawn_world()
	var mode := SurvivalMode.new()
	mode.name = "TestSurvival"
	_tree().root.add_child(mode)
	_extras.append(mode)
	mode.setup(_hero, _enemies_root, _arena(), _fast_waves())
	check(mode.accepts_input(), "survival accepts input while running")
	check_eq(mode.get_wave_total(), 5, "mode reads 5 waves")
	var draft_count: int = 0
	var boss_seen: bool = false
	for _i in 900:
		await _tree().physics_frame
		if mode.get_phase() == "victory":
			break
		if mode.get_phase() == "draft":
			draft_count += 1
			var choices: Array[Dictionary] = mode.get_draft_choices()
			check_eq(choices.size(), 3, "draft offers 3 upgrades")
			check(mode.get_draft_ui().is_draft_visible(), "draft cards are visible")
			check(not mode.accepts_input(), "player input is frozen during the draft")
			mode.handle_ui_command(_choice_command(1))
			await _tree().physics_frame
			if mode.get_phase() == "draft":
				check(mode.is_reveal_active(), "fusion reveal keeps the draft open")
				mode.handle_ui_command(_choice_command(1))
				await _tree().physics_frame
			continue
		if mode.get_phase() == "boss" and mode.get_boss() != null:
			boss_seen = true
		for enemy in _tree().get_nodes_in_group("enemies"):
			CombatSystem.apply_damage(enemy as Node, 999.0, _hero, {"knockback": 0.0})
	check_eq(mode.get_phase(), "victory", "clearing 5 waves and the Void Beast wins")
	check_eq(mode.get_wave_index(), 4, "wave 5 was the last wave")
	check(boss_seen, "Void Beast spawns after wave 5")
	check_eq(draft_count, 5, "one upgrade draft after each of waves 1-5")
	check_eq(mode.get_upgrades().get_owned_ids().size(), 5, "one upgrade picked per draft")
	check(not mode.accepts_input(), "input stops after victory")
	var overlay: ResultOverlay = mode.get_overlay()
	check(overlay != null and overlay.is_shown(), "victory overlay is shown")
	if overlay != null:
		check_eq(overlay.get_title_text(), "VICTORY", "victory title")
		check(overlay.get_subtitle_text().contains("Void Beast"), "victory names the boss kill")
		var button := overlay.get_node_or_null("Root/Center/Panel/Column/RunAgain") as Button
		check(button != null, "Run again button exists")
		if button != null:
			button.pressed.emit()
	for _i in 3:
		await _tree().physics_frame
	check_eq(mode.get_phase(), "intermission", "restart returns to intermission")
	check_eq(mode.get_wave_index(), -1, "restart resets wave index")
	check_eq(mode.get_enemies_alive(), 0, "restart clears enemies")
	check(overlay != null and not overlay.is_shown(), "restart hides overlay")
	check(mode.get_upgrades().get_owned_ids().is_empty(), "restart clears drafted upgrades")
	check_eq(_hero.get_health().max_hp, 100.0, "restart restores base max HP")
	check(not _hero.is_dead(), "restart revives the hero")
	check_eq(_hero.get_health().current_hp, _hero.get_health().max_hp, "hero restored to full hp")
	check(absf(_hero.global_position.x) < 0.05 and absf(_hero.global_position.z - 6.0) < 0.1, "hero back at spawn")
	await _free()


func test_survival_lose_and_restart() -> void:
	await _spawn_world()
	var mode := SurvivalMode.new()
	mode.name = "TestSurvival"
	_tree().root.add_child(mode)
	_extras.append(mode)
	mode.setup(_hero, _enemies_root, _arena(), _fast_waves())
	for _i in 8:
		await _tree().physics_frame
	CombatSystem.apply_damage(_hero, 999.0, null, {"knockback": 0.0})
	for _i in 3:
		await _tree().physics_frame
	check(_hero.is_dead(), "hero is dead")
	check_eq(mode.get_phase(), "defeat", "hero death loses the run")
	check(not mode.accepts_input(), "input stops after defeat")
	var overlay: ResultOverlay = mode.get_overlay()
	check(overlay != null and overlay.is_shown(), "defeat overlay is shown")
	if overlay != null:
		check_eq(overlay.get_title_text(), "DEFEATED", "defeat title")
		overlay.restart_requested.emit()
	for _i in 3:
		await _tree().physics_frame
	check(not _hero.is_dead(), "restart revives hero after defeat")
	check_eq(_hero.get_health().current_hp, _hero.get_health().max_hp, "hero hp restored")
	check_eq(mode.get_phase(), "intermission", "restart returns to intermission")
	check(mode.accepts_input(), "input accepted after restart")
	await _free()


func test_main_scene_survival_wiring() -> void:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	_tree().root.add_child(main)
	for _i in 10:
		await _tree().physics_frame
	var survival := main.get_node_or_null("Survival") as SurvivalMode
	var hud := main.get_node_or_null("Hud") as Hud
	var enemies_root := main.get_node_or_null("Enemies") as Node3D
	check(survival != null and hud != null and enemies_root != null, "main has survival, HUD and enemies root")
	check(main.get_node_or_null("TrainingDummy") == null, "training dummy is not in the survival scene")
	if survival == null or hud == null or enemies_root == null:
		main.queue_free()
		await _tree().process_frame
		return
	check_eq(survival.get_wave_total(), 5, "main survival uses 5 waves from data")
	await _tree().process_frame
	var wave_label := hud.get_node_or_null("Root/WaveLabel") as Label
	check(wave_label != null and wave_label.visible and wave_label.text.contains("WAVE 1 / 5"), "HUD shows WAVE 1 / 5")
	for _i in 160:
		await _tree().physics_frame
		if _tree().get_nodes_in_group("enemies").size() > 0:
			break
	await _tree().process_frame
	check(_tree().get_nodes_in_group("enemies").size() > 0, "wave 1 enemies spawn in main")
	var hostile_label := hud.get_node_or_null("Root/HostileLabel") as Label
	check(hostile_label != null and hostile_label.text.contains("HOSTILES"), "HUD shows hostile count")
	main.queue_free()
	await _tree().process_frame


func _spawn_world() -> void:
	_enemies_config = JSON.parse_string(FileAccess.get_file_as_string("res://data/enemies.json"))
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
	_hero.name = "TestHero"
	_tree().root.add_child(_hero)
	_hero.position = Vector3(0.0, 0.1, 3.0)
	for _i in 12:
		await _tree().physics_frame


func _add_enemy(type_name: String, position: Vector3) -> Enemy:
	var enemy: Enemy = (load(ENEMY_SCRIPTS[type_name]) as GDScript).new() as Enemy
	enemy.enemy_type = type_name
	enemy.target = _hero
	_enemies_root.add_child(enemy)
	enemy.global_position = position
	return enemy


func _choice_command(choice: int) -> InputCommand:
	var command := InputCommand.new()
	command.choice = choice
	return command


func _arena() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string("res://data/arena.json"))


func _fast_waves() -> Dictionary:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/waves.json"))
	var fast: Dictionary = data.duplicate(true)
	fast["first_wave_delay"] = 0.05
	fast["intermission"] = 0.05
	var waves: Array = []
	for wave: Dictionary in data["waves"]:
		var spawns: Array = []
		var seen_types: Dictionary = {}
		for group: Dictionary in wave["spawns"]:
			var type_name: String = String(group["type"])
			if seen_types.has(type_name):
				continue
			seen_types[type_name] = true
			spawns.append({"type": type_name, "count": 1, "delay": 0.0, "interval": 0.0})
		waves.append({"spawns": spawns})
	fast["waves"] = waves
	return fast


func _free() -> void:
	for node in _extras:
		node.queue_free()
	_extras.clear()
	_hero.queue_free()
	_floor.queue_free()
	_enemies_root.queue_free()
	await _tree().process_frame
