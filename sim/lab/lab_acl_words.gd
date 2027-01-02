class_name LabAclWords
extends RefCounted
## How one line of an access list is read and written, such as "10 permit tcp 192.168.1.0 0.0.0.255 any eq www". The window that is typed in and the
## slip on the bench both read it here, so what goes in one goes in the other.
##
## A standard list only looks at who sends: "permit 192.168.1.0 0.0.0.255". An extended one looks at what it is, who sends, to whom, and which ports.
##
## A rule is {"proto", "from": [address, what of it does not count], "to": the same, "from_ports": [first, last] or [], "ports": the same,
## "established": true when only what belongs to a connection that is there already fits, "icmp": which kind, or ""}.

const PROTOS: PackedStringArray = ["ip", "tcp", "udp", "icmp", "ospf"]
const ICMP: PackedStringArray = ["echo", "echo-reply", "time-exceeded", "unreachable"]
const TCP_PORTS: Dictionary = {"domain": 53, "ftp": 21, "ftp-data": 20, "pop3": 110, "smtp": 25, "telnet": 23, "www": 80}
const UDP_PORTS: Dictionary = {"bootpc": 68, "bootps": 67, "domain": 53, "tftp": 69}
## What a real one takes there as well, and these don't.
const LACKS: PackedStringArray = ["ahp", "dscp", "eigrp", "esp", "fragments", "gre", "gt", "igmp", "log", "log-input", "lt", "neq", "object-group", "option", "pim", "precedence", "time-range",
		"tos", "ttl"]
const ADDRESS := "<address>"
const WILD := "<wild>"
const PORT := "<port>"
const END := "<end>"
const HIGHEST := 65535
## Computers take a port of their own from here on when they ask for something.
const OWN_FROM := 49152
const EVERYBODY: Array = [0, Ip.FULL]


## A line that is being read, and how far it has been.
class Reading:
	var line: String
	var at: int
	var last: int = 0                                  ## where the last word began
	var next := PackedStringArray()                    ## what can stand at the end of the line
	var typed: String = ""
	var is_short: bool = false                         ## the line ended where something had to come
	var wrong_at: int = -1
	var lack: String = ""

	func _init(text: String, from: int) -> void:
		line = text
		at = from

	func is_well() -> bool:
		return wrong_at < 0 and not is_short

	## The next word, when it is one of these or fills one of the holes among them. "" when the line is over or the word is wrong. With `may_end` nothing
	## has to come.
	func take(what: PackedStringArray, may_end: bool = false) -> String:
		if not is_well():
			return ""
		while at < line.length() and line[at] == " ":
			at += 1
		if at >= line.length():
			next = what.duplicate()
			if may_end:
				next.append(END)
			is_short = not may_end
			return ""
		last = at
		var end: int = line.find(" ", at)
		typed = line.substr(at) if end < 0 else line.substr(at, end - at)
		var words := PackedStringArray()
		for one: String in what:
			if not one.begins_with("<"):
				words.append(one)
		var hits: PackedStringArray = CliWords.beginning(words, typed)
		if hits.size() == 1:
			at += typed.length()
			return hits[0]
		for hole: String in what:
			if hits.is_empty() and hole.begins_with("<") and typed[0] >= "0" and typed[0] <= "9":
				if (Ip.parse(typed) >= 0) if hole != PORT else (typed.is_valid_int() and typed.length() < 6 and int(typed) <= HIGHEST):
					at += typed.length()
					return hole
				# Half an address, while it is still being typed.
				if hole != PORT and end < 0 and typed.count(".") < 4 and typed.replace(".", "").is_valid_int():
					next = PackedStringArray([hole])
					is_short = true
					return ""
		wrong_at = at
		if LACKS.has(typed.to_lower()):
			lack = typed.to_lower()
		return ""


# ---------------------------------------------------------------------------
# Reading

## Reads a rule from `from` on: {"rule": what it says, or {} when it is not whole or not right, "text": the same as it is written in the settings,
## "wrong_at": the first letter that does not fit, or -1, "lack": a real word that is not one of these, or "", "next": what can stand at the
## end of the line}.
static func read(line: String, from: int, extended: bool) -> Dictionary:
	var r := Reading.new(line, from)
	var rule: Dictionary = {"proto": "ip", "from": EVERYBODY, "to": EVERYBODY, "from_ports": [], "ports": [], "established": false, "icmp": ""}
	if extended:
		_read_extended(r, rule)
	else:
		rule["from"] = _who(r, r.take(["any", "host", ADDRESS]), true)
	if r.is_well() and r.next.is_empty():
		# All of it has been read. Whatever comes now is too much.
		r.take(PackedStringArray(), true)
	var is_whole: bool = r.is_well()
	return {"rule": rule if is_whole else {}, "text": write(rule, extended) if is_whole else "", "wrong_at": r.wrong_at, "lack": r.lack,
			"next": r.next}


