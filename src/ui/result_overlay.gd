class_name ResultOverlay
extends CanvasLayer
## T10 results screen: VICTORY / DEFEATED, run stats, a large RUN AGAIN button,
## DAILY RIFT and MAIN MENU. Run Again is always the biggest, focused button.

signal restart_requested
signal daily_requested
signal menu_requested

const VOID: Color = Color(0.105882, 0.0588235, 0.231373, 1.0)
const PAPER: Color = Color(0.968627, 0.956863, 1.0, 1.0)
const VOLT: Color = Color(1.0, 0.898039, 0.0, 1.0)
const TITAN: Color = Color(1.0, 0.419608, 0.101961, 1.0)
const FRACTURE: Color = Color(0.0980392, 0.941176, 0.847059, 1.0)

var _root: Control
var _title: Label
var _subtitle: Label
var _stats: Label
var _rewards: Label
var _button: ShardButton
var _daily_button: ShardButton
var _menu_button: ShardButton
var _shown: bool = false


func _ready() -> void:
	layer = 30
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()
	hide_result()


func show_result(victory: bool, subtitle: String, stats: String = "", rewards: String = "", run_again_text: String = "RUN AGAIN", show_daily: bool = true, show_menu: bool = true) -> void:
	_title.text = "VICTORY" if victory else "DEFEATED"
	_title.add_theme_color_override("font_color", VOLT if victory else TITAN)
	_subtitle.text = subtitle
	_stats.text = stats
	_stats.visible = stats != ""
	_rewards.text = rewards
	_rewards.visible = rewards != ""
	_button.set_accent(VOLT if victory else TITAN)
	_button.set_label_text(run_again_text)
	_daily_button.visible = show_daily
	_menu_button.visible = show_menu
	_root.visible = true
	_shown = true
	_button.grab_focus()


func hide_result() -> void:
	_shown = false
	if _root != null:
		_root.visible = false


func is_shown() -> bool:
	return _shown


func get_title_text() -> String:
	return _title.text


func get_subtitle_text() -> String:
	return _subtitle.text


func get_stats_text() -> String:
	return _stats.text


func get_rewards_text() -> String:
	return _rewards.text if _rewards != null else ""


func get_run_again_button() -> ShardButton:
	return _button


func is_daily_visible() -> bool:
	return _daily_button != null and _daily_button.visible


func is_menu_visible() -> bool:
	return _menu_button != null and _menu_button.visible


func _on_button_pressed() -> void:
	restart_requested.emit()


func _on_daily_pressed() -> void:
	daily_requested.emit()


func _on_menu_pressed() -> void:
	menu_requested.emit()


func _build() -> void:
	_root = Control.new()
	_root.name = "Root"
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.theme = UiTheme.get_theme()
	add_child(_root)
	_root.add_child(UiTheme.dim_rect(0.64))

	var center := CenterContainer.new()
	center.name = "Center"
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.add_child(center)

	var panel := PanelContainer.new()
	panel.name = "Panel"
	panel.custom_minimum_size = Vector2(640.0, 0.0)
	panel.add_theme_stylebox_override("panel", UiTheme.panel_style(FRACTURE, Color(0.14, 0.08, 0.31, 0.985), 2, 30))
	center.add_child(panel)

	var column := VBoxContainer.new()
	column.name = "Column"
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", 14)
	panel.add_child(column)

	_title = UiTheme.label("VICTORY", 68, VOLT, true, 10)
	_title.name = "Title"
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(_title)

	_subtitle = UiTheme.label("", 20, PAPER)
	_subtitle.name = "Subtitle"
	_subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_subtitle)

	_stats = UiTheme.label("", 16, FRACTURE, false, 4)
	_stats.name = "Stats"
	_stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_stats.add_theme_font_override("font", UiTheme.bold_font())
	_stats.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_stats)

	_rewards = UiTheme.label("", 15, PAPER, false, 4)
	_rewards.name = "Rewards"
	_rewards.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_rewards.add_theme_font_override("font", UiTheme.bold_font())
	_rewards.add_theme_color_override("font_color", FRACTURE)
	_rewards.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_rewards)

	var spacer := Control.new()
	spacer.name = "Spacer"
	spacer.custom_minimum_size = Vector2(0.0, 8.0)
	column.add_child(spacer)

	_button = ShardButton.new()
	_button.name = "RunAgain"
	_button.configure("RUN AGAIN", "primary", VOLT, 34, Vector2(500.0, 88.0))
	_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(_button)
	_button.pressed.connect(_on_button_pressed)

	_daily_button = ShardButton.new()
	_daily_button.name = "DailyRift"
	_daily_button.configure("DAILY RIFT", "secondary", FRACTURE, 21, Vector2(440.0, 54.0))
	_daily_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(_daily_button)
	_daily_button.pressed.connect(_on_daily_pressed)

	_menu_button = ShardButton.new()
	_menu_button.name = "MainMenu"
	_menu_button.configure("MAIN MENU", "ghost", FRACTURE, 18, Vector2(360.0, 46.0))
	_menu_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(_menu_button)
	_menu_button.pressed.connect(_on_menu_pressed)
