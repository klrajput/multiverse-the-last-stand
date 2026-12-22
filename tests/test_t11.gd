extends "res://tests/suite.gd"
## T11 checks: versioned local save (roundtrip, migration, corrupt/future fallback),
## player XP/level, credits, 5 mastery levels per hero, persistent collection,
## daily missions (selection/progress/reset/rewards once), Daily Rift persistence,
## Survival reward recording, profile/collection UI and progress surviving reopen.

const TEST_SAVE_PATH: String = "user://test_t11_save.json"
const POOL_DATA_PATH: String = "res://data/progression.json"

var _saved_path: String = ""
var _floor: StaticBody3D
var _hero: Hero
var _enemies_root: Node3D
var _extras: Array[Node] = []


# ------------------------------- save isolation helpers -------------------------------


func _use_test_save() -> void:
	_saved_path = SaveSystem.save_path
	SaveSystem.save_path = TEST_SAVE_PATH
	_remove_test_files()


func _remove_test_files() -> void:
	SaveSystem.delete_save()
	var absolute: String = ProjectSettings.globalize_path(TEST_SAVE_PATH)
	for suffix in [".bak", ".tmp"]:
		if FileAccess.file_exists(absolute + suffix):
			DirAccess.remove_absolute(absolute + suffix)


func _cleanup() -> void:
	_remove_test_files()
	SaveSystem.save_path = _saved_path
	Progression.instance.clear_date_pin()
	Progression.instance.reload()


func _write_raw_save(text: String) -> void:
	var absolute: String = ProjectSettings.globalize_path(TEST_SAVE_PATH)
	var file := FileAccess.open(absolute, FileAccess.WRITE)
	file.store_string(text)
	file.close()


func _pool() -> Dictionary:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(POOL_DATA_PATH))
	var pool: Dictionary = {}
	for entry: Dictionary in (data.get("daily_missions", {}) as Dictionary).get("pool", []):
		pool[String(entry["id"])] = entry
	return pool


func _win_summary(hero: String = "volt", kills: int = 20, waves: int = 5, upgrades: Array = ["damage", "extra_projectile", "chain_target", "max_hp", "cooldown"], fusions: Array = ["storm_herald"], ultimates: int = 2, boss: bool = true) -> Dictionary:
	return {
		"victory": true,
		"hero": hero,
		"wave_reached": waves,
		"waves_cleared": waves,
		"kills": kills,
		"boss": boss,
		"upgrades": upgrades.duplicate(),
		"upgrades_picked": upgrades.size(),
		"fusions": fusions.duplicate(),
		"ultimates": ultimates,
		"time": 100.0,
		"daily": false,
		"seed": 0,
	}


# ------------------------------- tests -------------------------------


func test_progression_data_and_curves() -> void:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(POOL_DATA_PATH))
	check(data is Dictionary, "progression.json parses")
	if data is Dictionary:
		var progression: Dictionary = data
		check_eq(int(progression.get("save_version", 0)), SaveSystem.CURRENT_VERSION, "data save version matches the save system")
		var player: Dictionary = progression.get("player", {})
		check(float(player.get("xp_base", 0.0)) > 0.0 and float(player.get("xp_growth", 0.0)) > 1.0, "xp curve data")
		check(int(player.get("max_level", 0)) >= 10, "max level defined")
		var mastery: Dictionary = progression.get("mastery", {})
		check_eq(int(mastery.get("levels", 0)), 5, "five mastery levels per hero")
		var thresholds: Array = mastery.get("thresholds", [])
		check_eq(thresholds.size(), 5, "five mastery thresholds")
		var titles: Array = mastery.get("titles", [])
		check_eq(titles.size(), 5, "five mastery titles")
		for i in range(1, thresholds.size()):
			check(int(thresholds[i]) > int(thresholds[i - 1]), "mastery thresholds increase")
		var rewards: Dictionary = progression.get("run_rewards", {})
		for key in ["xp", "credits", "mastery_xp"]:
			check(rewards.get(key) is Dictionary, "run reward table: " + key)
		var pool: Array = (progression.get("daily_missions", {}) as Dictionary).get("pool", [])
		check(pool.size() >= 5, "daily mission pool has several missions")
		for entry: Dictionary in pool:
			check(int(entry.get("target", 0)) > 0, "mission target positive: " + String(entry.get("id", "")))
			check(int(entry.get("credits", 0)) > 0 and int(entry.get("xp", 0)) > 0, "mission reward positive: " + String(entry.get("id", "")))
	_use_test_save()
	var p := Progression.new()
	p.setup()
	var level_thresholds: Array[int] = p.get_level_thresholds()
	check_eq(level_thresholds.size(), 30, "30 player levels")
	check_eq(level_thresholds[0], 0, "level 1 starts at 0 XP")
	check_eq(level_thresholds[1], 100, "level 2 needs 100 XP")
	for i in range(1, level_thresholds.size()):
		check(level_thresholds[i] > level_thresholds[i - 1], "level thresholds increase")
	check_eq(p.level_for_xp(0), 1, "0 XP is level 1")
	check_eq(p.level_for_xp(99), 1, "99 XP is still level 1")
	check_eq(p.level_for_xp(100), 2, "100 XP levels up")
	check_eq(p.level_for_xp(level_thresholds[2] - 1), 2, "one short of level 3")
	check_eq(p.level_for_xp(level_thresholds[2]), 3, "level 3 threshold")
	check_eq(p.level_for_xp(99999999), 30, "XP is capped at max level")
	var progress: Dictionary = p.get_player_progress()
	check_eq(int(progress["level"]), 1, "fresh profile starts at level 1")
	check_eq(int(progress["xp_needed"]), 100, "level 1 needs 100 XP")
	check_eq(int(progress["xp"]), 0, "fresh profile has 0 XP")
	var mastery: Dictionary = p.get_mastery("volt")
	check_eq(int(mastery["level"]), 1, "fresh mastery starts at level 1")
	check_eq(String(mastery["title"]), "ROOKIE", "mastery level 1 title")
	check_eq(String(mastery["next_title"]), "ADEPT", "next mastery title")
	check_eq(int(mastery["xp_needed"]), 120, "mastery level 2 needs 120 XP")
	check_eq(int(mastery["max_level"]), 5, "mastery caps at 5")
	check(not bool(mastery["maxed"]), "fresh mastery is not maxed")
	_cleanup()


