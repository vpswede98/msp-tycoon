class_name CliSession
extends RefCounted
## One black window with a cable to the back of one box: which box it is, how far in one has come, and what the box answers.
##
## The box itself is never changed here. A line that asks for something gives commands, the host judges them, and answer() turns what it
## says into lines on the screen. What can be typed is in data/cli.json, and is read by CliWords.
##
## Of the state it reads the day and the clock in "firm", when they are there, and the box's own entry in "devices": "powered", "name", "model",
## "vlans", "ports" ("mode", "vlan", "allowed", "lit", and "shut" when it is), and
##   "stp_off"  the VLANs that spanning tree is off in. Missing when it is on in all of them
##   "called"   what its prompt says, "" or missing for the name of its model
##   "secret"   its password, scrambled as it stands in the settings. Missing when it has none
##   "console"  "locked" while nobody has given the password it came with. Then "vlans" and what its ports are set to need not be there. "asks" when
##              it wants its password again
##   "started"  when it began the last time, {"day", "minutes"}, the day -1 when nobody knows
##   "startup"  only for a box that forgets: what was saved on it, {"called", "vlans", "ports"} as in CliShow.settings(), {} for nothing
##   "unsaved"  only for a box that forgets: whether something would be gone after a restart

const IN_PORTS: PackedStringArray = ["port", "range"]

var _words: CliWords
var _device_id: String = ""
var _box: Dictionary = {}
var _set_to: Dictionary = {}
var _mode: String = "user"
var _vlan: int = 0
var _ports: Array[String] = []
var _ask: String = ""
var _now: int = -1                    ## the minute it is, counted from the first day, or below 0
## What happens when the host has said yes: {"mode", "vlan", "ports", "lines"}, each only when there is one.
var _then: Dictionary = {}


## `words` is only given by a test that has taken something out of data/cli.json.
func _init(words: CliWords = null) -> void:
	_words = words if words != null else CliWords.new()


## The cable is in and the window is open. Returns the first lines, which are none: a box that has nothing to say only waits.
func open(state: Dictionary, device_id: String) -> Array[String]:
	_device_id = device_id
	_mode = "user"
	_ask = ""
	_then = {}
	see(state)
	return []


## Something else than this window may have changed the box: its page, its plug or its button.
func see(state: Dictionary) -> void:
	_box = (state["devices"] as Dictionary).get(_device_id, {}) as Dictionary
	if state.has("firm"):
		_now = int(state["firm"]["day"]) * GameDate.DAY_MINUTES + int(state["firm"]["clock"])
	_set_to = CliShow.settings(_box)
	_words.port_count = (_set_to["ports"] as Dictionary).size()
	if not is_alive() or str(_box.get("console", "")) != "":
		_mode = "user"
	if not is_alive():
		_ask = ""
		_then = {}


## False while the box has no power. Then the window is black, and nothing that is typed gives an answer.
func is_alive() -> bool:
	return bool(_box.get("powered", false))


## What stands before the line that is being typed. It ends where the player's own letters begin.
func prompt() -> String:
	if not is_alive():
		return ""
	if not _ask.is_empty():
		return _words.say(_ask)
	return _name() + str(_words.mode(_mode)["prompt"])


## Enter has been pressed. Returns
##   "lines"     what the box answers at once
##   "commands"  what the host is asked for, in this order. Stop at the first that is refused, and give every reply to answer()
##   "ask"       "password" when the next line is one, so that it is not shown, "reload" when the next line is a yes or a no, or ""
##   "close"     true when the player has left the box, and the window can be shut
func enter(line: String, state: Dictionary) -> Dictionary:
	see(state)
	_then = {}
	var out: Dictionary = {"lines": [] as Array[String], "commands": [], "ask": "", "close": false}
	if not is_alive():
		return out
	if not _ask.is_empty():
		_hear(line, out)
	elif not line.strip_edges().is_empty() and not line.strip_edges().begins_with("!"):
		_obey(line, out)
	out["ask"] = _ask
	return out


