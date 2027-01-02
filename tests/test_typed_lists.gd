extends "res://tests/case.gd"
## A list that is written out in a condition on one line loses its type: in a function that gives back Array[Dictionary], "return [one] if yes else others()"
## gives a list without a type, and whoever keeps it in a typed variable is stopped while the game runs. Nothing says so before that, so this looks for it.
## What is right is "return [one] as Array[Dictionary] if yes else others()".


func test_lists_in_a_condition_keep_their_type() -> void:
	var start := RegEx.create_from_string("^\\s*(static )?func .*->\\s*((?:Array|Dictionary)\\[.+\\]):\\s*(#.*)?$")
	var any_start := RegEx.create_from_string("^\\s*(static )?func ")
	var first := RegEx.create_from_string("^\\s*return (\\[.*?\\])( as [A-Za-z0-9_\\[\\], ]+?)? if .* else ")
	var last := RegEx.create_from_string("^\\s*return .* if .* else \\[[^<>=]*\\]\\s*$")
	var read: int = 0
	var todo: PackedStringArray = ["res://sim", "res://net", "res://game", "res://ui"]
	while not todo.is_empty():
		var folder: String = todo[-1]
		todo.remove_at(todo.size() - 1)
		for sub: String in DirAccess.get_directories_at(folder):
			todo.append(folder.path_join(sub))
		for file: String in DirAccess.get_files_at(folder):
			if not file.ends_with(".gd"):
				continue
			read += 1
			var typed: bool = false
			var no: int = 0
			for line: String in FileAccess.get_file_as_string(folder.path_join(file)).split("\n"):
				no += 1
				if any_start.search(line) != null:
					typed = start.search(line) != null
				if not typed or not line.contains("return "):
					continue
				var begins: RegExMatch = first.search(line)
				# "[a, b] < [c, d] if ..." compares two lists and gives back neither.
				if (begins != null and begins.get_string(2) == "" and not begins.get_string(1).contains("] < [")) or (last.search(line) != null and not line.get_slice(" else ", 1).contains("] as ")):
					check(false, "%s:%d loses the type of its list: %s" % [folder.path_join(file), no, line.strip_edges()])
	check(read > 300, "the scripts are read: %d" % read)
