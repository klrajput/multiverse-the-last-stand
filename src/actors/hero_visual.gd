class_name HeroVisual
extends Node3D
## T08 rigged hero visuals: Quaternius CC0 mannequin body + Universal Animation
## Library clips, shared toon + outline materials and art-direction costume parts
## attached with BoneAttachment3D.

const BODY_SCENE_PATH: String = "res://assets/characters/quaternius/AnimationLibrary.glb"
const DARK: Color = Color(0.086, 0.051, 0.165, 1.0)
const PAPER: Color = Color(0.968627, 0.956863, 1.0, 1.0)
const FRACTURE: Color = Color(0.0980392, 0.941176, 0.847059, 1.0)
const JOINT_COLOR: Color = Color(0.12, 0.07, 0.26, 1.0)
const OUTLINE_COLOR: Color = Color(0.055, 0.035, 0.13, 1.0)

var hero_id: String = "volt"

var _hero: Hero
var _body_root: Node3D
var _skeleton: Skeleton3D
var _player: AnimationPlayer
var _mannequin: MeshInstance3D
var _pixel_root: Node3D
var _charge_materials: Array[ShaderMaterial] = []
var _current_anim: String = ""
var _override_left: float = 0.0


func configure(hero: Hero, selected_hero_id: String) -> void:
	_hero = hero
	hero_id = selected_hero_id


func _ready() -> void:
	_build_body()
	if _skeleton != null:
		_build_costume()
	EventBus.instance.ability_used.connect(_on_ability_used)
	EventBus.instance.hero_action.connect(_on_hero_action)
	EventBus.instance.combatant_died.connect(_on_combatant_died)
	_play_state("Idle", 0.0)


func _rig_scale() -> Vector3:
	match hero_id:
		"titan":
			return Vector3(1.12, 1.03, 1.08)
		"phantom":
			return Vector3(0.84, 0.98, 0.84)
		_:
			return Vector3(0.98, 1.03, 0.98)


func _build_body() -> void:
	var packed: PackedScene = load(BODY_SCENE_PATH) as PackedScene
	if packed == null:
		push_error("hero_visual: missing " + BODY_SCENE_PATH)
		return
	_body_root = packed.instantiate() as Node3D
	_body_root.name = "Body"
	add_child(_body_root)
	_body_root.rotation.y = PI
	_body_root.scale = _rig_scale()
	_skeleton = _body_root.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	_player = _body_root.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
	_mannequin = _skeleton.get_node_or_null("Mannequin") as MeshInstance3D
	if _mannequin == null:
		return
	var hero_color: Color = _hero.get_color() if _hero != null else Color.YELLOW
	_mannequin.set_surface_override_material(0, ToonFactory.toon_material(hero_color, hero_color, 0.14, 1.0, Color.WHITE))
	_mannequin.set_surface_override_material(1, ToonFactory.toon_material(JOINT_COLOR, hero_color, 0.3, 0.8, Color.WHITE))
	_mannequin.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	var outline := MeshInstance3D.new()
	outline.name = "BodyOutline"
	outline.mesh = _mannequin.mesh
	outline.skin = _mannequin.skin
	outline.skeleton = _mannequin.skeleton
	outline.material_override = ToonFactory.outline_material(0.022, OUTLINE_COLOR)
	outline.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mannequin.get_parent().add_child(outline)


func _build_costume() -> void:
	match hero_id:
		"titan":
			_build_titan_costume()
		"phantom":
			_build_phantom_costume()
		_:
			_build_volt_costume()


