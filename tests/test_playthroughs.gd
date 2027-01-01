extends "res://tests/case.gd"
## Several games side by side: the list, names, copies and what is thrown away. Everything lies in a folder of the test's own. The player's real
## save is only read, to see that nobody has touched it.

static var HOME: String = "user://test_playthroughs_%d" % OS.get_process_id()

var _real: String = OS.get_environment("APPDATA").replace("\\", "/") + "/Godot/app_userdata/MSP-Tycoon/save.json"


func _begin() -> void:
	_empty(HOME)
	DirAccess.make_dir_recursive_absolute(HOME)
	Playthroughs.keep_in(HOME)


## Only what this test has made itself.
func _empty(folder: String) -> void:
	if not HOME.begins_with("user://test_playthroughs_") or not folder.begins_with(HOME) or not DirAccess.dir_exists_absolute(folder):
		return
	for name: String in DirAccess.get_directories_at(folder):
		_empty(folder.path_join(name))
	for name: String in DirAccess.get_files_at(folder):
		DirAccess.remove_absolute(folder.path_join(name))
	DirAccess.remove_absolute(folder)


func _put(text: String, path: String) -> void:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)
	file.close()


func _list() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for entry: Dictionary in Playthroughs.all():
		out.append(Playthroughs.looked_at(entry))
	return out


func _of(id: String) -> Dictionary:
	for entry: Dictionary in _list():
		if str(entry["id"]) == id:
			return entry
	return {}


func _old(file: String) -> void:
	_put(FileAccess.get_file_as_string("res://tests/saves/%s.json" % file), Playthroughs.old_save)


func _everything_in(folder: String) -> Dictionary:
	var out: Dictionary = {}
	for name: String in DirAccess.get_files_at(folder):
		out[folder.path_join(name)] = "%s %d" % [FileAccess.get_sha256(folder.path_join(name)), FileAccess.get_modified_time(folder.path_join(name))]
	return out


func test_nobody_has_touched_the_real_save() -> void:
	var before: String = FileAccess.get_sha256(_real) if FileAccess.file_exists(_real) else ""
	_begin()
	_old("v8_september")
	var id: String = Playthroughs.begin("One")
	Playthroughs.saved(Playthroughs.path_of(id), host().to_save())
	Playthroughs.copy(Playthroughs.FIRST, "Two")
	Playthroughs.rename(Playthroughs.FIRST, "Three")
	Playthroughs.opened(Playthroughs.FIRST)
	Playthroughs.throw_away(Playthroughs.FIRST)
	_list()
	equal(FileAccess.get_sha256(_real) if FileAccess.file_exists(_real) else "", before, "the real save")
	check(not Playthroughs.old_save.begins_with("user://save"), "and it was never the one that was meant")
	_empty(HOME)


func test_nothing_there() -> void:
	_begin()
	check(Playthroughs.all().is_empty(), "an empty list")
	equal(DirAccess.get_directories_at(HOME).size(), 0, "and asking makes no folder")
	_empty(HOME)


## Everybody who has played has one. It is shown and played where it is.
func test_the_game_from_before() -> void:
	_begin()
	_old("v8_september")
	_put("the one before", Playthroughs.old_save + ".old")
	var before: Dictionary = _everything_in(HOME)
	var all: Array[Dictionary] = Playthroughs.all()
	equal(all.size(), 1, "one")
	check(not bool(all[0]["is_known"]), "nothing is known of it until it has been read")
	var entry: Dictionary = Playthroughs.looked_at(all[0])
	equal([entry["id"], entry["how"], entry["firm"], entry["day"], entry["money"], entry["place"]], [Playthroughs.FIRST, "good", "Norrbo Data", 241, 15002, "garage"], "what is in it")
	Playthroughs.remember(entry)
	var again: Dictionary = Playthroughs.all()[0]
	check(bool(again["is_known"]), "the next time the small file is enough")
	equal([again["name"], again["day"], again["money"]], ["Norrbo Data", 241, 15002], "and it says the same. It has the firm's name")
	check(Playthroughs.rename(Playthroughs.FIRST, "The first one"), "it can have another name")
	equal(Playthroughs.all()[0]["name"], "The first one", "which is shown")
	Playthroughs.opened(Playthroughs.FIRST)
	equal(_everything_in(HOME), before, "not a byte of it has changed, nor the time of it")
	var w: Dictionary = Playthroughs.words()
	equal(Playthroughs.where_text(again, w), "Autumn 2008, in the garage", "where in the story")
	equal(Playthroughs.date_text(again), "Thursday 25 September 2008", "and which day")
	# Somebody puts another save there.
	_old("v10_november")
	check(not bool(Playthroughs.all()[0]["is_known"]), "what was known was about another save")
	equal(Playthroughs.looked_at(Playthroughs.all()[0])["day"], 301, "so the new one is read")
	_empty(HOME)


