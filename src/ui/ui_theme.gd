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
