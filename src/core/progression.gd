class_name Progression
extends RefCounted
## T11 progression: player XP + level, credits, 5 mastery levels per hero,
## persistent upgrade/fusion collection, daily missions and Daily Rift bests.
## Everything is saved through SaveSystem (versioned local save).

const PROGRESSION_DATA_PATH: String = "res://data/progression.json"
const HERO_ORDER: Array[String] = ["volt", "titan", "phantom"]

static var instance: Progression = Progression.new()

var _config: Dictionary = {}
var _data: Dictionary = {}
var _loaded: bool = false
var _dirty: bool = false
var _date_override: int = 0


func setup() -> void:
	_config = _load_config()
	_data = SaveSystem.load_data()
	_loaded = true
	_dirty = false
	# An explicit pin_date() survives setup()/reload() so tests and the daily
	# facade can pin a day even after a reopen; the game never pins a date.
	ensure_daily()
	apply_saved_settings()


func pin_date(date_key: int) -> void:
	_date_override = date_key


func clear_date_pin() -> void:
	_date_override = 0


func ensure_loaded() -> void:
	if not _loaded:
		setup()


func reload() -> void:
	setup()


func reset_profile() -> void:
	_config = _load_config()
	_data = SaveSystem.default_data()
	_loaded = true
	_dirty = false
	ensure_daily()
	save()


func save() -> bool:
	var saved: bool = SaveSystem.save_data(_data)
	_dirty = false
	return saved


func get_config() -> Dictionary:
	if _config.is_empty():
		_config = _load_config()
	return _config


# ------------------------------- persisted settings -------------------------------


func get_saved_settings() -> Dictionary:
	ensure_loaded()
	return (_data["settings"] as Dictionary).duplicate()


func apply_saved_settings() -> void:
	ensure_loaded()
	var saved: Dictionary = _data.get("settings", {})
	GameSettings.master_volume = clampf(float(saved.get("master_volume", 0.8)), 0.0, 1.0)
	GameSettings.look_sensitivity = clampf(float(saved.get("look_sensitivity", 1.0)), 0.25, 2.0)
	GameSettings.camera_shake_scale = clampf(float(saved.get("camera_shake_scale", 1.0)), 0.0, 1.0)
	var preset: String = String(saved.get("graphics_preset", "high"))
	if not GameSettings.GRAPHICS_PRESETS.has(preset):
		preset = "high"
	GameSettings.graphics_preset = preset
	GameSettings.break_reminder_enabled = bool(saved.get("break_reminder_enabled", true))
	GameSettings.break_reminder_minutes = maxf(float(saved.get("break_reminder_minutes", 60.0)), 0.01)


func save_settings() -> bool:
	ensure_loaded()
	if not _data.has("settings") or not (_data["settings"] is Dictionary):
		_data["settings"] = SaveSystem.default_settings()
	var settings: Dictionary = _data["settings"]
	settings["master_volume"] = clampf(GameSettings.master_volume, 0.0, 1.0)
	settings["look_sensitivity"] = clampf(GameSettings.look_sensitivity, 0.25, 2.0)
	settings["camera_shake_scale"] = clampf(GameSettings.camera_shake_scale, 0.0, 1.0)
	settings["graphics_preset"] = GameSettings.graphics_preset if GameSettings.GRAPHICS_PRESETS.has(GameSettings.graphics_preset) else "high"
	settings["break_reminder_enabled"] = GameSettings.break_reminder_enabled
	settings["break_reminder_minutes"] = maxf(GameSettings.break_reminder_minutes, 0.01)
	return save()


# ------------------------------- player level & credits -------------------------------


func get_player_xp() -> int:
	ensure_loaded()
	return int(_data["player"]["xp"])


func get_credits() -> int:
	ensure_loaded()
	return int(_data["credits"])


