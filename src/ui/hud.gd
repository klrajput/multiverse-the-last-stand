class_name Hud
extends CanvasLayer
## Minimal HUD: player + dummy health bars, ultimate charge, ability cooldown row
## and floating damage numbers. Full UI/theme arrives in T10.

const FEEL_DATA_PATH: String = "res://data/feel.json"
const VOID: Color = Color(0.105882, 0.0588235, 0.231373, 1.0)
const PAPER: Color = Color(0.968627, 0.956863, 1.0, 1.0)
const VOLT: Color = Color(1.0, 0.898039, 0.0, 1.0)
const TITAN: Color = Color(1.0, 0.419608, 0.101961, 1.0)
const FRACTURE: Color = Color(0.0980392, 0.941176, 0.847059, 1.0)
const DIM: Color = Color(0.62, 0.58, 0.78, 1.0)
const ABILITY_SLOTS: Array[String] = ["basic", "special", "defensive", "ultimate"]
const BAR_WIDTH: float = 280.0
const BAR_MARGIN: float = 24.0
const BAR_TOP: float = 40.0
const BAR_HEIGHT: float = 26.0

var _feel: Dictionary = {}
var _hero: Hero
var _dummy: TrainingDummy
var _survival: SurvivalMode
var _camera: Camera3D
var _player_bar: ProgressBar
var _ult_bar: ProgressBar
var _dummy_bar: ProgressBar
var _player_label: Label
var _dummy_label: Label
var _wave_label: Label
var _hostile_label: Label
var _ability_labels: Dictionary = {}
var _numbers: Array[Dictionary] = []
var _boss: Node
var _boss_bar: BossBar
var _pause_button: ShardButton
var _ability_row: HBoxContainer
var _hint_label: Label
var _fps_label: Label
var _fps_timer: float = 0.0
var _fps_value: int = 0
var _fps_config: Dictionary = {}
var _touch_mode: bool = false
var _collection_available: bool = true
var _player_text_cache: String = ""
var _dummy_text_cache: String = ""
var _wave_text_cache: String = ""
var _hostile_text_cache: String = ""
var _ability_text_cache: Dictionary = {}
var _ability_color_cache: Dictionary = {}


signal pause_requested


func _ready() -> void:
	layer = 5
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(FEEL_DATA_PATH))
	if parsed is Dictionary:
		_feel = parsed
	_build()
	EventBus.instance.damage_dealt.connect(_on_damage_dealt)
	EventBus.instance.boss_spawned.connect(_on_boss_spawned)
	EventBus.instance.boss_phase_changed.connect(_on_boss_phase_changed)
	EventBus.instance.boss_defeated.connect(_on_boss_defeated)
	EventBus.instance.game_restarted.connect(_on_run_reset)
	EventBus.instance.game_finished.connect(_on_game_finished)


func bind(hero: Hero, dummy: TrainingDummy, camera: Camera3D) -> void:
	_hero = hero
	_dummy = dummy
	_camera = camera
	if _dummy == null:
		if _dummy_bar != null:
			_dummy_bar.visible = false
		if _dummy_label != null:
			_dummy_label.visible = false


func set_survival(mode: SurvivalMode) -> void:
	_survival = mode


func set_collection_available(enabled: bool) -> void:
	_collection_available = enabled
	if _hint_label != null:
		_hint_label.text = "Tab · COLLECTION    Esc · PAUSE" if enabled else "Esc · PAUSE"


func is_collection_available() -> bool:
	return _collection_available


func set_touch_mode(enabled: bool) -> void:
	_touch_mode = enabled
	if _ability_row != null:
		_ability_row.visible = not enabled
	if _hint_label != null:
		_hint_label.visible = not enabled


func is_touch_mode() -> bool:
	return _touch_mode


func get_fps_text() -> String:
	return _fps_label.text if _fps_label != null else ""


func get_fps_value() -> int:
	return _fps_value


func get_fps_label() -> Label:
	return _fps_label


func get_bar_value(which: String) -> float:
	if which == "player" and _player_bar != null:
		return _player_bar.value
	if which == "dummy" and _dummy_bar != null:
		return _dummy_bar.value
	return 0.0


func get_ultimate_bar_value() -> float:
	if _ult_bar != null:
		return _ult_bar.value
	return 0.0


func get_ability_text(slot: String) -> String:
	if _ability_labels.has(slot):
		return (_ability_labels[slot] as Label).text
	return ""


func get_boss_bar() -> BossBar:
	return _boss_bar


func is_boss_bar_visible() -> bool:
	return _boss_bar != null and _boss_bar.is_shown()


func _on_boss_spawned(boss: Node) -> void:
	_boss = boss
	if _boss_bar != null and _boss != null and is_instance_valid(_boss):
		_boss_bar.show_boss(String(_boss.get_boss_name()))
		_update_boss_bar()


