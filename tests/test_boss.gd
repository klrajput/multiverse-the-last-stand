extends "res://tests/suite.gd"
## T09 checks: Void Beast data, four phases, telegraphed attacks that only hit on
## resolve and can be dodged, summons, lingering energy zones, enrage, boss health
## bar, boss death clearing hazards and the survival boss flow.

const BOSS_DATA_PATH: String = "res://data/boss.json"
const ENEMY_SCRIPTS: Dictionary = {
	"shard": "res://src/actors/shard.gd",
	"spitter": "res://src/actors/spitter.gd",
}

var _floor: StaticBody3D
var _hero: Hero
var _enemies_root: Node3D
var _extras: Array[Node] = []
var _summons: Array[Dictionary] = []
var _phase_events: Array[int] = []


func test_boss_data_four_phases_and_telegraphs() -> void:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(BOSS_DATA_PATH))
	check(data is Dictionary, "boss.json parses")
	if not (data is Dictionary):
		return
	var boss: Dictionary = data
	check(String(boss.get("name", "")) == "VOID BEAST", "boss name from data")
	check(float(boss.get("hp", 0.0)) > 0.0, "boss has hp")
	var thresholds: Array = boss.get("phase_thresholds", [])
	check_eq(thresholds.size(), 4, "four phase thresholds")
	check_eq(float(thresholds[3]), 0.25, "enrage starts at 25% HP")
	check(float(thresholds[1]) > float(thresholds[2]) and float(thresholds[2]) > float(thresholds[3]), "thresholds descend")
	check_eq((boss.get("phase_colors", []) as Array).size(), 4, "four phase colours")
	check_eq((boss.get("phase_names", []) as Array).size(), 4, "four phase names")
	var attacks: Dictionary = boss.get("attacks", {})
	for attack_name in ["ground_strikes", "summon", "energy_zones"]:
		check(attacks.has(attack_name), "attack defined: " + attack_name)
		if attacks.has(attack_name):
			var cfg: Dictionary = attacks[attack_name]
			check(float(cfg.get("warning_time", 0.0)) >= 0.6, "warning time is readable: " + attack_name)
			check(float(cfg.get("recovery", 0.0)) > 0.0, "recovery exists: " + attack_name)
	var strikes: Dictionary = attacks.get("ground_strikes", {})
	check(int(strikes.get("count", 0)) >= 2, "ground strikes come in a sequence")
	check(int(strikes.get("count_enraged", 0)) > int(strikes.get("count", 0)), "enraged strikes are more numerous")
	var zones: Dictionary = attacks.get("energy_zones", {})
	check(float(zones.get("duration", 0.0)) > float(zones.get("warning_time", 0.0)), "zones linger after the warning")
	check(float(zones.get("tick_interval", 0.0)) > 0.0, "zones tick damage")
	var cycles: Dictionary = boss.get("cycles", {})
	for phase_key in ["1", "2", "3", "4"]:
		check(cycles.has(phase_key), "cycle defined for phase " + phase_key)
	check((cycles.get("1", []) as Array) == ["ground_strikes"], "phase 1 only ground strikes")
	check((cycles.get("2", []) as Array).has("summon"), "phase 2 adds summons")
	check((cycles.get("3", []) as Array).has("energy_zones"), "phase 3 adds energy zones")
	check_eq((cycles.get("4", []) as Array).size() >= 4, true, "phase 4 enraged cycle mixes attacks")


func test_boss_ground_strikes_warn_then_damage() -> void:
	await _spawn_world()
	var boss: VoidBeast = _spawn_boss(Vector3(0.0, 0.05, -4.0))
	_hero.global_position = Vector3(0.0, 0.1, 2.0)
	await _tree().physics_frame
	boss.force_attack("ground_strikes")
	check_eq(boss.get_last_attack(), "ground_strikes", "ground strikes started")
	check(boss.get_active_warning_count() >= 3, "ground strikes show warning shapes")
	var warning_nodes: Array = boss.find_children("*", "WarningShape", true, false)
	check(warning_nodes.size() >= 3, "warning nodes exist in the scene")
	var hp_before: float = _hero.get_health().current_hp
	for _i in 30:
		await _tree().physics_frame
	check_eq(_hero.get_health().current_hp, hp_before, "no damage during ground-strike warnings")
	for _i in 45:
		await _tree().physics_frame
	check(_hero.get_health().current_hp < hp_before, "ground strike damages a hero standing in it after the warning")
	check(hp_before - _hero.get_health().current_hp <= 22.0 * 1.5, "only the telegraphed strike lands, not the whole ring")
	await _free()


