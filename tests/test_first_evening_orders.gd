extends "res://tests/case_orders.gd"
## The first evening, up to the last job on the bench, by a player who does exactly what the
## yellow marks and the yellow note say. He may have put any cable anywhere and typed anything
## before he starts to listen. From everywhere the advice has to lead to the end: never in a
## circle, never a number that is turned down afterwards, never a ping that cannot work.

const LIMIT := 34
## What PC-1 can have: address, mask, gateway.
const PC_SETTINGS: Array = [["", "", ""], ["192.168.1.50", M, ""], ["192.168.1.20", M, ""], ["10.0.5.2", M, "10.0.5.1"],
		["192.168.2.50", M, "192.168.2.1"], ["192.168.1.50", "255.255.0.0", "192.168.1.1"], ["192.168.1.1", M, ""],
		["192.168.1.50", "255.255.255.192", ""], ["192.168.1.50", M, "192.168.1.99"]]
## What the router can have: ETH 0 and ETH 1, each an address and a mask.
const ROUTER_SETTINGS: Array = [["", "", "", ""], ["192.168.1.1", M, "192.168.2.1", M], ["10.0.5.1", M, "192.168.1.1", M],
		["192.168.2.1", M, "192.168.1.1", M], ["192.168.1.1", "255.255.0.0", "", ""], ["192.168.1.20", M, "192.168.9.1", M]]
const PC1_ENDS: PackedStringArray = ["", "switch/1", "router/eth0", "router/eth1", "pc2/eth0"]
const PC2_ENDS: PackedStringArray = ["", "switch/2", "router/eth0", "router/eth1"]
const ROUTER_ENDS: PackedStringArray = ["", "eth0", "eth1", "both"]

static var _saves: Dictionary = {}
static var _known: Dictionary = {}  ## where he has been before, on a way that led to the end
var _his := RegEx.create_from_string("Jocke +(\\d+\\.\\d+\\.\\d+\\.\\d+)")
var _mine := RegEx.create_from_string("me +(\\d+\\.\\d+\\.\\d+)\\. and")


func test_what_stopped_the_impatient_player() -> void:
	var h: GameHost = host()
	cable(h, "pc1/eth0", "router/eth0")
	_jocke(h)
	check(Guide.step(h.get_state()) != "cable_pc2", "PC-1 in the router is not PC-1 in the switch")
	cable(h, "pc2/eth0", "router/eth1")
	pc(h, "pc1", "10.0.5.2", M, "10.0.5.1")
	_listen(h, "both PCs in the router")


func test_a_routed_bench_that_works_is_done() -> void:
	var h: GameHost = host()
	cable(h, "pc1/eth0", "router/eth0")
	cable(h, "pc2/eth0", "router/eth1")
	_jocke(h)
	router(h, "eth0", "10.0.5.1")
	router(h, "eth1", "192.168.2.1")
	pc(h, "pc1", "10.0.5.2", M, "10.0.5.1")
	check(not Guide.step(h.get_state()).contains("cable") and Guide.targets(h.get_state()).get("window", "") == "console",
			"nothing is asked for but to try it: " + Guide.step(h.get_state()))
	_listen(h, "a routed bench")


func test_from_every_cabling_before_the_first_ping() -> void:
	_every(0)


func test_from_every_cabling_after_the_first_ping() -> void:
	_every(1)


func test_from_every_cabling_after_the_router_answered() -> void:
	_every(2)


