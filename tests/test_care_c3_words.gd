extends "res://tests/case_care.gd"
## What is said on the two evenings after the Monday: data/care_talk_c3.json, data/care_steps_c3.json and two reality notes. Every step has its words
## and a place to point at, nobody says what the player is to find out, and what was left from the night can still be done.
##
## The states here are made by hand from the day of the three papers, so this asks what is said of a state, and not whether playing leads there.

const TALK := "res://data/care_talk_c3.json"
const RINGS := "\\b(ring|rings|ringing|rang|rung)\\b"
const DATES := "\\b\\d{1,2}(st|nd|rd|th)?\\s+(of\\s+)?(january|february|november|december)\\b|\\b(january|february|november|december)\\s+\\d"
const NOTES: PackedStringArray = ["watching", "own_network"]
const NEVER: PackedStringArray = ["security", "secure", "monitoring", "vacuum", "hoover", "great job", "seamless"]
const FRIDAY := [2008, 11, 21]
const MORNING := [2008, 11, 24]

static var _papers_day: String = ""


func _all_texts(value: Variant, path: String = "") -> Array:
	var out: Array = []
	if value is Dictionary:
		for key: String in value as Dictionary:
			out.append_array(_all_texts(value[key], key if path == "" else path + "/" + key))
	elif value is Array:
		for index: int in (value as Array).size():
			out.append_array(_all_texts(value[index], "%s/%d" % [path, index]))
	elif value is String:
		out.append([path, value])
	return out


func _finds(pattern: String, text: String) -> bool:
	var words := RegEx.new()
	words.compile("(?i)" + pattern)
	return words.search(text) != null


func _new_texts() -> Array:
	return _all_texts(OutWork.read_file(TALK)["c3"]) + _all_texts(GuideCareC3.file())


# ---------------------------------------------------------------------------
# The files

func test_the_new_words_only_add() -> void:
	var before: Dictionary = CareTalk.join(OutWork.read_file(Care.TALK)["c1"], OutWork.read_file(CareTalk.C2)["c2"])
	var more: Dictionary = OutWork.read_file(TALK)["c3"]
	var now: Dictionary = {}
	for one: Array in _all_texts(CareTalk.join(before, more)):
		now[one[0]] = one[1]
	for one: Array in _all_texts(before):
		equal(now.get(one[0], "(gone)"), one[1], one[0])
	equal(now.size(), _all_texts(before).size() + _all_texts(more).size(), "and all of the new is there")
	equal((GuideCareC3.file()["steps"] as Dictionary).keys(), Array(GuideCareC3.STEPS), "words for every step, and no others")
	for part: String in ["waits", "notes"]:
		for step_id: String in GuideCareC3.file()[part]:
			check(GuideCareC3.owns(step_id), "%s has words for %s" % [part, step_id])


func test_what_nobody_says() -> void:
	check(_finds(DATES, "On 21 November.") and _finds(DATES, "December 5") and not _finds(DATES, "port 443, and lamp 1"), "a date is found, and only a date")
	for one: Array in _new_texts():
		var way: String = str(one[0])
		var text: String = str(one[1])
		check(way.begins_with("phone_micke/") or way.begins_with("pages/lamp_note/") or not _finds(RINGS, text), "%s: %s" % one)
		check(not _finds("\\b\\d{1,3}(\\.\\d{1,3}){3}\\b", text), "%s has an address written in it: %s" % one)
		check(not _finds(DATES, text), "%s has a date in it, and the day moves: %s" % one)
		check(not text.contains("!") or way.begins_with("phone_micke/"), "%s shouts: %s" % one)
		for word: String in NEVER:
			check(not _finds("\\b%s\\b" % word, text), "%s says '%s': %s" % [way, word, text])
		check(not text.contains("cleaner") or way == "phone_clinic/opening/0", "%s tells who it was: %s" % one)


func test_micke_writes_as_he_does() -> void:
	for one: Array in _all_texts(Care.words()["pages"]["lamp_note"]["lines"]) + _all_texts(OutWork.read_file(TALK)["c3"]["phone_micke"]):
		if not str(one[0]).ends_with("/you"):
			equal(str(one[1]), str(one[1]).to_lower(), str(one[0]))
	var note: String = "\n".join(PackedStringArray(Care.words()["pages"]["lamp_note"]["lines"] as Array))
	for line: String in ["that's the start lamp. green doesn't work on the last one, that was bengan. but red has always worked", "the other three do both", "can it do that thing where it goes red before i ring? do i still get to ring?"]:
		check(note.contains(line), line)
	equal(note.count("?"), 3, "three questions")


# ---------------------------------------------------------------------------
# The reality notes

