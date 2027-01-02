class_name Playthroughs
extends RefCounted
## All the games somebody has going. Each lies in a folder of its own, <root>/<id>/save.json, with about.json beside it: its name, and what a list
## shows of it. SaveFile reads and writes the save. about.json is only for show. When it is missing, broken or older than the save, the list is
## made from the save itself.
##
## The game from before there were several, <old_save>, is one of them and stays where it is. Only its about lies among the others.
##
## An entry: {"id", "name", "named", "firm", "day", "place", "night", "money", "created", "played", "how", "is_sure"}.
## "how" is "good", "new" (not begun), "held", "broken", "newer", "refused" (whole, but the game cannot go on from it) or "gone". Until "is_sure" the
## save itself has not been looked at. "opened_at" is there when nothing newer can be read, and there is a copy from when it was opened.
##
## What else lies in the folder, also for the game from before: about.json.old, for the name alone. save.json.opened, the game as it was when it was
## last opened. save_v8.json, the game as it was before it was first saved by a newer version.

const FIRST := "first"            ## the id of the game from before
const SAVE_NAME := "save.json"
const ABOUT_NAME := "about.json"
const OPENED := ".opened"
const UNFINISHED := "unfinished_"  ## a folder that is being filled. It gets its own name last, so a list never shows half of one
const LONGEST_NAME := 40
const WORDS_PATH := "res://data/start.json"

## Tests put all three somewhere else with keep_in() before anything is asked.
static var root: String = "user://playthroughs"
static var old_save: String = "user://save.json"
static var thrown_away: String = "user://thrown_away"
## A sentence for the player about the last thing that went wrong, or "".
static var last_error: String = ""
## The one the game could not go on from, for the start screen to say so. "" when nobody was sent back.
static var sent_back: String = ""

## What this game last read or wrote of each about.json. The name is taken from here when the file cannot be read.
static var _known: Dictionary[String, Dictionary] = {}
## Those the game has said no to since it was started, and which save it was. After an update they are tried again.
static var _refused: Dictionary[String, String] = {}


## Everything in a folder of the test's own.
static func keep_in(folder: String) -> void:
	root = folder.path_join("playthroughs")
	old_save = folder.path_join("save.json")
	thrown_away = folder.path_join("thrown_away")
	_known.clear()
	_refused.clear()
	sent_back = ""


static func words() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(WORDS_PATH)) as Dictionary


static func path_of(id: String) -> String:
	return old_save if id == FIRST else root.path_join(id).path_join(SAVE_NAME)


## Where everything lies but the save itself, which for the game from before is somewhere else.
static func folder_of(id: String) -> String:
	return root.path_join(id)


static func opened_path(id: String) -> String:
	return folder_of(id).path_join(SAVE_NAME + OPENED)


## The playthrough a save belongs to, or "" for one that lies anywhere else.
static func id_of(path: String) -> String:
	if path == old_save:
		return FIRST
	if path.get_file() == SAVE_NAME and path.get_base_dir().get_base_dir() == root:
		return path.get_base_dir().get_file()
	return ""


## What the playthrough with this save is called.
static func name_at(path: String) -> String:
	var id: String = id_of(path)
	return str(_entry(id)["name"]) if id != "" else str(words()["first_name"])


## All of them, the one played last first. Only the small files are read here.
static func all() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if _has_file(old_save) or FileAccess.file_exists(opened_path(FIRST)):
		out.append(_entry(FIRST))
	if DirAccess.dir_exists_absolute(root):
		for id: String in DirAccess.get_directories_at(root):
			if id == FIRST or id.begins_with(UNFINISHED):
				continue
			var about: Dictionary = _read_about(id)
			if not about.is_empty() or _is_anything(path_of(id)):
				out.append(_entry(id, about))
	return in_order(out)


static func in_order(entries: Array[Dictionary]) -> Array[Dictionary]:
	var out: Array[Dictionary] = entries.duplicate()
	out.sort_custom(func(one: Dictionary, other: Dictionary) -> bool:
		if int(one["played"]) != int(other["played"]):
			return int(one["played"]) > int(other["played"])
		# In the same second: the ids are the time they were begun, and the one from before there were several is older than them all.
		if str(one["id"]) == FIRST or str(other["id"]) == FIRST:
			return str(other["id"]) == FIRST
		return str(one["id"]) > str(other["id"]))
	return out