func test_save_version_migration_corrupt_and_roundtrip() -> void:
	_use_test_save()
	var defaults: Dictionary = SaveSystem.default_data()
	check_eq(int(defaults["version"]), SaveSystem.CURRENT_VERSION, "default data carries the save version")
	check_eq(SaveSystem.CURRENT_VERSION, 1, "current save version is 1")
	for key in ["player", "credits", "mastery", "collection", "daily", "missions", "totals"]:
		check(defaults.has(key), "default save has section: " + key)
	var to_save: Dictionary = SaveSystem.default_data()
	to_save["player"]["xp"] = 260
	to_save["credits"] = 45
	to_save["mastery"]["volt"]["xp"] = 130
	to_save["collection"]["upgrades"] = ["damage"]
	to_save["daily"]["bests"]["777"] = {"wave": 4, "victory": true}
	check(SaveSystem.save_data(to_save), "save_data writes the file")
	check(FileAccess.file_exists(TEST_SAVE_PATH), "save file exists")
	check_eq(SaveSystem.get_file_version(), 1, "file contains version 1")
	var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(TEST_SAVE_PATH))
	check(raw is Dictionary and int((raw as Dictionary).get("version", 0)) == 1, "raw JSON has the version number")
	var loaded: Dictionary = SaveSystem.load_data()
	check_eq(int(loaded["player"]["xp"]), 260, "roundtrip player XP")
	check_eq(int(loaded["credits"]), 45, "roundtrip credits")
	check_eq(int(loaded["mastery"]["volt"]["xp"]), 130, "roundtrip mastery")
	check(loaded["collection"]["upgrades"] == ["damage"], "roundtrip collection")
	check_eq(bool(loaded["daily"]["bests"]["777"]["victory"]), true, "roundtrip daily best")

	# Migration: legacy flat v0 save.
	_write_raw_save(JSON.stringify({
		"version": 0,
		"xp": 250,
		"credits": 40,
		"mastery": {"volt": 30, "titan": {"xp": 150}},
		"daily": {"bests": {"888": {"wave": 3, "victory": false}}},
	}))
	var migrated: Dictionary = SaveSystem.load_data()
	check_eq(int(migrated["version"]), 1, "v0 save migrates to version 1")
	check_eq(int(migrated["player"]["xp"]), 250, "migrated xp")
	check_eq(int(migrated["credits"]), 40, "migrated credits")
	check_eq(int(migrated["mastery"]["volt"]["xp"]), 30, "migrated flat mastery entry")
	check_eq(int(migrated["mastery"]["titan"]["xp"]), 150, "migrated object mastery entry")
	check_eq(int(migrated["mastery"]["phantom"]["xp"]), 0, "missing hero mastery defaults to 0")
	check_eq(int(migrated["daily"]["bests"]["888"]["wave"]), 3, "migrated daily best")
	check(SaveSystem.save_data(migrated), "migrated data can be written back")
	check_eq(SaveSystem.get_file_version(), 1, "migrated file is version 1")

	# Corrupt file -> backup + defaults, no crash.
	_write_raw_save("this is not valid json {{{")
	var corrupt_loaded: Dictionary = SaveSystem.load_data()
	check_eq(int(corrupt_loaded["player"]["xp"]), 0, "corrupt save falls back to defaults")
	check_eq(int(corrupt_loaded["credits"]), 0, "corrupt save fallback credits")
	var backup_path: String = ProjectSettings.globalize_path(TEST_SAVE_PATH + ".bak")
	check(FileAccess.file_exists(backup_path), "corrupt save is backed up")
	check(not FileAccess.file_exists(TEST_SAVE_PATH), "corrupt save file was moved aside")

	# Future version -> backup + defaults.
	_write_raw_save(JSON.stringify({"version": 99, "player": {"xp": 9999}}))
	var future_loaded: Dictionary = SaveSystem.load_data()
	check_eq(int(future_loaded["player"]["xp"]), 0, "future-version save is not trusted")
	check(FileAccess.file_exists(backup_path), "future-version save is backed up")
	_cleanup()


