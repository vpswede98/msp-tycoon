class_name CliWords
extends RefCounted
## How a line typed at a box's own prompt is understood. What can be typed is in data/cli.json, one entry for each command, and an entry
## that is taken out there is gone everywhere: nothing here knows a command by its name.
##
## A command is written as its words, such as "switchport access vlan <vlan>". What stands in <> is a hole that the player fills in. A word
## may be shortened as long as only one word begins that way at that place.

const PATH := "res://data/cli.json"
const BLANK := " "
## A number that no VLAN has. Longer ones than this are cut, so that the host can say what a VLAN's number is.
const TOO_HIGH := 99999

var data: Dictionary
## How many ports the box has.
var port_count: int = 0

var _commands: Array[Dictionary] = []


func _init(from: Dictionary = {}) -> void:
	data = from if not from.is_empty() else OutWork.read_file(PATH)
	if not Rings.is_open():
		data = data.duplicate()
		data["commands"] = (data["commands"] as Array).filter(func(entry: Dictionary) -> bool: return str(entry.get("when", "")) != "loops")
	for raw: Variant in data["commands"] as Array:
		var entry: Dictionary = raw as Dictionary
		_commands.append({"parts": str(entry["line"]).split(BLANK), "modes": entry["modes"], "does": str(entry["does"])})


func mode(id: String) -> Dictionary:
	return data["modes"][id] as Dictionary


func say(id: String, values: Dictionary = {}) -> String:
	return str(data["says"][id]).format(values)


## Read a line from `start` on, as far as it can be understood in this mode:
## {"mode", "start", "left": the commands that still fit, "path": the words so far, written out, "depth": how many,
##  "at": where the reading stopped, "values": {hole: what stands in it}, "open": a hole that is only half filled in, or "",
##  "wrong": "", "invalid" (then "at" is the first letter that does not fit) or "ambiguous"}
func read(line: String, in_mode: String, start: int = 0) -> Dictionary:
	var out: Dictionary = {
		"mode": in_mode, "start": start, "path": "", "depth": 0, "at": _past_blanks(line, start), "values": {}, "open": "", "wrong": "",
		"left": _commands.filter(func(entry: Dictionary) -> bool: return (entry["modes"] as Array).has(in_mode)),
	}
	while int(out["at"]) < line.length() and str(out["open"]).is_empty() and str(out["wrong"]).is_empty():
		_step(line, out)
	return out


## The same for a line as it is typed. In one VLAN or one port the lines for the whole switch work too, and after "do" those from
## before the settings.
func sort_out(line: String, in_mode: String) -> Dictionary:
	var out: Dictionary = read(line, in_mode)
	var under: String = str(mode(in_mode).get("under", ""))
	if str(out["wrong"]) == "invalid" and not under.is_empty():
		var above: Dictionary = read(line, under)
		# "no" begins lines in both places, and the one that gets further is meant.
		if (_is_lost(out) and not _is_lost(above)) or str(above["wrong"]) != "invalid" or int(above["at"]) + int(_is_lost(out)) > int(out["at"]):
			out = above
	if str(out["path"]) == "do <line>":
		return read(line, "do", int(out["values"]["<line>"]))
	if str(out["path"]) == "do" and line.ends_with(BLANK):
		return read(line, "do", line.length())
	return out


## The command a line has been read as, or "" when there is more to come or something is wrong.
func command_in(out: Dictionary) -> String:
	if not str(out["wrong"]).is_empty() or not str(out["open"]).is_empty():
		return ""
	for entry: Dictionary in out["left"]:
		if (entry["parts"] as PackedStringArray).size() == int(out["depth"]):
			return str(entry["does"])
	return ""


## What can stand next, in the order of data/cli.json: the words, or the holes.
func next_parts(out: Dictionary, holes: bool) -> PackedStringArray:
	var found := PackedStringArray()
	for entry: Dictionary in out["left"]:
		var parts: PackedStringArray = entry["parts"] as PackedStringArray
		if parts.size() > int(out["depth"]):
			var part: String = parts[int(out["depth"])]
			if part.begins_with("<") == holes and not found.has(part):
				found.append(part)
	return found


## What the box says to a real command that it does not have: {"word": what it does not know there, or "" when it only wants more, "instead": what
## to do, or ""}, {"ambiguous": true}, or {} when this is not one of them.
func lacking(line: String, out: Dictionary) -> Dictionary:
	if not str(out["open"]).is_empty() or str(out["wrong"]) == "ambiguous":
		return {}
	var typed: PackedStringArray = line.substr(int(out["start"])).strip_edges().split(BLANK, false)
	var place: String = str(out["mode"])
	# "show vlan" is a whole command elsewhere, and here only the beginning of one.
	var least: int = int(out["depth"]) + 1 if str(out["wrong"]) == "invalid" else typed.size()
	var most: int = 0
	var found: Dictionary = {}
	var whole: bool = false
	for raw: Variant in data["lacks"] as Array:
		var entry: Dictionary = raw as Dictionary
		if not (entry["modes"] as Array).has(place):
			continue
		for text: Variant in entry["lines"] as Array:
			var parts: PackedStringArray = str(text).split(BLANK)
			if parts.size() < maxi(least, most) or parts.size() > typed.size() or not _is_short_for(typed, parts):
				continue
			var is_whole: bool = BLANK.join(typed.slice(0, parts.size())).to_lower() == str(text).to_lower()
			if parts.size() == most and not is_whole:
				if not whole:
					found = {"ambiguous": true}
				continue
			most = parts.size()
			whole = is_whole
			found = {"word": _unknown(typed, parts, out), "instead": str(entry.get("instead", "")).format({"last": port_count})}
	return found


