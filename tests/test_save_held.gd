extends "res://tests/case.gd"
## Another program, such as a virus scanner, can hold the save for a moment. It is still written.

static var PATH: String = "user://test_save_held_%d/" % OS.get_process_id() + "save.json"


func test_a_file_held_for_half_a_second() -> void:
	DirAccess.make_dir_recursive_absolute(PATH.get_base_dir())
	check(SaveFile.write({"version": 1, "day": 1}, PATH), "the first one is written")
	var thread := Thread.new()
	var held := Semaphore.new()
	thread.start(func() -> void:
		var file: FileAccess = FileAccess.open(PATH, FileAccess.READ)
		held.post()
		OS.delay_msec(500)
		file.close())
	held.wait()
	check(SaveFile.write({"version": 1, "day": 2}, PATH), "written although it was held: " + SaveFile.last_error)
	thread.wait_to_finish()
	equal(int(SaveFile.read(PATH).get("day", 0)), 2, "the new one is in place")
	DirAccess.remove_absolute(PATH)


## A save that is held when the game starts is a good save. It is read as soon as it is let go.
func test_a_save_held_when_the_game_starts() -> void:
	_clean()
	check(SaveFile.write({"version": 1, "day": 7}, PATH), "written")
	# On a busy computer the other program can be late in letting go. When it still runs after the game has given
	# up, the game was right to give up, and the round says nothing: it is played again.
	var day: int = 0
	for round: int in 6:
		var process: int = _hold(400)
		day = int(SaveFile.read(PATH).get("day", 0))
		var was_late: bool = OS.is_process_running(process)
		_wait_for(process)
		DirAccess.remove_absolute(PATH + ".held")
		if day == 7 or not was_late:
			break
	equal(day, 7, "read although it was held: " + SaveFile.last_error)
	check(not FileAccess.file_exists(PATH.get_base_dir().path_join("save_broken.json")), "nothing was set aside")
	_clean(true)


## Held for longer than anybody waits: it stays where it is, and no new game is written in its place.
func test_a_save_that_is_never_let_go() -> void:
	_clean()
	check(SaveFile.write({"version": 1, "day": 8}, PATH), "written")
	var process: int = _hold(4000)
	check(SaveFile.read(PATH).is_empty() and SaveFile.last_error != "", "not read, and the player is told")
	_wait_for(process)
	check(not SaveFile.write({"version": 1, "day": 0}, PATH), "a new game is not written over it")
	equal(int(SaveFile.read(PATH).get("day", 0)), 8, "it is still there the next time")
	check(SaveFile.write({"version": 1, "day": 9}, PATH), "and then saving works again")
	_clean(true)


## Two broken ones: the first is not lost when the second is set aside.
func test_two_broken_saves_are_both_kept() -> void:
	_clean()
	for text: String in ["not a save", "nor is this"]:
		var file: FileAccess = FileAccess.open(PATH, FileAccess.WRITE)
		file.store_string(text)
		file.close()
		check(SaveFile.read(PATH).is_empty(), "not read")
	var folder: String = PATH.get_base_dir()
	equal(FileAccess.get_file_as_string(folder.path_join("save_broken.json")), "not a save", "the first")
	equal(FileAccess.get_file_as_string(folder.path_join("save_broken_2.json")), "nor is this", "the second")
	_clean(true)


## Another program holds the file so that nobody else can open it, as a virus scanner or a backup does. The
## engine cannot hold one like that itself. Returns when it is held: a busy
## computer can need more than half a minute to start the other program.
func _hold(milliseconds: int, path: String = PATH) -> int:
	var file: String = ProjectSettings.globalize_path(path)
	var process: int = OS.create_process("powershell", ["-NoProfile", "-Command",
			"$f=[IO.File]::Open('%s','Open','ReadWrite','None'); Set-Content '%s.held' 1; Start-Sleep -Milliseconds %d; $f.Close()" % [file, file, milliseconds]])
	for wait: int in 1800:
		if FileAccess.file_exists(path + ".held"):
			break
		OS.delay_msec(50)
	check(FileAccess.file_exists(path + ".held"), "it is held")
	return process


