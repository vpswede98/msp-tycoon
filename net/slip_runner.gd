class_name SlipRunner
extends RefCounted
## Somebody of ours does what is on a paper, line by line. Each line is a slip:
##
##   {"id", "op": "take_out", "port"}            pull the cable out of this port
##   {"id", "op": "put_in", "a", "b"}            a cable between two ports
##   {"id", "op": "update", "device"}            install the update that waits
##   {"id", "op": "restart", "device"}
##   {"id", "op": "let_in", "device", "proto", "port", "from"}     one more line in that computer's own firewall
##   {"id", "op": "try", "site", "need", "if_not"}, or with "from", "address", "port", "proto" in place of the first two
##
## "if_not" says what to do when a try fails: "" goes on with the next line, "undo" puts back everything since the last try that worked, and "leave"
## leaves it as it is. After "undo" and "leave" they do nothing more: the rest of the paper counts on what did not work.
##
## They do what it says and nothing else. A line that is refused changes nothing, and they take the next one. What they send are the commands the
## player sends, checked in the same way. Slips are made by the host and never read from a player's computer.

const OPS: PackedStringArray = ["take_out", "put_in", "update", "restart", "let_in", "try"]
const GO_ON := ""
const UNDO := "undo"
const LEAVE := "leave"
const IF_NOT: PackedStringArray = ["", "undo", "leave"]

## What each kind has besides "id" and "op".
const FIELDS: Dictionary = {
	"take_out": {"port": ""}, "put_in": {"a": "", "b": ""}, "update": {"device": ""}, "restart": {"device": ""},
	"let_in": {"device": "", "proto": "", "port": 0, "from": ""},
}
const TRY_NEED: Dictionary = {"site": "", "need": ""}
const TRY_PORT: Dictionary = {"from": "", "address": "", "port": 0, "proto": ""}

## What becomes of a slip, as "how" in what run() says.
const DONE := "done"
const REFUSED := "refused"
const WORKS := "works"
const FAILS := "fails"
const BACK := "back"               ## it was done, and has been undone
const NOT_BACK := "not_back"       ## it was done, and could not be undone
const NOTHING_BACK := "nothing_back"   ## the try said undo, and nothing had been done since the last one that worked
const NOT_REACHED := "not_reached"


## Whether every slip can be read. Whether it can be done is found out when they come to it.
static func check(slips: Array) -> Dictionary:
	if slips.is_empty():
		return NetCommand.refuse("BAD_VALUE", _sentence("SLIPS_NONE"), "slips")
	var ids: Array = []
	for slip: Variant in slips:
		if not _is_slip(slip) or ids.has(slip["id"]):
			return NetCommand.refuse("BAD_VALUE", _sentence("SLIPS_UNREADABLE"), "slips")
		ids.append(slip["id"])
	return NetCommand.accept()


static func _is_slip(slip: Variant) -> bool:
	if not slip is Dictionary or not (slip as Dictionary).get("id", null) is String or str(slip["id"]) == "" or not (slip as Dictionary).get("op", null) is String or not OPS.has(str(slip["op"])):
		return false
	var if_not: Variant = (slip as Dictionary).get("if_not", GO_ON)
	if not if_not is String or not IF_NOT.has(str(if_not)):
		return false
	if str(slip["op"]) == "try":
		# One of the two ways to say what is tried, and not half of each.
		return _has(slip, TRY_NEED) != _has(slip, TRY_PORT)
	return str(if_not) == GO_ON and _has(slip, FIELDS[slip["op"]])


static func _has(slip: Dictionary, fields: Dictionary) -> bool:
	for field: String in fields:
		if not slip.has(field) or not NetCommand._is_like(slip[field], fields[field]) or (fields[field] is String and str(slip[field]) == ""):
			return false
	if fields.has("port") and fields["port"] is int and (int(slip["port"]) < int(fields == TRY_PORT) or int(slip["port"]) > NetworkSim.PORT_MAX):
		return false
	if fields.has("address") and Ip.parse(str(slip["address"])) < 0:
		return false
	return not fields.has("proto") or str(slip["proto"]) in ["tcp", "udp"]