## What of this line it did not know: from the word where the reading stopped. "no" by itself says nothing of what is not there.
static func _unknown(typed: PackedStringArray, parts: PackedStringArray, out: Dictionary) -> String:
	if str(out["wrong"]) != "invalid":
		return ""
	var from: int = int(out["depth"]) if int(out["depth"]) != 1 or parts[0] != "no" else 0
	var words := PackedStringArray()
	for at: int in range(from, parts.size()):
		words.append(typed[at] if parts[at].begins_with("<") else parts[at])
	return BLANK.join(words)


## The full name of a port, as it is written in the settings, and the short one, as it is in the tables.
func port_name(port: String) -> String:
	return str(data["port"]["word"]) + str(data["port"]["slot"]) + port


func short_port(port: String) -> String:
	return str(data["port"]["short"]) + str(data["port"]["slot"]) + port


## The words among these that begin with what is typed. One that is typed in full is the only one.
static func beginning(words: PackedStringArray, typed: String) -> PackedStringArray:
	var low: String = typed.to_lower()
	var found := PackedStringArray()
	for word: String in words:
		if word.to_lower() == low:
			return PackedStringArray([word])
		if word.to_lower().begins_with(low):
			found.append(word)
	return found


static func _is_lost(out: Dictionary) -> bool:
	return str(out["wrong"]) == "invalid" and int(out["depth"]) == 0


func _step(line: String, out: Dictionary) -> void:
	var at: int = int(out["at"])
	var typed: String = _word_at(line, at)
	var words: PackedStringArray = next_parts(out, false)
	var hits: PackedStringArray = beginning(words, typed)
	if hits.size() > 1:
		out["wrong"] = "ambiguous"
		return
	var part: String = hits[0] if hits.size() == 1 else ""
	var after: int = at + typed.length()
	if part.is_empty():
		var holes: PackedStringArray = next_parts(out, true)
		var taken: Dictionary = _fill(holes[0], line, at) if not holes.is_empty() else {"wrong_at": at}
		if taken.has("wrong_at"):
			out["wrong"] = "invalid"
			out["at"] = maxi(int(taken["wrong_at"]), at + _shared(words, typed))
			return
		if taken.is_empty():
			out["open"] = holes[0]
			out["at"] = line.length()
			return
		part = holes[0]
		after = int(taken["after"])
		out["values"][part] = taken["value"]
	var depth: int = int(out["depth"])
	out["left"] = (out["left"] as Array).filter(func(entry: Dictionary) -> bool:
		var parts: PackedStringArray = entry["parts"] as PackedStringArray
		return parts.size() > depth and parts[depth] == part)
	out["path"] = (str(out["path"]) + BLANK + part).strip_edges()
	out["depth"] = depth + 1
	out["at"] = _past_blanks(line, after)


## What stands in a hole that begins at `at`: {"value", "after"}, {"wrong_at"}, or {} when the line ends in the middle of it.
func _fill(hole: String, line: String, at: int) -> Dictionary:
	var word: String = _word_at(line, at)
	match hole:
		"<secret>":
			return _secret(line, at)
		"<line>":
			return {"value": at, "after": line.length()}
		"<vlan>":
			return _whole_word(line, _number(line, at))
		"<vlans>":
			return _whole_word(line, _numbers(line, at))
		"<port>":
			return _whole_word(line, _port(line, at))
		"<ports>":
			return _ports(line, at)
	return {"value": word, "after": at + word.length()}


## A password is all of the line from here on: {"word", "is_scrambled"}. A lone number before it says how it is written, 0 for as it is and 5 for
## scrambled, and this box knows no others. "level" is a real word there too, and not one of its.
static func _secret(line: String, at: int) -> Dictionary:
	var first: String = _word_at(line, at)
	var next: int = _past_blanks(line, at + first.length())
	if next < line.length() and first.to_lower() == "level":
		return {"wrong_at": at}
	if first.length() != 1 or first < "0" or first > "9" or (next >= line.length() and not first in ["0", "5"]):
		return {"value": {"word": line.substr(at).strip_edges(), "is_scrambled": false}, "after": line.length()}
	if next >= line.length():
		return {}
	if not first in ["0", "5"]:
		return {"wrong_at": at}
	return {"value": {"word": line.substr(next).strip_edges(), "is_scrambled": first == "5"}, "after": line.length()}