func _wait_for(process: int) -> void:
	while OS.is_process_running(process):
		OS.delay_msec(50)


## Everything in a folder is removed here, so it has to be this test's own. When something else in the game does not compile, PATH is empty,
## and an empty path is the project itself.
func _is_own(folder: String) -> bool:
	return folder.begins_with("user://test_save_held_")


func _clean(done: bool = false) -> void:
	if not _is_own(PATH):
		check(false, "the test has no folder of its own")
		return
	var folder: String = PATH.get_base_dir()
	DirAccess.make_dir_recursive_absolute(folder)
	for name: String in DirAccess.get_files_at(folder):
		FileAccess.set_read_only_attribute(folder.path_join(name), false)
		DirAccess.remove_absolute(folder.path_join(name))
	if done:
		DirAccess.remove_absolute(folder)


## What was written and never got its name is the newest there is, and is not lost. A half one says nothing.
func test_what_never_got_its_name_is_found() -> void:
	_clean()
	_put(PATH + ".tmp", "{\"version\": 1, \"day\": 5}")
	equal(int(SaveFile.read(PATH).get("day", 0)), 5, "there is no other one")
	check(FileAccess.file_exists(PATH) and not FileAccess.file_exists(PATH + ".tmp"), "and it has its name now")
	_put(PATH + ".tmp", _save_text(6, 2, FileAccess.get_md5(PATH)))
	equal(int(SaveFile.read(PATH).get("day", 0)), 6, "it was written after the one in its place")
	_put(PATH + ".tmp", "{\"version\": 1, \"da")
	equal(int(SaveFile.read(PATH).get("day", 0)), 6, "a half one is not used")
	check(not FileAccess.file_exists(PATH + ".tmp"), "and is gone")
	_put(PATH + ".tmp", "{\"version\": 1, \"day\": 7}")
	check(SaveFile.erase(PATH), "a new game")
	check(SaveFile.read(PATH).is_empty(), "and nothing of the old one comes back")
	_clean(true)


## Held for longer than a save waits, while the game goes on: the player is told, and neither the old one nor the new one is lost.
func test_a_save_held_while_playing() -> void:
	_clean()
	check(SaveFile.write({"version": 1, "day": 2}, PATH), "written")
	var process: int = _hold(5000)
	var written: bool = SaveFile.write({"version": 1, "day": 3}, PATH)
	var was_held: bool = OS.is_process_running(process)
	_wait_for(process)
	DirAccess.remove_absolute(PATH + ".held")
	if was_held:
		check(not written and SaveFile.last_error.contains("another program"), "the player is told what it is: " + SaveFile.last_error)
	equal(int(SaveFile.read(PATH).get("day", 0)), 3, "the last evening is there the next time")
	check(SaveFile.write({"version": 1, "day": 4}, PATH), "and saving works again")
	_clean(true)


## Which of the two a scanner holds decides what the engine does to the other.
func test_the_new_file_is_held() -> void:
	_clean()
	check(SaveFile.write({"version": 1, "day": 2}, PATH), "written")
	_put(PATH + ".tmp", "{\"version\": 1, \"day\": 3}")
	var held: FileAccess = FileAccess.open(PATH + ".tmp", FileAccess.READ)
	# The engine takes the old one away first, and then cannot move the new one. So the new one must never be thrown away here.
	check(DirAccess.rename_absolute(PATH + ".tmp", PATH) != OK and not FileAccess.file_exists(PATH) and FileAccess.file_exists(PATH + ".tmp"), "only the new one is left")
	held.close()
	equal(int(SaveFile.read(PATH).get("day", 0)), 3, "whatever the engine did, the newest is read")
	_clean(true)


func _put(path: String, text: String) -> void:
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)
	file.close()


## A save as it lies on the disk: what day it is in it, its number, and which save it was written after.
func _save_text(day: int, no: int, after: String) -> String:
	return JSON.stringify({"version": 1, "day": day, "kept": {"no": no, "after": after}})


