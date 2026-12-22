class_name HeroSelect
extends CanvasLayer
## T10 hero select: rotating 3D hero on the stage, a hero file (stats + abilities)
## on the left and selectable hero cards + START RUN on the right.
## Mouse/touch or keys 1/2/3 select; Enter starts; Esc goes back (handled by main).

signal hero_confirmed(id: String)
signal back_requested
signal hero_preview_changed(id: String)

const HEROES_DATA_PATH: String = "res://data/heroes.json"
const HERO_ORDER: Array[String] = ["volt", "titan", "phantom"]
const SLOT_LABELS: Dictionary = {"basic": "LMB", "special": "Q", "defensive": "E", "ultimate": "R"}
const SLOT_ORDER: Array[String] = ["basic", "special", "defensive", "ultimate"]
const DIFFICULTY_ORDER: Array[String] = ["easy", "normal", "hard"]
const DIFFICULTY_LABELS: Dictionary = {"easy": "EASY", "normal": "NORMAL", "hard": "HARD"}
const DIFFICULTY_COLORS: Dictionary = {"easy": Color(0.0980392, 0.941176, 0.847059, 1.0), "normal": Color(1.0, 0.898039, 0.0, 1.0), "hard": Color(1.0, 0.23, 0.36, 1.0)}

var _heroes: Dictionary = {}
var _selected: String = "volt"
var _daily: bool = false
var _mode: String = "survival"
var _difficulty: String = "normal"
var _open: bool = false
var _root: Control
var _left_panel: PanelContainer
var _right_panel: PanelContainer
var _name_label: Label
var _role_label: Label
var _mastery_label: Label
var _tagline_label: Label
var _stats_box: HBoxContainer
var _abilities_box: VBoxContainer
var _daily_badge: Label
var _cards: Dictionary = {}
var _card_stats: Dictionary = {}
var _start_button: ShardButton
var _back_button: ShardButton
var _difficulty_box: VBoxContainer
var _difficulty_buttons: Dictionary = {}
var _hint_label: Label


func _ready() -> void:
	layer = 55
	process_mode = Node.PROCESS_MODE_ALWAYS
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(HEROES_DATA_PATH))
	if parsed is Dictionary:
		_heroes = parsed
	_build()
	hide_select()


func open(hero_id: String, daily: bool, mode: String = "survival") -> void:
	_mode = mode if mode == "arena" else "survival"
	_daily = daily and _mode == "survival"
	if HERO_ORDER.has(hero_id):
		_selected = hero_id
	refresh()
	_open = true
	_root.visible = true
	if _cards.has(_selected):
		(_cards[_selected] as ShardButton).grab_focus()


func hide_select() -> void:
	_open = false
	if _root != null:
		_root.visible = false


func is_open() -> bool:
	return _open


func get_selected_hero() -> String:
	return _selected


func get_mode() -> String:
	return _mode


func get_difficulty() -> String:
	return _difficulty


func get_difficulty_button(name: String) -> ShardButton:
	return _difficulty_buttons.get(name) as ShardButton


func set_difficulty(name: String) -> void:
	if not DIFFICULTY_ORDER.has(name):
		return
	_difficulty = name
	_refresh_difficulty()


func get_options() -> Array[String]:
	return HERO_ORDER.duplicate()


func get_card(hero_id: String) -> ShardButton:
	return _cards.get(hero_id) as ShardButton


func get_start_button() -> ShardButton:
	return _start_button


func get_back_button() -> ShardButton:
	return _back_button


func get_name_text() -> String:
	return _name_label.text


func get_selected_hero_color() -> Color:
	return _hero_color(_selected)


func select_hero(hero_id: String) -> void:
	if not _open or not HERO_ORDER.has(hero_id):
		return
	if hero_id == _selected:
		refresh()
		return
	_selected = hero_id
	refresh()
	hero_preview_changed.emit(_selected)


func confirm_selected() -> void:
	if not _open:
		return
	_open = false
	_root.visible = false
	hero_confirmed.emit(_selected)


