class_name Health
extends Node
## Hit points for any combatant. Only CombatSystem.apply_damage() should call
## apply_damage(), so every hit goes through one place.

signal changed(current: float, maximum: float)
signal died

var max_hp: float = 0.0
var current_hp: float = 0.0
var is_dead: bool = false


func setup(maximum: float) -> void:
	max_hp = maximum
	current_hp = maximum
	is_dead = false
	changed.emit(current_hp, max_hp)


func apply_damage(amount: float) -> float:
	if is_dead or amount <= 0.0:
		return 0.0
	var dealt: float = minf(amount, current_hp)
	current_hp -= dealt
	if current_hp <= 0.0:
		current_hp = 0.0
		is_dead = true
	changed.emit(current_hp, max_hp)
	if is_dead:
		died.emit()
	return dealt


func set_max_hp(new_max: float) -> void:
	var delta: float = new_max - max_hp
	max_hp = maxf(new_max, 1.0)
	if delta > 0.0:
		current_hp = minf(max_hp, current_hp + delta)
	else:
		current_hp = minf(current_hp, max_hp)
	changed.emit(current_hp, max_hp)


func heal(amount: float) -> float:
	if amount <= 0.0 or is_dead:
		return 0.0
	var healed: float = minf(amount, max_hp - current_hp)
	current_hp += healed
	changed.emit(current_hp, max_hp)
	return healed


func reset() -> void:
	current_hp = max_hp
	is_dead = false
	changed.emit(current_hp, max_hp)