func test_a_firm_without_a_name() -> void:
	_begin()
	_old("v5_online")
	equal(_of(Playthroughs.FIRST)["name"], "My firm", "it is called something")
	_empty(HOME)


func test_every_old_save_can_be_shown() -> void:
	_begin()
	var w: Dictionary = Playthroughs.words()
	for file: String in DirAccess.get_files_at("res://tests/saves"):
		if not file.ends_with(".json"):
			continue
		_old(file.get_basename())
		var entry: Dictionary = _of(Playthroughs.FIRST)
		equal(entry["how"], "good", file)
		var where: String = Playthroughs.where_text(entry, w)
		check(where.contains("200") and not where.contains("{"), "%s: %s" % [file, where])
	for place: String in ["garage", "clinic", "office", "mill", "school", ChurchyardPlay.PLACE, Auction.SITE, Roofs.SITE, SpringJob.SITE]:
		check((w["where"] as Dictionary).has(place), "there are words for %s" % place)
	_empty(HOME)


func test_a_new_one_and_what_the_game_writes() -> void:
	_begin()
	_old("v8_september")
	var before: Dictionary = _everything_in(HOME)
	var id: String = Playthroughs.begin("  Lada   Data\n")
	check(id != "", "begun: " + Playthroughs.last_error)
	equal(_of(id)["how"], "new", "nothing has been done in it")
	equal(_of(id)["name"], "Lada Data", "the name on one line")
	check(Playthroughs.can_open(_of(id)), "it can be opened")
	equal(Playthroughs.where_text(_of(id), Playthroughs.words()), "Not begun yet", "and the list says so")
	var h: GameHost = host()
	h.submit(SetFirmNameCommand.new("Norrbo"))
	var path: String = Playthroughs.path_of(id)
	check(SaveFile.write(h.to_save(), path), "saved")
	Playthroughs.saved(path, h.to_save())
	var entry: Dictionary = Playthroughs.all()[0]
	equal([entry["id"], entry["name"], entry["money"], entry["is_known"]], [id, "Lada Data", 8000, true], "the one played last is first, and the save is not read for it")
	equal(_everything_in(HOME), before, "the other one is as it was")
	Playthroughs.saved(HOME.path_join("somewhere/else/save.json"), h.to_save())
	Playthroughs.saved("user://somewhere_else.json", h.to_save())
	equal(Playthroughs.all().size(), 2, "a save that is none of them gets nothing beside it")
	_empty(HOME)


func test_names() -> void:
	_begin()
	var ids := PackedStringArray()
	for name: String in ["Åsa & Söner", "..\\..\\save", "a/b:c*d?\"<>|", "CON", "Привет", "東京の会社", "\u0627\u0644\u0634\u0631\u0643\u0629", "Åsa & Söner", ".", "👩‍🔧 Data"]:
		var id: String = Playthroughs.begin(name)
		check(id != "" and not ids.has(id), "begun: %s" % name)
		equal(_of(id).get("name", ""), name, "the name is kept")
		ids.append(id)
	equal(Playthroughs.all().size(), 10, "two can have the same name")
	equal(DirAccess.get_directories_at(Playthroughs.root).size(), 10, "each has a folder of its own there")
	equal(DirAccess.get_directories_at(HOME).size(), 1, "and nothing lies outside it")
	for name: String in ["", "   ", "\n\t", "\u200b"]:
		check(Playthroughs.begin(name) == "" and Playthroughs.last_error != "", "no name is no name")
		check(not Playthroughs.rename(ids[0], name) and Playthroughs.last_error != "", "nor for one that has one")
	equal(_of(ids[0])["name"], "Åsa & Söner", "which it still has")
	equal(Playthroughs.clean_name("x".repeat(100)).length(), 40, "forty letters at most")
	equal(Playthroughs.clean_name("a\u202eb"), "a b", "nothing turns the line round")
	equal(Playthroughs.copy_name("y".repeat(40)).length(), 40, "a copy of a long name fits")
	check(Playthroughs.copy_name("Lada") == "Lada, copy", Playthroughs.copy_name("Lada"))
	equal(Playthroughs.free_name(_list()), "My firm", "the name that is written in")
	Playthroughs.begin("my firm")
	equal(Playthroughs.free_name(_list()), "My firm 2", "and the next one")
	_empty(HOME)