## `who` goes to `site`, does what is on the paper and goes home. Whoever was among our people before stays there.
##
## `doer` is for lines that somebody can do in a way of their own: doer(sim, who, slip) gives what do_it() gives, or {} for one that is not theirs. It is
## asked about what is undone as well.
##
## {"problem": {} or why nothing was done at all, "said": [{"id", "how", "text"}] in the order it happened, "tried": something was tried, "works": the last
## try worked, "went_back", "left", "minutes": how long it took}. The clock goes on while they work, and whoever asked puts it back.
static func run(sim: NetworkSim, who: String, site: String, slips: Array, doer: Callable = Callable()) -> Dictionary:
	var out: Dictionary = {"problem": {}, "said": [], "tried": false, "works": false, "went_back": false, "left": false, "minutes": 0}
	var readable: Dictionary = check(slips)
	if not bool(readable["ok"]):
		out["problem"] = readable
		return out
	var was_here: bool = sim.people.has(who)
	if not was_here:
		sim.add_person(who)
	if str(sim.people[who]) != site:
		var went: Dictionary = act(sim, who, GoCommand.new(site))
		if not bool(went["ok"]):
			out["problem"] = went
	if (out["problem"] as Dictionary).is_empty():
		_work(sim, who, slips, doer, out)
	if not was_here:
		sim.remove_person(who)
	sim._school_found = {}
	sim._settle()
	return out


static func _work(sim: NetworkSim, who: String, slips: Array, doer: Callable, out: Dictionary) -> void:
	var since: Array[Dictionary] = []   # what has been done since the last try that worked: [{"id", "undo"}]
	for at: int in slips.size():
		var slip: Dictionary = slips[at]
		if str(slip["op"]) != "try":
			var done: Dictionary = _one(sim, who, slip, doer, out)
			_say(out, slip, DONE if bool(done["ok"]) else REFUSED, str(done["text"]))
			if bool(done["ok"]):
				since.append({"id": slip["id"], "undo": done.get("undo", [])})
			continue
		var found: Dictionary = _try(sim, slip)
		_spend(sim, out, sim.firm.minutes_for("connect"))
		out["tried"] = true
		out["works"] = str(found.get("code", "")) == "OK"
		_say(out, slip, WORKS if bool(out["works"]) else FAILS, str(found.get("plain", "")))
		if bool(out["works"]):
			since.clear()
			continue
		var if_not: String = str(slip.get("if_not", GO_ON))
		if if_not == GO_ON:
			continue
		if if_not == UNDO:
			_go_back(sim, who, slip, since, doer, out)
		else:
			out["left"] = true
		for rest: Dictionary in slips.slice(at + 1):
			_say(out, rest, NOT_REACHED)
		return


## Everything since the last try that worked, the last of it first.
static func _go_back(sim: NetworkSim, who: String, slip: Dictionary, since: Array[Dictionary], doer: Callable, out: Dictionary) -> void:
	if since.is_empty():
		_say(out, slip, NOTHING_BACK)
		return
	out["went_back"] = true
	since.reverse()
	for one: Dictionary in since:
		var why: String = ""
		for back: Dictionary in one["undo"]:
			var undone: Dictionary = _one(sim, who, back, doer, out)
			if not bool(undone["ok"]) and why == "":
				why = str(undone["text"])
		_say(out, one, BACK if why == "" else NOT_BACK, why)


static func _one(sim: NetworkSim, who: String, slip: Dictionary, doer: Callable, out: Dictionary) -> Dictionary:
	var done: Dictionary = doer.call(sim, who, slip) if doer.is_valid() else {}
	if done.is_empty():
		done = do_it(sim, who, slip)
	_spend(sim, out, int(done.get("minutes", 0)))
	return done


static func _say(out: Dictionary, slip: Dictionary, how: String, text: String = "") -> void:
	(out["said"] as Array).append({"id": slip["id"], "how": how, "text": text})


static func _spend(sim: NetworkSim, out: Dictionary, minutes: int) -> void:
	out["minutes"] = int(out["minutes"]) + minutes
	sim.firm.clock += minutes


# ---------------------------------------------------------------------------

## Do one slip that is not a try. {"ok", "code", "text", "minutes", "undo": the slips that take it back, in the order they are done}.
static func do_it(sim: NetworkSim, who: String, slip: Dictionary) -> Dictionary:
	match str(slip["op"]):
		"take_out":
			return _take_out(sim, who, str(slip["port"]))
		"put_in":
			var put: Dictionary = act(sim, who, ConnectCableCommand.new(str(slip["a"]), str(slip["b"])))
			# By its port: a cable that is put back has another number.
			put["undo"] = [{"op": "take_out", "port": slip["a"]}]
			return put
		"update":
			return _with_way_back(sim, str(slip["device"]), func() -> Dictionary: return act(sim, who, InstallUpdateCommand.new(str(slip["device"]))))
		"restart":
			return _restart(sim, who, str(slip["device"]))
		"let_in":
			return _let_in(sim, who, slip)
		"set_guard":
			return act(sim, who, SetGuardCommand.new(str(slip["device"]), bool(slip["on"]), slip["open"] as Array))
		"update_off":
			return _update_off(sim, slip)
	return NetCommand.refuse("BAD_VALUE", sim.error_text("SLIPS_UNREADABLE"))