## The same entry when the save itself has been looked at. It writes nothing, so it can be asked from another thread.
static func looked_at(entry: Dictionary) -> Dictionary:
	var out: Dictionary = entry.duplicate()
	var found: Dictionary = {}
	var id: String = str(entry["id"])
	# What is shown is known. All that is left to ask is whether the file can be opened, and is still the one that was written.
	var sum: String = FileAccess.get_md5(path_of(id)) if bool(entry["is_known"]) else ""
	if sum != "" and sum == str(entry["sum"]):
		out["how"] = "good"
	elif sum == "" and bool(entry["is_known"]):
		out["how"] = "held"
	else:
		found = SaveFile.look(path_of(id))
		out["how"] = str(found["how"])
	match str(out["how"]):
		"missing":
			out["how"] = "gone" if bool(entry["had_save"]) else "new"
		"good" when not found.is_empty():
			out.merge(_shown_of(found["data"] as Dictionary), true)
			out["is_known"] = true
			out["is_fresh"] = true
	if str(out["how"]) == "good" and str(_refused.get(id, "")) == _mark_of(path_of(id)) and _refused.has(id):
		out["how"] = "refused"
	if str(out["how"]) in ["broken", "refused", "gone"]:
		var before: Dictionary = SaveFile.look(opened_path(id))
		if str(before["how"]) == "good":
			out.merge(_shown_of(before["data"] as Dictionary), true)
			out["is_known"] = true
			out["is_fresh"] = false
			var is_last: bool = str(before["file"]) == opened_path(id) and int(entry["taken_up"]) > 0
			out["opened_at"] = int(entry["taken_up"]) if is_last else FileAccess.get_modified_time(str(before["file"]))
	out["name"] = called(out)
	out["is_sure"] = true
	return out


## Keep what looked_at() found, so that the big file is not read again next time.
static func remember(entry: Dictionary) -> void:
	if not bool(entry.get("is_fresh", false)):
		return
	var about: Dictionary = _read_about(str(entry["id"]))
	if about.is_empty():
		about = {"name": entry["named"], "created": entry["created"], "played": entry["played"]}
	if about.has("unread"):
		return
	for key: String in ["firm", "day", "place", "night", "money"]:
		about[key] = entry[key]
	_write_about(str(entry["id"]), about, true)


## True when the game can go on from it.
static func can_open(entry: Dictionary) -> bool:
	return str(entry["how"]) in ["good", "new", "held"]


## Begin a new one. Returns its id, or "" with a sentence in last_error. Its save is written by the game when something has been done.
static func begin(name: String) -> String:
	var clean: String = clean_name(name)
	if not _is_name(clean):
		return ""
	var id: String = _make_folder()
	if id == "":
		return ""
	if not _put_about(_unfinished(id), {"name": clean, "created": _now(), "played": _now()}) or not _finish(id):
		_give_up(id)
		last_error = _failed("write")
		return ""
	_date_those_ahead(id)
	return id


static func rename(id: String, name: String) -> bool:
	var clean: String = clean_name(name)
	if not _is_name(clean):
		return false
	var about: Dictionary = _read_about(id)
	if about.is_empty():
		about = {"created": _time_of(path_of(id)), "played": _time_of(path_of(id))}
	about["name"] = clean
	if about.has("unread") or not _write_about(id, about, false):
		last_error = _failed("rename")
		return false
	return true


## A copy of its own, made from the newest whole save. Returns its id, or "" with a sentence in last_error.
static func copy(id: String, name: String) -> String:
	var clean: String = clean_name(name)
	if not _is_name(clean):
		return ""
	var found: Dictionary = SaveFile.look(path_of(id))
	if str(found["how"]) != "good":
		last_error = _failed("copy")
		return ""
	return put_down(found["data"] as Dictionary, clean)


## Write a game down as a playthrough of its own. Returns its id, or "" with a sentence in last_error.
static func put_down(save: Dictionary, name: String) -> String:
	var clean: String = clean_name(name)
	if not _is_name(clean):
		return ""
	var id: String = _make_folder()
	if id == "":
		return ""
	var path: String = _unfinished(id).path_join(SAVE_NAME)
	var is_written: bool = SaveFile.write(save, path)
	SaveFile.forget(path)
	var about: Dictionary = {"name": clean, "created": _now(), "played": _now()}
	about.merge(_shown_of(save))
	about.merge(_signs_of(path))
	if not is_written or not _put_about(_unfinished(id), about) or not _finish(id):
		_give_up(id)
		last_error = _failed("write")
		return ""
	return id