func test_record_run_xp_credits_mastery_and_missions() -> void:
	_use_test_save()
	var p := Progression.new()
	p.setup()
	p.ensure_daily(20261222)
	var missions_before: Array[Dictionary] = p.get_missions()
	check_eq(missions_before.size(), 3, "three daily missions active")
	var ids: Array[String] = []
	for mission in missions_before:
		ids.append(String(mission["id"]))
		check_eq(int(mission["progress"]), 0, "fresh mission progress is 0")
		check(not bool(mission["completed"]), "fresh mission is not complete")
	check_eq(ids, p.missions_for_date(20261222), "daily missions are deterministic for the date")
	var unique_ids: Dictionary = {}
	for id in ids:
		unique_ids[id] = true
	check_eq(unique_ids.size(), 3, "three unique daily missions")
	var rewards: Dictionary = p.record_run(_win_summary())
	# Run XP: win 120 + wave 5*12 + kills 20*2 + boss 80 + upgrades 5*4 + ultimates 2*2 = 324.
	# Run credits: win 60 + wave 5*4 + kills 20*1 + boss 40 = 140.
	check_eq(int(rewards["run_xp"]), 324, "run XP formula")
	check_eq(int(rewards["run_credits"]), 140, "run credits formula")
	check_eq(int(rewards["mastery_xp"]), 324, "hero mastery XP formula")
	var gains: Dictionary = {"runs": 1, "wins": 1, "bosses": 1, "kills": 20, "waves": 5, "upgrades": 5, "ultimates": 2}
	var pool: Dictionary = _pool()
	var expected_completed: Array[String] = []
	var expected_mission_xp: int = 0
	var expected_mission_credits: int = 0
	for mission in missions_before:
		var id: String = String(mission["id"])
		var definition: Dictionary = pool[id]
		if int(gains.get(String(definition["metric"]), 0)) >= int(definition["target"]):
			expected_completed.append(id)
			expected_mission_xp += int(definition["xp"])
			expected_mission_credits += int(definition["credits"])
	expected_completed.sort()
	var completed_now: Array[Dictionary] = rewards["missions_completed"]
	var completed_ids: Array[String] = []
	for entry: Dictionary in completed_now:
		completed_ids.append(String(entry["id"]))
	completed_ids.sort()
	check_eq(completed_ids, expected_completed, "missions completed by their metrics")
	check_eq(int(rewards["mission_xp"]), expected_mission_xp, "mission XP reward total")
	check_eq(int(rewards["mission_credits"]), expected_mission_credits, "mission credit reward total")
	var total_xp: int = 324 + expected_mission_xp
	var total_credits: int = 140 + expected_mission_credits
	check_eq(int(rewards["xp"]), total_xp, "total XP includes mission rewards")
	check_eq(int(rewards["credits"]), total_credits, "total credits include mission rewards")
	check_eq(int(rewards["player_level_before"]), 1, "started at player level 1")
	check_eq(int(rewards["player_xp_after"]), total_xp, "player XP after the run")
	check_eq(int(rewards["player_level_after"]), p.level_for_xp(total_xp), "player level follows the XP curve")
	check(int(rewards["player_level_after"]) >= 2, "first win levels up the player")
	check_eq(int(rewards["mastery_level_before"]), 1, "started at mastery level 1")
	check_eq(int(rewards["mastery_level_after"]), 3, "324 mastery XP reaches mastery level 3")
	check_eq(String(rewards["mastery_title_before"]), "ROOKIE", "mastery title before")
	check_eq(String(rewards["mastery_title_after"]), "VETERAN", "mastery title after")
	check_eq(p.get_player_xp(), total_xp, "profile stores player XP")
	check_eq(p.get_credits(), total_credits, "profile stores credits")
	check_eq(p.get_hero_mastery_xp("volt"), 324, "profile stores mastery XP for the played hero")
	check_eq(p.get_hero_mastery_xp("titan"), 0, "other heroes gain no mastery XP")
	check_eq(p.get_player_level(), int(rewards["player_level_after"]), "player level accessor")
	var totals: Dictionary = p.get_totals()
	check_eq(int(totals["runs"]), 1, "totals: runs")
	check_eq(int(totals["wins"]), 1, "totals: wins")
	check_eq(int(totals["bosses"]), 1, "totals: bosses")
	check_eq(int(totals["kills"]), 20, "totals: kills")
	check_eq(int(totals["best_wave"]), 5, "totals: best wave")
	check_eq(int(totals["upgrades_picked"]), 5, "totals: upgrades picked")
	check_eq(int(totals["ultimates"]), 2, "totals: ultimates")
	var collected: Array[String] = p.get_collected_upgrades()
	check_eq(collected.size(), 5, "run upgrades enter the persistent collection")
	check(p.has_collected_upgrade("damage") and p.has_collected_upgrade("cooldown"), "specific upgrades collected")
	check(p.has_collected_fusion("storm_herald"), "fusion enters the persistent collection")
	check_eq(p.get_collected_fusions().size(), 1, "one fusion collected")
	check(String(rewards["near_miss"]).length() > 0, "near-miss line is produced")
	check(rewards.has("missions") and (rewards["missions"] as Array).size() == 3, "rewards carry the mission list")
	for mission in p.get_missions():
		var id: String = String(mission["id"])
		var definition: Dictionary = pool[id]
		var expected_progress: int = mini(int(definition["target"]), int(gains.get(String(definition["metric"]), 0)))
		check_eq(int(mission["progress"]), expected_progress, "mission progress after run: " + id)
		check_eq(bool(mission["completed"]), expected_progress >= int(definition["target"]), "mission completion flag: " + id)
	# Second identical run: already-completed missions are not rewarded again; the rest finish.
	var rewards2: Dictionary = p.record_run(_win_summary())
	var mission_credit_total: int = 0
	var mission_xp_total: int = 0
	for mission in missions_before:
		var definition: Dictionary = pool[String(mission["id"])]
		mission_credit_total += int(definition["credits"])
		mission_xp_total += int(definition["xp"])
	check_eq(p.get_completed_mission_count(), 3, "all three daily missions complete after two wins")
	check_eq(expected_mission_credits + int(rewards2["mission_credits"]), mission_credit_total, "mission credits granted exactly once")
	check_eq(expected_mission_xp + int(rewards2["mission_xp"]), mission_xp_total, "mission XP granted exactly once")
	check_eq(p.get_credits(), 280 + mission_credit_total, "credits after two runs")
	check_eq(p.get_player_xp(), 648 + mission_xp_total, "player XP after two runs")
	check_eq(p.get_hero_mastery_xp("volt"), 648, "mastery XP after two runs (mission XP does not count)")
	check_eq(p.get_totals()["runs"], 2, "totals: two runs")
	check_eq(p.get_totals()["wins"], 2, "totals: two wins")
	_cleanup()


