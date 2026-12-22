extends "res://tests/suite.gd"
## T06 checks: 12 upgrades, 3 fusions, draft rolls, seeded Daily Rift,
## collection list, draft UI and each upgrade/fusion effect in play.

class RecordingTarget extends Node3D:
	var health: Health
	var knockback: Vector3 = Vector3.ZERO

	func _init(maximum: float = 1000.0) -> void:
		health = Health.new()
		add_child(health)
		health.setup(maximum)

	func get_health() -> Health:
		return health

	func apply_knockback(impulse: Vector3) -> void:
		knockback = impulse


var _floor: StaticBody3D
var _hero: Hero
var _enemies_root: Node3D
var _extras: Array[Node] = []


func test_upgrade_definitions_and_apply() -> void:
	var upgrades := RunUpgrades.new()
	upgrades.setup()
	check_eq(upgrades.get_upgrade_count(), 12, "12 upgrades from docs/02")
	check_eq(upgrades.get_fusion_count(), 3, "3 fusions")
	check_eq(upgrades.get_draft_count(), 3, "draft offers 3 upgrades")
	check(upgrades.apply("damage"), "apply damage upgrade")
	check(absf(upgrades.get_stat("damage_multiplier") - 1.15) < 0.0001, "+15% damage")
	check(not upgrades.apply("damage"), "cannot pick the same upgrade twice")
	check(not upgrades.apply("does_not_exist"), "unknown upgrade rejected")
	check(upgrades.apply("cooldown"), "apply cooldown upgrade")
	check(absf(upgrades.get_stat("cooldown_multiplier") - 0.88) < 0.0001, "-12% cooldowns")
	upgrades.reset()
	check(upgrades.get_owned_ids().is_empty(), "reset clears owned upgrades")
	check(absf(upgrades.get_stat("damage_multiplier") - 1.0) < 0.0001, "reset restores base stats")


func test_draft_roll_is_unique_random_and_seeded() -> void:
	var upgrades := RunUpgrades.new()
	upgrades.setup()
	var ids_a: Array[String] = _ids(upgrades.roll_draft(_rng(12345), 3))
	var ids_b: Array[String] = _ids(upgrades.roll_draft(_rng(12345), 3))
	var ids_c: Array[String] = _ids(upgrades.roll_draft(_rng(98765), 3))
	check_eq(ids_a.size(), 3, "draft offers three upgrades")
	check(ids_a[0] != ids_a[1] and ids_a[1] != ids_a[2] and ids_a[0] != ids_a[2], "draft choices are unique")
	check_eq(ids_a, ids_b, "same seed gives the same draft")
	check(ids_a != ids_c, "different seed gives a different draft")
	upgrades.apply(ids_a[0])
	var ids_d: Array[String] = _ids(upgrades.roll_draft(_rng(12345), 3))
	check(not ids_d.has(ids_a[0]), "owned upgrade is not offered again")


func test_fusions_unlock_from_pairs() -> void:
	var upgrades := RunUpgrades.new()
	upgrades.setup()
	upgrades.apply("extra_projectile")
	var unlocked: Array[Dictionary] = upgrades.check_fusions()
	check(unlocked.is_empty(), "one half does not unlock a fusion")
	upgrades.apply("chain_target")
	unlocked = upgrades.check_fusions()
	check_eq(unlocked.size(), 1, "pair unlocks one fusion")
	check_eq(String(unlocked[0]["id"]), "storm_herald", "Storm Herald unlocked")
	check(upgrades.has_fusion("storm_herald"), "fusion recorded")
	check_eq(upgrades.check_fusions().size(), 0, "fusion unlocks only once")
	upgrades.apply("shield_after_dash")
	upgrades.apply("cooldown")
	check_eq(upgrades.check_fusions().size(), 1, "Supernova Guard unlocked")
	upgrades.apply("ult_charge")
	upgrades.apply("damage")
	check_eq(upgrades.check_fusions().size(), 1, "Eternal Tempest unlocked")
	check_eq(upgrades.get_fusion_ids().size(), 3, "all three fusions unlocked")


