class_name LanProtocol
extends RefCounted
## T13 LAN protocol helpers shared by host, client and tests: input/snapshot
## encoding, display names from each player's perspective, client reconciliation
## and standings/results derived from a host snapshot.

const DEFAULT_PORT: int = 7777
const MAX_PLAYERS: int = 4
const SNAPSHOT_HZ: float = 20.0
const SNAPSHOT_INTERVAL: float = 1.0 / SNAPSHOT_HZ
const SNAP_DISTANCE: float = 2.5
const BLEND_THRESHOLD: float = 0.35
const BLEND_RATE: float = 6.0
const ARENA_HERO_IDS: Array[String] = ["volt", "titan", "phantom"]
const HERO_NAMES: Dictionary = {"volt": "VOLT", "titan": "TITAN", "phantom": "PHANTOM"}


static func hero_name(hero_id: String) -> String:
	return String(HERO_NAMES.get(hero_id, hero_id.to_upper()))


static func display_name(slot: int, local_slot: int, hero_id: String, is_bot: bool, is_host: bool) -> String:
	var hero: String = hero_name(hero_id)
	if slot == local_slot:
		return "YOU · " + hero
	if is_bot:
		return "BOT P%d · %s" % [slot + 1, hero]
	if is_host:
		return "HOST · " + hero
	return "P%d · %s" % [slot + 1, hero]


static func command_to_dict(command: InputCommand, yaw: float, sequence: int = 0) -> Dictionary:
	if command == null:
		command = InputCommand.new()
	return {
		"seq": sequence,
		"mx": command.move.x,
		"my": command.move.y,
		"yaw": yaw,
		"attack": command.attack,
		"ability_1": command.ability_1,
		"ability_2": command.ability_2,
		"ultimate": command.ultimate,
		"jump": command.jump,
		"dodge": command.dodge,
	}


static func dict_to_command(payload: Dictionary) -> InputCommand:
	var command := InputCommand.new()
	command.move = Vector2(float(payload.get("mx", 0.0)), float(payload.get("my", 0.0))).limit_length(1.0)
	command.attack = bool(payload.get("attack", false))
	command.ability_1 = bool(payload.get("ability_1", false))
	command.ability_2 = bool(payload.get("ability_2", false))
	command.ultimate = bool(payload.get("ultimate", false))
	command.jump = bool(payload.get("jump", false))
	command.dodge = bool(payload.get("dodge", false))
	return command


static func payload_yaw(payload: Dictionary) -> float:
	return float(payload.get("yaw", 0.0))


static func reconcile_position(predicted: Vector3, authoritative: Vector3, delta: float, snap_distance: float = SNAP_DISTANCE, blend_threshold: float = BLEND_THRESHOLD, blend_rate: float = BLEND_RATE) -> Dictionary:
	var offset: Vector3 = authoritative - predicted
	var distance: float = offset.length()
	if distance > snap_distance:
		return {"position": authoritative, "snapped": true, "distance": distance}
	if distance > blend_threshold:
		var weight: float = clampf(blend_rate * maxf(delta, 0.0), 0.0, 1.0)
		return {"position": predicted.lerp(authoritative, weight), "snapped": false, "distance": distance}
	return {"position": predicted, "snapped": false, "distance": distance}


static func sort_fighters(fighters: Array) -> Array[Dictionary]:
	var sorted: Array[Dictionary] = []
	for entry: Variant in fighters:
		if entry is Dictionary:
			sorted.append((entry as Dictionary).duplicate())
	sorted.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if int(a.get("kills", 0)) != int(b.get("kills", 0)):
			return int(a.get("kills", 0)) > int(b.get("kills", 0))
		if int(a.get("deaths", 0)) != int(b.get("deaths", 0)):
			return int(a.get("deaths", 0)) < int(b.get("deaths", 0))
		return int(a.get("slot", 0)) < int(b.get("slot", 0))
	)
	return sorted


static func build_standings(fighters: Array, local_slot: int) -> Array[Dictionary]:
	var sorted: Array[Dictionary] = sort_fighters(fighters)
	var standings: Array[Dictionary] = []
	for entry: Dictionary in sorted:
		var slot: int = int(entry.get("slot", 0))
		var hero_id: String = String(entry.get("hero_id", "volt"))
		var is_bot: bool = bool(entry.get("is_bot", false))
		var is_host: bool = bool(entry.get("is_host", false))
		standings.append({
			"name": String(entry.get("name", "P%d" % (slot + 1))),
			"display": display_name(slot, local_slot, hero_id, is_bot, is_host),
			"is_player": slot == local_slot,
			"slot": slot,
			"hero_id": hero_id,
			"color": _hero_color(hero_id),
			"kills": int(entry.get("kills", 0)),
			"deaths": int(entry.get("deaths", 0)),
			"alive": bool(entry.get("alive", true)),
		})
	return standings


static func player_rank(standings: Array[Dictionary]) -> int:
	for i in standings.size():
		if bool(standings[i].get("is_player", false)):
			return i + 1
	return standings.size()