func _build_volt_costume() -> void:
	var yellow: Color = Color("#FFE500")
	var head := _attach("DEF-head", "HeadAttach")
	_box(head, Vector3(0.09, 0.3, 0.09), Vector3(0.0, 0.24, 0.0), yellow, yellow, 1.3, 0.022, Vector3(0.0, 0.0, deg_to_rad(0.32)))
	_box(head, Vector3(0.09, 0.28, 0.09), Vector3(0.11, 0.45, 0.0), yellow, yellow, 1.5, 0.022, Vector3(0.0, 0.0, deg_to_rad(-0.45)))
	_box(head, Vector3(0.08, 0.26, 0.08), Vector3(-0.02, 0.64, 0.0), yellow, yellow, 1.8, 0.022, Vector3(0.0, 0.0, deg_to_rad(0.4)))
	_box(head, Vector3(0.07, 0.22, 0.07), Vector3(0.06, 0.81, 0.0), yellow, yellow, 2.2, 0.022, Vector3(0.0, 0.0, deg_to_rad(-0.35)))
	_sphere(head, 0.085, Vector3(0.1, 0.94, 0.0), yellow, yellow, 2.6, 0.022)
	_box(head, Vector3(0.3, 0.1, 0.08), Vector3(0.0, 0.06, 0.155), DARK, Color.BLACK, 0.0, 0.02)
	_box(head, Vector3(0.24, 0.045, 0.03), Vector3(0.0, 0.06, 0.205), FRACTURE, FRACTURE, 1.8, 0.012)

	var chest := _attach("DEF-spine.003", "ChestAttach")
	_box(chest, Vector3(0.62, 0.44, 0.3), Vector3(0.0, 0.0, 0.02), DARK, yellow, 0.05, 0.022)
	_box(chest, Vector3(0.32, 0.08, 0.04), Vector3(0.0, 0.08, 0.19), yellow, yellow, 1.6, 0.014)
	_box(chest, Vector3(0.18, 0.12, 0.24), Vector3(0.28, 0.14, 0.0), yellow, yellow, 0.35, 0.02)
	_box(chest, Vector3(0.18, 0.12, 0.24), Vector3(-0.28, 0.14, 0.0), yellow, yellow, 0.35, 0.02)
	_box(chest, Vector3(0.54, 0.36, 0.2), Vector3(0.0, -0.02, -0.27), DARK, yellow, 0.08, 0.024)
	_box(chest, Vector3(0.3, 0.05, 0.06), Vector3(0.0, 0.19, -0.27), yellow, yellow, 1.0, 0.014)
	var speaker_l := _cylinder(chest, 0.105, 0.105, 0.06, Vector3(-0.15, -0.02, -0.385), yellow, yellow, 1.6, 0.016, Vector3(90.0, 0.0, 0.0))
	var speaker_r := _cylinder(chest, 0.105, 0.105, 0.06, Vector3(0.15, -0.02, -0.385), yellow, yellow, 1.6, 0.016, Vector3(90.0, 0.0, 0.0))
	var center_light := _box(chest, Vector3(0.08, 0.14, 0.05), Vector3(0.0, -0.03, -0.385), FRACTURE, FRACTURE, 1.6, 0.014)
	_charge_materials.append(_make_unique(speaker_l))
	_charge_materials.append(_make_unique(speaker_r))
	_charge_materials.append(_make_unique(center_light))


func _build_titan_costume() -> void:
	var orange: Color = Color("#FF6B1A")
	var head := _attach("DEF-head", "HeadAttach")
	_cylinder(head, 0.06, 0.18, 0.34, Vector3(0.0, 0.25, 0.0), orange, orange, 0.5, 0.022)
	_cylinder(head, 0.135, 0.15, 0.05, Vector3(0.0, 0.19, 0.0), PAPER, PAPER, 0.4, 0.014)
	_cylinder(head, 0.21, 0.21, 0.035, Vector3(0.0, 0.075, 0.0), DARK, Color.BLACK, 0.0, 0.02)

	var chest := _attach("DEF-spine.003", "ChestAttach")
	_box(chest, Vector3(0.68, 0.5, 0.38), Vector3(0.0, 0.0, 0.02), DARK, orange, 0.06, 0.026)
	_box(chest, Vector3(0.42, 0.2, 0.05), Vector3(0.0, 0.1, 0.23), orange, orange, 0.45, 0.018)
	_box(chest, Vector3(0.58, 0.1, 0.36), Vector3(0.0, -0.28, 0.02), DARK, orange, 0.06, 0.024)
	for side in [-1.0, 1.0]:
		_box(chest, Vector3(0.46, 0.34, 0.48), Vector3(0.45 * side, 0.16, 0.0), orange, orange, 0.18, 0.028)
		_box(chest, Vector3(0.4, 0.09, 0.42), Vector3(0.45 * side, 0.36, 0.0), DARK, orange, 0.08, 0.024)
		_box(chest, Vector3(0.12, 0.06, 0.12), Vector3(0.45 * side, 0.43, 0.0), orange, orange, 1.2, 0.016)

	var hand := _attach("DEF-hand.R", "HandAttachR")
	_sphere(hand, 0.28, Vector3(-0.36, 0.0, 0.0), DARK, orange, 0.25, 0.028)
	_torus(hand, 0.2, 0.33, Vector3(-0.36, 0.0, 0.0), orange, orange, 0.7, 0.02)
	for i in 3:
		_box(hand, Vector3(0.085, 0.085, 0.085), Vector3(-0.08 - float(i) * 0.09, 0.0, 0.0), Color("#5A4A8A"), Color.BLACK, 0.0, 0.018)
	var hand_l := _attach("DEF-hand.L", "HandAttachL")
	_sphere(hand_l, 0.17, Vector3(0.0, 0.0, 0.0), orange, orange, 0.2, 0.024)


