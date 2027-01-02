class_name SaveFile
extends RefCounted
## The saved game on disk: one JSON file. GameHost.to_save() makes what is written here
## and GameHost.load_save() takes what is read.

const DEFAULT_PATH := "user://save.json"
const BROKEN_NAME := "save_broken%s.json"   ## "", then "_2", "_3": an older one is never written over
const VERSION := 11
const ERRORS_PATH := "res://data/command_errors.json"
const DEVICES_PATH := "res://data/devices.json"
const CUSTOMERS_PATH := "res://data/customers.json"
const BOOKS: PackedStringArray = ["res://data/balance.json", "res://data/shop.json"]
const BILL_DAY_PATH := "res://data/isp.json"
## How long to wait before each try when another program holds the file, in milliseconds.
const PATIENCE: PackedInt32Array = [0, 20, 40, 80, 160, 300, 400]
const QUICK: PackedInt32Array = [0, 20]
static var patience: PackedInt32Array = PATIENCE
## A new save is written under one of the first two names. Then the one in place becomes BEFORE, and the new one takes its name. So there
## is a whole save on the disk at every moment, wherever the game or the computer stops.
const NEW: PackedStringArray = [".tmp", ".tmp2"]
const BEFORE := ".old"

## What these are called is a whole number, a yes or no, words or an address, everywhere in a save: see is_sound().
const NUMBERS: PackedStringArray = ["day", "clock", "money", "loan", "amount", "balance", "in", "out", "price", "arrive_day", "return_until", "next_order_id",
		"plan_day", "install_day", "back_at", "minutes", "planned", "took", "minded_at", "asked_day", "done_at", "next_cable_id", "lease_count", "next_rule_id",
		"memory", "disk", "next_machine_id", "sent_day", "due_day", "paid_day", "reply_at", "named_day", "named_at", "distance"]
const FLAGS: PackedStringArray = ["present", "stored", "wan_leased", "nat", "on", "web", "ssh", "power", "level", "by_hand"]
const WORDS: PackedStringArray = ["name", "text", "month", "beside", "want"]
const ADDRESSES: PackedStringArray = ["ip", "wan_ip", "wan_mask", "mask", "gateway", "dns", "wan_gateway", "extra_ip", "customer_ip", "name_ip", "via"]
## What stands in these are words for a text, or what somebody has told: anything can be called anything there.
const LOOSE: PackedStringArray = ["values", "told", "knows", "looked"]
## What the player has written on a pad for a price: whole numbers, also where the line is called "month".
const PAD := "lines"
## All of these and "id". Most of the ten thousand names in a save are none of them.
static var _checked: Dictionary = _all_checked()

## A sentence for the player about the last write or read that went wrong, or "".
static var last_error: String = ""

## A file that could not be used and could not be moved either, because another program held it.
## Nothing is written over it.
static var _held: String = ""

## A save that could not be opened at all when it was to be read. It may be a good one, so nothing
## is written in its place before the game has been started again.
static var _unread: String = ""

## Files that are to be set aside and that another program held. write() tries them again first.
static var _held_files: PackedStringArray = []

## The player has begun a new game, and another program held some of the old one.
static var _erased: String = ""

## What is known of the files at a path: the highest number any of them has, and the checksum of the one in place.
static var _last_no: Dictionary[String, int] = {}
static var _in_place: Dictionary[String, String] = {}

## Where the last write() found a save that somebody else has put there, and left it alone.
static var _others: String = ""


## True when the last read() found the save held by another program, so that nothing could be read.
static func is_unread(path: String = DEFAULT_PATH) -> bool:
	return _unread == path