func _on_boss_phase_changed(_phase: int) -> void:
	if _boss_bar != null:
		_boss_bar.flash_phase()
	_update_boss_bar()


func _on_boss_defeated() -> void:
	_boss = null
	if _boss_bar != null:
		_boss_bar.hide_boss()


func _on_run_reset() -> void:
	_on_boss_defeated()


func _on_game_finished(_victory: bool) -> void:
	_on_boss_defeated()


func _update_boss_bar() -> void:
	if _boss == null or not is_instance_valid(_boss) or _boss_bar == null:
		return
	if not _boss.has_method("get_health"):
		return
	var boss_health: Health = _boss.get_health()
	if boss_health == null:
		return
	_boss_bar.update_boss(
		boss_health.current_hp,
		boss_health.max_hp,
		int(_boss.get_phase()),
		int(_boss.get_phase_count()),
		String(_boss.get_phase_name()),
		_boss.get_phase_color() as Color,
		bool(_boss.is_enraged()),
		_boss.get_phase_thresholds()
	)


func _process(delta: float) -> void:
	if _hero != null and is_instance_valid(_hero):
		var hero_health: Health = _hero.get_health()
		if hero_health != null:
			_player_bar.max_value = hero_health.max_hp
			_player_bar.value = hero_health.current_hp
			var player_text: String = "%s  HP %d / %d" % [_hero.get_display_name().to_upper(), ceili(hero_health.current_hp), ceili(hero_health.max_hp)]
			if player_text != _player_text_cache:
				_player_text_cache = player_text
				_player_label.text = player_text
		_update_abilities()
	if _dummy != null and is_instance_valid(_dummy):
		_dummy_bar.visible = true
		_dummy_label.visible = true
		var dummy_health: Health = _dummy.get_health()
		if dummy_health != null:
			_dummy_bar.max_value = dummy_health.max_hp
			_dummy_bar.value = dummy_health.current_hp
			var dummy_text: String
			if dummy_health.is_dead:
				dummy_text = "TRAINING DUMMY - RESPAWNING"
			else:
				dummy_text = "TRAINING DUMMY %d / %d" % [ceili(dummy_health.current_hp), ceili(dummy_health.max_hp)]
			if dummy_text != _dummy_text_cache:
				_dummy_text_cache = dummy_text
				_dummy_label.text = dummy_text
	else:
		_dummy_bar.visible = false
		_dummy_label.visible = false
	if _survival != null and is_instance_valid(_survival):
		_wave_label.visible = true
		_hostile_label.visible = true
		var wave_text: String
		if _survival.is_boss_phase():
			wave_text = "DAILY · FINAL BOSS" if _survival.is_daily() else "FINAL BOSS"
		elif _survival.is_daily():
			wave_text = "DAILY · WAVE %d / %d" % [_survival.get_wave_number(), _survival.get_wave_total()]
		else:
			wave_text = "WAVE %d / %d" % [_survival.get_wave_number(), _survival.get_wave_total()]
		if wave_text != _wave_text_cache:
			_wave_text_cache = wave_text
			_wave_label.text = wave_text
		var hostile_text: String = _survival.get_phase_text()
		if hostile_text != _hostile_text_cache:
			_hostile_text_cache = hostile_text
			_hostile_label.text = hostile_text
	else:
		_wave_label.visible = false
		_hostile_label.visible = false
	_update_boss_bar()
	_update_numbers(delta)
	_update_fps(delta)


func _update_fps(delta: float) -> void:
	if _fps_label == null:
		return
	_fps_timer += delta
	var interval: float = maxf(float(_fps_config.get("update_interval", 0.25)), 0.05)
	if _fps_timer < interval:
		return
	_fps_timer = 0.0
	_fps_value = int(round(Engine.get_frames_per_second()))
	_fps_label.text = "%d FPS" % _fps_value
	var warning: int = int(_fps_config.get("warning_fps", 27))
	_fps_label.add_theme_color_override("font_color", TITAN if _fps_value > 0 and _fps_value < warning else FRACTURE)


