class_name ScreenCrack
extends Control
## Procedural "the screen cracks like glass" overlay for Volt's ultimate (T04).
## Shows glowing fracture cracks over a hint of another dimension; T08 refines it.

const FEEL_DATA_PATH: String = "res://data/feel.json"
const VOID: Color = Color(0.105882, 0.0588235, 0.231373, 1.0)
const PAPER: Color = Color(0.968627, 0.956863, 1.0, 1.0)
const FRACTURE: Color = Color(0.0980392, 0.941176, 0.847059, 1.0)
const CRACK_COUNT: int = 3
const RAYS_PER_CRACK: int = 5
const SEGMENT_LENGTH: float = 24.0
const SEGMENTS_PER_RAY: int = 8

var _duration: float = 0.55
var _age: float = 0.0
var _active: bool = false
var _cracks: Array[PackedVector2Array] = []
var _impacts: Array[Vector2] = []
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	set_process(false)
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(FEEL_DATA_PATH))
	if parsed is Dictionary:
		_duration = float(parsed.get("screen_crack_duration", 0.55))
	_rng.randomize()


func trigger() -> void:
	size = get_viewport_rect().size
	_generate()
	_age = 0.0
	_active = true
	visible = true
	set_process(true)
	queue_redraw()


func is_active() -> bool:
	return _active


func _process(delta: float) -> void:
	_age += delta
	if _age >= _duration:
		_active = false
		visible = false
		set_process(false)
		return
	queue_redraw()


func _generate() -> void:
	_cracks.clear()
	_impacts.clear()
	var width: float = maxf(size.x, 1.0)
	var height: float = maxf(size.y, 1.0)
	for _i in CRACK_COUNT:
		var impact := Vector2(_rng.randf_range(0.28, 0.72) * width, _rng.randf_range(0.3, 0.7) * height)
		_impacts.append(impact)
		for r in RAYS_PER_CRACK:
			var angle: float = TAU * float(r) / float(RAYS_PER_CRACK) + _rng.randf_range(-0.4, 0.4)
			var points := PackedVector2Array()
			var current: Vector2 = impact
			points.append(current)
			for s in SEGMENTS_PER_RAY:
				var jitter_angle: float = angle + _rng.randf_range(-0.28, 0.28)
				current += Vector2(cos(jitter_angle), sin(jitter_angle)) * (SEGMENT_LENGTH * _rng.randf_range(0.7, 1.35))
				points.append(current)
				if s == 3 and _rng.randf() < 0.5:
					var side: float = 1.0 if _rng.randf() < 0.5 else -1.0
					_cracks.append(_branch(current, angle + _rng.randf_range(0.5, 1.0) * side))
			_cracks.append(points)


func _branch(start: Vector2, angle: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	points.append(start)
	var current: Vector2 = start
	for _i in 3:
		var jitter_angle: float = angle + _rng.randf_range(-0.35, 0.35)
		current += Vector2(cos(jitter_angle), sin(jitter_angle)) * (SEGMENT_LENGTH * _rng.randf_range(0.6, 1.0))
		points.append(current)
	return points


func _draw() -> void:
	if _cracks.is_empty():
		return
	var t: float = clampf(_age / maxf(_duration, 0.001), 0.0, 1.0)
	var alpha: float = 1.0 - t * t
	for impact in _impacts:
		draw_circle(impact, 120.0, Color(FRACTURE, 0.07 * alpha))
		draw_circle(impact, 48.0, Color(PAPER, 0.07 * alpha))
	for crack in _cracks:
		draw_polyline(crack, Color(FRACTURE, 0.4 * alpha), 7.0, true)
		draw_polyline(crack, Color(VOID, 0.9 * alpha), 3.5, true)
		draw_polyline(crack, Color(PAPER, alpha), 1.5, true)
