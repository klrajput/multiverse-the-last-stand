class_name RunUpgrades
extends RefCounted
## T06 build system: owns the drafted upgrades, aggregates their stats and
## unlocks the 3 hidden fusions when both required upgrades are owned.

const UPGRADES_DATA_PATH: String = "res://data/upgrades.json"
const BASE_STATS: Dictionary = {
	"damage_multiplier": 1.0,
	"move_speed_multiplier": 1.0,
	"cooldown_multiplier": 1.0,
	"max_hp_bonus": 0.0,
	"extra_projectiles": 0.0,
	"chain_bonus": 0.0,
	"lifesteal": 0.0,
	"burn_on_hit": 0.0,
	"knockback_multiplier": 1.0,
	"ult_charge_multiplier": 1.0,
	"shield_after_dash": 0.0,
	"crit_chance": 0.0,
	"crit_multiplier": 1.0,
	"burn_damage_per_tick": 0.0,
	"burn_ticks": 0.0,
	"burn_interval": 1.0,
	"dash_shield": 0.0,
	"dash_shield_duration": 0.0,
}

var _data: Dictionary = {}
var _upgrade_defs: Dictionary = {}
var _upgrade_order: Array[String] = []
var _fusion_defs: Dictionary = {}
var _fusion_order: Array[String] = []
var _owned: Array[String] = []
var _fusions: Array[String] = []
var _stats: Dictionary = {}


func setup() -> void:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(UPGRADES_DATA_PATH))
	if parsed is Dictionary:
		_data = parsed
	else:
		push_error("run_upgrades: failed to parse " + UPGRADES_DATA_PATH)
	for entry: Dictionary in _data.get("upgrades", []):
		var id: String = String(entry["id"])
		_upgrade_defs[id] = entry
		_upgrade_order.append(id)
	for entry: Dictionary in _data.get("fusions", []):
		var id: String = String(entry["id"])
		_fusion_defs[id] = entry
		_fusion_order.append(id)
	reset()


func reset() -> void:
	_owned.clear()
	_fusions.clear()
	_stats = BASE_STATS.duplicate()


func owns(id: String) -> bool:
	return _owned.has(id)


func has_fusion(id: String) -> bool:
	return _fusions.has(id)


func get_owned_ids() -> Array[String]:
	return _owned.duplicate()


func get_fusion_ids() -> Array[String]:
	return _fusions.duplicate()


func get_stat(key: String) -> float:
	return float(_stats.get(key, 0.0))


func get_draft_count() -> int:
	return int(_data.get("draft_count", 3))


func get_upgrade_count() -> int:
	return _upgrade_order.size()


func get_fusion_count() -> int:
	return _fusion_order.size()


func get_upgrade_definition(id: String) -> Dictionary:
	return _upgrade_defs.get(id, {})


func get_fusion_definition(id: String) -> Dictionary:
	return _fusion_defs.get(id, {})


func get_upgrade_definitions() -> Array[Dictionary]:
	var defs: Array[Dictionary] = []
	for id in _upgrade_order:
		defs.append(_upgrade_defs[id])
	return defs


func get_fusion_definitions() -> Array[Dictionary]:
	var defs: Array[Dictionary] = []
	for id in _fusion_order:
		defs.append(_fusion_defs[id])
	return defs


func get_fusion_effect(fusion_id: String, key: String, default_value: float = 0.0) -> float:
	if not has_fusion(fusion_id):
		return default_value
	var def: Dictionary = _fusion_defs.get(fusion_id, {})
	var effects: Dictionary = def.get("effects", {})
	return float(effects.get(key, default_value))


func roll_draft(rng: RandomNumberGenerator, count: int = -1) -> Array[Dictionary]:
	var choices: Array[Dictionary] = []
	var candidates: Array[String] = []
	for id in _upgrade_order:
		if not _owned.has(id):
			candidates.append(id)
	for i in range(candidates.size() - 1, 0, -1):
		var j: int = rng.randi_range(0, i)
		var temporary: String = candidates[i]
		candidates[i] = candidates[j]
		candidates[j] = temporary
	var take: int = count if count > 0 else get_draft_count()
	for i in mini(take, candidates.size()):
		choices.append(_upgrade_defs[candidates[i]])
	return choices


func apply(id: String) -> bool:
	if not _upgrade_defs.has(id) or _owned.has(id):
		return false
	_owned.append(id)
	var effects: Dictionary = _upgrade_defs[id].get("effects", {})
	for key: String in effects:
		var value: float = float(effects[key])
		if key.ends_with("_add"):
			var stat: String = key.trim_suffix("_add")
			_stats[stat] = float(_stats.get(stat, 0.0)) + value
		else:
			_stats[key] = value
	return true


func check_fusions() -> Array[Dictionary]:
	var unlocked: Array[Dictionary] = []
	for fusion_id in _fusion_order:
		if _fusions.has(fusion_id):
			continue
		var definition: Dictionary = _fusion_defs[fusion_id]
		var requires: Array = definition.get("requires", [])
		var complete: bool = not requires.is_empty()
		for required: String in requires:
			if not _owned.has(required):
				complete = false
				break
		if complete:
			_fusions.append(fusion_id)
			unlocked.append(definition)
	return unlocked