static func build_results(snapshot: Dictionary, local_slot: int, duration_override: float = -1.0) -> Dictionary:
	var fighters: Array = snapshot.get("fighters", [])
	var standings: Array[Dictionary] = build_standings(fighters, local_slot)
	var rank: int = player_rank(standings)
	var victory: bool = rank == 1
	var local_kills: int = 0
	var local_deaths: int = 0
	for entry: Dictionary in standings:
		if bool(entry["is_player"]):
			local_kills = int(entry["kills"])
			local_deaths = int(entry["deaths"])
			break
	var duration: float = duration_override if duration_override > 0.0 else float(snapshot.get("duration", 240.0))
	var total_seconds: int = int(round(duration))
	var ordinal: String = _ordinal(rank)
	var subtitle: String = "%s place  ·  %d KO  ·  %d deaths" % [ordinal, local_kills, local_deaths]
	if victory:
		subtitle = "1st place  ·  %d KO  ·  %d deaths" % [local_kills, local_deaths]
	var stats: String = "TIME %02d:%02d  ·  KOs %d  ·  DEATHS %d  ·  RANK #%d / %d" % [total_seconds / 60, total_seconds % 60, local_kills, local_deaths, rank, standings.size()]
	var score_lines: Array[String] = []
	for i in standings.size():
		var entry: Dictionary = standings[i]
		score_lines.append("%d. %s  ·  %d KO  ·  %d D%s" % [i + 1, String(entry["display"]), int(entry["kills"]), int(entry["deaths"]), "   <-- YOU" if bool(entry["is_player"]) else ""])
	return {
		"victory": victory,
		"rank": rank,
		"subtitle": subtitle,
		"stats": stats,
		"score_text": "\n".join(score_lines),
		"standings": standings,
		"duration": duration,
	}


## Compact wire format for the 20 Hz state snapshot (keeps each packet below the
## ENet MTU; the verbose dictionary produced by ArenaMode.build_snapshot is what
## tests and the client logic see after decode).
static func encode_snapshot(snapshot: Dictionary) -> Dictionary:
	var rows: Array = []
	var fighters_raw: Variant = snapshot.get("fighters", [])
	if fighters_raw is Array:
		for entry_raw: Variant in fighters_raw:
			if not (entry_raw is Dictionary):
				continue
			var entry: Dictionary = entry_raw
			var hero_index: int = ARENA_HERO_IDS.find(String(entry.get("hero_id", "volt")))
			if hero_index < 0:
				hero_index = 0
			var flags: int = 0
			if bool(entry.get("is_bot", false)):
				flags |= 1
			if bool(entry.get("is_host", false)):
				flags |= 2
			if bool(entry.get("invulnerable", false)):
				flags |= 4
			rows.append([
				int(entry.get("slot", 0)), hero_index, flags,
				int(entry.get("kills", 0)), int(entry.get("deaths", 0)),
				1 if bool(entry.get("alive", true)) else 0,
				float(entry.get("respawn_left", 0.0)),
				entry.get("pos", Vector3.ZERO), float(entry.get("yaw", 0.0)), entry.get("velocity", Vector3.ZERO),
				float(entry.get("hp", 0.0)), float(entry.get("max_hp", 1.0)),
			])
	return {
		"v": 2,
		"t": float(snapshot.get("time_left", 0.0)),
		"d": float(snapshot.get("duration", 240.0)),
		"f": bool(snapshot.get("finished", false)),
		"k": snapshot.get("kill_feed", []),
		"s": rows,
		"df": String(snapshot.get("difficulty", "normal")),
	}


static func decode_snapshot(wire: Dictionary) -> Dictionary:
	if int(wire.get("v", 0)) != 2:
		return wire
	var fighters: Array[Dictionary] = []
	var rows_raw: Variant = wire.get("s", [])
	if rows_raw is Array:
		for row_raw: Variant in rows_raw:
			if not (row_raw is Array):
				continue
			var row: Array = row_raw
			if row.size() < 12:
				continue
			var flags: int = int(row[2])
			var hero_index: int = clampi(int(row[1]), 0, ARENA_HERO_IDS.size() - 1)
			fighters.append({
				"slot": int(row[0]),
				"hero_id": ARENA_HERO_IDS[hero_index],
				"is_bot": (flags & 1) != 0,
				"is_host": (flags & 2) != 0,
				"is_remote": false,
				"peer_id": 0,
				"name": "",
				"display": "",
				"kills": int(row[3]),
				"deaths": int(row[4]),
				"alive": int(row[5]) != 0,
				"respawn_left": float(row[6]),
				"pos": row[7],
				"yaw": float(row[8]),
				"velocity": row[9],
				"hp": float(row[10]),
				"max_hp": float(row[11]),
				"invulnerable": (flags & 4) != 0,
			})
	var feed_in: Variant = wire.get("k", [])
	var feed: Array[String] = []
	if feed_in is Array:
		for line: Variant in feed_in:
			feed.append(String(line))
	return {
		"time_left": float(wire.get("t", 0.0)),
		"duration": float(wire.get("d", 240.0)),
		"finished": bool(wire.get("f", false)),
		"kill_feed": feed,
		"fighters": fighters,
		"difficulty": String(wire.get("df", "normal")),
	}


static func _ordinal(value: int) -> String:
	match value:
		1:
			return "1st"
		2:
			return "2nd"
		3:
			return "3rd"
		_:
			return "%dth" % value


static func _hero_color(hero_id: String) -> Color:
	match hero_id:
		"titan":
			return Color(1.0, 0.419608, 0.101961, 1.0)
		"phantom":
			return Color(1.0, 0.180392, 0.533333, 1.0)
		_:
			return Color(1.0, 0.898039, 0.0, 1.0)
