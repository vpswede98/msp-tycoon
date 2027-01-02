extends "res://tests/case_roofs.gd"
## Every line of the evening on the roof, as it is said at every stage of it: nothing left to fill in, nobody says "ring", nothing says that something is broken, and
## the word route is not used before the player has seen a ping stop. ROOFS_LINES=<file> writes all of them there, each in the place it is said, for whoever reads them.

## Words that have no business in it. It is no repair, and nobody measures anything on the screen.
const NEVER: PackedStringArray = [" ring", "broken", "repair", "fault", "error", "good job", "well done", "congrat", "%s", "%d", "dish", "signal strength", "seamless", "!"]
const BEFORE_THE_STOP: PackedStringArray = ["roofs_call", "roofs_order", "roofs_swap", "roofs_up", "roofs_band1", "roofs_band2", "roofs_hang", "roofs_plug", "roofs_aim", "roofs_loosen", "roofs_down", "roofs_link", "roofs_net", "roofs_ping"]

var _lines: PackedStringArray = PackedStringArray()
var _steps: PackedStringArray = PackedStringArray()


func _clean(text: String, label: String, from_us: bool = true) -> void:
	check(text.strip_edges() != "", label + ": says nothing")
	check(not text.contains("{") and not text.contains("}"), "%s: something is not filled in: %s" % [label, text])
	check(not text.contains("  "), "%s: is not clean: %s" % [label, text])
	for word: String in NEVER if from_us else PackedStringArray(["!"]):
		check(not (" " + text.to_lower().replace("the phone is ringing", "")).contains(word), "%s: says \"%s\": %s" % [label, word.strip_edges(), text])
	if not Array(_lines).any(func(line: String) -> bool: return line.ends_with("  " + text)):
		_lines.append("%-38s  %s" % [label, text.replace("\n", " / ")])


func _isp() -> Dictionary:
	return OutWork.read_file("res://data/isp.json")


## What is written in the game itself, with whoever says it and where. The numbers in it are filled in there.
func _all_under(block: Variant, label: String) -> void:
	if block is String:
		_clean(RegEx.create_from_string("\\{[a-z_]+\\}").sub(str(block), "7", true), label, false)
	elif block is Dictionary:
		for key: String in block:
			_all_under(block[key], label + " " + key)
	elif block is Array:
		for one: Variant in block:
			_all_under(one, label)


func _step_of(h: GameHost, expected: String) -> void:
	var state: Dictionary = h.get_state()
	var step: String = Guide.step(state)
	equal(step, expected, "at the %s on %s" % [state["place"]["at"], firm(h)["date"]["text"]])
	if not GuideRoofs.owns(step):
		return
	_steps.append(step)
	for key: String in ["say", "ask", "task", "where"]:
		var text: String = SiteLines.step(state, _isp(), step, key)
		if step == GuideRoofs.CALL and key == "say" and text == "":
			continue      # the phone rings, and the card says so
		_clean(text, "%s %s" % [step, key], step != "roofs_trace")
		if BEFORE_THE_STOP.has(step):
			check(not text.to_lower().contains("route "), "%s %s: nothing has been seen of a route yet: %s" % [step, key, text])
	var note: PackedStringArray = SiteLines.note(state, _isp(), step)
	for part: String in note:
		_clean(part.replace("\n", ", ").replace("  ", " "), step + " YELLOW NOTE")
	var target: Dictionary = GuideSites.targets(state, step)
	check(str(target["kind"]) != "none", step + ": says where")
	if str(target["kind"]) == "cable":
		check(not (target["from"] as Array).is_empty() and not (target["to"] as Array).is_empty(), step + ": from a port to a port")
	if GuideRoofs.NOTES.has(step):
		check(FileAccess.file_exists("res://data/notes/%s.json" % GuideRoofs.NOTES[step]), step + ": its note is there")