func test_a_copy() -> void:
	_begin()
	_old("v8_september")
	var before: Dictionary = _everything_in(HOME)
	var id: String = Playthroughs.copy(Playthroughs.FIRST, "Before the sawmill")
	check(id != "", "made: " + Playthroughs.last_error)
	equal(_everything_in(HOME), before, "the first is as it was")
	var there: Dictionary = SaveFile.read(Playthroughs.path_of(id))
	var first: Dictionary = SaveFile.look(Playthroughs.old_save)["data"] as Dictionary
	equal(there, first, "the same game")
	check(host().load_save(there), "which can be played")
	equal([_of(id)["name"], _of(id)["day"]], ["Before the sawmill", 241], "and the list knows it")
	var h: GameHost = host()
	h.load_save(there)
	h.submit(EndDayCommand.new())
	SaveFile.write(h.to_save(), Playthroughs.path_of(id))
	equal(_everything_in(HOME), before, "playing the copy changes nothing in the first")
	_empty(HOME)


func test_thrown_away() -> void:
	_begin()
	var ids := PackedStringArray()
	for name: String in ["Keep", "Go", "Go"]:
		ids.append(Playthroughs.put_down(host().to_save(), name))
	var text: String = FileAccess.get_file_as_string(Playthroughs.path_of(ids[1]))
	check(Playthroughs.throw_away(ids[1]), "thrown away: " + Playthroughs.last_error)
	check(_of(ids[1]).is_empty() and Playthroughs.all().size() == 2, "it is gone from the list, and only that one")
	equal(FileAccess.get_file_as_string(Playthroughs.thrown_away.path_join(ids[1]).path_join("save.json")), text, "the whole of it is kept")
	# The one from before, twice: the second does not land on the first.
	for file: String in ["v8_september", "v10_november"]:
		_old(file)
		_put("before", Playthroughs.old_save + ".old")
		Playthroughs.rename(Playthroughs.FIRST, file)
		check(Playthroughs.throw_away(Playthroughs.FIRST), "thrown away: " + Playthroughs.last_error)
		check(_of(Playthroughs.FIRST).is_empty(), "gone, and the one before does not come back")
	for part: String in ["first", "first_2"]:
		equal(Array(DirAccess.get_files_at(Playthroughs.thrown_away.path_join(part))), ["about.json", "about.json.old", "save.json", "save.json.old"], "all of it is kept in " + part)
	equal(DirAccess.get_files_at(HOME).size(), 0, "and nothing is left")
	_empty(HOME)


## Somebody reads it, so that it cannot be moved.
func test_thrown_away_while_it_is_held() -> void:
	_begin()
	_old("v8_september")
	_put("before", Playthroughs.old_save + ".old")
	var id: String = Playthroughs.put_down(host().to_save(), "Held")
	var before: Dictionary = _everything_in(HOME)
	for one: String in [Playthroughs.FIRST, id]:
		var held: FileAccess = FileAccess.open(Playthroughs.path_of(one), FileAccess.READ)
		check(not Playthroughs.throw_away(one) and Playthroughs.last_error.contains("another program"), "not now, and why: " + Playthroughs.last_error)
		held.close()
		check(not _of(one).is_empty(), "it is still in the list")
	equal(_everything_in(HOME), before, "everything lies where it lay")
	check(Playthroughs.throw_away(Playthroughs.FIRST) and Playthroughs.throw_away(id), "and later it works")
	_empty(HOME)