## What was read has to end where the word ends.
static func _whole_word(line: String, taken: Dictionary) -> Dictionary:
	if taken.has("after") and int(taken["after"]) < line.length() and line[int(taken["after"])] != BLANK:
		return {"wrong_at": int(taken["after"])}
	return taken


static func _number(line: String, at: int) -> Dictionary:
	var end: int = at
	while end < line.length() and line[end] >= "0" and line[end] <= "9":
		end += 1
	if end == at:
		return {} if at >= line.length() else {"wrong_at": at}
	return {"value": int(line.substr(at, end - at)) if end - at < 6 else TOO_HIGH, "after": end}


## "1,10,20-22" as [1, 10, 20, 21, 22]. There is no blank in it.
static func _numbers(line: String, at: int) -> Dictionary:
	var seen: Dictionary[int, bool] = {}
	while true:
		var first: Dictionary = _number(line, at)
		if not first.has("value"):
			return first
		var last: Dictionary = first
		if _is_at(line, int(first["after"]), "-"):
			last = _number(line, int(first["after"]) + 1)
			if not last.has("value"):
				return last
			if int(last["value"]) < int(first["value"]) or int(last["value"]) > NetworkSim.VLAN_MAX:
				return {"wrong_at": int(first["after"]) + 1}
		for one: int in range(int(first["value"]), int(last["value"]) + 1):
			seen[one] = true
		if not _is_at(line, int(last["after"]), ","):
			var found: Array[int] = []
			found.assign(seen.keys())
			found.sort()
			return {"value": found, "after": int(last["after"])}
		at = int(last["after"]) + 1
	return {}


## "FastEthernet0/5", "fa0/5" or "fa 0/5": the number of the port.
func _port(line: String, at: int) -> Dictionary:
	var word: String = str(data["port"]["word"]).to_lower()
	var end: int = at
	while end < line.length() and end - at < word.length() and line[end].to_lower() == word[end - at]:
		end += 1
	if end == at:
		return {"wrong_at": at}
	end = _past_blanks(line, end)
	for letter: String in str(data["port"]["slot"]):
		if end >= line.length():
			return {}
		if line[end] != letter:
			return {"wrong_at": end}
		end += 1
	return _port_number(line, end)


func _port_number(line: String, at: int) -> Dictionary:
	var taken: Dictionary = _number(line, at)
	if taken.has("value") and (int(taken["value"]) < 1 or int(taken["value"]) > port_count):
		return {"wrong_at": at}
	return taken


## "fa0/1 - 8", "fa0/1-8" and "fa0/1 - 3 , fa0/7" as the numbers of the ports.
func _ports(line: String, at: int) -> Dictionary:
	var found: Array[int] = []
	while true:
		var first: Dictionary = _port(line, at)
		if not first.has("value"):
			return first
		var last: Dictionary = first
		var next: int = _past_blanks(line, int(first["after"]))
		if _is_at(line, next, "-"):
			next = _past_blanks(line, next + 1)
			last = _port_number(line, next)
			if not last.has("value"):
				return last
			if int(last["value"]) < int(first["value"]):
				return {"wrong_at": next}
			next = _past_blanks(line, int(last["after"]))
		for one: int in range(int(first["value"]), int(last["value"]) + 1):
			if not found.has(one):
				found.append(one)
		if next >= line.length():
			found.sort()
			return {"value": found, "after": next}
		if line[next] != ",":
			return {"wrong_at": next}
		at = _past_blanks(line, next + 1)
		if at >= line.length():
			return {}
	return {}


static func _is_at(line: String, at: int, letter: String) -> bool:
	return at < line.length() and line[at] == letter


static func _past_blanks(line: String, at: int) -> int:
	while _is_at(line, at, BLANK):
		at += 1
	return at


static func _word_at(line: String, at: int) -> String:
	var end: int = line.find(BLANK, at)
	return line.substr(at) if end < 0 else line.substr(at, end - at)


## How many letters of what is typed fit the word that fits best.
static func _shared(words: PackedStringArray, typed: String) -> int:
	var most: int = 0
	for word: String in words:
		var same: int = 0
		while same < mini(word.length(), typed.length()) and word[same].to_lower() == typed[same].to_lower():
			same += 1
		most = maxi(most, same)
	return most


## True when each of these words is short for what is typed there. "vlan1" and "gi0/1" count as "vlan" and "gi". A hole is any number.
static func _is_short_for(typed: PackedStringArray, parts: PackedStringArray) -> bool:
	for i: int in parts.size():
		if parts[i].begins_with("<") and typed[i].is_valid_int():
			continue
		var letters: int = 0
		while letters < typed[i].length() and not (typed[i][letters] >= "0" and typed[i][letters] <= "9"):
			letters += 1
		if letters == 0 or not parts[i].to_lower().begins_with(typed[i].left(letters).to_lower()):
			return false
	return true