func test_the_two_notes() -> void:
	for id: String in NOTES:
		var note: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/notes/%s.json" % id)) as Dictionary
		equal(note.keys(), ["id", "title", "in_game", "cisco", "linux", "left_out", "read_more"], id)
		equal(note["id"], id, "its own name")
		for key: String in ["title", "in_game", "left_out"]:
			check(str(note[key]) != "", "%s has %s" % [id, key])
		for part: String in ["cisco", "linux"]:
			check(str(note[part]["text"]) != "" and not (note[part]["commands"] as Array).is_empty(), "%s: %s" % [id, part])
			for command: Dictionary in note[part]["commands"]:
				check(str(command["cmd"]) != "" and str(command["does"]) != "", "%s: %s" % [id, str(command)])
		for link: Dictionary in note["read_more"]:
			check(str(link["url"]).begins_with("https://") and str(link["title"]) != "", str(link))
	for step_id: String in GuideCareC3.NOTES:
		check(GuideCareC3.owns(step_id) and NOTES.has(GuideCareC3.NOTES[step_id]), step_id)
	for id: String in NOTES:
		check(GuideCareC3.NOTES.values().has(id), id + " belongs to a step")


# ---------------------------------------------------------------------------
# The steps

func _state(stage: String, place: String, is_done: bool = false) -> Dictionary:
	if _papers_day == "":
		_papers_day = var_to_str(at(5).get_state())
	var out: Dictionary = str_to_var(_papers_day)
	var care: Dictionary = out["firm"]["care"]
	var today: int = GameDate.day_of(FRIDAY[0], FRIDAY[1], FRIDAY[2])
	out["place"]["at"] = place
	out["firm"]["day"] = today
	out["firm"]["orders"] = []
	(out["firm"]["price_list"] as Array).append("g240")
	care.merge({"stage": stage, "day": today, "due": [], "night": {}, "updates": [], "rings": false, "watches": [], "lamp": {"hangs": false, "called": false, "sees": false, "seen": {}, "rings_out": false}}, true)
	for before: String in Care.STAGES.slice(1, Care.STAGES.find(stage)):
		care["done"][before] = today - 9
	(care["done"] as Dictionary).erase(stage)
	if is_done:
		care["done"][stage] = today
	for paper: Dictionary in out["firm"]["errands"]["papers"]:
		paper["state"] = Errands.DONE
	return out


func _hung(state: Dictionary, found: String = "", to: String = "", label: String = "clinic") -> Dictionary:
	state["firm"]["care"]["lamp"]["hangs"] = true
	if found != "":
		state["firm"]["care"]["watches"].append({"id": 1, "from": "server", "to": to if to != "" else GuideCare.clinic_ip(state), "ask": "ping", "port": 0, "label": label, "since": 0, "state": found, "plain": ""})
	return state


func _in_the_morning(state: Dictionary, rings: bool = true) -> Dictionary:
	var day: int = GameDate.day_of(MORNING[0], MORNING[1], MORNING[2])
	state["firm"]["day"] = day
	state["firm"]["care"].merge({"day": day, "rings": rings}, true)
	if (state["firm"]["care"]["done"] as Dictionary).has(Care.WATCHED):
		state["firm"]["care"]["done"][Care.WATCHED] = day
	return state


func _with_new_server(state: Dictionary, ip: String) -> Dictionary:
	state["devices"]["server2"] = {"site": "garage", "present": true, "ports": {"eth0": {"ip": ip, "link": ip != ""}, "eth1": {"ip": "", "link": false}}}
	return state


## A cable from the switch in one of its two ports, as the host's state has it.
func _with_cable(state: Dictionary, port_name: String) -> Dictionary:
	state["devices"]["server2"]["ports"][port_name].merge({"link": true, "peer": "switch/7"}, true)
	return state


func _ordered(state: Dictionary, how: String) -> Dictionary:
	state["firm"]["orders"] = [{"item": "g240", "state": how}]
	return state


## The cable from the fibre box in our office ends here: nowhere, or in this port of the router.
func _cut_off(state: Dictionary, ends_in: String) -> Dictionary:
	state["firm"]["care"]["watches"][0]["code"] = "OFFICE_OUT"
	state["devices"]["o_fibre"]["ports"]["lan"]["peer"] = ends_in
	state["devices"][OutWork.OFFICE_ROUTER]["present"] = true
	state["devices"][OutWork.OFFICE_ROUTER]["ports"]["wan"].merge({"peer": "", "link": false}, true)
	if state["devices"][OutWork.OFFICE_PC]["ports"]["eth0"]["peer"] == "":
		state["devices"][OutWork.OFFICE_PC]["ports"]["eth0"]["peer"] = OutWork.OFFICE_ROUTER + "/lan2"
	state["firm"]["office"]["online"] = false
	return state


func _tried(state: Dictionary) -> Dictionary:
	state["firm"]["seen"][GuideCareC3.TRIED] = true
	return state


## The watch is on the lamp that has lost its green, and nothing is on the others.
func _on_the_last(state: Dictionary) -> Dictionary:
	state["firm"]["care"]["watches"][0]["id"] = Watch.MOST
	return state