func test_boss_ground_strikes_are_dodgeable() -> void:
	await _spawn_world()
	var boss: VoidBeast = _spawn_boss(Vector3(0.0, 0.05, -4.0))
	_hero.global_position = Vector3(0.0, 0.1, 2.0)
	await _tree().physics_frame
	boss.force_attack("ground_strikes")
	check(boss.get_active_warning_count() >= 3, "warnings are shown before the strike")
	var hp_before: float = _hero.get_health().current_hp
	_hero.global_position = Vector3(-15.0, 0.1, 14.0)
	for _i in 80:
		await _tree().physics_frame
	check_eq(_hero.get_health().current_hp, hp_before, "moving out of every warning avoids all ground-strike damage")
	await _free()


func test_boss_energy_zones_warn_then_tick_and_dodge() -> void:
	await _spawn_world()
	var boss: VoidBeast = _spawn_boss(Vector3(0.0, 0.05, -4.0))
	_hero.global_position = Vector3(0.0, 0.1, 2.0)
	await _tree().physics_frame
	# Stationary hero: no damage during the warning, ticks once the zone is live.
	boss.force_attack("energy_zones")
	check(boss.has_hazard_kind("zone"), "energy zones are scheduled")
	check(boss.get_active_warning_count() >= 3, "zones telegraph with warning shapes")
	var hp_before: float = _hero.get_health().current_hp
	for _i in 45:
		await _tree().physics_frame
	check_eq(_hero.get_health().current_hp, hp_before, "no zone damage while the warning is still up")
	var zone_active: bool = false
	for _i in 40:
		await _tree().physics_frame
		if _hero.get_health().current_hp < hp_before:
			zone_active = true
			break
	check(zone_active, "standing in an active energy zone takes damage")
	check(hp_before - _hero.get_health().current_hp <= 18.0, "zone tick damage is small enough to react to")
	# Dodge variant on a fresh boss: step out before the zone activates.
	boss.queue_free()
	await _tree().process_frame
	var boss2: VoidBeast = _spawn_boss(Vector3(0.0, 0.05, -4.0))
	_hero.global_position = Vector3(0.0, 0.1, 2.0)
	_hero.get_health().reset()
	await _tree().physics_frame
	boss2.force_attack("energy_zones")
	for _i in 40:
		await _tree().physics_frame
	var hp_dodge: float = _hero.get_health().current_hp
	_hero.global_position = Vector3(-15.0, 0.1, 14.0)
	for _i in 70:
		await _tree().physics_frame
	check_eq(_hero.get_health().current_hp, hp_dodge, "leaving the telegraphed zone avoids its ticks")
	await _free()


func test_boss_summon_warns_then_spawns_adds() -> void:
	await _spawn_world()
	_summons.clear()
	var boss: VoidBeast = _spawn_boss(Vector3(0.0, 0.05, -1.5))
	_hero.global_position = Vector3(0.0, 0.1, 6.0)
	await _tree().physics_frame
	boss.force_attack("summon")
	check(boss.has_hazard_kind("summon"), "summon spots are scheduled")
	check(boss.get_active_warning_count() >= 2, "summon spots show warning shapes")
	for _i in 40:
		await _tree().physics_frame
	check(_summons.is_empty(), "no adds spawn during the summon warning")
	for _i in 50:
		await _tree().physics_frame
	check_eq(_summons.size(), 2, "summon warning resolves into two adds")
	check_eq(_tree().get_nodes_in_group("enemies").size(), 3, "boss plus two adds are alive")
	for entry: Dictionary in _summons:
		var add := entry["enemy"] as Enemy
		check(add != null and is_instance_valid(add), "summoned add exists")
		if add != null:
			check(add is ShardEnemy or add is SpitterEnemy, "add is a shard or spitter")
			check(absf(add.global_position.x) <= 18.0 and absf(add.global_position.z) <= 18.0, "add spawns inside the arena")
			add.set_physics_process(false)
	# Enraged summon count is larger and capped by max_adds.
	_summons.clear()
	CombatSystem.apply_damage(boss, 600.0, _hero, {"knockback": 0.0})
	check(boss.is_enraged(), "boss is enraged at low hp")
	boss.force_attack("summon")
	for _i in 100:
		await _tree().physics_frame
	check(_tree().get_nodes_in_group("enemies").size() <= 7, "summons are capped by max_adds")
	for entry: Dictionary in _summons:
		var add := entry["enemy"] as Enemy
		if add != null and is_instance_valid(add):
			add.set_physics_process(false)
	await _free()


