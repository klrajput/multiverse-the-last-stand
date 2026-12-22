class_name UpgradeDraft
extends CanvasLayer
## T06 draft screen: offers 3 upgrade cards between waves and shows the big
## fusion reveal. Mouse click or keys 1/2/3 pick a card; Enter/attack continues.

signal upgrade_picked(id: String)
signal continue_pressed

const VOID: Color = Color(0.105882, 0.0588235, 0.231373, 1.0)
const PAPER: Color = Color(0.968627, 0.956863, 1.0, 1.0)
const VOLT: Color = Color(1.0, 0.898039, 0.0, 1.0)
const FRACTURE: Color = Color(0.0980392, 0.941176, 0.847059, 1.0)

var _root: Control
var _card_root: VBoxContainer
var _cards_row: HBoxContainer
var _title: Label
var _subtitle: Label
var _reveal_root: VBoxContainer
var _reveal_title: Label
var _reveal_body: Label
var _reveal_button: Button
var _choices: Array[Dictionary] = []
var _draft_visible: bool = false
var _reveal_visible: bool = false


func _ready() -> void:
	layer = 40
	_build()
	hide_all()


func show_draft(choices: Array[Dictionary], wave_number: int) -> void:
	_choices = choices.duplicate()
	_draft_visible = true
	_reveal_visible = false
	_card_root.visible = true
	_reveal_root.visible = false
	_title.text = "CHOOSE AN UPGRADE"
	_subtitle.text = "Wave %d cleared - pick one  (click a card or press 1 / 2 / 3)" % wave_number
	for child in _cards_row.get_children():
		_cards_row.remove_child(child)
		child.queue_free()
	for i in _choices.size():
		var card: Button = _make_card(_choices[i], i + 1)
		_cards_row.add_child(card)
	_root.visible = true


func show_fusion_reveal(fusions: Array[Dictionary]) -> void:
	_draft_visible = false
	_reveal_visible = true
	_card_root.visible = false
	_reveal_root.visible = true
	_root.visible = true
	var first_name: String = "FUSION"
	var lines: Array[String] = []
	for fusion: Dictionary in fusions:
		if first_name == "FUSION":
			first_name = String(fusion.get("name", "Fusion"))
		lines.append("%s\n%s" % [String(fusion.get("name", "Fusion")), String(fusion.get("description", ""))])
	_reveal_title.text = "FUSION UNLOCKED: %s" % first_name.to_upper()
	_reveal_body.text = "\n\n".join(lines)
	_reveal_button.grab_focus()


func hide_all() -> void:
	_draft_visible = false
	_reveal_visible = false
	if _root != null:
		_root.visible = false
	if _card_root != null:
		_card_root.visible = false
	if _reveal_root != null:
		_reveal_root.visible = false


func is_draft_visible() -> bool:
	return _draft_visible


func is_reveal_visible() -> bool:
	return _reveal_visible


func get_choices() -> Array[Dictionary]:
	return _choices.duplicate()


func get_reveal_text() -> String:
	return _reveal_title.text + "\n" + _reveal_body.text


func handle_command(command: InputCommand) -> void:
	if _reveal_visible:
		if command.choice != 0 or command.attack or command.jump:
			continue_pressed.emit()
		return
	if _draft_visible and command.choice >= 1 and command.choice <= _choices.size():
		_pick(command.choice - 1)


func _pick(index: int) -> void:
	if not _draft_visible or index < 0 or index >= _choices.size():
		return
	upgrade_picked.emit(String(_choices[index]["id"]))


func _on_card_pressed(index: int) -> void:
	_pick(index)


func _on_continue_pressed() -> void:
	continue_pressed.emit()


