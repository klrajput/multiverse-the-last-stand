class_name DecoyAbility
extends Ability
## Phantom defensive: leaves a decoy that taunts enemies and takes hits for 4 s.


func _execute() -> void:
	if owner_hero == null:
		return
	start_cooldown()
	EventBus.instance.ability_used.emit(owner_hero, slot)
	var parent: Node = owner_hero.get_parent()
	if parent == null:
		return
	var decoy := Decoy.new()
	decoy.name = "PhantomDecoy"
	decoy.setup(
		float(config["decoy_hp"]),
		float(config["lifetime"]),
		float(config["decoy_radius"]),
		float(config["decoy_height"]),
		Color.from_string(String(config["decoy_color"]), Color.MAGENTA),
		float(config["decoy_alpha"])
	)
	parent.add_child(decoy)
	var spawn_position: Vector3 = owner_hero.global_position + owner_hero.get_aim_direction() * float(config.get("spawn_forward", 0.0))
	spawn_position.y = 0.05
	decoy.global_position = spawn_position
	owner_hero.start_invulnerability(float(config.get("invulnerable", 0.35)))
