class_name LanRoster
extends RefCounted
## T13 LAN lobby state (pure logic, transport-free): four arena slots, host on
## slot 0, up to three clients, hero choices, ready flags, difficulty. Missing
## player slots are filled by bots when the match config is built.

const MAX_SLOTS: int = 4
const HERO_IDS: Array[String] = ["volt", "titan", "phantom"]
const DIFFICULTIES: Array[String] = ["easy", "normal", "hard"]
const BOT_HEROES: Array[String] = ["volt", "titan", "phantom"]
const BOT_NAMES: Array[String] = ["BOT VOLT", "BOT TITAN", "BOT PHANTOM"]

var slots: Array[Dictionary] = []
var difficulty: String = "normal"


func _init() -> void:
	clear()


func clear() -> void:
	slots.clear()
	for i in MAX_SLOTS:
		slots.append({"occupied": false, "peer_id": 0, "hero_id": "", "ready": false, "is_host": false})
	difficulty = "normal"


func host(peer_id: int = 1, hero_id: String = "volt") -> void:
	clear()
	slots[0] = {"occupied": true, "peer_id": peer_id, "hero_id": _safe_hero(hero_id), "ready": true, "is_host": true}


func join(peer_id: int, hero_id: String = "volt") -> int:
	var existing: int = slot_of(peer_id)
	if existing >= 0:
		return existing
	for i in range(1, MAX_SLOTS):
		if not bool(slots[i]["occupied"]):
			slots[i] = {"occupied": true, "peer_id": peer_id, "hero_id": _safe_hero(hero_id), "ready": false, "is_host": false}
			return i
	return -1


func leave(peer_id: int) -> int:
	var index: int = slot_of(peer_id)
	if index < 0:
		return -1
	slots[index] = {"occupied": false, "peer_id": 0, "hero_id": "", "ready": false, "is_host": false}
	return index


func slot_of(peer_id: int) -> int:
	for i in slots.size():
		if bool(slots[i]["occupied"]) and int(slots[i]["peer_id"]) == peer_id:
			return i
	return -1


func set_hero(peer_id: int, hero_id: String) -> bool:
	var index: int = slot_of(peer_id)
	if index < 0 or not HERO_IDS.has(hero_id):
		return false
	slots[index]["hero_id"] = hero_id
	return true


func set_hero_at(slot: int, hero_id: String) -> bool:
	if slot < 0 or slot >= MAX_SLOTS or not bool(slots[slot]["occupied"]) or not HERO_IDS.has(hero_id):
		return false
	slots[slot]["hero_id"] = hero_id
	return true


func set_ready(peer_id: int, ready: bool) -> bool:
	var index: int = slot_of(peer_id)
	if index < 0:
		return false
	slots[index]["ready"] = true if bool(slots[index]["is_host"]) else ready
	return true


func set_difficulty(value: String) -> bool:
	if not DIFFICULTIES.has(value):
		return false
	difficulty = value
	return true


func peer_count() -> int:
	var count: int = 0
	for slot: Dictionary in slots:
		if bool(slot["occupied"]):
			count += 1
	return count


func client_count() -> int:
	return maxi(peer_count() - 1, 0)


func all_ready() -> bool:
	for i in range(1, MAX_SLOTS):
		if bool(slots[i]["occupied"]) and not bool(slots[i]["ready"]):
			return false
	return true


func can_start() -> bool:
	return bool(slots[0]["occupied"]) and all_ready()


func can_join() -> bool:
	for i in range(1, MAX_SLOTS):
		if not bool(slots[i]["occupied"]):
			return true
	return false


func bot_fill_slots() -> Array[int]:
	var result: Array[int] = []
	for i in range(1, MAX_SLOTS):
		if not bool(slots[i]["occupied"]):
			result.append(i)
	return result


func build_match_config(seed_value: int = 0, duration: float = -1.0) -> Dictionary:
	var roster_slots: Array[Dictionary] = []
	for i in MAX_SLOTS:
		var slot: Dictionary = slots[i]
		if bool(slot["occupied"]):
			roster_slots.append({
				"slot": i,
				"peer_id": int(slot["peer_id"]),
				"hero_id": String(slot["hero_id"]),
				"is_bot": false,
				"is_host": bool(slot["is_host"]),
				"name": "HOST" if bool(slot["is_host"]) else "P%d" % (i + 1),
			})
		else:
			var bot_index: int = clampi(i - 1, 0, BOT_HEROES.size() - 1)
			roster_slots.append({
				"slot": i,
				"peer_id": 0,
				"hero_id": BOT_HEROES[bot_index],
				"is_bot": true,
				"is_host": false,
				"name": BOT_NAMES[bot_index],
			})
	return {
		"slots": roster_slots,
		"difficulty": difficulty,
		"seed": seed_value,
		"duration": duration,
	}


func to_dict() -> Dictionary:
	var slot_copies: Array[Dictionary] = []
	for slot: Dictionary in slots:
		slot_copies.append(slot.duplicate())
	return {"slots": slot_copies, "difficulty": difficulty}


func from_dict(state: Dictionary) -> void:
	clear()
	if state.get("difficulty") is String and DIFFICULTIES.has(String(state["difficulty"])):
		difficulty = String(state["difficulty"])
	var incoming: Variant = state.get("slots", [])
	if incoming is Array:
		for i in mini((incoming as Array).size(), MAX_SLOTS):
			var entry: Variant = (incoming as Array)[i]
			if not (entry is Dictionary):
				continue
			var slot: Dictionary = entry
			slots[i] = {
				"occupied": bool(slot.get("occupied", false)),
				"peer_id": int(slot.get("peer_id", 0)),
				"hero_id": _safe_hero(String(slot.get("hero_id", "volt"))),
				"ready": bool(slot.get("ready", false)),
				"is_host": bool(slot.get("is_host", false)),
			}


func _safe_hero(hero_id: String) -> String:
	return hero_id if HERO_IDS.has(hero_id) else "volt"