## The save that somebody else has put at `path`, byte for byte, as a playthrough of its own. {"name", "sum"}, or {} with a sentence in last_error.
static func keep_others(path: String) -> Dictionary:
	last_error = ""
	var id: String = _make_folder()
	if id == "":
		return {}
	var to: String = _unfinished(id).path_join(SAVE_NAME)
	var name: String = _formed("other_name", name_at(path))
	var sum: String = FileAccess.get_md5(path)
	var about: Dictionary = {"name": name, "created": _now(), "played": _time_of(path)}
	if sum == "" or DirAccess.copy_absolute(path, to) != OK or FileAccess.get_md5(to) != sum or not _put_about(_unfinished(id), about) or not _finish(id):
		_give_up(id)
		last_error = _failed("copy")
		return {}
	return {"name": name, "sum": sum}


## The game has read this save and goes on from it. Before anything is written, it is kept once more as it is now, and, when it comes from an older
## version, once as it was then. `save` is what SaveFile.read() gave.
static func taken_up(path: String, save: Dictionary) -> void:
	var id: String = id_of(path)
	if id == "" or save.is_empty():
		return
	_refused.erase(id)
	DirAccess.make_dir_recursive_absolute(folder_of(id))
	var version: int = _whole(save.get("version", 0))
	var old: String = folder_of(id).path_join("save_v%d.json" % version)
	if version < SaveFile.VERSION and not FileAccess.file_exists(old):
		var sum: String = FileAccess.get_md5(path)
		if DirAccess.copy_absolute(path, old + SaveFile.NEW[0]) == OK and FileAccess.get_md5(old + SaveFile.NEW[0]) == sum and sum != "":
			DirAccess.rename_absolute(old + SaveFile.NEW[0], old)
		else:
			DirAccess.remove_absolute(old + SaveFile.NEW[0])
	# The one from the time before stays beside it, unless this is the same.
	var opened_file: String = opened_path(id)
	if SaveFile.look(opened_file).get("data", {}) != save and not SaveFile.write(save, opened_file, true):
		return
	var about: Dictionary = _read_about(id)
	if not about.has("unread"):
		about["taken_up"] = _now()
		_write_about(id, about, false)


## The game cannot go on from this one. The list says so from now on, and the start screen when it comes.
static func refuse(path: String) -> void:
	sent_back = id_of(path)
	if sent_back != "":
		_refused[sent_back] = _mark_of(path)


## Go back to how it was when it was last opened. What cannot be read is kept in its folder. False, with a sentence in last_error, when it cannot be done.
static func take_opened(id: String) -> bool:
	last_error = ""
	var found: Dictionary = SaveFile.look(opened_path(id))
	if str(found["how"]) != "good":
		last_error = _failed("copy")
		return false
	var path: String = path_of(id)
	for end: String in [SaveFile.BEFORE, SaveFile.NEW[1], SaveFile.NEW[0], ""]:
		if not FileAccess.file_exists(path + end):
			continue
		var number: int = 1
		var aside: String = folder_of(id).path_join(SaveFile.BROKEN_NAME % "")
		while FileAccess.file_exists(aside):
			number += 1
			aside = folder_of(id).path_join(SaveFile.BROKEN_NAME % ("_%d" % number))
		if DirAccess.rename_absolute(path + end, aside) != OK:
			last_error = _failed("take_opened")
			return false
	SaveFile.forget(path)
	if not SaveFile.write(found["data"] as Dictionary, path):
		last_error = _failed("write")
		return false
	_refused.erase(id)
	return true


