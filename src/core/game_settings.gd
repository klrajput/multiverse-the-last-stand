class_name GameSettings
extends RefCounted
## Runtime settings for T04 (camera shake slider). Persistence arrives in T11.

static var camera_shake_scale: float = 1.0


static func reset_defaults() -> void:
	camera_shake_scale = 1.0