## Write a save. Returns false, with a sentence in last_error, when the file could not be written or could not be put in place.
##
## When the save in place is neither the one that was read nor the one that was written last, somebody else has put it there: a second window of the
## game, or the player with a backup. Then nothing is written, and is_others() is true until accept() is called or it is gone. With `over` it is
## written all the same.
##
## "kept" is for read() alone: "no" is one higher than any save there was, and "after" is the checksum of the save this one is written after.
## The time of a file is never asked. It can go backwards, and a copied save keeps its old one.
static func write(data: Dictionary, path: String = DEFAULT_PATH, over: bool = false) -> bool:
	last_error = ""
	if _others == path:
		_others = ""
	if _unread == path and _is_any(path) and not (_erased == path and erase(path)):
		last_error = _sentence("SAVE_LOCKED", {})
		return false
	if _held == path and _is_any(path):
		_put_all_aside(path, _held_files)
		if _held == path:
			last_error = _sentence("SAVE_HELD", {})
			return false
	if not _last_no.has(path):
		_remember(path, _look_at_all(path))
	if not over and _is_somebody_elses(path):
		return false
	var was_there: bool = FileAccess.file_exists(path + NEW[0]) or FileAccess.file_exists(path + NEW[1])
	var temp_path: String = ""
	var file: FileAccess = null
	for one: String in _free_names(path):
		if FileAccess.file_exists(one):
			FileAccess.set_read_only_attribute(one, false)
		file = _open(one, FileAccess.WRITE)
		if file != null:
			temp_path = one
			break
	if file == null:
		last_error = _sentence("SAVE_HELD" if was_there else "SAVE_NOT_WRITTEN", {})
		return false
	var after: String = FileAccess.get_md5(path) if FileAccess.file_exists(path) else ""
	if after != "" and after != str(_in_place.get(path, "")):
		# Somebody has put another one there while the game was on.
		_last_no[path] = maxi(_last_no[path], int(_look_at(path)["no"]))
	var out: Dictionary = data.duplicate()
	_last_no[path] += 1
	out["kept"] = {"no": _last_no[path], "after": after if after != "" else str(_in_place.get(path, ""))}
	var text: String = JSON.stringify(out, "\t")
	file.store_string(text)
	file.flush()
	var stored: bool = file.get_error() == OK
	file.close()
	# A full disk can take the text and keep only a part of it.
	file = _open(temp_path, FileAccess.READ)
	if stored and file == null:
		last_error = _sentence("SAVE_HELD", {})
		return false
	stored = stored and file.get_as_text() == text
	if file != null:
		file.close()
	if not stored:
		DirAccess.remove_absolute(temp_path)
		last_error = _sentence("SAVE_NOT_WRITTEN", {})
		return false
	var room: String = _make_room(path, over)
	if room == "others":
		DirAccess.remove_absolute(temp_path)
		return _leave_it(path)
	if room == "held" or not _move(temp_path, path):
		# It is whole and has the highest number. read() finds it if nothing is written after it.
		last_error = _sentence("SAVE_HELD", {})
		return false
	_in_place[path] = _sum(text.to_utf8_buffer())
	_clear_new(path)
	return true


## True when the last write() was refused because somebody else's save lies there.
static func is_others(path: String = DEFAULT_PATH) -> bool:
	return _others == path


## The player has decided about the one in place, which has this checksum. The next write() goes over it, if it is still the same one.
static func accept(path: String, sum: String) -> void:
	_in_place[path] = sum
	_last_no[path] = maxi(int(_last_no.get(path, 0)), int(_look_at(path)["no"]))
	if _others == path:
		_others = ""


## As if the game had been started again: whatever lies there is what the next write() goes on from.
static func forget(path: String) -> void:
	_in_place.erase(path)
	_last_no.erase(path)
	if _others == path:
		_others = ""


## The checksum of what was last read or written there, "" when nothing was. It is not asked of the disk, which can have lost it since.
static func known_sum(path: String) -> String:
	return str(_in_place.get(path, ""))


static func _is_somebody_elses(path: String) -> bool:
	var sum: String = FileAccess.get_md5(path) if FileAccess.file_exists(path) else ""
	if sum == "" or sum == str(_in_place.get(path, "")):
		return false
	match str(_look_at(path)["how"]):
		"whole":
			return not _leave_it(path)
		"half":
			# Nobody can play it. It is kept beside the others, and is no reason to stop.
			_put_aside(path)
			_in_place[path] = sum
	return false


## Always false, which is what write() answers.
static func _leave_it(path: String) -> bool:
	_others = path
	last_error = _sentence("SAVE_OTHERS", {})
	return false


## The one in place becomes the one before. It is looked at once more in the same moment. "" when there is room, "held" or "others".
static func _make_room(path: String, over: bool) -> String:
	for pause: int in patience:
		OS.delay_msec(pause)
		if not FileAccess.file_exists(path):
			return ""
		var sum: String = FileAccess.get_md5(path)
		if sum == "":
			continue
		if not over and sum != str(_in_place.get(path, "")):
			return "others"
		_remove(path + BEFORE)
		if not FileAccess.file_exists(path + BEFORE) and DirAccess.rename_absolute(path, path + BEFORE) == OK:
			return ""
	return "held"


## The names the next save can be written under, the best one first. What is there is emptied, so the newest whole one is never among them, and
## one that is held is not either.
static func _free_names(path: String) -> PackedStringArray:
	var out := PackedStringArray()
	var there: Array[Dictionary] = []
	for end: String in NEW:
		if FileAccess.file_exists(path + end):
			there.append(_look_at(path + end))
		else:
			out.append(path + end)
	if there.is_empty():
		return out
	var all: Array[Dictionary] = _look_at_all(path)
	there.sort_custom(func(one: Dictionary, other: Dictionary) -> bool: return int(one["no"]) < int(other["no"]))
	for one: Dictionary in there:
		if str(one["how"]) == "half" or (str(one["how"]) == "whole" and all.any(func(other: Dictionary) -> bool:
				return str(other["how"]) == "whole" and other["file"] != one["file"] and int(other["no"]) >= int(one["no"]))):
			out.append(str(one["file"]))
	return out


## Give a file another name. What had that name goes first, so this is only for when there is another whole save. The engine would do
## the same by itself, but then nobody could tell which of the two it had come to.
static func _move(from: String, to: String) -> bool:
	for pause: int in patience:
		OS.delay_msec(pause)
		_remove(to)
		if not FileAccess.file_exists(to) and DirAccess.rename_absolute(from, to) == OK:
			return true
	return false