## Every way the three files can be left: whole, half, held by another program, or not there. The game gives the newest whole one, or says that
## one is held. It never says that there is none, and while one is held nothing is written over any of them.
func test_every_way_the_files_can_be_left() -> void:
	const NAMES: PackedStringArray = ["save.json", "save.json.tmp", "save.json.old"]
	const DAYS: PackedInt32Array = [2, 3, 1]
	var top: String = PATH.get_base_dir().path_join("ways")
	var held := PackedStringArray()
	var ways: Array[String] = []
	for a: String in ["W", "H", "L", "M"]:
		for b: String in ["W", "H", "L", "M"]:
			for c: String in ["W", "H", "L", "M"]:
				ways.append(a + b + c)
	for way: String in ways:
		var folder: String = top.path_join(way)
		DirAccess.make_dir_recursive_absolute(folder)
		for i: int in 3:
			var text: String = _save_text(DAYS[i], DAYS[i], _save_text(2, 2, "").md5_text() if i == 1 else "")
			if way[i] == "H":
				text = text.left(20)
			if way[i] != "M":
				_put(folder.path_join(NAMES[i]), text)
			if way[i] == "L":
				held.append(ProjectSettings.globalize_path(folder.path_join(NAMES[i])))
	var sign: String = ProjectSettings.globalize_path(top.path_join("held"))
	var list: String = ProjectSettings.globalize_path(top.path_join("list"))
	_put(list, "\n".join(held))
	var process: int = OS.create_process("powershell", ["-NoProfile", "-Command",
			"$f=@(Get-Content '%s' | ForEach-Object {[IO.File]::Open($_,'Open','ReadWrite','None')}); Set-Content '%s' $f.Count; while (Test-Path '%s') {Start-Sleep -Milliseconds 100}; $f | ForEach-Object {$_.Close()}" % [list, sign, sign]])
	for wait: int in 1800:
		if FileAccess.file_exists(sign) and FileAccess.get_file_as_string(sign).strip_edges() != "":
			break
		OS.delay_msec(50)
	equal(int(FileAccess.get_file_as_string(sign)), held.size(), "all of them are held")
	(SaveFile as GDScript).set("patience", PackedInt32Array([0]))
	var locked: Dictionary[String, String] = {}
	for way: String in ways:
		var path: String = top.path_join(way).path_join("save.json")
		var before: String = _files(path.get_base_dir())
		var day: int = int(SaveFile.read(path).get("day", 0))
		var why: String = SaveFile.last_error
		if way[0] == "L" or way[1] == "L" or (way[0] != "W" and way[2] == "L"):
			equal(day, 0, way + " is held")
			check(why.contains("Another program"), way + " says that it is held: " + why)
			check(not SaveFile.write({"version": 1, "day": 0}, path), way + ": no new game is written there")
			equal(_files(path.get_base_dir()), before, way + ": every file is as it was")
			locked[way] = path
			continue
		_check_way(way, path, day, why)
	DirAccess.remove_absolute(sign)
	_wait_for(process)
	for way: String in locked:
		var path: String = locked[way]
		var day: int = int(SaveFile.read(path).get("day", 0))
		_check_way(way.replace("L", "W"), path, day, SaveFile.last_error)
	(SaveFile as GDScript).set("patience", PackedInt32Array([0, 20, 40, 80, 160, 300, 400]))
	for way: String in ways:
		_empty(top.path_join(way))
	_empty(top)
	_clean(true)


