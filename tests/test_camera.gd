extends "res://tests/suite.gd"
## T01 checks: third-person camera keeps full distance in the open and
## pulls in front of walls instead of clipping through them.

func test_camera_free_distance() -> void:
	var nodes: Array = _spawn_rig()
	var rig: ThirdPersonCamera = nodes[0]
	var target: Node3D = nodes[1]
	for _i in 20:
		await _tree().physics_frame
	check(not rig.is_colliding(), "no wall: camera reports no collision")
	check(absf(rig.current_distance - rig.configured_distance) < 0.1, "no wall: full arm length")
	rig.queue_free()
	target.queue_free()
	await _tree().process_frame


func test_camera_avoids_wall() -> void:
	var nodes: Array = _spawn_rig()
	var rig: ThirdPersonCamera = nodes[0]
	var target: Node3D = nodes[1]

	var wall := StaticBody3D.new()
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(4.0, 4.0, 1.0)
	collision.shape = shape
	wall.add_child(collision)
	wall.position = Vector3(0.0, 2.0, 3.0)
	_tree().root.add_child(wall)

	for _i in 30:
		await _tree().physics_frame
	check(rig.is_colliding(), "wall behind: camera reports collision")
	check(rig.current_distance < rig.configured_distance - 0.5, "wall shortens the camera arm")
	check(rig.current_distance > 0.5, "camera stays out of the target")
	var camera: Camera3D = rig.get_camera()
	check(camera.global_position.z < 3.0, "camera stays in front of the wall")
	check(camera.global_position.z > target.global_position.z, "camera stays behind the target")

	rig.queue_free()
	target.queue_free()
	wall.queue_free()
	await _tree().process_frame


func test_camera_look_clamps_pitch() -> void:
	var nodes: Array = _spawn_rig()
	var rig: ThirdPersonCamera = nodes[0]
	var target: Node3D = nodes[1]
	rig.apply_look(Vector2(0.0, 100.0))
	var max_pitch: float = deg_to_rad(65.0)
	check(rig.pitch <= max_pitch + 0.001, "pitch clamps at max")
	rig.apply_look(Vector2(0.0, -100.0))
	var min_pitch: float = deg_to_rad(-35.0)
	check(rig.pitch >= min_pitch - 0.001, "pitch clamps at min")
	rig.queue_free()
	target.queue_free()
	await _tree().process_frame


func _spawn_rig() -> Array:
	var target := Node3D.new()
	target.name = "CameraTarget"
	_tree().root.add_child(target)
	var rig := ThirdPersonCamera.new()
	rig.name = "TestCameraRig"
	_tree().root.add_child(rig)
	rig.set_target(target)
	return [rig, target]