func _update_abilities() -> void:
	if _ult_bar != null:
		_ult_bar.value = _hero.get_ultimate_charge_ratio() * 100.0
	for slot in ABILITY_SLOTS:
		if not _ability_labels.has(slot):
			continue
		var ability: Ability = _hero.get_ability(slot)
		if ability == null:
			continue
		var label: Label = _ability_labels[slot]
		var key: String = String(ability.config.get("key", slot))
		var display_name: String = String(ability.config.get("name", slot)).to_upper()
		var state: String
		if ability.cooldown.remaining > 0.0:
			state = "%.1fs" % ability.cooldown.remaining
		elif slot == "ultimate" and not _hero.is_ultimate_charged():
			state = "%d%%" % int(round(_hero.get_ultimate_charge_ratio() * 100.0))
		else:
			state = "READY"
		var ability_text: String = "%s %s · %s" % [key, display_name, state]
		if String(_ability_text_cache.get(slot, "")) != ability_text:
			_ability_text_cache[slot] = ability_text
			label.text = ability_text
		var ready_color: Color = PAPER if ability.is_ready() else DIM
		if not _ability_color_cache.has(slot) or _ability_color_cache[slot] != ready_color:
			_ability_color_cache[slot] = ready_color
			label.add_theme_color_override("font_color", ready_color)


func _on_damage_dealt(target: Node, amount: float, info: Dictionary) -> void:
	if _camera == null or not is_instance_valid(_camera) or _feel.is_empty():
		return
	var world_position: Vector3 = Vector3.ZERO
	if target is Node3D and is_instance_valid(target):
		world_position = (target as Node3D).global_position + Vector3(0.0, 2.1, 0.0)
	elif info.has("position"):
		world_position = info["position"] + Vector3(0.0, 2.1, 0.0)
	var label := Label.new()
	var is_crit: bool = bool(info.get("crit", false))
	label.text = str(int(round(amount)))
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var base_font: int = int(_feel["damage_number_font_size"])
	label.add_theme_font_size_override("font_size", int(round(float(base_font) * (1.45 if is_crit else 1.0))))
	if is_crit:
		label.add_theme_color_override("font_color", VOLT)
	else:
		label.add_theme_color_override("font_color", Color.from_string(String(_feel["damage_number_color"]), PAPER))
	label.add_theme_color_override("font_outline_color", VOID)
	label.add_theme_constant_override("outline_size", 8 if not is_crit else 10)
	add_child(label)
	_numbers.append({
		"label": label,
		"world_position": world_position,
		"age": 0.0,
		"lifetime": float(_feel["damage_number_lifetime"]),
		"rise": float(_feel["damage_number_rise"]),
	})


func _update_numbers(delta: float) -> void:
	if _camera == null or not is_instance_valid(_camera):
		return
	var index: int = _numbers.size() - 1
	while index >= 0:
		var entry: Dictionary = _numbers[index]
		var age: float = float(entry["age"]) + delta
		entry["age"] = age
		var lifetime: float = float(entry["lifetime"])
		if age >= lifetime:
			(entry["label"] as Label).queue_free()
			_numbers.remove_at(index)
		else:
			var t: float = age / lifetime
			var world_position: Vector3 = entry["world_position"] + Vector3(0.0, float(entry["rise"]) * t, 0.0)
			var screen_position: Vector2 = _camera.unproject_position(world_position)
			var label: Label = entry["label"]
			label.position = screen_position - Vector2(14.0, 20.0)
			label.modulate.a = 1.0 - t * t
		index -= 1


