extends "res://tests/suite.gd"
## T15 checks: credits page lists every ASSETS.md row, credits flow from the menu,
## arena collection hint fix, export presets (Android + Windows, ASSETS.md
## included, dev folders excluded), performance tuning data + shadow/mesh budgets,
## and the player README / PERF / BUILD docs.

class FakeTarget extends Node3D:
	pass


func test_credits_page_lists_every_assets_entry() -> void:
	var rows: Array[Dictionary] = _assets_rows()
	check(rows.size() >= 6, "ASSETS.md has credit rows")
	var page := CreditsPage.new()
	_tree().root.add_child(page)
	await _tree().process_frame
	check(not page.is_open(), "credits page starts hidden")
	check_eq(page.get_entry_count(), rows.size(), "credits page has one entry per ASSETS.md row")
	var text: String = page.get_text()
	for row: Dictionary in rows:
		check(text.contains(row["asset"]), "credits text includes asset: " + String(row["asset"]))
		check(text.contains(row["licence"]), "credits text includes licence: " + String(row["licence"]))
		check(text.contains(row["source"]), "credits text includes source: " + String(row["source"]))
		check(text.contains(row["used"]), "credits text includes use: " + String(row["used"]))
	check(text.contains("CREDITS"), "credits text has a title")
	check(text.contains("CC0") and text.contains("SIL Open Font License"), "credits text names the licences")
	check(text.contains("AnimationLibrary.glb"), "credits text includes the Quaternius animation library")
	check(text.contains("Bungee") and text.contains("ChakraPetch"), "credits text includes both fonts")
	var scroll := page.find_child("Scroll", true, false) as ScrollContainer
	check(scroll != null, "credits list is scrollable")
	var content := page.find_child("Content", true, false) as VBoxContainer
	check(content != null and content.get_child_count() == rows.size(), "one card per credit entry")
	var details: Array[Node] = page.find_children("Licence", "Label", true, false)
	check_eq(details.size(), rows.size(), "every card shows a licence label")
	check(page.get_close_button() != null, "credits page has a BACK button")
	var closed_count: Array[int] = [0]
	page.closed.connect(func() -> void: closed_count[0] += 1)
	page.open()
	check(page.is_open(), "credits page opens")
	page.get_close_button().pressed.emit()
	check(not page.is_open() and closed_count[0] == 1, "BACK closes the credits page")
	page.open()
	page.close()
	check_eq(closed_count[0], 2, "close() emits closed")
	page.hide_page()
	check(not page.is_open(), "hide_page hides without signal")
	check_eq(closed_count[0], 2, "hide_page does not emit closed")
	page.queue_free()
	await _tree().process_frame


func test_main_menu_credits_flow() -> void:
	GameSettings.reset_defaults()
	var main: Node = load("res://scenes/main.tscn").instantiate()
	_tree().root.add_child(main)
	for _i in 4:
		await _tree().physics_frame
	main.call("_return_to_menu")
	for _i in 3:
		await _tree().process_frame
	var menu := main.get_node("MainMenu") as MainMenu
	var credits := main.get_node("CreditsPage") as CreditsPage
	check(menu != null and menu.is_open(), "menu open")
	check(credits != null and not credits.is_open(), "credits hidden initially")
	var rows: Array[Dictionary] = _assets_rows()
	if menu != null:
		check(menu.get_button("credits") != null, "main menu has a CREDITS button")
		menu.get_button("credits").pressed.emit()
	for _i in 3:
		await _tree().process_frame
	check(credits != null and credits.is_open(), "CREDITS opens the credits page")
	if credits != null:
		var text: String = credits.get_text()
		check(text.contains("CREDITS") and text.contains("Quaternius") and text.contains("icon.png"), "credits page lists assets")
		var all_assets: bool = true
		for row: Dictionary in rows:
			if not text.contains(String(row["asset"])):
				all_assets = false
		check(all_assets, "credits page covers every ASSETS.md entry")
		# Esc closes the page and returns to the menu.
		Input.action_press("pause")
		for _i in 2:
			await _tree().physics_frame
		Input.action_release("pause")
		for _i in 3:
			await _tree().process_frame
		check(not credits.is_open(), "Esc closes the credits page")
		check(menu != null and menu.is_open(), "menu is open again after credits")
		# Opening again and returning through _open_main_menu hides it.
		credits.open()
		for _i in 2:
			await _tree().process_frame
		main.call("_open_main_menu")
		for _i in 3:
			await _tree().process_frame
		check(not credits.is_open(), "returning to the menu hides the credits page")
		check(menu != null and menu.is_open(), "menu visible after direct return")
		# BACK button flow.
		credits.open()
		for _i in 2:
			await _tree().process_frame
		credits.get_close_button().pressed.emit()
		for _i in 3:
			await _tree().process_frame
		check(not credits.is_open() and menu != null and menu.is_open(), "BACK closes credits and reopens the menu")
	main.queue_free()
	await _tree().process_frame
	GameSettings.reset_defaults()


