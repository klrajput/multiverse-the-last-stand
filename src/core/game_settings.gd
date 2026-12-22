class_name GameSettings
extends RefCounted
## In-memory runtime settings (T10): volume, look sensitivity, graphics preset,
## break reminder and camera shake. Defaults come from data/settings.json; the
## versioned local save arrives in T11.

const SETTINGS_DATA_PATH: String = "res://data/settings.json"
const GRAPHICS_DATA_PATH: String = "res://data/graphics.json"
const GRAPHICS_PRESETS: Array[String] = ["low", "medium", "high"]

static var camera_shake_scale: float = 1.0
static var master_volume: float = 0.8
static var look_sensitivity: float = 1.0
static var graphics_preset: String = "high"
static var break_reminder_enabled: bool = true
static var break_reminder_minutes: float = 60.0
static var _loaded: bool = false
static var _graphics_cache: Dictionary = {}


static func ensure_defaults() -> void:
	if not _loaded:
		reset_defaults()


static func reset_defaults() -> void:
	var data: Dictionary = {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(SETTINGS_DATA_PATH))
	if parsed is Dictionary:
		data = parsed
	camera_shake_scale = clampf(float(data.get("camera_shake_scale", 1.0)), 0.0, 1.0)
	master_volume = clampf(float(data.get("master_volume", 0.8)), 0.0, 1.0)
	look_sensitivity = clampf(float(data.get("look_sensitivity", 1.0)), 0.25, 2.0)
	graphics_preset = String(data.get("graphics_preset", "high"))
	if not GRAPHICS_PRESETS.has(graphics_preset):
		graphics_preset = "high"
	if OS.has_feature("mobile"):
		# Phones start on the balanced preset; a saved profile still wins later.
		var mobile_default: String = String(graphics_data().get("mobile_default_preset", "medium"))
		if GRAPHICS_PRESETS.has(mobile_default):
			graphics_preset = mobile_default
	break_reminder_enabled = bool(data.get("break_reminder_enabled", true))
	break_reminder_minutes = maxf(float(data.get("break_reminder_minutes", 60.0)), 0.01)
	_loaded = true


static func graphics_data() -> Dictionary:
	if _graphics_cache.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(GRAPHICS_DATA_PATH))
		if parsed is Dictionary:
			_graphics_cache = parsed
	return _graphics_cache


static func preset_config(preset: String) -> Dictionary:
	var presets: Dictionary = graphics_data().get("presets", {})
	var config: Variant = presets.get(preset, presets.get("high", {}))
	return config as Dictionary if config is Dictionary else {}


static func fps_config() -> Dictionary:
	var config: Variant = graphics_data().get("fps_counter", {})
	return config as Dictionary if config is Dictionary else {}