## [the step, the sets of words that hold, the state].
func _cases() -> Array:
	return [
		["lamp_ask", [], _state(Care.LAMP, "garage")],
		["lamp_hang", [], _state(Care.LAMP, "office")],
		["lamp_watch", [], _hung(_state(Care.LAMP, "office"))],
		["lamp_watch", ["garage"], _hung(_state(Care.LAMP, "garage"))],
		["lamp_watch", ["private"], _hung(_state(Care.LAMP, "office"), Watch.NO, "192.168.1.20")],
		["lamp_watch", ["private", "garage"], _hung(_state(Care.LAMP, "garage"), Watch.NO, "10.0.0.9")],
		["lamp_watch", ["red"], _hung(_state(Care.LAMP, "office"), Watch.NO, "198.51.100.77")],
		["lamp_watch", ["dark"], _hung(_state(Care.LAMP, "office"), Watch.DARK)],
		["lamp_try", [], _hung(_state(Care.LAMP, "office", true), Watch.OK)],
		["lamp_try", ["dark"], _cut_off(_hung(_state(Care.LAMP, "office", true), Watch.DARK), "")],
		["lamp_try", ["port"], _cut_off(_hung(_state(Care.LAMP, "office", true), Watch.DARK), "o_router/lan1")],
		["lamp_try", ["tried"], _tried(_hung(_state(Care.LAMP, "office", true), Watch.OK))],
		["lamp_try", ["last"], _on_the_last(_hung(_state(Care.LAMP, "office", true), Watch.OK))],
		["lamp_try", ["last_dark", "dark"], _on_the_last(_cut_off(_hung(_state(Care.LAMP, "office", true), Watch.DARK), ""))],
		["lamp_try", ["last_port", "port"], _on_the_last(_cut_off(_hung(_state(Care.LAMP, "office", true), Watch.DARK), "o_router/lan1"))],
		["lamp_try", ["last_tried", "tried"], _on_the_last(_tried(_hung(_state(Care.LAMP, "office", true), Watch.OK)))],
		["lamp_server", [], _hung(_state(Care.LAMP, "garage", true), Watch.OK)],
		["lamp_server", ["arrived"], _ordered(_hung(_state(Care.LAMP, "garage", true), Watch.OK), "arrived")],
		["lamp_server", ["ports"], _with_new_server(_hung(_state(Care.LAMP, "garage", true), Watch.OK), "")],
		["lamp_server", ["page"], _with_cable(_with_new_server(_hung(_state(Care.LAMP, "garage", true), Watch.OK), ""), "eth0")],
		["lamp_server", ["page"], _with_cable(_with_new_server(_hung(_state(Care.LAMP, "garage", true), Watch.OK), ""), "eth1")],
		["lamp_server", ["asks"], _with_new_server(_hung(_state(Care.LAMP, "garage", true), Watch.OK), "192.168.1.9")],
		["lamp_red", [], _hung(_state(Care.WATCHED, "garage"), Watch.NO)],
		["lamp_red", ["bare"], _hung(_state(Care.WATCHED, "garage"), Watch.NO, "", "")],
		["lamp_call", [], _hung(_state(Care.WATCHED, "office"), Watch.NO)],
		["lamp_call", ["birgitta"], _in_the_morning(_hung(_state(Care.WATCHED, "garage")))],
		["lamp_call", ["desk", "birgitta"], _in_the_morning(_hung(_state(Care.WATCHED, "office")))],
	]


func test_every_step_is_met_and_has_words_and_a_place() -> void:
	var met: Dictionary = {}
	for one: Array in _cases():
		var step_id: String = one[0]
		var state: Dictionary = one[2]
		var about: String = "%s %s" % [step_id, str(one[1])]
		met[step_id] = true
		equal(GuideCare.step(state), step_id, "the step for " + about)
		equal(Array(GuideCare.variants(state, step_id)), one[1], "what holds at " + about)
		var words: Dictionary = GuideCare.texts(state, step_id)
		for key: String in ["say", "ask", "task", "where"]:
			check(str(words[key]) != "", "%s has %s" % [about, key])
		check(not (words["hints"] as Array).is_empty() and not (words["hints"] as Array).has(""), about + " has something to answer")
		for text: String in [words["say"], words["ask"], words["task"], words["where"], words["note"]] + (words["hints"] as Array):
			for wrong: String in ["{", "}", "  ", " .", " ,", "null"]:
				check(not text.contains(wrong), "%s has '%s' in it: %s" % [about, wrong, text])
		var goal: Dictionary = GuideCare.targets(state, step_id)
		check(str(goal["kind"]) != "none", about + " points somewhere")
		check(str(goal["kind"]) != "map" or str(goal["place"]) != str(state["place"]["at"]), about + " sends nobody where they are")
	for step_id: String in GuideCareC3.STEPS:
		check(met.has(step_id), step_id + " is never met")


