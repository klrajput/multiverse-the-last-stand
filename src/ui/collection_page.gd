class_name CollectionPage
extends CanvasLayer
## T11 collection page (opened from the main menu): profile level/credits, hero
## mastery (5 levels), today's daily missions, ever-collected upgrades and fusions.

signal closed

const HEROES_DATA_PATH: String = "res://data/heroes.json"
const HERO_ORDER: Array[String] = ["volt", "titan", "phantom"]

var _root: Control
var _open: bool = false
var _profile_label: Label
var _heroes_box: VBoxContainer
var _missions_title: Label
var _missions_box: VBoxContainer
var _upgrades_title: Label
var _upgrades_box: VBoxContainer
var _fusions_title: Label
var _fusions_box: VBoxContainer
var _close_button: ShardButton
var _text_lines: Array[String] = []
var _heroes: Dictionary = {}


func _ready() -> void:
	layer = 64
	process_mode = Node.PROCESS_MODE_ALWAYS
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(HEROES_DATA_PATH))
	if parsed is Dictionary:
		_heroes = parsed
	_build()
	hide_page()


func open() -> void:
	Progression.instance.ensure_loaded()
	refresh()
	_open = true
	_root.visible = true
	_close_button.grab_focus()


func close() -> void:
	if _open:
		hide_page()
		closed.emit()


func hide_page() -> void:
	_open = false
	if _root != null:
		_root.visible = false


func is_open() -> bool:
	return _open


func get_close_button() -> ShardButton:
	return _close_button


func get_text() -> String:
	return "\n".join(_text_lines)


func refresh() -> void:
	if _root == null:
		return
	var progression: Progression = Progression.instance
	progression.ensure_loaded()
	_text_lines.clear()
	var player: Dictionary = progression.get_player_progress()
	var missions: Array[Dictionary] = progression.get_missions()
	var completed_missions: int = 0
	for mission in missions:
		if bool(mission["completed"]):
			completed_missions += 1
	_profile_label.text = "PLAYER LEVEL %d  ·  %d CREDITS  ·  MISSIONS %d / %d" % [int(player["level"]), progression.get_credits(), completed_missions, missions.size()]
	_text_lines.append("COLLECTION")
	_text_lines.append(_profile_label.text)
	_text_lines.append("HEROES & MASTERY")
	_refresh_heroes(progression)
	_refresh_missions(progression, missions)
	_refresh_discoveries(progression)


func _refresh_heroes(progression: Progression) -> void:
	for child in _heroes_box.get_children():
		_heroes_box.remove_child(child)
		child.queue_free()
	for hero_id: String in HERO_ORDER:
		var hero: Dictionary = _heroes.get(hero_id, {})
		var color: Color = Color.from_string(String(hero.get("color", "#FFE500")), UiTheme.VOLT)
		var mastery: Dictionary = progression.get_mastery(hero_id)
		var row := VBoxContainer.new()
		row.name = "Mastery_" + hero_id
		row.add_theme_constant_override("separation", 2)
		var header := HBoxContainer.new()
		row.add_child(header)
		var name_label := UiTheme.label(String(hero.get("name", hero_id)).to_upper(), 22, color, true, 6)
		name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		header.add_child(name_label)
		var level_text: String = "LV %d / %d · %s" % [int(mastery["level"]), int(mastery["max_level"]), String(mastery["title"])]
		var level_label := UiTheme.label(level_text, 15, UiTheme.FRACTURE, false, 4)
		level_label.add_theme_font_override("font", UiTheme.bold_font())
		header.add_child(level_label)
		var bar := ProgressBar.new()
		bar.name = "MasteryBar"
		bar.show_percentage = false
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bar.custom_minimum_size = Vector2(0.0, 10.0)
		if bool(mastery["maxed"]):
			bar.min_value = 0.0
			bar.max_value = 1.0
			bar.value = 1.0
		else:
			bar.min_value = 0.0
			bar.max_value = float(mastery["xp_needed"])
			bar.value = float(mastery["xp_into_level"])
		var background := StyleBoxFlat.new()
		background.bg_color = Color(UiTheme.VOID, 0.9)
		background.border_color = Color(UiTheme.PAPER, 0.35)
		background.set_border_width_all(1)
		bar.add_theme_stylebox_override("background", background)
		var fill := StyleBoxFlat.new()
		fill.bg_color = color
		fill.border_color = color
		fill.set_border_width_all(1)
		bar.add_theme_stylebox_override("fill", fill)
		row.add_child(bar)
		var progress_text: String
		if bool(mastery["maxed"]):
			progress_text = "MASTERY MAXED"
		else:
			progress_text = "%d / %d XP to %s" % [int(mastery["xp_into_level"]), int(mastery["xp_needed"]), String(mastery["next_title"])]
		row.add_child(UiTheme.label(progress_text, 13, UiTheme.DIM))
		_text_lines.append("%s %s — %s" % [String(hero.get("name", hero_id)).to_upper(), level_text, progress_text])
		_heroes_box.add_child(row)