## Put one with those that are thrown away. The game never removes anything from there. False, and nothing has changed, when it cannot be moved.
static func throw_away(id: String) -> bool:
	last_error = ""
	var to: String = thrown_away.path_join(id)
	var number: int = 1
	while DirAccess.dir_exists_absolute(to):
		number += 1
		to = thrown_away.path_join("%s_%d" % [id, number])
	if DirAccess.make_dir_recursive_absolute(thrown_away) != OK:
		last_error = _failed("write")
		return false
	if id != FIRST:
		if DirAccess.rename_absolute(folder_of(id), to) == OK:
			_known.erase(id)
			return true
		last_error = _failed("throw_away") if _can_write_in(folder_of(id)) else _failed("protected").format({"folder": ProjectSettings.globalize_path(folder_of(id))})
		return false
	if DirAccess.make_dir_recursive_absolute(to) != OK:
		last_error = _failed("write")
		return false
	# The one in place goes last. An older one that was left alone would come back in its place.
	var files: Dictionary[String, String] = {}
	if DirAccess.dir_exists_absolute(folder_of(FIRST)):
		for file: String in DirAccess.get_files_at(folder_of(FIRST)):
			files[folder_of(FIRST).path_join(file)] = to.path_join(file)
	for end: String in [SaveFile.BEFORE, SaveFile.NEW[1], SaveFile.NEW[0], ""]:
		if FileAccess.file_exists(old_save + end):
			files[old_save + end] = to.path_join(SAVE_NAME + end)
	var moved := PackedStringArray()
	for from: String in files:
		if DirAccess.rename_absolute(from, files[from]) != OK:
			for back: String in moved:
				DirAccess.rename_absolute(files[back], back)
			DirAccess.remove_absolute(to)
			last_error = _failed("throw_away")
			return false
		moved.append(from)
	DirAccess.remove_absolute(folder_of(FIRST))
	_known.erase(FIRST)
	SaveFile.forget(old_save)
	SaveFile.forget(opened_path(FIRST))
	return true


## The player is in it now.
static func opened(id: String) -> void:
	var about: Dictionary = _read_about(id)
	if about.is_empty():
		about = {"created": _time_of(path_of(id))}
	_date_those_ahead(id)
	if about.has("unread"):
		return
	about["played"] = _now()
	about.erase("not_after")
	_write_about(id, about, false)


## The game has written its save. One that is no playthrough, as in a test, has nothing beside it.
static func saved(path: String, save: Dictionary) -> void:
	var id: String = id_of(path)
	if id == "":
		return
	var about: Dictionary = _read_about(id)
	if about.is_empty():
		about = {"created": _now()}
	if about.has("unread"):
		return
	about["played"] = _now()
	about.erase("not_after")
	about.merge(_shown_of(save), true)
	_write_about(id, about, true, SaveFile.known_sum(path))


## What is written in when somebody begins a new one: a name that none of the others has.
static func free_name(entries: Array[Dictionary]) -> String:
	var w: Dictionary = words()
	var taken: Array = entries.map(func(entry: Dictionary) -> String: return str(entry["name"]).to_lower())
	var out: String = str(w["first_name"])
	var number: int = 1
	while taken.has(out.to_lower()):
		number += 1
		out = str(w["next_name"]).format({"number": number})
	return out


static func copy_name(name: String) -> String:
	return _formed("copy_name", name)


static func _formed(key: String, name: String) -> String:
	var form: String = str(words()[key])
	return form.format({"name": name.left(LONGEST_NAME - form.length() + "{name}".length()).strip_edges()})


## The name as it is kept: on one line, and no longer than there is room for. "" when there is nothing in it that can be seen.
static func clean_name(name: String) -> String:
	var out: String = ""
	for letter: String in name:
		var code: int = letter.unicode_at(0)
		# What cannot be seen, and what turns the rest of the line round.
		if code < 32 or (code >= 127 and code < 160) or (code >= 0x202A and code <= 0x202E) or (code >= 0x2066 and code <= 0x2069) or code in [0x200B, 0x200E, 0x200F, 0x2028, 0x2029, 0xFEFF]:
			letter = " "
		if letter != " " or not out.ends_with(" "):
			out += letter
	out = out.strip_edges().left(LONGEST_NAME).strip_edges()
	for letter: String in out:
		if not _is_unseen(letter.unicode_at(0)):
			return out
	return ""


## Letters that are there and leave no mark: wide and narrow spaces, joiners, the empty letters of Korean and Braille, and signs for the letter before.
static func _is_unseen(code: int) -> bool:
	return code <= 32 or code in [0xA0, 0xAD, 0x34F, 0x61C, 0x115F, 0x1160, 0x1680, 0x17B4, 0x17B5, 0x180E, 0x2800, 0x3000, 0x3164, 0xFEFF, 0xFFA0] \
			or (code >= 0x2000 and code <= 0x200F) or (code >= 0x2028 and code <= 0x202F) or (code >= 0x205F and code <= 0x206F) \
			or (code >= 0xFE00 and code <= 0xFE0F) or (code >= 0xE0000 and code <= 0xE0FFF)


