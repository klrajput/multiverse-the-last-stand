class_name ArenaHud
extends CanvasLayer
## T12 Arena HUD: countdown timer, 4-fighter scoreboard, respawn countdown and
## a short kill feed. The player's HP/abilities still use the shared Hud.

const VOID: Color = Color(0.105882, 0.0588235, 0.231373, 1.0)
const PAPER: Color = Color(0.968627, 0.956863, 1.0, 1.0)
const FRACTURE: Color = Color(0.0980392, 0.941176, 0.847059, 1.0)
const DIM: Color = Color(0.72, 0.68, 0.88, 1.0)
const URGENT: Color = Color(1.0, 0.23, 0.36, 1.0)
const MAX_ROWS: int = 4

var _root: Control
var _timer_label: Label
var _mode_label: Label
var _feed_label: Label
var _respawn_label: Label
var _rows: Array[Dictionary] = []
var _timer_text: String = "4:00"
var _scoreboard_text: String = ""
var _respawn_text: String = ""
var _feed_text: String = ""
var _respawn_visible: bool = false
var _last_timer_text: String = ""
var _last_timer_urgent: int = -1
var _last_row_text: Dictionary = {}
var _last_row_color: Dictionary = {}
var _last_row_player: Dictionary = {}


func _ready() -> void:
	layer = 6
	_build()


func _build() -> void:
	_root = Control.new()
	_root.name = "Root"
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.theme = UiTheme.get_theme()
	add_child(_root)

	_timer_label = UiTheme.label("4:00", 44, PAPER, true, 10)
	_timer_label.name = "TimerLabel"
	_timer_label.anchor_left = 0.5
	_timer_label.anchor_right = 0.5
	_timer_label.offset_left = -110.0
	_timer_label.offset_right = 110.0
	_timer_label.offset_top = 10.0
	_timer_label.offset_bottom = 62.0
	_timer_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_root.add_child(_timer_label)

	_mode_label = UiTheme.label("FREE-FOR-ALL · 4 FIGHTERS", 13, FRACTURE, false, 4)
	_mode_label.name = "ModeLabel"
	_mode_label.add_theme_font_override("font", UiTheme.bold_font())
	_mode_label.anchor_left = 0.5
	_mode_label.anchor_right = 0.5
	_mode_label.offset_left = -200.0
	_mode_label.offset_right = 200.0
	_mode_label.offset_top = 62.0
	_mode_label.offset_bottom = 82.0
	_mode_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_root.add_child(_mode_label)

	_feed_label = UiTheme.label("", 15, PAPER, false, 5)
	_feed_label.name = "KillFeed"
	_feed_label.add_theme_font_override("font", UiTheme.bold_font())
	_feed_label.anchor_left = 0.5
	_feed_label.anchor_right = 0.5
	_feed_label.offset_left = -260.0
	_feed_label.offset_right = 260.0
	_feed_label.offset_top = 86.0
	_feed_label.offset_bottom = 156.0
	_feed_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_feed_label.visible = false
	_root.add_child(_feed_label)

	_respawn_label = UiTheme.label("", 24, FRACTURE, false, 8)
	_respawn_label.name = "RespawnLabel"
	_respawn_label.add_theme_font_override("font", UiTheme.bold_font())
	_respawn_label.anchor_left = 0.5
	_respawn_label.anchor_right = 0.5
	_respawn_label.anchor_top = 0.5
	_respawn_label.anchor_bottom = 0.5
	_respawn_label.offset_left = -260.0
	_respawn_label.offset_right = 260.0
	_respawn_label.offset_top = 40.0
	_respawn_label.offset_bottom = 80.0
	_respawn_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_respawn_label.visible = false
	_root.add_child(_respawn_label)

	var panel := PanelContainer.new()
	panel.name = "Scoreboard"
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.anchor_left = 1.0
	panel.anchor_right = 1.0
	panel.offset_left = -322.0
	panel.offset_right = -24.0
	panel.offset_top = 126.0
	panel.offset_bottom = 300.0
	panel.add_theme_stylebox_override("panel", UiTheme.panel_style(UiTheme.FRACTURE, Color(0.1, 0.055, 0.24, 0.88), 2, 12))
	_root.add_child(panel)
	var column := VBoxContainer.new()
	column.name = "Column"
	column.add_theme_constant_override("separation", 2)
	panel.add_child(column)
	var header := UiTheme.label("SCOREBOARD", 12, FRACTURE, false, 3)
	header.name = "Header"
	header.add_theme_font_override("font", UiTheme.bold_font())
	column.add_child(header)
	for i in MAX_ROWS:
		var row := HBoxContainer.new()
		row.name = "Row%d" % (i + 1)
		row.add_theme_constant_override("separation", 6)
		column.add_child(row)
		var rank_label := UiTheme.label(str(i + 1), 14, DIM, false, 3)
		rank_label.name = "Rank"
		rank_label.add_theme_font_override("font", UiTheme.bold_font())
		rank_label.custom_minimum_size = Vector2(18.0, 0.0)
		row.add_child(rank_label)
		var chip := ColorRect.new()
		chip.name = "Chip"
		chip.custom_minimum_size = Vector2(8.0, 18.0)
		chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		chip.color = FRACTURE
		row.add_child(chip)
		var name_label := UiTheme.label("", 14, PAPER, false, 3)
		name_label.name = "Name"
		name_label.add_theme_font_override("font", UiTheme.bold_font())
		name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_label.clip_text = true
		row.add_child(name_label)
		var ko_label := UiTheme.label("", 14, PAPER, false, 3)
		ko_label.name = "KO"
		ko_label.add_theme_font_override("font", UiTheme.bold_font())
		ko_label.custom_minimum_size = Vector2(46.0, 0.0)
		ko_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		row.add_child(ko_label)
		var death_label := UiTheme.label("", 13, DIM, false, 3)
		death_label.name = "Deaths"
		death_label.custom_minimum_size = Vector2(36.0, 0.0)
		death_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		row.add_child(death_label)
		_rows.append({
			"row": row,
			"rank": rank_label,
			"chip": chip,
			"name": name_label,
			"ko": ko_label,
			"deaths": death_label,
		})