func _refresh_missions(progression: Progression, missions: Array[Dictionary]) -> void:
	_missions_title.text = "DAILY MISSIONS · %s" % progression.get_missions_date()
	_text_lines.append(_missions_title.text)
	for child in _missions_box.get_children():
		_missions_box.remove_child(child)
		child.queue_free()
	for mission in missions:
		var completed: bool = bool(mission["completed"])
		var row := HBoxContainer.new()
		row.name = "Mission_" + String(mission["id"])
		row.add_theme_constant_override("separation", 8)
		var mark_label := UiTheme.label("[x]" if completed else "[ ]", 14, UiTheme.FRACTURE if completed else UiTheme.DIM, false, 4)
		mark_label.add_theme_font_override("font", UiTheme.bold_font())
		row.add_child(mark_label)
		var name_label := UiTheme.label(String(mission["name"]), 15, UiTheme.PAPER if completed else UiTheme.DIM, false, 3)
		name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(name_label)
		var progress_label := UiTheme.label("%d / %d" % [int(mission["progress"]), int(mission["target"])], 14, UiTheme.FRACTURE if completed else UiTheme.PAPER, false, 3)
		progress_label.add_theme_font_override("font", UiTheme.bold_font())
		row.add_child(progress_label)
		var reward_label := UiTheme.label("+%d c · +%d xp" % [int(mission["credits"]), int(mission["xp"])], 12, UiTheme.DIM)
		row.add_child(reward_label)
		_missions_box.add_child(row)
		_text_lines.append("%s %s (%d / %d) +%d credits +%d xp" % ["[x]" if completed else "[ ]", String(mission["name"]), int(mission["progress"]), int(mission["target"]), int(mission["credits"]), int(mission["xp"])])


func _refresh_discoveries(progression: Progression) -> void:
	var upgrades := RunUpgrades.new()
	upgrades.setup()
	var collected_upgrades: Array[String] = progression.get_collected_upgrades()
	var upgrade_defs: Array[Dictionary] = upgrades.get_upgrade_definitions()
	_upgrades_title.text = "UPGRADES · %d / %d DISCOVERED" % [collected_upgrades.size(), upgrade_defs.size()]
	_text_lines.append(_upgrades_title.text)
	for child in _upgrades_box.get_children():
		_upgrades_box.remove_child(child)
		child.queue_free()
	for definition: Dictionary in upgrade_defs:
		var id: String = String(definition["id"])
		var owned: bool = collected_upgrades.has(id)
		var row := HBoxContainer.new()
		row.name = "Upgrade_" + id
		row.add_theme_constant_override("separation", 6)
		row.add_child(UiTheme.label("[x]" if owned else "[  ]", 13, UiTheme.FRACTURE if owned else UiTheme.DIM, false, 0))
		row.add_child(UiTheme.label("%s — %s" % [String(definition["name"]), String(definition["description"])], 13, UiTheme.PAPER if owned else UiTheme.DIM))
		_upgrades_box.add_child(row)
		_text_lines.append("%s %s - %s" % ["[x]" if owned else "[  ]", String(definition["name"]), String(definition["description"])])
	var collected_fusions: Array[String] = progression.get_collected_fusions()
	var fusion_defs: Array[Dictionary] = upgrades.get_fusion_definitions()
	_fusions_title.text = "FUSIONS · %d / %d UNLOCKED" % [collected_fusions.size(), fusion_defs.size()]
	_text_lines.append(_fusions_title.text)
	for child in _fusions_box.get_children():
		_fusions_box.remove_child(child)
		child.queue_free()
	for definition: Dictionary in fusion_defs:
		var id: String = String(definition["id"])
		var unlocked: bool = collected_fusions.has(id)
		var text: String
		if unlocked:
			text = "[x] %s — %s" % [String(definition["name"]), String(definition["description"])]
		else:
			text = "[  ] ??? — hidden pair for %s" % String(definition.get("ability", "ability")).to_upper()
		var row := HBoxContainer.new()
		row.name = "Fusion_" + id
		row.add_child(UiTheme.label(text, 13, UiTheme.FRACTURE if unlocked else UiTheme.DIM, false, 0))
		_fusions_box.add_child(row)
		_text_lines.append(text)