## The address comes from the state, and stands where it has to be typed in before it is typed. So does the number that is to be called.
func test_the_numbers_are_there_in_time() -> void:
	for one: Array in _cases():
		var words: Dictionary = GuideCare.texts(one[2], one[0])
		if one[0] == "lamp_watch":
			var ip: String = GuideCare.clinic_ip(one[2])
			check(ip != "" and str(words["note"]).contains(ip), "on the note: " + str(one[1]))
			if not one[1].has("dark"):
				check(str(words["say"]).contains(ip), "he says it: " + str(one[1]))
			check(("%s %s %s" % [words["ask"], words["where"], words["hints"]]).contains("PC-1"), "and there is another way to the page: " + str(one[1]))
		elif one[0] == "lamp_call":
			equal([str(words["note"]), str(words["where"]).contains(CareTalk.clinic_phone())], ["", one[1].is_empty()], "the number is said, and nothing has to be typed in, so there is no note")
	var moved: Dictionary = _hung(_state(Care.LAMP, "office"))
	moved["firm"]["lines"]["clinic"]["ip"] = "203.0.113.99"
	check(str(GuideCare.texts(moved, "lamp_watch")["say"]).contains("203.0.113.99"), "another address, another word")


## It comes in a blanket, as the first one did, and its ports are on the back.
func test_the_new_server_is_no_box() -> void:
	for one: Array in _cases():
		if one[0] != "lamp_server":
			continue
		var words: Dictionary = GuideCare.texts(one[2], one[0])
		for text: String in [words["say"], words["ask"], words["task"], words["where"]] + (words["hints"] as Array):
			check(not _finds("\\b(box|unpack)\\b", text), "%s: %s" % [str(one[1]), text])
		if one[1] == ["arrived"]:
			check(str(words["where"]).begins_with("Click the Bergfors G240 by the garage door"), str(words["where"]))
		elif one[1] == ["ports"]:
			for text: String in [words["where"], "\n".join(PackedStringArray(words["hints"] as Array))]:
				check(text.contains("Press C to crouch") and text.contains("again to stand up") and text.contains("port 1") and text.contains("start it if it's off"), text)


## Once a cable is in either port, nobody asks for one. What is left is the address, and both are done on the server itself.
func test_the_new_server_with_a_cable_needs_an_address() -> void:
	var state: Dictionary = _with_new_server(_hung(_state(Care.LAMP, "garage", true), Watch.OK), "")
	equal(GuideCareC3.variants(state, "lamp_server"), ["ports"], "no cable yet")
	var there: Dictionary = {"kind": "device", "device": "server2"}
	equal(GuideCareC3.targets(state, "lamp_server"), there, "the server is pointed at")
	for ports: Array in [["eth0"], ["eth1"], ["eth0", "eth1"]]:
		var plugged: Dictionary = state.duplicate(true)
		for port_name: String in ports:
			_with_cable(plugged, port_name)
		equal(GuideCareC3.variants(plugged, "lamp_server"), ["page"], "a cable in %s" % str(ports))
		equal(GuideCareC3.targets(plugged, "lamp_server"), there, "the server is still pointed at")
		var words: Dictionary = GuideCare.texts(plugged, "lamp_server")
		for text: String in [words["say"], words["ask"], words["task"], words["where"]] + (words["hints"] as Array):
			check(not text.contains("needs a network cable") and not text.contains("Press C"), text)
		for text: String in [words["ask"], words["where"]]:
			check(text.contains("start it if it's off") and text.contains("free address"), text)
		plugged["devices"]["server2"]["ports"][ports[0]]["ip"] = "192.168.1.9"
		equal(GuideCareC3.variants(plugged, "lamp_server"), ["asks"], "a cable in %s and an address" % str(ports))


## The page is on one of the two ports. A cable in the other one does not reach it, so there is nothing to ask from yet.
func test_an_address_on_the_port_without_the_cable_is_not_enough() -> void:
	var state: Dictionary = _with_cable(_with_new_server(_hung(_state(Care.LAMP, "garage", true), Watch.OK), ""), "eth1")
	state["devices"]["server2"]["ports"]["eth0"]["ip"] = "192.168.1.9"
	equal(GuideCareC3.variants(state, "lamp_server"), ["page"], "a cable in port 2, and the address on port 1")
	var moved: Dictionary = state.duplicate(true)
	moved["devices"]["server2"]["ports"]["eth0"]["ip"] = ""
	moved["devices"]["server2"]["ports"]["eth1"]["ip"] = "192.168.1.9"
	equal(GuideCareC3.variants(moved, "lamp_server"), ["asks"], "the page is moved to port 2")
	equal(GuideCareC3.variants(_with_cable(state, "eth0"), "lamp_server"), ["asks"], "or port 1 gets a cable")


## Every line about the dark lamp gives the same reason: the office cannot reach the garage.
func test_why_the_lamp_goes_dark() -> void:
	var words: Dictionary = GuideCareC3.file()["steps"]["lamp_try"]
	for key: String in ["ask", "dark_say", "dark_ask", "dark_where", "last_dark_say", "last_dark_ask", "last_dark_where"]:
		check(str(words[key]).contains("our office can't reach the server in the garage") or str(words[key]).contains("Our office can't reach the server in the garage"), "%s: %s" % [key, words[key]])


