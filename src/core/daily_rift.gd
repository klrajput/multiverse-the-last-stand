class_name DailyRift
extends RefCounted
## T06/T11 seeded Daily Rift: one seed per calendar day, same horde for everyone.
## Best scores are stored in the versioned save through Progression (T11).


static func seed_for_date(year: int, month: int, day: int) -> int:
	return year * 10000 + month * 100 + day


static func seed_for_today() -> int:
	var date: Dictionary = Time.get_date_dict_from_system()
	return seed_for_date(int(date["year"]), int(date["month"]), int(date["day"]))


static func record(seed_value: int, victory: bool, wave_reached: int) -> bool:
	Progression.instance.ensure_loaded()
	return Progression.instance.record_daily_best(seed_value, victory, wave_reached)


static func get_best(seed_value: int) -> Dictionary:
	Progression.instance.ensure_loaded()
	return Progression.instance.get_daily_best(seed_value)


static func clear_bests() -> void:
	Progression.instance.ensure_loaded()
	Progression.instance.clear_daily_bests()