func test_boss_four_phases_and_enrage() -> void:
	await _spawn_world()
	var boss: VoidBeast = _spawn_boss(Vector3(0.0, 0.05, -2.0))
	_hero.global_position = Vector3(0.0, 0.1, 6.0)
	_phase_events.clear()
	var handler: Callable = func(phase: int) -> void:
		_phase_events.append(phase)
	EventBus.instance.boss_phase_changed.connect(handler)
	await _tree().physics_frame
	check_eq(boss.get_boss_name(), "VOID BEAST", "boss name")
	check_eq(boss.get_phase(), 1, "starts in phase 1")
	check_eq(boss.get_phase_count(), 4, "four phases")
	check(not boss.is_enraged(), "not enraged in phase 1")
	check_eq(boss.get_phase_name(), "GROUND STRIKES", "phase 1 name")
	check_eq(boss._next_attack(), "ground_strikes", "phase 1 cycle is ground strikes")
	var max_hp: float = boss.get_health().max_hp
	check_eq(max_hp, 750.0, "boss hp from data")
	CombatSystem.apply_damage(boss, max_hp * 0.26, _hero, {"knockback": 0.0})
	check_eq(boss.get_phase(), 2, "phase 2 at 75% hp")
	check_eq(boss.get_phase_name(), "SUMMONS", "phase 2 name")
	check(boss._next_attack() == "ground_strikes", "phase 2 cycle starts with strikes")
	check_eq(boss._next_attack(), "summon", "phase 2 cycle then summons")
	CombatSystem.apply_damage(boss, max_hp * 0.25, _hero, {"knockback": 0.0})
	check_eq(boss.get_phase(), 3, "phase 3 at 50% hp")
	check_eq(boss.get_phase_name(), "ENERGY ZONES", "phase 3 name")
	CombatSystem.apply_damage(boss, max_hp * 0.26, _hero, {"knockback": 0.0})
	check_eq(boss.get_phase(), 4, "phase 4 at 25% hp")
	check(boss.is_enraged(), "enraged in phase 4")
	check_eq(boss.get_phase_name(), "ENRAGED", "phase 4 name")
	check_eq(_phase_events, [2, 3, 4], "phase changes are announced")
	check(boss.get_phase_color() == Color("#FF2B4A"), "phase 4 colour")
	check(boss._warning_scale() < 1.0, "enraged warnings are shorter")
	# Boss is immune to stun/knockback and ignores decoys.
	var position_before: Vector3 = boss.global_position
	boss.apply_stun(5.0)
	boss.apply_knockback(Vector3(50.0, 0.0, 0.0))
	await _tree().physics_frame
	check(not boss.is_stunned(), "boss cannot be stunned")
	check(Vector2(boss.global_position.x - position_before.x, boss.global_position.z - position_before.z).length() < 2.0, "knockback does not launch the boss")
	var decoy := Decoy.new()
	_tree().root.add_child(decoy)
	decoy.setup(30.0, 4.0, 0.5, 1.5, Color("#FF2E88"), 0.5)
	await _tree().process_frame
	boss._update_target()
	check(boss.target == _hero, "boss ignores decoys")
	decoy.queue_free()
	EventBus.instance.boss_phase_changed.disconnect(handler)
	await _free()


func test_boss_death_clears_hazards() -> void:
	await _spawn_world()
	var boss: VoidBeast = _spawn_boss(Vector3(0.0, 0.05, -4.0))
	_hero.global_position = Vector3(0.0, 0.1, 2.0)
	await _tree().physics_frame
	boss.force_attack("ground_strikes")
	check(boss.get_hazard_count() > 0, "hazards are active before the kill")
	var hp_before: float = _hero.get_health().current_hp
	var defeated: Array[bool] = [false]
	var handler: Callable = func() -> void:
		defeated[0] = true
	EventBus.instance.boss_defeated.connect(handler)
	CombatSystem.apply_damage(boss, 99999.0, _hero, {"knockback": 0.0})
	await _tree().process_frame
	check(defeated[0], "boss_defeated signal fires")
	check_eq(boss.get_hazard_count(), 0, "pending hazards are cleared on boss death")
	check(not boss.is_in_group("boss"), "dead boss leaves the boss group")
	check(not boss.is_in_group("enemies"), "dead boss leaves the enemies group")
	for _i in 70:
		await _tree().physics_frame
	check_eq(_hero.get_health().current_hp, hp_before, "no strike lands after the boss is dead")
	EventBus.instance.boss_defeated.disconnect(handler)
	await _free()


