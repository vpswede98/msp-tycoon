extends "res://tests/case_care_c2.gd"
## Somebody who knows what the update does lets the records in before anything has been stopped by it. Whatever the order, the step is about what is
## so now: it never asks for a line that is there already, and it is the same one as after the game has been saved and loaded.

const REC := "k_rec"
const TREAT := "k_treat"
const RECORDS := 8400
const ORDERS_TRIED := 24
const MOST := 40


func _step(h: GameHost) -> Array:
	var state: Dictionary = h.get_state()
	var step: String = Guide.step(state)
	return [step, GuideCareC2.variants(state, step)]


func _loaded(h: GameHost) -> GameHost:
	var out: GameHost = host()
	check(out.load_save(JSON.parse_string(JSON.stringify(h.to_save())) as Dictionary), "it loads")
	return out


func _opens(h: GameHost) -> bool:
	return str(h._sim.connect_port(TREAT, (h._sim.dev(REC).ports["eth0"] as NetworkSim.SimPort).ip, RECORDS)["code"]) == "OK"


## The line as somebody writes it who remembers it from the last time: the treatment room's address in the evening, or "near" in the night
## when both PCs are wiped and DHCP may hand the treatment room a different lease depending on plug order.
func _line(from: String) -> Array:
	return [{"proto": "tcp", "port": RECORDS, "from": from}]


## What can be done now, as commands with a word for each. Nothing is done twice, and the cables come back in the end.
func _choices(h: GameHost, back: Dictionary, from: String) -> Array:
	var out: Array = []
	for id: String in [REC, TREAT]:
		var pc_now: NetworkSim.SimDevice = h._sim.dev(id)
		if pc_now.ill:
			out.append(["wipe " + id, WipePcCommand.new(id)])
		elif pc_now.patch < 2:
			out.append(["update " + id, InstallUpdateCommand.new(id)])
		elif pc_now.restart:
			out.append(["restart " + id, RestartPcCommand.new(id)])
		if h._sim.peer_of(id + "/eth0") == "":
			out.append(["plug " + id, ConnectCableCommand.new(id + "/eth0", str(back[id]))])
	if PcCare.has_guard(h._sim, REC) and (h._sim.dev(REC).guard["open"] as Array).is_empty():
		out.append(["let in", SetGuardCommand.new(REC, true, _line(from))])
	return out


func _in_any_order(begin: Callable, label: String) -> void:
	var rng := RandomNumberGenerator.new()
	for number: int in ORDERS_TRIED:
		rng.seed = number + 1
		var h: GameHost = begin.call()
		var from: String = "near" if label == "night" else str(device(h, TREAT)["ports"]["eth0"]["ip"])
		var back: Dictionary = {}
		for id: String in [REC, TREAT]:
			back[id] = h._sim.peer_of(id + "/eth0")
		if number % 2 == 1 or label == "night":
			hold(h, true)
		var did := PackedStringArray()
		for _turn: int in MOST:
			var can: Array = _choices(h, back, from)
			if can.is_empty():
				break
			var one: Array = can[rng.randi_range(0, can.size() - 1)]
			var reply: Dictionary = h.submit(one[1])
			did.append(str(one[0]) + ("" if bool(reply["ok"]) else " (no)"))
			var now: Array = _step(h)
			equal(_step(_loaded(h)), now, "%s %d, after %s: as after loading" % [label, number, ", ".join(did)])
			if _opens(h):
				check(str(now[0]) != "fix_journal" and not (now[1] as Array).has("door") and not (now[1] as Array).has("door_read"),
						"%s %d, after %s: the records open, and it says %s" % [label, number, ", ".join(did), str(now)])
		check(_opens(h), "%s %d: it ends with the records open: %s" % [label, number, ", ".join(did)])


func test_the_line_can_be_there_first_in_the_evening() -> void:
	_in_any_order(func() -> GameHost:
		var h: GameHost = at("fix")
		go(h, "clinic")
		return h, "evening")


func test_the_line_can_be_there_first_in_the_night() -> void:
	_in_any_order(func() -> GameHost:
		var h: GameHost = at("night")
		called_out(h)
		return h, "night")