# ---------------------------------------------------------------------------
# What a list says of one

## "Autumn 2008, at the sawmill"
static func where_text(entry: Dictionary, w: Dictionary) -> String:
	if str(entry["how"]) == "new":
		return str(w["not_begun"])
	var day: int = int(entry["day"])
	if day <= 0:
		return str(w["first_evening"])
	var date: Dictionary = GameDate.of(day)
	var season: String = "december"
	if int(date["month"]) < 12:
		season = ["winter", "winter", "spring", "spring", "spring", "summer", "summer", "summer", "autumn", "autumn", "autumn"][int(date["month"]) - 1]
	var season_text: String = str((w["seasons"] as Dictionary)[season]).format({"year": int(date["year"])})
	if bool(entry["night"]):
		return str(w["power_night"]).format({"season": season_text})
	var where: Dictionary = w["where"] as Dictionary
	return str(w["in_the_game"]).format({"season": season_text, "where": where.get(str(entry["place"]), where["garage"])})


## "Tuesday 16 September 2008"
static func date_text(entry: Dictionary) -> String:
	var date: Dictionary = GameDate.of(int(entry["day"]))
	return "%s %d" % [date["text"], int(date["year"])]


## When it was played, as somebody would say it `now`. Both are seconds since 1970.
static func played_text(entry: Dictionary, w: Dictionary, now: int = _now()) -> String:
	var shift: int = int(Time.get_time_zone_from_system()["bias"]) * 60
	var at: Dictionary = Time.get_datetime_dict_from_unix_time(int(entry["played"]) + shift)
	var time: String = "%02d:%02d" % [int(at["hour"]), int(at["minute"])]
	@warning_ignore("integer_division")
	var days: int = (now + shift) / 86400 - (int(entry["played"]) + shift) / 86400
	var forms: Dictionary = w["played"] as Dictionary
	if days == 0:
		return str(forms["today"]).format({"time": time})
	if days == 1:
		return str(forms["yesterday"]).format({"time": time})
	return str(forms["day"]).format({"time": time, "day": "%d %s %d" % [int(at["day"]), GameDate.MONTHS[int(at["month"]) - 1], int(at["year"])]})


## Why it cannot be opened, or has to wait. "" when nothing is wrong.
static func trouble_text(entry: Dictionary, w: Dictionary) -> String:
	var how: String = str(entry["how"])
	if how in ["good", "new"]:
		return ""
	if entry.has("opened_at"):
		return str((w["opened"] as Dictionary)[how]).format({"day": _day_said(int(entry["opened_at"]), _now())})
	var forms: Dictionary = w["trouble"] as Dictionary
	return str(forms["held_unknown"] if how == "held" and not bool(entry["is_known"]) else forms[how])


## "Tuesday 24 November", with the year when it is not this one. Both are seconds since 1970.
static func _day_said(when: int, now: int) -> String:
	var shift: int = int(Time.get_time_zone_from_system()["bias"]) * 60
	var at: Dictionary = Time.get_datetime_dict_from_unix_time(when + shift)
	var out: String = "%s %d %s" % [GameDate.WEEKDAYS[(int(at["weekday"]) + 6) % 7], int(at["day"]), GameDate.MONTHS[int(at["month"]) - 1]]
	return out if int(at["year"]) == int(Time.get_datetime_dict_from_unix_time(now + shift)["year"]) else "%s %d" % [out, int(at["year"])]


# ---------------------------------------------------------------------------

static func _entry(id: String, about: Dictionary = _read_about(id)) -> Dictionary:
	var path: String = path_of(id)
	var has_save: bool = _has_file(path)
	var is_known: bool = has_save and about.has("day") and str(about.get("of", "")) == _mark_of(path)
	var time: int = _time_of(path)
	var now: int = _now()
	var told: int = _whole(about.get("played", 0))
	# The clock of the computer has been wrong. What the other of the two says is right then, and when neither is, it was now, or at the latest
	# when it was first noticed.
	var is_ahead: bool = maxi(told, time) > now
	if is_ahead:
		var known: Array = [told, time].filter(func(when: int) -> bool: return when > 0 and when <= now)
		is_ahead = known.is_empty()
		told = int(known[0]) if not is_ahead else mini(now, _whole(about.get("not_after", now)))
		time = 0
	var had_save: bool = about.has("of") or FileAccess.file_exists(opened_path(id))
	var out: Dictionary = {"id": id, "is_ahead": is_ahead, "sum": str(about.get("sum", "")), "named": clean_name(str(about.get("name", ""))), "firm": str(about.get("firm", "")), "day": _whole(about.get("day", 0)),
			"place": str(about.get("place", "garage")), "night": about.get("night") is bool and bool(about["night"]), "money": _whole(about.get("money", 0)),
			"created": _whole(about.get("created", time)), "played": maxi(told, time),
			"had_save": had_save, "taken_up": _whole(about.get("taken_up", 0)), "is_known": is_known, "is_sure": false, "how": "good" if is_known else "held" if has_save else "gone" if had_save else "new"}
	out["name"] = called(out)
	return out