func test_boss_bar_ui() -> void:
	var bar := BossBar.new()
	_tree().root.add_child(bar)
	await _tree().process_frame
	check(not bar.is_shown(), "boss bar starts hidden")
	bar.show_boss("VOID BEAST")
	bar.update_boss(750.0, 750.0, 1, 4, "GROUND STRIKES", Color("#FFB000"), false, [1.0, 0.75, 0.5, 0.25])
	await _tree().process_frame
	check(bar.is_shown() and bar.visible, "boss bar shows")
	check_eq(bar.get_name_text(), "VOID BEAST", "boss bar shows the name")
	check(bar.get_phase_label_text().contains("PHASE 1 / 4"), "boss bar shows the phase")
	check(bar.get_phase_label_text().contains("GROUND STRIKES"), "boss bar names the current attack phase")
	check_eq(bar.get_health_ratio(), 1.0, "full health ratio")
	bar.update_boss(150.0, 750.0, 4, 4, "ENRAGED", Color("#FF2B4A"), true, [1.0, 0.75, 0.5, 0.25])
	await _tree().process_frame
	check(bar.get_health_ratio() < 0.25, "bar tracks low health")
	check(bar.get_phase_label_text().contains("ENRAGED"), "bar shows the enraged state")
	check(bar.get_phase_label_text().contains("PHASE 4 / 4"), "bar shows phase 4")
	bar.flash_phase()
	await _tree().process_frame
	bar.hide_boss()
	check(not bar.is_shown() and not bar.visible, "boss bar hides")
	bar.queue_free()
	await _tree().process_frame


func test_survival_boss_flow_and_boss_bar() -> void:
	await _spawn_world()
	var hud := Hud.new()
	hud.name = "TestHud"
	_tree().root.add_child(hud)
	_extras.append(hud)
	hud.bind(_hero, null, null)
	var mode := SurvivalMode.new()
	mode.name = "BossSurvival"
	_tree().root.add_child(mode)
	_extras.append(mode)
	mode.setup(_hero, _enemies_root, _arena(), _fast_waves())
	hud.set_survival(mode)
	check(not mode.is_boss_phase(), "run starts with waves, not the boss")
	var draft_count: int = 0
	var boss: VoidBeast = null
	for _i in 900:
		await _tree().physics_frame
		if mode.get_phase() == "victory":
			break
		if mode.get_phase() == "draft":
			draft_count += 1
			mode.handle_ui_command(_choice_command(1))
			await _tree().physics_frame
			if mode.get_phase() == "draft":
				mode.handle_ui_command(_choice_command(1))
				await _tree().physics_frame
			continue
		if mode.get_phase() == "boss" and mode.get_boss() != null:
			boss = mode.get_boss()
			break
		for enemy in _tree().get_nodes_in_group("enemies"):
			CombatSystem.apply_damage(enemy as Node, 999.0, _hero, {"knockback": 0.0})
	check_eq(draft_count, 5, "a fifth draft happens after wave 5 before the boss")
	check_eq(mode.get_phase(), "boss", "after wave 5 the run enters the boss phase")
	check(boss != null, "Void Beast spawned after its intro")
	if boss == null:
		await _free()
		return
	check(mode.accepts_input(), "player input is accepted during the boss fight")
	check_eq(mode.get_upgrades().get_owned_ids().size(), 5, "five upgrades owned for the boss fight")
	check(boss.is_in_group("boss"), "boss is in the boss group")
	check_eq(boss.get_boss_name(), "VOID BEAST", "boss name from data")
	await _tree().process_frame
	check(hud.is_boss_bar_visible(), "HUD boss bar appears when the boss spawns")
	var bar: BossBar = hud.get_boss_bar()
	if bar != null:
		check_eq(bar.get_name_text(), "VOID BEAST", "HUD bar shows the boss name")
		check(bar.get_phase_label_text().contains("PHASE 1 / 4"), "HUD bar starts at phase 1")
		var wave_label := hud.get_node_or_null("Root/WaveLabel") as Label
		check(wave_label != null and wave_label.text == "FINAL BOSS", "HUD wave label switches to FINAL BOSS")
		var hostile_label := hud.get_node_or_null("Root/HostileLabel") as Label
		check(hostile_label != null and hostile_label.text.contains("PHASE 1 / 4"), "HUD phase text shows the boss phase")
	var hp_before: float = boss.get_health().current_hp
	CombatSystem.apply_damage(boss, 200.0, _hero, {"knockback": 0.0})
	await _tree().process_frame
	check(boss.get_health().current_hp < hp_before, "boss takes damage through CombatSystem")
	if bar != null:
		check(bar.get_health_ratio() < 1.0, "HUD bar drops with boss damage")
	# Kill the boss + adds: the run is won and the bar hides.
	for enemy in _tree().get_nodes_in_group("enemies"):
		CombatSystem.apply_damage(enemy as Node, 99999.0, _hero, {"knockback": 0.0})
	for _i in 4:
		await _tree().physics_frame
	await _tree().process_frame
	check_eq(mode.get_phase(), "victory", "killing the Void Beast wins the run")
	var overlay: ResultOverlay = mode.get_overlay()
	if overlay != null:
		check_eq(overlay.get_title_text(), "VICTORY", "victory title after the boss")
		check(overlay.get_subtitle_text().contains("Void Beast"), "victory subtitle names the Void Beast")
	check(not hud.is_boss_bar_visible(), "boss bar hides after victory")
	check_eq(_tree().get_nodes_in_group("enemies").size(), 0, "boss adds are cleared on victory")
	mode.restart()
	for _i in 4:
		await _tree().physics_frame
	await _tree().process_frame
	check(mode.get_phase() == "intermission" or mode.get_phase() == "combat", "restart returns to the wave loop")
	check(mode.get_wave_index() <= 0, "restart resets the wave index")
	check(mode.accepts_input(), "input accepted after restart")
	check(not mode.is_boss_phase(), "restart clears the boss phase")
	check(mode.get_boss() == null, "restart removes the boss reference")
	check(not hud.is_boss_bar_visible(), "boss bar stays hidden after restart")
	check_eq(_tree().get_nodes_in_group("enemies").size(), 0, "restart clears boss and adds")
	await _free()