func test_mastery_five_levels_per_hero() -> void:
	_use_test_save()
	var p := Progression.new()
	p.setup()
	p.ensure_daily(20261222)
	var levels_seen: Array[int] = []
	var titles_seen: Array[String] = []
	for run_index in 3:
		# mastery XP = win 120 + wave 5*12 + kills 100*2 + boss 80 + upgrades 5*4 + ultimates 5*2 = 490
		var rewards: Dictionary = p.record_run(_win_summary("titan", 100, 5, ["damage", "extra_projectile", "chain_target", "max_hp", "cooldown"], [], 5, true))
		check_eq(int(rewards["mastery_xp"]), 490, "mastery XP per big run")
		var mastery: Dictionary = p.get_mastery("titan")
		levels_seen.append(int(mastery["level"]))
		titles_seen.append(String(mastery["title"]))
	check_eq(levels_seen, [3, 4, 5] as Array[int], "titan mastery climbs 3 -> 4 -> 5 over three runs")
	check_eq(titles_seen, ["VETERAN", "ELITE", "LEGEND"] as Array[String], "mastery titles at levels 3, 4 and 5")
	var mastery: Dictionary = p.get_mastery("titan")
	check_eq(p.get_hero_mastery_xp("titan"), 1470, "mastery XP accumulates past the last threshold")
	check_eq(int(mastery["max_level"]), 5, "mastery caps at 5 levels")
	check(bool(mastery["maxed"]), "level 5 is maxed")
	check_eq(int(mastery["xp_needed"]), 0, "maxed mastery needs no more XP")
	check_eq(float(mastery["ratio"]), 1.0, "maxed mastery bar is full")
	check_eq(int(mastery["level"]), 5, "mastery level 5")
	check_eq(String(mastery["title"]), "LEGEND", "mastery level 5 title")
	check_eq(int(p.get_mastery("volt")["level"]), 1, "other heroes keep their own mastery")
	check_eq(int(p.get_mastery("phantom")["level"]), 1, "third hero keeps its own mastery")
	# Level 2/3 thresholds behave as data says.
	var probe := Progression.new()
	probe.setup()
	probe.ensure_daily(20261222)
	probe.record_run(_win_summary("phantom", 30, 5, ["damage", "extra_projectile", "chain_target", "max_hp", "cooldown"], [], 3, true))
	check_eq(int(probe.get_mastery("phantom")["level"]), 3, "phantom reaches mastery level 3")
	check_eq(String(probe.get_mastery("phantom")["title"]), "VETERAN", "phantom mastery title at level 3")
	var near: String = probe.get_near_miss()
	check(near.contains("XP to") or near.contains("to go"), "near-miss names the closest unlock")
	_cleanup()


func test_collection_persists_across_reopen() -> void:
	_use_test_save()
	var p := Progression.new()
	p.setup()
	p.ensure_daily(20261222)
	p.record_run(_win_summary("volt", 10, 5, ["damage", "chain_target"], [], 0, true))
	check(p.has_collected_upgrade("damage") and p.has_collected_upgrade("chain_target"), "two upgrades collected")
	check_eq(p.get_collected_upgrades().size(), 2, "two upgrades in collection")
	var reopened := Progression.new()
	reopened.setup()
	check_eq(reopened.get_collected_upgrades().size(), 2, "collection survives reopen")
	check(reopened.has_collected_upgrade("damage"), "specific upgrade survives reopen")
	reopened.record_run(_win_summary("titan", 10, 5, ["burn_on_hit"], ["storm_herald"], 0, true))
	var third := Progression.new()
	third.setup()
	check_eq(third.get_collected_upgrades().size(), 3, "new upgrades add to the persistent collection")
	check(third.has_collected_upgrade("burn_on_hit"), "burn upgrade persisted")
	check_eq(third.get_collected_fusions().size(), 1, "fusion persisted")
	check(third.has_collected_fusion("storm_herald"), "specific fusion persisted")
	third.record_run(_win_summary("volt", 10, 5, ["damage"], [], 0, true))
	check_eq(third.get_collected_upgrades().size(), 3, "duplicate picks do not inflate the collection")
	_cleanup()