func handle_command(command: InputCommand) -> void:
	if not _open:
		return
	if command.choice >= 1 and command.choice <= HERO_ORDER.size():
		select_hero(HERO_ORDER[command.choice - 1])
	elif command.confirm:
		confirm_selected()


func _on_card_pressed(hero_id: String) -> void:
	select_hero(hero_id)


func _on_start_pressed() -> void:
	confirm_selected()


func _on_back_pressed() -> void:
	if _open:
		back_requested.emit()


func _hero_color(hero_id: String) -> Color:
	var hero: Dictionary = _heroes.get(hero_id, {})
	return Color.from_string(String(hero.get("color", "#FFE500")), UiTheme.VOLT)


func refresh() -> void:
	if _root == null:
		return
	Progression.instance.ensure_loaded()
	var hero: Dictionary = _heroes.get(_selected, {})
	var color: Color = _hero_color(_selected)
	_name_label.text = String(hero.get("name", _selected)).to_upper()
	_name_label.add_theme_color_override("font_color", color)
	_role_label.text = String(hero.get("role", ""))
	var mastery: Dictionary = Progression.instance.get_mastery(_selected)
	var mastery_text: String = "MASTERY LV %d / %d · %s" % [int(mastery["level"]), int(mastery["max_level"]), String(mastery["title"])]
	if bool(mastery["maxed"]):
		mastery_text += "  ·  MAX"
	else:
		mastery_text += "  ·  %d / %d XP" % [int(mastery["xp_into_level"]), int(mastery["xp_needed"])]
	_mastery_label.text = mastery_text
	_tagline_label.text = String(hero.get("tagline", ""))
	_left_panel.add_theme_stylebox_override("panel", UiTheme.panel_style(color, UiTheme.PANEL_BG, 2, 26))
	_refresh_stats(hero)
	_refresh_abilities(hero)
	_daily_badge.visible = _daily
	_difficulty_box.visible = _mode == "arena"
	for hero_id: String in HERO_ORDER:
		var card: ShardButton = _cards.get(hero_id) as ShardButton
		if card != null:
			card.set_selected(hero_id == _selected)
	_start_button.set_accent(color)
	if _mode == "arena":
		_start_button.set_label_text("START ARENA")
	else:
		_start_button.set_label_text("START RUN" if not _daily else "START DAILY RUN")
	_hint_label.text = "1 / 2 / 3 · HERO     ENTER · START     ESC · BACK"
	_refresh_difficulty()


func _refresh_stats(hero: Dictionary) -> void:
	for child in _stats_box.get_children():
		_stats_box.remove_child(child)
		child.queue_free()
	var entries: Array = [
		["HP", _format_number(float(hero.get("hp", 0.0)))],
		["DAMAGE", _format_number(float(hero.get("damage", 0.0)))],
		["SPEED", _format_number(float(hero.get("move_speed", 0.0)))],
	]
	for entry: Array in entries:
		var block := VBoxContainer.new()
		block.name = "Stat_" + String(entry[0])
		block.add_theme_constant_override("separation", -2)
		block.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var value_label := UiTheme.label(String(entry[1]), 30, UiTheme.PAPER, true, 6)
		block.add_child(value_label)
		block.add_child(UiTheme.label(String(entry[0]), 13, UiTheme.DIM))
		_stats_box.add_child(block)


func _refresh_difficulty() -> void:
	for name: String in DIFFICULTY_ORDER:
		var button: ShardButton = _difficulty_buttons.get(name) as ShardButton
		if button != null:
			button.set_selected(name == _difficulty)


func _on_difficulty_pressed(name: String) -> void:
	if _mode != "arena":
		return
	set_difficulty(name)


