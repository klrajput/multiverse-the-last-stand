extends SceneTree
## Runs every test_*.gd in res://tests. Exits 1 if any check fails.
## Usage: godot --headless --path . --script tests/run_tests.gd

func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	SaveSystem.save_path = "user://test_save.json"
	SaveSystem.delete_save()
	Progression.instance.reload()
	var files: Array[String] = []
	var dir := DirAccess.open("res://tests")
	if dir == null:
		push_error("run_tests: cannot open res://tests")
		quit(1)
		return
	for file in dir.get_files():
		if file.begins_with("test_") and file.ends_with(".gd"):
			files.append(file)
	files.sort()

	var test_count: int = 0
	var failure_count: int = 0
	for file in files:
		var script: GDScript = load("res://tests/" + file)
		if script == null:
			push_error("run_tests: failed to load " + file)
			failure_count += 1
			continue
		var methods: Array[String] = []
		for method in script.get_script_method_list():
			var method_name: String = method["name"]
			if method_name.begins_with("test_"):
				methods.append(method_name)
		methods.sort()
		if methods.is_empty():
			push_error("run_tests: no test_* methods in " + file)
			failure_count += 1
			continue
		for method_name in methods:
			var suite: RefCounted = script.new()
			test_count += 1
			await suite.call(method_name)
			var suite_failures: Array = suite.get("failures")
			if suite_failures.is_empty():
				print("PASS  %s :: %s" % [file, method_name])
			else:
				failure_count += suite_failures.size()
				print("FAIL  %s :: %s (%d checks)" % [file, method_name, suite_failures.size()])

	SaveSystem.delete_save()
	SaveSystem.save_path = SaveSystem.DEFAULT_SAVE_PATH
	var status := "OK" if failure_count == 0 else "FAILED"
	print("TESTS: %d run, %d failed checks - %s" % [test_count, failure_count, status])
	quit(0 if failure_count == 0 else 1)
