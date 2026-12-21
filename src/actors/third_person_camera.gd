class_name ThirdPersonCamera
extends Node3D
## Orbit camera rig for the hero. Mouse/touch look rotates yaw and pitch;
## a physics ray pulls the camera in front of walls. Tuning: data/player.json.

const PLAYER_DATA_PATH: String = "res://data/player.json"

var yaw: float = 0.0
var pitch: float = 0.0
var configured_distance: float = 0.0
var current_distance: float = 0.0

var _config: Dictionary = {}
var _camera: Camera3D
var _target: Node3D
var _colliding: bool = false


func _ready() -> void:
	_config = _load_config()
	configured_distance = float(_config["distance"])
	current_distance = configured_distance
	pitch = deg_to_rad(float(_config["start_pitch_degrees"]))
	_camera = Camera3D.new()
	_camera.name = "Camera3D"
	_camera.fov = float(_config["fov"])
	_camera.current = true
	add_child(_camera)


func set_target(target: Node3D) -> void:
	_target = target
	if _target != null and not _config.is_empty():
		global_position = _target.global_position + Vector3(0.0, float(_config["height_offset"]), 0.0)


func apply_look(look: Vector2) -> void:
	if _config.is_empty():
		return
	yaw -= look.x
	pitch = clampf(
		pitch + look.y,
		deg_to_rad(float(_config["min_pitch_degrees"])),
		deg_to_rad(float(_config["max_pitch_degrees"]))
	)


func is_colliding() -> bool:
	return _colliding


func get_camera() -> Camera3D:
	return _camera


func _physics_process(delta: float) -> void:
	if _config.is_empty() or _camera == null:
		return
	if _target != null:
		var pivot: Vector3 = _target.global_position + Vector3(0.0, float(_config["height_offset"]), 0.0)
		var alpha: float = 1.0 - exp(-float(_config["follow_speed"]) * delta)
		global_position = global_position.lerp(pivot, alpha)
	rotation = Vector3(0.0, yaw, 0.0)

	var local_offset: Vector3 = Vector3(0.0, sin(pitch), cos(pitch)) * configured_distance
	var desired: Vector3 = global_position + global_transform.basis * local_offset
	_colliding = false

	var space := get_world_3d().direct_space_state
	if space != null:
		var query := PhysicsRayQueryParameters3D.create(
			global_position, desired, int(_config["collision_mask"])
		)
		if _target is CollisionObject3D:
			query.exclude = [(_target as CollisionObject3D).get_rid()]
		var hit: Dictionary = space.intersect_ray(query)
		if not hit.is_empty():
			_colliding = true
			var hit_position: Vector3 = hit["position"]
			var pull_back: Vector3 = (global_position - desired).normalized() * float(_config["collision_margin"])
			desired = hit_position + pull_back

	current_distance = global_position.distance_to(desired)
	_camera.global_position = desired
	_camera.look_at(global_position, Vector3.UP)


func _load_config() -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(PLAYER_DATA_PATH))
	if parsed is Dictionary and parsed.get("camera") is Dictionary:
		return parsed["camera"]
	push_error("third_person_camera: failed to parse camera data in " + PLAYER_DATA_PATH)
	return {}
