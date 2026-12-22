class_name ShardButton
extends Button
## Slanted shard-shaped button (T10 crazy-visuals UI). The background is drawn as
## a parallelogram; the text lives in a child Label so the shared theme handles
## the glyphs. Variants: primary (filled accent), secondary (dark + accent border),
## ghost (quiet), card (selectable hero card with `selected` state).

var variant: String = "secondary"
var accent: Color = Color(0.0980392, 0.941176, 0.847059, 1.0)
var selected: bool = false
var slant: float = 16.0
var label_font_size: int = 22
var label_text: String = ""

var _label: Label
var _hovered: bool = false
var _hover_connected: bool = false


func configure(text: String, button_variant: String = "secondary", button_accent: Color = Color(0.0980392, 0.941176, 0.847059, 1.0), font_size: int = 22, min_size: Vector2 = Vector2.ZERO) -> void:
	label_text = text
	variant = button_variant
	accent = button_accent
	label_font_size = font_size
	if min_size != Vector2.ZERO:
		custom_minimum_size = min_size
	if is_inside_tree() and _label != null:
		_apply()


func _ready() -> void:
	flat = true
	focus_mode = Control.FOCUS_ALL
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for state in ["normal", "hover", "pressed", "focus", "disabled"]:
		add_theme_stylebox_override(state, StyleBoxEmpty.new())
	if _label == null:
		_label = Label.new()
		_label.name = "Label"
		_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		add_child(_label)
	if not _hover_connected:
		_hover_connected = true
		mouse_entered.connect(_on_hover.bind(true))
		mouse_exited.connect(_on_hover.bind(false))
		focus_entered.connect(queue_redraw)
		focus_exited.connect(queue_redraw)
		button_down.connect(queue_redraw)
		button_up.connect(queue_redraw)
	_apply()


func _apply() -> void:
	if _label == null:
		return
	_label.text = label_text
	_label.add_theme_font_override("font", UiTheme.bold_font())
	_label.add_theme_font_size_override("font_size", label_font_size)
	var text_color: Color = UiTheme.PAPER
	if variant == "primary":
		text_color = UiTheme.VOID
	elif variant == "ghost":
		text_color = UiTheme.DIM
	_label.add_theme_color_override("font_color", text_color)
	_label.add_theme_color_override("font_outline_color", Color(UiTheme.VOID, 0.75))
	_label.add_theme_constant_override("outline_size", 0 if variant == "primary" else 5)
	_label.offset_left = slant * 0.7
	_label.offset_right = -slant * 0.7
	queue_redraw()


func set_label_text(text: String) -> void:
	label_text = text
	if _label != null:
		_label.text = text


func get_label_text() -> String:
	return label_text


func set_variant(button_variant: String) -> void:
	variant = button_variant
	_apply()


func set_accent(button_accent: Color) -> void:
	accent = button_accent
	_apply()


func set_selected(value: bool) -> void:
	selected = value
	queue_redraw()


func _on_hover(entered: bool) -> void:
	_hovered = entered
	queue_redraw()


func _draw() -> void:
	var width: float = size.x
	var height: float = size.y
	if width <= 0.0 or height <= 0.0:
		return
	var s: float = minf(slant, minf(width, height) * 0.35)
	var points := PackedVector2Array([Vector2(s, 0.0), Vector2(width, 0.0), Vector2(width - s, height), Vector2(0.0, height)])
	var highlight: bool = _hovered or has_focus()
	var held: bool = is_pressed()
	var fill: Color = Color(0.16, 0.09, 0.34, 0.96)
	var border: Color = accent
	var border_width: float = 2.5
	match variant:
		"primary":
			fill = accent
			border = UiTheme.PAPER
			if held:
				fill = accent.darkened(0.2)
			elif highlight:
				fill = accent.lightened(0.18)
		"ghost":
			fill = Color(0.08, 0.045, 0.19, 0.72)
			border = Color(UiTheme.PAPER, 0.35)
			if highlight:
				border = UiTheme.PAPER
		"card":
			fill = Color(0.14, 0.08, 0.31, 0.95)
			border = accent
			if selected:
				fill = Color(accent.r, accent.g, accent.b, 0.34)
				border_width = 4.0
			elif highlight:
				fill = Color(0.22, 0.13, 0.44, 0.98)
				border = UiTheme.PAPER
		_:
			fill = Color(0.16, 0.09, 0.34, 0.96)
			border = accent
			if held:
				fill = Color(0.09, 0.05, 0.22, 0.98)
			elif highlight:
				fill = Color(0.23, 0.14, 0.46, 1.0)
				border = UiTheme.PAPER
	# Drop shadow, then the slanted fill.
	draw_colored_polygon(_shift(points, Vector2(4.0, 4.0)), Color(UiTheme.VOID, 0.62))
	draw_colored_polygon(points, fill)
	# Bright leading edge stripe for non-primary variants.
	if variant == "secondary" or variant == "card":
		var stripe := PackedVector2Array([Vector2(s, 0.0), Vector2(s + 7.0, 0.0), Vector2(7.0, height), Vector2(0.0, height)])
		draw_colored_polygon(stripe, accent if not selected else UiTheme.PAPER)
	var closed := PackedVector2Array([points[0], points[1], points[2], points[3], points[0]])
	draw_polyline(closed, border, border_width, true)


func _shift(points: PackedVector2Array, offset: Vector2) -> PackedVector2Array:
	var shifted := PackedVector2Array()
	for point in points:
		shifted.append(point + offset)
	return shifted
