class_name GroundSlamAbility
extends Ability
## Titan special: heavy 360-degree slam that damages, stuns and launches nearby enemies.

var _shape: WarningShape


func _execute() -> void:
	if owner_hero == null:
		return
	var direction: Vector3 = owner_hero.get_aim_direction()
	owner_hero.face_direction(direction)
	start_cooldown()
	EventBus.instance.ability_used.emit(owner_hero, slot)
	var center: Vector3 = owner_hero.global_position + Vector3(0.0, float(config["height_offset"]), 0.0)
	_deal_area_damage(center, float(config["radius"]), float(config["damage"]), float(config["knockback"]), float(config["knockback_up"]), float(config["stun"]), float(config["hitstop"]), "special")
	if _shape != null and is_instance_valid(_shape):
		_shape.queue_free()
	_shape = WarningShape.new()
	_shape.name = "SlamShockwave"
	_shape.top_level = true
	add_child(_shape)
	_shape.global_position = Vector3(owner_hero.global_position.x, 0.0, owner_hero.global_position.z)
	_shape.show_circle(float(config["radius"]), float(config.get("show_duration", 0.25)), Color.from_string(String(config.get("color", "#FF6B1A")), Color.ORANGE))