func test_damage_knockback_and_crit_upgrades() -> void:
	await _spawn_world()
	_apply(["damage"])
	var target := RecordingTarget.new(1000.0)
	_tree().root.add_child(target)
	target.global_position = Vector3(0.0, 0.0, 2.0)
	var dealt: float = CombatSystem.apply_damage(target, 10.0, _hero, {"knockback": 4.0, "knockback_up": 0.0, "attack": "basic"})
	check(absf(dealt - 11.5) < 0.001, "+15% damage upgrade applies to hero hits")
	check(absf(target.knockback.length() - 4.0) < 0.01, "no knockback upgrade: knockback unchanged")
	target.queue_free()
	_apply(["knockback"])
	var target2 := RecordingTarget.new(1000.0)
	_tree().root.add_child(target2)
	target2.global_position = Vector3(0.0, 0.0, 2.0)
	CombatSystem.apply_damage(target2, 10.0, _hero, {"knockback": 4.0, "knockback_up": 0.0, "attack": "basic"})
	check(absf(target2.knockback.length() - 6.0) < 0.01, "+50% knockback upgrade applies")
	target2.queue_free()
	_apply(["crit"])
	var target3 := RecordingTarget.new(100000.0)
	_tree().root.add_child(target3)
	target3.global_position = Vector3(0.0, 0.0, 2.0)
	var amounts: Array[float] = []
	var listener := func(_t: Node, amount: float, _info: Dictionary) -> void:
		amounts.append(amount)
	EventBus.instance.damage_dealt.connect(listener)
	seed(1234)
	for _i in 120:
		CombatSystem.apply_damage(target3, 10.0, _hero, {"attack": "basic", "knockback": 0.0})
	EventBus.instance.damage_dealt.disconnect(listener)
	var crits: int = 0
	var normals: int = 0
	for amount in amounts:
		if absf(amount - 17.25) < 0.001:
			crits += 1
		elif absf(amount - 11.5) < 0.001:
			normals += 1
	check(crits > 0, "crit upgrade produces 1.5x crits")
	check(normals > 0, "crit upgrade still produces normal hits")
	check_eq(crits + normals, 120, "every hit is either normal or crit")
	target3.queue_free()
	await _free()


func test_move_speed_and_cooldown_upgrades() -> void:
	await _spawn_world()
	_apply(["move_speed", "cooldown"])
	var run := InputCommand.new()
	run.move = Vector2(0.0, 1.0)
	for _i in 30:
		_hero.apply_command(run)
		await _tree().physics_frame
	check(absf(_hero.velocity.z) > 9.0 and absf(_hero.velocity.z) <= 9.7, "move speed upgrade raises speed to 9.6")
	var basic: Ability = _hero.get_ability("basic")
	_hero.apply_command(_attack_command())
	await _tree().physics_frame
	await _tree().physics_frame
	check(not basic.cooldown.is_ready(), "attack starts cooldown")
	check(absf(basic.cooldown.duration - 0.35 * 0.88) < 0.01, "cooldown upgrade shortens ability cooldown by 12%")
	await _free()


func test_max_hp_and_shield_after_dash_upgrades() -> void:
	await _spawn_world()
	_apply(["max_hp"])
	check_eq(_hero.get_health().max_hp, 125.0, "+25 max HP upgrade")
	check_eq(_hero.get_health().current_hp, 125.0, "new max HP is filled")
	_apply(["shield_after_dash"])
	_hero.apply_command(_ability_command("ability_2"))
	await _tree().physics_frame
	await _tree().physics_frame
	check(absf(_hero.get_shield_hp() - 15.0) < 0.01, "Static Dash grants a 15 HP shield")
	for _i in 15:
		await _tree().physics_frame
	check(not _hero.is_invulnerable(), "dash i-frames ended")
	var hp_before: float = _hero.get_health().current_hp
	CombatSystem.apply_damage(_hero, 10.0, null, {"knockback": 0.0})
	check_eq(_hero.get_health().current_hp, hp_before, "shield absorbs damage before HP")
	check(absf(_hero.get_shield_hp() - 5.0) < 0.01, "shield reduced by absorbed damage")
	CombatSystem.apply_damage(_hero, 10.0, null, {"knockback": 0.0})
	check_eq(_hero.get_shield_hp(), 0.0, "shield breaks after absorbing 15")
	check(absf(_hero.get_health().current_hp - (hp_before - 5.0)) < 0.01, "overflow damage hits HP")
	await _free()