## None of them is held.
func _check_way(way: String, path: String, day: int, why: String) -> void:
	var newest: int = 3 if way[1] == "W" else 2 if way[0] == "W" else 1 if way[2] == "W" else 0
	equal(day, newest, way + ": the newest whole one")
	if way == "MMM":
		equal(why, "", "none at all is not an error")
	elif newest == 0:
		check(why.contains("save_broken"), way + ": told that it is broken: " + why)
		check(FileAccess.file_exists(path.get_base_dir().path_join("save_broken.json")), way + ": and it is kept")
	elif newest == 1 and way.contains("H"):
		check(why.contains("save_broken"), way + ": told that it is an earlier one: " + why)
	else:
		equal(why, "", way + ": nothing to tell")
	equal(int(SaveFile.read(path).get("day", 0)), newest, way + ": the same the next time")
	# While the one before is held, the new one cannot have its name yet. It is found all the same.
	check(SaveFile.write({"version": 1, "day": 9}, path) != (way[2] == "L"), way + ": saving works: " + SaveFile.last_error)
	equal(int(SaveFile.read(path).get("day", 0)), 9, way + ": and that is the newest now")


func _files(folder: String) -> String:
	var out := PackedStringArray()
	for name: String in DirAccess.get_files_at(folder):
		out.append("%s %d" % [name, FileAccess.get_modified_time(folder.path_join(name))])
	return ", ".join(out)


func _empty(folder: String) -> void:
	if not _is_own(folder):
		return
	for name: String in DirAccess.get_files_at(folder):
		DirAccess.remove_absolute(folder.path_join(name))
	DirAccess.remove_absolute(folder)


## The game or the computer stops after each step of a save. Day 5 was in place, and day 6 is being written.
func test_stopped_at_every_step() -> void:
	var four: String = _save_text(4, 4, "")
	var five: String = _save_text(5, 5, four.md5_text())
	var six: String = _save_text(6, 6, five.md5_text())
	var steps: Array[Array] = [
		["before it begins", {"": five, ".old": four}, 5],
		["the new one is empty", {"": five, ".old": four, ".tmp": ""}, 5],
		["the new one is half", {"": five, ".old": four, ".tmp": six.left(30)}, 5],
		["the new one is whole", {"": five, ".old": four, ".tmp": six}, 6],
		["the oldest is gone", {"": five, ".tmp": six}, 6],
		["the one in place has made room", {".old": five, ".tmp": six}, 6],
		["it has its name", {"": six, ".old": five}, 6],
		["the first save there ever was", {".tmp": five}, 5],
		["after one that never got its name", {"": five, ".old": four, ".tmp": six, ".tmp2": _save_text(7, 7, five.md5_text())}, 7],
		["half, after one that never got its name", {".old": five, ".tmp": six, ".tmp2": six.left(30)}, 6],
		["what is left of an older one", {"": six, ".old": five, ".tmp": _save_text(4, 4, "x")}, 6],
	]
	for step: Array in steps:
		_clean()
		for end: String in step[1]:
			_put(PATH + end, step[1][end])
		equal(int(SaveFile.read(PATH).get("day", 0)), step[2], str(step[0]))
		check(not SaveFile.last_error.to_lower().contains("another program"), str(step[0]) + ": nothing is held")
		equal(int(SaveFile.read(PATH).get("day", 0)), step[2], str(step[0]) + ", and the next time")
		check(SaveFile.write({"version": 1, "day": 8}, PATH) and int(SaveFile.read(PATH).get("day", 0)) == 8, str(step[0]) + ": and it goes on")
	_clean(true)


## The new one is held three times running, and there is a whole save on the disk after each. Then it is let go.
func test_there_is_always_a_whole_one() -> void:
	_clean()
	(SaveFile as GDScript).set("patience", PackedInt32Array([0]))
	check(SaveFile.write({"version": 1, "day": 1}, PATH) and SaveFile.write({"version": 1, "day": 2}, PATH), "two evenings")
	for day: int in [3, 4, 5]:
		var held: FileAccess = FileAccess.open(PATH, FileAccess.READ) if FileAccess.file_exists(PATH) else null
		var written: bool = SaveFile.write({"version": 1, "day": day}, PATH)
		var whole: int = 0
		for name: String in DirAccess.get_files_at(PATH.get_base_dir()):
			var one: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH.get_base_dir().path_join(name)))
			whole = maxi(whole, int((one as Dictionary)["day"]) if one is Dictionary else 0)
		equal(whole, day, "day %d is there whole, written %s" % [day, written])
		if held != null:
			held.close()
	equal(int(SaveFile.read(PATH).get("day", 0)), 5, "the last evening is read")
	(SaveFile as GDScript).set("patience", PackedInt32Array([0, 20, 40, 80, 160, 300, 400]))
	_clean(true)