## What the host said to the commands of the last line. `state` is the one after them.
func answer(replies: Array[Dictionary], state: Dictionary) -> Array[String]:
	var then: Dictionary = _then
	_then = {}
	for reply: Dictionary in replies:
		if not bool(reply.get("ok", false)):
			see(state)
			return CliHelp.fold("% " + str(reply.get("text", "")))
	_mode = str(then.get("mode", _mode))
	_vlan = int(then.get("vlan", _vlan))
	_ports.assign(then.get("ports", _ports) as Array)
	see(state)
	var lines: Array[String] = []
	lines.assign(then.get("lines", []) as Array)
	return lines


## The question mark has been pressed after `line`. The line itself stays, and is shown again under the answer.
func help(line: String, state: Dictionary) -> Array[String]:
	see(state)
	if not is_alive() or not _ask.is_empty():
		return []
	var lines: Array[String] = CliHelp.lines(_words, line, _place(), {"last": _words.port_count, "vlans": CliShow.numbers(_known())})
	return lines if not lines.is_empty() else _wrong(line, _words.sort_out(line, _place()))


## Tab has been pressed. Returns the line with its last word written out, or as it was.
func complete(line: String, state: Dictionary) -> String:
	see(state)
	return CliHelp.complete(_words, line, _place()) if is_alive() and _ask.is_empty() else line


## What the box was set to when it was bought, in the form that "startup" has: see the top of this file.
static func old_firm(port_count: int) -> Dictionary:
	var firm: Dictionary = OutWork.read_file(CliWords.PATH)["old_firm"] as Dictionary
	var vlans: Array[Dictionary] = [{"id": 1, "name": ""}]
	var ports: Dictionary = {}
	for number: int in port_count:
		ports[str(number + 1)] = {"trunk": false, "vlan": 1, "allowed": []}
	for vlan: Dictionary in firm["vlans"]:
		vlans.append({"id": int(vlan["id"]), "name": str(vlan["name"])})
		for port: Variant in vlan["ports"] as Array:
			ports[str(int(port))]["vlan"] = int(vlan["id"])
	return {"called": str(firm["called"]), "vlans": vlans, "ports": ports, "stp_off": (firm["stp_off"] as Array).map(func(id: Variant) -> int: return int(id)),
			"secret": SecretWord.scramble(str(firm["password"]))}


static func old_password() -> String:
	return str((OutWork.read_file(CliWords.PATH)["old_firm"] as Dictionary)["password"])


func _is_locked() -> bool:
	return str(_box.get("console", "")) == "locked"


## Whether it wants a password of whoever comes from the outside. While it is locked nothing else is known of it.
func _has_secret() -> bool:
	return _is_locked() or str(_box.get("secret", "")) != ""


func _place() -> String:
	return "locked" if _is_locked() else _mode


func _name() -> String:
	var called: String = str(_set_to["called"])
	return called if not called.is_empty() else _model()


func _model() -> String:
	return str(_box.get("model", "")).to_upper()


func _known() -> Array[int]:
	return CliShow.known(_set_to)


## How many minutes it has been on, or -1 when nobody knows.
func _up_for() -> int:
	var started: Dictionary = _box.get("started", {}) as Dictionary
	if _now < 0 or int(started.get("day", -1)) < 0:
		return -1
	return maxi(_now - int(started["day"]) * GameDate.DAY_MINUTES - int(started["minutes"]), 0)


func _lit() -> Array[String]:
	var out: Array[String] = []
	for port: String in _set_to["ports"]:
		if bool((_box["ports"][port] as Dictionary).get("lit", false)):
			out.append(port)
	return out


