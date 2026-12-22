class_name BossBar
extends Control
## T09 boss health bar (top-centre): name in Bungee, phase/attack label, health with
## phase tick markers, enrage glow and a white flash when a phase starts.

const VOID: Color = Color(0.105882, 0.0588235, 0.231373, 1.0)
const PAPER: Color = Color(0.968627, 0.956863, 1.0, 1.0)
const WIDTH: float = 600.0
const BAR_TOP: float = 42.0
const BAR_HEIGHT: float = 24.0

var _boss_name: String = "VOID BEAST"
var _phase: int = 1
var _phase_count: int = 4
var _phase_name: String = ""
var _phase_color: Color = Color("#FFB000")
var _thresholds: Array = [1.0, 0.75, 0.5, 0.25]
var _current_hp: float = 1.0
var _max_hp: float = 1.0
var _enraged: bool = false
var _flash: float = 0.0
var _pulse: float = 0.0
var _shown: bool = false
var _name_label: Label
var _phase_label: Label


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	anchor_left = 0.5
	anchor_right = 0.5
	anchor_top = 0.0
	anchor_bottom = 0.0
	offset_left = -WIDTH * 0.5
	offset_right = WIDTH * 0.5
	offset_top = 12.0
	offset_bottom = 112.0
	visible = false
	_name_label = Label.new()
	_name_label.name = "BossName"
	_name_label.text = _boss_name
	_name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_name_label.add_theme_font_override("font", UiTheme.title_font())
	_name_label.add_theme_font_size_override("font_size", 26)
	_name_label.add_theme_color_override("font_color", PAPER)
	_name_label.add_theme_color_override("font_outline_color", VOID)
	_name_label.add_theme_constant_override("outline_size", 8)
	_name_label.position = Vector2(0.0, 0.0)
	_name_label.size = Vector2(360.0, 36.0)
	add_child(_name_label)
	_phase_label = Label.new()
	_phase_label.name = "PhaseLabel"
	_phase_label.text = ""
	_phase_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_phase_label.add_theme_font_override("font", UiTheme.bold_font())
	_phase_label.add_theme_font_size_override("font_size", 15)
	_phase_label.add_theme_color_override("font_color", PAPER)
	_phase_label.add_theme_color_override("font_outline_color", VOID)
	_phase_label.add_theme_constant_override("outline_size", 6)
	_phase_label.position = Vector2(WIDTH - 400.0, 8.0)
	_phase_label.size = Vector2(400.0, 28.0)
	_phase_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	add_child(_phase_label)
	set_process(true)


func show_boss(boss_name: String) -> void:
	_boss_name = boss_name
	_name_label.text = _boss_name
	_shown = true
	visible = true
	_flash = 0.6
	queue_redraw()


func hide_boss() -> void:
	_shown = false
	visible = false


func is_shown() -> bool:
	return _shown


func flash_phase() -> void:
	_flash = 0.7


func update_boss(current_hp: float, max_hp: float, phase: int, phase_count: int, phase_name: String, phase_color: Color, enraged: bool, thresholds: Array) -> void:
	_current_hp = current_hp
	_max_hp = maxf(max_hp, 1.0)
	_phase = phase
	_phase_count = maxi(phase_count, 1)
	_phase_name = phase_name
	_phase_color = phase_color
	_enraged = enraged
	_thresholds = thresholds
	_name_label.text = _boss_name
	var label_text: String = "PHASE %d / %d" % [_phase, _phase_count]
	if _phase_name != "":
		label_text += " · " + _phase_name
	if _enraged and _phase_name != "ENRAGED":
		label_text += " · ENRAGED"
	_phase_label.text = label_text
	_phase_label.add_theme_color_override("font_color", _phase_color)
	queue_redraw()


func get_name_text() -> String:
	return _name_label.text


func get_phase_label_text() -> String:
	return _phase_label.text


func get_health_ratio() -> float:
	return clampf(_current_hp / maxf(_max_hp, 1.0), 0.0, 1.0)


func get_phase() -> int:
	return _phase


func _process(delta: float) -> void:
	_pulse += delta
	_flash = maxf(0.0, _flash - delta)
	if visible:
		queue_redraw()


func _draw() -> void:
	if not _shown:
		return
	var width: float = WIDTH
	var y: float = BAR_TOP
	draw_rect(Rect2(-8.0, y - 8.0, width + 16.0, BAR_HEIGHT + 16.0), Color(VOID, 0.86), true)
	draw_rect(Rect2(-8.0, y - 8.0, width + 16.0, BAR_HEIGHT + 16.0), Color(PAPER, 0.5), false, 2.0)
	var ratio: float = get_health_ratio()
	var fill_color: Color = _phase_color
	if _enraged:
		var glow: float = 0.5 + 0.5 * sin(_pulse * 9.0)
		fill_color = fill_color.lerp(PAPER, 0.16 + 0.18 * glow)
	draw_rect(Rect2(0.0, y, width * ratio, BAR_HEIGHT), fill_color, true)
	draw_rect(Rect2(0.0, y, width * ratio, BAR_HEIGHT * 0.42), Color(PAPER, 0.18), true)
	for i in range(1, _thresholds.size()):
		var tick_x: float = width * float(_thresholds[i])
		draw_line(Vector2(tick_x, y - 3.0), Vector2(tick_x, y + BAR_HEIGHT + 3.0), Color(VOID, 0.95), 3.0)
		draw_line(Vector2(tick_x + 2.0, y - 3.0), Vector2(tick_x + 2.0, y + BAR_HEIGHT + 3.0), Color(PAPER, 0.55), 1.0)
	draw_rect(Rect2(0.0, y, width, BAR_HEIGHT), Color(PAPER, 0.8), false, 2.0)
	if _enraged:
		var glow_border: float = 0.5 + 0.5 * sin(_pulse * 9.0)
		draw_rect(Rect2(-8.0, y - 8.0, width + 16.0, BAR_HEIGHT + 16.0), Color(_phase_color, 0.55 + 0.35 * glow_border), false, 3.0)
	if _flash > 0.0:
		var alpha: float = clampf(_flash / 0.7, 0.0, 1.0)
		draw_rect(Rect2(-8.0, y - 8.0, width + 16.0, BAR_HEIGHT + 16.0), Color(PAPER, 0.5 * alpha), true)
