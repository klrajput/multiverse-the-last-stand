extends "res://tests/suite.gd"
## T02 checks: Health, CombatSystem damage/knockback/stun/death/invulnerability,
## Cooldown lifecycle and HUD bars.

class DummyTarget extends Node3D:
	var health: Health
	var knockback_received: Vector3 = Vector3.ZERO
	var stun_received: float = 0.0
	var invulnerable: bool = false

	func _init(maximum: float = 50.0) -> void:
		health = Health.new()
		add_child(health)
		health.setup(maximum)

	func get_health() -> Health:
		return health

	func apply_knockback(impulse: Vector3) -> void:
		knockback_received = impulse

	func apply_stun(duration: float) -> void:
		stun_received = maxf(stun_received, duration)

	func is_invulnerable() -> bool:
		return invulnerable


func test_health_damage_death_heal_reset() -> void:
	var health := Health.new()
	var deaths: Array = []
	health.died.connect(func() -> void: deaths.append(true))
	health.setup(50.0)
	check_eq(health.current_hp, 50.0, "setup sets full hp")
	check_eq(health.apply_damage(20.0), 20.0, "returns damage dealt")
	check_eq(health.current_hp, 30.0, "hp reduced")
	check(not health.is_dead, "alive after non-lethal hit")
	check_eq(health.apply_damage(40.0), 30.0, "overkill clamps to remaining hp")
	check(health.is_dead, "dead at zero hp")
	check_eq(deaths.size(), 1, "died signal emitted once")
	check_eq(health.apply_damage(10.0), 0.0, "dead health takes no more damage")
	check_eq(health.heal(10.0), 0.0, "dead health cannot heal")
	health.reset()
	check_eq(health.current_hp, 50.0, "reset restores hp")
	check(not health.is_dead, "reset revives")
	health.free()


func test_combat_system_damage_knockback_stun() -> void:
	var target := DummyTarget.new(50.0)
	var source := Node3D.new()
	_tree().root.add_child(source)
	_tree().root.add_child(target)
	source.global_position = Vector3.ZERO
	target.global_position = Vector3(0.0, 0.0, 2.0)
	var events: Array = []
	var listener := func(received_target: Node, amount: float, info: Dictionary) -> void:
		events.append({"target": received_target, "amount": amount, "info": info})
	EventBus.instance.damage_dealt.connect(listener)
	var dealt: float = CombatSystem.apply_damage(target, 10.0, source, {"knockback": 5.0, "stun": 0.5, "hitstop": 0.05, "attack": "test"})
	EventBus.instance.damage_dealt.disconnect(listener)
	check_eq(dealt, 10.0, "apply_damage returns dealt amount")
	check_eq(target.health.current_hp, 40.0, "damage reduced health")
	check(absf(target.knockback_received.z - 5.0) < 0.001, "knockback pushes away from source")
	check(target.knockback_received.y > 0.0, "knockback adds upward pop")
	check_eq(target.stun_received, 0.5, "stun applied")
	check_eq(events.size(), 1, "damage event emitted")
	if events.size() == 1:
		var info: Dictionary = events[0]["info"]
		check_eq(info["hitstop"], 0.05, "hitstop passes through")
		check_eq(info["attack"], "test", "info passes through")
		check(not info["is_kill"], "not a kill")
		check_eq(info["source"], source, "source recorded")
	target.queue_free()
	source.queue_free()
	await _tree().process_frame


func test_combat_system_kill_and_invulnerability() -> void:
	var target := DummyTarget.new(10.0)
	var source := Node3D.new()
	_tree().root.add_child(source)
	_tree().root.add_child(target)
	target.invulnerable = true
	check_eq(CombatSystem.apply_damage(target, 99.0, source), 0.0, "invulnerable target takes no damage")
	check_eq(target.health.current_hp, 10.0, "hp unchanged while invulnerable")
	target.invulnerable = false
	check_eq(CombatSystem.apply_damage(target, 99.0, source), 10.0, "lethal hit clamps to remaining hp")
	check(target.health.is_dead, "target dies")
	check_eq(CombatSystem.apply_damage(target, 5.0, source), 0.0, "dead target takes no damage")
	target.queue_free()
	source.queue_free()
	await _tree().process_frame


func test_cooldown_lifecycle() -> void:
	var cooldown := Cooldown.new()
	check(cooldown.is_ready(), "cooldown starts ready")
	cooldown.start(1.0)
	check(not cooldown.is_ready(), "not ready after start")
	check_eq(cooldown.ratio(), 1.0, "ratio starts at 1")
	cooldown.tick(0.4)
	check(absf(cooldown.remaining - 0.6) < 0.0001, "tick reduces remaining")
	check(absf(cooldown.ratio() - 0.6) < 0.0001, "ratio tracks remaining")
	cooldown.tick(0.7)
	check(cooldown.is_ready(), "ready after full duration")
	check_eq(cooldown.remaining, 0.0, "remaining clamps at zero")
	check_eq(cooldown.ratio(), 0.0, "ratio clamps at zero")


func test_hud_bars_track_health() -> void:
	var hero := Hero.new()
	var dummy := TrainingDummy.new()
	var camera := Camera3D.new()
	var hud := Hud.new()
	_tree().root.add_child(hero)
	_tree().root.add_child(dummy)
	_tree().root.add_child(camera)
	_tree().root.add_child(hud)
	camera.position = Vector3(0.0, 3.0, 8.0)
	camera.look_at(Vector3(0.0, 1.0, 2.0))
	camera.current = true
	hud.bind(hero, dummy, camera)
	await _tree().process_frame
	await _tree().process_frame
	check_eq(hud.get_bar_value("player"), 100.0, "player bar starts full")
	check_eq(hud.get_bar_value("dummy"), 60.0, "dummy bar starts full")
	CombatSystem.apply_damage(dummy, 8.0, hero, {})
	await _tree().process_frame
	check_eq(hud.get_bar_value("dummy"), 52.0, "dummy bar follows damage")
	hud.queue_free()
	hero.queue_free()
	dummy.queue_free()
	camera.queue_free()
	await _tree().process_frame