## The answer to a question: a password, or whether it may restart.
func _hear(line: String, out: Dictionary) -> void:
	var asked: String = _ask
	_ask = ""
	var said: String = line.strip_edges()
	if asked == "password":
		if not said.is_empty():
			(out["commands"] as Array).append(CliOrders.open_console(_device_id, said))
			_then = {"mode": "admin"}
	elif said.is_empty() or "yes".begins_with(said.to_lower()):
		(out["commands"] as Array).append(CliOrders.restart(_device_id))
		_then = {"mode": "user", "lines": [_words.say("restarted")]}
	else:
		out["lines"] = [_words.say("left_running")] as Array[String]


func _obey(line: String, out: Dictionary) -> void:
	var understood: Dictionary = _words.sort_out(line, _place())
	var command: String = _words.command_in(understood)
	# A question mark alone, where a password should be, is a question as well. Nobody can type one there, and pasting it should lock nobody out.
	if command == "secret" and str(((understood["values"] as Dictionary)["<secret>"] as Dictionary)["word"]) == "?":
		command = ""
	if command.is_empty():
		# A question mark that was typed or pasted together with the rest.
		var asked: String = line.strip_edges(false, true)
		out["lines"] = _wrong(line, understood) if not asked.ends_with("?") else help(asked.left(-1), {"devices": {_device_id: _box}})
		return
	_do(command, understood["values"] as Dictionary, out)


func _do(command: String, values: Dictionary, out: Dictionary) -> void:
	var lines: Array[String] = []
	var commands: Array = out["commands"] as Array
	match command:
		"enable":
			if _mode == "user" and _has_secret():
				_ask = "password"
			else:
				_mode = "admin"
		"disable":
			_go_out(commands)
		"configure":
			_mode = "config"
			lines = [_words.say("configure")]
		"exit":
			out["close"] = not str(_words.mode(_mode)["prompt"]).begins_with("(")
			if bool(out["close"]):
				_go_out(commands)
			else:
				_mode = str(_words.mode(_mode).get("under", "admin"))
		"end":
			_mode = "admin"
		"show_vlans":
			lines = CliShow.vlans(_words, _set_to)
		"show_ports":
			lines = CliShow.ports(_words, _set_to, _lit())
		"show_trunks":
			lines = CliShow.trunks(_words, _set_to, _lit())
		"show_running":
			lines = CliShow.with_head(_words, CliShow.config(_words, _set_to, _name()))
		"show_running_port":
			var one: Array[String] = ["!"]
			one.append_array(CliShow.port_config(_words, _set_to, str(values["<port>"])))
			one.append("end")
			lines = CliShow.with_head(_words, one)
		"show_startup":
			lines = _startup()
		"show_tree":
			lines = CliShow.tree(_words, _set_to, _box["ports"] as Dictionary, _lit(), int(values["<vlan>"]))
		"show_version":
			lines = CliShow.version(_words, str(_box.get("name", _model())), _words.port_count, _name(), _up_for())
		"save":
			commands.append(CliOrders.save(_device_id))
			_then = {"lines": [_words.say("saved")]}
		"reload":
			_ask = "reload"
			if bool(_box.get("unsaved", false)):
				lines.append(_words.say("unsaved"))
			lines.append(_words.say("how"))
		"hostname":
			if str(values["<word>"]) != _name():
				commands.append(CliOrders.give_name(_device_id, str(values["<word>"])))
			_then = {"mode": "config"}
		"secret":
			var given: Dictionary = values["<secret>"] as Dictionary
			commands.append(CliOrders.set_secret(_device_id, str(given["word"]), bool(given["is_scrambled"])))
			_then = {"mode": "config"}
		"no_secret":
			_then = {"mode": "config"}
			if _has_secret():
				commands.append(CliOrders.set_secret(_device_id, ""))
		"vlan":
			_then = {"mode": "vlan", "vlan": int(values["<vlan>"])}
			if not _known().has(int(values["<vlan>"])):
				commands.append(CliOrders.set_vlan(_device_id, int(values["<vlan>"]), ""))
		"no_vlan":
			commands.append(CliOrders.remove_vlan(_device_id, int(values["<vlan>"])))
			_then = {"mode": "config", "lines": _left_without(int(values["<vlan>"]))}
		"stp_on", "stp_off":
			_then = {"mode": "config"}
			if (_set_to["stp_off"] as Array).has(int(values["<vlan>"])) == (command == "stp_on"):
				commands.append(CliOrders.set_spanning_tree(_device_id, int(values["<vlan>"]), command == "stp_on"))
		"name":
			if str(values["<word>"]) != _vlan_name(_vlan):
				commands.append(CliOrders.set_vlan(_device_id, _vlan, str(values["<word>"])))
		"interface":
			_mode = "port"
			_ports = [str(values["<port>"])]
		"range":
			_mode = "range"
			_ports.assign((values["<ports>"] as Array).map(func(port: int) -> String: return str(port)))
		"shut", "open":
			var turned: Array[String] = _ports.filter(func(port: String) -> bool: return (_set_to["ports"][port] as Dictionary).has("shut") != (command == "shut"))
			if not turned.is_empty():
				commands.append(CliOrders.shut_ports(_device_id, turned, command == "shut"))
		_:
			lines = _set_ports(command, values, commands)
	out["lines"] = lines
	if commands.is_empty() and not _then.is_empty():
		# There is nothing to ask the host for.
		answer([], {"devices": {_device_id: _box}})


