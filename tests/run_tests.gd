extends SceneTree
## Runs every tests/test_*.gd file and exits with a non-zero code on failure.
##
## Usage: godot --headless --path . --script res://tests/run_tests.gd

const TESTS_DIR := "res://tests"


func _initialize() -> void:
	var passed := 0
	var failed := 0
	for file in DirAccess.get_files_at(TESTS_DIR):
		if not (file.begins_with("test_") and file.ends_with(".gd")):
			continue
		var script: GDScript = load(TESTS_DIR.path_join(file))
		if script == null or not script.can_instantiate():
			failed += 1
			print("  FAIL  ", file.get_basename(), " (the test file doesn't compile)")
			continue
		for method in script.get_script_method_list():
			var test_name: String = method.name
			if not test_name.begins_with("test_"):
				continue
			var test_case: RefCounted = script.new()
			test_case.call(test_name)
			var label := "%s::%s" % [file.get_basename(), test_name]
			if test_case.failures.is_empty():
				passed += 1
				print("  ok    ", label)
			else:
				failed += 1
				print("  FAIL  ", label)
				for failure in test_case.failures:
					print("        ", failure)
	print("\n%d passed, %d failed" % [passed, failed])
	quit(1 if failed > 0 or passed == 0 else 0)