func _build_phantom_costume() -> void:
	var pink: Color = Color("#FF2E88")
	var purple: Color = Color("#6B2BFF")
	var head := _attach("DEF-head", "HeadAttach")
	_sphere(head, 0.17, Vector3(0.0, 0.06, 0.145), PAPER, PAPER, 0.12, 0.02, Vector3(1.0, 1.15, 0.42))
	_box(head, Vector3(0.02, 0.2, 0.02), Vector3(0.03, 0.07, 0.215), DARK, Color.BLACK, 0.0, 0.01, Vector3(0.0, 0.0, deg_to_rad(0.35)))
	_box(head, Vector3(0.14, 0.018, 0.02), Vector3(-0.04, 0.02, 0.215), DARK, Color.BLACK, 0.0, 0.01, Vector3(0.0, 0.0, deg_to_rad(-0.3)))
	_box(head, Vector3(0.1, 0.016, 0.02), Vector3(0.05, -0.06, 0.21), DARK, Color.BLACK, 0.0, 0.01, Vector3(0.0, 0.0, deg_to_rad(0.8)))
	_box(head, Vector3(0.075, 0.03, 0.02), Vector3(-0.075, 0.1, 0.22), DARK, pink, 1.2, 0.01)
	_box(head, Vector3(0.075, 0.03, 0.02), Vector3(0.075, 0.1, 0.22), DARK, pink, 1.2, 0.01)

	var chest := _attach("DEF-spine.003", "ChestAttach")
	_box(chest, Vector3(0.5, 0.4, 0.26), Vector3(0.0, 0.0, 0.0), Color("#2A1240"), pink, 0.08, 0.022)
	_box(chest, Vector3(0.14, 0.6, 0.06), Vector3(0.0, -0.12, -0.16), pink, pink, 0.3, 0.018)
	_box(chest, Vector3(0.22, 0.16, 0.36), Vector3(0.05, 0.16, -0.22), pink, pink, 0.4, 0.024)
	_box(chest, Vector3(0.19, 0.13, 0.36), Vector3(0.2, 0.08, -0.46), pink, pink, 0.35, 0.022, Vector3(deg_to_rad(-10.0), deg_to_rad(26.0), 0.0))
	_box(chest, Vector3(0.16, 0.11, 0.34), Vector3(0.36, 0.0, -0.68), purple, purple, 0.45, 0.022, Vector3(deg_to_rad(-14.0), deg_to_rad(36.0), 0.0))
	_box(chest, Vector3(0.11, 0.08, 0.26), Vector3(0.5, -0.09, -0.86), pink, pink, 0.55, 0.018, Vector3(deg_to_rad(-18.0), deg_to_rad(42.0), 0.0))
	# Second short tail for a fuller trailing silhouette.
	_box(chest, Vector3(0.13, 0.1, 0.28), Vector3(-0.16, 0.08, -0.42), pink, pink, 0.3, 0.02, Vector3(deg_to_rad(-12.0), deg_to_rad(-22.0), 0.0))
	_box(chest, Vector3(0.09, 0.07, 0.22), Vector3(-0.28, -0.02, -0.62), purple, purple, 0.4, 0.016, Vector3(deg_to_rad(-16.0), deg_to_rad(-30.0), 0.0))

	_pixel_root = Node3D.new()
	_pixel_root.name = "PixelHalf"
	_pixel_root.position = Vector3(0.28, 0.05, 0.0)
	chest.add_child(_pixel_root)
	var pixel_offsets: Array[Vector3] = [
		Vector3(0.0, 0.25, 0.05), Vector3(0.16, 0.35, -0.04), Vector3(0.06, 0.05, 0.12),
		Vector3(0.26, 0.12, 0.02), Vector3(0.12, -0.14, 0.1), Vector3(0.3, -0.08, -0.06),
		Vector3(0.02, -0.3, 0.04), Vector3(0.2, -0.34, -0.02), Vector3(0.34, -0.3, 0.08),
		Vector3(0.42, 0.02, 0.0), Vector3(0.38, 0.24, -0.08), Vector3(0.16, 0.22, 0.16),
		Vector3(0.46, -0.18, 0.02),
	]
	for i in pixel_offsets.size():
		var pixel_size: float = 0.07 + 0.025 * float((i * 7) % 3)
		var pixel_color: Color = pink if i % 3 != 1 else purple
		_box(_pixel_root, Vector3(pixel_size, pixel_size, pixel_size), pixel_offsets[i], pixel_color, pixel_color, 1.5, 0.012, Vector3(deg_to_rad(float(i * 13 % 40)), deg_to_rad(float(i * 17 % 50)), 0.0))