func test_extra_projectiles_upgrade() -> void:
	await _spawn_world()
	_apply(["extra_projectile"])
	var basic := _hero.get_ability("basic") as ArcBoltAbility
	check(basic != null, "basic is arc bolt")
	if basic != null:
		_hero.apply_command(_attack_command())
		await _tree().physics_frame
		await _tree().physics_frame
		check_eq(basic.active_projectile_count(), 2, "extra projectile fires a second bolt")
	await _free()


func test_ultimate_charge_and_lifesteal_upgrades() -> void:
	await _spawn_world()
	var dummy: TrainingDummy = _add_dummy(Vector3(0.0, 0.05, 1.5))
	for _i in 3:
		await _tree().physics_frame
	_apply(["ult_charge"])
	CombatSystem.apply_damage(dummy, 10.0, _hero, {"attack": "basic", "knockback": 0.0})
	check(absf(_hero.get_ultimate_charge() - 25.0) < 0.01, "+25% ultimate charge upgrade")
	CombatSystem.apply_damage(_hero, 20.0, null, {"knockback": 0.0})
	check(absf(_hero.get_health().current_hp - 80.0) < 0.01, "hero took 20 damage")
	_apply(["lifesteal"])
	var hp_before: float = _hero.get_health().current_hp
	CombatSystem.apply_damage(dummy, 10.0, _hero, {"attack": "basic", "knockback": 0.0})
	check(absf(_hero.get_health().current_hp - (hp_before + 0.4)) < 0.001, "lifesteal heals 4% of damage dealt")
	await _free()


func test_burn_on_hit_upgrade() -> void:
	await _spawn_world()
	var dummy: TrainingDummy = _add_dummy(Vector3(0.0, 0.05, 1.5))
	for _i in 3:
		await _tree().physics_frame
	_apply(["burn_on_hit"])
	var health: Health = dummy.get_health()
	CombatSystem.apply_damage(dummy, 8.0, _hero, {"attack": "basic", "knockback": 0.0})
	check_eq(health.current_hp, 52.0, "initial hit lands")
	var deadline: int = Time.get_ticks_msec() + 2500
	while health.current_hp > 48.001 and Time.get_ticks_msec() < deadline:
		await _tree().physics_frame
	check(absf(health.current_hp - 48.0) < 0.001, "burn ticks 2 x 2 damage over 1 s")
	check(dummy.has_meta("burn_effect"), "burn effect attached")
	await _free()


func test_chain_target_upgrade() -> void:
	await _spawn_world()
	var dummies: Array[TrainingDummy] = []
	for x in [0.0, 1.5, 3.0, 4.5, 6.0]:
		dummies.append(_add_dummy(Vector3(x, 0.05, 0.5)))
	for _i in 4:
		await _tree().physics_frame
	var special: Ability = _hero.get_ability("special")
	_hero.apply_command(_ability_command("ability_1"))
	await _tree().physics_frame
	await _tree().physics_frame
	check_eq(_count_damaged(dummies), 4, "base Chain Lightning hits 4 targets")
	_apply(["chain_target"])
	special.cooldown.remaining = 0.0
	await _tree().physics_frame
	_hero.apply_command(_ability_command("ability_1"))
	await _tree().physics_frame
	await _tree().physics_frame
	check_eq(_count_damaged(dummies), 5, "chain target upgrade hits a 5th target")
	await _free()