func test_zeb_has_his_evenings_to_himself() -> void:
	for one: Array in _cases():
		for key: String in ["boy", "form"]:
			for how: String in [ZebAway.WAITS, ZebAway.RINGS, ZebAway.OPEN, ZebAway.DONE]:
				var state: Dictionary = (one[2] as Dictionary).duplicate(true)
				state["firm"]["zeb"] = {"away": {key: {"state": how}}}
				equal(GuideCareC3.step(state), "" if how in [ZebAway.RINGS, ZebAway.OPEN] else one[0], "%s while %s is %s" % [one[0], key, how])


## Whoever does nothing about the last two is not held up, and they are not said for ever.
func test_what_can_be_left() -> void:
	for step_id: String in ["lamp_try", "lamp_server"]:
		check(GuideCare.is_idle(step_id) and Guide.is_idle(step_id), step_id)
	var state: Dictionary = _hung(_state(Care.LAMP, "garage", true), Watch.OK)
	state["firm"]["day"] = int(state["firm"]["day"]) + 2
	equal(GuideCareC3.step(state), "", "two days later he has said it")
	equal(GuideCareC3.step(_ordered(_hung(_state(Care.LAMP, "garage", true), Watch.OK), "ordered")), "", "nor when it is on its way")
	for place: String in ["clinic", "mill", "school"]:
		equal(GuideCareC3.step(_state(Care.LAMP, place)), "", "nothing of it at " + place)
	for step_id: String in GuideCareC3.STEPS:
		equal(GuideCare.waits(step_id) != "", not GuideCareC3.is_idle(step_id), step_id + " waits for somebody who is somewhere else")


func test_the_notes_of_the_steps() -> void:
	for one: Array in _cases():
		equal(GuideCare.note_of(one[2], one[0]), str({"lamp_watch": "watching", "lamp_try": "watching", "lamp_red": "watching", "lamp_server": "own_network"}.get(one[0], "")), one[0])
	var state: Dictionary = _state(Care.LAMP, "garage")
	(state["firm"]["care"] as Dictionary).erase("lamp")
	(state["firm"]["care"] as Dictionary).erase("watches")
	for step_id: String in GuideCareC3.STEPS:
		equal([GuideCare.note_of(state, step_id), GuideCareC3.step(state)], ["", ""], step_id + " without a lamp")


# ---------------------------------------------------------------------------
# What was left from the night

func test_the_night_can_still_be_paid_for() -> void:
	var bill: Array = [{"kind": "night", "amount": 7425, "day": 1}]
	for one: Array in [[Care.LAMP, true, ""], [Care.WATCHED, true, ""]]:
		var state: Dictionary = _hung(_state(one[0], "garage", one[1]), Watch.OK)
		state["firm"]["care"]["due"] = bill
		equal(GuideCare.step(state), "monday_bill", "the invoice in " + str(one[0]))
		check(str(GuideCare.texts(state, "monday_bill")["ask"]).contains("7"), "with what it comes to")
	# The lamp is what the evening is about. The invoice comes when it hangs.
	var before: Dictionary = _state(Care.LAMP, "garage")
	before["firm"]["care"]["due"] = bill
	equal(GuideCare.step(before), "lamp_ask", "first the lamp")


func test_a_copy_that_has_stopped_is_still_told() -> void:
	for stage: String in Care.C3:
		var state: Dictionary = _hung(_state(stage, "clinic", true), Watch.OK)
		state["firm"]["care"]["copy_ways"]["copy_treat"].merge({"ok": false, "code": "BLOCKED_BY_THE_COMPUTER", "missed": "It stopped."}, true)
		equal(GuideCare.step(state), "fix_copy", "at the clinic in " + stage)
		state["place"]["at"] = "garage"
		equal(GuideCare.step(state), "fix_copy", "and from the garage")


func test_the_night_is_not_brought_up_again() -> void:
	for stage: String in Care.C3:
		var state: Dictionary = _state(stage, "garage")
		check(GuideCare._is_done(state, Care.MONDAY), "the Monday is behind them, in " + stage)
		check(not CareLines.remarks(state).has("light_out"), "nothing about the light, weeks later, in " + stage)
		check(not CareLines.is_after_the_night(state), "and the clinic is as always")
		state["place"]["at"] = "clinic"
		for who: String in ["eva", "birgitta"]:
			equal(CareLines.opening(state, who, "off"), {}, "%s says what she always says, in %s" % [who, stage])


# ---------------------------------------------------------------------------
# The calls

func _last_evening(date: Array, place: String) -> NetworkSim:
	var sim: NetworkSim = at(5)._sim
	sim.place = place
	sim.firm.care.stage = Care.WATCHED
	sim.firm.care.day = GameDate.day_of(date[0], date[1], date[2])
	sim.firm.day = sim.firm.care.day
	sim.firm.care.lamp = Care.blank_lamp()
	return sim