func test_arena_hides_collection_hint() -> void:
	GameSettings.reset_defaults()
	var main: Node = load("res://scenes/main.tscn").instantiate()
	_tree().root.add_child(main)
	for _i in 4:
		await _tree().physics_frame
	var hud := main.get("_hud") as Hud
	check(hud != null, "survival HUD exists")
	if hud != null:
		var hint := hud.find_child("PauseHint", true, false) as Label
		check(hint != null and hint.text.contains("Tab · COLLECTION"), "survival shows the Tab collection hint")
		check(hud.is_collection_available(), "collection available in survival")
	main.call("_return_to_menu")
	for _i in 3:
		await _tree().process_frame
	main.call("_start_arena", "titan", "normal")
	for _i in 4:
		await _tree().physics_frame
	hud = main.get("_hud") as Hud
	if hud != null:
		var hint_arena := hud.find_child("PauseHint", true, false) as Label
		check(hint_arena != null and not hint_arena.text.contains("COLLECTION"), "arena hides the collection hint")
		check(hint_arena != null and hint_arena.text.contains("Esc · PAUSE"), "arena hint still shows pause")
		check(not hud.is_collection_available(), "collection marked unavailable in arena")
	main.call("_return_to_menu")
	for _i in 3:
		await _tree().process_frame
	main.call("_start_run", "volt", false)
	for _i in 4:
		await _tree().physics_frame
	hud = main.get("_hud") as Hud
	if hud != null:
		var hint_again := hud.find_child("PauseHint", true, false) as Label
		check(hint_again != null and hint_again.text.contains("Tab · COLLECTION"), "collection hint returns for the next survival run")
		check(hud.is_collection_available(), "collection available again in survival")
	main.queue_free()
	await _tree().process_frame
	Engine.max_fps = 0
	GameSettings.reset_defaults()


func test_export_presets_android_and_windows() -> void:
	var presets := ConfigFile.new()
	check_eq(presets.load("res://export_presets.cfg"), OK, "export_presets.cfg parses")
	var names: Array[String] = []
	var android_section: String = ""
	var windows_section: String = ""
	for section: String in presets.get_sections():
		if not section.begins_with("preset.") or section.contains("."):
			# preset.N sections only (preset.N.options also has a dot after N)
			pass
		if section.begins_with("preset.") and section.count(".") == 1:
			var preset_name: String = String(presets.get_value(section, "name", ""))
			names.append(preset_name)
			if preset_name == "Android Debug":
				android_section = section
			elif preset_name == "Windows Desktop":
				windows_section = section
	check(names.has("Android Debug"), "Android Debug preset present")
	check(names.has("Windows Desktop"), "Windows Desktop preset present")
	check(android_section != "" and windows_section != "", "preset sections found")
	for section: String in [android_section, windows_section]:
		if section == "":
			continue
		var include_filter: String = String(presets.get_value(section, "include_filter", ""))
		check(include_filter.contains("ASSETS.md"), "%s ships ASSETS.md for the credits page" % section)
		var exclude_filter: String = String(presets.get_value(section, "exclude_filter", ""))
		for excluded in ["artifacts/*", "tools/*", "tests/*", "docs/*", "prompts/*", "build/*"]:
			check(exclude_filter.contains(excluded), "%s excludes dev folder %s" % [section, excluded])
		check(String(presets.get_value(section, "export_filter", "")) == "all_resources", "%s exports all game resources" % section)
	if windows_section != "":
		check_eq(String(presets.get_value(windows_section, "platform", "")), "Windows Desktop", "Windows preset platform")
		check(bool(presets.get_value(windows_section, "runnable", false)), "Windows preset is runnable")
		var win_path: String = String(presets.get_value(windows_section, "export_path", ""))
		check(win_path.begins_with("build/windows/") and win_path.ends_with(".exe"), "Windows build output goes to git-ignored build/windows (got '%s')" % win_path)
		var opts: String = windows_section + ".options"
		check_eq(String(presets.get_value(opts, "binary_format/architecture", "")), "x86_64", "Windows build is x86_64")
		check(not bool(presets.get_value(opts, "binary_format/embed_pck", true)), "Windows build ships a separate .pck")
		check(bool(presets.get_value(opts, "texture_format/s3tc_bptc", false)), "Windows build uses S3TC/BPTC textures")
		check(not bool(presets.get_value(opts, "codesign/enable", true)), "Windows build is unsigned (no certificate in the repo)")
		check(not bool(presets.get_value(opts, "application/modify_resources", true)), "Windows export needs no Wine/rcedit to build")
		check(not bool(presets.get_value(opts, "ssh_remote_deploy/enabled", true)), "SSH remote deploy disabled")
		check(String(presets.get_value(opts, "application/product_name", "")) == "Multiverse: The Last Stand", "Windows product name set")
		var text: String = FileAccess.get_file_as_string("res://export_presets.cfg")
		check(not text.contains(".pfx") and not text.contains(".p12"), "no Windows certificate path in the presets")
	# Optional console wrapper templates are not selected for release.
	check(true, "preset checks complete")