## Also a file that is write-protected, which a save copied there by hand can be.
static func _remove(file_path: String) -> void:
	if FileAccess.file_exists(file_path) and DirAccess.remove_absolute(file_path) != OK:
		FileAccess.set_read_only_attribute(file_path, false)
		DirAccess.remove_absolute(file_path)


## A whole save is in place, and what was begun beside it is of no use.
static func _clear_new(path: String) -> void:
	for end: String in NEW:
		_remove(path + end)


static func _names(path: String) -> PackedStringArray:
	return PackedStringArray([path, path + NEW[0], path + NEW[1], path + BEFORE])


static func _is_any(path: String) -> bool:
	return Array(_names(path)).any(func(file: String) -> bool: return FileAccess.file_exists(file))


## {"file", "how": "missing", "held", "half" or "whole", "data", "no", "after", "sum"}. The last four are for a whole one.
static func _look_at(file_path: String) -> Dictionary:
	var out: Dictionary = {"file": file_path, "how": "missing", "data": {}, "no": 0, "after": "", "sum": ""}
	if not FileAccess.file_exists(file_path):
		return out
	var file: FileAccess = _open(file_path, FileAccess.READ)
	if file == null:
		out["how"] = "held" if FileAccess.file_exists(file_path) else "missing"
		return out
	var bytes: PackedByteArray = file.get_buffer(file.get_length())
	file.close()
	var json := JSON.new()
	if json.parse(bytes.get_string_from_utf8()) != OK or not json.data is Dictionary or not (json.data as Dictionary).has("version"):
		out["how"] = "half"
		return out
	out["how"] = "whole"
	out["data"] = json.data
	out["sum"] = _sum(bytes)
	var kept: Variant = (json.data as Dictionary).get("kept", null)
	if kept is Dictionary:
		var no: Variant = (kept as Dictionary).get("no", 0)
		out["no"] = int(no) if no is float or no is int else 0
		out["after"] = str((kept as Dictionary).get("after", ""))
	(out["data"] as Dictionary).erase("kept")
	return out


## The same as FileAccess.get_md5(), of what has been read already: another program can take the file in between.
static func _sum(bytes: PackedByteArray) -> String:
	var hash := HashingContext.new()
	hash.start(HashingContext.HASH_MD5)
	if not bytes.is_empty():
		hash.update(bytes)
	return hash.finish().hex_encode()