## A player copies a save onto save.json to start from it. Whatever lies beside it, and however old it is, that is the one that is played.
func test_a_copied_save_wins() -> void:
	_clean()
	for day: int in [40, 41, 42]:
		check(SaveFile.write({"version": 1, "day": day}, PATH), "played")
	_put(PATH + ".tmp", _save_text(43, 43, FileAccess.get_md5(PATH)))
	_put(PATH, "{\"version\": 1, \"day\": 7}")
	equal(int(SaveFile.read(PATH).get("day", 0)), 7, "one from before saves had numbers")
	check(not FileAccess.file_exists(PATH + ".tmp"), "what was begun after another one is gone")
	check(SaveFile.write({"version": 1, "day": 8}, PATH), "played on")
	_put(PATH, _save_text(3, 1, "x"))
	equal(int(SaveFile.read(PATH).get("day", 0)), 3, "one with a low number")
	# Copied while the game is on, and then the game is played further: the player says which it is to be.
	_put(PATH, _save_text(20, 900, "x"))
	check(not SaveFile.write({"version": 1, "day": 4}, PATH) and SaveFile.is_others(PATH), "nothing is written over it by itself")
	SaveFile.accept(PATH, FileAccess.get_md5(PATH))
	check(SaveFile.write({"version": 1, "day": 4}, PATH), "the game that is on is saved")
	DirAccess.remove_absolute(PATH)
	equal(int(SaveFile.read(PATH).get("day", 0)), 20, "the one that was copied there became the one before")
	_clean(true)


## A new game never gets the old one back, and one that cannot be used takes everything beside it along.
func test_nothing_comes_back() -> void:
	for put_aside: bool in [false, true]:
		_clean()
		for end: String in ["", ".tmp", ".tmp2", ".old"]:
			_put(PATH + end, _save_text(5, 5, ""))
		if put_aside:
			SaveFile.set_aside(PATH)
			equal(DirAccess.get_files_at(PATH.get_base_dir()).size(), 4, "all four are kept under other names")
			for name: String in DirAccess.get_files_at(PATH.get_base_dir()):
				check(name.begins_with("save_broken"), "kept: " + name)
		else:
			check(SaveFile.erase(PATH), "erased")
			equal(DirAccess.get_files_at(PATH.get_base_dir()).size(), 0, "nothing is left")
		equal(SaveFile.read(PATH), {}, "nothing comes back")
	# One from a newer game, with only its .tmp left, is given to the game, which sees that it is too new and puts it aside.
	_clean()
	_put(PATH + ".tmp", "{\"version\": 999, \"day\": 5}")
	var saved: Dictionary = SaveFile.read(PATH)
	equal(SaveFile.migrate(saved), {}, "it is too new")
	SaveFile.set_aside(PATH)
	check(SaveFile.write({"version": 1, "day": 1}, PATH), "a new game is saved")
	check(FileAccess.get_file_as_string(PATH.get_base_dir().path_join("save_broken.json")).contains("999"), "and the newer one is kept")
	_clean(true)


## The numbers are for the files alone: the game gets back exactly what it gave.
func test_what_is_read_is_what_was_written() -> void:
	_clean()
	var data: Dictionary = {"version": 1.0, "day": 5.0, "name": "Gävle"}
	check(SaveFile.write(data, PATH), "written")
	equal(SaveFile.read(PATH), data, "the same")
	equal(data.size(), 3, "and nothing was put in the game's own")
	_clean(true)