## What it is called: what somebody has named it, or else the name of the firm.
static func called(entry: Dictionary) -> String:
	for name: String in [str(entry["named"]), clean_name(str(entry["firm"]))]:
		if name != "":
			return name
	return str(words()["first_name"])


static func _shown_of(save: Dictionary) -> Dictionary:
	var firm: Dictionary = save.get("firm", {}) as Dictionary
	var place: Variant = save.get("place", null)
	var night: Variant = firm.get("night", null)
	return {"firm": str(firm.get("name", "")), "day": _whole(firm.get("day", 0)), "money": _whole(firm.get("money", 0)),
			"place": str((place as Dictionary).get("at", "garage")) if place is Dictionary else "garage",
			"night": night is Dictionary and str((night as Dictionary).get("state", "")) == "on"}


static func _whole(value: Variant) -> int:
	return int(value) if value is float or value is int else 0


static func _now() -> int:
	return int(Time.get_unix_time_from_system())


static func _failed(key: String) -> String:
	return str((words()["failed"] as Dictionary)[key])


static func _is_name(clean: String) -> bool:
	last_error = "" if clean != "" else _failed("name")
	return clean != ""


static func _has_file(path: String) -> bool:
	return FileAccess.file_exists(path) or [SaveFile.NEW[0], SaveFile.NEW[1], SaveFile.BEFORE].any(func(end: String) -> bool: return FileAccess.file_exists(path + end))


## Something somebody has played, and not only the beginning of a file.
static func _is_anything(path: String) -> bool:
	return FileAccess.file_exists(path) or FileAccess.file_exists(path + SaveFile.BEFORE) or (_has_file(path) and str(SaveFile.look(path)["how"]) != "missing")


## Those that seem to be played later than now would stay before the one that is opened now.
static func _date_those_ahead(but: String) -> void:
	for entry: Dictionary in all():
		if not bool(entry["is_ahead"]) or str(entry["id"]) == but:
			continue
		var about: Dictionary = _read_about(str(entry["id"]))
		if not about.has("unread") and (not about.has("not_after") or _whole(about["not_after"]) >= _now()):
			about["not_after"] = _now() - 1
			_write_about(str(entry["id"]), about, false)


static func _can_write_in(folder: String) -> bool:
	var path: String = folder.path_join("try")
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return false
	file.close()
	DirAccess.remove_absolute(path)
	return true


static func _time_of(path: String) -> int:
	for end: String in ["", SaveFile.NEW[0], SaveFile.NEW[1], SaveFile.BEFORE]:
		if FileAccess.file_exists(path + end):
			return FileAccess.get_modified_time(path + end)
	return 0


## What tells one save from the next without reading it. "" when it is not the one in place that would be played.
static func _mark_of(path: String) -> String:
	if not FileAccess.file_exists(path) or FileAccess.file_exists(path + SaveFile.NEW[0]) or FileAccess.file_exists(path + SaveFile.NEW[1]):
		return ""
	return "%d/%d" % [FileAccess.get_size(path), FileAccess.get_modified_time(path)]


## What is written in about.json to know the save again.
static func _signs_of(path: String) -> Dictionary:
	return {"of": _mark_of(path), "sum": FileAccess.get_md5(path) if FileAccess.file_exists(path) else ""}


static func _unfinished(id: String) -> String:
	return root.path_join(UNFINISHED + id)


## All of it is there: now it can be seen. A virus scanner may look at what was just written.
static func _finish(id: String) -> bool:
	for pause: int in SaveFile.PATIENCE:
		OS.delay_msec(pause)
		if DirAccess.rename_absolute(_unfinished(id), folder_of(id)) == OK:
			return true
	return false


