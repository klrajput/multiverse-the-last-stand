class_name AimAssist
extends RefCounted
## T14 touch aim assist: gently rotates the camera yaw toward the best target
## inside a forward cone. Pure math; tuning lives in data/input.json ("aim_assist").
## Keyboard/mouse and bot input never use this.

const INPUT_DATA_PATH: String = "res://data/input.json"


static func load_config() -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(INPUT_DATA_PATH))
	if parsed is Dictionary and (parsed as Dictionary).get("aim_assist") is Dictionary:
		return (parsed as Dictionary)["aim_assist"] as Dictionary
	push_error("aim_assist: missing aim_assist config in " + INPUT_DATA_PATH)
	return {}


static func desired_yaw(origin: Vector3, target: Vector3) -> float:
	# Hero forward is (-sin(yaw), 0, -cos(yaw)).
	var dx: float = target.x - origin.x
	var dz: float = target.z - origin.z
	return atan2(-dx, -dz)


static func pick_target_yaw(camera_yaw: float, origin: Vector3, targets: Array[Vector3], config: Dictionary) -> Variant:
	if targets.is_empty() or not bool(config.get("enabled", true)):
		return null
	var max_range: float = float(config.get("range", 16.0))
	var min_range: float = float(config.get("min_range", 0.6))
	var cone: float = deg_to_rad(float(config.get("cone_degrees", 38.0)))
	var distance_weight: float = float(config.get("distance_weight", 0.01))
	var best_yaw: float = 0.0
	var best_score: float = INF
	for target: Vector3 in targets:
		var flat: Vector3 = target - origin
		flat.y = 0.0
		var distance: float = flat.length()
		if distance < min_range or distance > max_range:
			continue
		var yaw: float = desired_yaw(origin, target)
		var angle: float = absf(angle_difference(camera_yaw, yaw))
		if angle > cone:
			continue
		var score: float = angle + distance * distance_weight
		if score < best_score:
			best_score = score
			best_yaw = yaw
	return null if best_score == INF else best_yaw


static func assist_yaw(camera_yaw: float, origin: Vector3, targets: Array[Vector3], delta: float, config: Dictionary) -> float:
	if delta <= 0.0 or targets.is_empty() or not bool(config.get("enabled", true)):
		return camera_yaw
	var picked: Variant = pick_target_yaw(camera_yaw, origin, targets, config)
	if picked == null:
		return camera_yaw
	var target_yaw: float = float(picked)
	var max_step: float = deg_to_rad(float(config.get("turn_rate_degrees", 240.0))) * delta
	var diff: float = angle_difference(camera_yaw, target_yaw)
	return camera_yaw + clampf(diff, -max_step, max_step)