## The save was held when the game began, and the player starts over. The new game is saved every time and not only once.
func test_a_new_game_after_a_held_save() -> void:
	_clean()
	check(SaveFile.write({"version": 1, "day": 7}, PATH), "written")
	var process: int = _hold(4000)
	check(SaveFile.read(PATH).is_empty() and SaveFile.last_error != "", "not read")
	_wait_for(process)
	DirAccess.remove_absolute(PATH + ".held")
	check(SaveFile.erase(PATH), "started over")
	for day: int in [1, 2, 3]:
		check(SaveFile.write({"version": 1, "day": day}, PATH), "day %d is saved: %s" % [day, SaveFile.last_error])
	equal(int(SaveFile.read(PATH).get("day", 0)), 3, "and read")
	_clean(true)


## The same, and it is still held when he starts over. As soon as it is let go the new game is saved.
func test_a_new_game_while_the_save_is_held() -> void:
	_clean()
	check(SaveFile.write({"version": 1, "day": 7}, PATH), "written")
	var process: int = _hold(9000)
	check(SaveFile.read(PATH).is_empty() and SaveFile.last_error != "", "not read")
	(SaveFile as GDScript).set("patience", PackedInt32Array([0]))
	check(not SaveFile.erase(PATH) and OS.is_process_running(process), "it cannot be taken away yet")
	check(not SaveFile.write({"version": 1, "day": 1}, PATH), "nor saved")
	_wait_for(process)
	check(SaveFile.write({"version": 1, "day": 1}, PATH), "now it is: " + SaveFile.last_error)
	equal(int(SaveFile.read(PATH).get("day", 0)), 1, "and the old game is gone")
	(SaveFile as GDScript).set("patience", PackedInt32Array([0, 20, 40, 80, 160, 300, 400]))
	_clean(true)


## Another program has a file open for a moment just when the player starts over.
func test_starting_over_waits_for_a_held_file() -> void:
	for end: String in ["", ".tmp"]:
		_clean()
		_put(PATH, _save_text(5, 5, ""))
		_put(PATH + end, _save_text(5, 5, ""))
		var thread := Thread.new()
		var held := Semaphore.new()
		thread.start(func() -> void:
			var file: FileAccess = FileAccess.open(PATH + end, FileAccess.READ)
			held.post()
			OS.delay_msec(300)
			file.close())
		held.wait()
		check(SaveFile.erase(PATH), "gone, although save.json%s was held" % end)
		thread.wait_to_finish()
		equal(SaveFile.read(PATH), {}, "the old game does not come back")
	_clean(true)


## A save that somebody has write-protected and copied there.
func test_a_write_protected_save() -> void:
	_clean()
	_put(PATH, _save_text(100, 5, "x"))
	check(FileAccess.set_read_only_attribute(PATH, true) == OK, "write-protected")
	equal(int(SaveFile.read(PATH).get("day", 0)), 100, "read")
	for day: int in [101, 102, 103, 104]:
		check(SaveFile.write({"version": 1, "day": day}, PATH), "day %d is saved: %s" % [day, SaveFile.last_error])
	equal(int(SaveFile.read(PATH).get("day", 0)), 104, "and read")
	FileAccess.set_read_only_attribute(PATH + ".old", false)
	_put(PATH, _save_text(100, 5, "x"))
	FileAccess.set_read_only_attribute(PATH, true)
	check(SaveFile.erase(PATH), "and it can be started over from")
	FileAccess.set_read_only_attribute(PATH, false)
	_clean(true)


## The one in place is damaged, and what was written after it is whole: the player has lost nothing, and is told nothing.
func test_nothing_is_said_when_nothing_is_lost() -> void:
	_clean()
	_put(PATH, _save_text(60, 1, "").left(20))
	_put(PATH + ".tmp", _save_text(61, 2, "x"))
	equal(int(SaveFile.read(PATH).get("day", 0)), 61, "the newest is read")
	equal(SaveFile.last_error, "", "and nothing is said about an earlier one")
	check(FileAccess.file_exists(PATH.get_base_dir().path_join("save_broken.json")), "the damaged one is kept")
	_clean()
	_put(PATH, _save_text(60, 2, "").left(20))
	_put(PATH + ".old", _save_text(59, 1, ""))
	equal(int(SaveFile.read(PATH).get("day", 0)), 59, "the one before")
	check(SaveFile.last_error.contains("save_broken.json"), "that is told: " + SaveFile.last_error)
	_clean(true)