static func _look_at_all(path: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for file_path: String in _names(path):
		out.append(_look_at(file_path))
	return out


static func _remember(path: String, all: Array[Dictionary]) -> void:
	_last_no[path] = all.reduce(func(most: int, one: Dictionary) -> int: return maxi(most, int(one["no"])), 0)
	_in_place[path] = str(all[0]["sum"])


static func _open(path: String, mode: FileAccess.ModeFlags) -> FileAccess:
	for pause: int in patience:
		OS.delay_msec(pause)
		var file: FileAccess = FileAccess.open(path, mode)
		if file != null:
			return file
	return null


## Read the newest whole save. Returns {} when there is none.
##
## The one in place is the newest, unless one was written after exactly that one and never got its name. So a save that somebody has
## copied there by hand is the one that is played, whatever lies beside it. With none in place it is the one with the highest number.
##
## `takes` is asked whether the game can go on from a save. One it says no to is set aside, and the next newest is tried.
##
## While another program holds one that may be the newest, {} is returned, last_error says so, and nothing is written over any of them. What
## cannot be used is put beside the others as save_broken.json. last_error says that when it cost the player something.
##
## With `stays`, nothing is moved when there is no other one to go on from: {} is returned, last_error says so, and every file is as it was. What
## was stopped in the middle of the first save there ever was is not counted. It says nothing, and nobody has had it.
static func read(path: String = DEFAULT_PATH, takes: Callable = Callable(), stays: bool = false) -> Dictionary:
	last_error = ""
	_unread = ""
	_erased = ""
	if _others == path:
		_others = ""
	var all: Array[Dictionary] = _look_at_all(path)
	_remember(path, all)
	var found: Dictionary = {}
	while true:
		if _is_newest_held(all):
			_unread = path
			last_error = _sentence("SAVE_LOCKED", {})
			return {}
		found = _newest(all)
		if found.is_empty() or not takes.is_valid():
			break
		last_error = ""
		if bool(takes.call((found["data"] as Dictionary).duplicate(true))):
			break
		found["how"] = "refused"
		found["why"] = last_error
	last_error = ""
	var bad: Array[Dictionary] = all.filter(func(one: Dictionary) -> bool: return str(one["how"]) == "refused" or (str(one["how"]) == "half" and str(all[0]["how"]) != "whole"))
	if bad.is_empty() and found.is_empty():
		return {}
	if stays and found.is_empty():
		if not _is_only_begun(all):
			last_error = str(bad[0].get("why", ""))
			if last_error == "":
				last_error = _sentence("SAVE_DAMAGED", {})
		return {}
	var names: PackedStringArray = _put_all_aside(path, PackedStringArray(bad.map(func(one: Dictionary) -> String: return str(one["file"]))))
	last_error = _what_it_cost(path, found, bad, names)
	if found.is_empty():
		return {}
	if str(all[0]["how"]) == "whole" or not FileAccess.file_exists(path):
		_settle(path, found)
	return found["data"] as Dictionary


## What there is to go on from, for a list of saves. Nothing is moved, written or remembered, so this may also be asked from another thread.
## {"how": "missing", "held", "broken", "newer" or "good", "file", "data"}. The last two are for a good one.
static func look(path: String) -> Dictionary:
	var all: Array[Dictionary] = _look_at_all(path)
	if _is_only_begun(all):
		return {"how": "missing"}
	while not _is_newest_held(all):
		var found: Dictionary = _newest(all)
		if found.is_empty():
			return {"how": "broken"}
		var data: Dictionary = found["data"] as Dictionary
		var version: Variant = data["version"]
		if (version is float or version is int) and int(version) > VERSION:
			return {"how": "newer"}
		if data.get("firm", null) is Dictionary and is_sound(data):
			return {"how": "good", "file": found["file"], "data": data}
		found["how"] = "refused"
	return {"how": "held"}


## Nothing at all, or only the beginning of a save that was never finished.
static func _is_only_begun(all: Array[Dictionary]) -> bool:
	return range(all.size()).all(func(at: int) -> bool: return str(all[at]["how"]) == "missing" or (at in [1, 2] and str(all[at]["how"]) == "half"))


## True when another program holds one that may be the newest. The one before does not matter while there is a whole one in place.
static func _is_newest_held(all: Array[Dictionary]) -> bool:
	return range(all.size()).any(func(at: int) -> bool:
		return str(all[at]["how"]) == "held" and (at < 3 or str(all[0]["how"]) != "whole"))


static func _newest(all: Array[Dictionary]) -> Dictionary:
	var main: Dictionary = all[0]
	var is_main_whole: bool = str(main["how"]) == "whole"
	var out: Dictionary = {}
	for one: Dictionary in (all.slice(1, 3) if is_main_whole else all.slice(1)):
		if str(one["how"]) == "whole" and (not is_main_whole or str(one["after"]) == str(main["sum"])) and (out.is_empty() or int(one["no"]) > int(out["no"])):
			out = one
	return main if out.is_empty() and is_main_whole else out


## The sentence for the player when something could not be used. A damaged file with a newer whole one beside it has cost nothing.
static func _what_it_cost(path: String, found: Dictionary, bad: Array[Dictionary], names: PackedStringArray) -> String:
	for at: int in bad.size():
		if str(bad[at].get("why", "")) != "":
			var out: String = "%s %s" % [bad[at]["why"], _sentence("SAVE_KEPT", {"file": names[at]})]
			return out if found.is_empty() else "%s %s" % [out, _sentence("SAVE_ONE_BEFORE", {})]
	if bad.is_empty():
		return ""
	if found.is_empty():
		return _sentence("SAVE_BROKEN", {"file": names[0]})
	if str(found["file"]) == path + BEFORE or bad.any(func(one: Dictionary) -> bool: return str(one["how"]) == "refused"):
		return _sentence("SAVE_EARLIER", {"file": names[0]})
	return ""


## Give the one that was read its name. When that cannot be done now, everything stays, and the next write() goes round it.
static func _settle(path: String, found: Dictionary) -> void:
	if str(found["file"]) != path:
		if FileAccess.file_exists(path) and not _move(path, path + BEFORE):
			return
		if not _move(str(found["file"]), path):
			return
		_in_place[path] = str(found["sum"])
	_clear_new(path)


## Put a save that cannot be used, and everything that lies beside it, under names of their own, so that the next save does not write over
## them and nothing of them comes back. last_error says so.
static func set_aside(path: String = DEFAULT_PATH) -> void:
	var names: PackedStringArray = _put_all_aside(path, PackedStringArray(Array(_names(path)).filter(func(file: String) -> bool: return FileAccess.file_exists(file))))
	last_error = _sentence("SAVE_BROKEN", {"file": names[0] if not names.is_empty() else BROKEN_NAME % ""})


## Returns the names they have now, or would have had. What another program holds is tried again by the next write().
static func _put_all_aside(path: String, files: PackedStringArray) -> PackedStringArray:
	var out := PackedStringArray()
	var left := PackedStringArray()
	for file_path: String in files:
		if not FileAccess.file_exists(file_path):
			continue
		out.append(_put_aside(file_path))
		if FileAccess.file_exists(file_path):
			left.append(file_path)
	_held_files = left
	_held = "" if left.is_empty() else path
	return out


## Returns the name it has now, or would have had.
static func _put_aside(file_path: String) -> String:
	var number: int = 1
	var broken_name: String = BROKEN_NAME % ""
	while FileAccess.file_exists(file_path.get_base_dir().path_join(broken_name)):
		number += 1
		broken_name = BROKEN_NAME % ("_%d" % number)
	_move(file_path, file_path.get_base_dir().path_join(broken_name))
	return broken_name


## Remove the save and everything beside it, so that a new game never gets the old one back. Returns true when nothing is left. What another
## program holds is waited for a moment.
static func erase(path: String = DEFAULT_PATH) -> bool:
	# The one in place goes last. When the game is stopped in the middle of this, no older one is left alone to come back.
	var names: PackedStringArray = _names(path)
	names.reverse()
	for pause: int in patience:
		OS.delay_msec(pause)
		for file_path: String in names:
			_remove(file_path)
		if not _is_any(path):
			break
	_in_place.erase(path)
	if _is_any(path):
		_erased = path
		return false
	_erased = ""
	if _unread == path:
		_unread = ""
	if _held == path:
		_held = ""
		_held_files = []
	return true


## Bring a save from an older version forward to this one, one version at a time. The save
## it was given is not changed. A save of this version is returned as it is. A save from a newer game, or something that is not a save,
## gives {} and a sentence in last_error.
static func migrate(data: Dictionary) -> Dictionary:
	var found: Variant = data.get("version", 0)
	var version: int = int(found) if (found is int or found is float) else 0
	if version > VERSION:
		last_error = _sentence("SAVE_TOO_NEW", {})
		return {}
	if not is_sound(data):
		return {}
	if version == VERSION:
		return data
	if version == 1:
		return migrate(_to_version_2(data))
	if version == 2:
		return migrate(_to_version_3(data))
	if version == 3:
		return migrate(_to_version_4(data))
	if version == 4:
		return migrate(_to_version_5(data))
	if version == 5:
		return migrate(_to_version_6(data))
	if version == 6:
		return migrate(_to_version_7(data))
	if version == 7:
		return migrate(_to_version_8(data))
	if version == 8:
		return migrate(_to_version_9(data))
	if version == 9:
		return migrate(_to_version_10(data))
	if version == 10:
		return migrate(_to_version_11(data))
	return {}


## False when a number, a yes or no or an address is something else, wherever it stands in the save. Somebody has changed it by hand then, or
## the file is damaged. Without this it would be read as nothing at all, and what stood there would be lost without a word.
static func is_sound(value: Variant) -> bool:
	if value is Array:
		return (value as Array).all(is_sound)
	if not value is Dictionary:
		# Nothing at all is never written down.
		return value != null
	for key: Variant in value as Dictionary:
		var one: Variant = value[key]
		if key is String and key == PAD and one is Dictionary and (one as Dictionary).values().all(_is_whole):
			continue
		if not _checked.has(key):
			if one == null or ((one is Dictionary or one is Array) and not is_sound(one)):
				return false
		elif NUMBERS.has(key):
			if not (one is int or one is float) or not absf(float(one)) < 1e15 or float(one) != floorf(float(one)):
				return false
		elif FLAGS.has(key):
			if not one is bool:
				return false
		elif WORDS.has(key):
			if not one is String:
				return false
		elif ADDRESSES.has(key):
			if not one is String or (one != "" and Ip.parse(one) < 0):
				return false
		elif key == "id":
			# Some are numbers and some are names.
			if not one is String and (not (one is int or one is float) or float(one) != floorf(float(one))):
				return false
		elif one == null or (one is Dictionary and (one as Dictionary).values().has(null)):
			return false
	return true


static func _is_whole(one: Variant) -> bool:
	return (one is int or one is float) and absf(float(one)) < 1e15 and float(one) == floorf(float(one))


static func _all_checked() -> Dictionary:
	var out: Dictionary = {"id": true}
	for name: String in NUMBERS + FLAGS + WORDS + ADDRESSES + LOOSE:
		out[name] = true
	return out


## Version 2 added the server and its machines, the laptop, what the router hands out and
## lets in, and the first customer. An older game has none of it yet.
static func _to_version_2(old: Dictionary) -> Dictionary:
	if not (old.get("devices", null) is Dictionary and old.get("firm", null) is Dictionary):
		return {}
	var data: Dictionary = old.duplicate(true)
	data["version"] = 2
	var devices: Dictionary = data["devices"] as Dictionary
	for device_id: String in ["server", "laptop"]:
		devices[device_id] = {"present": false, "ports": {"eth0": {"ip": "", "mask": ""}}}
	if devices.get("router5", null) is Dictionary:
		(devices["router5"] as Dictionary).merge({
			"dhcp": {"on": false, "first": "", "last": "", "leases": {}}, "rules": [], "forwards": [],
			"next_rule_id": 1, "next_forward_id": 1,
		})
	data["server"] = {"power": false, "level": false, "machines": [], "next_machine_id": 1}
	(data["firm"] as Dictionary).merge({
		"name": "", "visit": {"state": "none", "day": -1}, "first": [false, false, false, false],
		"customers": {"micke": {"state": "none", "name_ip": "", "ssh": false, "web": false, "reached_day": -1}},
		"invoices": [],
	})
	return data


## Version 3 added the customers after Micke, the second address, parts and the shelf, and
## the months, and made one firewall rule of an opening and a forward. The machine with a web page on it is Micke's. When he has paid already, the
## next customer writes as many days later as they would have, but tomorrow at the earliest.
static func _to_version_3(old: Dictionary) -> Dictionary:
	if not (old.get("devices", null) is Dictionary and old.get("firm", null) is Dictionary and old.get("server", null) is Dictionary):
		return {}
	var data: Dictionary = old.duplicate(true)
	data["version"] = 3
	var firm: Dictionary = data["firm"] as Dictionary
	var server: Dictionary = data["server"] as Dictionary
	if not (firm.get("customers", null) is Dictionary and firm.get("fibre", null) is Dictionary and firm.get("invoices", null) is Array
			and firm.get("book", null) is Array and server.get("machines", null) is Array):
		return {}
	server.merge({"parts": [], "place": "tyres"})
	for raw: Variant in server["machines"] as Array:
		if raw is Dictionary:
			(raw as Dictionary)["customer"] = "micke" if bool((raw as Dictionary).get("web", false)) else ""
	if (data["devices"] as Dictionary).get("router5", null) is Dictionary:
		var box: Dictionary = data["devices"]["router5"] as Dictionary
		box["extra_ip"] = ""
		if not (box.get("rules", null) is Array and box.get("forwards", null) is Array):
			return {}
		box["rules"] = _joined_rules(box["rules"] as Array, box["forwards"] as Array)
		box["next_rule_id"] = (box["rules"] as Array).size() + 1
		box.erase("forwards")
		box.erase("next_forward_id")
	(firm["fibre"] as Dictionary)["extra"] = {"state": "none", "day": -1}
	var today: int = int(firm.get("day", 0))
	var known: Dictionary = _read_data(CUSTOMERS_PATH)
	var people: Dictionary = firm["customers"] as Dictionary
	for customer: String in known["customers"] as Dictionary:
		var facts: Dictionary = known["customers"][customer] as Dictionary
		var entry: Dictionary = {"state": "none", "ask_day": -1, "reached_day": -1, "name_ip": "", "memory": int(facts["memory"]),
				"home": facts["home"], "trouble": {}, "free_months": 0, "want": "", "want_day": -1, "wish_day": -1}
		if people.get(customer, null) is Dictionary:
			entry.merge(people[customer] as Dictionary, true)
		people[customer] = entry
	if str(people["micke"]["state"]) == "paid":
		var next: String = str((known["order"] as Array)[0])
		var paid_day: int = today
		for raw: Variant in firm["invoices"] as Array:
			if raw is Dictionary and int((raw as Dictionary).get("paid_day", -1)) >= 0:
				paid_day = int((raw as Dictionary)["paid_day"])
		people[next]["ask_day"] = maxi(paid_day + int(known["customers"][next]["after_days"]), today + 1)
	firm.merge({"stop": {}, "stops": [], "move": {"state": "none", "day": -1}, "months": [],
			"chapter": {"state": "open", "day": -1, "seen": false}, "month_lines": _lines_since_the_bills(firm["book"] as Array, today)})
	return data


## Version 4 added VLANs and more networks inside, and the step of keeping the customers'
## machines away from the firm's own. The router has the one network it had. When Zeb has
## paid already he writes about it tomorrow. Tomas waits for it if he has not written yet, and
## otherwise nobody is kept waiting.
static func _to_version_4(old: Dictionary) -> Dictionary:
	if not (old.get("devices", null) is Dictionary and old.get("firm", null) is Dictionary and old.get("server", null) is Dictionary):
		return {}
	var data: Dictionary = old.duplicate(true)
	data["version"] = 4
	var devices: Dictionary = data["devices"] as Dictionary
	for raw_info: Variant in _read_data(DEVICES_PATH)["devices"] as Array:
		var info: Dictionary = raw_info as Dictionary
		var kind: String = str(info["kind"])
		if not kind in ["switch", "nat_router"] or not devices.get(str(info["id"]), null) is Dictionary:
			continue
		var device: Dictionary = devices[str(info["id"])] as Dictionary
		if not device.get("ports", null) is Dictionary:
			return {}
		var ports: Dictionary = device["ports"] as Dictionary
		device["model"] = info["model"]
		if kind == "switch":
			device["vlans"] = [{"id": 1, "name": str(info.get("vlan_name", ""))}]
			for port_name: String in ports:
				if not ports[port_name] is Dictionary:
					return {}
				(ports[port_name] as Dictionary).merge({"mode": "access", "vlan": 1, "allowed": []}, true)
			continue
		if not ports.get("lan1", null) is Dictionary or not device.get("dhcp", null) is Dictionary:
			return {}
		var lan: Dictionary = info["lan"] as Dictionary
		var own: Dictionary = ports["lan1"] as Dictionary
		device["nets"] = [{"id": 1, "name": lan["name"], "port": "", "tag": 0, "ip": str(own.get("ip", "")), "mask": str(own.get("mask", "")),
				"dhcp": device["dhcp"], "reach": []}]
		device.erase("dhcp")
	if not (data["server"] as Dictionary).get("machines", null) is Array:
		return {}
	for raw: Variant in data["server"]["machines"] as Array:
		if raw is Dictionary:
			(raw as Dictionary)["vlan"] = 0
	var firm: Dictionary = data["firm"] as Dictionary
	var facts: Dictionary = _read_data(CUSTOMERS_PATH)["net"] as Dictionary
	var people: Variant = firm.get("customers", null)
	if not people is Dictionary or not (people as Dictionary).get(facts["after"], null) is Dictionary or not (people as Dictionary).get(facts["holds"], null) is Dictionary:
		return {}
	firm["net"] = {"state": "none", "day": -1, "asked_day": -1}
	if str(people[facts["after"]].get("state", "")) == "paid":
		firm["net"]["day"] = int(firm.get("day", 0)) + 1
		if str(people[facts["holds"]].get("state", "")) == "none":
			people[facts["holds"]]["ask_day"] = -1
	# The time of the evening was not kept, and nobody was answered: whoever has been set up
	# counts as answered.
	var evening: int = int(_read_data(BOOKS[0])["clock"]["start"])
	firm["clock"] = evening
	for customer: Variant in people as Dictionary:
		if not people[customer] is Dictionary:
			return {}
		var person: Dictionary = people[customer] as Dictionary
		var is_set_up: bool = not str(person.get("state", "")) in ["none", "asked"]
		person.merge({"answered_day": person.get("ask_day", -1) if is_set_up else -1, "answered_at": -1,
				"reached_at": evening if int(person.get("reached_day", -1)) >= 0 else -1}, true)
	return data


## Version 5 added the night the power goes out. No older game has had it.
static func _to_version_5(old: Dictionary) -> Dictionary:
	if not old.get("firm", null) is Dictionary:
		return {}
	var data: Dictionary = old.duplicate(true)
	data["version"] = 5
	(data["firm"] as Dictionary)["night"] = NightCall.new().to_save()
	return data


## Version 6 added places outside the garage. No older game knows of any.
static func _to_version_6(old: Dictionary) -> Dictionary:
	if not old.get("firm", null) is Dictionary:
		return {}
	var data: Dictionary = old.duplicate(true)
	data["version"] = 6
	data["place"] = {"at": NetworkSim.GARAGE, "known": [NetworkSim.GARAGE]}
	(data["firm"] as Dictionary).merge({"lines": {}, "rented": []}, true)
	return data


## Version 7 added the sawmill. Nobody has stood in the door yet.
static func _to_version_7(old: Dictionary) -> Dictionary:
	if not old.get("firm", null) is Dictionary:
		return {}
	var data: Dictionary = old.duplicate(true)
	data["version"] = 7
	(data["firm"] as Dictionary)["mill"] = MillJob.new().to_save()
	return data


## Version 8 added the papers on the hooks, the school, whoever works here, and Zeb. Each of them is in a save only once it has begun, so an
## older game has none of them. What is new in every save is how far a link at the sawmill has come in its round.
static func _to_version_8(old: Dictionary) -> Dictionary:
	if not old.get("firm", null) is Dictionary or not (old["firm"] as Dictionary).get("mill", null) is Dictionary:
		return {}
	var data: Dictionary = old.duplicate(true)
	data["version"] = 8
	var mill: Dictionary = data["firm"]["mill"]
	mill.merge({"turn": 0})
	if not mill.has("glass"):
		mill["glass"] = _glass_of(data)
	return data


## In version 7 the fibre was up at once when its box was opened: both converters with power, and the fibre between them.
static func _glass_of(data: Dictionary) -> Dictionary:
	var orders: Variant = (data["firm"] as Dictionary).get("orders", [])
	var is_up: bool = orders is Array and (orders as Array).any(func(order: Variant) -> bool:
		return order is Dictionary and str((order as Dictionary).get("item", "")) == "fibre_set" and str((order as Dictionary).get("site", "")) == "mill" and str((order as Dictionary).get("state", "")) == "placed")
	if not is_up:
		return MillGlass.fresh()
	var is_joined: bool = data.get("cables", null) is Array and (data["cables"] as Array).any(func(cable: Variant) -> bool:
		return cable is Dictionary and [str((cable as Dictionary).get("a", "")), str((cable as Dictionary).get("b", ""))].has("m_fo/fibre"))
	return MillGlass.all_up({"office": "m_fo/fibre" if is_joined else MillGlass.IN, "saw": "m_fs/fibre" if is_joined else MillGlass.IN})


## Version 9 added the clinic's autumn: "care" in the firm, and what has been installed on a computer and which password a router
## has. None of it is there before it has begun, so an older game only gets the new number. Some games had the autumn and called themselves
## version 8 before the sawmill's link had its round and its fibre had to be put up: those get what version 8 added as well.
static func _to_version_9(old: Dictionary) -> Dictionary:
	if not (old.get("firm", null) is Dictionary and old.get("devices", null) is Dictionary) or not (old["firm"] as Dictionary).get("mill", null) is Dictionary:
		return {}
	var data: Dictionary = old.duplicate(true) if (old["firm"]["mill"] as Dictionary).has_all(["turn", "glass"]) else _to_version_8(old)
	data["version"] = 9
	return data


## Version 10 added the computers' own firewalls and the night at the clinic: "guard" and "ill" on every computer that gets updates, "night", "plan"
## and "list" in the clinic's autumn, which of a copy's nights are bad, and the papers Zeb has been out with. Only what has begun has any of it, and
## none of it has happened in an older game.
static func _to_version_11(old: Dictionary) -> Dictionary:
	if not old.get("firm", null) is Dictionary:
		return {}
	var data: Dictionary = old.duplicate(true)
	data["version"] = 11
	return data


static func _to_version_10(old: Dictionary) -> Dictionary:
	if not (old.get("firm", null) is Dictionary and old.get("devices", null) is Dictionary):
		return {}
	var data: Dictionary = old.duplicate(true)
	data["version"] = 10
	for device_id: Variant in data["devices"] as Dictionary:
		var device: Variant = data["devices"][device_id]
		if device is Dictionary and (device as Dictionary).has("patch"):
			(device as Dictionary).merge({"guard": {"on": false, "open": []}, "ill": false})
	var care: Variant = (data["firm"] as Dictionary).get("care", null)
	if care is Dictionary:
		(care as Dictionary).merge({"night": {}, "plan": {}, "list": []})
		if (care as Dictionary).get("copies", null) is Array:
			for one: Variant in care["copies"] as Array:
				if one is Dictionary:
					(one as Dictionary).merge({"bad": []})
	var zeb: Variant = (data["firm"] as Dictionary).get("zeb", null)
	if zeb is Dictionary:
		(zeb as Dictionary).merge({"papers": []})
	return data


## In version 2 an opening said what may come in and a forward said where to. Now one rule
## says both. Each forward is joined with every opening that fits it. A forward for one port
## won over one for all ports, so those rules come first. What had no partner did nothing.
static func _joined_rules(openings: Array, forwards: Array) -> Array:
	var rules: Array = []
	for all_ports: bool in [false, true]:
		for raw_line: Variant in forwards:
			var line: Dictionary = raw_line as Dictionary if raw_line is Dictionary else {}
			if line.is_empty() or (int(line.get("port", 0)) == 0) != all_ports:
				continue
			for raw_opening: Variant in openings:
				var opening: Dictionary = raw_opening as Dictionary if raw_opening is Dictionary else {}
				if opening.is_empty():
					continue
				var protos: Array = [str(opening.get("proto", "")), str(line.get("proto", ""))]
				var ports: Array = [int(opening.get("port", 0)), int(line.get("port", 0))]
				if (protos[0] != protos[1] and not protos.has(FirewallRule.ANY)) or (ports[0] != ports[1] and not ports.has(0)):
					continue
				var rule: Dictionary = FirewallRule.tidy({"from": opening.get("from", FirewallRule.ANY),
						"proto": protos[1] if protos[0] == FirewallRule.ANY else protos[0], "port": maxi(ports[0], ports[1]),
						"to_ip": line.get("to_ip", ""), "to_port": line.get("to_port", 0)})
				rule["id"] = rules.size() + 1
				if not rules.any(func(above: Dictionary) -> bool: return FirewallRule.covers(above, rule)):
					rules.append(rule)
	return rules


## The cash book's lines after the last bill day, sorted the way a month needs them. Bills
## only come on the bill day, so everything that went out since was bought once.
static func _lines_since_the_bills(book: Array, today: int) -> Array:
	var said: Dictionary = {}
	for path: String in BOOKS:
		said.merge(_read_data(path)["book"] as Dictionary)
	var returned: String = str(said["returned"]).get_slice("}", 2)
	var bill_day: int = int(_read_data(BILL_DAY_PATH)["bill_day"])
	var last: int = today
	while last >= 0 and int(GameDate.of(last)["day"]) != bill_day:
		last -= 1
	var out: Array = []
	for raw: Variant in book:
		if not raw is Dictionary or int((raw as Dictionary).get("day", 0)) <= last:
			continue
		var text: String = str((raw as Dictionary).get("text", ""))
		var amount: int = int((raw as Dictionary).get("amount", 0))
		var kind: String = "in" if amount > 0 else "once"
		if text == str(said["start"]):
			kind = "start"
		elif text == str(said["lent"]) or text == str(said["repaid"]):
			kind = "jocke"
		elif text.ends_with(returned):
			kind = "once"
		out.append({"text": text, "amount": amount, "kind": kind})
	return out


static func _read_data(path: String) -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return parsed as Dictionary if parsed is Dictionary else {}


static func _sentence(key: String, values: Dictionary) -> String:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(ERRORS_PATH))
	if parsed is Dictionary:
		return str((parsed as Dictionary).get(key, key)).format(values)
	return key
