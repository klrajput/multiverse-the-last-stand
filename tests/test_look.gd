extends "res://tests/suite.gd"
## T08 checks: CC0 rigged hero bodies + animations, toon/outline materials,
## Neo Earth map nodes, screen-crack tinting, fonts and the code-built theme.

func test_t08_assets_exist() -> void:
	for path in [
		"res://assets/fonts/Bungee-Regular.ttf",
		"res://assets/fonts/ChakraPetch-Regular.ttf",
		"res://assets/fonts/ChakraPetch-Bold.ttf",
		"res://assets/shaders/toon.gdshader",
		"res://assets/shaders/outline.gdshader",
		"res://assets/shaders/building.gdshader",
		"res://assets/shaders/sky.gdshader",
		"res://assets/characters/quaternius/AnimationLibrary.glb",
	]:
		check(ResourceLoader.exists(path), "asset exists: " + path)
	for path in [
		"res://assets/characters/quaternius/LICENSE-ANIMATIONS.txt",
		"res://assets/characters/quaternius/LICENSE-CHARACTERS.txt",
		"res://assets/fonts/OFL.txt",
		"ASSETS.md",
	]:
		check(FileAccess.file_exists(path), "text asset exists: " + path)


func test_toon_and_outline_materials() -> void:
	var toon := ToonFactory.toon_material(Color("#FFE500"), Color("#FFE500"), 1.2)
	check(toon != null and toon.shader != null, "toon material uses a shader")
	check_eq(toon.shader.resource_path, "res://assets/shaders/toon.gdshader", "toon shader path")
	check(toon.get_shader_parameter("emission_energy") == 1.2, "toon material carries emission")
	var outline := ToonFactory.outline_material(0.03)
	check(outline != null and outline.shader.resource_path == "res://assets/shaders/outline.gdshader", "outline shader path")
	check_eq(outline.get_shader_parameter("outline_width"), 0.03, "outline width parameter")
	var cached: ShaderMaterial = ToonFactory.toon_material(Color("#FFE500"), Color("#FFE500"), 1.2)
	check(cached == toon, "shared toon materials are cached")


func test_hero_visual_rig_animation_and_costumes() -> void:
	var floor_body := StaticBody3D.new()
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(40.0, 1.0, 40.0)
	collision.shape = shape
	floor_body.add_child(collision)
	floor_body.position = Vector3(0.0, -0.5, 0.0)
	_tree().root.add_child(floor_body)
	for hero_id in ["volt", "titan", "phantom"]:
		var hero := Hero.new()
		hero.hero_id = hero_id
		_tree().root.add_child(hero)
		hero.position = Vector3(0.0, 0.1, 3.0)
		for _i in 8:
			await _tree().physics_frame
		var visual := hero.get_node_or_null("Visual/HeroVisual") as HeroVisual
		check(visual != null, hero_id + " has a HeroVisual")
		if visual != null:
			var skeleton := visual.find_children("*", "Skeleton3D", true, false)
			check(not skeleton.is_empty(), hero_id + " has a rigged Skeleton3D body")
			var players := visual.find_children("*", "AnimationPlayer", true, false)
			check(not players.is_empty(), hero_id + " has an AnimationPlayer")
			if not players.is_empty():
				var player := players[0] as AnimationPlayer
				check(player.has_animation("Idle") and player.has_animation("Sprint"), hero_id + " has Idle/Sprint clips")
				check_eq(player.current_animation, "Idle", hero_id + " starts in Idle")
			var attachments := visual.find_children("*", "BoneAttachment3D", true, false)
			check(attachments.size() >= 2, hero_id + " attaches costume parts with BoneAttachment3D")
			var mannequin := skeleton[0].get_node_or_null("Mannequin") as MeshInstance3D if not skeleton.is_empty() else null
			check(mannequin != null, hero_id + " uses the CC0 mannequin body")
			if mannequin != null:
				var surface_material: Material = mannequin.get_surface_override_material(0)
				check(surface_material is ShaderMaterial, hero_id + " body uses the shared toon shader")
			var meshes := visual.find_children("*", "MeshInstance3D", true, false)
			var outlined: int = 0
			for mesh in meshes:
				if mesh.get_node_or_null("Outline") != null:
					outlined += 1
			check(outlined >= 3, hero_id + " costume parts have inverted-hull outlines")
		hero.queue_free()
		await _tree().process_frame
	floor_body.queue_free()
	await _tree().process_frame