func test_daily_missions_selection_progress_and_reset() -> void:
	_use_test_save()
	var p := Progression.new()
	p.setup()
	p.ensure_daily(20261222)
	var ids_day1: Array[String] = p.missions_for_date(20261222)
	var active_day1: Array[String] = []
	for mission in p.get_missions():
		active_day1.append(String(mission["id"]))
	check_eq(active_day1, ids_day1, "saved missions match the date seed")
	check_eq(p.get_missions_date(), "20261222", "missions date stored")
	p.record_run(_win_summary("volt", 40, 5, ["damage", "extra_projectile", "chain_target", "max_hp", "cooldown"], [], 3, true))
	var gains_after_first: Dictionary = {"runs": 1, "wins": 1, "bosses": 1, "kills": 40, "waves": 5, "upgrades": 5, "ultimates": 3}
	var after_first: Dictionary = {}
	var pool_data: Dictionary = _pool()
	for mission in p.get_missions():
		var mission_id: String = String(mission["id"])
		after_first[mission_id] = int(mission["progress"])
		var expected: int = mini(int(pool_data[mission_id]["target"]), int(gains_after_first.get(String(pool_data[mission_id]["metric"]), 0)))
		check_eq(int(mission["progress"]), expected, "mission progress matches the run metrics: " + mission_id)
		check_eq(int(mission["progress"]) <= int(mission["target"]), true, "mission progress never exceeds its target: " + mission_id)
	var reopened := Progression.new()
	reopened.pin_date(20261222)
	reopened.setup()
	check_eq(reopened.get_missions_date(), "20261222", "mission date survives reopen")
	for mission in reopened.get_missions():
		check_eq(int(mission["progress"]), int(after_first[String(mission["id"])]), "mission progress survives reopen")
	# A new day resets the missions and picks a new set.
	reopened.ensure_daily(20261223)
	check_eq(reopened.get_missions_date(), "20261223", "new day switches the missions date")
	var ids_day2: Array[String] = reopened.missions_for_date(20261223)
	var active_day2: Array[String] = []
	for mission in reopened.get_missions():
		active_day2.append(String(mission["id"]))
		check_eq(int(mission["progress"]), 0, "new day resets mission progress")
		check(not bool(mission["completed"]), "new day clears mission completion")
	check_eq(active_day2, ids_day2, "new day missions match the new date seed")
	var different: bool = ids_day1 != ids_day2
	for day in [20261224, 20261225, 20261226]:
		if p.missions_for_date(day) != ids_day1:
			different = true
	check(different, "different dates can roll different mission sets")
	# Back to day 1: progress was cleared when the day changed.
	reopened.ensure_daily(20261222)
	check_eq(reopened.get_completed_mission_count(), 0, "switching days starts fresh")
	# Finishing every mission over two runs grants each reward once.
	var q := Progression.new()
	q.pin_date(20261222)
	q.setup()
	q.ensure_daily(20261222)
	var total_mission_credits: int = 0
	var total_mission_xp: int = 0
	var pool: Dictionary = _pool()
	for mission in q.get_missions():
		var definition: Dictionary = pool[String(mission["id"])]
		total_mission_credits += int(definition["credits"])
		total_mission_xp += int(definition["xp"])
	var granted_credits: int = 0
	var granted_xp: int = 0
	for run_index in 2:
		var rewards: Dictionary = q.record_run(_win_summary("volt", 40, 5, ["damage", "extra_projectile", "chain_target", "max_hp", "cooldown"], [], 3, true))
		granted_credits += int(rewards["mission_credits"])
		granted_xp += int(rewards["mission_xp"])
	check_eq(q.get_completed_mission_count(), 3, "all missions complete after two big runs")
	check_eq(granted_credits, total_mission_credits, "every mission credit reward granted once")
	check_eq(granted_xp, total_mission_xp, "every mission XP reward granted once")
	for mission in q.get_missions():
		check_eq(int(mission["progress"]), int(mission["target"]), "completed mission shows full progress")
		check(bool(mission["completed"]), "completed mission flagged")
	_cleanup()


func test_progress_survives_reopen_and_daily_bests() -> void:
	_use_test_save()
	var p := Progression.new()
	p.setup()
	p.ensure_daily(20261222)
	p.record_run(_win_summary("titan", 20, 5, ["damage", "chain_target"], ["storm_herald"], 2, true))
	var best_before: bool = p.record_daily_best(20261222, false, 2)
	check(best_before, "daily best recorded")
	p.record_daily_best(20261222, true, 5)
	var snapshot: Dictionary = {
		"xp": p.get_player_xp(),
		"credits": p.get_credits(),
		"level": p.get_player_level(),
		"mastery_titan": p.get_mastery("titan"),
		"upgrades": p.get_collected_upgrades(),
		"fusions": p.get_collected_fusions(),
		"missions": p.get_missions(),
		"totals": p.get_totals(),
		"best": p.get_daily_best(20261222),
	}
	check_eq(SaveSystem.get_file_version(), 1, "profile file has save version 1")
	# Simulate closing and reopening the game: a brand-new Progression reads the file.
	var reopened := Progression.new()
	reopened.pin_date(20261222)
	reopened.setup()
	reopened.ensure_daily(20261222)
	check_eq(reopened.get_player_xp(), int(snapshot["xp"]), "player XP survived reopen")
	check_eq(reopened.get_credits(), int(snapshot["credits"]), "credits survived reopen")
	check_eq(reopened.get_player_level(), int(snapshot["level"]), "player level survived reopen")
	check_eq(reopened.get_mastery("titan"), snapshot["mastery_titan"], "hero mastery survived reopen")
	check_eq(reopened.get_collected_upgrades(), snapshot["upgrades"] as Array[String], "collection upgrades survived reopen")
	check_eq(reopened.get_collected_fusions(), snapshot["fusions"] as Array[String], "collection fusions survived reopen")
	check_eq(reopened.get_totals(), snapshot["totals"], "totals survived reopen")
	check_eq(reopened.get_daily_best(20261222), snapshot["best"], "daily best survived reopen")
	var missions_after: Array[Dictionary] = reopened.get_missions()
	var missions_before: Array[Dictionary] = snapshot["missions"]
	check_eq(missions_after.size(), missions_before.size(), "mission count survived reopen")
	for i in missions_after.size():
		check_eq(String(missions_after[i]["id"]), String(missions_before[i]["id"]), "mission id survived reopen")
		check_eq(int(missions_after[i]["progress"]), int(missions_before[i]["progress"]), "mission progress survived reopen")
		check_eq(bool(missions_after[i]["completed"]), bool(missions_before[i]["completed"]), "mission completion survived reopen")
	_cleanup()