func _build() -> void:
	var root := Control.new()
	root.name = "Root"
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.theme = UiTheme.get_theme()
	add_child(root)

	_player_bar = _make_bar("PlayerBar", VOLT, false)
	root.add_child(_player_bar)
	_player_label = _make_label("PlayerLabel", "HP 100 / 100", false, 12.0)
	_player_label.add_theme_font_override("font", UiTheme.bold_font())
	root.add_child(_player_label)

	_ult_bar = _make_bar("UltBar", FRACTURE, false)
	_ult_bar.max_value = 100.0
	_ult_bar.offset_top = BAR_TOP + BAR_HEIGHT + 8.0
	_ult_bar.offset_bottom = BAR_TOP + BAR_HEIGHT + 8.0 + 10.0
	root.add_child(_ult_bar)

	_dummy_bar = _make_bar("DummyBar", TITAN, true)
	root.add_child(_dummy_bar)
	_dummy_label = _make_label("DummyLabel", "TRAINING DUMMY", true, 12.0)
	root.add_child(_dummy_label)

	_wave_label = _make_label("WaveLabel", "WAVE 1 / 5", true, 12.0)
	_wave_label.add_theme_font_size_override("font_size", 22)
	_wave_label.add_theme_font_override("font", UiTheme.bold_font())
	_wave_label.visible = false
	root.add_child(_wave_label)
	_hostile_label = _make_label("HostileLabel", "", true, 42.0)
	_hostile_label.visible = false
	root.add_child(_hostile_label)

	var row := HBoxContainer.new()
	row.name = "AbilityRow"
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.anchor_left = 0.5
	row.anchor_right = 0.5
	row.anchor_top = 1.0
	row.anchor_bottom = 1.0
	row.offset_left = -420.0
	row.offset_right = 420.0
	row.offset_top = -62.0
	row.offset_bottom = -24.0
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 16)
	root.add_child(row)
	_ability_row = row
	for slot in ABILITY_SLOTS:
		var label := Label.new()
		label.name = "Ability_" + slot
		label.text = slot
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		label.add_theme_color_override("font_color", PAPER)
		label.add_theme_color_override("font_outline_color", VOID)
		label.add_theme_constant_override("outline_size", 6)
		label.add_theme_font_size_override("font_size", 15)
		label.add_theme_font_override("font", UiTheme.bold_font())
		row.add_child(label)
		_ability_labels[slot] = label

	var hint := Label.new()
	hint.name = "PauseHint"
	hint.text = "Tab · COLLECTION    Esc · PAUSE"
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint.add_theme_color_override("font_color", DIM)
	hint.add_theme_color_override("font_outline_color", VOID)
	hint.add_theme_constant_override("outline_size", 5)
	hint.add_theme_font_size_override("font_size", 14)
	hint.anchor_left = 1.0
	hint.anchor_right = 1.0
	hint.anchor_top = 1.0
	hint.anchor_bottom = 1.0
	hint.offset_left = -360.0
	hint.offset_right = -BAR_MARGIN
	hint.offset_top = -92.0
	hint.offset_bottom = -68.0
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	root.add_child(hint)
	_hint_label = hint

	_boss_bar = BossBar.new()
	_boss_bar.name = "BossBar"
	root.add_child(_boss_bar)

	_pause_button = ShardButton.new()
	_pause_button.name = "PauseButton"
	_pause_button.configure("PAUSE", "ghost", FRACTURE, 15, Vector2(112.0, 38.0))
	_pause_button.anchor_left = 1.0
	_pause_button.anchor_right = 1.0
	_pause_button.offset_left = -136.0
	_pause_button.offset_right = -24.0
	_pause_button.offset_top = 78.0
	_pause_button.offset_bottom = 116.0
	_pause_button.tooltip_text = "Pause (Esc)"
	root.add_child(_pause_button)
	_pause_button.pressed.connect(func() -> void: pause_requested.emit())

	_fps_config = GameSettings.fps_config()
	_fps_label = Label.new()
	_fps_label.name = "FpsLabel"
	_fps_label.text = "0 FPS"
	_fps_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fps_label.add_theme_color_override("font_color", FRACTURE)
	_fps_label.add_theme_color_override("font_outline_color", VOID)
	_fps_label.add_theme_constant_override("outline_size", 5)
	_fps_label.add_theme_font_size_override("font_size", 14)
	_fps_label.add_theme_font_override("font", UiTheme.bold_font())
	_fps_label.anchor_left = 1.0
	_fps_label.anchor_right = 1.0
	_fps_label.offset_left = -268.0
	_fps_label.offset_right = -148.0
	_fps_label.offset_top = 86.0
	_fps_label.offset_bottom = 108.0
	_fps_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_fps_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	root.add_child(_fps_label)


func _make_bar(node_name: String, fill_color: Color, right_anchored: bool) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.name = node_name
	bar.show_percentage = false
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if right_anchored:
		bar.anchor_left = 1.0
		bar.anchor_right = 1.0
		bar.offset_left = -(BAR_WIDTH + BAR_MARGIN)
		bar.offset_right = -BAR_MARGIN
	else:
		bar.offset_left = BAR_MARGIN
		bar.offset_right = BAR_MARGIN + BAR_WIDTH
	bar.offset_top = BAR_TOP
	bar.offset_bottom = BAR_TOP + BAR_HEIGHT
	bar.add_theme_stylebox_override("background", _box(VOID, PAPER, 2))
	bar.add_theme_stylebox_override("fill", _box(fill_color, fill_color, 2))
	return bar


func _make_label(node_name: String, text: String, right_anchored: bool, top: float) -> Label:
	var label := Label.new()
	label.name = node_name
	label.text = text
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_color_override("font_color", PAPER)
	label.add_theme_color_override("font_outline_color", VOID)
	label.add_theme_constant_override("outline_size", 6)
	label.add_theme_font_size_override("font_size", 18)
	if right_anchored:
		label.anchor_left = 1.0
		label.anchor_right = 1.0
		label.offset_left = -(BAR_WIDTH + BAR_MARGIN)
		label.offset_right = -BAR_MARGIN
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	else:
		label.offset_left = BAR_MARGIN
		label.offset_right = BAR_MARGIN + BAR_WIDTH
	label.offset_top = top
	label.offset_bottom = top + 26.0
	return label


func _box(fill_color: Color, border_color: Color, border_width: int) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill_color
	box.border_color = border_color
	box.set_border_width_all(border_width)
	box.set_corner_radius_all(4)
	return box