func test_the_call_to_the_clinic() -> void:
	for order: Array in [["plug"], ["right", "plug"], ["cupboard", "plug"], ["right", "cupboard", "plug"], ["cupboard", "right", "plug"]]:
		var sim: NetworkSim = _last_evening(FRIDAY, OutWork.OFFICE)
		check(CareTalk.can_call_clinic(sim) and not CareTalk.answers_phone(sim), "it is the player who calls")
		equal(CareTalk.call_clinic(sim, ""), {}, "only to call")
		for line: String in order:
			check(CareTalk.clinic_lines(sim).has(line), "%s can be said" % line)
			var answer: Dictionary = CareTalk.call_clinic(sim, line)
			check(not (answer["text"] as Array).is_empty(), line)
			equal(answer.get("ends", false), line == "plug", "%s ends it" % line)
			if line == "plug":
				equal([answer["text"], answer["before"], answer["after"]], [["How can you know that?", "Wait. I will put it back. Excuse me."], "vacuum_down_phone", "plug_in_phone"], "it runs down, she asks, and it is put back")
		check(bool(sim.firm.care.lamp["called"]) and not CareTalk.can_call_clinic(sim), "it is over")
	equal(CareLines.clinic_call()["opening"], ["Kvarnbackens Tandvård. It's only the cleaner."], "how she answers")
	check(not CareTalk.can_call_clinic(_last_evening(FRIDAY, NetworkSim.GARAGE)), "the lamp is looked at first")


func test_the_choices_are_the_commands() -> void:
	var state: Dictionary = _hung(_state(Care.WATCHED, "office"), Watch.NO)
	check(not CareLines.can_call_clinic(state), "not before it can be done")
	state["firm"]["care"]["lamp"]["rings_out"] = true
	check(CareLines.can_call_clinic(state), "now")
	var said: Array = CareLines.clinic_choices(state).map(func(one: Dictionary) -> String: return str(one["text"]))
	equal(said, ["Have you just pulled out a plug?", "Is everything all right there?", "Is the light on in the cupboard?"], "three things to say")
	equal(CareLines.clinic_choices(state)[0]["command"], {"type": "call_clinic", "line": "plug"}, "and what is sent")
	state["firm"]["care"]["said"].append("clinic_phone/right")
	equal(CareLines.clinic_choices(state).size(), 2, "each of them once")
	check(CareLines.clinic_card(state).contains("still red"), "the box had forgotten")
	state["firm"]["care"]["watches"][0]["state"] = Watch.OK
	check(CareLines.clinic_card(state).contains("green again"), "or it had not")
	state["firm"]["care"]["watches"][0]["id"] = 4
	equal(CareLines.clinic_card(state), "The red lamp in the window has gone out. Nobody at the clinic had called.", "the last lamp has no green")
	state["firm"]["care"]["watches"][0]["state"] = Watch.NO
	check(CareLines.clinic_card(state).contains("still red"), "but it can stay red")
	state["firm"]["care"]["watches"][0]["state"] = Watch.OK
	state["firm"]["care"]["watches"].append((state["firm"]["care"]["watches"][0] as Dictionary).merged({"id": 1}, true))
	check(CareLines.clinic_card(state).contains("green again"), "with another lamp on the clinic there is a green one")


func test_birgitta_calls_in_the_morning() -> void:
	for order: Array in [["plug"], ["since", "plug"]]:
		var sim: NetworkSim = _last_evening(MORNING, NetworkSim.GARAGE)
		check(CareTalk.is_morning_call(sim) and CareTalk.answers_phone(sim) and not CareTalk.can_call_clinic(sim), "it is she who calls")
		equal(CareTalk.phone_lines(sim), ["since", "plug"], "what can be said")
		for line: String in order:
			equal(CareTalk.on_the_phone(sim, line).get("ends", false), line == "plug", line)
		check(bool(sim.firm.care.lamp["called"]) and not CareTalk.answers_phone(sim), "it is over")
	var state: Dictionary = _in_the_morning(_state(Care.WATCHED, "garage"))
	equal([CareLines.caller(state)["who"], CareLines.phone_opening(state)[-1]], ["Birgitta Åslund", "Nothing works. Again."], "who it is")
	equal(CareLines.phone_choices(state).size(), 2, "and what to say to her")
	var last: Array = CareTalk.on_the_phone(_last_evening(MORNING, NetworkSim.GARAGE), "plug")["text"]
	check(str(last[-1]).ends_with("Goodbye."), "she says goodbye before she hangs up: " + str(last))
	equal(CareLines.caller()["who"], "Eva Norling", "Eva's call is as it was")


