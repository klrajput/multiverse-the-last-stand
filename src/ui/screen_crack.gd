class_name ScreenCrack
extends Control
## "The screen cracks like glass and shows another dimension through the breaks."
## T08 upgrade: fracture wedges filled with hero colour + Fracture + void purple,
## thick dark cracks, bright edges. Tinted per hero by trigger(color).

const FEEL_DATA_PATH: String = "res://data/feel.json"
const VOID: Color = Color(0.105882, 0.0588235, 0.231373, 1.0)
const PAPER: Color = Color(0.968627, 0.956863, 1.0, 1.0)
const FRACTURE: Color = Color(0.0980392, 0.941176, 0.847059, 1.0)
const RIFT: Color = Color(0.42, 0.17, 1.0, 1.0)
const CRACK_COUNT: int = 4
const RAYS_PER_CRACK: int = 6
const SEGMENT_LENGTH: float = 26.0
const SEGMENTS_PER_RAY: int = 9

var _duration: float = 0.55
var _age: float = 0.0
var _active: bool = false
var _primary: Color = FRACTURE
var _cracks: Array[PackedVector2Array] = []
var _shards: Array[Dictionary] = []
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


func trigger(color: Color = FRACTURE) -> void:
	_primary = color
	size = get_viewport_rect().size
	_generate()
	_age = 0.0
	_active = true
	visible = true
	set_process(true)
	queue_redraw()


func is_active() -> bool:
	return _active


func cancel() -> void:
	_active = false
	visible = false
	set_process(false)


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
	_shards.clear()
	_impacts.clear()
	var width: float = maxf(size.x, 1.0)
	var height: float = maxf(size.y, 1.0)
	var palette: Array[Color] = [_primary, FRACTURE, RIFT]
	for c in CRACK_COUNT:
		var impact := Vector2(_rng.randf_range(0.22, 0.78) * width, _rng.randf_range(0.25, 0.75) * height)
		_impacts.append(impact)
		var ray_points: Array[PackedVector2Array] = []
		for r in RAYS_PER_CRACK:
			var angle: float = TAU * float(r) / float(RAYS_PER_CRACK) + _rng.randf_range(-0.35, 0.35)
			var points := PackedVector2Array()
			points.append(impact)
			var current: Vector2 = impact
			for s in SEGMENTS_PER_RAY:
				var jitter_angle: float = angle + _rng.randf_range(-0.26, 0.26)
				current += Vector2(cos(jitter_angle), sin(jitter_angle)) * (SEGMENT_LENGTH * _rng.randf_range(0.75, 1.35))
				points.append(current)
				if s == 3 and _rng.randf() < 0.55:
					var side: float = 1.0 if _rng.randf() < 0.5 else -1.0
					_cracks.append(_branch(current, angle + _rng.randf_range(0.5, 0.95) * side))
			ray_points.append(points)
			_cracks.append(points)
		for r in ray_points.size():
			var a: PackedVector2Array = ray_points[r]
			var b: PackedVector2Array = ray_points[(r + 1) % ray_points.size()]
			var depth: int = mini(4, mini(a.size(), b.size()) - 1)
			if depth < 2:
				continue
			var polygon := PackedVector2Array()
			polygon.append(impact)
			for i in range(1, depth + 1):
				polygon.append(a[i])
			for i in range(depth, 0, -1):
				polygon.append(b[i])
			var color: Color = palette[(c + r) % palette.size()]
			_shards.append({"polygon": polygon, "color": color})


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
	# Darken the screen slightly so the rifts read as "another dimension".
	draw_rect(Rect2(Vector2.ZERO, size), Color(VOID, 0.34 * alpha))
	# Rift wedges behind the cracks.
	for shard: Dictionary in _shards:
		var color: Color = shard["color"]
		var polygon: PackedVector2Array = shard["polygon"]
		var pulse: float = 0.7 + 0.3 * sin(_age * 26.0 + float(polygon.size()) * 1.7)
		draw_colored_polygon(polygon, Color(color.r, color.g, color.b, 0.3 * alpha * pulse))
	for impact in _impacts:
		draw_circle(impact, 150.0, Color(_primary, 0.12 * alpha))
		draw_circle(impact, 60.0, Color(PAPER, 0.10 * alpha))
	for crack in _cracks:
		draw_polyline(crack, Color(_primary, 0.5 * alpha), 9.0, true)
		draw_polyline(crack, Color(VOID, 0.92 * alpha), 4.5, true)
		draw_polyline(crack, Color(PAPER, alpha), 1.7, true)