func _every(jobs: int) -> void:
	var tried: int = 0
	var h: GameHost = null
	for one: String in PC1_ENDS:
		for two: String in PC2_ENDS:
			if (one == two and one != "") or (one == "pc2/eth0" and two != ""):
				continue
			for third: String in ROUTER_ENDS:
				for settings: Array in PC_SETTINGS:
					for ports: Array in ROUTER_SETTINGS:
						# The router's addresses matter least before the first ping.
						if jobs == 0 and ports != ROUTER_SETTINGS[0] and third != "":
							continue
						if _is_left_out(5):
							continue
						if h == null or not _emptied(h, jobs):
							h = _after(jobs)
						if not _cables(h, one, two, third):
							continue
						for index: int in 2:
							if ports[index * 2] != "":
								router(h, "eth%d" % index, ports[index * 2], ports[index * 2 + 1])
						pc(h, "pc1", settings[0], settings[1], settings[2])
						_jocke(h)
						tried += 1
						_listen(h, "%d jobs done, PC-1 in %s with %s, PC-2 in %s, router %s with %s" % [jobs, one, settings, two, third, ports])
						if not failures.is_empty():
							return
	check(tried > 60, "every combination was tried: %d" % tried)


func _cables(h: GameHost, one: String, two: String, third: String) -> bool:
	if one != "" and not bool(cable(h, "pc1/eth0", one)["ok"]):
		return false
	if two != "" and not bool(cable(h, "pc2/eth0", two)["ok"]):
		return false
	for index: int in 2:
		if third in ["eth%d" % index, "both"] and not bool(cable(h, "router/eth%d" % index, "switch/%d" % (20 + index))["ok"]):
			return false
	return true


## Everything out and cleared, to begin again in the same garage. False when a job was done since.
func _emptied(h: GameHost, jobs: int) -> bool:
	var state: Dictionary = h.get_state()
	if (state["jobs"] as Array).count(true) != jobs:
		return false
	for line: Dictionary in state["cables"]:
		h.submit(DisconnectCableCommand.new(int(line["id"])))
	pc(h, "pc1", "", "")
	router(h, "eth0", "", "")
	router(h, "eth1", "", "")
	return true


## A garage with so many jobs done, and then everything pulled out and cleared again.
func _after(jobs: int) -> GameHost:
	if jobs == 0:
		return host()
	if not _saves.has(jobs):
		var made: GameHost = host()
		lan(made)
		equal(ping(made, "pc1", "192.168.1.20")["code"], "OK", "the first ping")
		if jobs == 2:
			equal(ping(made, "pc1", "192.168.1.1")["code"], "OK", "the router answers")
		for port_id: String in ["pc1/eth0", "pc2/eth0", "router/eth0"]:
			unplug(made, port_id)
		pc(made, "pc1", "", "")
		router(made, "eth0", "", "")
		_saves[jobs] = JSON.stringify(made.to_save())
	var h: GameHost = host()
	check(h.load_save(JSON.parse_string(_saves[jobs]) as Dictionary), "the save loads")
	return h


func _listen(h: GameHost, label: String) -> void:
	var path: Array[String] = []
	var been: Dictionary = {}
	_held = ""
	for turn: int in LIMIT:
		var state: Dictionary = _jocke(h)
		if bool((state["jobs"] as Array)[2]):
			_known.merge(been)
			return
		var step: String = Guide.step(state)
		path.append(step)
		var now: String = _where(state)
		if _known.has(now):
			_known.merge(been)
			return
		check(not been.has(now), "%s: in a circle: %s" % [label, path])
		been[now] = true
		var note: String = _read(state, step, label)
		if failures.is_empty():
			_do(h, state, step, note, label)
		if not failures.is_empty():
			failures.append("by way of %s, note: %s" % [path, note.replace("\n", " | ")])
			return
	check(false, "%s: not there after %d steps: %s" % [label, LIMIT, path])


## Everything the advice can depend on. Which of the switch's ports a cable is in does not matter.
func _where(state: Dictionary) -> String:
	var parts: Array = [state["jobs"], _held]
	for port_id: String in ["pc1/eth0", "pc2/eth0", "router/eth0", "router/eth1"]:
		var box: Dictionary = state["devices"][port_id.get_slice("/", 0)]
		var port: Dictionary = box["ports"][port_id.get_slice("/", 1)]
		parts.append([port["ip"], port["mask"], "switch" if str(port["peer"]).begins_with("switch") else port["peer"], box.get("gateway", "")])
	return str(parts)