func _call_from(h: GameHost, label: String) -> void:
	for line: String in RoofTalk.opening(h.get_state()):
		_clean(line, label)
	var choices: Dictionary = Roofs.words()["call"]["choices"]
	for id: String in choices:
		_clean(str(choices[id]["text"]), label + " YOU")
	for id: String in RoofTalk.asks(h.get_state()):
		for line: String in str(does(h, AskRoofsCommand.new(id))["text"]).split("\n"):
			_clean(line, "%s ANSWER %s" % [label, id])
	equal(RoofTalk.asks(h.get_state()), [], "nothing is asked twice")


## The whole of it as it was meant, from the call to the evening it is done.
## The two letters of January can come on the day Jocke calls from the roof. The phone rings where the player stands, and the letters lie in the office.
func test_the_phone_before_the_letters() -> void:
	with_january = true
	_kept.clear()
	var h: GameHost = at("rings")
	equal(str((firm(h)["spring"] as Dictionary).get("stage", "")), SpringJob.LETTERS, "both came on %s" % firm(h)["date"]["text"])
	_step_of(h, "roofs_call")
	_call_from(h, "call")
	does(h, AnswerRoofsCommand.new(false))
	equal(Guide.step(h.get_state()), "spring_read", "and then the letters")
	_kept.clear()  # the other tests here have no letters in them


func test_every_step_in_turn() -> void:
	var h: GameHost = at("rings")
	_step_of(h, "roofs_call")
	_call_from(h, "call")
	var asked_for: String = roofs(h)["date"]
	var no: GameHost = at("rings")
	does(no, AnswerRoofsCommand.new(false))
	for line: String in RoofTalk.after_answer(no.get_state(), false, asked_for):
		_clean(line, "call NO")
	does(h, AnswerRoofsCommand.new(true))
	for line: String in RoofTalk.after_answer(h.get_state(), true, asked_for):
		_clean(line, "call YES")
	_step_of(h, "roofs_order")
	order_what_is_missing(h)
	check(not GuideRoofs.owns(Guide.step(h.get_state())), "with everything ordered he says no more of it")
	until_saturday(h)
	_step_of(h, "roofs_swap")
	change_router(h)
	_step_of(h, "roofs_up")
	does(h, GoUpCommand.new())
	for pair: Array in [["band1", "roofs_band1"], ["band2", "roofs_band2"], ["dish", "roofs_hang"]]:
		_step_of(h, str(pair[1]))
		does(h, MountDishCommand.new(str(pair[0])))
	_step_of(h, "roofs_plug")
	does(h, DropCableCommand.new())
	_step_of(h, "roofs_aim")
	does(h, ClampDishCommand.new(true))
	_step_of(h, "roofs_loosen")
	does(h, ClampDishCommand.new(false))
	aim(h, -23.0, 1.0)
	does(h, ClampDishCommand.new(true))
	_step_of(h, "roofs_down")
	does(h, ClampDishCommand.new(false))
	to_tight(h)
	_step_of(h, "roofs_down")
	to_down(h)
	_step_of(h, "roofs_link")
	does(h, ConnectCableCommand.new("o_router/lan4", "o_dish/lan"))
	_step_of(h, "roofs_net")
	does(h, SetRouterNetCommand.new("o_router", 0, {"name": "Antenna", "port": "lan4", "tag": 0, "ip": roofs(h)["our_ip"], "mask": M}))
	_step_of(h, "roofs_ping")
	ping(h, "o_pc", roofs(h)["server_ip"])
	_step_of(h, "roofs_route_office")
	office_route(h)
	_step_of(h, "roofs_ping_again")
	ping(h, "o_pc", roofs(h)["server_ip"])
	_step_of(h, "roofs_numbers")
	does(h, SetRouterLanCommand.new("o_router", roofs(h)["new_ip"], M))
	_step_of(h, "roofs_lend")
	var lends: Dictionary = roofs(h)["lends"]
	does(h, SetDhcpCommand.new("o_router", true, lends["first"], lends["last"]))
	_step_of(h, "roofs_to_garage")
	go(h, "garage")
	_step_of(h, "roofs_route_garage")
	garage_route(h)
	_step_of(h, "roofs_done")
	for id: String in RoofTalk.asks(h.get_state()):
		_clean(RoofTalk.question(id), "in the garage afterwards YOU")
		for line: String in str(does(h, AskRoofsCommand.new(id))["text"]).split("\n"):
			_clean(line, "in the garage afterwards ANSWER " + id)
	does(h, EndDayCommand.new())
	check(not GuideRoofs.owns(Guide.step(h.get_state())), "the day after there is nothing left of it: %s" % Guide.step(h.get_state()))
	_write("1")