## Back to where one can only look. A box with a password asks for it the next time, so it has to know.
func _go_out(commands: Array) -> void:
	if _mode != "user" and _has_secret():
		commands.append(CliOrders.close_console(_device_id))
	_mode = "user"


## What happens to the ports of a VLAN that goes: they stay in it, and nothing gets through them.
func _left_without(gone: int) -> Array[String]:
	var single := PackedStringArray()
	var trunks := PackedStringArray()
	for port: String in _set_to["ports"]:
		var now: Dictionary = _set_to["ports"][port] as Dictionary
		if int(now["vlan"]) == gone:
			(trunks if bool(now["trunk"]) else single).append(_words.short_port(port))
	var out: Array[String] = []
	if not single.is_empty():
		out.append_array(CliHelp.fold(_words.say("left_in", {"vlan": gone, "ports": ", ".join(single)})))
	if not trunks.is_empty():
		out.append_array(CliHelp.fold(_words.say("left_native", {"vlan": gone, "ports": ", ".join(trunks)})))
	return out


## The lines about what a port carries. Returns what is wrong, or nothing. Ports that are set like that already are left alone, and those
## that end up alike go to the host together.
func _set_ports(command: String, values: Dictionary, commands: Array) -> Array[String]:
	var number: int = int(values.get("<vlan>", 0))
	var list: Array = values.get("<vlans>", []) as Array
	var groups: Dictionary = {}
	var back := PackedStringArray()
	for port: String in _ports:
		var now: Dictionary = _set_to["ports"][port] as Dictionary
		var name: String = _words.short_port(port)
		var trunk: bool = bool(now["trunk"])
		var vlan: int = int(now["vlan"])
		var carried: Array[int] = []
		if command == "access_vlan" and trunk:
			return [_words.say("first_access", {"port": name})]
		if command in ["native", "allowed", "allowed_add", "allowed_remove"] and not trunk:
			return [_words.say("first_trunk", {"port": name})]
		if trunk:
			carried = CliShow.carried(now)
		match command:
			"mode_access":
				if trunk:
					back.append(name)
					trunk = false
					vlan = 1
				carried = []
			"mode_trunk":
				if not trunk:
					trunk = true
					vlan = 1
					carried = _known()
			"access_vlan":
				vlan = number
			"native":
				# A list that nobody has made shorter has every number in it, also of a VLAN that is not there.
				if not carried.has(number) and not _known().has(number) and _known().all(func(id: int) -> bool: return carried.has(id)):
					carried.append(number)
				if not carried.has(number):
					return CliHelp.fold(_words.say("native_first", {"port": name, "vlan": number}))
				vlan = number
			"allowed":
				carried.assign(list)
			"allowed_add":
				carried.assign(carried + list.filter(func(id: int) -> bool: return not carried.has(id)))
			"allowed_remove":
				carried = carried.filter(func(id: int) -> bool: return not list.has(id))
		if trunk and not carried.has(vlan):
			return CliHelp.fold(_words.say("native_stays", {"port": name, "vlan": vlan}))
		carried.erase(vlan)
		carried.sort()
		if trunk == bool(now["trunk"]) and vlan == int(now["vlan"]) and carried == _sorted(now["allowed"] as Array):
			continue
		var group: Dictionary = groups.get_or_add([trunk, vlan, carried], {"trunk": trunk, "vlan": vlan, "allowed": carried, "ports": [] as Array[String]}) as Dictionary
		(group["ports"] as Array).append(port)
	var is_new: bool = command == "access_vlan" and not _known().has(number)
	if groups.is_empty() and not is_new:
		return []
	var after: Array[String] = []
	if is_new:
		commands.append(CliOrders.set_vlan(_device_id, number, ""))
		after.append(_words.say("vlan_made", {"vlan": number}))
	if not back.is_empty():
		after = CliHelp.fold(_words.say("back_in_one", {"ports": ", ".join(back)}))
	for key: Array in groups:
		var group: Dictionary = groups[key] as Dictionary
		var together: Array[String] = []
		together.assign(group["ports"] as Array)
		var allowed: Array[int] = []
		allowed.assign(group["allowed"] as Array)
		commands.append(CliOrders.set_ports(_device_id, together, bool(group["trunk"]), int(group["vlan"]), allowed))
	_then = {"lines": after}
	return []