## The note and what is compared under it, as they stand on the yellow paper.
func _read(state: Dictionary, step: String, label: String) -> String:
	var lines := FriendLines.new(state, _friend, {}, {})
	var note: String = "\n".join(lines.note(step))
	var seen: Dictionary = Guide.compare(state)
	var paper: String = note
	if not seen.is_empty():
		paper += "\n%s %s\n%s %s" % [seen["a_label"], seen["a"], seen["b_label"], seen["b"]]
	var real: String = str(state["devices"]["pc2"]["ports"]["eth0"]["ip"])
	for found: RegExMatch in _his.search_all(paper):
		check(found.get_string(1) == real, "%s: %s: the note says Jocke is %s and he is %s" % [label, step, found.get_string(1), real])
	for key: String in ["say", "ask", "task", "where"]:
		var text: String = lines.step(step, key)
		check(text != "" and not text.contains("{"), "%s: %s has no %s: %s" % [label, step, key, text])
		if key in ["say", "ask"] and note.begins_with("ping "):
			for found: RegExMatch in _address.search_all(text):
				check(note == "ping " + found.get_string(), "%s: %s: he says %s and the note says %s" % [label, step, found.get_string(), note])
	return note


func _do(h: GameHost, state: Dictionary, step: String, note: String, label: String) -> void:
	var target: Dictionary = Guide.targets(state)
	match str(target["kind"]):
		"cable":
			_plug(h, target)
		"router":
			_held = ""
			var clear: bool = note.contains("empty")
			var ip: String = "" if clear else _address.search(note).get_string()
			var reply: Dictionary = router(h, str(target["port"]), ip, "" if clear else _mask.search(note).get_string(1))
			check(bool(reply["ok"]), "%s: %s: the router turns down what the note says: %s" % [label, step, reply["text"]])
			check(Guide.step(h.get_state()) != step, "%s: %s: still asked for after it was done" % [label, step])
		"pc":
			_held = ""
			if target["window"] == "console":
				var asked: String = note.trim_prefix("ping ")
				check(asked != note and ping(h, "pc1", asked)["code"] == "OK", "%s: %s: '%s' does not work" % [label, step, note])
				return
			_type_in(h, step, note, label)
		_:
			check(false, "%s: %s points nowhere: %s" % [label, step, target])


func _type_in(h: GameHost, step: String, note: String, label: String) -> void:
	var mine: Dictionary = device(h, "pc1")
	var ip: String = str(mine["ports"]["eth0"]["ip"])
	var mask: String = str(mine["ports"]["eth0"]["mask"])
	var gateway: String = str(mine.get("gateway", ""))
	var part: RegExMatch = _mine.search(note)
	if part != null:
		if ip.get_basename() != part.get_string(1) or step.begins_with("same_address"):
			ip = part.get_string(1) + ".50"
		mask = _mask.search(note).get_string(1)
	elif note.begins_with("mask"):
		mask = _mask.search(note).get_string(1)
	else:
		gateway = _address.search(note).get_string()
	var reply: Dictionary = pc(h, "pc1", ip, mask, gateway)
	if not bool(reply["ok"]) and str(reply["field"]) == "gateway":
		check(str(reply["text"]).to_lower().contains("clear"), "%s: %s: what to do about the gateway: %s" % [label, step, reply["text"]])
		reply = pc(h, "pc1", ip, mask, "")
	check(bool(reply["ok"]), "%s: %s: the PC turns down what the note says: %s" % [label, step, reply["text"]])
	_jocke(h)
	var next: String = Guide.step(h.get_state())
	check(Guide.stage(next) != Guide.stage(step) or not next.contains("pc1") or next.contains("mask"), "%s: %s asked for %s, and then came %s" % [label, step, ip, next])