## None of them stops the others.
func test_those_that_cannot_be_opened() -> void:
	_begin()
	_put("not a save", Playthroughs.old_save)
	var good: String = Playthroughs.put_down(host().to_save(), "Good")
	var newer: String = Playthroughs.begin("Newer")
	_put('{"version": 999, "firm": {"day": 3}}', Playthroughs.path_of(newer))
	var odd: String = Playthroughs.begin("Odd")
	_put('{"version": 11, "firm": {"day": "x", "money": null}}', Playthroughs.path_of(odd))
	var empty: String = Playthroughs.begin("Empty")
	_put("", Playthroughs.path_of(empty))
	var gone: String = Playthroughs.put_down(host().to_save(), "Gone")
	SaveFile.erase(Playthroughs.path_of(gone))
	DirAccess.make_dir_recursive_absolute(Playthroughs.root.path_join("somebody's folder"))
	_put("notes", Playthroughs.root.path_join("notes.txt"))
	var how: Dictionary = {}
	var w: Dictionary = Playthroughs.words()
	for entry: Dictionary in _list():
		how[entry["id"]] = entry["how"]
		var is_bad: bool = str(entry["how"]) != "good"
		equal(Playthroughs.trouble_text(entry, w) != "", is_bad, "%s: a sentence when something is wrong" % entry["name"])
		equal(Playthroughs.can_open(entry), not is_bad, "%s: opened only when it can be" % entry["name"])
	equal(how, {Playthroughs.FIRST: "broken", good: "good", newer: "newer", odd: "broken", empty: "broken", gone: "gone"}, "each")
	equal(FileAccess.get_file_as_string(Playthroughs.old_save), "not a save", "the list sets nothing aside")
	check(Playthroughs.copy(Playthroughs.FIRST, "Copy") == "" and Playthroughs.last_error != "", "no copy of a broken one")
	equal(Playthroughs.all().size(), 6, "nor half of one")
	check(Playthroughs.throw_away(Playthroughs.FIRST) and Playthroughs.throw_away(gone), "but they can be thrown away")
	_empty(HOME)


## The newest is damaged, and the one before it is whole. The game takes that one, and so does the list.
func test_damaged_with_one_before() -> void:
	_begin()
	var id: String = Playthroughs.put_down(host().to_save(), "Two")
	SaveFile.write(host().to_save(), Playthroughs.path_of(id))
	_put('{"version": 11, "firm": {', Playthroughs.path_of(id))
	equal(_of(id)["how"], "good", "the one before is there")
	# And what never got its name.
	DirAccess.rename_absolute(Playthroughs.path_of(id) + ".old", Playthroughs.path_of(id) + ".tmp")
	DirAccess.remove_absolute(Playthroughs.path_of(id))
	equal(_of(id)["how"], "good", "nor is that lost")
	_empty(HOME)


func test_about_is_only_for_show() -> void:
	_begin()
	var id: String = Playthroughs.put_down(host().to_save(), "Named")
	var about: String = Playthroughs.root.path_join(id).path_join("about.json")
	for text: String in ["", "{", "[1, 2]", '{"name": 7, "day": "x", "played": "yesterday", "of": [], "night": 3, "money": null}']:
		_put(text, about)
		var entry: Dictionary = _of(id)
		equal([entry["how"], entry["money"], entry["day"]], ["good", 8000, 0], "made from the save: '%s'" % text)
		Playthroughs.remember(entry)
		check(bool(Playthroughs.all()[0]["is_known"]), "and written again")
	DirAccess.remove_absolute(about)
	DirAccess.remove_absolute(about + ".old")
	equal(_of(id)["name"], "My firm", "without it there is no name")
	check(Playthroughs.rename(id, "Again"), "it can have one")
	equal(_of(id)["name"], "Again", "again")
	_empty(HOME)


