class_name BurnEffect
extends Node
## Damage-over-time applied by the "Ember Rounds" upgrade (2 ticks, 1 s).

var target: Node
var source: Node
var ticks_left: int = 0
var interval: float = 0.5
var damage: float = 2.0
var _timer: float = 0.0


func setup(burn_target: Node, burn_source: Node, burn_damage: float, burn_interval: float, burn_ticks: int) -> void:
	target = burn_target
	source = burn_source
	damage = burn_damage
	interval = maxf(burn_interval, 0.05)
	ticks_left = burn_ticks
	_timer = interval


func refresh() -> void:
	_timer = interval


func _physics_process(delta: float) -> void:
	if target == null or not is_instance_valid(target) or not target.has_method("get_health"):
		queue_free()
		return
	var health: Health = target.get_health()
	if health == null or health.is_dead:
		queue_free()
		return
	_timer -= delta
	if _timer <= 0.0:
		_timer += interval
		ticks_left -= 1
		CombatSystem.apply_damage(target, damage, source, {
			"knockback": 0.0,
			"knockback_up": 0.0,
			"stun": 0.0,
			"hitstop": 0.0,
			"attack": "burn",
		})
		if ticks_left <= 0:
			queue_free()
