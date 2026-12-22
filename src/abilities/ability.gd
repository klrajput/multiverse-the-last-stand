class_name Ability
extends Node
## Shared base for all hero abilities (Volt in T03, all heroes in T07).
## Subclasses implement _execute() and, when needed, _update_state(delta).
## Cooldowns and the 150 ms input buffer live here; tuning comes from heroes.json.

var owner_hero: Hero
var config: Dictionary = {}
var slot: String = ""
var cooldown: Cooldown = Cooldown.new()
var buffer_left: float = 0.0


func setup(hero: Hero, ability_config: Dictionary, ability_slot: String) -> void:
	owner_hero = hero
	config = ability_config
	slot = ability_slot


func request_activation(buffer_time: float) -> void:
	buffer_left = maxf(buffer_left, buffer_time)


func update(delta: float) -> void:
	cooldown.tick(delta)
	_update_state(delta)
	if buffer_left > 0.0:
		if is_ready():
			buffer_left = 0.0
			_execute()
		else:
			buffer_left = maxf(0.0, buffer_left - delta)


func is_ready() -> bool:
	return can_activate() and cooldown.is_ready()


func can_activate() -> bool:
	return true


func start_cooldown() -> void:
	var multiplier: float = 1.0
	if owner_hero != null:
		multiplier = owner_hero.get_upgrade_stat("cooldown_multiplier")
	cooldown.start(maxf(float(config["cooldown"]) * multiplier, 0.05))


func reset() -> void:
	cooldown.remaining = 0.0
	cooldown.duration = 0.0
	buffer_left = 0.0
	_reset()


func _reset() -> void:
	pass


func _execute() -> void:
	pass


func _update_state(_delta: float) -> void:
	pass
