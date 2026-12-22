class_name CollectionPanel
extends CanvasLayer
## T06 in-run collection list: shows all 12 upgrades and the 3 hidden fusions,
## marking what is owned/unlocked in this run. Persistent collection is T11.

const VOID: Color = Color(0.105882, 0.0588235, 0.231373, 1.0)
const PAPER: Color = Color(0.968627, 0.956863, 1.0, 1.0)
const VOLT: Color = Color(1.0, 0.898039, 0.0, 1.0)
const FRACTURE: Color = Color(0.0980392, 0.941176, 0.847059, 1.0)

var _root: Control
var _content: Label
var _upgrades: RunUpgrades
var _open: bool = false


func _ready() -> void:
	layer = 35
	_build()
	hide_collection()


func setup(upgrades: RunUpgrades) -> void:
	_upgrades = upgrades
	if _open:
		refresh()


func toggle() -> void:
	if _open:
		hide_collection()
	else:
		show_collection()


func show_collection() -> void:
	_open = true
	_root.visible = true
	refresh()


func hide_collection() -> void:
	_open = false
	if _root != null:
		_root.visible = false


func is_open() -> bool:
	return _open


func refresh() -> void:
	if _upgrades == null or _content == null:
		return
	_content.text = _build_text()


func get_text() -> String:
	if _content == null:
		return ""
	return _content.text


func _build_text() -> String:
	var lines: Array[String] = []
	lines.append("COLLECTION")
	lines.append("Upgrades %d / %d     Fusions %d / %d" % [
		_upgrades.get_owned_ids().size(), _upgrades.get_upgrade_count(),
		_upgrades.get_fusion_ids().size(), _upgrades.get_fusion_count(),
	])
	lines.append("")
	lines.append("UPGRADES")
	for definition: Dictionary in _upgrades.get_upgrade_definitions():
		var id: String = String(definition["id"])
		var mark: String = "[x] " if _upgrades.owns(id) else "[  ] "
		lines.append("%s%s - %s" % [mark, String(definition["name"]), String(definition["description"])])
	lines.append("")
	lines.append("FUSIONS")
	for definition: Dictionary in _upgrades.get_fusion_definitions():
		var id: String = String(definition["id"])
		if _upgrades.has_fusion(id):
			lines.append("[x] %s - %s" % [String(definition["name"]), String(definition["description"])])
		else:
			lines.append("[  ] ??? - hidden pair for %s" % String(definition.get("ability", "ability")).to_upper())
	return "\n".join(lines)


func _build() -> void:
	_root = Control.new()
	_root.name = "Root"
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.theme = UiTheme.get_theme()
	add_child(_root)

	var dim := ColorRect.new()
	dim.name = "Dim"
	dim.color = Color(VOID, 0.45)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(dim)

	var center := CenterContainer.new()
	center.name = "Center"
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(center)

	var panel := PanelContainer.new()
	panel.name = "Panel"
	panel.custom_minimum_size = Vector2(820.0, 620.0)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color(0.13, 0.07, 0.28, 0.97)
	panel_style.border_color = FRACTURE
	panel_style.set_border_width_all(2)
	panel_style.set_corner_radius_all(10)
	panel_style.set_content_margin_all(26)
	panel.add_theme_stylebox_override("panel", panel_style)
	center.add_child(panel)

	_content = Label.new()
	_content.name = "Content"
	_content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_content.add_theme_font_size_override("font_size", 15)
	_content.add_theme_color_override("font_color", PAPER)
	_content.add_theme_color_override("font_outline_color", VOID)
	_content.add_theme_constant_override("outline_size", 4)
	panel.add_child(_content)