func test_storm_herald_fusion() -> void:
	await _spawn_world()
	_apply(["extra_projectile", "chain_target"])
	var unlocked: Array[Dictionary] = _hero.get_run_upgrades().check_fusions()
	check_eq(unlocked.size(), 1, "pair unlocks Storm Herald")
	check(_hero.has_fusion("storm_herald"), "hero sees Storm Herald fusion")
	var dummies: Array[TrainingDummy] = []
	for position in [Vector3(0, 0.05, 0.5), Vector3(1.5, 0.05, 0.5), Vector3(3, 0.05, 0.5), Vector3(4.5, 0.05, 0.5), Vector3(-1.5, 0.05, 0.5), Vector3(0, 0.05, -1.5), Vector3(1.5, 0.05, -1.5)]:
		dummies.append(_add_dummy(position))
	for _i in 4:
		await _tree().physics_frame
	_hero.apply_command(_ability_command("ability_1"))
	await _tree().physics_frame
	await _tree().physics_frame
	check_eq(_count_damaged(dummies), 7, "Storm Herald chains to 7 targets")
	for dummy in dummies:
		check(absf(dummy.get_health().current_hp - (60.0 - 6.0 * 1.4)) < 0.01, "Storm Herald chain damage +40%")
	await _free()


func test_supernova_guard_fusion() -> void:
	await _spawn_world()
	_apply(["shield_after_dash", "cooldown"])
	var unlocked: Array[Dictionary] = _hero.get_run_upgrades().check_fusions()
	check_eq(unlocked.size(), 1, "pair unlocks Supernova Guard")
	check(_hero.has_fusion("supernova_guard"), "hero sees Supernova Guard")
	var dummy: TrainingDummy = _add_dummy(Vector3(2.0, 0.05, 1.0))
	for _i in 3:
		await _tree().physics_frame
	_hero.apply_command(_ability_command("ability_2"))
	for _i in 16:
		await _tree().physics_frame
	check(absf(_hero.get_shield_hp() - 30.0) < 0.01, "Supernova Guard doubles the dash shield")
	check(dummy.get_health().current_hp < 60.0, "Supernova Guard widens the dash hitbox")
	await _free()


func test_eternal_tempest_fusion() -> void:
	await _spawn_world()
	_apply(["ult_charge", "damage"])
	var unlocked: Array[Dictionary] = _hero.get_run_upgrades().check_fusions()
	check_eq(unlocked.size(), 1, "pair unlocks Eternal Tempest")
	check(_hero.has_fusion("eternal_tempest"), "hero sees Eternal Tempest fusion")
	var dummy: TrainingDummy = _add_dummy(Vector3(0.0, 0.05, -8.0))
	for _i in 3:
		await _tree().physics_frame
	_hero.add_ultimate_charge(100.0)
	var ultimate := _hero.get_ability("ultimate") as CityBlockStormAbility
	check(ultimate != null, "ultimate is city-block storm")
	if ultimate != null:
		check(absf(ultimate._effective_radius() - 9.0 * 1.25) < 0.01, "Eternal Tempest radius +25%")
	_hero.apply_command(_ability_command("ultimate"))
	await _tree().physics_frame
	await _tree().physics_frame
	check(ultimate != null and ultimate.is_warning_active(), "ultimate telegraphs first")
	var deadline: int = Time.get_ticks_msec() + 2500
	while dummy.get_health().current_hp >= 60.0 and Time.get_ticks_msec() < deadline:
		_hero.apply_command(InputCommand.new())
		await _tree().physics_frame
	check(dummy.get_health().current_hp < 60.0, "Eternal Tempest storm reaches a target 11 m away")
	await _free()