func _build() -> void:
	_root = Control.new()
	_root.name = "Root"
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.theme = UiTheme.get_theme()
	add_child(_root)
	_root.add_child(UiTheme.dim_rect(0.7))

	var center := CenterContainer.new()
	center.name = "Center"
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.add_child(center)

	var panel := PanelContainer.new()
	panel.name = "Panel"
	panel.custom_minimum_size = Vector2(900.0, 0.0)
	panel.add_theme_stylebox_override("panel", UiTheme.panel_style(UiTheme.FRACTURE, UiTheme.PANEL_BG_SOLID, 2, 26))
	center.add_child(panel)

	var column := VBoxContainer.new()
	column.name = "Column"
	column.add_theme_constant_override("separation", 12)
	panel.add_child(column)

	var header := HBoxContainer.new()
	header.name = "Header"
	header.add_theme_constant_override("separation", 12)
	column.add_child(header)
	var title_box := VBoxContainer.new()
	title_box.add_theme_constant_override("separation", 0)
	header.add_child(title_box)
	title_box.add_child(UiTheme.label("COLLECTION", 38, UiTheme.FRACTURE, true, 8))
	title_box.add_child(UiTheme.label("PROFILE · MASTERY · MISSIONS · DISCOVERIES", 13, UiTheme.DIM))
	_profile_label = UiTheme.label("", 17, UiTheme.VOLT, false, 4)
	_profile_label.name = "ProfileLine"
	_profile_label.add_theme_font_override("font", UiTheme.bold_font())
	_profile_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_profile_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_profile_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	header.add_child(_profile_label)

	var columns := HBoxContainer.new()
	columns.name = "Columns"
	columns.add_theme_constant_override("separation", 24)
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(columns)

	var left := VBoxContainer.new()
	left.name = "LeftColumn"
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_theme_constant_override("separation", 6)
	columns.add_child(left)
	left.add_child(UiTheme.label("HEROES & MASTERY", 14, UiTheme.FRACTURE, false, 3))
	_heroes_box = VBoxContainer.new()
	_heroes_box.name = "HeroesBox"
	_heroes_box.add_theme_constant_override("separation", 8)
	left.add_child(_heroes_box)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0.0, 6.0)
	left.add_child(gap)
	_missions_title = UiTheme.label("DAILY MISSIONS", 14, UiTheme.FRACTURE, false, 3)
	_missions_title.name = "MissionsTitle"
	left.add_child(_missions_title)
	_missions_box = VBoxContainer.new()
	_missions_box.name = "MissionsBox"
	_missions_box.add_theme_constant_override("separation", 5)
	left.add_child(_missions_box)

	var right := VBoxContainer.new()
	right.name = "RightColumn"
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 3)
	columns.add_child(right)
	_upgrades_title = UiTheme.label("UPGRADES", 14, UiTheme.FRACTURE, false, 3)
	_upgrades_title.name = "UpgradesTitle"
	right.add_child(_upgrades_title)
	_upgrades_box = VBoxContainer.new()
	_upgrades_box.name = "UpgradesBox"
	_upgrades_box.add_theme_constant_override("separation", 2)
	right.add_child(_upgrades_box)
	var gap2 := Control.new()
	gap2.custom_minimum_size = Vector2(0.0, 6.0)
	right.add_child(gap2)
	_fusions_title = UiTheme.label("FUSIONS", 14, UiTheme.FRACTURE, false, 3)
	_fusions_title.name = "FusionsTitle"
	right.add_child(_fusions_title)
	_fusions_box = VBoxContainer.new()
	_fusions_box.name = "FusionsBox"
	_fusions_box.add_theme_constant_override("separation", 3)
	right.add_child(_fusions_box)

	var footer := HBoxContainer.new()
	footer.name = "Footer"
	footer.add_theme_constant_override("separation", 14)
	column.add_child(footer)
	var hint := UiTheme.label("Progress is saved automatically.   Esc: close", 13, UiTheme.DIM)
	hint.name = "Hint"
	hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.add_child(hint)
	_close_button = ShardButton.new()
	_close_button.name = "Close"
	_close_button.configure("CLOSE", "primary", UiTheme.FRACTURE, 20, Vector2(200.0, 48.0))
	footer.add_child(_close_button)
	_close_button.pressed.connect(close)
