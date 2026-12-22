class_name HeroPicker
extends CanvasLayer
## Temporary T07 hero picker shown at launch (replaced by the main menu in T10).
## Click a card or press 1 / 2 / 3.

signal hero_selected(id: String)

const HEROES_DATA_PATH: String = "res://data/heroes.json"
const HERO_ORDER: Array[String] = ["volt", "titan", "phantom"]
const VOID: Color = Color(0.105882, 0.0588235, 0.231373, 1.0)
const PAPER: Color = Color(0.968627, 0.956863, 1.0, 1.0)
const FRACTURE: Color = Color(0.0980392, 0.941176, 0.847059, 1.0)
const ABILITY_LABELS: Dictionary = {
	"basic": "Basic",
	"special": "Q",
	"defensive": "E",
	"ultimate": "R",
}

var _heroes: Dictionary = {}
var _options: Array[String] = []
var _root: Control
var _cards_row: HBoxContainer
var _open: bool = false


func _ready() -> void:
	layer = 45
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(HEROES_DATA_PATH))
	if parsed is Dictionary:
		_heroes = parsed
	_build()
	hide_picker()


func open() -> void:
	_open = true
	_root.visible = true
	for child in _cards_row.get_children():
		if child is Button:
			(child as Button).grab_focus()
			break


func hide_picker() -> void:
	_open = false
	if _root != null:
		_root.visible = false


func is_open() -> bool:
	return _open


func get_options() -> Array[String]:
	return _options.duplicate()


func handle_command(command: InputCommand) -> void:
	if not _open:
		return
	if command.choice >= 1 and command.choice <= _options.size():
		_select(command.choice - 1)


func _select(index: int) -> void:
	if index < 0 or index >= _options.size():
		return
	var id: String = _options[index]
	_open = false
	_root.visible = false
	hero_selected.emit(id)


func _on_card_pressed(index: int) -> void:
	if _open:
		_select(index)


func _build() -> void:
	_root = Control.new()
	_root.name = "Root"
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.theme = UiTheme.get_theme()
	add_child(_root)

	var dim := ColorRect.new()
	dim.name = "Dim"
	dim.color = Color(VOID, 0.86)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.add_child(dim)

	var center := CenterContainer.new()
	center.name = "Center"
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.add_child(center)

	var panel := PanelContainer.new()
	panel.name = "Panel"
	panel.custom_minimum_size = Vector2(1180.0, 560.0)
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color(0.11, 0.06, 0.25, 0.98)
	panel_style.border_color = FRACTURE
	panel_style.set_border_width_all(2)
	panel_style.set_corner_radius_all(12)
	panel_style.set_content_margin_all(30)
	panel.add_theme_stylebox_override("panel", panel_style)
	center.add_child(panel)

	var column := VBoxContainer.new()
	column.name = "Column"
	column.add_theme_constant_override("separation", 16)
	panel.add_child(column)

	var title := Label.new()
	title.name = "Title"
	title.text = "CHOOSE YOUR HERO"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 46)
	title.add_theme_font_override("font", UiTheme.title_font())
	title.add_theme_color_override("font_color", PAPER)
	title.add_theme_color_override("font_outline_color", VOID)
	title.add_theme_constant_override("outline_size", 10)
	column.add_child(title)

	var subtitle := Label.new()
	subtitle.name = "Subtitle"
	subtitle.text = "Click a card or press 1 / 2 / 3"
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle.add_theme_font_size_override("font_size", 18)
	subtitle.add_theme_color_override("font_color", FRACTURE)
	column.add_child(subtitle)

	_cards_row = HBoxContainer.new()
	_cards_row.name = "Cards"
	_cards_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_cards_row.add_theme_constant_override("separation", 22)
	column.add_child(_cards_row)

	_options.clear()
	for hero_id in HERO_ORDER:
		if not (_heroes.get(hero_id) is Dictionary):
			continue
		_options.append(hero_id)
		var definition: Dictionary = _heroes[hero_id]
		var accent: Color = Color.from_string(String(definition.get("color", "#F7F4FF")), PAPER)
		var card := _make_card(definition, _options.size(), accent)
		_cards_row.add_child(card)


func _make_card(definition: Dictionary, number: int, accent: Color) -> Button:
	var abilities: Dictionary = definition.get("abilities", {})
	var lines: Array[String] = []
	lines.append("[%d]" % number)
	lines.append("")
	lines.append(String(definition.get("name", "Hero")).to_upper())
	lines.append("")
	lines.append("HP %d  ·  DMG %d  ·  SPEED %d" % [int(definition.get("hp", 0)), int(definition.get("damage", 0)), int(definition.get("move_speed", 0))])
	lines.append("")
	for slot in ["basic", "special", "defensive", "ultimate"]:
		if abilities.get(slot) is Dictionary:
			lines.append("%s: %s" % [ABILITY_LABELS.get(slot, slot), String(abilities[slot].get("name", slot))])
	var card := Button.new()
	card.name = "Card%d" % number
	card.custom_minimum_size = Vector2(340.0, 380.0)
	card.text = "\n".join(lines)
	card.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	card.add_theme_font_size_override("font_size", 19)
	card.add_theme_stylebox_override("normal", _card_box(Color(0.15, 0.08, 0.32, 0.98), accent, 3))
	card.add_theme_stylebox_override("hover", _card_box(Color(0.22, 0.13, 0.44, 1.0), PAPER, 4))
	card.add_theme_stylebox_override("pressed", _card_box(Color(0.10, 0.06, 0.24, 1.0), accent, 4))
	card.add_theme_stylebox_override("focus", _card_box(Color(0.15, 0.08, 0.32, 0.98), PAPER, 4))
	for color_name in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		card.add_theme_color_override(color_name, PAPER)
	card.pressed.connect(_on_card_pressed.bind(number - 1))
	return card


func _card_box(fill: Color, border: Color, border_width: int) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = border
	box.set_border_width_all(border_width)
	box.set_corner_radius_all(12)
	box.set_content_margin_all(20)
	return box