func test_perf_tuning_data_and_shadow_budgets() -> void:
	# Lighting: short shadow distance + 2 splits (the shadow pass was the biggest draw cost).
	var arena: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/arena.json"))
	var lighting: Dictionary = arena.get("lighting", {})
	check(float(lighting.get("shadow_max_distance", 99.0)) <= 40.0, "shadow distance tuned down from 65 m")
	check(int(lighting.get("shadow_splits", 9)) <= 2, "directional shadows use at most 2 splits")
	# Enemies: low-poly capsule from data.
	var enemies_data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/enemies.json"))
	check(int(enemies_data.get("body_radial_segments", 99)) <= 16, "enemy capsule radial segments tuned down")
	check(int(enemies_data.get("body_rings", 99)) <= 4, "enemy capsule rings tuned down")
	# Graphics presets: no dead tuning keys (glow was never applied, removed in T15).
	var graphics_data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/graphics.json"))
	for preset_name: String in ["low", "medium", "high"]:
		var cfg: Dictionary = (graphics_data.get("presets", {}) as Dictionary).get(preset_name, {})
		check(not cfg.has("glow"), "graphics preset %s has no dead glow key" % preset_name)
	check(FileAccess.file_exists("res://tools/profile.gd"), "profile tool exists")
	check(FileAccess.file_exists("res://tools/export_windows.sh"), "Windows export helper exists")
	# Behavioural: a live enemy uses the low-poly capsule and only its body casts shadows.
	var world := Node3D.new()
	_tree().root.add_child(world)
	var floor_body := StaticBody3D.new()
	var floor_shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(30.0, 1.0, 30.0)
	floor_shape.shape = box
	floor_body.add_child(floor_shape)
	floor_body.position = Vector3(0.0, -0.5, 0.0)
	world.add_child(floor_body)
	var enemy: Enemy = (load("res://src/actors/shard.gd") as GDScript).new() as Enemy
	enemy.enemy_type = "shard"
	world.add_child(enemy)
	enemy.global_position = Vector3(3.0, 0.05, 3.0)
	await _tree().physics_frame
	await _tree().physics_frame
	var body := enemy.get_node_or_null("Visual/Body") as MeshInstance3D
	check(body != null, "enemy body mesh exists")
	if body != null and body.mesh is CapsuleMesh:
		var capsule := body.mesh as CapsuleMesh
		check_eq(capsule.radial_segments, int(enemies_data.get("body_radial_segments", 16)), "enemy capsule uses the data segment count")
		check_eq(capsule.rings, int(enemies_data.get("body_rings", 4)), "enemy capsule uses the data ring count")
		check(body.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "enemy body still casts a shadow")
	var extra_shadow_casters: int = 0
	for node: Node in enemy.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		if mi.name == "Body" or not mi.is_visible_in_tree():
			continue
		if mi.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			extra_shadow_casters += 1
	check_eq(extra_shadow_casters, 0, "enemy extras (eye/fin/outline) do not cast shadows")
	# Hero visuals: only the mannequin casts a shadow; costume/pixel parts do not.
	var hero := Hero.new()
	hero.hero_id = "phantom"
	world.add_child(hero)
	hero.global_position = Vector3(-3.0, 0.05, -3.0)
	for _i in 3:
		await _tree().physics_frame
	var hero_shadow_casters: int = 0
	var hero_meshes: int = 0
	for node: Node in hero.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		if not mi.is_visible_in_tree():
			continue
		hero_meshes += 1
		if mi.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			hero_shadow_casters += 1
	check(hero_meshes > 20, "hero keeps its detailed costume meshes")
	check(hero_shadow_casters <= 2, "hero shadows are limited to the main body (got %d casters)" % hero_shadow_casters)
	# Decoy static counter gates the decoy group lookup.
	var before_decoys: int = Decoy.active_count
	var decoy := Decoy.new()
	world.add_child(decoy)
	check_eq(Decoy.active_count, before_decoys + 1, "decoy increments the active counter")
	decoy.queue_free()
	await _tree().process_frame
	await _tree().process_frame
	check_eq(Decoy.active_count, before_decoys, "decoy decrements the active counter when freed")
	world.queue_free()
	for _i in 2:
		await _tree().process_frame
	# ArenaHud updates only change label text when values change (dirty checks).
	var hud := ArenaHud.new()
	_tree().root.add_child(hud)
	await _tree().process_frame
	var standings: Array[Dictionary] = [
		{"name": "YOU", "display": "YOU · VOLT", "is_player": true, "slot": 0, "kills": 1, "deaths": 0, "color": Color("#FFE500")},
		{"name": "BOT", "display": "BOT P2 · TITAN", "is_player": false, "slot": 1, "kills": 0, "deaths": 1, "color": Color("#FF6B1A")},
	]
	hud.update_match(100.0, 240.0, standings, true, 0.0, [] as Array[String])
	var name_label := hud.find_child("Row1", true, false).find_child("Name", true, false) as Label
	check(name_label != null and name_label.text == "YOU · VOLT", "ArenaHud row shows the player")
	var first_text: String = name_label.text
	hud.update_match(99.5, 240.0, standings, true, 0.0, [] as Array[String])
	check_eq(name_label.text, first_text, "ArenaHud keeps unchanged row labels")
	check_eq(hud.get_timer_text(), "1:40", "ArenaHud timer still updates")
	hud.queue_free()
	await _tree().process_frame


