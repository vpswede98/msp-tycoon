extends "res://tests/case.gd"
## The game is open twice on the same playthrough, or the player puts a backup there while it is played. What the other one has saved is never
## written over by itself. The second window is the same code once more, with a memory of its own.

static var HOME: String = "user://test_two_windows_%d" % OS.get_process_id()
var PATH: String = HOME + "/save.json"


func _begin() -> void:
	_empty(HOME)
	DirAccess.make_dir_recursive_absolute(HOME)
	Playthroughs.keep_in(HOME)
	SaveFile.forget(PATH)


func _empty(folder: String) -> void:
	if not HOME.begins_with("user://test_two_windows_") or not folder.begins_with(HOME) or not DirAccess.dir_exists_absolute(folder):
		return
	for name: String in DirAccess.get_directories_at(folder):
		_empty(folder.path_join(name))
	for name: String in DirAccess.get_files_at(folder):
		DirAccess.remove_absolute(folder.path_join(name))
	DirAccess.remove_absolute(folder)


func _another_window() -> GDScript:
	var out := GDScript.new()
	out.source_code = (load("res://net/save_file.gd") as GDScript).source_code.replace("class_name SaveFile\n", "")
	check(out.reload() == OK, "a second window")
	return out


func _day(path: String = PATH) -> int:
	var there: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return int((there as Dictionary)["day"]) if there is Dictionary else -1


func test_a_forgotten_window_writes_nothing_over_the_other() -> void:
	_begin()
	check(SaveFile.write({"version": 1, "day": 1}, PATH), "yesterday")
	var other: GDScript = _another_window()
	other.call("read", PATH)
	SaveFile.read(PATH)
	for day: int in [2, 3]:
		check(SaveFile.write({"version": 1, "day": day}, PATH), "played here")
	for turn: int in 3:
		check(not bool(other.call("write", {"version": 1, "day": 1}, PATH)), "the forgotten one does not get its way")
	equal([_day(), _day(PATH + ".old")], [3, 2], "both of what was played are there")
	check(str(other.get("last_error")).contains("somewhere else"), "and it is said: " + str(other.get("last_error")))
	equal(Array(DirAccess.get_files_at(HOME)), ["save.json", "save.json.old"], "with nothing left beside them")
	check(SaveFile.write({"version": 1, "day": 4}, PATH), "the one that is played goes on")


## Both began with nothing there.
func test_two_new_ones() -> void:
	_begin()
	var other: GDScript = _another_window()
	SaveFile.read(PATH)
	other.call("read", PATH)
	check(bool(other.call("write", {"version": 1, "day": 5}, PATH)), "the first")
	check(not SaveFile.write({"version": 1, "day": 1}, PATH), "the second")
	equal(_day(), 5, "the first is there")


## The player decides: this one stays here, and the other one gets a name of its own.
func test_both_are_kept() -> void:
	_begin()
	var h: GameHost = host()
	SaveFile.write(h.to_save(), PATH)
	Playthroughs.rename(Playthroughs.FIRST, "Lada")
	var other: GDScript = _another_window()
	other.call("read", PATH)
	h.submit(ConnectCableCommand.new("pc1/eth0", "switch/1"))
	other.call("write", h.to_save(), PATH)
	var theirs: String = FileAccess.get_sha256(PATH)
	var mine: GameHost = host()
	check(not SaveFile.write(mine.to_save(), PATH) and SaveFile.is_others(PATH), "refused")
	var kept: Dictionary = Playthroughs.keep_others(PATH)
	equal(kept.get("name", ""), "Lada, the other one", "kept with a name: " + Playthroughs.last_error)
	SaveFile.accept(PATH, str(kept["sum"]))
	check(SaveFile.write(mine.to_save(), PATH) and not SaveFile.is_others(PATH), "and then this one is written: " + SaveFile.last_error)
	var names: Dictionary = {}
	for entry: Dictionary in Playthroughs.all():
		names[str(entry["name"])] = FileAccess.get_sha256(Playthroughs.path_of(str(entry["id"])))
	equal(names.size(), 2, "two in the list")
	equal(names.get("Lada, the other one", ""), theirs, "the other one to the byte")
	# It writes once more after the player has decided.
	other.call("accept", PATH, FileAccess.get_md5(PATH))
	other.call("write", h.to_save(), PATH)
	check(not SaveFile.write(mine.to_save(), PATH), "that is a new question")


func test_what_cannot_be_played_stops_nobody() -> void:
	_begin()
	SaveFile.write({"version": 1, "day": 1}, PATH)
	var file: FileAccess = FileAccess.open(PATH, FileAccess.WRITE)
	file.store_string("{ half")
	file.close()
	check(SaveFile.write({"version": 1, "day": 2}, PATH) and _day() == 2, "written: " + SaveFile.last_error)
	equal(FileAccess.get_file_as_string(HOME + "/save_broken.json"), "{ half", "and the damaged one is kept")
	DirAccess.remove_absolute(PATH)
	check(SaveFile.write({"version": 1, "day": 3}, PATH) and _day() == 3, "nor does one that somebody has taken away")
	_empty(HOME)