func test_settings_persist_in_the_save() -> void:
	_use_test_save()
	GameSettings.reset_defaults()
	var p := Progression.new()
	p.setup()
	p.ensure_daily(20261222)
	# Change every setting through the runtime object, then capture it into the profile.
	GameSettings.master_volume = 0.4
	GameSettings.look_sensitivity = 1.5
	GameSettings.camera_shake_scale = 0.3
	GameSettings.graphics_preset = "medium"
	GameSettings.break_reminder_enabled = false
	GameSettings.break_reminder_minutes = 45.0
	check(p.save_settings(), "save_settings writes the file")
	GameSettings.reset_defaults()
	check(absf(GameSettings.master_volume - 0.8) < 0.001, "runtime defaults restored before reopen")
	var reopened := Progression.new()
	reopened.setup()
	check(absf(GameSettings.master_volume - 0.4) < 0.001, "volume restored on reopen")
	check(absf(GameSettings.look_sensitivity - 1.5) < 0.001, "sensitivity restored on reopen")
	check(absf(GameSettings.camera_shake_scale - 0.3) < 0.001, "camera shake restored on reopen")
	check_eq(GameSettings.graphics_preset, "medium", "graphics preset restored on reopen")
	check(not GameSettings.break_reminder_enabled, "break reminder toggle restored on reopen")
	check(absf(GameSettings.break_reminder_minutes - 45.0) < 0.001, "break reminder minutes restored on reopen")
	var saved: Dictionary = reopened.get_saved_settings()
	check_eq(saved["graphics_preset"], "medium", "profile carries the saved preset")
	check_eq(String(SaveSystem.load_data()["settings"]["graphics_preset"]), "medium", "raw save file carries the preset")
	_cleanup()
	GameSettings.reset_defaults()


func test_daily_rift_facade_uses_saved_profile() -> void:
	_use_test_save()
	Progression.instance.reload()
	DailyRift.clear_bests()
	check(DailyRift.record(20261222, false, 2), "first daily record is a new best")
	Progression.instance.reload()
	check_eq(int(DailyRift.get_best(20261222)["wave"]), 2, "daily best survives reload")
	check(DailyRift.record(20261222, true, 5), "victory is a new best")
	check(not DailyRift.record(20261222, false, 1), "lower result is not a new best")
	Progression.instance.reload()
	var best: Dictionary = DailyRift.get_best(20261222)
	check(bool(best["victory"]) and int(best["wave"]) == 5, "daily victory survives reload")
	check_eq(int(DailyRift.get_best(12345)["wave"]), 0, "other daily seeds unaffected")
	DailyRift.clear_bests()
	Progression.instance.reload()
	check_eq(int(DailyRift.get_best(20261222)["wave"]), 0, "clearing daily bests persists")
	_cleanup()


