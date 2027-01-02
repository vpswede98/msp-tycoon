extends "res://tests/test_two_games.gd"
## What stands in the files and in the constants is the same for every game that is played before the window is closed. No game may change it.

const PARTS: PackedStringArray = ["res://sim", "res://net", "res://game", "res://ui"]


## Played in the file it belongs to.
func test_one_game_after_another() -> void:
	pass


func _scripts(folder: String, out: PackedStringArray = []) -> PackedStringArray:
	for name: String in DirAccess.get_files_at(folder):
		if name.ends_with(".gd"):
			out.append(folder.path_join(name))
	for name: String in DirAccess.get_directories_at(folder):
		_scripts(folder.path_join(name), out)
	return out


## Every list and table that is a constant, as text: {"file NAME": text}.
func _constants() -> Dictionary[String, String]:
	var out: Dictionary[String, String] = {}
	for folder: String in PARTS:
		for path: String in _scripts(folder):
			var all: Dictionary = (load(path) as GDScript).get_script_constant_map()
			for name: String in all:
				if typeof(all[name]) in [TYPE_ARRAY, TYPE_DICTIONARY] or typeof(all[name]) >= TYPE_PACKED_BYTE_ARRAY:
					out["%s %s" % [path.get_file(), name]] = str(all[name])
	return out


func test_a_game_changes_nothing_in_them() -> void:
	var before: Dictionary[String, String] = _constants()
	check(before.size() > 300, "the constants were found: %d" % before.size())
	spring("2")
	var after: Dictionary[String, String] = _constants()
	for name: String in before:
		check(after[name] == before[name], "%s was changed by a game: %s" % [name, after[name].left(200)])
	check(OutWork._files.size() > 10, "the files were read: %d" % OutWork._files.size())
	for path: String in OutWork._files:
		check(str(OutWork._files[path]) == str(Firm._read_json(path)), "%s is not what stands in the file any more" % path)


## Array() of a constant gives the constant's own list, the same one every time. Whoever keeps it takes a copy.
func test_nobody_keeps_the_list_of_a_constant() -> void:
	var kept := RegEx.create_from_string("(=|return|:) *Array\\([A-Z]\\w*(\\.[A-Z]\\w*)?\\)(?!\\.)")
	for folder: String in PARTS:
		for path: String in _scripts(folder):
			var number: int = 0
			for line: String in FileAccess.get_file_as_string(path).split("\n"):
				number += 1
				check(kept.search(line.get_slice("#", 0)) == null, "%s:%d: %s" % [path, number, line.strip_edges()])