func update_match(seconds_left: float, _duration: float, standings: Array[Dictionary], player_alive: bool, respawn_left: float, kill_feed: Array[String]) -> void:
	var clamped_left: float = maxf(seconds_left, 0.0)
	var total_seconds: int = int(ceil(clamped_left))
	_timer_text = "%d:%02d" % [total_seconds / 60, total_seconds % 60]
	if _timer_text != _last_timer_text:
		_last_timer_text = _timer_text
		_timer_label.text = _timer_text
	var urgent_state: int = 1 if clamped_left <= 30.0 else 0
	if urgent_state != _last_timer_urgent:
		_last_timer_urgent = urgent_state
		_timer_label.add_theme_color_override("font_color", URGENT if urgent_state == 1 else PAPER)
	_scoreboard_text = ""
	for i in MAX_ROWS:
		var elements: Dictionary = _rows[i]
		var row: HBoxContainer = elements["row"]
		if i >= standings.size():
			row.visible = false
			continue
		row.visible = true
		var entry: Dictionary = standings[i]
		var is_player: bool = bool(entry.get("is_player", false))
		var rank_label: Label = elements["rank"]
		var rank_text: String = str(i + 1)
		if String(_last_row_text.get("rank%d" % i, "")) != rank_text:
			_last_row_text["rank%d" % i] = rank_text
			rank_label.text = rank_text
			rank_label.add_theme_color_override("font_color", FRACTURE if i == 0 else DIM)
		var row_color: Color = entry.get("color", FRACTURE) as Color
		if not _last_row_color.has(i) or _last_row_color[i] != row_color:
			_last_row_color[i] = row_color
			(elements["chip"] as ColorRect).color = row_color
		var name_label: Label = elements["name"]
		var display_text: String = String(entry.get("display", entry.get("name", "?")))
		var row_key: String = "row%d" % i
		if String(_last_row_text.get(row_key, "")) != display_text:
			_last_row_text[row_key] = display_text
			name_label.text = display_text
		if not _last_row_player.has(i) or bool(_last_row_player[i]) != is_player:
			_last_row_player[i] = is_player
			name_label.add_theme_color_override("font_color", PAPER if not is_player else UiTheme.VOLT)
		var ko_text: String = "%d KO" % int(entry.get("kills", 0))
		if String(_last_row_text.get("ko%d" % i, "")) != ko_text:
			_last_row_text["ko%d" % i] = ko_text
			(elements["ko"] as Label).text = ko_text
		var death_text: String = "%d D" % int(entry.get("deaths", 0))
		if String(_last_row_text.get("d%d" % i, "")) != death_text:
			_last_row_text["d%d" % i] = death_text
			(elements["deaths"] as Label).text = death_text
		_scoreboard_text += "%d. %s %d KO %d D\n" % [i + 1, display_text, int(entry.get("kills", 0)), int(entry.get("deaths", 0))]
	if not player_alive and respawn_left > 0.0:
		_respawn_visible = true
		var new_respawn_text: String = "RESPAWNING IN %.1fs" % maxf(respawn_left, 0.0)
		if new_respawn_text != _respawn_text or not _respawn_label.visible:
			_respawn_text = new_respawn_text
			_respawn_label.text = _respawn_text
			_respawn_label.visible = true
	else:
		_respawn_visible = false
		if _respawn_text != "" or _respawn_label.visible:
			_respawn_text = ""
			_respawn_label.visible = false
	_feed_text = "\n".join(kill_feed)
	if _feed_label.text != _feed_text:
		_feed_label.text = _feed_text
		_feed_label.visible = _feed_text != ""


func reset_match() -> void:
	_timer_text = ""
	_scoreboard_text = ""
	_respawn_text = ""
	_respawn_visible = false
	_feed_text = ""
	_respawn_label.visible = false
	_feed_label.visible = false


func get_timer_text() -> String:
	return _timer_text


func get_scoreboard_text() -> String:
	return _scoreboard_text


func get_respawn_text() -> String:
	return _respawn_text


func is_respawn_visible() -> bool:
	return _respawn_visible


func get_kill_feed_text() -> String:
	return _feed_text