func get_level_thresholds() -> Array[int]:
	var config: Dictionary = get_config().get("player", {})
	var base: float = float(config.get("xp_base", 100.0))
	var growth: float = float(config.get("xp_growth", 1.4))
	var max_level: int = maxi(int(config.get("max_level", 30)), 1)
	var thresholds: Array[int] = [0]
	var total: int = 0
	var need: float = base
	for _level in range(1, max_level):
		total += int(round(need))
		thresholds.append(total)
		need *= growth
	return thresholds


func get_player_level() -> int:
	return int(get_player_progress()["level"])


func level_for_xp(xp: int) -> int:
	var thresholds: Array[int] = get_level_thresholds()
	var level: int = 1
	for index in range(1, thresholds.size()):
		if xp >= thresholds[index]:
			level = index + 1
		else:
			break
	return level


func get_player_progress() -> Dictionary:
	var thresholds: Array[int] = get_level_thresholds()
	var xp: int = get_player_xp()
	var level: int = level_for_xp(xp)
	var max_level: int = thresholds.size()
	var current: int = thresholds[level - 1]
	var maxed: bool = level >= max_level
	var next_threshold: int = 0 if maxed else thresholds[level]
	var xp_needed: int = 0 if maxed else next_threshold - current
	return {
		"level": level,
		"max_level": max_level,
		"xp": xp,
		"current_threshold": current,
		"next_threshold": next_threshold,
		"xp_into_level": xp - current,
		"xp_needed": xp_needed,
		"ratio": 1.0 if maxed else clampf(float(xp - current) / maxf(float(xp_needed), 1.0), 0.0, 1.0),
		"maxed": maxed,
	}


# ------------------------------- hero mastery (5 levels) -------------------------------


func get_mastery_thresholds() -> Array:
	var mastery: Dictionary = get_config().get("mastery", {})
	return mastery.get("thresholds", [0, 120, 320, 620, 1000])


func get_mastery_titles() -> Array:
	var mastery: Dictionary = get_config().get("mastery", {})
	return mastery.get("titles", ["ROOKIE", "ADEPT", "VETERAN", "ELITE", "LEGEND"])


func get_hero_mastery_xp(hero_id: String) -> int:
	ensure_loaded()
	if not _data["mastery"].has(hero_id):
		_data["mastery"][hero_id] = {"xp": 0}
	return int((_data["mastery"][hero_id] as Dictionary).get("xp", 0))


func get_mastery(hero_id: String) -> Dictionary:
	var thresholds: Array = get_mastery_thresholds()
	var titles: Array = get_mastery_titles()
	var xp: int = get_hero_mastery_xp(hero_id)
	var level_index: int = 0
	for index in range(1, thresholds.size()):
		if xp >= int(thresholds[index]):
			level_index = index
		else:
			break
	var max_level: int = thresholds.size()
	var maxed: bool = level_index >= max_level - 1
	var current: int = int(thresholds[level_index])
	var next_threshold: int = 0 if maxed else int(thresholds[level_index + 1])
	var xp_needed: int = 0 if maxed else next_threshold - current
	var title: String = String(titles[clampi(level_index, 0, maxi(titles.size() - 1, 0))])
	var next_title: String = title if maxed else String(titles[clampi(level_index + 1, 0, maxi(titles.size() - 1, 0))])
	return {
		"hero": hero_id,
		"level": level_index + 1,
		"max_level": max_level,
		"title": title,
		"next_title": next_title,
		"xp": xp,
		"current_threshold": current,
		"next_threshold": next_threshold,
		"xp_into_level": xp - current,
		"xp_needed": xp_needed,
		"ratio": 1.0 if maxed else clampf(float(xp - current) / maxf(float(xp_needed), 1.0), 0.0, 1.0),
		"maxed": maxed,
	}


# ------------------------------- collection -------------------------------


func get_collected_upgrades() -> Array[String]:
	ensure_loaded()
	var result: Array[String] = []
	for id in _data["collection"]["upgrades"]:
		result.append(String(id))
	return result


func get_collected_fusions() -> Array[String]:
	ensure_loaded()
	var result: Array[String] = []
	for id in _data["collection"]["fusions"]:
		result.append(String(id))
	return result


func has_collected_upgrade(id: String) -> bool:
	return get_collected_upgrades().has(id)