func test_daily_rift_seed_and_best() -> void:
	check_eq(DailyRift.seed_for_date(2026, 12, 22), 20261222, "daily seed from date")
	var today: int = DailyRift.seed_for_today()
	check(today > 20000000, "today's seed looks like YYYYMMDD")
	check_eq(DailyRift.seed_for_today(), today, "today's seed is stable")
	DailyRift.clear_bests()
	check(DailyRift.record(777, false, 2), "first record is a new best")
	check_eq(int(DailyRift.get_best(777)["wave"]), 2, "best wave stored")
	check(not DailyRift.record(777, false, 1), "lower wave is not a new best")
	check_eq(int(DailyRift.get_best(777)["wave"]), 2, "best wave unchanged")
	check(DailyRift.record(777, true, 5), "victory is a new best")
	var best: Dictionary = DailyRift.get_best(777)
	check(bool(best["victory"]), "victory stored")
	check_eq(int(best["wave"]), 5, "victory wave stored")
	check_eq(DailyRift.get_best(123)["victory"], false, "other seed unaffected")
	DailyRift.clear_bests()


func test_seeded_run_drafts_are_repeatable() -> void:
	await _spawn_world()
	var mode := SurvivalMode.new()
	mode.name = "SeededSurvival"
	_tree().root.add_child(mode)
	_extras.append(mode)
	mode.setup(_hero, _enemies_root, _arena(), _fast_waves(), {"seed": 777})
	check_eq(mode.get_run_seed(), 777, "fixed seed set on run")
	check(not mode.is_daily(), "fixed seed run is not daily")
	var first_ids: Array[String] = await _advance_to_draft(mode)
	check_eq(first_ids.size(), 3, "first draft has 3 choices")
	mode.restart()
	check_eq(mode.get_run_seed(), 777, "restart keeps the fixed seed")
	var second_ids: Array[String] = await _advance_to_draft(mode)
	check_eq(first_ids, second_ids, "same seed produces the same draft")
	await _free()


func test_daily_rift_run_records_best() -> void:
	DailyRift.clear_bests()
	await _spawn_world()
	var mode := SurvivalMode.new()
	mode.name = "DailySurvival"
	_tree().root.add_child(mode)
	_extras.append(mode)
	mode.setup(_hero, _enemies_root, _arena(), _fast_waves(), {"daily": true})
	check(mode.is_daily(), "daily run flagged")
	var today: int = DailyRift.seed_for_today()
	check_eq(mode.get_run_seed(), today, "daily run uses today's seed")
	for _i in 8:
		await _tree().physics_frame
	CombatSystem.apply_damage(_hero, 999.0, null, {"knockback": 0.0})
	for _i in 3:
		await _tree().physics_frame
	check_eq(mode.get_phase(), "defeat", "daily run can be lost")
	check_eq(int(DailyRift.get_best(today)["wave"]), 1, "daily loss records wave reached")
	var overlay: ResultOverlay = mode.get_overlay()
	check(overlay != null and overlay.is_shown(), "defeat overlay shown in daily")
	if overlay != null:
		var daily_button := overlay.get_node_or_null("Root/Center/Panel/Column/DailyRift") as Button
		check(daily_button != null, "Daily Rift button exists on the result overlay")
		if daily_button != null:
			daily_button.pressed.emit()
	for _i in 4:
		await _tree().physics_frame
	check(mode.is_daily(), "Daily Rift button starts another daily run")
	check(mode.accepts_input(), "daily restart resumes the run")
	check(mode.get_wave_index() <= 0, "daily restart resets waves")
	check(not _hero.is_dead(), "hero revived for the daily restart")
	check(overlay != null and not overlay.is_shown(), "daily restart hides the overlay")
	for _i in 900:
		await _tree().physics_frame
		if mode.get_phase() == "draft":
			mode.handle_ui_command(_choice_command(1))
			await _tree().physics_frame
			if mode.get_phase() == "draft":
				mode.handle_ui_command(_choice_command(1))
				await _tree().physics_frame
			continue
		for enemy in _tree().get_nodes_in_group("enemies"):
			CombatSystem.apply_damage(enemy as Node, 999.0, _hero, {"knockback": 0.0})
		if mode.get_phase() == "victory":
			break
	check_eq(mode.get_phase(), "victory", "daily run can be won")
	var best_after_win: Dictionary = DailyRift.get_best(today)
	check(bool(best_after_win["victory"]), "daily win records victory")
	check_eq(int(best_after_win["wave"]), 5, "daily win records wave 5")
	DailyRift.clear_bests()
	await _free()


