extends SceneTree
## Runs every tests/test_*.gd and every method in it that starts with "test_".
##
##   godot --headless --path . --script res://tests/run_tests.gd
##
## With words after "--" only the files whose names hold one of them are run. A word that is the whole
## name of a file means that file alone. A word that no file has in its name counts as a failure.
## test_something@test_a_method runs that method alone, and test_something@2of3 the second third of them, so that a slow file can be
## run in several games at once.
##
## Prints one line per test and exits with code 1 if any test fails.

const TEST_DIR := "res://tests/"


## Catches what goes wrong inside a test. A method that stops half way records no failed
## check, so without this it would count as passed.
class Crashes extends Logger:
	var _lock := Mutex.new()
	var _seen := PackedStringArray()

	func _log_error(function: String, file: String, line: int, code: String, rationale: String,
			_editor_notify: bool, error_type: int, _backtraces: Array[ScriptBacktrace]) -> void:
		if error_type != ERROR_TYPE_SCRIPT:
			return
		_lock.lock()
		_seen.append("stopped by an error: %s (%s, %s:%d)" % [rationale if rationale != "" else code, function, file, line])
		_lock.unlock()

	func take() -> PackedStringArray:
		_lock.lock()
		var out: PackedStringArray = _seen.duplicate()
		_seen.clear()
		_lock.unlock()
		return out


func _init() -> void:
	var files: PackedStringArray = PackedStringArray()
	var only: PackedStringArray = PackedStringArray()
	var parts: Dictionary[String, PackedStringArray] = {}  # what to run of a file, by its name
	for word: String in OS.get_cmdline_user_args():
		var name_only: String = word.get_slice("@", 0)
		if word.contains("@"):
			parts[name_only + ".gd"] = parts.get(name_only + ".gd", PackedStringArray()) + PackedStringArray([word.get_slice("@", 1)])
		only.append(name_only)
	for file: String in DirAccess.get_files_at(TEST_DIR):
		if file.begins_with("test_") and file.ends_with(".gd") \
				and (only.is_empty() or Array(only).any(func(word: String) -> bool: return file == word + ".gd" or (file.contains(word) and not FileAccess.file_exists(TEST_DIR + word + ".gd")))):
			files.append(file)
	files.sort()
	var crashes := Crashes.new()
	OS.add_logger(crashes)
	var passed: int = 0
	var failed: int = 0
	for word: String in only:
		if not Array(files).any(func(file: String) -> bool: return file.contains(word)):
			print("FAIL  no test file is called %s" % word)
			failed += 1
	for file: String in files:
		var script: GDScript = load(TEST_DIR + file) as GDScript
		if script == null or not script.can_instantiate():
			print("FAIL  %s  (script did not load)" % file)
			failed += 1
			continue
		# When something does not compile, no test says anything, and one that cleans up after itself no longer knows its own folder: once
		# such a run emptied the project's. So nothing is run at all.
		var broken: PackedStringArray = crashes.take()
		if not broken.is_empty():
			print("FAIL  %s  (something in the game does not compile, so no more tests are run. After new files: --import)" % file)
			for problem: String in broken.slice(0, 5):
				print("        " + problem)
			failed += 1
			break
		var names: PackedStringArray = PackedStringArray()
		for method: Dictionary in script.get_script_method_list():
			var method_name: String = str(method["name"])
			if method_name.begins_with("test_") and not names.has(method_name):
				names.append(method_name)
		if parts.has(file):
			for asked_one: String in parts[file]:
				var share: PackedStringArray = asked_one.split("of")
				var is_share: bool = share.size() == 2 and share[0].is_valid_int() and share[1].is_valid_int()
				if not is_share and not names.has(asked_one):
					print("FAIL  %s  no test method is called %s" % [file, asked_one])
					failed += 1
			names = _only_these(names, parts[file])
		for method_name: String in names:
			var case: RefCounted = script.new() as RefCounted
			crashes.take()
			case.call(method_name)
			var problems: PackedStringArray = case.get("failures") as PackedStringArray
			problems.append_array(crashes.take())
			if problems.is_empty():
				passed += 1
				print("ok    %s  %s" % [file, method_name])
			else:
				failed += 1
				print("FAIL  %s  %s" % [file, method_name])
				for problem: String in problems:
					print("        " + problem)
	print("")
	print("%d passed, %d failed" % [passed, failed])
	OS.remove_logger(crashes)
	quit(1 if failed > 0 or passed == 0 else 0)


## The methods that are asked for: by name, or as "2of3".
func _only_these(names: PackedStringArray, asked: PackedStringArray) -> PackedStringArray:
	var out := PackedStringArray()
	for i: int in names.size():
		for one: String in asked:
			var share: PackedStringArray = one.split("of")
			var is_share: bool = share.size() == 2 and share[0].is_valid_int() and share[1].is_valid_int()
			if one == names[i] or (is_share and i % int(share[1]) == int(share[0]) - 1):
				out.append(names[i])
				break
	return out