## What is only said when it went another way: left in the middle, no port in the garage, a server with the office's numbers, a slow night, and a way that is shut.
func test_the_other_steps() -> void:
	var h: GameHost = at("on_roof")
	does(h, GoDownCommand.new())
	_step_of(h, "roofs_up")
	go(h, "garage")
	_step_of(h, "roofs_to_office")
	var full: GameHost = at("saturday")
	change_router(full)
	full._sim.dev("router5").net_limit = full._sim.dev("router5").nets.size()
	full._sim.firm.roofs.r8_by = Roofs.JOCKE
	_step_of(full, "roofs_up")
	check(str(SiteLines.step(full.get_state(), _isp(), "roofs_up", "say")).contains("clinic"), "he says that he has changed the router, and why")
	does(full, GoUpCommand.new())
	to_hung(full)
	to_tight(full)
	to_down(full)
	_step_of(full, "roofs_to_garage")
	go(full, "garage")
	_step_of(full, "roofs_garage_link")
	var slow: GameHost = at("reached")
	slow._sim.firm.roofs.aim = {"side": -23.0, "up": 1.0}
	for _night: int in 2:
		does(slow, EndDayCommand.new())
	equal(roofs(slow)["quality"], "slow", "heard badly")
	var shut: GameHost = at("reached")
	shut._sim.firm.roofs.state = "lit"
	shut._sim.firm.roofs.over_day = -1
	shut._sim.firm.roofs.seen.assign([Roofs.SEEN_STOP, Roofs.SEEN_BACK])  # both pings have been made, and what is left is something else
	for net: RouterNet in shut._sim.dev("router5").nets:
		net.reach.clear()
	go(shut, "office")
	_step_of(shut, "roofs_trace")
	_write("2")


## With the same numbers on the server's own network, the ping never leaves the room. Then the numbers come first.
func test_a_server_with_our_numbers() -> void:
	var h: GameHost = at("joined")
	new_numbers(h)
	var net: String = str(roofs(h)["garage_net"])
	does(h, SetRouterLanCommand.new("o_router", net.get_basename() + ".1", M))
	check(bool(roofs(h)["server_same"]), "the office has the numbers of the server's network")
	_step_of(h, "roofs_numbers")
	_write("3")


func _write(part: String) -> void:
	var out: String = OS.get_environment("ROOFS_LINES")
	if out == "":
		return
	if part == "3":
		for key: String in Roofs.words():
			if not key in ["call", "say", "asked", "things"]:
				_all_under(Roofs.words()[key], "SCREEN " + key)
	if part == "1":
		var cards: Dictionary = OutWork.read_file(OutWork.CARDS_PATH)["days"]
		for key: String in ["roofs_rings", "roofs_day", "roofs_box", "roofs_copied", "roofs_slow"]:
			_clean(str(cards[key]).replace("{took}", RoofWay.took(22)), "day card " + key)
		var errors: Dictionary = OutWork.read_file("res://data/command_errors.json")
		for key: String in errors:
			if key.begins_with("ROOFS_"):
				_clean(str(errors[key]).replace("{date}", "Saturday 17 January"), key)
		for item: String in ["antennas", "antenna_boxes"]:
			_clean(str(OutWork.read_file("res://data/shop.json")["words"]["items"][item]), "price list " + item)
	var file: FileAccess = FileAccess.open(out + "." + part, FileAccess.WRITE)
	file.store_string("\n".join(_lines) + "\n")