func _build() -> void:
	_root = Control.new()
	_root.name = "Root"
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.theme = UiTheme.get_theme()
	add_child(_root)

	var dim := ColorRect.new()
	dim.name = "Dim"
	dim.color = Color(VOID, 0.74)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.add_child(dim)

	var center := CenterContainer.new()
	center.name = "Center"
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.add_child(center)

	var panel := PanelContainer.new()
	panel.name = "Panel"
	panel.custom_minimum_size = Vector2(1140.0, 480.0)
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color(0.13, 0.07, 0.28, 0.98)
	panel_style.border_color = FRACTURE
	panel_style.set_border_width_all(2)
	panel_style.set_corner_radius_all(10)
	panel_style.set_content_margin_all(28)
	panel.add_theme_stylebox_override("panel", panel_style)
	center.add_child(panel)

	var column := VBoxContainer.new()
	column.name = "Column"
	column.add_theme_constant_override("separation", 16)
	panel.add_child(column)

	_card_root = VBoxContainer.new()
	_card_root.name = "Draft"
	_card_root.add_theme_constant_override("separation", 14)
	column.add_child(_card_root)

	_title = Label.new()
	_title.name = "Title"
	_title.text = "CHOOSE AN UPGRADE"
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.add_theme_font_size_override("font_size", 40)
	_title.add_theme_font_override("font", UiTheme.title_font())
	_title.add_theme_color_override("font_color", VOLT)
	_title.add_theme_color_override("font_outline_color", VOID)
	_title.add_theme_constant_override("outline_size", 8)
	_card_root.add_child(_title)

	_subtitle = Label.new()
	_subtitle.name = "Subtitle"
	_subtitle.text = ""
	_subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_subtitle.add_theme_font_size_override("font_size", 18)
	_subtitle.add_theme_color_override("font_color", PAPER)
	_card_root.add_child(_subtitle)

	_cards_row = HBoxContainer.new()
	_cards_row.name = "Cards"
	_cards_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_cards_row.add_theme_constant_override("separation", 20)
	_card_root.add_child(_cards_row)

	_reveal_root = VBoxContainer.new()
	_reveal_root.name = "Reveal"
	_reveal_root.alignment = BoxContainer.ALIGNMENT_CENTER
	_reveal_root.add_theme_constant_override("separation", 20)
	column.add_child(_reveal_root)

	_reveal_title = Label.new()
	_reveal_title.name = "RevealTitle"
	_reveal_title.text = "FUSION UNLOCKED"
	_reveal_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_reveal_title.add_theme_font_size_override("font_size", 46)
	_reveal_title.add_theme_font_override("font", UiTheme.title_font())
	_reveal_title.add_theme_color_override("font_color", FRACTURE)
	_reveal_title.add_theme_color_override("font_outline_color", VOID)
	_reveal_title.add_theme_constant_override("outline_size", 10)
	_reveal_root.add_child(_reveal_title)

	_reveal_body = Label.new()
	_reveal_body.name = "RevealBody"
	_reveal_body.text = ""
	_reveal_body.custom_minimum_size = Vector2(900.0, 0.0)
	_reveal_body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_reveal_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_reveal_body.add_theme_font_size_override("font_size", 22)
	_reveal_body.add_theme_color_override("font_color", PAPER)
	_reveal_root.add_child(_reveal_body)

	_reveal_button = Button.new()
	_reveal_button.name = "Continue"
	_reveal_button.text = "CONTINUE"
	_reveal_button.custom_minimum_size = Vector2(360.0, 68.0)
	_reveal_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_reveal_button.add_theme_font_size_override("font_size", 26)
	_reveal_button.add_theme_stylebox_override("normal", _button_box(VOLT, VOID))
	_reveal_button.add_theme_stylebox_override("hover", _button_box(PAPER, FRACTURE))
	_reveal_button.add_theme_stylebox_override("pressed", _button_box(FRACTURE, VOID))
	_reveal_button.add_theme_stylebox_override("focus", _button_box(VOLT, PAPER))
	for color_name in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		_reveal_button.add_theme_color_override(color_name, VOID)
	_reveal_button.pressed.connect(_on_continue_pressed)
	_reveal_root.add_child(_reveal_button)


func _make_card(definition: Dictionary, number: int) -> Button:
	var card := Button.new()
	card.name = "Card%d" % number
	card.custom_minimum_size = Vector2(330.0, 300.0)
	card.text = "[%d]\n\n%s\n\n%s" % [number, String(definition["name"]), String(definition["description"])]
	card.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	card.add_theme_font_size_override("font_size", 20)
	card.add_theme_stylebox_override("normal", _card_box(Color(0.16, 0.09, 0.34, 0.98), FRACTURE, 2))
	card.add_theme_stylebox_override("hover", _card_box(Color(0.22, 0.13, 0.44, 1.0), VOLT, 4))
	card.add_theme_stylebox_override("pressed", _card_box(Color(0.12, 0.07, 0.28, 1.0), VOLT, 4))
	card.add_theme_stylebox_override("focus", _card_box(Color(0.16, 0.09, 0.34, 0.98), VOLT, 4))
	for color_name in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		card.add_theme_color_override(color_name, PAPER)
	card.pressed.connect(_on_card_pressed.bind(number - 1))
	return card


func _card_box(fill: Color, border: Color, border_width: int) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = border
	box.set_border_width_all(border_width)
	box.set_corner_radius_all(10)
	box.set_content_margin_all(18)
	return box


func _button_box(fill: Color, border: Color) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = border
	box.set_border_width_all(3)
	box.set_corner_radius_all(8)
	box.set_content_margin_all(14)
	return box
