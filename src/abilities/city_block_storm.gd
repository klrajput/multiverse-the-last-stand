class_name CityBlockStormAbility
extends Ability
## Volt ultimate (R, 45 s base + full charge): telegraphs a large ground circle,
## then shocks every target inside it five times over two seconds.

const SHAPE_HITS: int = 32
const MAX_TICKS_PER_FRAME: int = 8

var _warning_left: float = 0.0
var _storm_left: float = 0.0
var _tick_left: float = 0.0
var _center: Vector3 = Vector3.ZERO
var _warning_shape: WarningShape
var _storm_shape: WarningShape


func _effective_radius() -> float:
	return float(config["radius"]) * owner_hero.get_fusion_effect("eternal_tempest", "radius_multiplier", 1.0)


func _effective_duration() -> float:
	return float(config["duration"]) * owner_hero.get_fusion_effect("eternal_tempest", "duration_multiplier", 1.0)


func _effective_damage() -> float:
	return float(config["damage"]) * owner_hero.get_fusion_effect("eternal_tempest", "damage_multiplier", 1.0)


func can_activate() -> bool:
	return owner_hero != null and owner_hero.is_ultimate_charged()


func _reset() -> void:
	_warning_left = 0.0
	_storm_left = 0.0
	_tick_left = 0.0
	if _warning_shape != null:
		_warning_shape.queue_free()
		_warning_shape = null
	if _storm_shape != null:
		_storm_shape.queue_free()
		_storm_shape = null


func is_warning_active() -> bool:
	return _warning_left > 0.0


func is_storm_active() -> bool:
	return _storm_left > 0.0


func _execute() -> void:
	if owner_hero == null:
		return
	owner_hero.spend_ultimate_charge()
	start_cooldown()
	EventBus.instance.ability_used.emit(owner_hero, slot)
	_center = owner_hero.global_position
	_warning_left = float(config["warning_duration"])
	_storm_left = 0.0
	_tick_left = 0.0
	var cast_point := Vector3(_center.x, 0.0, _center.z)
	_warning_shape = _make_shape("StormWarning", cast_point)
	_warning_shape.show_circle(_effective_radius(), _warning_left, Color.from_string(String(config["warning_color"]), Color.YELLOW))
	_storm_shape = _make_shape("StormArea", cast_point)


func _update_state(delta: float) -> void:
	if _warning_left > 0.0:
		_warning_left -= delta
		if _warning_left <= 0.0:
			_warning_left = 0.0
			if _warning_shape != null:
				_warning_shape.queue_free()
				_warning_shape = null
			_storm_left = _effective_duration()
			_tick_left = 0.0
			if _storm_shape != null:
				_storm_shape.show_circle(_effective_radius(), _storm_left, Color.from_string(String(config["storm_color"]), Color.CYAN))
	if _storm_left > 0.0:
		_storm_left = maxf(0.0, _storm_left - delta)
		_tick_left -= delta
		var ticks_this_frame: int = 0
		while _tick_left <= 0.0 and ticks_this_frame < MAX_TICKS_PER_FRAME:
			_tick_left += float(config["tick_interval"])
			_damage_tick()
			ticks_this_frame += 1
		if _storm_left <= 0.0:
			_storm_left = 0.0
			if _storm_shape != null:
				_storm_shape.queue_free()
				_storm_shape = null


func _damage_tick() -> void:
	var space := owner_hero.get_world_3d().direct_space_state
	if space == null:
		return
	var shape := SphereShape3D.new()
	shape.radius = _effective_radius()
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.transform = Transform3D(Basis.IDENTITY, _center + Vector3(0.0, 1.0, 0.0))
	query.collision_mask = CollisionLayers.HURTBOX
	query.exclude = [owner_hero.get_rid()]
	var hits: Array = space.intersect_shape(query, SHAPE_HITS)
	var seen: Array[Node] = []
	for hit: Dictionary in hits:
		var collider: Variant = hit["collider"]
		if not (collider is Node):
			continue
		var target := collider as Node
		if target in seen or not target.has_method("get_health"):
			continue
		if target.has_method("is_dead") and target.is_dead():
			continue
		seen.append(target)
		CombatSystem.apply_damage(target, _effective_damage(), owner_hero, {
			"knockback": float(config["knockback"]),
			"knockback_up": float(config.get("knockback_up", 0.0)),
			"stun": float(config["stun"]),
			"hitstop": float(config["hitstop"]),
			"attack": "ultimate",
		})


func _make_shape(node_name: String, cast_point: Vector3) -> WarningShape:
	var shape := WarningShape.new()
	shape.name = node_name
	shape.top_level = true
	add_child(shape)
	shape.global_position = cast_point
	return shape