func test_survival_records_rewards_and_ultimates() -> void:
	_use_test_save()
	Progression.instance.reload()
	Progression.instance.reset_profile()
	await _spawn_world()
	var mode := SurvivalMode.new()
	mode.name = "ProgressSurvival"
	_tree().root.add_child(mode)
	_extras.append(mode)
	mode.setup(_hero, _enemies_root, _arena(), _fast_waves())
	EventBus.instance.ability_used.emit(_hero, "ultimate")
	EventBus.instance.ability_used.emit(_hero, "ultimate")
	check_eq(mode.get_ultimates_used(), 2, "survival counts ultimate uses")
	var draft_count: int = 0
	for _i in 900:
		await _tree().physics_frame
		if mode.get_phase() == "victory":
			break
		if mode.get_phase() == "draft":
			draft_count += 1
			mode.handle_ui_command(_choice_command(1))
			await _tree().physics_frame
			if mode.get_phase() == "draft":
				mode.handle_ui_command(_choice_command(1))
				await _tree().physics_frame
			continue
		for enemy in _tree().get_nodes_in_group("enemies"):
			CombatSystem.apply_damage(enemy as Node, 999.0, _hero, {"knockback": 0.0})
	check_eq(mode.get_phase(), "victory", "boss run wins")
	check_eq(draft_count, 5, "five drafts before the boss")
	var rewards: Dictionary = mode.get_last_rewards()
	check(not rewards.is_empty(), "victory records rewards")
	var kills: int = mode.get_kills()
	check_eq(String(rewards["hero"]), "volt", "rewards record the hero")
	check(bool(rewards["boss"]), "rewards record the boss kill")
	check_eq(int(rewards["run_xp"]), 120 + 5 * 12 + kills * 2 + 80 + 5 * 4 + 2 * 2, "victory run XP uses kills/upgrades/ultimates/boss")
	check_eq(int(rewards["run_credits"]), 60 + 5 * 4 + kills * 1 + 40, "victory run credits formula")
	check_eq(int(rewards["mastery_xp"]), int(rewards["run_xp"]), "mastery XP matches run XP")
	check_eq(int(rewards["xp"]), int(rewards["run_xp"]) + int(rewards["mission_xp"]), "total XP includes missions")
	check_eq(Progression.instance.get_player_xp(), int(rewards["player_xp_after"]), "progression stores the earned XP")
	check_eq(Progression.instance.get_credits(), int(rewards["credits_after"]), "progression stores the earned credits")
	check_eq(Progression.instance.get_totals()["runs"], 1, "one run recorded")
	check_eq(Progression.instance.get_totals()["wins"], 1, "one win recorded")
	check_eq(Progression.instance.get_totals()["bosses"], 1, "one boss recorded")
	for id in mode.get_upgrades().get_owned_ids():
		check(Progression.instance.has_collected_upgrade(id), "picked upgrade enters the collection: " + id)
	var overlay: ResultOverlay = mode.get_overlay()
	check(overlay != null and overlay.is_shown(), "results overlay shown")
	if overlay != null:
		var reward_text: String = overlay.get_rewards_text()
		check(reward_text.contains("REWARDS"), "results show reward line")
		check(reward_text.contains("XP") and reward_text.contains("CREDITS"), "results show XP and credits")
		check(reward_text.contains("MASTERY"), "results show mastery progress")
		check(reward_text.contains("PLAYER LEVEL"), "results show player level")
		check(reward_text.contains("NEXT:"), "results show the near-miss line")
		check(overlay.get_stats_text().contains("WAVE 5 / 5"), "results stats still present")
		# Run Again -> new run, die in wave 1: rewards still recorded, totals grow.
		overlay.restart_requested.emit()
	for _i in 5:
		await _tree().physics_frame
	check(mode.get_ultimates_used() == 0, "restart resets ultimate count")
	CombatSystem.apply_damage(_hero, 9999.0, null, {"knockback": 0.0})
	for _i in 4:
		await _tree().physics_frame
	check_eq(mode.get_phase(), "defeat", "second run is lost")
	var defeat_rewards: Dictionary = mode.get_last_rewards()
	check(not defeat_rewards.is_empty(), "defeat records rewards")
	check(not bool(defeat_rewards["victory"]), "defeat rewards are marked as a loss")
	check(int(defeat_rewards["run_xp"]) > 0 and int(defeat_rewards["credits"]) > 0, "loss still grants XP and credits")
	check_eq(Progression.instance.get_totals()["runs"], 2, "two runs recorded")
	check_eq(Progression.instance.get_totals()["wins"], 1, "still one win")
	check_eq(int(defeat_rewards["run_xp"]), 12 + mode.get_kills() * 2, "loss XP uses the wave reached and kills")
	if overlay != null and overlay.is_shown():
		check(overlay.get_rewards_text().contains("REWARDS"), "defeat overlay shows rewards")
	await _free_world()
	_cleanup()


func test_main_menu_profile_and_collection_page() -> void:
	_use_test_save()
	Progression.instance.reload()
	Progression.instance.reset_profile()
	Progression.instance.ensure_daily(20261222)
	Progression.instance.record_run(_win_summary("titan", 20, 5, ["damage", "chain_target", "extra_projectile", "max_hp", "cooldown"], ["storm_herald"], 1, true))
	var credits: int = Progression.instance.get_credits()
	var level: int = Progression.instance.get_player_level()
	var main: Node = load("res://scenes/main.tscn").instantiate()
	_tree().root.add_child(main)
	for _i in 4:
		await _tree().physics_frame
	main.call("_return_to_menu")
	for _i in 3:
		await _tree().process_frame
	var menu := main.get_node_or_null("MainMenu") as MainMenu
	check(menu != null and menu.is_open(), "menu opens")
	if menu != null:
		var profile: String = menu.get_profile_text()
		check(profile.contains("LV %d" % level), "menu profile shows the player level")
		check(profile.contains("%d CREDITS" % credits), "menu profile shows credits")
		check(profile.contains("MISSIONS"), "menu profile shows daily mission count")
		menu.get_button("collection").pressed.emit()
		for _i in 2:
			await _tree().process_frame
	var page := main.get_node_or_null("CollectionPage") as CollectionPage
	check(page != null and page.is_open(), "COLLECTION opens the page")
	if page != null:
		var text: String = page.get_text()
		check(text.contains("COLLECTION"), "page title")
		check(text.contains("PLAYER LEVEL %d" % level), "page shows player level")
		check(text.contains("%d CREDITS" % credits), "page shows credits")
		check(text.contains("HEROES & MASTERY"), "page has hero mastery section")
		check(text.contains("TITAN") and text.contains("TITAN LV 3 / 5 · VETERAN"), "page shows Titan mastery level 3")
		check(text.contains("DAILY MISSIONS") and text.contains("20261222"), "page shows today's daily missions")
		check(text.contains("UPGRADES"), "page has upgrades section")
		var upgrade_defs := RunUpgrades.new()
		upgrade_defs.setup()
		var damage_name: String = String(upgrade_defs.get_upgrade_definition("damage")["name"])
		check(text.contains(damage_name), "page names a collected upgrade")
		check(text.contains("[x] %s" % damage_name), "collected upgrade is marked")
		var fusion_defs := RunUpgrades.new()
		fusion_defs.setup()
		var fusion_name: String = String(fusion_defs.get_fusion_definition("storm_herald")["name"])
		check(text.contains("FUSIONS"), "page has the fusions section")
		check(text.contains("[x] %s" % fusion_name), "page shows the unlocked fusion")
		var all_upgrade_defs: Array[Dictionary] = upgrade_defs.get_upgrade_definitions()
		check(text.contains("[  ] %s" % String(all_upgrade_defs[0]["name"])) or text.contains("[x] %s" % String(all_upgrade_defs[0]["name"])), "uncollected upgrades are listed")
		check(page.get_close_button() != null, "page has a CLOSE button")
		page.get_close_button().pressed.emit()
		for _i in 2:
			await _tree().process_frame
		check(not page.is_open(), "CLOSE closes the collection page")
		check(menu != null and menu.is_open(), "closing returns to the menu")
		# Hero select shows mastery for the selected hero.
		menu.get_button("play").pressed.emit()
		for _i in 2:
			await _tree().process_frame
		var select := main.get_node_or_null("HeroSelect") as HeroSelect
		check(select != null and select.is_open(), "hero select opens")
		if select != null:
			var mastery_label := select.find_child("HeroMastery", true, false) as Label
			check(mastery_label != null and mastery_label.text.contains("MASTERY LV") and mastery_label.text.contains("ROOKIE"), "hero file shows Volt mastery")
			select.select_hero("titan")
			await _tree().process_frame
			check(mastery_label != null and mastery_label.text.contains("MASTERY LV 3") and mastery_label.text.contains("VETERAN"), "hero file updates to Titan mastery (got: %s)" % (mastery_label.text if mastery_label != null else "nil"))
	main.queue_free()
	await _tree().process_frame
	_cleanup()


