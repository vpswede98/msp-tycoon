extends SceneTree
## Whether a change that is only meant to make the rules faster leaves everything as it was: the reply, the save and the state after every
## command, from many saves. Not a test by itself. It is run before the change and after it, and the two files have to be the same.
##
##   godot --headless --path . --script res://tests/same_states.gd -- FOLDER OUT [2of4] [tell=NAME#12]
##
## FOLDER holds copies of saves, and nothing is written there. Each is played on by somebody who tries whatever tests/save_player.gd thinks of,
## with an evening after every few tries, and always in the same way. OUT gets one line for each command: the save, its number, what it was,
## and the checksums of the reply, of the save and of the state. "2of4" is the second quarter of the saves. With "tell" OUT gets that one line
## in full instead, to see what is different.
##
## The state is read twice each time: what is remembered from the first time must not make the second one different.

const TRIES := 60
const TRIES_AN_EVENING := 6

var _lines := PackedStringArray()
var _name: String = ""
var _number: int = 0
var _tell: String = ""


func _init() -> void:
	var words: PackedStringArray = OS.get_cmdline_user_args()
	var share := PackedStringArray(["1", "1"])
	for word: String in words.slice(2):
		if word.begins_with("tell="):
			_tell = word.trim_prefix("tell=")
		else:
			share = word.split("of")
	var began: int = Time.get_ticks_msec()
	var files: PackedStringArray = DirAccess.get_files_at(words[0])
	files.sort()
	for at: int in files.size():
		if at % int(share[1]) == int(share[0]) - 1 and (_tell == "" or _tell.get_slice("#", 0) == files[at].get_basename()):
			_play(words[0].path_join(files[at]), at)
	var file: FileAccess = FileAccess.open(words[1], FileAccess.WRITE)
	file.store_string("\n".join(_lines) + "\n")
	file.close()
	print("same_states: %d commands in %.1f s" % [_lines.size(), (Time.get_ticks_msec() - began) / 1000.0])
	# Every game shares what is read from data/, so none of them may have changed it.
	for path: String in OutWork._files:
		if _text(OutWork._files[path]) != _text(Firm._read_json(path)):
			push_error("same_states: somebody has changed " + path)
	quit(0)


func _play(path: String, seed_value: int) -> void:
	_name = path.get_file().get_basename()
	_number = 0
	var host := GameHost.new(seed_value + 1)
	_note(host, "load", {"ok": host.load_save(JSON.parse_string(FileAccess.get_file_as_string(path)))})
	var player: RefCounted = (load("res://tests/save_player.gd") as GDScript).new()
	player.set("plain", host)
	player.set("late", true)
	(player.get("rng") as RandomNumberGenerator).seed = seed_value + 1
	for turn: int in TRIES:
		var command: NetCommand = NetCommand.from_dict(player.call("_wish"))
		if command != null:
			_note(host, command.type_name(), host.submit(command))
		if turn % TRIES_AN_EVENING == TRIES_AN_EVENING - 1:
			# By the calendar's button and by tomorrow in turn.
			var to_day: int = -1 if turn % (2 * TRIES_AN_EVENING) == TRIES_AN_EVENING - 1 else int(host.get_state()["firm"]["day"]) + 1
			_note(host, "end_day", host.submit(EndDayCommand.new(to_day)))
	# What comes out of its own save is the same game.
	_note(host, "again", {"ok": host.load_save(JSON.parse_string(JSON.stringify(host.to_save())))})


func _note(host: GameHost, what: String, reply: Dictionary) -> void:
	var parts: Array[String] = [_text(reply), _text(host.to_save()), _text(host.get_state())]
	if _text(host.get_state()) != parts[2]:
		what += "(NOT THE SAME TWICE)"
	if _tell == "":
		_lines.append("%s #%d %s %s" % [_name, _number, what, " ".join(parts.map(func(one: String) -> String: return one.md5_text().left(12)))])
	elif _tell.get_slice("#", 1).to_int() == _number:
		_lines.append_array(PackedStringArray([what] + parts))
	_number += 1


## With the keys in the order they stand, and 1 is not 1.0.
static func _text(what: Variant) -> String:
	return JSON.stringify(what, "", false, true)