func has_collected_fusion(id: String) -> bool:
	return get_collected_fusions().has(id)


# ------------------------------- daily bests -------------------------------


func record_daily_best(seed_value: int, victory: bool, wave_reached: int) -> bool:
	ensure_loaded()
	var bests: Dictionary = _data["daily"]["bests"]
	var key: String = str(seed_value)
	var previous: Dictionary = bests.get(key, {"wave": 0, "victory": false})
	var new_best: bool = victory and not bool(previous.get("victory", false))
	if wave_reached > int(previous.get("wave", 0)):
		new_best = true
	if victory or new_best:
		bests[key] = {
			"wave": maxi(wave_reached, int(previous.get("wave", 0))),
			"victory": victory or bool(previous.get("victory", false)),
		}
		save()
	return new_best


func get_daily_best(seed_value: int) -> Dictionary:
	ensure_loaded()
	var bests: Dictionary = _data["daily"]["bests"]
	return bests.get(str(seed_value), {"wave": 0, "victory": false})


func clear_daily_bests() -> void:
	ensure_loaded()
	_data["daily"]["bests"] = {}
	save()


# ------------------------------- daily missions -------------------------------


func today_key() -> int:
	var date: Dictionary = Time.get_date_dict_from_system()
	return int(date["year"]) * 10000 + int(date["month"]) * 100 + int(date["day"])


func missions_for_date(date_key: int) -> Array[String]:
	var config: Dictionary = get_config().get("daily_missions", {})
	var pool: Array = config.get("pool", [])
	var count: int = clampi(int(config.get("count", 3)), 0, pool.size())
	var ids: Array[String] = []
	for entry: Dictionary in pool:
		ids.append(String(entry["id"]))
	var rng := RandomNumberGenerator.new()
	rng.seed = date_key
	for i in range(ids.size() - 1, 0, -1):
		var j: int = rng.randi_range(0, i)
		var temporary: String = ids[i]
		ids[i] = ids[j]
		ids[j] = temporary
	var selected: Array[String] = []
	for i in count:
		selected.append(ids[i])
	return selected


func ensure_daily(date_key: int = 0, save_if_changed: bool = true) -> void:
	if _config.is_empty():
		_config = _load_config()
	if _data.is_empty():
		_data = SaveSystem.default_data()
	if date_key != 0:
		_date_override = date_key
	var today: int = _date_override if _date_override != 0 else today_key()
	var missions: Dictionary = _data["missions"]
	var existing_date: String = String(missions.get("date", ""))
	var existing_ids: Array = missions.get("ids", [])
	var pool_ids: Array[String] = _pool_ids()
	var valid: bool = existing_date == str(today) and existing_ids.size() > 0
	if valid:
		for id in existing_ids:
			if not pool_ids.has(String(id)):
				valid = false
				break
	if not valid:
		missions["date"] = str(today)
		missions["ids"] = missions_for_date(today)
		missions["progress"] = {}
		missions["completed"] = []
		_dirty = true
		if save_if_changed and _loaded:
			save()


func _pool_ids() -> Array[String]:
	var config: Dictionary = get_config().get("daily_missions", {})
	var ids: Array[String] = []
	for entry: Dictionary in config.get("pool", []):
		ids.append(String(entry["id"]))
	return ids


func get_missions() -> Array[Dictionary]:
	ensure_loaded()
	ensure_daily()
	var config: Dictionary = get_config().get("daily_missions", {})
	var pool: Dictionary = {}
	for entry: Dictionary in config.get("pool", []):
		pool[String(entry["id"])] = entry
	var missions: Dictionary = _data["missions"]
	var progress_map: Dictionary = missions.get("progress", {})
	var completed_ids: Array = missions.get("completed", [])
	var result: Array[Dictionary] = []
	for id in missions.get("ids", []):
		var mission_id: String = String(id)
		if not pool.has(mission_id):
			continue
		var definition: Dictionary = pool[mission_id]
		var target: int = int(definition.get("target", 1))
		var progress: int = mini(target, int(progress_map.get(mission_id, 0)))
		var completed: bool = completed_ids.has(mission_id) or progress >= target
		result.append({
			"id": mission_id,
			"name": String(definition.get("name", mission_id)),
			"metric": String(definition.get("metric", "")),
			"target": target,
			"progress": progress,
			"credits": int(definition.get("credits", 0)),
			"xp": int(definition.get("xp", 0)),
			"completed": completed,
		})
	return result