static func _give_up(id: String) -> void:
	if DirAccess.dir_exists_absolute(_unfinished(id)):
		for file: String in DirAccess.get_files_at(_unfinished(id)):
			DirAccess.remove_absolute(_unfinished(id).path_join(file))
		DirAccess.remove_absolute(_unfinished(id))


## A name for a folder that no other has, also not among those that are thrown away. What belongs in it goes in _unfinished() first.
static func _make_folder() -> String:
	var stamp: String = Time.get_datetime_string_from_system().replace("-", "").replace(":", "").replace("T", "_")
	var id: String = stamp
	var number: int = 1
	while DirAccess.dir_exists_absolute(folder_of(id)) or DirAccess.dir_exists_absolute(_unfinished(id)) or DirAccess.dir_exists_absolute(thrown_away.path_join(id)):
		number += 1
		id = "%s_%d" % [stamp, number]
	if DirAccess.make_dir_recursive_absolute(_unfinished(id)) != OK:
		last_error = _failed("write")
		return ""
	return id


## {} when there is none, or nothing in it that can be used. {"unread": true} when another program holds it and nothing else is known: whoever
## gets that writes nothing, or the name would be lost.
static func _read_about(id: String) -> Dictionary:
	var path: String = folder_of(id).path_join(ABOUT_NAME)
	var is_there: bool = false
	var is_held: bool = false
	for end: String in ["", SaveFile.NEW[0], SaveFile.BEFORE]:
		if end == SaveFile.BEFORE and _known.has(id) and (is_there or FileAccess.file_exists(path + end)):
			return _known[id].duplicate()
		if not FileAccess.file_exists(path + end):
			continue
		is_there = true
		var bytes: Variant = _bytes_of(path + end)
		is_held = is_held or bytes == null
		var json := JSON.new()
		if bytes != null and json.parse((bytes as PackedByteArray).get_string_from_utf8()) == OK and json.data is Dictionary:
			_known[id] = (json.data as Dictionary).duplicate()
			return json.data as Dictionary
	if not is_there:
		_known.erase(id)
	return {"unread": true} if is_held else {}


## Null when it is there and nobody else may read it, also not in a moment.
static func _bytes_of(path: String) -> Variant:
	for pause: int in [0, 4, 12]:
		OS.delay_msec(pause)
		var file: FileAccess = FileAccess.open(path, FileAccess.READ)
		if file != null:
			return file.get_buffer(file.get_length())
	return null


## `is_of_save`: what it says is what is in the save now. `sum` is the checksum of what was written there, when that is known: when the disk has
## something else, the list looks into the file.
static func _write_about(id: String, about: Dictionary, is_of_save: bool, sum: String = "") -> bool:
	if is_of_save:
		about.merge(_signs_of(path_of(id)), true)
		if sum != "":
			about["sum"] = sum
	if not _put_about(folder_of(id), about):
		return false
	_known[id] = about.duplicate()
	return true


## Both files are read back. The one before is only written when the name is another one, so it lies there untouched when the computer stops.
static func _put_about(folder: String, about: Dictionary) -> bool:
	var path: String = folder.path_join(ABOUT_NAME)
	var text: String = JSON.stringify(about, "\t")
	DirAccess.make_dir_recursive_absolute(folder)
	if FileAccess.file_exists(path) and _bytes_of(path) == null:
		return false
	if not _put_text(path + SaveFile.NEW[0], text):
		return false
	if DirAccess.rename_absolute(path + SaveFile.NEW[0], path) != OK:
		# The engine can have taken the old one away already. Then this is the only one.
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path + SaveFile.NEW[0])
		return false
	var before := JSON.new()
	var kept: Variant = _bytes_of(path + SaveFile.BEFORE) if FileAccess.file_exists(path + SaveFile.BEFORE) else PackedByteArray()
	if kept != null and (before.parse((kept as PackedByteArray).get_string_from_utf8()) != OK or not before.data is Dictionary \
			or str((before.data as Dictionary).get("name", "")) != str(about.get("name", ""))):
		_put_text(path + SaveFile.BEFORE, text)
	return true


static func _put_text(path: String, text: String) -> bool:
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(text)
	file.close()
	var there: Variant = _bytes_of(path)
	if there != null and (there as PackedByteArray) == text.to_utf8_buffer():
		return true
	DirAccess.remove_absolute(path)
	return false