func test_main_hud_has_hidden_boss_bar() -> void:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	_tree().root.add_child(main)
	await _tree().process_frame
	var hud := main.get_node_or_null("Hud") as Hud
	check(hud != null, "main has a HUD")
	if hud != null:
		check(hud.get_boss_bar() != null, "HUD contains the boss bar")
		check(hud.get_node_or_null("Root/BossBar") != null, "boss bar is under the HUD root")
		check(not hud.is_boss_bar_visible(), "boss bar is hidden while fighting waves")
	main.queue_free()
	await _tree().process_frame


func _spawn_world() -> void:
	_floor = StaticBody3D.new()
	_floor.name = "TestBossFloor"
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(40.0, 1.0, 40.0)
	collision.shape = shape
	_floor.add_child(collision)
	_floor.position = Vector3(0.0, -0.5, 0.0)
	_tree().root.add_child(_floor)
	_enemies_root = Node3D.new()
	_enemies_root.name = "TestBossEnemies"
	_tree().root.add_child(_enemies_root)
	_hero = Hero.new()
	_hero.name = "TestBossHero"
	_tree().root.add_child(_hero)
	_hero.position = Vector3(0.0, 0.1, 6.0)
	for _i in 8:
		await _tree().physics_frame


func _spawn_boss(position: Vector3) -> VoidBeast:
	var boss := VoidBeast.new()
	boss.name = "TestBoss"
	boss.enemy_type = "void_beast"
	boss.target = _hero
	boss.hero_target = _hero
	boss.configure_arena(Vector3(40.0, 1.0, 40.0), [
		{"center": Vector3(5.0, 0.0, -5.0), "radius": 3.6},
		{"center": Vector3(-6.0, 0.0, 4.0), "radius": 3.6},
	])
	boss.set_summon_callback(Callable(self, "_on_summon_requested"))
	_enemies_root.add_child(boss)
	boss.global_position = position
	return boss


func _on_summon_requested(type_name: String, position: Vector3) -> void:
	var script_path: String = String(ENEMY_SCRIPTS.get(type_name, ""))
	if script_path == "":
		return
	var script: GDScript = load(script_path) as GDScript
	var enemy: Enemy = script.new() as Enemy
	enemy.enemy_type = type_name
	enemy.target = _hero
	enemy.hero_target = _hero
	_enemies_root.add_child(enemy)
	enemy.global_position = position
	_summons.append({"type": type_name, "enemy": enemy, "position": position})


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
	for enemy in _tree().get_nodes_in_group("enemies"):
		enemy.queue_free()
	if _hero != null and is_instance_valid(_hero):
		_hero.queue_free()
	if _floor != null and is_instance_valid(_floor):
		_floor.queue_free()
	if _enemies_root != null and is_instance_valid(_enemies_root):
		_enemies_root.queue_free()
	_hero = null
	_floor = null
	_enemies_root = null
	for _i in 2:
		await _tree().process_frame