func test_what_jocke_says_afterwards() -> void:
	var state: Dictionary = _in_the_morning(_state(Care.WATCHED, "office", true), false)
	equal(CareLines._lamp_remark(state), "lamp_last", "in front of the lamp")
	equal(CareLines.remark(state, "lamp_last"), "Shall we put the clinic on the last lamp?", "one line")
	state["place"]["at"] = "garage"
	equal(CareLines._lamp_remark(state), "lamp_last_away", "over the telephone")
	state["firm"]["care"]["watches"].append({"id": 4, "to": "198.51.100.53", "state": Watch.OK})
	equal(CareLines._lamp_remark(state), "lamp_last_full", "when the last one is taken")
	state["firm"]["seen"]["remark_lamp_last"] = true
	equal(CareLines._lamp_remark(state), "", "once, however it was said")
	state["firm"]["seen"].erase("remark_lamp_last")
	state["firm"]["care"]["lamp"]["sees"] = true
	equal(CareLines._lamp_remark(state), "", "and not when it has been done")
	state = _hung(_state(Care.WATCHED, "office", true), Watch.OK)
	equal(CareLines._lamp_remark(state), "", "nobody has called yet")
	state["firm"]["care"]["lamp"]["called"] = true
	equal(CareLines._lamp_remark(state), "lamp_back", "the lamp is green again")
	state["firm"]["care"]["watches"][0]["id"] = Watch.MOST
	equal(CareLines._lamp_remark(state), "lamp_back_last", "the last one has no green")
	state["firm"]["care"]["watches"][0]["id"] = 1
	for id: String in ["lamp_back", "lamp_back_last"]:
		check(CareLines.remark(state, id).contains("nobody had to drive"), id)
	state["firm"]["care"]["watches"][0]["state"] = Watch.NO
	equal(CareLines._lamp_remark(state), "lamp_forgot", "the box had forgotten")
	check(CareLines.remark(state, "lamp_forgot").contains("Monday"), "and it is seen then")


func test_what_jocke_says_when_nobody_was_asking() -> void:
	for place: String in ["garage", "office"]:
		var state: Dictionary = _in_the_morning(_hung(_state(Care.WATCHED, place, true), Watch.DARK), false)
		equal(CareLines._lamp_remark(state), "lamp_last_dark", "the clinic is on a lamp already, in the " + place)
		check(CareLines.remark(state, "lamp_last_dark").contains("nobody was asking"), "in words")
		state["firm"]["seen"]["remark_lamp_last_dark"] = true
		equal(CareLines._lamp_remark(state), "", "once")
		state["firm"]["seen"].erase("remark_lamp_last_dark")
		for how: String in [Watch.OK, Watch.NO]:
			state["firm"]["care"]["watches"][0]["state"] = how
			equal(CareLines._lamp_remark(state), "", "somebody is asking, and the clinic has its lamp: " + how)


func test_what_jocke_says_when_the_box_has_forgotten() -> void:
	var state: Dictionary = _in_the_morning(_state(Care.WATCHED, "garage", true), false)
	var today: int = int(state["firm"]["day"])
	state["devices"]["k_air"].merge({"present": true, "unsaved": false, "started": {"day": today, "minutes": 420}}, true)
	_clinic_gets_out(state, true)
	equal(CareLines._lamp_remark(state), "lamp_last_away", "it had been saved")
	_clinic_gets_out(state, false)
	equal(CareLines._lamp_remark(state), "lamp_box_forgot", "it had not")
	check(CareLines.remark(state, "lamp_box_forgot").contains("Drive there today"), "and what to do about it")
	_hung(state, Watch.DARK)
	equal(CareLines._lamp_remark(state), "lamp_box_forgot", "that goes before the lamp")
	state["firm"]["care"]["watches"] = []
	state["devices"]["k_air"]["started"]["day"] = today - 30
	equal(CareLines._lamp_remark(state), "lamp_last_away", "something else is wrong, and no box has started again")
	state["devices"]["k_air"]["started"]["day"] = today
	(state["firm"]["care"]["done"] as Dictionary).erase(Care.WATCHED)
	equal(CareLines._lamp_remark(state), "", "not before her call is over")


func _clinic_gets_out(state: Dictionary, is_ok: bool) -> void:
	for need: Dictionary in state["firm"]["clinic"]["needs"]:
		if str(need["id"]) in ["rec_out", "card_out"]:
			need["ok"] = is_ok


func test_the_lamp_goes_dark_when_it_is_tried() -> void:
	var words: Dictionary = GuideCare.texts(_hung(_state(Care.LAMP, "office", true), Watch.OK), "lamp_try")
	for text: String in [words["ask"], words["where"], words["hints"][0]]:
		check(text.contains("dark"), text)
		check(text.contains("fibre box on the wall"), "at the end that is easy to take hold of: " + text)
	for text: String in [words["ask"], words["hints"][0]]:
		check(text.contains("our office can't reach the server"), "and why it goes dark: " + text)
	equal(GuideCare.waits("lamp_call"), "Somebody is calling the garage.", "it is Birgitta who calls, and no lamp")