static func _take_out(sim: NetworkSim, who: String, port: String) -> Dictionary:
	var there: String = sim.peer_of(port)
	if there == "":
		return NetCommand.refuse("UNKNOWN_CABLE", sim.error_text("SLIP_NO_CABLE"))
	var out: Dictionary = act(sim, who, DisconnectCableCommand.new(sim.port_at(port).cable_id))
	out["undo"] = [{"op": "put_in", "a": port, "b": there}]
	return out


## A computer is restarted. What was waiting for that is finished by it, and can be what stops something.
static func _restart(sim: NetworkSim, who: String, device_id: String) -> Dictionary:
	if sim.device_kind(device_id) != "pc":
		return NetCommand.refuse("NO_RESTART", sim.error_text("SLIP_NO_RESTART", {"device": sim.device_name(device_id) if sim.has_device(device_id) else "That"}))
	var waited: bool = sim.dev(device_id).restart
	var out: Dictionary = _with_way_back(sim, device_id, func() -> Dictionary: return act(sim, who, RestartPcCommand.new(device_id)))
	if not waited:
		out["undo"] = []
	elif not (out["undo"] as Array).is_empty():
		# A restart cannot be undone, so the update it finished is taken off.
		out["undo"][0].merge({"patch": maxi(0, int(out["undo"][0]["patch"]) - 1), "restart": false}, true)
	return out


## One more line, if it is not there already. Whether the firewall is on stays as it is.
static func _let_in(sim: NetworkSim, who: String, slip: Dictionary) -> Dictionary:
	var device_id: String = str(slip["device"])
	var guard: Dictionary = sim.dev(device_id).guard.duplicate(true) if sim.has_device(device_id) else {"on": false, "open": []}
	var line: Dictionary = {"proto": str(slip["proto"]), "port": int(slip["port"]), "from": str(slip["from"])}
	var open: Array = (guard["open"] as Array).duplicate(true)
	if open.has(line):
		return NetCommand.accept().merged({"undo": []})
	var out: Dictionary = act(sim, who, SetGuardCommand.new(device_id, bool(guard["on"]), open + [line]))
	out["undo"] = [{"op": "set_guard", "device": device_id, "on": guard["on"], "open": guard["open"]}]
	return out


static func _with_way_back(sim: NetworkSim, device_id: String, does: Callable) -> Dictionary:
	var undo: Array = []
	if sim.has_device(device_id):
		var device: NetworkSim.SimDevice = sim.dev(device_id)
		undo.append({"op": "update_off", "device": device_id, "patch": device.patch, "restart": device.restart, "guard": device.guard.duplicate(true)})
	var out: Dictionary = does.call()
	out["undo"] = undo
	return out


## The computer as it was before the update.
static func _update_off(sim: NetworkSim, slip: Dictionary) -> Dictionary:
	var device: NetworkSim.SimDevice = sim.dev(str(slip["device"]))
	device.patch = int(slip["patch"])
	device.restart = bool(slip["restart"])
	device.guard = (slip["guard"] as Dictionary).duplicate(true)
	sim._settle()
	sim.after_command("undo_update")
	return NetCommand.accept().merged({"minutes": sim.firm.minutes_for("undo_update")})


## Whether it works now, with the way it took. A link that comes and goes is no link here. Nothing is drawn by chance, as it is for a ping.
static func _try(sim: NetworkSim, slip: Dictionary) -> Dictionary:
	var before: CableLength.View = sim._links
	sim._links = CableLength.View.WORST
	var out: Dictionary = {}
	if slip.has("need") and sim.site_info(str(slip["site"])).has("needs"):
		out = SiteCheck.trace(sim, str(slip["site"]), str(slip["need"]))
	elif slip.has("from") and sim.has_device(str(slip["from"])):
		out = sim.connect_port(str(slip["from"]), Ip.parse(str(slip["address"])), int(slip["port"]), str(slip["proto"]))
	sim._links = before
	return out


## As GameHost does it, with the person who does it: where they stand decides what they can reach, and what is refused changes nothing. The reply
## has "minutes" for how long it takes. The clock stays where it is.
static func act(sim: NetworkSim, who: String, command: NetCommand) -> Dictionary:
	var before: String = sim.who
	sim.who = who
	var verdict: Dictionary = PlaceRules.check(sim, command)
	if bool(verdict["ok"]):
		verdict = command.validate(sim)
	if bool(verdict["ok"]):
		verdict = NetCommand.accept().merged(command.apply(sim), true)
		sim.after_command(command.type_name())
		verdict["minutes"] = sim.firm.minutes_for(command.type_name()) * command.share_of_time()
	sim.who = before
	return verdict


static func _sentence(key: String) -> String:
	return str(OutWork.read_file(NetworkSim.COMMAND_ERRORS_PATH).get(key, key))