func _refresh_abilities(hero: Dictionary) -> void:
	for child in _abilities_box.get_children():
		_abilities_box.remove_child(child)
		child.queue_free()
	var abilities: Dictionary = hero.get("abilities", {})
	for slot: String in SLOT_ORDER:
		var ability: Dictionary = abilities.get(slot, {})
		var row := HBoxContainer.new()
		row.name = "Ability_" + slot
		row.add_theme_constant_override("separation", 12)
		var key_text: String = String(ability.get("key", SLOT_LABELS.get(slot, ""))).to_upper()
		var key_label := UiTheme.label(key_text, 14, UiTheme.FRACTURE, false, 4)
		key_label.name = "Key"
		key_label.custom_minimum_size = Vector2(58.0, 0.0)
		row.add_child(key_label)
		var text_box := VBoxContainer.new()
		text_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		text_box.add_theme_constant_override("separation", 0)
		var name_label := UiTheme.label(String(ability.get("name", slot)).to_upper(), 18, UiTheme.PAPER, false, 4)
		text_box.add_child(name_label)
		var desc_label := UiTheme.label(String(ability.get("desc", "")), 14, UiTheme.DIM)
		desc_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		text_box.add_child(desc_label)
		row.add_child(text_box)
		_abilities_box.add_child(row)


func _format_number(value: float) -> String:
	if is_equal_approx(value, roundf(value)):
		return str(int(roundf(value)))
	return "%.1f" % value


