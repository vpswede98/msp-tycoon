class_name LabFile
extends RefCounted
## The sheets on disk, each in a folder of its own: user://sheets/<id>/sheet.json, with its name, two dates and what LabHost.to_save() gives.
## It has nothing to do with the saved game, and has a version of its own.
##
## Sheets are sent between people. So a file from outside is measured before it is opened, read into plain values, and tried on a sheet that is
## thrown away. Nothing in it is ever run or used as a path. SaveFile does the writing, so there is a whole file on the disk at every moment.
##
## Everything that can go wrong gives {"ok": false, "text"} with a sentence for whoever sits there.

const VERSION := 1
const NAME := "sheet.json"
const ENDING := "sheet"  # what an exported one is called after its name
const LARGEST := 4 * 1024 * 1024  # bytes. Sixty full switches with everything set come to a tenth of it.
const LONGEST_NAME := 40

## Where they are. A test has a place of its own.
static var home: String = "user://sheets"
static var thrown: String = "user://sheets_thrown_away"


## [{"id", "name", "made", "changed", "things": how many devices, "whole": false for one that cannot be read}], the last one changed first.
static func all() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for id: String in DirAccess.get_directories_at(home) if DirAccess.dir_exists_absolute(home) else PackedStringArray():
		var path: String = _path(id)
		if path == "" or not FileAccess.file_exists(path):
			continue
		var found: Dictionary = _peek(path)
		if bool(found["ok"]):
			var data: Dictionary = found["data"]
			out.append({"id": id, "name": data["name"], "made": data["made"], "changed": data["changed"], "things": (data["sheet"]["devices"] as Array).size(), "whole": true})
		else:
			out.append({"id": id, "name": id, "made": "", "changed": "", "things": 0, "whole": false})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return str(a["changed"]) > str(b["changed"]) if a["changed"] != b["changed"] else str(a["id"]).naturalnocasecmp_to(str(b["id"])) > 0)
	return out


## Write a sheet down. With `id` "" it is a new one. Returns {"ok", "id"}.
static func write(host: LabHost, name: String, id: String = "") -> Dictionary:
	name = tidy_name(name)
	if name == "":
		return _no("LAB_FILE_NO_NAME")
	var made: String = _now()
	if id == "":
		id = _free_id()
	elif _path(id) == "":
		return _no("LAB_FILE_GONE")
	else:
		var before: Dictionary = _peek(_path(id))
		if bool(before["ok"]):
			made = before["data"]["made"]
	return _put(id, {"version": VERSION, "name": name, "made": made, "changed": _now(), "sheet": host.to_save()})


## Read a sheet into `host`. Returns {"ok", "name"}. When it cannot be read the host has the sheet it had.
static func read(id: String, host: LabHost) -> Dictionary:
	var path: String = _path(id)
	if path == "" or not DirAccess.dir_exists_absolute(path.get_base_dir()):
		return _no("LAB_FILE_GONE")
	if _is_too_large(path):
		return _no("LAB_FILE_STRANGE")
	var name: Array[String] = [""]
	var data: Dictionary = SaveFile.read(path, func(found: Dictionary) -> bool:
		var why: Dictionary = _judge(found)
		name[0] = found["name"] if bool(why["ok"]) else ""
		return bool(why["ok"]))
	if data.is_empty():
		return _no("LAB_FILE_HELD" if SaveFile.is_unread(path) else "LAB_FILE_STRANGE")
	return {"ok": true, "name": name[0]} if host.load_save(data["sheet"]) else _no("LAB_FILE_STRANGE")


## The same sheet once more, under another name. Returns {"ok", "id"}.
static func copy(id: String) -> Dictionary:
	var found: Dictionary = _peek(_path(id))
	if not bool(found["ok"]):
		return found
	var data: Dictionary = found["data"]
	return _put(_free_id(), data.merged({"name": _free_name(data["name"]), "made": _now(), "changed": _now()}, true))


static func rename(id: String, name: String) -> Dictionary:
	name = tidy_name(name)
	if name == "":
		return _no("LAB_FILE_NO_NAME")
	var found: Dictionary = _peek(_path(id))
	if not bool(found["ok"]):
		return found
	return _put(id, (found["data"] as Dictionary).merged({"name": name}, true))


## The folder is moved out of the way. Nothing is deleted, so it can be put back by hand. Returns {"ok", "where"}.
static func throw_away(id: String) -> Dictionary:
	var path: String = _path(id)
	if path == "" or not DirAccess.dir_exists_absolute(path.get_base_dir()):
		return _no("LAB_FILE_GONE")
	DirAccess.make_dir_recursive_absolute(thrown)
	var to: String = thrown.path_join(id)
	var number: int = 1
	while DirAccess.dir_exists_absolute(to):
		number += 1
		to = thrown.path_join("%s_%d" % [id, number])
	return {"ok": true, "where": ProjectSettings.globalize_path(to)} if DirAccess.rename_absolute(path.get_base_dir(), to) == OK else _no("LAB_FILE_HELD")


