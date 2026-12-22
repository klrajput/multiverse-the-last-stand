class_name UiTheme
extends RefCounted
## One Theme built in code from the palette tokens (T08): Chakra Petch for HUD/body,
## Bungee for titles. Fonts are shipped OFL files in assets/fonts.

const BODY_FONT_PATH: String = "res://assets/fonts/ChakraPetch-Regular.ttf"
const BOLD_FONT_PATH: String = "res://assets/fonts/ChakraPetch-Bold.ttf"
const TITLE_FONT_PATH: String = "res://assets/fonts/Bungee-Regular.ttf"
const VOID: Color = Color(0.105882, 0.0588235, 0.231373, 1.0)
const PAPER: Color = Color(0.968627, 0.956863, 1.0, 1.0)
const VOLT: Color = Color(1.0, 0.898039, 0.0, 1.0)
const TITAN: Color = Color(1.0, 0.419608, 0.101961, 1.0)
const PHANTOM: Color = Color(1.0, 0.180392, 0.533333, 1.0)
const FRACTURE: Color = Color(0.0980392, 0.941176, 0.847059, 1.0)
const DIM: Color = Color(0.72, 0.68, 0.88, 1.0)
const PANEL_BG: Color = Color(0.13, 0.07, 0.3, 0.97)
const PANEL_BG_SOLID: Color = Color(0.11, 0.06, 0.26, 0.985)

static var _body: Font
static var _bold: Font
static var _title: Font
static var _theme: Theme


static func body_font() -> Font:
	if _body == null:
		_body = _load_font(BODY_FONT_PATH)
	return _body


static func bold_font() -> Font:
	if _bold == null:
		_bold = _load_font(BOLD_FONT_PATH)
	return _bold


static func title_font() -> Font:
	if _title == null:
		_title = _load_font(TITLE_FONT_PATH)
	return _title


static func get_theme() -> Theme:
	if _theme == null:
		_theme = Theme.new()
		_theme.default_font = body_font()
		_theme.default_font_size = 16
	return _theme


static func _load_font(path: String) -> Font:
	var loaded: Variant = load(path)
	if loaded is Font:
		return loaded as Font
	return ThemeDB.fallback_font


static func panel_style(accent: Color = FRACTURE, bg: Color = PANEL_BG, border: int = 2, margin: int = 24) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = bg
	box.border_color = accent
	box.set_border_width_all(border)
	box.border_width_left = maxi(border + 4, 6)
	box.set_corner_radius_all(2)
	box.shadow_color = Color(VOID, 0.6)
	box.shadow_size = 12
	box.shadow_offset = Vector2(5.0, 5.0)
	box.set_content_margin_all(float(margin))
	return box


static func label(text: String, font_size: int, color: Color = PAPER, use_title: bool = false, outline: int = 0) -> Label:
	var label_node := Label.new()
	label_node.text = text
	label_node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label_node.add_theme_font_override("font", title_font() if use_title else body_font())
	label_node.add_theme_font_size_override("font_size", font_size)
	label_node.add_theme_color_override("font_color", color)
	if outline > 0:
		label_node.add_theme_color_override("font_outline_color", VOID)
		label_node.add_theme_constant_override("outline_size", outline)
	return label_node


static func dim_rect(alpha: float) -> ColorRect:
	var dim := ColorRect.new()
	dim.name = "Dim"
	dim.color = Color(VOID, alpha)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	return dim
