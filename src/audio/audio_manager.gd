class_name AudioManager
extends Node
## Pooled SFX player. Listens to EventBus and plays CC0 sounds with slight pitch
## variation. Mapping and volumes live in data/audio.json.

const AUDIO_DATA_PATH: String = "res://data/audio.json"
const FEEL_DATA_PATH: String = "res://data/feel.json"
const SLOT_EVENTS: Dictionary = {
	"basic": "arc_bolt",
	"special": "chain_lightning",
	"defensive": "static_dash",
	"ultimate": "ultimate_storm",
}

var last_pitch: float = 1.0
var last_event: String = ""

var _config: Dictionary = {}
var _streams: Dictionary = {}
var _players: Array[AudioStreamPlayer] = []
var _next: int = 0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _heavy_hitstop_min: float = 0.065


func _ready() -> void:
	_rng.randomize()
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(AUDIO_DATA_PATH))
	if not (parsed is Dictionary):
		push_error("audio_manager: failed to parse " + AUDIO_DATA_PATH)
		return
	_config = parsed
	var feel_parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(FEEL_DATA_PATH))
	if feel_parsed is Dictionary:
		_heavy_hitstop_min = float(feel_parsed.get("hitstop_heavy", 0.065))
	var events: Dictionary = _config.get("events", {})
	for event_name: String in events:
		var entry: Dictionary = events[event_name]
		var stream: AudioStream = load(String(entry["file"])) as AudioStream
		if stream == null:
			push_error("audio_manager: missing sound for " + event_name)
			continue
		_streams[event_name] = stream
	for i in int(_config.get("pool_size", 12)):
		var player := AudioStreamPlayer.new()
		player.name = "Sfx%d" % i
		add_child(player)
		_players.append(player)
	EventBus.instance.damage_dealt.connect(_on_damage_dealt)
	EventBus.instance.ability_used.connect(_on_ability_used)
	EventBus.instance.hero_action.connect(_on_hero_action)
	EventBus.instance.combatant_died.connect(_on_combatant_died)
	EventBus.instance.combatant_respawned.connect(_on_combatant_respawned)


func has_event(event_name: String) -> bool:
	return _streams.has(event_name)


func get_loaded_events() -> Array[String]:
	var names: Array[String] = []
	for event_name: String in _streams:
		names.append(event_name)
	names.sort()
	return names


func get_pool_size() -> int:
	return _players.size()


func get_stream_length(event_name: String) -> float:
	if not _streams.has(event_name):
		return 0.0
	return (_streams[event_name] as AudioStream).get_length()


func get_pitch_variation() -> float:
	return float(_config.get("pitch_variation", 0.0))


func play_event(event_name: String, pitch_override: float = -1.0) -> bool:
	if not _streams.has(event_name) or _players.is_empty():
		return false
	var entry: Dictionary = _config["events"][event_name]
	var player: AudioStreamPlayer = _players[_next]
	_next = (_next + 1) % _players.size()
	player.stream = _streams[event_name]
	var pitch: float = 1.0
	if pitch_override > 0.0:
		pitch = pitch_override
	else:
		var variation: float = get_pitch_variation()
		pitch = 1.0 + _rng.randf_range(-variation, variation)
	player.pitch_scale = clampf(pitch, 0.5, 2.0)
	player.volume_db = float(entry.get("volume_db", 0.0))
	last_pitch = player.pitch_scale
	last_event = event_name
	player.play()
	return true


func _on_damage_dealt(_target: Node, _amount: float, info: Dictionary) -> void:
	var heavy: bool = float(info.get("hitstop", 0.0)) >= _heavy_hitstop_min
	play_event("hit_heavy" if heavy else "hit_light")


func _on_ability_used(hero: Node, slot: String) -> void:
	if slot == "ultimate":
		var event_name: String = "ultimate_storm"
		if hero is Hero:
			match (hero as Hero).hero_id:
				"titan":
					event_name = "ultimate_charge"
				"phantom":
					event_name = "ultimate_shadow"
		play_event(event_name)
		return
	if SLOT_EVENTS.has(slot):
		play_event(SLOT_EVENTS[slot])


func _on_hero_action(_hero: Node, action: String) -> void:
	if action == "jump" or action == "dodge":
		play_event(action)


func _on_combatant_died(_actor: Node) -> void:
	play_event("dummy_death")


func _on_combatant_respawned(_actor: Node) -> void:
	play_event("dummy_respawn")
