class_name Cooldown
extends RefCounted
## Small reusable cooldown timer for attacks and abilities.

var duration: float = 0.0
var remaining: float = 0.0


func start(value: float) -> void:
	duration = value
	remaining = value


func tick(delta: float) -> void:
	remaining = maxf(0.0, remaining - delta)


func is_ready() -> bool:
	return remaining <= 0.0


func ratio() -> float:
	if duration <= 0.0:
		return 0.0
	return clampf(remaining / duration, 0.0, 1.0)
