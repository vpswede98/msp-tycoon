class_name CliLabWords
extends CliWords
## What can be typed to a box on a sheet in network mode. A switch that is only set by typing knows what it knows in the story, and can have an address
## as well. The routers, and the switch that routes, know what is in data/cli_lab.json, and there too an entry that is taken out is gone everywhere.
##
## An interface is {"kind": "port", "sub" for a network with a tag on a port, "vlan", or "group" for ports that count as one, "number": of the port, the VLAN
## or the group, "sub": the tag, or 0}.

const LAB_PATH := "res://data/cli_lab.json"
const ADDRESSES: PackedStringArray = ["<ip>", "<mask>", "<wild>", "<via>", "<to>", "<outip>"]
## A line of an access list, from the word after permit or deny on.
const RULES: PackedStringArray = ["<rule>", "<std>", "<ext>"]
const ROUTERS: PackedStringArray = ["r5", "r8", "r40"]
const VLAN := "Vlan"
const GROUP := "Port-channel"
const GROUP_SHORT := "Po"
const LETTERS := "abcdefghijklmnopqrstuvwxyz"

var rule_at: int = -1                 ## where a line of an access list begins in what was read last, or -1
var rule_hole: String = ""
var lack: String = ""                 ## a real word in it that these boxes don't have


func _init(model: String) -> void:
	super(_made_for(model))


static func _made_for(model: String) -> Dictionary:
	var base: Dictionary = OutWork.read_file(PATH)
	var own: Dictionary = OutWork.read_file(LAB_PATH)
	var port: Dictionary = own["ports"][model]
	var kind: String = "router" if ROUTERS.has(model) else model
	var out: Dictionary = {"port": port, "modes": (base["modes"] as Dictionary).merged(own["modes"]), "says": (base["says"] as Dictionary).merged(own["says"]), "commands": [], "lacks": [],
			"rule_words": own["rule_words"], "rule_holes": own["rule_holes"]}
	if kind == "router":
		(out["modes"] as Dictionary).merge(own["modes_router"], true)
	out["holes"] = (base["holes"] as Dictionary).merged(own["holes"]).merged({"<if>": "%s%s%d" % [port["word"], port["slot"], 1], "<port>": "%s%s%d" % [port["word"], port["slot"], 1],
			"<ports>": "%s%s1 - 8" % [port["word"], port["slot"]]}, true)
	var words: Dictionary = (base["words"] as Dictionary).merged(own["words"]).merged(own["words_" + kind], true)
	for key: String in words:
		words[key] = str(words[key]).replace("{interfaces}", str(port["interfaces"])).replace("FastEthernet", str(port["word"]))
	out["words"] = words
	for entry: Dictionary in base["commands"]:
		if (own["takes"][model] as Array).has(entry["does"]):
			var taken: Dictionary = entry.duplicate(true)
			taken.erase("when")  # a sheet has its rings and its spanning tree whatever the story has come to
			if entry["does"] in ["exit", "end", "do"]:
				(taken["modes"] as Array).append_array(own["deeper"])
			elif (own["in_group"] as Array).has(entry["does"]):
				(taken["modes"] as Array).append("group")
			(out["commands"] as Array).append(taken)
	(out["commands"] as Array).append_array(_for_model(own["commands"], model))
	var lacks: Array = _for_model(own["lacks"], model)
	if kind != "router":
		var said: Array = (own["gone"] as Array).duplicate()
		for entry: Dictionary in lacks:
			said.append_array(entry["lines"])
		for entry: Dictionary in base["lacks"]:
			var lines: Array = (entry["lines"] as Array).filter(func(line: String) -> bool: return not said.has(line) and (model == "k24" or line.contains("spanning-tree") or _is_deep(entry)))
			if not lines.is_empty():
				lacks.append(entry.merged({"lines": lines}, true))
	out["lacks"] = lacks
	return out


static func _for_model(entries: Array, model: String) -> Array:
	return entries.filter(func(entry: Dictionary) -> bool: return (entry["on"] as Array).has(model))


## Whether it is about one port or one VLAN.
static func _is_deep(entry: Dictionary) -> bool:
	return (entry["modes"] as Array).any(func(place: String) -> bool: return place in ["port", "range", "vlan"])


# ---------------------------------------------------------------------------
# Interfaces

## The name the sheet has for the port with this number.
func port_of(number: int) -> String:
	return str(data["port"]["names"][number - int(data["port"]["first"])])


func number_of(port: String) -> int:
	return (data["port"]["names"] as Array).find(port) + int(data["port"]["first"])


## The full name of an interface, as it is written in the settings.
func called(it: Dictionary) -> String:
	if it["kind"] == "vlan":
		return VLAN + str(it["number"])
	if it["kind"] == "group":
		return GROUP + str(it["number"])
	var port: String = "%s%s%d" % [data["port"]["word"], data["port"]["slot"], it["number"]]
	return port if it["kind"] == "port" else "%s.%d" % [port, it["sub"]]


func sort_out(line: String, in_mode: String) -> Dictionary:
	rule_at = -1
	rule_hole = ""
	lack = ""
	return super(line, in_mode)


## Whether the line is for a list that looks at more than who sends. In "access-list 101 permit ..." the number says it.
func looks_at_more(hole: String, line: String) -> bool:
	return hole == "<ext>" or (hole == "<rule>" and int(line.split(BLANK, false)[1]) > LabAcl.STANDARD_LAST)