func test_progress_survives_main_restart() -> void:
	_use_test_save()
	Progression.instance.reload()
	Progression.instance.reset_profile()
	var main: Node = load("res://scenes/main.tscn").instantiate()
	_tree().root.add_child(main)
	for _i in 5:
		await _tree().physics_frame
	var survival := main.get_node_or_null("Survival") as SurvivalMode
	check(survival != null, "first session has survival")
	if survival != null:
		survival.call("_win", "Persistence test")
		for _i in 3:
			await _tree().physics_frame
		var rewards: Dictionary = survival.get_last_rewards()
		check(not rewards.is_empty(), "first session records rewards")
		var xp_snapshot: int = Progression.instance.get_player_xp()
		var credits_snapshot: int = Progression.instance.get_credits()
		var level_snapshot: int = Progression.instance.get_player_level()
		check(xp_snapshot > 0 and credits_snapshot > 0, "first session earned progress")
		main.queue_free()
		await _tree().process_frame
		# "Close and reopen": a fresh main loads the profile from disk.
		var main2: Node = load("res://scenes/main.tscn").instantiate()
		_tree().root.add_child(main2)
		for _i in 5:
			await _tree().physics_frame
		check_eq(Progression.instance.get_player_xp(), xp_snapshot, "player XP is still there after reopening")
		check_eq(Progression.instance.get_credits(), credits_snapshot, "credits are still there after reopening")
		check_eq(Progression.instance.get_player_level(), level_snapshot, "player level is still there after reopening")
		main2.call("_return_to_menu")
		for _i in 3:
			await _tree().process_frame
		var menu := main2.get_node_or_null("MainMenu") as MainMenu
		check(menu != null and menu.is_open(), "second session menu opens")
		if menu != null:
			check(menu.get_profile_text().contains("%d CREDITS" % credits_snapshot), "menu shows the persisted credits")
			check(menu.get_profile_text().contains("LV %d" % level_snapshot), "menu shows the persisted level")
		main2.queue_free()
		await _tree().process_frame
	else:
		main.queue_free()
		await _tree().process_frame
	_cleanup()


# ------------------------------- helpers -------------------------------


func _spawn_world() -> void:
	_floor = StaticBody3D.new()
	_floor.name = "TestT11Floor"
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(40.0, 1.0, 40.0)
	collision.shape = shape
	_floor.add_child(collision)
	_floor.position = Vector3(0.0, -0.5, 0.0)
	_tree().root.add_child(_floor)
	_enemies_root = Node3D.new()
	_enemies_root.name = "TestT11Enemies"
	_tree().root.add_child(_enemies_root)
	_hero = Hero.new()
	_hero.name = "TestT11Hero"
	_tree().root.add_child(_hero)
	_hero.position = Vector3(0.0, 0.1, 3.0)
	for _i in 12:
		await _tree().physics_frame


func _choice_command(choice: int) -> InputCommand:
	var command := InputCommand.new()
	command.choice = choice
	return command


func _arena() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string("res://data/arena.json"))


func _fast_waves() -> Dictionary:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/waves.json"))
	var fast: Dictionary = data.duplicate(true)
	fast["first_wave_delay"] = 0.05
	fast["intermission"] = 0.05
	var waves: Array = []
	for wave: Dictionary in data["waves"]:
		var spawns: Array = []
		var seen_types: Dictionary = {}
		for group: Dictionary in wave["spawns"]:
			var type_name: String = String(group["type"])
			if seen_types.has(type_name):
				continue
			seen_types[type_name] = true
			spawns.append({"type": type_name, "count": 1, "delay": 0.0, "interval": 0.0})
		waves.append({"spawns": spawns})
	fast["waves"] = waves
	return fast


func _free_world() -> void:
	for node in _extras:
		node.queue_free()
	_extras.clear()
	for enemy in _tree().get_nodes_in_group("enemies"):
		enemy.queue_free()
	if _hero != null and is_instance_valid(_hero):
		_hero.queue_free()
	if _floor != null and is_instance_valid(_floor):
		_floor.queue_free()
	if _enemies_root != null and is_instance_valid(_enemies_root):
		_enemies_root.queue_free()
	_hero = null
	_floor = null
	_enemies_root = null
	for _i in 2:
		await _tree().process_frame