## A half .tmp that is held is not one to write over: there is another name.
func test_a_held_tmp_is_gone_round() -> void:
	_clean()
	_put(PATH, _save_text(5, 5, ""))
	_put(PATH + ".tmp2", _save_text(3, 3, "x"))
	_put(PATH + ".tmp", _save_text(4, 4, "x"))
	SaveFile.forget(PATH)  # it is another day
	var process: int = _hold(5000, PATH + ".tmp")
	check(SaveFile.write({"version": 1, "day": 6}, PATH), "written: " + SaveFile.last_error)
	check(OS.is_process_running(process), "while it was held")
	_wait_for(process)
	DirAccess.remove_absolute(PATH + ".tmp.held")
	equal(int(SaveFile.read(PATH).get("day", 0)), 6, "and read")
	# The newest whole one is never emptied to make room, also when it is the only name left.
	_clean()
	_put(PATH + ".old", _save_text(4, 4, ""))
	_put(PATH + ".tmp2", _save_text(5, 5, ""))
	_put(PATH + ".tmp", "{")
	SaveFile.forget(PATH)
	process = _hold(5000, PATH + ".tmp")
	SaveFile.write({"version": 1, "day": 6}, PATH)
	check(OS.is_process_running(process), "while it was held")
	check(FileAccess.get_file_as_string(PATH + ".tmp2").contains("\"day\":5"), "the newest whole one is as it was")
	_wait_for(process)
	_clean(true)


## The game cannot go on from the newest: the next one is tried, and the first is kept.
func test_one_the_game_cannot_use() -> void:
	var asked: Array[int] = []
	var takes: Callable = func(one: Dictionary) -> bool:
		asked.append(int(one["day"]))
		if int(one["version"]) > SaveFile.VERSION:
			return not SaveFile.migrate(one).is_empty()  # it says why
		return int(one["day"]) < 50
	_clean()
	_put(PATH, _save_text(60, 6, "a"))
	_put(PATH + ".old", _save_text(40, 5, "b"))
	equal(int(((SaveFile as GDScript).call("read", PATH, takes) as Dictionary).get("day", 0)), 40, "the one before is played")
	equal(asked, [60, 40], "the newest was tried first")
	check(SaveFile.last_error.contains("save_broken.json"), "and it is told: " + SaveFile.last_error)
	check(FileAccess.get_file_as_string(PATH.get_base_dir().path_join("save_broken.json")).contains("60"), "the newest is kept")
	check(SaveFile.write({"version": 1, "day": 41}, PATH) and int(SaveFile.read(PATH).get("day", 0)) == 41, "and it goes on")
	# From a newer game.
	_clean()
	_put(PATH, "{\"version\": 999, \"day\": 5}")
	equal((SaveFile as GDScript).call("read", PATH, takes), {}, "there is no other")
	check(SaveFile.last_error.contains("newer version") and SaveFile.last_error.contains("save_broken.json"), "why, and where it is: " + SaveFile.last_error)
	check(SaveFile.write({"version": 1, "day": 1}, PATH) and SaveFile.write({"version": 1, "day": 2}, PATH) and SaveFile.write({"version": 1, "day": 3}, PATH), "a new game")
	check(FileAccess.get_file_as_string(PATH.get_base_dir().path_join("save_broken.json")).contains("999"), "never writes over it")
	# One it cannot use, and the only other one is held: nothing is begun.
	_clean()
	_put(PATH, _save_text(60, 6, "a"))
	_put(PATH + ".old", _save_text(40, 5, "b"))
	var process: int = _hold(4000, PATH + ".old")
	equal((SaveFile as GDScript).call("read", PATH, takes), {}, "held")
	check(OS.is_process_running(process) and not SaveFile.write({"version": 1, "day": 1}, PATH), "and nothing is written")
	_wait_for(process)
	equal(int(((SaveFile as GDScript).call("read", PATH, takes) as Dictionary).get("day", 0)), 40, "the next time it is there")
	_clean(true)