## Whoever has pulled our own cable to try the lamp does not hear that the new computer is to get online.
func test_a_cable_pulled_to_try_the_lamp_is_no_fault() -> void:
	for ends_in: String in ["", "o_router/lan1"]:
		var state: Dictionary = _cut_off(_hung(_state(Care.LAMP, "office", true), Watch.DARK), ends_in)
		for own: String in ["office_online", "office_online_fixed"]:
			check(GuideCare.goes_before(state, own), "%s, with the cable in '%s'" % [own, ends_in])
		equal(GuideCare.targets(state, "lamp_try")["kind"], "cable", "and the cable is shown")
	var other: Dictionary = _cut_off(_hung(_state(Care.LAMP, "office", true), Watch.DARK), OutWork.OFFICE_ROUTER + "/wan")
	check(not GuideCare.goes_before(other, "office_online"), "something else is wrong, and that is told")
	check(not GuideCare.goes_before(_cut_off(_hung(_state(Care.LAMP, "office"), Watch.DARK), ""), "office_online"), "nor before the lamp has shown anything")
	check(str(GuideCare.texts(_tried(_hung(_state(Care.LAMP, "office", true), Watch.OK)), "lamp_try")["say"]).contains("green"), "and it is noticed when it is back")


## Nobody is promised a green that the fourth lamp does not have.
func test_the_last_lamp_never_turns_green() -> void:
	for one: Array in _cases():
		if one[0] == "lamp_try" and str(one[1]).contains("last"):
			var words: Dictionary = GuideCare.texts(one[2], "lamp_try")
			for text: String in [words["say"], words["ask"], words["where"]] + (words["hints"] as Array):
				check(not text.contains("green again") and not text.contains("goes dark") and not text.contains("Green means"), "%s: %s" % [one[1], text])
			check(not str(words["say"]).contains("Still dark"), "dark is how it is when it works: %s" % str(words["say"]))
			if (one[1] as Array).has("last_port"):
				check(str(words["say"]).begins_with("The lamp still isn't watching.") and str(words["say"]).contains("INTERNET"), str(words["say"]))
	var both: Dictionary = _tried(_hung(_state(Care.LAMP, "office", true), Watch.OK))
	(both["firm"]["care"]["watches"] as Array).append((both["firm"]["care"]["watches"][0] as Dictionary).merged({"id": Watch.MOST}, true))
	check(str(GuideCare.texts(both, "lamp_try")["say"]).contains("green"), "with the first one watching too there is a green to see")


func test_jocke_is_by_the_lamp_when_he_calls_about_it() -> void:
	var state: Dictionary = _hung(_state(Care.WATCHED, "garage"), Watch.NO)
	equal([SiteTalk.where_is_jocke(state), SiteTalk.is_jocke_beside(state)], [OutWork.OFFICE, false], "not in his chair")
	state["place"]["at"] = OutWork.OFFICE
	check(SiteTalk.present(state).has("jocke"), "he is there")
	equal(SiteTalk.topic(state, "jocke"), "", "and speaks of the lamp, not of the desk")
	state["firm"]["care"]["done"][Care.WATCHED] = int(state["firm"]["day"])
	check(SiteTalk.present(state).has("jocke"), "and does not vanish when the call is over")
	state["place"]["at"] = "garage"
	equal(SiteTalk.where_is_jocke(state), "garage", "at home he is in his chair again")
	equal(SiteTalk.where_is_jocke(_in_the_morning(_hung(_state(Care.WATCHED, "garage")))), "garage", "nor has he gone anywhere when it is Birgitta who calls")


func test_micke_can_be_told_about_his_lamp() -> void:
	var sim: NetworkSim = at(5)._sim
	sim.place = NetworkSim.GARAGE
	check(not CareTalk.lines(sim, "micke").any(func(line: String) -> bool: return line.begins_with("lamp/")), "not before there is one")
	sim.firm.care.stage = Care.LAMP
	sim.firm.care.lamp = Care.blank_lamp()
	equal([CareTalk.lines(sim, "micke").has("lamp/hangs"), CareTalk.lines(sim, "micke").has("lamp/ring")], [false, true], "it lies on the counter")
	sim.firm.care.lamp["hangs"] = true
	for line: String in ["lamp/hangs", "lamp/ring"]:
		check(bool(CareTalk.check(sim, "micke", line)["ok"]), line)
		check(not (CareTalk.say(sim, "micke", line)["text"] as Array).is_empty(), line)
		check(not CareTalk.lines(sim, "micke").has(line), line + " is said once")


func test_micke_asks_about_the_lamp_until_he_knows() -> void:
	var state: Dictionary = _hung(_state(Care.LAMP, "garage"))
	state["firm"]["care"]["lines"]["micke"] = ["lamp/hangs", "lamp/ring", "up"]
	check(CareLines.call_opening(state, "micke")[0].contains("did you find it?"), "he asks")
	state["firm"]["care"]["said"].append("micke/lamp/hangs")
	state["firm"]["care"]["lines"]["micke"] = ["lamp/ring", "up"]
	check(not CareLines.call_opening(state, "micke")[0].contains("did you find it?"), "he has been told")
