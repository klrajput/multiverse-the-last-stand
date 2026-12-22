class_name CreditsPage
extends CanvasLayer
## T15 credits page (main menu -> CREDITS): lists every row of ASSETS.md with its
## licence, source URL and what it is used for. ASSETS.md is parsed at runtime and
## included in exported builds, so the page can never drift from the asset log.

signal closed

const ASSETS_PATH: String = "res://ASSETS.md"

var _root: Control
var _open: bool = false
var _entries: Array[Dictionary] = []
var _text_lines: Array[String] = []
var _close_button: ShardButton
var _content: VBoxContainer
var _scroll: ScrollContainer


func _ready() -> void:
	layer = 64
	process_mode = Node.PROCESS_MODE_ALWAYS
	_entries = _parse_assets()
	_build()
	hide_page()


func open() -> void:
	if _entries.is_empty():
		_entries = _parse_assets()
	_open = true
	_root.visible = true
	if _scroll != null:
		_scroll.scroll_vertical = 0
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


func get_entries() -> Array[Dictionary]:
	return _entries


func get_entry_count() -> int:
	return _entries.size()


func get_text() -> String:
	return "\n".join(_text_lines)


func _parse_assets() -> Array[Dictionary]:
	var entries: Array[Dictionary] = []
	var text: String = ""
	if FileAccess.file_exists(ASSETS_PATH):
		text = FileAccess.get_file_as_string(ASSETS_PATH)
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
		var lower: String = asset.to_lower()
		if asset == "" or lower == "asset" or lower.begins_with("---") or lower.begins_with(":--"):
			continue
		entries.append({
			"asset": asset,
			"source": cells[1].strip_edges(),
			"licence": cells[2].strip_edges(),
			"used": cells[3].strip_edges(),
		})
	return entries


func _build() -> void:
	_root = Control.new()
	_root.name = "Root"
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.theme = UiTheme.get_theme()
	add_child(_root)
	_root.add_child(UiTheme.dim_rect(0.86))

	var panel := PanelContainer.new()
	panel.name = "Panel"
	panel.anchor_left = 0.5
	panel.anchor_right = 0.5
	panel.anchor_top = 0.5
	panel.anchor_bottom = 0.5
	panel.offset_left = -480.0
	panel.offset_right = 480.0
	panel.offset_top = -322.0
	panel.offset_bottom = 322.0
	panel.add_theme_stylebox_override("panel", UiTheme.panel_style(UiTheme.FRACTURE, UiTheme.PANEL_BG_SOLID, 2, 22))
	_root.add_child(panel)
	var column := VBoxContainer.new()
	column.name = "Column"
	column.add_theme_constant_override("separation", 8)
	panel.add_child(column)

	var title_row := HBoxContainer.new()
	title_row.name = "TitleRow"
	title_row.add_theme_constant_override("separation", 10)
	column.add_child(title_row)
	var title := UiTheme.label("CREDITS", 38, UiTheme.FRACTURE, true, 8)
	title.name = "Title"
	title_row.add_child(title)
	var count_label := UiTheme.label("%d asset groups" % _entries.size(), 12, UiTheme.DIM)
	count_label.name = "Count"
	count_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	count_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	count_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title_row.add_child(count_label)
	_text_lines.clear()
	_text_lines.append("CREDITS")
	var subtitle := UiTheme.label("Everything in the game, with its source and licence. Only CC0, CC BY or self-made assets are used. Full log: ASSETS.md.", 13, UiTheme.DIM)
	subtitle.name = "Subtitle"
	subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(subtitle)

	_scroll = ScrollContainer.new()
	_scroll.name = "Scroll"
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.custom_minimum_size = Vector2(0.0, 430.0)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(_scroll)
	_content = VBoxContainer.new()
	_content.name = "Content"
	_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content.add_theme_constant_override("separation", 10)
	_scroll.add_child(_content)

	for index in _entries.size():
		var entry: Dictionary = _entries[index]
		var block := PanelContainer.new()
		block.name = "Entry_%d" % index
		block.add_theme_stylebox_override("panel", UiTheme.panel_style(Color(UiTheme.FRACTURE, 0.35), Color(0.09, 0.05, 0.21, 0.9), 1, 10))
		_content.add_child(block)
		var block_column := VBoxContainer.new()
		block_column.name = "Info"
		block_column.add_theme_constant_override("separation", 2)
		block.add_child(block_column)
		var asset_label := UiTheme.label(String(entry["asset"]), 15, UiTheme.PAPER)
		asset_label.name = "Asset"
		asset_label.add_theme_font_override("font", UiTheme.bold_font())
		asset_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		block_column.add_child(asset_label)
		var licence_label := UiTheme.label("LICENCE  " + String(entry["licence"]), 12, UiTheme.FRACTURE)
		licence_label.name = "Licence"
		licence_label.add_theme_font_override("font", UiTheme.bold_font())
		licence_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		block_column.add_child(licence_label)
		var source_label := UiTheme.label("SOURCE  " + String(entry["source"]), 12, UiTheme.DIM)
		source_label.name = "Source"
		source_label.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
		block_column.add_child(source_label)
		var used_label := UiTheme.label("USED FOR  " + String(entry["used"]), 12, UiTheme.DIM)
		used_label.name = "UsedFor"
		used_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		block_column.add_child(used_label)
		_text_lines.append(String(entry["asset"]))
		_text_lines.append("LICENCE  " + String(entry["licence"]))
		_text_lines.append("SOURCE  " + String(entry["source"]))
		_text_lines.append("USED FOR  " + String(entry["used"]))
		_text_lines.append("")

	var footer := HBoxContainer.new()
	footer.name = "Footer"
	footer.add_theme_constant_override("separation", 12)
	column.add_child(footer)
	var hint := UiTheme.label("Licences: CC0 self-made / CC0 1.0 / SIL Open Font License 1.1. Scroll for everything.", 12, UiTheme.DIM)
	hint.name = "Hint"
	hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	footer.add_child(hint)
	_close_button = ShardButton.new()
	_close_button.name = "CloseButton"
	_close_button.configure("BACK", "ghost", UiTheme.FRACTURE, 15, Vector2(140.0, 40.0))
	footer.add_child(_close_button)
	_close_button.pressed.connect(close)
