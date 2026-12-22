class_name SaveSystem
extends RefCounted
## T11 versioned local save: user://save.json (JSON with a version number), atomic
## write via temp + rename, corrupt-file backup/fallback and simple migrations.
## Save path is configurable so tests never touch the player's real profile.

const CURRENT_VERSION: int = 1
const DEFAULT_SAVE_PATH: String = "user://save.json"
const HEROES: Array[String] = ["volt", "titan", "phantom"]

static var save_path: String = DEFAULT_SAVE_PATH


static func default_data() -> Dictionary:
	return {
		"version": CURRENT_VERSION,
		"player": {"xp": 0},
		"credits": 0,
		"mastery": {"volt": {"xp": 0}, "titan": {"xp": 0}, "phantom": {"xp": 0}},
		"collection": {"upgrades": [], "fusions": []},
		"daily": {"bests": {}},
		"missions": {"date": "", "ids": [], "progress": {}, "completed": []},
		"totals": {"runs": 0, "wins": 0, "bosses": 0, "kills": 0, "best_wave": 0, "upgrades_picked": 0, "ultimates": 0},
		"settings": default_settings(),
	}


static func default_settings() -> Dictionary:
	return {
		"master_volume": 0.8,
		"look_sensitivity": 1.0,
		"camera_shake_scale": 1.0,
		"graphics_preset": "high",
		"break_reminder_enabled": true,
		"break_reminder_minutes": 60.0,
	}


static func load_data() -> Dictionary:
	if not FileAccess.file_exists(save_path):
		return default_data()
	var file := FileAccess.open(save_path, FileAccess.READ)
	if file == null:
		return default_data()
	var text: String = file.get_as_text()
	file.close()
	var json := JSON.new()
	if json.parse(text) != OK or not (json.data is Dictionary):
		_backup_corrupt()
		return default_data()
	var loaded: Dictionary = json.data
	var version: int = int(loaded.get("version", 0))
	if version > CURRENT_VERSION:
		_backup_corrupt()
		return default_data()
	if version < CURRENT_VERSION:
		loaded = _migrate(loaded, version)
	return _normalize(loaded)


static func save_data(data: Dictionary) -> bool:
	var to_write: Dictionary = _normalize(data)
	to_write["version"] = CURRENT_VERSION
	var absolute_target: String = ProjectSettings.globalize_path(save_path)
	var absolute_dir: String = absolute_target.get_base_dir()
	if absolute_dir != "" and not DirAccess.dir_exists_absolute(absolute_dir):
		DirAccess.make_dir_recursive_absolute(absolute_dir)
	var temp_path: String = absolute_target + ".tmp"
	var file := FileAccess.open(temp_path, FileAccess.WRITE)
	if file == null:
		return _write_direct(absolute_target, to_write)
	file.store_string(JSON.stringify(to_write, "\t"))
	file.close()
	var rename_error: int = DirAccess.rename_absolute(temp_path, absolute_target)
	if rename_error != OK:
		DirAccess.remove_absolute(temp_path)
		return _write_direct(absolute_target, to_write)
	return true


static func delete_save() -> void:
	var absolute_target: String = ProjectSettings.globalize_path(save_path)
	if FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(absolute_target)
	var temp_path: String = absolute_target + ".tmp"
	if FileAccess.file_exists(temp_path):
		DirAccess.remove_absolute(temp_path)


static func get_file_version() -> int:
	if not FileAccess.file_exists(save_path):
		return 0
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(save_path)) != OK or not (json.data is Dictionary):
		return 0
	return int((json.data as Dictionary).get("version", 0))


static func _write_direct(absolute_target: String, data: Dictionary) -> bool:
	var file := FileAccess.open(absolute_target, FileAccess.WRITE)
	if file == null:
		push_error("save_system: cannot write " + absolute_target)
		return false
	file.store_string(JSON.stringify(data, "\t"))
	file.close()
	return true


static func _backup_corrupt() -> void:
	var absolute_target: String = ProjectSettings.globalize_path(save_path)
	if not FileAccess.file_exists(absolute_target):
		return
	var backup: String = absolute_target + ".bak"
	if FileAccess.file_exists(backup):
		DirAccess.remove_absolute(backup)
	DirAccess.rename_absolute(absolute_target, backup)