## A copy for somebody else, at a path that was chosen in the system's own window.
static func export_to(id: String, path: String) -> Dictionary:
	var found: Dictionary = _peek(_path(id))
	if not bool(found["ok"]):
		return found
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return _no("LAB_FILE_NOT_WRITTEN")
	var text: String = JSON.stringify(found["data"], "\t")
	file.store_string(text)
	file.flush()
	var is_there: bool = file.get_error() == OK
	file.close()
	return {"ok": true} if is_there and FileAccess.get_file_as_string(path) == text else _no("LAB_FILE_NOT_WRITTEN")


## Take in a file from somebody else as a new sheet. Returns {"ok", "id"}. The file itself is only read.
static func import_from(path: String) -> Dictionary:
	var found: Dictionary = _peek(path)
	if not bool(found["ok"]):
		return found
	var judged: Dictionary = _judge(found["data"])
	if not bool(judged["ok"]):
		return judged
	# What is written is what was understood, and not whatever else stood in the file.
	return _put(_free_id(), {"version": VERSION, "name": _free_name(found["data"]["name"], true), "made": _now(), "changed": _now(), "sheet": judged["sheet"]})


## A name as it can be written: on one line, and not too long.
static func tidy_name(name: String) -> String:
	var out: String = ""
	for sign: String in name:
		out += sign if sign.unicode_at(0) >= 32 else " "
	return out.strip_edges().left(LONGEST_NAME).strip_edges()


# ---------------------------------------------------------------------------

## Where this sheet is, or "" for something that is no id. Ids are only "s" and a number, so no name can lead out of the folder.
static func _path(id: String) -> String:
	var number: int = id.trim_prefix("s").to_int() if id.length() < 10 else 0
	return home.path_join(id).path_join(NAME) if number > 0 and id == "s%d" % number else ""


static func _free_id() -> String:
	var number: int = 1
	while DirAccess.dir_exists_absolute(home.path_join("s%d" % number)) or DirAccess.dir_exists_absolute(thrown.path_join("s%d" % number)):
		number += 1
	return "s%d" % number


## "Lesson 3 (2)" when there is a "Lesson 3".
static func _free_name(name: String, if_free: bool = false) -> String:
	var there: Array = all().map(func(one: Dictionary) -> String: return str(one["name"]).to_lower())
	if if_free and not there.has(name.to_lower()):
		return name
	for number: int in range(2, 10000):
		var next: String = "%s (%d)" % [name.left(LONGEST_NAME - 7), number]
		if not there.has(next.to_lower()):
			return next
	return name


static func _put(id: String, data: Dictionary) -> Dictionary:
	if DirAccess.make_dir_recursive_absolute(home.path_join(id)) != OK or not SaveFile.write(data, _path(id), true):
		return _no("LAB_FILE_NOT_WRITTEN")
	return {"ok": true, "id": id}


static func _is_too_large(path: String) -> bool:
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	return file != null and file.get_length() > LARGEST


## What stands in a file, when it looks like a sheet from outside: {"ok", "data"}. What is on the sheet has not been tried yet.
static func _peek(path: String) -> Dictionary:
	if path == "" or not FileAccess.file_exists(path):
		return _no("LAB_FILE_GONE")
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		return _no("LAB_FILE_HELD")
	if file.get_length() > LARGEST:
		return _no("LAB_FILE_STRANGE")
	var bytes: PackedByteArray = file.get_buffer(file.get_length())
	file.close()
	var json := JSON.new()
	if bytes.has(0) or json.parse(bytes.get_string_from_utf8()) != OK or not json.data is Dictionary:
		return _no("LAB_FILE_STRANGE")
	var data: Dictionary = json.data
	var version: int = LabSheet.whole(data.get("version", null))
	if version > VERSION and data.has("sheet"):
		return _no("LAB_FILE_NEWER")
	if version != VERSION or not data.get("sheet", null) is Dictionary or not (data["sheet"] as Dictionary).get("devices", null) is Array:
		return _no("LAB_FILE_STRANGE")
	for key: String in ["name", "made", "changed"]:
		if not data.get(key, null) is String:
			return _no("LAB_FILE_STRANGE")
	data["name"] = tidy_name(data["name"])
	if data["name"] == "":
		data["name"] = "-"
	data.erase("kept")
	return {"ok": true, "data": data}


## Try what is on the sheet on one that is thrown away. {"ok", "sheet": the same as it is written from here}.
static func _judge(data: Dictionary) -> Dictionary:
	if LabSheet.whole(data.get("version", null)) != VERSION or not data.get("sheet", null) is Dictionary or not data.get("name", null) is String:
		return _no("LAB_FILE_STRANGE")
	var tried := LabSim.new(1)
	return {"ok": true, "sheet": tried.to_save()} if tried.load_save(data["sheet"]) else _no("LAB_FILE_STRANGE")


static func _now() -> String:
	return Time.get_datetime_string_from_system()


static func _no(code: String) -> Dictionary:
	return {"ok": false, "code": code, "text": str(LabSim.facts()["refused"][code])}