func test_survival_fusion_reveal_and_draft() -> void:
	await _spawn_world()
	var mode := SurvivalMode.new()
	mode.name = "FusionSurvival"
	_tree().root.add_child(mode)
	_extras.append(mode)
	mode.setup(_hero, _enemies_root, _arena(), _fast_waves())
	check(mode.get_upgrades().apply("extra_projectile"), "pre-own one fusion half")
	for _i in 300:
		await _tree().physics_frame
		if mode.get_phase() == "draft":
			break
		for enemy in _tree().get_nodes_in_group("enemies"):
			CombatSystem.apply_damage(enemy as Node, 999.0, _hero, {"knockback": 0.0})
	check_eq(mode.get_phase(), "draft", "draft opens after wave 1")
	check(mode.get_draft_ui().is_draft_visible(), "draft UI is visible")
	check(mode.get_draft_ui().get_choices().size() >= 1, "draft has choices")
	check(mode.choose_upgrade("chain_target"), "second half can be chosen")
	check(mode.is_reveal_active(), "fusion reveal opens")
	check(mode.get_draft_ui().is_reveal_visible(), "reveal UI visible")
	check(mode.get_draft_ui().get_reveal_text().contains("STORM HERALD"), "reveal names Storm Herald")
	check(_hero.has_fusion("storm_herald"), "fusion active on hero")
	check_eq(mode.get_phase(), "draft", "run waits for reveal dismissal")
	mode.handle_ui_command(_choice_command(1))
	await _tree().physics_frame
	check(not mode.is_reveal_active(), "reveal dismissed")
	check_eq(mode.get_phase(), "intermission", "draft closes into intermission")
	check(not mode.get_draft_ui().is_draft_visible(), "draft UI hidden")
	await _free()


func test_collection_panel_lists_build() -> void:
	var upgrades := RunUpgrades.new()
	upgrades.setup()
	upgrades.apply("damage")
	var panel := CollectionPanel.new()
	_tree().root.add_child(panel)
	await _tree().process_frame
	panel.setup(upgrades)
	panel.show_collection()
	check(panel.is_open(), "collection opens")
	var text: String = panel.get_text()
	check(text.contains("COLLECTION"), "title present")
	check(text.contains("Upgrades 1 / 12"), "upgrade count summary")
	check(text.contains("[x] Overcharged Cells"), "owned upgrade marked")
	check(text.contains("[  ] Static Laces"), "unowned upgrade listed")
	check(text.contains("hidden pair for SPECIAL"), "locked fusion is hidden")
	upgrades.apply("extra_projectile")
	upgrades.apply("chain_target")
	upgrades.check_fusions()
	panel.refresh()
	text = panel.get_text()
	check(text.contains("[x] Storm Herald"), "unlocked fusion listed")
	check(text.contains("Fusions 1 / 3"), "fusion count summary")
	panel.hide_collection()
	check(not panel.is_open(), "collection closes")
	panel.queue_free()
	await _tree().process_frame


func test_collection_toggle_in_survival() -> void:
	await _spawn_world()
	var mode := SurvivalMode.new()
	mode.name = "CollectionSurvival"
	_tree().root.add_child(mode)
	_extras.append(mode)
	mode.setup(_hero, _enemies_root, _arena(), _fast_waves())
	check(mode.get_phase() == "intermission", "run starts in intermission")
	var panel := mode.get_collection_panel()
	check(panel != null, "survival has collection panel")
	mode.handle_ui_command(_collection_command())
	check(panel != null and panel.is_open(), "Tab opens collection during intermission")
	if panel != null:
		check(panel.get_text().contains("COLLECTION"), "collection text available")
	mode.handle_ui_command(_collection_command())
	await _tree().physics_frame
	check(panel != null and not panel.is_open(), "Tab closes collection")
	await _free()