## Another program has it so that nobody else can even read it.
func test_held() -> void:
	_begin()
	var ids := PackedStringArray([Playthroughs.put_down(host().to_save(), "Known"), Playthroughs.put_down(host().to_save(), "Unknown"), Playthroughs.put_down(host().to_save(), "Free")])
	for end: String in ["", ".old"]:
		DirAccess.remove_absolute(Playthroughs.root.path_join(ids[1]).path_join("about.json" + end))
	var ready: String = HOME.path_join("held")
	var process: int = OS.create_process("powershell", ["-NoProfile", "-Command",
			"$a=[IO.File]::Open('%s','Open','ReadWrite','None'); $b=[IO.File]::Open('%s','Open','ReadWrite','None'); Set-Content '%s' 1; Start-Sleep -Seconds 6; $a.Close(); $b.Close()"
			% [ProjectSettings.globalize_path(Playthroughs.path_of(ids[0])), ProjectSettings.globalize_path(Playthroughs.path_of(ids[1])), ProjectSettings.globalize_path(ready)]])
	for wait: int in 1200:
		if FileAccess.file_exists(ready):
			break
		OS.delay_msec(50)
	var w: Dictionary = Playthroughs.words()
	var known: Dictionary = _of(ids[0])
	var unknown: Dictionary = _of(ids[1])
	var free: Dictionary = _of(ids[2])
	var was_held: bool = OS.is_process_running(process)
	while OS.is_process_running(process):
		OS.delay_msec(50)
	check(was_held, "it was held all the time")
	equal([known["how"], known["name"], known["money"]], ["held", "Known", 8000], "what is known of it is shown")
	equal(unknown["how"], "held", "and the other one is there too")
	check(Playthroughs.trouble_text(known, w) != "" and Playthroughs.trouble_text(unknown, w) != Playthroughs.trouble_text(known, w), "each with its sentence")
	check(Playthroughs.can_open(known), "the game waits for it")
	equal(free["how"], "good", "the third is not stopped by them")
	equal(_of(ids[0])["how"], "good", "and later all is well")
	_empty(HOME)


func test_when_it_was_played() -> void:
	var w: Dictionary = Playthroughs.words()
	var shift: int = int(Time.get_time_zone_from_system()["bias"]) * 60
	var noon: int = Time.get_unix_time_from_datetime_string("2026-12-30T12:00:00") - shift
	equal(Playthroughs.played_text({"played": noon - 3600}, w, noon), "Played today at 11:00", "today")
	equal(Playthroughs.played_text({"played": noon - 13 * 3600}, w, noon), "Played yesterday at 23:00", "yesterday")
	equal(Playthroughs.played_text({"played": noon - 86400 * 40}, w, noon), "Played 20 November 2026 at 12:00", "long ago")


func test_thirty_of_them_are_listed_at_once() -> void:
	_begin()
	var save: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tests/saves/v10_november.json")) as Dictionary
	for i: int in 30:
		Playthroughs.put_down(save, "Number %d" % i)
	var from: int = Time.get_ticks_usec()
	var all: Array[Dictionary] = Playthroughs.all()
	var took: float = float(Time.get_ticks_usec() - from) / 1000.0
	equal(all.size(), 30, "thirty")
	check(all.all(func(entry: Dictionary) -> bool: return bool(entry["is_known"])), "and no save had to be read")
	print("      thirty playthroughs listed in %.1f ms" % took)
	check(took < 250.0, "listed in %.1f ms" % took)
	_empty(HOME)


## Nobody but this game reads or writes about.json, and still it can be held, cut short, or empty after the power went.
func test_the_name_is_never_lost() -> void:
	_begin()
	var save: Dictionary = host().to_save()
	for how: String in ["cut", "zeros", "empty", "gone"]:
		var id: String = Playthroughs.begin("Named " + how)
		var path: String = Playthroughs.path_of(id)
		var about: String = path.get_base_dir().path_join("about.json")
		SaveFile.write(save, path)
		var zeros := PackedByteArray()
		zeros.resize(90)
		_put({"cut": "{\"name\": \"Nam", "zeros": zeros.get_string_from_ascii(), "empty": "", "gone": ""}[how], about)
		if how == "zeros":
			var file: FileAccess = FileAccess.open(about, FileAccess.WRITE)
			file.store_buffer(zeros)
			file.close()
		if how == "gone":
			DirAccess.remove_absolute(about)
		Playthroughs.saved(path, save)
		equal(_of(id)["name"], "Named " + how, how + ": the game that is on knows it")
		_put("{", about)
		Playthroughs.keep_in(HOME)  # another day
		equal(_of(id)["name"], "Named " + how, how + ": and the next time too")
	_empty(HOME)