func test_hero_animations_switch_on_movement() -> void:
	var floor_body := StaticBody3D.new()
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(40.0, 1.0, 40.0)
	collision.shape = shape
	floor_body.add_child(collision)
	floor_body.position = Vector3(0.0, -0.5, 0.0)
	_tree().root.add_child(floor_body)
	var hero := Hero.new()
	hero.hero_id = "volt"
	_tree().root.add_child(hero)
	hero.position = Vector3(0.0, 0.1, 6.0)
	for _i in 10:
		await _tree().physics_frame
	var visual := hero.get_node("Visual/HeroVisual") as HeroVisual
	var player := visual.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
	var run := InputCommand.new()
	run.move = Vector2(0.0, 1.0)
	for _i in 28:
		hero.apply_command(run)
		await _tree().physics_frame
	for _i in 5:
		await _tree().process_frame
	check(player.current_animation == "Sprint" or player.current_animation == "Jog_Fwd", "moving switches to a locomotion clip")
	hero.queue_free()
	floor_body.queue_free()
	await _tree().process_frame


func test_neo_earth_map_in_main() -> void:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	_tree().root.add_child(main)
	await _tree().process_frame
	check(main.get_node_or_null("Environment") != null, "world environment exists")
	check(main.get_node_or_null("Arena/City") != null, "Neo Earth city exists")
	var city := main.get_node_or_null("Arena/City")
	if city != null:
		var signs := 0
		var buildings := 0
		var neon := 0
		for child in city.get_children():
			if child is Label3D:
				signs += 1
				check((child as Label3D).text.length() > 2, "sign has text")
			elif child is MeshInstance3D:
				if String(child.name).begins_with("Sign"):
					continue
				if (child as MeshInstance3D).material_override is ShaderMaterial:
					buildings += 1
				elif (child as MeshInstance3D).material_override is StandardMaterial3D:
					neon += 1
		check(buildings >= 15, "skyline has many lit buildings")
		check(signs >= 3, "neon signs exist")
		check(neon >= 5, "neon strips exist")
	check(main.get_node_or_null("Arena/Emblem") != null, "arena center emblem exists")
	main.queue_free()
	await _tree().process_frame


func test_ui_theme_fonts() -> void:
	var theme: Theme = UiTheme.get_theme()
	check(theme != null, "UI theme built in code")
	check(theme.default_font == UiTheme.body_font(), "body font is the theme default")
	check(UiTheme.title_font() != null and UiTheme.title_font() != UiTheme.body_font(), "separate title font loaded")
	var hud := Hud.new()
	_tree().root.add_child(hud)
	await _tree().process_frame
	var player_label := hud.get_node_or_null("Root/PlayerLabel") as Label
	check(player_label != null and player_label.get_theme_font("font") != null, "HUD label resolves the theme font")
	hud.queue_free()
	await _tree().process_frame


func test_screen_crack_tint_and_shards() -> void:
	var crack := ScreenCrack.new()
	_tree().root.add_child(crack)
	await _tree().process_frame
	check(not crack.is_active(), "crack starts hidden")
	crack.trigger(Color("#FF6B1A"))
	check(crack.is_active(), "crack triggers with a hero tint")
	check_eq(crack.get("_primary"), Color("#FF6B1A"), "crack uses the hero colour")
	check(crack.get("_shards").size() > 0, "crack generates dimension shards")
	var deadline: int = Time.get_ticks_msec() + 2000
	while crack.is_active() and Time.get_ticks_msec() < deadline:
		await _tree().process_frame
	check(not crack.is_active(), "crack fades out")
	crack.queue_free()
	await _tree().process_frame