func get_missions_date() -> String:
	ensure_daily()
	return String(_data["missions"].get("date", ""))


func get_completed_mission_count() -> int:
	var count: int = 0
	for mission in get_missions():
		if bool(mission["completed"]):
			count += 1
	return count


func get_totals() -> Dictionary:
	ensure_loaded()
	return (_data["totals"] as Dictionary).duplicate()


# ------------------------------- run recording -------------------------------


func get_near_miss() -> String:
	ensure_loaded()
	var best_remaining: int = 999999999
	var best_text: String = ""
	for hero_id: String in HERO_ORDER:
		var mastery: Dictionary = get_mastery(hero_id)
		if bool(mastery["maxed"]):
			continue
		var remaining: int = int(mastery["next_threshold"]) - int(mastery["xp"])
		if remaining < best_remaining:
			best_remaining = remaining
			best_text = "%d XP to %s: %s" % [remaining, hero_id.to_upper(), String(mastery["next_title"])]
	for mission in get_missions():
		if bool(mission["completed"]):
			continue
		var remaining: int = int(mission["target"]) - int(mission["progress"])
		if remaining < best_remaining:
			best_remaining = remaining
			best_text = "%d to go: %s" % [remaining, String(mission["name"])]
	if best_text == "":
		return "All mastery and daily missions complete"
	return best_text