static func _read_extended(r: Reading, rule: Dictionary) -> void:
	rule["proto"] = r.take(PROTOS)
	var has_ports: bool = rule["proto"] in ["tcp", "udp"]
	var names: Dictionary = TCP_PORTS if rule["proto"] == "tcp" else UDP_PORTS
	rule["from"] = _who(r, r.take(["any", "host", ADDRESS]))
	var word: String = r.take(PackedStringArray(["any", "host", ADDRESS]) + PackedStringArray(["eq", "range"] if has_ports else []))
	if word in ["eq", "range"]:
		rule["from_ports"] = _ports(r, word, names)
		word = r.take(["any", "host", ADDRESS])
	rule["to"] = _who(r, word)
	var more := PackedStringArray()
	match str(rule["proto"]):
		"tcp":
			more = PackedStringArray(["eq", "range", "established"])
		"udp":
			more = PackedStringArray(["eq", "range"])
		"icmp":
			more = ICMP
	word = r.take(more, true) if not more.is_empty() else ""
	if word in ["eq", "range"]:
		rule["ports"] = _ports(r, word, names)
		word = r.take(["established"], true) if rule["proto"] == "tcp" else ""
	rule["established"] = word == "established"
	rule["icmp"] = word if ICMP.has(word) else ""


## Whom this is about, from the word that has just been read. In a standard list an address by itself is that one alone.
static func _who(r: Reading, word: String, is_alone: bool = false) -> Array:
	match word:
		"host":
			return [Ip.parse(r.typed), 0] if r.take([ADDRESS]) != "" else EVERYBODY
		ADDRESS:
			var address: int = Ip.parse(r.typed)
			var wild: int = 0
			if r.take([WILD], is_alone) != "":
				wild = Ip.parse(r.typed)
			return [address & (Ip.FULL & ~wild), wild]
	return EVERYBODY


static func _ports(r: Reading, word: String, names: Dictionary) -> Array:
	var what: PackedStringArray = PackedStringArray(names.keys())
	what.append(PORT)
	var out: Array = []
	var count: int = 1 if word == "eq" else 2
	for one: int in count:
		var said: String = r.take(what)
		if said == "":
			return []
		out.append(int(names[said]) if names.has(said) else int(r.typed))
	if out.size() == 1:
		out.append(out[0])
	elif out[1] < out[0]:
		r.wrong_at = r.last
	return out


## The whole line as it is kept: {"seq": its number, or 0 when it has none, "allow", "rule", "text"}, or {} when it is none.
static func read_kept(line: String, extended: bool) -> Dictionary:
	var words: PackedStringArray = line.split(" ", false)
	var seq: int = 0
	if words.size() > 0 and words[0].is_valid_int() and words[0].length() < 11:
		seq = int(words[0])
		words.remove_at(0)
		if seq < 1:
			return {}
	if words.size() < 2 or not words[0] in ["permit", "deny"]:
		return {}
	var said: Dictionary = read(" ".join(words.slice(1)), 0, extended)
	if (said["rule"] as Dictionary).is_empty():
		return {}
	return {"seq": seq, "allow": words[0] == "permit", "rule": said["rule"], "text": "%s %s" % [words[0], said["text"]]}


# ---------------------------------------------------------------------------
# Writing

static func write(rule: Dictionary, extended: bool) -> String:
	if not extended:
		return _write_who(rule["from"], true)
	var out := PackedStringArray([rule["proto"], _write_who(rule["from"])])
	var names: Dictionary = TCP_PORTS if rule["proto"] == "tcp" else UDP_PORTS
	if not (rule["from_ports"] as Array).is_empty():
		out.append(_write_ports(rule["from_ports"], names))
	out.append(_write_who(rule["to"]))
	if not (rule["ports"] as Array).is_empty():
		out.append(_write_ports(rule["ports"], names))
	if bool(rule["established"]):
		out.append("established")
	if str(rule["icmp"]) != "":
		out.append(str(rule["icmp"]))
	return " ".join(out)


static func _write_who(who: Array, is_alone: bool = false) -> String:
	if int(who[1]) == Ip.FULL:
		return "any"
	if int(who[1]) == 0:
		return ("" if is_alone else "host ") + Ip.to_text(who[0])
	return "%s %s" % [Ip.to_text(who[0]), Ip.to_text(who[1])]


static func _write_ports(ports: Array, names: Dictionary) -> String:
	var said: Array = ports.map(func(port: int) -> String: return str(names.find_key(port)) if names.values().has(port) else str(port))
	return "eq " + str(said[0]) if ports[0] == ports[1] else "range %s %s" % said


## A mask that has been typed where one turned round belongs: the mask, and what it should have been, as text. [] when there is none.
static func mask_in(rule: Dictionary) -> Array:
	for who: Array in [rule["from"], rule["to"]]:
		if int(who[1]) != Ip.FULL and int(who[1]) != 0 and Ip.is_valid_mask(int(who[1])):
			return [Ip.to_text(who[1]), Ip.to_text(Ip.FULL & ~int(who[1]))]
	return []
