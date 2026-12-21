extends RefCounted
## Tiny base for test suites. tests/run_tests.gd runs every test_* method.

var failures: Array[String] = []


func check(condition: bool, message: String) -> void:
	if condition:
		return
	failures.append(message)
	push_error("FAIL: " + message)


func check_eq(actual: Variant, expected: Variant, message: String) -> void:
	check(actual == expected, "%s (expected %s, got %s)" % [message, str(expected), str(actual)])


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree
