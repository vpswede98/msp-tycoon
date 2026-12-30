class_name Knocks
extends RefCounted
## The log of our router: who has tried to get in from outside, and what came of it. Who comes and when is in data/knocks.json.
##
## A line shows a connection: when, from where, to which of OUR addresses and which port, and whether it was let in, stopped or found nothing
## there. It never shows whether a password was right, and never a try at a neighbour's address.
##
## What came of a line is asked of the network the day the paper is printed, and stays as it was printed. Whatever the player changes
## afterwards shows in the network and not on the paper. In Care.log, "own" is our addresses that day and "came" what came of each
## different line, {"from>to:proto:port": "result rule machine"}. A paper without them asks the network as it is now.

const PATH := "res://data/knocks.json"
const STEPS := "res://data/care_steps.json"
const LET_IN := "let_in"
const STOPPED := "stopped"
const NOTHING := "nothing_there"
const KNOWN := "known"
const TRIES := "tries"
const STRANGER := "stranger"
const GOT := "got"
const SERVER := "server"
## Lines from any address are walked from here. The rules only look at the address.
const STREET := "net:stranger"
const NO_MACHINE := "-"
const NOBODY := "readers"

static var _kept_for: int = 0
static var _kept: Array[Dictionary] = []


static func file() -> Dictionary:
	return OutWork.read_file(PATH)


# ---------------------------------------------------------------------------
# The paper

## One day of the log, the earliest line first: [{"id", "day", "at": minutes, "sec", "from": address as text, "who": what `find` it belongs to or "",
##   "to": one of our addresses as text, "proto", "port", "result": "let_in", "stopped" or "nothing_there", "rule": its place in the list or 0,
##   "machine": id or "", "name": who has that address if we know, "whose": the customer whose page or machine it was for}]. The same day always gives the same lines.
##
## "got" is what there is to see of what the stranger got: what let it in, or the last line of it when nothing did.
static func lines(sim: NetworkSim, site: String, day: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if site != str(file()["site"]) or _own(sim).is_empty():
		return out
	var rng := RandomNumberGenerator.new()
	rng.seed = day * 7919 + 2008
	var taken: Dictionary = {}
	var closed: Array = []  # from and to, in seconds: nobody else comes in the middle of these
	var times: Dictionary = {}  # when each of them has come already
	_together(sim, day, out, taken, closed, times)
	for habit: Dictionary in file()["people"]:
		if int(habit.get("weekday", GameDate.weekday_of(day))) == GameDate.weekday_of(day):
			_habit(sim, day, habit, rng, out, taken, closed, times)
	_readers(sim, day, rng, out, taken, closed)
	out.sort_custom(_is_before)
	return out


static func _is_before(a: Dictionary, b: Dictionary) -> bool:
	return _second_of(a) < _second_of(b)


static func _second_of(line: Dictionary) -> int:
	return int(line["at"]) * 60 + int(line["sec"])


## Those that come many times close together: Micke with his password, and the one nobody knows.
static func _together(sim: NetworkSim, day: int, out: Array[Dictionary], taken: Dictionary, closed: Array, times: Dictionary) -> void:
	var weekday: int = GameDate.weekday_of(day)
	var row: Dictionary = file()["in_a_row"]
	if int(row["weekday"]) == weekday:
		var target: Dictionary = _target(sim, row)
		var start: int = _seconds(str(row["at"]))
		var his: Array = times.get_or_add(row["from"], [])
		for after: Variant in row["after"] as Array:
			his.append(start + int(after))
			_add(sim, day, start + int(after), row, target, out, taken)
			if str(out[-1]["result"]) == LET_IN:
				out[-1]["who"] = TRIES
		closed.append([start - int(file()["alone"]) * 60, start + int((row["after"] as Array)[-1]) + int(file()["alone"]) * 60])
	var stranger: Dictionary = file()["stranger"]
	if int(stranger["weekday"]) != weekday:
		return
	var at: int = _seconds(str(stranger["at"]))
	var first: int = at
	var from: String = _address_of(sim, STRANGER)
	var own: Array = _own(sim)
	own.sort_custom(func(a: String, b: String) -> bool: return Ip.parse(a) < Ip.parse(b))
	var before: int = out.size()
	for ip: String in own:
		for port: Variant in stranger["ports"] as Array:
			_add(sim, day, at, {"from": STRANGER}, {"from": from, "to": ip, "proto": "tcp", "port": int(port), "whose": ""}, out, taken)
			at += int(stranger["every"])
	closed.append([first - 60, at + 60])
	var its: Array = out.slice(before)
	var inside: Array = its.filter(func(line: Dictionary) -> bool: return str(line["result"]) == LET_IN)
	for line: Dictionary in its:
		line["who"] = GOT if inside.has(line) or (inside.is_empty() and line == its[-1]) else STRANGER


static func _habit(sim: NetworkSim, day: int, habit: Dictionary, rng: RandomNumberGenerator, out: Array[Dictionary], taken: Dictionary, closed: Array,
		times: Dictionary) -> void:
	var target: Dictionary = _target(sim, habit)
	var mine: Array = times.get_or_add(habit["from"], [])
	for at: Variant in habit.get("at", []) as Array:
		var second: int = _seconds(str(at)) + rng.randi_range(2, 9)
		mine.append(second)
		if not target.is_empty():
			_add(sim, day, second, habit, target, out, taken)
			if str(out[-1]["result"]) == LET_IN:
				out[-1]["who"] = str(habit.get("find", ""))
	for hours: Array in habit.get("hours", []) as Array:
		var before: int = mine.size()
		for _time: int in int(hours[2]):
			for _attempt: int in 40:
				var second: int = rng.randi_range(_seconds(str(hours[0])), _seconds(str(hours[1])))
				if _is_free(second, closed) and mine.all(func(other: int) -> bool: return absi(other - second) >= int(file()["gap"]) * 60):
					mine.append(second)
					break
		if not target.is_empty():
			for second: int in mine.slice(before):
				_add(sim, day, second, habit, target, out, taken)


## Everybody else reads somebody's page. They fill the day up to its number of lines, first where one address would otherwise
## stand twice in a row without having come twice in a row.
static func _readers(sim: NetworkSim, day: int, rng: RandomNumberGenerator, out: Array[Dictionary], taken: Dictionary, closed: Array) -> void:
	var facts: Dictionary = file()["readers"]
	var all: Array[Dictionary] = []
	for customer: String in facts:
		if customer == "when" or not sim.firm.customers.has_come_to("reached", customer):
			continue
		var door: Dictionary = sim.firm.customers.doors(customer, true).filter(func(one: Dictionary) -> bool: return int(one["inside"]) == sim.hosting.service_port("web"))[0]
		for from: String in facts[customer]:
			all.append(_target(sim, {"from": from, "to": customer, "proto": door["proto"], "port": door["port"]}))
	if all.is_empty():
		return
	out.sort_custom(_is_before)
	var between: Array[int] = []
	for at: int in range(1, out.size()):
		var early: int = _second_of(out[at - 1])
		var late: int = _second_of(out[at])
		if str(out[at]["from"]) == str(out[at - 1]["from"]) and late - early > int(file()["gap"]) * 60 / 2.0:
			for _attempt: int in 40:
				var second: int = rng.randi_range(early + 60, late - 60)
				if _is_free(second, closed):
					between.append(second)
					break
	var bag: Array[Array] = []
	for hours: Array in facts["when"]:
		for _one: int in int(hours[2]):
			bag.append(hours)
	var left: int = int(file()["lines_a_day"]) - out.size()
	var seconds: Array[int] = []
	for number: int in maxi(left, 0):
		var second: int = between[number] if number < between.size() else -1
		while second < 0 or not _is_free(second, closed) or taken.has(second) or seconds.has(second):
			var hours: Array = bag[rng.randi_range(0, bag.size() - 1)]
			second = rng.randi_range(_seconds(str(hours[0])), _seconds(str(hours[1])))
		seconds.append(second)
	seconds.sort()
	var last: int = -1
	for second: int in seconds:
		var who: int = rng.randi_range(0, all.size() - 1)
		if who == last:
			who = (who + 5) % all.size()
		last = who
		_add(sim, day, second, {"from": NOBODY}, all[who], out, taken)


static func _is_free(second: int, closed: Array) -> bool:
	return closed.all(func(pair: Array) -> bool: return second < int(pair[0]) or second > int(pair[1]))


static func _add(sim: NetworkSim, day: int, second: int, who: Dictionary, target: Dictionary, out: Array[Dictionary], taken: Dictionary) -> void:
	while taken.has(second):
		second += 1
	taken[second] = true
	var came: Dictionary = _came(sim, target)
	@warning_ignore("integer_division")
	out.append({"id": "%d-%05d" % [day, second], "day": day, "at": second / 60, "sec": second % 60, "from": target["from"], "who": "", "to": target["to"],
			"proto": target["proto"], "port": target["port"], "result": came["result"], "rule": came["rule"], "machine": came["machine"],
			"name": str(who["from"]) if not str(who["from"]) in [NOBODY, STRANGER] else "", "whose": target["whose"]})


static func _seconds(text: String) -> int:
	var parts: PackedStringArray = text.split(":")
	return parts[0].to_int() * 3600 + parts[1].to_int() * 60 + (parts[2].to_int() if parts.size() > 2 else 0)


# ---------------------------------------------------------------------------
# Who goes where

## The address of somebody by the name they have in data/knocks.json. Text that is an address already stays as it is.
static func _address_of(sim: NetworkSim, who: String) -> String:
	if Ip.parse(who) >= 0:
		return who
	var host: String = ""
	match who:
		"office":
			return str((sim.firm.lines.get("office", {}) as Dictionary).get("ip", ""))
		"work":
			host = str(Care.value("strangers")["micke_work"])
		STRANGER:
			host = str(Care.value("strangers")["walks_by"])
		_:
			if sim.firm.customers.has(who) and sim.firm.customers.has_come_to("reached", who):
				host = str(sim.firm.customers.of(who)["home"])
	return Ip.to_text(sim.port_address(host + "/eth0")) if host != "" else ""


## Where somebody with this habit goes: {"from", "to", "proto", "port", "whose"}, or {}. They use the way in that works, if there is one.
static func _target(sim: NetworkSim, habit: Dictionary) -> Dictionary:
	var to: String = str(habit["to"])
	var from: String = _address_of(sim, str(habit["from"]))
	if from == "" or (to != SERVER and not sim.firm.customers.has_come_to("reached", to)):
		return {}
	var doors: Array[Dictionary] = []
	if str(habit.get("door", "")) == "copy":
		if not sim.firm.errands.paper("tomas").is_empty():
			doors.append(Errands.info("tomas")["door"])
		doors.append(sim.firm.customers.doors(to, true)[0])
	else:
		doors.append({"proto": habit.get("proto", "tcp"), "port": habit["port"]})
	var ways: Array[Dictionary] = []
	for door: Dictionary in doors:
		for ip: String in _own(sim):
			ways.append({"from": from, "to": ip, "proto": str(door["proto"]), "port": int(door["port"]), "whose": to if to != SERVER else ""})
	if _is_printed(sim):
		for way: Dictionary in ways:
			if (sim.firm.care.log["came"] as Dictionary).has(_key(way)):
				return way
	else:
		for way: Dictionary in ways:
			var came: Dictionary = _came(sim, way)
			if str(came["result"]) == LET_IN and _is_theirs(sim, to, str(came["machine"])):
				return way
	return {} if bool(habit.get("only_if_in", false)) else ways[0]


static func _is_theirs(sim: NetworkSim, to: String, machine_id: String) -> bool:
	var machine: NetworkSim.SimDevice = sim.hosting.machine(machine_id)
	return machine_id == NetworkSim.SERVER if to == SERVER else machine != null and machine.customer == to


# ---------------------------------------------------------------------------
# What came of it

static func _is_printed(sim: NetworkSim) -> bool:
	return not (sim.firm.care.log.get("own", []) as Array).is_empty()


## Our addresses on the paper, as text.
static func _own(sim: NetworkSim) -> Array:
	if _is_printed(sim):
		return (sim.firm.care.log["own"] as Array).duplicate()
	return sim.own_addresses().map(func(ip: int) -> String: return Ip.to_text(ip))


static func _key(way: Dictionary) -> String:
	return "%s>%s:%s:%d" % [way["from"], way["to"], way["proto"], way["port"]]


## {"result", "rule", "machine"}: as it was printed, or as the network says now.
static func _came(sim: NetworkSim, way: Dictionary) -> Dictionary:
	var printed: String = str((sim.firm.care.log.get("came", {}) as Dictionary).get(_key(way), ""))
	if printed == "":
		return _ask(sim, way)
	var parts: PackedStringArray = printed.split(" ")
	return {"result": parts[0], "rule": parts[1].to_int(), "machine": parts[2] if parts[2] != NO_MACHINE else ""}


## The rules of the router decide, from the top. What they let in is walked to the machine, and a door that nobody is behind has nothing there.
static func _ask(sim: NetworkSim, way: Dictionary) -> Dictionary:
	var out: Dictionary = {"result": STOPPED, "rule": 0, "machine": ""}
	var gate: NetworkSim.SimDevice = IspLines._gate(sim)
	if gate == null:
		return out
	var to: int = Ip.parse(str(way["to"]))
	var rule: Dictionary = FirewallRule.deciding(gate.rules, str(way["from"]), Walk._outside_of(gate, to), str(way["proto"]), int(way["port"]))
	out["rule"] = gate.rules.find(rule) + 1 if not rule.is_empty() else 0
	if rule.is_empty() or str(rule["action"]) == FirewallRule.BLOCK:
		return out
	var connection: Dictionary = {"proto": str(way["proto"]), "port": int(way["port"]), "at_port": int(way["port"]), "forwarded": []}
	var started: Array[String] = []
	var walked: Dictionary = sim._walk(STREET, Ip.parse(str(way["from"])), to, "connection", false, [], started, connection)
	out["result"] = NOTHING
	if str(walked["code"]) == "OK" and Walk._listens(sim, sim.dev(str(walked["end_device"])), str(connection["proto"]), int(connection["at_port"])):
		out["result"] = LET_IN
		out["machine"] = str(walked["end_device"])
	return out


## What Care keeps of the paper from the day it is printed: {"own", "came"}.
static func print_out(sim: NetworkSim) -> Dictionary:
	var care: Care = sim.firm.care
	care.log.merge({"own": [], "came": {}}, true)
	var out: Dictionary = {"own": _own(sim), "came": {}}
	for line: Dictionary in _all_days(sim):
		out["came"][_key(line)] = "%s %d %s" % [line["result"], line["rule"], line["machine"] if str(line["machine"]) != "" else NO_MACHINE]
	return out


## Whether these can have come from print_out(). Asked of every save.
static func is_a_paper(own: Variant, came: Variant) -> bool:
	if not own is Array or not came is Dictionary or (own as Array).size() > 2 or (own as Array).is_empty() != (came as Dictionary).is_empty():
		return false
	for ip: Variant in own as Array:
		if not _is_address(str(ip)) or (own as Array).count(ip) > 1:
			return false
	var way := RegEx.create_from_string("^([0-9.]+)>([0-9.]+):(tcp|udp):([0-9]{1,5})$")
	var end := RegEx.create_from_string("^(let_in|stopped|nothing_there) ([0-9]{1,4}) ([A-Za-z0-9_]+|-)$")
	for key: Variant in came as Dictionary:
		var there: RegExMatch = way.search(str(key))
		if there == null or not came[key] is String or end.search(came[key]) == null:
			return false
		if not _is_address(there.get_string(1)) or not (own as Array).has(there.get_string(2)) or there.get_string(4).to_int() < 1 or there.get_string(4).to_int() > 65535:
			return false
	return true


static func _is_address(text: String) -> bool:
	return Ip.parse(text) >= 0 and Ip.to_text(Ip.parse(text)) == text


static func _all_days(sim: NetworkSim) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var from: int = int(sim.firm.care.log["from_day"])
	if from >= 0:
		for day: int in range(from, from + int(Care.value("log")["days"])):
			out.append_array(lines(sim, str(Care.value("log")["site"]), day))
	return out


## All the days that are on the paper. Nobody may change what they get here: it is kept from one time to the next.
static func on_paper(sim: NetworkSim) -> Array[Dictionary]:
	if not _is_printed(sim):
		if not sim._site_found.has("knocks"):
			sim._site_found["knocks"] = _all_days(sim)
			(sim._site_found["knocks"] as Array).make_read_only()
		return sim._site_found["knocks"]
	var care: Care = sim.firm.care
	var paper: int = [care.log["from_day"], care.log["own"], care.log["came"], _address_of(sim, "office")].hash()
	if paper != _kept_for or _kept.is_empty():
		_kept = _all_days(sim)
		_kept.make_read_only()
		_kept_for = paper
	return _kept


# ---------------------------------------------------------------------------
# The rings

static func _line(sim: NetworkSim, id: String) -> Dictionary:
	for line: Dictionary in on_paper(sim):
		if str(line["id"]) == id:
			return line
	return {}


static func _ringed(sim: NetworkSim) -> Array[Dictionary]:
	return on_paper(sim).filter(func(line: Dictionary) -> bool: return (sim.firm.care.log["marks"] as Array).has(line["id"]))


static func _is_strange(line: Dictionary) -> bool:
	return str(line["who"]) in [STRANGER, GOT]


## True when something let the stranger in.
static func _got_in(sim: NetworkSim) -> bool:
	return on_paper(sim).any(func(line: Dictionary) -> bool: return str(line["who"]) == GOT and str(line["result"]) == LET_IN)


## The things to find that have a ring round them: some of "known", "tries", "stranger" and "got". A ring round what let the stranger in
## is a ring round the stranger too. When nothing let it in, any of its lines says so.
static func found(sim: NetworkSim) -> Array:
	var rung: Array = _ringed(sim).map(func(line: Dictionary) -> String: return str(line["who"]))
	if rung.has(GOT) or (rung.has(STRANGER) and not _got_in(sim)):
		rung.append_array([STRANGER, GOT])
	return (Care.value("log")["find"] as Array).filter(func(one: String) -> bool: return rung.has(one))


## How many times in a row Micke is in it, for {n}. 0 when he is only there once.
static func tries_in_a_row(sim: NetworkSim) -> int:
	var times: int = on_paper(sim).filter(func(line: Dictionary) -> bool: return str(line["who"]) == TRIES).size()
	return times if times > 1 else 0


static func is_read(sim: NetworkSim) -> bool:
	var rings: Array = found(sim)
	return not rings.is_empty() and to_find(sim).all(func(one: String) -> bool: return rings.has(one))


## What there is to find on this paper. "known" is only there with Tomas as a customer who has got in, "tries" with Micke in it several times.
static func to_find(sim: NetworkSim) -> Array:
	var there: Dictionary = {}
	for line: Dictionary in on_paper(sim):
		there[line["who"]] = true
	return (Care.value("log")["find"] as Array).filter(func(one: String) -> bool: return there.has(one) and (one != TRIES or tries_in_a_row(sim) > 1))


static func check_mark(sim: NetworkSim, line_id: String) -> Dictionary:
	if not sim.firm.care.has_come_to(Care.LOG) or sim.place != NetworkSim.GARAGE or _line(sim, line_id).is_empty():
		return NetCommand.refuse("NO_SUCH_LINE", sim.error_text("NO_SUCH_LINE"), "line_id")
	return NetCommand.accept()


## A ring round a line, or away with it. Returns {"on": bool, "found": found()}, and for a new ring "text": [what Jocke says about that line]
## and "then": what he says about the whole paper, when that thing had a ring already or nothing is left to find, or "".
static func mark(sim: NetworkSim, line_id: String) -> Dictionary:
	var marks: Array = sim.firm.care.log["marks"]
	if marks.has(line_id):
		marks.erase(line_id)
		return {"on": false, "found": found(sim)}
	var line: Dictionary = _line(sim, line_id)
	var before: Array = found(sim)
	var text: Array[String] = _said_of(sim, line)
	marks.append(line_id)
	return {"on": true, "found": found(sim), "text": text, "then": _then(sim, line, before)}


## Whether there is more to look for. `before` is what had a ring before this one. A ring round somebody nobody asked about says nothing of that.
static func _then(sim: NetworkSim, line: Dictionary, before: Array) -> String:
	var there: Array = to_find(sim)
	var its: Array = ([STRANGER, GOT] if _is_strange(line) else [str(line["who"])]).filter(func(one: String) -> bool: return there.has(one))
	if its.is_empty():
		return ""
	if is_read(sim):
		return _words("found_all", {})
	return _words("found_already", {}) if its.all(func(one: String) -> bool: return before.has(one)) else ""


## What Jocke says about a line before it has its ring.
static func _said_of(sim: NetworkSim, line: Dictionary) -> Array[String]:
	var out: Array[String] = []
	var values: Dictionary = {"port": line["port"], "no": line["rule"], "n": tries_in_a_row(sim), "stranger_ip": line["from"], "who": sim.firm.customers.called(str(line["whose"]))}
	var is_in: bool = str(line["result"]) == LET_IN
	if _is_strange(line):
		var before: Array[Dictionary] = _ringed(sim).filter(_is_strange)
		var own: Array = []
		for one: Dictionary in on_paper(sim).filter(_is_strange):
			if not own.has(one["to"]):
				own.append(one["to"])
		if before.is_empty():
			out.append(_words("ring_stranger", values))
		elif own.size() > 1 and str(line["to"]) == str(own[1]) and not before.any(func(one: Dictionary) -> bool: return str(one["to"]) == str(own[1])):
			out.append(_words("ring_second", {"wan": own[0], "second": own[1]}))
		if not is_in:
			# Once it is known what came of it, nobody is sent back to the rest of its lines.
			if found(sim).has(GOT):
				return out
			out.append(_words("ring_stopped_here" if _got_in(sim) else "ring_stopped", values))
		elif int(line["port"]) == sim.hosting.service_port("web"):
			out.append(_words("ring_web", values))
		elif str(line["machine"]) == NetworkSim.SERVER:
			var all: String = _words("ring_server_page", values)
			# He has only said it when he has.
			out.append(all if sim.firm.has_seen("remark_office_open_everybody") else all.get_slice(", and I've", 0) + ".")
		else:
			values["machine"] = _machine_words(sim, str(line["machine"]))
			out.append(_words("ring_let_in", values))
		return out
	match str(line["who"]):
		KNOWN:
			return [_words("ring_tomas", values)]
		TRIES:
			return [_words("ring_micke" if tries_in_a_row(sim) > 1 else "ring_known", {"n": tries_in_a_row(sim), "who": called(sim, Customers.MICKE)})]
	var name: String = str(line["name"])
	if name == "work" and not sim.firm.care.has_said("micke", "work_address"):
		return [_words("ring_micke_work" if is_in else "ring_shut", values)]
	if name == "office":
		return [_words("ring_us", values)]
	if name != "":
		values["who"] = called(sim, Customers.MICKE if name == "work" else name)
		return [_words("ring_known" if is_in else "ring_known_shut", values)]
	return [_words("ring_nobody" if is_in else "ring_shut", values)]


static func called(sim: NetworkSim, customer: String) -> String:
	if customer == Customers.INGEGERD:
		return sim.firm.customers.who_tries(customer)
	return sim.firm.customers.called(customer) if sim.firm.customers.has(customer) else ""


static func _machine_words(sim: NetworkSim, id: String) -> String:
	var machine: NetworkSim.SimDevice = sim.hosting.machine(id)
	if machine != null and sim.firm.customers.has(machine.customer):
		return str(file()["words"]["machine_of"]).format({"who": sim.firm.customers.called(machine.customer)})
	return str(file()["words"]["machine_server" if id == NetworkSim.SERVER else "machine_other"])


static func _words(key: String, values: Dictionary) -> String:
	var own: Dictionary = file()["words"]
	return str(own[key] if own.has(key) else (OutWork.read_file(STEPS)["c1"]["remarks"] as Dictionary)[key]).format(values)


## The slip beside the paper: whose address is which, as far as anybody has told us. [{"name", "ip"}]
static func people(sim: NetworkSim) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for customer: String in sim.firm.customers.ids():
		if sim.firm.customers.has_come_to("reached", customer):
			out.append({"name": called(sim, customer), "ip": _address_of(sim, customer)})
	if sim.firm.care.has_said("micke", "work_address"):
		out.append({"name": str(file()["words"]["work"]), "ip": _address_of(sim, "work")})
	if _address_of(sim, "office") != "":
		out.append({"name": str(file()["words"]["office"]), "ip": _address_of(sim, "office")})
	return out


## "printed" is the day and the minute the paper was printed.
static func snapshot(sim: NetworkSim) -> Dictionary:
	return {"lines": on_paper(sim), "found": found(sim), "to_find": to_find(sim), "read": sim.firm.care.is_done(Care.LOG), "people": people(sim),
			"printed": {"day": int(sim.firm.care.log["from_day"]) + int(Care.value("log")["days"]), "at": GameDate.minutes_of(str(file()["printed_at"]))}}
