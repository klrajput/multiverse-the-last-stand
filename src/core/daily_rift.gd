class_name DailyRift
extends RefCounted
## T06 seeded Daily Rift: one seed per calendar day, in-memory best tracking
## (persistent save arrives in T11).

static var _best: Dictionary = {}


static func seed_for_date(year: int, month: int, day: int) -> int:
	return year * 10000 + month * 100 + day


static func seed_for_today() -> int:
	var date: Dictionary = Time.get_date_dict_from_system()
	return seed_for_date(int(date["year"]), int(date["month"]), int(date["day"]))


static func record(seed_value: int, victory: bool, wave_reached: int) -> bool:
	var previous: Dictionary = _best.get(seed_value, {"wave": 0, "victory": false})
	var new_best: bool = victory and not bool(previous.get("victory", false))
	if wave_reached > int(previous.get("wave", 0)):
		new_best = true
	if victory or new_best:
		_best[seed_value] = {
			"wave": maxi(wave_reached, int(previous.get("wave", 0))),
			"victory": victory or bool(previous.get("victory", false)),
		}
	return new_best


static func get_best(seed_value: int) -> Dictionary:
	return _best.get(seed_value, {"wave": 0, "victory": false})


static func clear_bests() -> void:
	_best.clear()