func test_upgrade_draft_ui() -> void:
	var draft := UpgradeDraft.new()
	_tree().root.add_child(draft)
	await _tree().process_frame
	check(not draft.is_draft_visible(), "draft starts hidden")
	var upgrades := RunUpgrades.new()
	upgrades.setup()
	var choices: Array[Dictionary] = upgrades.roll_draft(_rng(5), 3)
	var picked: Array[String] = []
	var continues: Array[int] = []
	var on_pick := func(id: String) -> void:
		picked.append(id)
	var on_continue := func() -> void:
		continues.append(1)
	draft.upgrade_picked.connect(on_pick)
	draft.continue_pressed.connect(on_continue)
	draft.show_draft(choices, 2)
	check(draft.is_draft_visible(), "draft shows cards")
	check_eq(draft.get_choices().size(), 3, "3 choices stored")
	draft.handle_command(_choice_command(2))
	check_eq(picked.size(), 1, "choice key picks a card")
	if picked.size() == 1:
		check_eq(picked[0], String(choices[1]["id"]), "choice 2 picks the second card")
	draft.show_draft(choices, 2)
	var card := draft.find_child("Card1", true, false) as Button
	check(card != null, "card button exists")
	if card != null:
		card.pressed.emit()
	check_eq(picked.size(), 2, "clicking a card picks it")
	if picked.size() == 2:
		check_eq(picked[1], String(choices[0]["id"]), "card 1 picks the first card")
	var fusion_def: Dictionary = upgrades.get_fusion_definition("storm_herald")
	draft.show_fusion_reveal([fusion_def])
	check(draft.is_reveal_visible(), "fusion reveal visible")
	check(draft.get_reveal_text().contains("Storm Herald"), "reveal shows fusion name")
	draft.handle_command(_choice_command(1))
	check_eq(continues.size(), 1, "continue emitted from reveal")
	draft.hide_all()
	check(not draft.is_reveal_visible(), "hide_all hides reveal")
	draft.upgrade_picked.disconnect(on_pick)
	draft.continue_pressed.disconnect(on_continue)
	draft.queue_free()
	await _tree().process_frame


# ------------------------------- helpers -------------------------------

func _spawn_world() -> void:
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


func _add_dummy(position: Vector3) -> TrainingDummy:
	var dummy := TrainingDummy.new()
	dummy.name = "TestDummy"
	_tree().root.add_child(dummy)
	dummy.position = position
	_extras.append(dummy)
	return dummy


func _apply(ids: Array[String]) -> void:
	for id in ids:
		check(_hero.get_run_upgrades().apply(id), "apply upgrade: " + id)
	_hero.refresh_upgrade_stats()


func _count_damaged(dummies: Array[TrainingDummy]) -> int:
	var count: int = 0
	for dummy in dummies:
		if dummy.get_health().current_hp < dummy.get_health().max_hp:
			count += 1
	return count


func _advance_to_draft(mode: SurvivalMode, timeout: int = 400) -> Array[String]:
	for _i in timeout:
		await _tree().physics_frame
		if mode.get_phase() == "draft":
			return _ids(mode.get_draft_choices())
		for enemy in _tree().get_nodes_in_group("enemies"):
			CombatSystem.apply_damage(enemy as Node, 999.0, _hero, {"knockback": 0.0})
	return []


func _ids(choices: Array[Dictionary]) -> Array[String]:
	var ids: Array[String] = []
	for choice in choices:
		ids.append(String(choice["id"]))
	return ids


func _rng(seed_value: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	return rng


func _choice_command(choice: int) -> InputCommand:
	var command := InputCommand.new()
	command.choice = choice
	return command


func _collection_command() -> InputCommand:
	var command := InputCommand.new()
	command.collection = true
	return command


func _attack_command() -> InputCommand:
	var command := InputCommand.new()
	command.attack = true
	return command


func _ability_command(action: String) -> InputCommand:
	var command := InputCommand.new()
	command.set(action, true)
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