func _rule(hole: String, line: String, at: int) -> Dictionary:
	rule_at = at
	rule_hole = hole
	var said: Dictionary = LabAclWords.read(line, at, looks_at_more(hole, line))
	lack = said["lack"]
	if int(said["wrong_at"]) >= 0:
		return {"wrong_at": said["wrong_at"]}
	return {"value": {"rule": said["rule"], "text": said["text"]}, "after": line.length()} if not (said["rule"] as Dictionary).is_empty() else {}


func _fill(hole: String, line: String, at: int) -> Dictionary:
	if ADDRESSES.has(hole):
		return _address(line, at)
	if RULES.has(hole):
		return _rule(hole, line, at)
	match hole:
		"<acl>", "<aclname>":
			var word: String = _word_at(line, at)
			return {"value": word, "after": at + word.length()} if LabAcl.is_name(word) and (hole == "<aclname>" or word.is_valid_int()) else {"wrong_at": at}
		"<seq>":
			var seq: String = _word_at(line, at)
			return {"value": int(seq), "after": at + seq.length()} if seq.is_valid_int() and seq.length() < 11 and int(seq) >= 1 and int(seq) <= LabAcl.SEQ_MOST else {"wrong_at": at}
		"<number>", "<inport>", "<outport>", "<first>", "<group>":
			return _whole_word(line, _number(line, at))
		"<area>":
			return _area(line, at)
		"<if>":
			return _whole_word(line, _interface(line, at))
	return super(hole, line, at)


## Four numbers with dots, whatever they mean. {} while it can still become that.
static func _address(line: String, at: int) -> Dictionary:
	var word: String = _word_at(line, at)
	if Ip.parse(word) >= 0:
		return {"value": word, "after": at + word.length()}
	for letter: int in word.length():
		if not (word[letter] == "." or (word[letter] >= "0" and word[letter] <= "9")):
			return {"wrong_at": at + letter}
	var parts: PackedStringArray = word.split(".")
	for place: int in parts.size():
		if parts[place].length() > 3 or int(parts[place]) > 255 or place > 3 or (parts[place] == "" and place < parts.size() - 1):
			return {"wrong_at": at}
	return {} if at + word.length() >= line.length() else {"wrong_at": at}


## A number, or the same number written like an address.
static func _area(line: String, at: int) -> Dictionary:
	var word: String = _word_at(line, at)
	if word.is_valid_int() and not word.begins_with("-") and not word.begins_with("+") and word.length() <= 10 and int(word) <= LabOspf.LAST_AREA:
		return {"value": int(word), "after": at + word.length()}
	if Ip.parse(word) >= 0:
		return {"value": Ip.parse(word), "after": at + word.length()}
	return {"wrong_at": at}


## "Port-channel1", "port-channel 1" or "po1", or {"wrong_at": -1} when it is something else.
func _group(line: String, at: int) -> Dictionary:
	var end: int = at
	while end < line.length() and end - at < GROUP.length() and line[end].to_lower() == GROUP[end - at].to_lower():
		end += 1
	if not bool(data["port"].get("groups", false)) or end == at:
		return {"wrong_at": -1}
	if end >= line.length():
		return {}
	var number: Dictionary = _number(line, _past_blanks(line, end))
	if not number.has("value"):
		return number if number.is_empty() or end - at == GROUP.length() else {"wrong_at": end}
	if int(number["value"]) < 1 or int(number["value"]) > LabBundle.LAST_GROUP:
		return {"wrong_at": _past_blanks(line, end)}
	return {"value": {"kind": "group", "number": number["value"], "sub": 0}, "after": number["after"]}


## "GigabitEthernet0/1", "gi0/1", "g 0/1", "g0/1.10" or "vlan 10".
func _interface(line: String, at: int) -> Dictionary:
	var group: Dictionary = _group(line, at)
	if int(group.get("wrong_at", 0)) != -1:
		return group
	var end: int = at
	while end < line.length() and LETTERS.contains(line[end].to_lower()):
		end += 1
	var typed: String = line.substr(at, end - at).to_lower()
	var words: PackedStringArray = [str(data["port"]["word"])]
	if int(data["port"]["vlans"]) > 0:
		words.append(VLAN)
	var hits: PackedStringArray = beginning(words, typed) if typed != "" else PackedStringArray()
	if hits.size() != 1:
		return {"wrong_at": at + _shared(words, typed)}
	end = _past_blanks(line, end)
	if hits[0] == VLAN:
		var vlan: Dictionary = _number(line, end)
		if vlan.has("value") and (int(vlan["value"]) < 1 or int(vlan["value"]) > int(data["port"]["vlans"])):
			return {"wrong_at": end}
		return vlan if not vlan.has("value") else {"value": {"kind": "vlan", "number": vlan["value"], "sub": 0}, "after": vlan["after"]}
	for letter: String in str(data["port"]["slot"]):
		if end >= line.length():
			return {}
		if line[end] != letter:
			return {"wrong_at": end}
		end += 1
	var port: Dictionary = _number(line, end)
	if not port.has("value"):
		return port
	var first: int = int(data["port"]["first"])
	if int(port["value"]) < first or int(port["value"]) >= first + (data["port"]["names"] as Array).size():
		return {"wrong_at": end}
	end = int(port["after"])
	if not _is_at(line, end, ".") or not bool(data["port"]["subs"]):
		return {"value": {"kind": "port", "number": port["value"], "sub": 0}, "after": end}
	var tag: Dictionary = _number(line, end + 1)
	if tag.has("value") and (int(tag["value"]) < 1 or int(tag["value"]) > NetworkSim.VLAN_MAX):
		return {"wrong_at": end + 1}
	return tag if not tag.has("value") else {"value": {"kind": "sub", "number": port["value"], "sub": tag["value"]}, "after": tag["after"]}