static func _migrate(data: Dictionary, from_version: int) -> Dictionary:
	var migrated: Dictionary = data.duplicate(true)
	if from_version < 1:
		# v0 legacy flat shape -> v1 profile shape.
		var result: Dictionary = default_data()
		result["player"]["xp"] = maxi(0, int(migrated.get("xp", migrated.get("player_xp", 0))))
		result["credits"] = maxi(0, int(migrated.get("credits", 0)))
		var old_mastery: Variant = migrated.get("mastery", {})
		if old_mastery is Dictionary:
			for hero: String in HEROES:
				var entry: Variant = (old_mastery as Dictionary).get(hero, null)
				if entry is Dictionary:
					result["mastery"][hero]["xp"] = maxi(0, int((entry as Dictionary).get("xp", 0)))
				elif entry is float or entry is int:
					result["mastery"][hero]["xp"] = maxi(0, int(entry))
		var old_daily: Variant = migrated.get("daily", {})
		if old_daily is Dictionary:
			var bests: Variant = (old_daily as Dictionary).get("bests", old_daily)
			if bests is Dictionary:
				for key in (bests as Dictionary):
					var entry: Variant = (bests as Dictionary)[key]
					if entry is Dictionary:
						result["daily"]["bests"][str(key)] = {
							"wave": maxi(0, int((entry as Dictionary).get("wave", 0))),
							"victory": bool((entry as Dictionary).get("victory", false)),
						}
		result["version"] = CURRENT_VERSION
		migrated = result
	migrated["version"] = CURRENT_VERSION
	return migrated


static func _normalize(data: Dictionary) -> Dictionary:
	var result: Dictionary = default_data()
	result["version"] = CURRENT_VERSION
	var player: Variant = data.get("player", {})
	if player is Dictionary:
		result["player"]["xp"] = maxi(0, int((player as Dictionary).get("xp", 0)))
	result["credits"] = maxi(0, int(data.get("credits", 0)))
	var mastery: Variant = data.get("mastery", {})
	if mastery is Dictionary:
		for hero: String in HEROES:
			var entry: Variant = (mastery as Dictionary).get(hero, null)
			if entry is Dictionary:
				result["mastery"][hero]["xp"] = maxi(0, int((entry as Dictionary).get("xp", 0)))
	var collection: Variant = data.get("collection", {})
	if collection is Dictionary:
		for key in ["upgrades", "fusions"]:
			var arr: Variant = (collection as Dictionary).get(key, [])
			if arr is Array:
				for value in arr:
					var text: String = str(value)
					if text != "" and not (result["collection"][key] as Array).has(text):
						(result["collection"][key] as Array).append(text)
	var daily: Variant = data.get("daily", {})
	if daily is Dictionary:
		var bests: Variant = (daily as Dictionary).get("bests", {})
		if bests is Dictionary:
			for key in (bests as Dictionary):
				var entry: Variant = (bests as Dictionary)[key]
				if entry is Dictionary:
					result["daily"]["bests"][str(key)] = {
						"wave": maxi(0, int((entry as Dictionary).get("wave", 0))),
						"victory": bool((entry as Dictionary).get("victory", false)),
					}
	var missions: Variant = data.get("missions", {})
	if missions is Dictionary:
		var m: Dictionary = missions
		result["missions"]["date"] = str(m.get("date", ""))
		for key in ["ids", "completed"]:
			var arr: Variant = m.get(key, [])
			if arr is Array:
				for value in arr:
					var text: String = str(value)
					if text != "" and not (result["missions"][key] as Array).has(text):
						(result["missions"][key] as Array).append(text)
		var progress: Variant = m.get("progress", {})
		if progress is Dictionary:
			for key in (progress as Dictionary):
				result["missions"]["progress"][str(key)] = maxi(0, int((progress as Dictionary)[key]))
	var totals: Variant = data.get("totals", {})
	if totals is Dictionary:
		for key in ["runs", "wins", "bosses", "kills", "best_wave", "upgrades_picked", "ultimates"]:
			result["totals"][key] = maxi(0, int((totals as Dictionary).get(key, 0)))
	var settings: Variant = data.get("settings", {})
	if settings is Dictionary:
		var loaded_settings: Dictionary = settings
		result["settings"]["master_volume"] = clampf(float(loaded_settings.get("master_volume", 0.8)), 0.0, 1.0)
		result["settings"]["look_sensitivity"] = clampf(float(loaded_settings.get("look_sensitivity", 1.0)), 0.25, 2.0)
		result["settings"]["camera_shake_scale"] = clampf(float(loaded_settings.get("camera_shake_scale", 1.0)), 0.0, 1.0)
		var preset: String = String(loaded_settings.get("graphics_preset", "high"))
		if not ["low", "medium", "high"].has(preset):
			preset = "high"
		result["settings"]["graphics_preset"] = preset
		result["settings"]["break_reminder_enabled"] = bool(loaded_settings.get("break_reminder_enabled", true))
		result["settings"]["break_reminder_minutes"] = maxf(float(loaded_settings.get("break_reminder_minutes", 60.0)), 0.01)
	return result