## The same with another program that looks at the file again and again, some thousandths of a second at a time.
func test_the_name_while_the_file_is_held_now_and_then() -> void:
	_begin()
	var save: Dictionary = host().to_save()
	var id: String = Playthroughs.begin("Held now and then")
	var path: String = Playthroughs.path_of(id)
	SaveFile.write(save, path)
	var about: String = ProjectSettings.globalize_path(path.get_base_dir().path_join("about.json"))
	var ready: String = ProjectSettings.globalize_path(HOME.path_join("now"))
	var process: int = OS.create_process("powershell", ["-NoProfile", "-Command",
			"Set-Content '%s' 1; $t=[Diagnostics.Stopwatch]::StartNew(); while ($t.ElapsedMilliseconds -lt 5000) { try { $f=[IO.File]::Open('%s','Open','Read','None'); [Threading.Thread]::Sleep(3); $f.Close() } catch {} }" % [ready, about]])
	for wait: int in 1200:
		if FileAccess.file_exists(ready):
			break
		OS.delay_msec(50)
	var lost: int = 0
	var saves: int = 0
	while OS.is_process_running(process):
		saves += 1
		Playthroughs.saved(path, save)
		var there: Variant = JSON.parse_string(FileAccess.get_file_as_string(about)) if FileAccess.file_exists(about) else null
		lost += int(there is Dictionary and not (there as Dictionary).has("name"))
	check(saves > 20, "saved %d times meanwhile" % saves)
	equal(lost, 0, "the name was gone after so many of %d saves" % saves)
	equal(_of(id)["name"], "Held now and then", "and it is there in the end")
	_empty(HOME)


func test_the_clock_was_wrong() -> void:
	_begin()
	var ahead: String = Playthroughs.put_down(host().to_save(), "Ahead")
	var about: String = Playthroughs.root.path_join(ahead).path_join("about.json")
	var says: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(about)) as Dictionary
	says["played"] = Time.get_unix_time_from_system() + 365.0 * 86400.0
	_put(JSON.stringify(says), about)
	OS.execute("powershell", ["-NoProfile", "-Command", "(Get-Item '%s').LastWriteTime = (Get-Date).AddDays(365)" % ProjectSettings.globalize_path(Playthroughs.path_of(ahead))])
	check(int(Playthroughs.all()[0]["played"]) <= int(Time.get_unix_time_from_system()), "later than now is now")
	OS.delay_msec(1100)
	var now: String = Playthroughs.begin("Now")
	SaveFile.write(host().to_save(), Playthroughs.path_of(now))
	Playthroughs.saved(Playthroughs.path_of(now), host().to_save())
	equal(Playthroughs.all()[0]["name"], "Now", "the one that is played now is first")
	OS.delay_msec(1100)
	Playthroughs.opened(ahead)
	equal(Playthroughs.all()[0]["name"], "Ahead", "and the other one when it is played again")
	_empty(HOME)


func test_nothing_that_can_be_seen_is_no_name() -> void:
	_begin()
	for name: String in ["\u00a0\u00a0", "\u3164", "\u2800", "\u200d\u2060", "\u3000 \ufe0f", "\u115f\uffa0"]:
		check(Playthroughs.begin(name) == "" and Playthroughs.last_error != "", "%d is no name" % name.unicode_at(0))
	equal(Playthroughs.clean_name("a\u3164"), "a\u3164", "but it can be in one")
	equal(Playthroughs.clean_name("\u2764\ufe0f"), "\u2764\ufe0f", "and in a picture")
	_empty(HOME)