func record_run(summary: Dictionary) -> Dictionary:
	ensure_loaded()
	ensure_daily()
	var rewards_config: Dictionary = get_config().get("run_rewards", {})
	var victory: bool = bool(summary.get("victory", false))
	var hero_id: String = String(summary.get("hero", "volt"))
	var wave_reached: int = maxi(1, int(summary.get("wave_reached", 1)))
	var waves_cleared: int = maxi(0, int(summary.get("waves_cleared", maxi(wave_reached - 1, 0))))
	var kills: int = maxi(0, int(summary.get("kills", 0)))
	var boss: bool = bool(summary.get("boss", false))
	var upgrades: Array = summary.get("upgrades", [])
	var upgrades_picked: int = maxi(0, int(summary.get("upgrades_picked", upgrades.size())))
	var ultimates: int = maxi(0, int(summary.get("ultimates", 0)))
	var fusions: Array = summary.get("fusions", [])
	var run_xp: int = _reward_amount(rewards_config.get("xp", {}), victory, wave_reached, kills, boss, upgrades_picked, ultimates)
	var run_credits: int = _reward_amount(rewards_config.get("credits", {}), victory, wave_reached, kills, boss, upgrades_picked, ultimates)
	var mastery_gain: int = _reward_amount(rewards_config.get("mastery_xp", {}), victory, wave_reached, kills, boss, upgrades_picked, ultimates)
	var player_before: Dictionary = get_player_progress()
	var mastery_before: Dictionary = get_mastery(hero_id)
	var credits_before: int = get_credits()
	# Totals.
	var totals: Dictionary = _data["totals"]
	totals["runs"] = int(totals.get("runs", 0)) + 1
	if victory:
		totals["wins"] = int(totals.get("wins", 0)) + 1
	if boss:
		totals["bosses"] = int(totals.get("bosses", 0)) + 1
	totals["kills"] = int(totals.get("kills", 0)) + kills
	totals["best_wave"] = maxi(int(totals.get("best_wave", 0)), wave_reached)
	totals["upgrades_picked"] = int(totals.get("upgrades_picked", 0)) + upgrades_picked
	totals["ultimates"] = int(totals.get("ultimates", 0)) + ultimates
	# Collection (ever owned / ever fused).
	_collect(_data["collection"]["upgrades"], upgrades)
	_collect(_data["collection"]["fusions"], fusions)
	# Run XP, credits and mastery XP.
	_data["player"]["xp"] = get_player_xp() + run_xp
	_data["credits"] = get_credits() + run_credits
	if not _data["mastery"].has(hero_id):
		_data["mastery"][hero_id] = {"xp": 0}
	_data["mastery"][hero_id]["xp"] = int((_data["mastery"][hero_id] as Dictionary).get("xp", 0)) + mastery_gain
	# Daily missions.
	var gains: Dictionary = {
		"runs": 1,
		"wins": 1 if victory else 0,
		"bosses": 1 if boss else 0,
		"kills": kills,
		"waves": waves_cleared,
		"upgrades": upgrades_picked,
		"ultimates": ultimates,
	}
	var missions: Dictionary = _data["missions"]
	var completed_ids: Array = missions.get("completed", [])
	var progress_map: Dictionary = missions.get("progress", {})
	var completed_now: Array[Dictionary] = []
	var mission_xp: int = 0
	var mission_credits: int = 0
	for mission in get_missions():
		var id: String = String(mission["id"])
		if completed_ids.has(id):
			continue
		var target: int = int(mission["target"])
		var previous: int = int(progress_map.get(id, 0))
		var new_progress: int = mini(target, previous + int(gains.get(String(mission["metric"]), 0)))
		progress_map[id] = new_progress
		if previous < target and new_progress >= target:
			completed_ids.append(id)
			var reward_xp: int = int(mission.get("xp", 0))
			var reward_credits: int = int(mission.get("credits", 0))
			mission_xp += reward_xp
			mission_credits += reward_credits
			completed_now.append({"id": id, "name": String(mission["name"]), "xp": reward_xp, "credits": reward_credits})
	missions["progress"] = progress_map
	missions["completed"] = completed_ids
	_data["player"]["xp"] = get_player_xp() + mission_xp
	_data["credits"] = get_credits() + mission_credits
	var player_after: Dictionary = get_player_progress()
	var mastery_after: Dictionary = get_mastery(hero_id)
	save()
	return {
		"hero": hero_id,
		"victory": victory,
		"boss": boss,
		"run_xp": run_xp,
		"run_credits": run_credits,
		"mastery_xp": mastery_gain,
		"mission_xp": mission_xp,
		"mission_credits": mission_credits,
		"xp": run_xp + mission_xp,
		"credits": run_credits + mission_credits,
		"player_level_before": int(player_before["level"]),
		"player_level_after": int(player_after["level"]),
		"player_xp_before": int(player_before["xp"]),
		"player_xp_after": int(player_after["xp"]),
		"mastery_level_before": int(mastery_before["level"]),
		"mastery_level_after": int(mastery_after["level"]),
		"mastery_title_before": String(mastery_before["title"]),
		"mastery_title_after": String(mastery_after["title"]),
		"credits_before": credits_before,
		"credits_after": get_credits(),
		"missions_completed": completed_now,
		"missions": get_missions(),
		"near_miss": get_near_miss(),
	}


func _reward_amount(config: Dictionary, victory: bool, wave_reached: int, kills: int, boss: bool, upgrades_picked: int, ultimates: int) -> int:
	var total: int = 0
	total += int(config.get("wave", 0)) * wave_reached
	total += int(config.get("enemy", 0)) * kills
	total += int(config.get("upgrade", 0)) * upgrades_picked
	total += int(config.get("ultimate", 0)) * ultimates
	if victory:
		total += int(config.get("win", 0))
	if boss:
		total += int(config.get("boss", 0))
	return maxi(total, 0)


func _collect(target: Array, ids: Array) -> void:
	for id in ids:
		var text: String = str(id)
		if text != "" and not target.has(text):
			target.append(text)


func _load_config() -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(PROGRESSION_DATA_PATH))
	if parsed is Dictionary:
		return parsed
	push_error("progression: failed to parse " + PROGRESSION_DATA_PATH)
	return {}