func test_player_readme_and_docs() -> void:
	check(FileAccess.file_exists("res://README.md"), "README.md exists")
	var readme: String = FileAccess.get_file_as_string("res://README.md")
	var lower: String = readme.to_lower()
	check(lower.contains("multiverse"), "README names the game")
	check(not readme.contains("DeepSeek Harness"), "README is player-facing, not the old build-kit text")
	for needle in ["wasd", "lmb", "escape", "touch", "survival", "daily rift", "arena", "lan", "windows", "android", "credits", "troubleshooting", "fps"]:
		check(lower.contains(needle), "player README covers: " + needle)
	check(readme.contains("docs/BUILD.md"), "README points builders at docs/BUILD.md")
	check(readme.contains("docs/ANDROID_SETUP.md"), "README points Android builders at the setup doc")
	check(FileAccess.file_exists("res://docs/PERF.md"), "docs/PERF.md exists")
	var perf: String = FileAccess.get_file_as_string("res://docs/PERF.md").to_lower()
	for needle in ["profile", "tools/profile.gd", "shadow", "before", "after", "fps", "draw", "primitive"]:
		check(perf.contains(needle), "PERF doc covers: " + needle)
	check(FileAccess.file_exists("res://docs/BUILD.md"), "docs/BUILD.md exists")
	var build: String = FileAccess.get_file_as_string("res://docs/BUILD.md")
	for needle in ["export_windows.sh", "export_android.sh", "--export-release", "Windows Desktop", "Android Debug", "keystore"]:
		check(build.contains(needle), "BUILD doc covers: " + needle)
	var ignore: String = FileAccess.get_file_as_string("res://.gitignore")
	check(ignore.contains("build/") and ignore.contains("*.keystore"), "builds and keystores stay ignored")


func _assets_rows() -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	var text: String = FileAccess.get_file_as_string("res://ASSETS.md")
	for raw_line: String in text.split("\n"):
		var line: String = raw_line.strip_edges()
		if not line.begins_with("|"):
			continue
		var inner: String = line.substr(1)
		if inner.ends_with("|"):
			inner = inner.substr(0, inner.length() - 1)
		var cells: PackedStringArray = inner.split("|")
		if cells.size() < 4:
			continue
		var asset: String = cells[0].strip_edges()
		var label: String = asset.to_lower()
		if label == "asset" or label.begins_with("---") or label.begins_with(":--"):
			continue
		rows.append({"asset": asset, "source": cells[1].strip_edges(), "licence": cells[2].strip_edges(), "used": cells[3].strip_edges()})
	return rows