## The game was stopped while it made a copy, or a first save.
func test_half_a_copy_is_not_listed() -> void:
	_begin()
	_put("{\"version\": 11, \"fir", Playthroughs.root.path_join("k1").path_join("save.json.tmp"))
	DirAccess.make_dir_recursive_absolute(Playthroughs.root.path_join("k2"))
	equal(Playthroughs.all().size(), 0, "nothing of it is shown")
	var good: String = Playthroughs.put_down(host().to_save(), "Good")
	equal(DirAccess.get_directories_at(Playthroughs.root).size(), 3, "and nothing is left of one that worked")
	# The very first save of one that was begun: nothing is lost, and it can be begun again.
	var id: String = Playthroughs.begin("First")
	_put("{\"version\": 11, \"fir", Playthroughs.path_of(id) + ".tmp")
	equal(_of(id)["how"], "new", "not begun")
	check(SaveFile.read(Playthroughs.path_of(id), Callable(), true).is_empty() and SaveFile.last_error == "", "and nothing to say: " + SaveFile.last_error)
	check(not _of(good).is_empty(), "the other one is there")
	_empty(HOME)


func test_a_write_protected_folder() -> void:
	_begin()
	var id: String = Playthroughs.put_down(host().to_save(), "Protected")
	var folder: String = ProjectSettings.globalize_path(Playthroughs.root.path_join(id)).replace("/", "\\")
	OS.execute("icacls", [folder, "/deny", "%s:(OI)(CI)(W,D,DC)" % OS.get_environment("USERNAME")])
	var path: String = Playthroughs.root.path_join(id)
	if DirAccess.rename_absolute(path, path + "_tried") == OK:
		# An administrator can have the right to go past what a folder forbids. Then there is nothing here that stands in the way, and only the words can be looked at.
		print("      a folder that is protected can be moved all the same by whoever runs this, so that it is refused was not tested")
		equal(DirAccess.rename_absolute(path + "_tried", path), OK, "it is put back")
		OS.execute("icacls", [folder, "/remove:d", OS.get_environment("USERNAME")])
		var words: String = Playthroughs._failed("protected").format({"folder": folder})
		check(not words.contains("another program") and words.contains(id), "it says what it is, and which folder: " + words)
		check(Playthroughs.throw_away(id), "and it goes")
		_empty(HOME)
		return
	var is_gone: bool = Playthroughs.throw_away(id)
	var why: String = Playthroughs.last_error
	OS.execute("icacls", [folder, "/remove:d", OS.get_environment("USERNAME")])
	check(not is_gone and not why.contains("another program") and why.contains(id), "it says what it is, and which folder: " + why)
	check(Playthroughs.throw_away(id), "and later it goes")
	_empty(HOME)


## The size and the time are right, and there is nothing in it: the power went before the disk had it.
func test_empty_after_the_power_went() -> void:
	_begin()
	var h: GameHost = host()
	var id: String = Playthroughs.put_down(h.to_save(), "Zeros")
	var path: String = Playthroughs.path_of(id)
	SaveFile.read(path)
	Playthroughs.taken_up(path, SaveFile.look(path)["data"] as Dictionary)
	h.submit(ConnectCableCommand.new("pc1/eth0", "switch/1"))
	SaveFile.write(h.to_save(), path)
	Playthroughs.saved(path, h.to_save())
	for end: String in ["", ".old"]:
		var zeros := PackedByteArray()
		zeros.resize(FileAccess.get_file_as_bytes(path + end).size())
		var file: FileAccess = FileAccess.open(path + end, FileAccess.WRITE)
		file.store_buffer(zeros)
		file.close()
	var about: String = path.get_base_dir().path_join("about.json")
	var says: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(about)) as Dictionary
	says["of"] = "%d/%d" % [FileAccess.get_file_as_bytes(path).size(), FileAccess.get_modified_time(path)]
	_put(JSON.stringify(says), about)
	check(bool(Playthroughs.all()[0]["is_known"]), "the small file says that all is well")
	equal(_of(id)["how"], "broken", "and it is looked at all the same")
	Playthroughs.saved(path, h.to_save())  # what was written is known, whatever the disk has made of it
	check(bool(Playthroughs.all()[0]["is_known"]), "it says so once more")
	var entry: Dictionary = _of(id)
	equal(entry["how"], "broken", "and it is looked at all the same")
	var text: String = Playthroughs.trouble_text(entry, Playthroughs.words())
	var today: Dictionary = Time.get_datetime_dict_from_system()
	check(text.contains("%s %d %s" % [GameDate.WEEKDAYS[(int(today["weekday"]) + 6) % 7], int(today["day"]), GameDate.MONTHS[int(today["month"]) - 1]]), "there is one from today: " + text)
	check(Playthroughs.take_opened(id), "it is taken: " + Playthroughs.last_error)
	equal([_of(id)["how"], _of(id)["name"]], ["good", "Zeros"], "and can be played")
	equal((SaveFile.read(path)["cables"] as Array).size(), 0, "as it was when it was opened")
	check(FileAccess.file_exists(path.get_base_dir().path_join("save_broken_2.json")), "the damaged ones are kept")
	_empty(HOME)