static func _sorted(ids: Array) -> Array[int]:
	var out: Array[int] = []
	out.assign(ids)
	out.sort()
	return out


func _vlan_name(id: int) -> String:
	for vlan: Dictionary in _set_to["vlans"]:
		if int(vlan["id"]) == id:
			return str(vlan["name"])
	return ""


## What it would start with. A box that keeps every change has only one set of settings.
func _startup() -> Array[String]:
	if not _box.has("startup"):
		return CliShow.config(_words, _set_to, _name())
	var kept: Dictionary = _box["startup"] as Dictionary
	if kept.is_empty():
		return [_words.say("nothing_saved")]
	var called: String = str(kept.get("called", ""))
	return CliShow.config(_words, CliShow.settings(kept), called if not called.is_empty() else _model())


## What the box says to a line that it cannot follow. The mark stands under the first letter that does not fit, as it was typed after the
## prompt.
func _wrong(line: String, understood: Dictionary) -> Array[String]:
	if _is_locked():
		for place: String in ["user", "admin"]:
			if str(_words.read(line, place)["wrong"]).is_empty() and int(_words.read(line, place)["depth"]) > 0:
				return [_words.say("locked")]
	var lack: Dictionary = _words.lacking(line, understood)
	if str(understood["mode"]) != "do":
		# In one port a real command for the port comes before one for the whole switch.
		var under: String = str(_words.mode(_place()).get("under", ""))
		lack = _words.lacking(line, _words.read(line, _place()))
		if lack.is_empty() and not under.is_empty():
			lack = _words.lacking(line, _words.read(line, under))
	if lack.has("ambiguous") or str(understood["wrong"]) == "ambiguous":
		return CliHelp.fold(_words.say("ambiguous", {"line": line.strip_edges()}))
	if lack.has("instead"):
		return CliHelp.fold((_words.say("lacks" if str(lack["word"]) != "" else "more", lack) + " " + str(lack["instead"])).strip_edges())
	if str(understood["wrong"]).is_empty():
		return [_words.say("incomplete")]
	return [" ".repeat(prompt().length() + int(understood["at"])) + "^", _words.say("invalid")]