func _process(delta: float) -> void:
	if _player == null or _hero == null:
		return
	if _hero.is_dead():
		if _current_anim != "Death01":
			_play_one_shot("Death01", 2.5)
		return
	if _current_anim == "Death01":
		_current_anim = ""
		_override_left = 0.0
	if _override_left > 0.0:
		_override_left -= delta
		if _override_left > 0.0:
			return
		_current_anim = ""
	var speed: float = Vector2(_hero.velocity.x, _hero.velocity.z).length()
	var move_speed: float = maxf(float(_hero.get_stats().get("move_speed", 8.0)), 0.1)
	var wanted: String = "Idle"
	if not _hero.replica_mode and not _hero.is_on_floor():
		wanted = "Jump"
	elif speed > move_speed * 0.72:
		wanted = "Sprint"
	elif speed > 0.4:
		wanted = "Jog_Fwd"
	_play_state(wanted, 0.16)
	if not _charge_materials.is_empty():
		var ratio: float = _hero.get_ultimate_charge_ratio()
		var pulse: float = 0.9 + 0.35 * sin(Time.get_ticks_msec() * 0.008) + ratio * 2.0
		for material in _charge_materials:
			material.set_shader_parameter("emission_energy", pulse)
	if _pixel_root != null:
		var t: float = Time.get_ticks_msec() * 0.001
		_pixel_root.rotation.y = sin(t * 2.1) * 0.18
		_pixel_root.position.y = 0.05 + sin(t * 3.3) * 0.035


func _play_state(anim_name: String, blend: float) -> void:
	if _player == null or not _player.has_animation(anim_name):
		return
	if _current_anim == anim_name:
		return
	_player.play(anim_name, blend)
	_current_anim = anim_name


func _play_one_shot(anim_name: String, duration: float) -> void:
	if _player == null or not _player.has_animation(anim_name):
		return
	_player.play(anim_name, 0.06, 1.0, false)
	_current_anim = anim_name
	_override_left = maxf(duration, 0.15)


func _on_ability_used(hero: Node, slot: String) -> void:
	if hero != _hero or _hero == null or _player == null:
		return
	var ability: Ability = _hero.get_ability(slot)
	if ability == null:
		return
	var anim_name: String = String(ability.config.get("anim", ""))
	if anim_name == "" or not _player.has_animation(anim_name):
		return
	_play_one_shot(anim_name, minf(_player.get_animation(anim_name).length, 0.7))


func _on_hero_action(hero: Node, action: String) -> void:
	if hero != _hero:
		return
	if action == "jump":
		_play_one_shot("Jump", 0.35)
	elif action == "dodge":
		_play_one_shot("Roll", 0.4)


func _on_combatant_died(actor: Node) -> void:
	if actor == _hero:
		_play_one_shot("Death01", 2.5)


func _attach(bone_name: String, node_name: String) -> BoneAttachment3D:
	var attachment := BoneAttachment3D.new()
	attachment.name = node_name
	attachment.bone_name = bone_name
	_skeleton.add_child(attachment)
	return attachment


func _make_unique(instance: MeshInstance3D) -> ShaderMaterial:
	var material: ShaderMaterial = (instance.material_override as ShaderMaterial).duplicate() as ShaderMaterial
	instance.material_override = material
	return material


func _box(parent: Node3D, size: Vector3, position: Vector3, color: Color, emission_color: Color = Color.BLACK, emission_energy: float = 0.0, outline_width: float = 0.02, rotation: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var instance: MeshInstance3D = ToonFactory.add_mesh(parent, mesh, color, emission_color, emission_energy, outline_width, position, rotation)
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return instance


func _sphere(parent: Node3D, radius: float, position: Vector3, color: Color, emission_color: Color = Color.BLACK, emission_energy: float = 0.0, outline_width: float = 0.02, scale: Vector3 = Vector3.ONE, rotation: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 16
	mesh.rings = 8
	var instance: MeshInstance3D = ToonFactory.add_mesh(parent, mesh, color, emission_color, emission_energy, outline_width, position, rotation)
	instance.scale = scale
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return instance


func _cylinder(parent: Node3D, top_radius: float, bottom_radius: float, height: float, position: Vector3, color: Color, emission_color: Color = Color.BLACK, emission_energy: float = 0.0, outline_width: float = 0.02, rotation: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = top_radius
	mesh.bottom_radius = bottom_radius
	mesh.height = height
	mesh.radial_segments = 14
	mesh.rings = 1
	var instance: MeshInstance3D = ToonFactory.add_mesh(parent, mesh, color, emission_color, emission_energy, outline_width, position, rotation)
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return instance


func _torus(parent: Node3D, inner_radius: float, outer_radius: float, position: Vector3, color: Color, emission_color: Color = Color.BLACK, emission_energy: float = 0.0, outline_width: float = 0.02, rotation: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mesh := TorusMesh.new()
	mesh.inner_radius = inner_radius
	mesh.outer_radius = outer_radius
	mesh.rings = 20
	mesh.ring_segments = 8
	return ToonFactory.add_mesh(parent, mesh, color, emission_color, emission_energy, outline_width, position, rotation)