func _build() -> void:
	_root = Control.new()
	_root.name = "Root"
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.theme = UiTheme.get_theme()
	add_child(_root)
	_root.add_child(UiTheme.dim_rect(0.18))

	# Left: hero file.
	_left_panel = PanelContainer.new()
	_left_panel.name = "HeroFile"
	_left_panel.anchor_left = 0.0
	_left_panel.anchor_right = 0.0
	_left_panel.anchor_top = 0.0
	_left_panel.anchor_bottom = 1.0
	_left_panel.offset_left = 44.0
	_left_panel.offset_right = 474.0
	_left_panel.offset_top = 56.0
	_left_panel.offset_bottom = -56.0
	_root.add_child(_left_panel)
	var left_column := VBoxContainer.new()
	left_column.name = "Column"
	left_column.add_theme_constant_override("separation", 8)
	_left_panel.add_child(left_column)
	left_column.add_child(UiTheme.label("HERO FILE", 14, UiTheme.FRACTURE, false, 4))
	_name_label = UiTheme.label("VOLT", 50, UiTheme.VOLT, true, 8)
	_name_label.name = "HeroName"
	left_column.add_child(_name_label)
	_role_label = UiTheme.label("", 16, UiTheme.DIM, false, 0)
	_role_label.name = "HeroRole"
	left_column.add_child(_role_label)
	_mastery_label = UiTheme.label("", 14, UiTheme.FRACTURE, false, 4)
	_mastery_label.name = "HeroMastery"
	_mastery_label.add_theme_font_override("font", UiTheme.bold_font())
	left_column.add_child(_mastery_label)
	_stats_box = HBoxContainer.new()
	_stats_box.name = "Stats"
	_stats_box.add_theme_constant_override("separation", 10)
	left_column.add_child(_stats_box)
	_tagline_label = UiTheme.label("", 16, UiTheme.PAPER)
	_tagline_label.name = "HeroTagline"
	_tagline_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	left_column.add_child(_tagline_label)
	var divider := ColorRect.new()
	divider.name = "Divider"
	divider.color = Color(UiTheme.FRACTURE, 0.35)
	divider.custom_minimum_size = Vector2(0.0, 2.0)
	left_column.add_child(divider)
	_abilities_box = VBoxContainer.new()
	_abilities_box.name = "Abilities"
	_abilities_box.add_theme_constant_override("separation", 10)
	_abilities_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_column.add_child(_abilities_box)

	# Right: hero cards + start.
	_right_panel = PanelContainer.new()
	_right_panel.name = "SelectPanel"
	_right_panel.anchor_left = 1.0
	_right_panel.anchor_right = 1.0
	_right_panel.anchor_top = 0.0
	_right_panel.anchor_bottom = 1.0
	_right_panel.offset_left = -416.0
	_right_panel.offset_right = -44.0
	_right_panel.offset_top = 56.0
	_right_panel.offset_bottom = -56.0
	_right_panel.add_theme_stylebox_override("panel", UiTheme.panel_style(UiTheme.FRACTURE, UiTheme.PANEL_BG, 2, 24))
	_root.add_child(_right_panel)
	var right_column := VBoxContainer.new()
	right_column.name = "Column"
	right_column.add_theme_constant_override("separation", 10)
	_right_panel.add_child(right_column)
	right_column.add_child(UiTheme.label("SELECT HERO", 24, UiTheme.FRACTURE, true, 6))
	_daily_badge = UiTheme.label("DAILY RIFT · SEEDED RUN", 14, UiTheme.PHANTOM, false, 4)
	_daily_badge.name = "DailyBadge"
	_daily_badge.visible = false
	right_column.add_child(_daily_badge)
	for i in HERO_ORDER.size():
		var hero_id: String = HERO_ORDER[i]
		var hero: Dictionary = _heroes.get(hero_id, {})
		var color: Color = _hero_color(hero_id)
		var card := ShardButton.new()
		card.name = "Card_" + hero_id
		var stats_text: String = "%s HP · %s DMG · %s SPD" % [
			_format_number(float(hero.get("hp", 0.0))),
			_format_number(float(hero.get("damage", 0.0))),
			_format_number(float(hero.get("move_speed", 0.0))),
		]
		card.configure("%d · %s\n%s" % [i + 1, String(hero.get("name", hero_id)).to_upper(), stats_text], "card", color, 18, Vector2(0.0, 76.0))
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		right_column.add_child(card)
		card.pressed.connect(_on_card_pressed.bind(hero_id))
		_cards[hero_id] = card
	_difficulty_box = VBoxContainer.new()
	_difficulty_box.name = "DifficultyBox"
	_difficulty_box.add_theme_constant_override("separation", 6)
	_difficulty_box.visible = false
	right_column.add_child(_difficulty_box)
	var difficulty_title := UiTheme.label("BOT DIFFICULTY", 12, UiTheme.FRACTURE, false, 3)
	difficulty_title.name = "DifficultyTitle"
	difficulty_title.add_theme_font_override("font", UiTheme.bold_font())
	_difficulty_box.add_child(difficulty_title)
	var difficulty_row := HBoxContainer.new()
	difficulty_row.name = "DifficultyRow"
	difficulty_row.add_theme_constant_override("separation", 8)
	_difficulty_box.add_child(difficulty_row)
	for name: String in DIFFICULTY_ORDER:
		var button := ShardButton.new()
		button.name = "Difficulty_" + name
		button.configure(String(DIFFICULTY_LABELS[name]), "card", DIFFICULTY_COLORS[name] as Color, 15, Vector2(0.0, 42.0))
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		difficulty_row.add_child(button)
		button.pressed.connect(_on_difficulty_pressed.bind(name))
		_difficulty_buttons[name] = button
	var arena_note := UiTheme.label("3 bots · free-for-all · 4:00", 12, UiTheme.DIM)
	arena_note.name = "ArenaNote"
	_difficulty_box.add_child(arena_note)

	var spacer := Control.new()
	spacer.name = "Spacer"
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_column.add_child(spacer)
	_start_button = ShardButton.new()
	_start_button.name = "StartRun"
	_start_button.configure("START RUN", "primary", UiTheme.VOLT, 26, Vector2(0.0, 66.0))
	_start_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_column.add_child(_start_button)
	_start_button.pressed.connect(_on_start_pressed)
	_back_button = ShardButton.new()
	_back_button.name = "Back"
	_back_button.configure("BACK", "ghost", UiTheme.FRACTURE, 18, Vector2(0.0, 46.0))
	_back_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_column.add_child(_back_button)
	_back_button.pressed.connect(_on_back_pressed)
	_hint_label = UiTheme.label("1 / 2 / 3 · HERO     ENTER · START     ESC · BACK", 13, UiTheme.DIM)
	_hint_label.name = "Hint"
	right_column.add_child(_hint_label)