## The copy from when it was opened: never beside the old save, never written over with the same or a damaged one, thrown away with the rest.
func test_the_one_from_when_it_was_opened() -> void:
	_begin()
	_old("v8_september")
	var before: Dictionary = _everything_in(HOME)
	var save: Dictionary = SaveFile.read(Playthroughs.old_save)
	Playthroughs.taken_up(Playthroughs.old_save, save)
	equal(_everything_in(HOME), before, "nothing new lies beside the old save")
	var kept: String = Playthroughs.root.path_join("first").path_join("save.json.opened")
	equal(SaveFile.look(kept)["data"], save, "it lies among the others")
	equal(FileAccess.get_sha256(Playthroughs.root.path_join("first").path_join("save_v8.json")), FileAccess.get_sha256(Playthroughs.old_save), "and the one from version 8, to the byte")
	var time: Dictionary = _everything_in(kept.get_base_dir())
	Playthroughs.taken_up(Playthroughs.old_save, SaveFile.read(Playthroughs.old_save))
	equal(_everything_in(kept.get_base_dir())[kept], time[kept], "the same one is not written twice")
	# It is played in this version, and opened again: what version 8 wrote stays as it was.
	var h: GameHost = host()
	h.load_save(save)
	h.submit(EndDayCommand.new())
	SaveFile.write(h.to_save(), Playthroughs.old_save)
	var sum: String = FileAccess.get_sha256(kept.get_base_dir().path_join("save_v8.json"))
	Playthroughs.taken_up(Playthroughs.old_save, SaveFile.read(Playthroughs.old_save))
	equal(FileAccess.get_sha256(kept.get_base_dir().path_join("save_v8.json")), sum, "version 8 is kept once")
	equal(SaveFile.look(kept + ".old")["data"], save, "and the one from the time before is there too")
	Playthroughs.taken_up(Playthroughs.old_save, {})
	check(str(SaveFile.look(kept)["how"]) == "good", "nothing is never written over it")
	# The old save goes.
	SaveFile.erase(Playthroughs.old_save)
	var entry: Dictionary = _of(Playthroughs.FIRST)
	check(str(entry["how"]) == "gone" and entry.has("opened_at"), "it is offered when the file is gone: %s" % entry["how"])
	check(Playthroughs.throw_away(Playthroughs.FIRST) and Playthroughs.all().is_empty(), "and thrown away with everything")
	_empty(HOME)


## Whole, and the game says no to it. The list says so once that is known.
func test_one_the_game_refuses() -> void:
	_begin()
	var save: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tests/saves/v10_november.json")) as Dictionary
	save.erase("devices")
	var id: String = Playthroughs.begin("Refused")
	var path: String = Playthroughs.path_of(id)
	_put(JSON.stringify(save), path)
	var before: String = FileAccess.get_sha256(path)
	equal(SaveFile.read(path, func(one: Dictionary) -> bool: return host().load_save(one), true), {}, "it is not played")
	check(SaveFile.last_error != "", "which is said")
	equal([FileAccess.get_sha256(path), DirAccess.get_files_at(path.get_base_dir()).has("save_broken.json")], [before, false], "and it lies where it lay")
	Playthroughs.refuse(path)
	var entry: Dictionary = _of(id)
	check(str(entry["how"]) == "refused" and not Playthroughs.can_open(entry) and Playthroughs.trouble_text(entry, Playthroughs.words()) != "", "the list says so: %s" % entry["how"])
	_put(FileAccess.get_file_as_string("res://tests/saves/v10_november.json"), path)
	equal(_of(id)["how"], "good", "another one in its place is another matter")
	_empty(HOME)
