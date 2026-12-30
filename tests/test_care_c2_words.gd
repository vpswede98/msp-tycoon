extends "res://tests/case_care.gd"
## What is said from the evening after the three papers to the Monday after the night: data/care_talk_c2.json and data/care_steps_c2.json. They only
## add to what was there, every step has its words and a place to point at, and nobody says what the player is to find out.
##
## The states here are made by hand from the last evening before it, so this asks what the guide says of a state, and not whether playing leads there.

const TALK := "res://data/care_talk_c2.json"
const RINGS := "\\b(ring|rings|ringing|rang|rung)\\b"
## Where "ring" may be said: by Rolf and by Micke, who have it from their own language.
const RINGERS: PackedStringArray = ["rolf", "phone_micke", "micke"]
## What is never said about Eva's records, who does not come in it, and what the player's working day is not called.
const NEVER: PackedStringArray = ["gdpr", "imy", "datainspektionen", "72", "fined", "fines", "licence", "illegal", "the law", "Kent-Ove", "Malin", "Dragan", "Marita",
		"own job", "day job", "day off", "before work", "off work"]
## The steps that say nothing to be asked again, because the card is all there is to them.
const NO_ASK: PackedStringArray = ["night_phone", "night_go", "guest_home", "night_churchyard"]

static var _papers_day: String = ""


## Every text, as [the way there, the text].
func _all_texts(value: Variant, path: String = "") -> Array:
	if value is Dictionary:
		var out: Array = []
		for key: String in value as Dictionary:
			out.append_array(_all_texts(value[key], key if path == "" else path + "/" + key))
		return out
	if value is Array:
		var out: Array = []
		for at_text: int in (value as Array).size():
			out.append_array(_all_texts(value[at_text], "%s/%d" % [path, at_text]))
		return out
	return [[path, value]] if value is String else []


func _finds(pattern: String, text: String) -> bool:
	var words := RegEx.new()
	words.compile("(?i)" + pattern)
	return words.search(text) != null


func _new_texts() -> Array:
	return _all_texts(OutWork.read_file(TALK)["c2"]) + _all_texts(GuideCareC2.file())


# ---------------------------------------------------------------------------
# The files

func _only_adds(first: Dictionary, more: Dictionary, path: String) -> void:
	for key: String in more:
		if first.has(key):
			check(first[key] is Dictionary and more[key] is Dictionary, "%s/%s is said twice" % [path, key])
			if first[key] is Dictionary and more[key] is Dictionary:
				_only_adds(first[key], more[key], path + "/" + key)


func test_the_new_words_only_add() -> void:
	var before: Dictionary = OutWork.read_file(Care.TALK)["c1"]
	var more: Dictionary = OutWork.read_file(TALK)["c2"]
	_only_adds(before, more, "care_talk")
	for part: String in GuideCareC2.file():
		# A part that the first evenings do not have at all, such as the yellow box, takes nothing from them.
		_only_adds(GuideCare.file().get(part, {}), GuideCareC2.file()[part], "care_steps/" + part)
	var now: Dictionary = {}
	for one: Array in _all_texts(CareTalk.join(before, more)):
		now[one[0]] = one[1]
	for one: Array in _all_texts(before):
		equal(now.get(one[0], "(gone)"), one[1], one[0])
	equal(now.size(), _all_texts(before).size() + _all_texts(more).size(), "and all of the new is there")
	check(Care.words()["marja"] is Dictionary and Care.words()["birgitta"]["xray"] == before["birgitta"]["xray"], "Care.words() has both")


func test_only_rolf_and_micke_ring() -> void:
	check(_finds(RINGS, "The phone is ringing.") and not _finds(RINGS, "Bring it during the spring."), "the word is found, and only the word")
	for one: Array in _new_texts() + _all_texts(OutWork.read_file(CareWork.WORDS)):
		var way: PackedStringArray = str(one[0]).split("/")
		var is_from_micke: bool = way[0] == "mails" and str((Care.words()["mails"].get(way[1], {}) as Dictionary).get("from", "")).begins_with("Micke")
		check(RINGERS.has(way[0]) or is_from_micke or not _finds(RINGS, str(one[1])), "%s: %s" % one)


func test_what_nobody_says() -> void:
	var internal: PackedStringArray = (load("res://tests/test_player_text.gd") as GDScript).get_script_constant_map()["INTERNAL_WORDS"]
	for one: Array in _new_texts() + _all_texts(OutWork.read_file("res://data/notes/locked_files.json")):
		for word: String in internal:
			check(str(one[1]).begins_with("https://") or not _finds("\\b%s\\b" % word, str(one[1])), "%s says '%s': %s" % [one[0], word, one[1]])
	for one: Array in _new_texts():
		for word: String in NEVER:
			check(not _finds("\\b%s\\b" % word, str(one[1])), "%s says '%s': %s" % [one[0], word, one[1]])
		check(not str(one[1]).contains("!"), "%s shouts: %s" % one)


func test_no_step_is_called_what_another_is() -> void:
	var others: Array = Array(Guide.STEPS + GuideSites.STEPS + MillGuide.STEPS + GuideErrands.STEPS + GuideZeb.STEPS + GuideCare.STEPS)
	for step_id: String in GuideCareC2.STEPS:
		check(not others.has(step_id), step_id + " belongs to somebody else")
		equal(GuideCareC2.STEPS.count(step_id), 1, step_id + " is there once")
	for step_id: String in ["night_wall", "night_look", "night_home"]:
		check(not (GuideCareC2.file()["steps"] as Dictionary).has(step_id), step_id + " is the power cut's")
	equal((GuideCareC2.file()["steps"] as Dictionary).keys(), Array(GuideCareC2.STEPS), "a step for all the words, and words for all the steps")
	for part: String in ["waits", "notes"]:
		for step_id: String in GuideCareC2.file()[part]:
			check(GuideCareC2.owns(step_id.trim_suffix("_been")), "%s has words for %s" % [part, step_id])
	for key: String in GuideCareC2.SEEN + PackedStringArray([GuideCareC2.list_key(9999)]):
		check(Firm.is_seen_key(key), key + " can be kept")


# ---------------------------------------------------------------------------
# The steps

## The day of the three papers with all of them done, seen from another evening and another place.
func _state(stage: String, place: String) -> Dictionary:
	if _papers_day == "":
		_papers_day = var_to_str(at(5).get_state())
	var out: Dictionary = str_to_var(_papers_day)
	var care: Dictionary = out["firm"]["care"]
	out["place"]["at"] = place
	out["firm"]["clinic"]["open_tonight"] = true
	care["stage"] = stage
	care["due"] = []
	care["night"] = {}
	care["updates"] = []
	for before: String in Care.STAGES.slice(1, Care.STAGES.find(stage)):
		care["done"][before] = int(out["firm"]["day"]) - 1
	(care["done"] as Dictionary).erase(stage)
	for paper: Dictionary in out["firm"]["errands"]["papers"]:
		paper["state"] = Errands.DONE
	return out


func _sees(state: Dictionary, keys: Array) -> void:
	for key: String in keys:
		state["firm"]["seen"][key] = true


func _needs(state: Dictionary, off: Array) -> void:
	for need: Dictionary in state["firm"]["clinic"]["needs"]:
		need["ok"] = not off.has(str(need["id"]))


func _update(state: Dictionary, ids: Array, open: Array = [], restart: bool = false) -> void:
	for id: String in ids:
		(state["devices"][id] as Dictionary).merge({"patch": 2, "restart": restart,
				"guard": {"on": not restart, "open": open.map(func(port: int) -> Dictionary: return {"proto": "tcp", "port": port, "from": "near"})}}, true)


func _list(state: Dictionary, rows: Dictionary) -> void:
	state["firm"]["care"]["updates"] = rows.keys().map(func(id: String) -> Dictionary: return {"device": id, "state": rows[id], "by": "", "day": int(state["firm"]["day"])})


func _copy_stops(state: Dictionary, code: String = "BLOCKED_BY_THE_COMPUTER") -> void:
	state["firm"]["care"]["copy_ways"]["copy_treat"].merge({"ok": code == "OK", "code": code, "missed": "" if code == "OK" else "It stopped."}, true)


func _night_state(at_state: String, more: Dictionary = {}, place: String = "clinic") -> Dictionary:
	var out: Dictionary = _state(Care.NIGHT, place)
	out["firm"]["care"]["night"] = {"state": at_state, "day": int(out["firm"]["day"]), "has": [{"device": "k_rec", "from": "", "way": "mail", "at": 950}], "off": [], "records": "lost", "from_copy": [],
			"pairs": [["k_rec", "k_treat"]], "busy": {"k_switch": ["1"]}, "outcome": ""}
	(out["firm"]["care"]["night"] as Dictionary).merge(more, true)
	_update(out, ["k_rec", "k_treat"], [8400])
	_needs(out, [])
	return out


## [the step, the sets of words that hold, the state].
func _cases() -> Array:
	var out: Array = []
	var add: Callable = func(step_id: String, words: Array, state: Dictionary, change: Callable = Callable()) -> void:
		if change.is_valid():
			change.call(state)
		out.append([step_id, words, state])
	add.call("fix_go", ["late"] if int(_state(Care.FIX, "garage")["firm"]["day"]) > GameDate.day_of(2008, 11, 2) else [], _state(Care.FIX, "garage"))
	add.call("fix_go", ["late"], _state(Care.FIX, "garage"), func(s: Dictionary) -> void: s["firm"]["day"] = GameDate.day_of(2008, 11, 10))
	add.call("care_wait", [], _state(Care.FIX, "garage"), func(s: Dictionary) -> void: s["firm"]["clinic"]["open_tonight"] = false)
	add.call("fix_one", [], _state(Care.FIX, "clinic"))
	add.call("fix_one", ["restart"], _state(Care.FIX, "clinic"), func(s: Dictionary) -> void: _update(s, ["k_treat"], [], true))
	add.call("fix_journal", [], _state(Care.FIX, "clinic"), func(s: Dictionary) -> void:
		_update(s, ["k_rec"])
		_needs(s, ["journal"]))
	add.call("fix_journal", ["read"], _state(Care.FIX, "clinic"), func(s: Dictionary) -> void:
		_update(s, ["k_rec"])
		_needs(s, ["journal"])
		_sees(s, ["fix_why_read"]))
	add.call("fix_two", [], _state(Care.FIX, "clinic"), func(s: Dictionary) -> void: _update(s, ["k_rec"], [8400]))
	add.call("fix_two", ["restart"], _state(Care.FIX, "clinic"), func(s: Dictionary) -> void:
		_update(s, ["k_rec"], [8400])
		_update(s, ["k_treat"], [], true))
	var both: Callable = func(s: Dictionary) -> void:
		_update(s, ["k_rec", "k_treat"], [8400])
		_copy_stops(s)
	add.call("fix_copy", [], _state(Care.FIX, "clinic"), both)
	add.call("fix_copy", ["away"], _state(Care.MONDAY, "garage"), func(s: Dictionary) -> void:
		both.call(s)
		s["firm"]["care"]["done"][Care.MONDAY] = int(s["firm"]["day"]))
	add.call("care_home", [], _state(Care.FIX, "clinic"), func(s: Dictionary) -> void:
		_update(s, ["k_rec", "k_treat"], [8400])
		s["firm"]["care"]["done"][Care.FIX] = int(s["firm"]["day"]))
	var zeb: Dictionary = {"who": "zeb", "kind": "zeb", "called": "Zeb"}
	add.call("rest_list", ["alone"], _state(Care.REST, "garage"))
	add.call("rest_list", [], _state(Care.REST, "garage"), func(s: Dictionary) -> void: s["firm"]["care"]["goer"] = zeb)
	add.call("rest_list", ["office_alone", "office", "alone"], _state(Care.REST, "office"))
	add.call("rest_list", ["office"], _state(Care.REST, "office"), func(s: Dictionary) -> void: s["firm"]["care"]["goer"] = zeb)
	var is_read: Callable = func(s: Dictionary) -> void: _sees(s, [GuideCareC2.list_key(int(s["firm"]["day"]))])
	add.call("rest_plan", [], _state(Care.REST, "office"), is_read)
	add.call("rest_paper", [], _state(Care.REST, "office"), func(s: Dictionary) -> void:
		is_read.call(s)
		s["firm"]["care"]["goer"] = zeb)
	add.call("rest_paper", ["busy"], _state(Care.REST, "office"), func(s: Dictionary) -> void:
		is_read.call(s)
		s["firm"]["care"]["goer"] = zeb.merged({"day": int(s["firm"]["day"]) + 9, "why": "He has an exam."}))
	var some_done: Callable = func(s: Dictionary) -> void:
		is_read.call(s)
		_list(s, {"s_pc01": "done", "s_pc02": "none"})
		_update(s, ["s_pc01"])
	add.call("rest_plan", ["again"], _state(Care.REST, "office"), some_done)
	add.call("rest_paper", ["again", "busy"], _state(Care.REST, "office"), func(s: Dictionary) -> void:
		some_done.call(s)
		s["firm"]["care"]["goer"] = zeb.merged({"day": int(s["firm"]["day"]) + 9, "why": "He has an exam."}))
	add.call("rest_here", [], _state(Care.REST, "mill"))
	add.call("rest_here", ["many"], _state(Care.REST, "school"))
	add.call("rest_here", ["on"], _state(Care.REST, "school"), func(s: Dictionary) -> void: (s["firm"]["care"]["said"] as Array).append("agneta/" + CareTalk.LEFT_ON + str(int(s["firm"]["day"]))))
	add.call("rest_here", [], _state(Care.REST, "school"), func(s: Dictionary) -> void: _update(s, range(1, 14).map(func(no: int) -> String: return "s_pc%02d" % no)))
	add.call("rest_here", ["office"], _state(Care.REST, "school"), func(s: Dictionary) -> void: _update(s, range(1, 17).map(func(no: int) -> String: return "s_pc%02d" % no)))
	add.call("rest_list", ["mill", "away", "alone"], _state(Care.REST, "mill"), func(s: Dictionary) -> void: _update(s, ["m_pc", "m_saw"]))
	var planned: Callable = func(s: Dictionary) -> void: s["firm"]["care"]["plan"] = {"sites": ["mill", "school"], "day": int(s["firm"]["day"]) + 1, "at": "02:00"}
	add.call("rest_sent", [], _state(Care.REST, "garage"), planned)
	add.call("rest_sent", ["mill", "away"], _state(Care.REST, "mill"), func(s: Dictionary) -> void:
		planned.call(s)
		_update(s, ["m_pc", "m_saw"]))
	add.call("rest_missed", [], _state(Care.REST, "garage"), func(s: Dictionary) -> void: _list(s, {"m_pc": "off", "s_pc03": "off", "s_pc07": "no_way_out", "m_saw": "none"}))
	add.call("night_phone", [], _night_state("rang", {}, "garage"))
	add.call("night_go", [], _night_state("rang", {}, "garage"), func(s: Dictionary) -> void: s["firm"]["care"]["said"].append("marja_phone/come"))
	add.call("guest_wall", [], _night_state("there"))
	add.call("night_which", [], _night_state("there"), func(s: Dictionary) -> void: _sees(s, ["guest_wall"]))
	add.call("night_screen", [], _night_state("held", {"pairs": [], "busy": {}}), func(s: Dictionary) -> void: _sees(s, ["guest_wall", "night_held"]))
	add.call("night_hold", [], _night_state("there"), func(s: Dictionary) -> void: _sees(s, ["guest_wall", "night_screen"]))
	add.call("night_others", [], _night_state("there", {"pairs": [["k_treat", "k_rec"]]}), func(s: Dictionary) -> void: _sees(s, ["guest_wall", "night_screen"]))
	# The reception PC is off the network before anybody has read its screen, or even the lamps on the switch.
	add.call("night_others", [], _night_state("there", {"pairs": [["k_treat", "k_xray"]]}), func(s: Dictionary) -> void: s["devices"]["k_rec"]["ports"]["eth0"]["link"] = false)
	add.call("night_others", [], _night_state("there", {"pairs": [["k_treat", "k_xray"]], "off": ["k_rec"]}), func(s: Dictionary) -> void: _sees(s, ["guest_wall"]))
	add.call("night_clean", [], _night_state("held", {"pairs": [], "busy": {}}), func(s: Dictionary) -> void:
		_sees(s, ["night_held"])
		s["devices"]["k_rec"]["ports"]["eth0"]["link"] = false)
	var held: Callable = func(s: Dictionary) -> void: _sees(s, ["guest_wall", "night_screen", "night_held"])
	add.call("night_again", [], _night_state("there"), held)
	var quiet: Dictionary = {"pairs": [], "busy": {}}
	add.call("night_clean", [], _night_state("held", quiet), held)
	for one: Array in [["update", 0, false], ["behind", 1, false], ["restart", 2, true]]:
		add.call("night_clean", [one[0] + "_in", one[0]], _night_state("clean", quiet.merged({"has": []})), func(s: Dictionary) -> void:
			held.call(s)
			(s["devices"]["k_rec"] as Dictionary).merge({"patch": one[1], "restart": one[2]}, true))
	var clean: Dictionary = quiet.merged({"has": []})
	add.call("night_clean", ["update"], _night_state("clean", clean), func(s: Dictionary) -> void:
		held.call(s)
		(s["devices"]["k_rec"] as Dictionary).merge({"patch": 0, "restart": false}, true)
		(s["devices"]["k_rec"]["ports"]["eth0"] as Dictionary).merge({"link": false, "peer": ""}, true))
	add.call("night_connect", [], _night_state("clean", clean), func(s: Dictionary) -> void:
		held.call(s)
		s["devices"]["k_rec"]["ports"]["eth0"]["link"] = false)
	add.call("night_connect", ["off"], _night_state("clean", clean.merged({"off": ["k_treat"]})), held)
	add.call("night_connect", ["door"], _night_state("clean", clean), func(s: Dictionary) -> void:
		held.call(s)
		_update(s, ["k_rec"])
		_needs(s, ["journal"]))
	add.call("night_connect", ["door_read", "door"], _night_state("clean", clean), func(s: Dictionary) -> void:
		held.call(s)
		_update(s, ["k_rec"])
		_needs(s, ["journal"])
		_sees(s, ["night_why_read"]))
	add.call("night_connect", ["rest"], _night_state("clean", clean), func(s: Dictionary) -> void:
		held.call(s)
		_needs(s, ["card_out"]))
	add.call("night_records", [], _night_state("clean", clean), held)
	add.call("night_records", ["door"], _night_state("clean", clean.merged({"nights": [{"copy_id": 1, "kind": "copy_treat", "night": 9, "good": true}, {"copy_id": 0, "kind": "old", "night": -400, "good": true}]})), func(s: Dictionary) -> void:
		held.call(s)
		_copy_stops(s))
	# The disk from the drawer went back although there is a copy from the week before.
	var from_disk: Dictionary = clean.merged({"records": "back", "outcome": "old", "from_copy": [0, -400], "nights": [{"copy_id": 1, "kind": "copy_many", "night": 9, "good": true}, {"copy_id": 0, "kind": "old", "night": -400, "good": true}]}, true)
	add.call("night_records", ["newer"], _night_state("over", from_disk))
	add.call("guest_home", [], _night_state("over", from_disk), func(s: Dictionary) -> void: _sees(s, ["guest_look"]))
	add.call("guest_look", [], _night_state("over", from_disk.merged({"nights": [{"copy_id": 1, "kind": "copy_many", "night": 9, "good": false}, {"copy_id": 0, "kind": "old", "night": -400, "good": true}]}, true)))
	add.call("guest_look", [], _night_state("over", clean))
	add.call("guest_home", [], _night_state("over", clean), func(s: Dictionary) -> void: _sees(s, ["guest_look"]))
	add.call("night_churchyard", [], _night_state("dawn", clean))
	add.call("monday", [], _state(Care.MONDAY, "clinic"))
	add.call("monday", ["eva"], _state(Care.MONDAY, "clinic"), func(s: Dictionary) -> void: _sees(s, ["care_birgitta_monday_friday"]))
	add.call("monday_bill", [], _state(Care.MONDAY, "garage"), func(s: Dictionary) -> void:
		s["firm"]["care"]["done"][Care.MONDAY] = int(s["firm"]["day"])
		s["firm"]["care"]["due"] = [{"kind": "night", "amount": 7425, "day": int(s["firm"]["day"])}])
	return out


func test_every_step_is_met_and_has_words_and_a_place() -> void:
	var met: Dictionary = {}
	for one: Array in _cases():
		var step_id: String = one[0]
		var state: Dictionary = one[2]
		var about: String = "%s %s" % [step_id, str(one[1])]
		equal(GuideCare.step(state), step_id, "the step for " + about)
		if not GuideCareC2.owns(step_id):
			continue
		met[step_id] = true
		equal(Array(GuideCare.variants(state, step_id)), one[1], "what holds at " + about)
		var words: Dictionary = GuideCare.texts(state, step_id)
		check(str(words["task"]) != "", about + " has something on the card")
		equal(str(words["where"]) == "", GuideCareC2.SILENT.has(step_id), about + " says where: " + str(words["where"]))
		equal(str(words["ask"]) == "", NO_ASK.has(step_id), about + " can be asked about: " + str(words["ask"]))
		check(not (words["hints"] as Array).is_empty(), about + " has something to answer")
		for text: String in [words["say"], words["ask"], words["task"], words["where"], words["note"]] + (words["hints"] as Array):
			for wrong: String in ["{", "}", "  ", " .", " ,", ": .", "until .", "null"]:
				check(not text.contains(wrong), "%s has '%s' in it: %s" % [about, wrong, text])
			check(text == "" or text[0] == text[0].to_upper() or text == str(words["note"]), "%s begins with a small letter: %s" % [about, text])
		_points_somewhere(state, step_id, about)
	for step_id: String in GuideCareC2.STEPS:
		check(met.has(step_id), step_id + " is never met")


## Nobody is told to press the switch in a room where the light is out already: that would put it on.
func test_the_last_look_at_the_wall_with_the_light_on_and_off() -> void:
	var state: Dictionary = _night_state("over", {"pairs": [], "busy": {}, "has": []})
	equal(GuideCare.step(state), "guest_look", "the step")
	var words: Dictionary = GuideCare.texts(state, "guest_look")
	check(not str(words["task"]).to_lower().contains("light"), "the heading fits both: " + str(words["task"]))
	check(str(words["where"]).contains("switch") and str(words["where"]).contains("wall"), "with the light on: " + str(words["where"]))
	equal(LampsPlay.where_to_look("guest_look", true), "", "then the step's own line stands")
	var dark: String = LampsPlay.where_to_look("guest_look", false)
	check(dark.contains("wall") and not dark.contains("switch") and not dark.contains("light"), "with the light out: " + dark)
	for step_id: String in ["guest_home", "guest_wall", "night_records", ""]:
		equal(LampsPlay.where_to_look(step_id, false), "", "nothing else is changed: " + step_id)
	check(str(OutWork.read_file("res://data/place_prompts.json")["marks"].get("wall", "")) != "", "the tag has its word")


func _points_somewhere(state: Dictionary, step_id: String, about: String) -> void:
	var goal: Dictionary = GuideCare.targets(state, step_id)
	match str(goal["kind"]):
		"none":
			check(GuideCareC2.SILENT.has(step_id), about + " points nowhere")
		"device":
			check((state["devices"] as Dictionary).has(goal["device"]) and str(state["devices"][goal["device"]]["site"]) == str(state["place"]["at"]), "%s points at %s" % [about, goal["device"]])
		"map":
			check(str(goal["place"]) in [NetworkSim.GARAGE, OutWork.OFFICE, OutWork.CLINIC] and str(goal["place"]) != str(state["place"]["at"]), "%s sends to %s" % [about, goal["place"]])
		"cable":
			for port_id: String in (goal["from"] as Array) + (goal["to"] as Array):
				check((state["devices"][port_id.get_slice("/", 0)]["ports"] as Dictionary).has(port_id.get_slice("/", 1)) and Guide._peer(state, port_id) == "", "%s points at the empty socket %s" % [about, port_id])
		"person":
			check(str(goal["who"]) in ["birgitta", "eva", "agneta"], "%s points at %s" % [about, goal["who"]])
		"thing":
			check(str(goal["thing"]) in ["calendar", "update_list", "hooks", "phone", "cupboard", "lamps", "light", "grave", "invoice"], "%s points at %s" % [about, goal["thing"]])
		_:
			check(false, "%s points at a %s" % [about, goal["kind"]])


## Planning and writing a paper are both done from the list on the wall, and an update is not asked for where it can't be fetched.
func test_where_the_later_steps_point() -> void:
	var met: Array = []
	for one: Array in _cases():
		var goal: Dictionary = GuideCare.targets(one[2], one[0])
		if one[0] in ["rest_plan", "rest_paper"]:
			equal(goal, {"kind": "thing", "thing": "update_list"}, "%s %s" % [one[0], one[1]])
			check(not str(GuideCare.texts(one[2], one[0])["where"]).contains("computer in our office"), "and nothing of it is on a screen")
		elif one[0] == "rest_here" and one[1] in [["office"], ["many"]]:
			equal(goal, {"kind": "person", "who": "agneta"}, "she has the key, and can leave them on")
		elif one[0] == "rest_here" and one[1] == ["on"]:
			equal(goal, {"kind": "map", "place": OutWork.OFFICE}, "the list hangs in the office")
		elif one[0] == "night_clean" and one[1] != [] and not bool(one[2]["devices"]["k_rec"]["ports"]["eth0"]["link"]):
			check(goal in [{"kind": "device", "device": "k_rec"}, {"kind": "cable", "from": ["k_rec/eth0"], "to": ["k_desk/2"], "to_group": false, "pull": false}], "the computer that the card names, or its own socket: %s" % goal)
		elif one[0] == "night_records":
			equal(goal, {"kind": "device", "device": "k_treat" if one[1] == ["door"] else "k_rec"}, "where the copy is let in, and then where it is put back")
			equal(str(GuideCare.texts(one[2], one[0])["note"]).contains("445"), one[1] == ["door"], "the port is on the note when it has to be typed in")
		else:
			continue
		met.append([one[0], one[1]])
	for one: Array in [["rest_plan", []], ["rest_paper", ["busy"]], ["rest_here", ["office"]], ["night_clean", ["update"]], ["night_records", []], ["night_records", ["door"]]]:
		check(met.has(one), "%s is looked at" % [one])


## The note about locked files would tell what the night is about.
func test_the_note_waits_until_it_is_held() -> void:
	equal(CareWindow.note_of({}), "copies", "before that night")
	for one: Array in [["rang", "copies"], ["there", "copies"], ["held", "locked_files"], ["clean", "locked_files"], ["over", "locked_files"], ["dawn", "locked_files"], ["", "copies"]]:
		equal(CareWindow.note_of({"night": {"state": one[0]}}), one[1], "when it is '%s'" % one[0])


## The card says only what is wanted: what it is, until the screen has been read, and then to stop it. Whoever asks is first sent to look, and then told how it is held.
func test_the_night_says_nothing() -> void:
	var friend: Dictionary = OutWork.read_file("res://data/friend.json")
	var looked_at: Dictionary = {}
	for one: Array in _cases():
		if not GuideCareC2.SILENT.has(one[0]):
			continue
		looked_at[one[0]] = true
		var is_held: bool = one[0] in ["night_hold", "night_others"]
		var texts: Dictionary = GuideCare.texts(one[2], one[0])
		var hints: Array = texts["hints"]
		equal([texts["say"], texts["where"], texts["note"], texts["task"]], ["", "", "", "Stop it from reaching the others." if is_held else "Find out what it is."], one[0])
		equal([hints.size(), texts["ask"]], [3, hints[0]], one[0] + ": asked once, and three to go through")
		var first: String = str(hints[0])
		if is_held:
			check(first.contains("cable") and first.contains("switch"), "%s says how it is stopped: %s" % [one[0], first])
			check(str(hints[-1]).contains("copy"), one[0] + ": the copy comes last")
		else:
			check(first.contains("blinking") and first.contains("switch") and first.contains("screens"), "%s says where to look: %s" % [one[0], first])
		equal(GuideCare.targets(one[2], one[0]), {"kind": "none"}, one[0])
		var lines := FriendLines.new(one[2], friend, OutWork.read_file("res://data/isp.json"), OutWork.read_file("res://data/letters.json"))
		# He goes on from where he was when one of them becomes another, and begins again when there is something else to do.
		equal(lines.words_key(one[0]), "night_silent_hold" if is_held else "night_silent", one[0])
	equal(looked_at.size(), GuideCareC2.SILENT.size(), "all of them")
	for text: Array in _all_texts(GuideCareC2.file()):
		check(not _finds("\\b(virus|infected|malware|ransom)\\b", str(text[1])), "%s gives it away: %s" % text)


## The card has room for four lines, and every step calls the two computers what stands on them.
func test_the_cards_after_it_are_short() -> void:
	for key: String in ["where", "update_where", "update_in_where", "behind_where", "behind_in_where", "restart_where"]:
		var text: String = str(GuideCareC2.file()["steps"]["night_clean"][key]).replace("{device}", GuideCareC2.file()["names"]["k_treat"])
		check(text.length() <= 105, "%s is %d letters: %s" % [key, text.length(), text])
	for text: Array in _all_texts(GuideCareC2.file()):
		check(not str(text[1]).contains("Birgitta's computer") and not str(text[1]).contains("room's computer"), "%s has another name for it: %s" % text)


## Nobody is told to put back a cable that has never been out, or to keep computers apart when none of them locks files any more.
func test_the_card_says_what_is_so() -> void:
	for cable_in: bool in [true, false]:
		for others: Array in [[], [{"device": "k_treat", "what": "locks"}]]:
			var state: Dictionary = _night_state("held", {"pairs": [], "busy": {}, "has": [{"device": "k_rec", "what": "locks"}]})
			_sees(state, ["guest_wall", "night_screen", "night_held"])
			state["firm"]["care"]["night"]["has"] = others
			(state["devices"]["k_rec"] as Dictionary).merge({"patch": 0, "restart": false}, true)
			(state["devices"]["k_treat"] as Dictionary).merge({"patch": 2, "restart": false}, true)
			if not cable_in:
				(state["devices"]["k_rec"]["ports"]["eth0"] as Dictionary).merge({"link": false, "peer": ""}, true)
			if not others.is_empty():
				# The one that has it comes first on the card, so this asks about the other one by its words alone.
				equal(GuideCareC2.values(state, "night_clean")["others"], "", "the only one that has it is the one the card is about")
				(others as Array).append({"device": "k_xray", "what": "locks"})
				check(str(GuideCareC2.values(state, "night_clean")["others"]).contains("unplugged"), "another one still locks files")
				continue
			equal(GuideCare.step(state), "night_clean", "it is clean, and has no updates")
			var card: Dictionary = GuideCare.texts(state, "night_clean")
			check(str(card["where"]).contains("cable") != cable_in, "the cable is %s: %s" % ["in" if cable_in else "out", card["where"]])
			check(not str(card["ask"]).contains("locks files") and not str(card["ask"]).contains("{"), "nothing locks files now: %s" % card["ask"])


## Two computers stand in the treatment room, and only one of them is ours.
func test_which_of_the_two_in_the_treatment_room() -> void:
	for id: String in ["k_rec", "k_treat"]:
		var state: Dictionary = _state(Care.FIX, "clinic")
		_update(state, [id], [8400])
		equal(GuideCare.step(state), "fix_two", "one is left")
		var card: String = str(GuideCare.texts(state, "fix_two")["where"])
		check(card.contains("worktop") == (id == "k_rec") and not card.contains("{"), card)


## The copy at two is only spoken of while it can still go wrong, and for the kind of copy there is.
func test_the_copy_at_two_is_warned_about() -> void:
	# [the copy, when the computers are on, the day it last ran, what is said about the good ones]
	for one: Array in [["copy_one", "night", 0, "saved over the good ones"], ["copy_many", "night", 0, "earlier nights are still good"], ["copy_one", "night", 1, ""], ["copy_one", "day", 0, ""], ["copy_treat", "night", 0, ""]]:
		var state: Dictionary = _night_state("held", {"pairs": [], "busy": {}})
		_sees(state, ["guest_wall", "night_screen", "night_held"])
		var care: Dictionary = state["firm"]["care"]
		care["copies"] = [(care["copies"][0] as Dictionary).merged({"kind": one[0]}, true)]
		care["evenings"] = one[1]
		care["night"]["copy_day"] = int(state["firm"]["day"]) + int(one[2])
		equal(GuideCare.step(state), "night_clean", str(one))
		var hints: Array = GuideCare.texts(state, "night_clean")["hints"]
		check(not hints.has(""), "nothing empty: " + str(one))
		equal(hints.size(), 2 if one[3] == "" else 3, str(one))
		var said: String = "\n".join(PackedStringArray(hints))
		check(said.contains("The copy runs at two") == (one[3] != "") and (one[3] == "" or said.contains(str(one[3]))), said)


## Whoever asks is always answered, also in the steps that nobody speaks of by himself.
func test_no_hint_is_empty() -> void:
	for one: Array in _cases():
		if GuideCareC2.owns(one[0]):
			for hint: String in GuideCare.texts(one[2], one[0])["hints"]:
				check(hint != "", "%s %s" % [one[0], one[1]])


## The night goes before whatever has stopped at the clinic, and a cable that is out on another evening does not hide behind the update.
func test_what_goes_first_at_the_clinic() -> void:
	var state: Dictionary = _night_state("there")
	check(GuideCare.goes_before(state, "clinic_broken") and GuideCare.goes_before(state, "clinic_back"), "the night")
	state = _state(Care.FIX, "clinic")
	_needs(state, ["card_out"])
	check(not GuideCare.goes_before(state, "clinic_broken"), "a card machine without its cable")
	_update(state, ["k_rec"], [8400])
	_needs(state, ["journal"])
	check(GuideCare.step(state) != "fix_journal", "the port is let in, so it is something else")
	for open: Dictionary in [{"proto": "tcp", "port": 0, "from": "any"}, {"proto": "tcp", "port": 8400, "from": str(state["devices"]["k_treat"]["ports"]["eth0"]["ip"])}]:
		state["devices"]["k_rec"]["guard"] = {"on": true, "open": [open]}
		check(not GuideCareC2.is_journal_shut(state), "let in: " + str(open))
	for open: Dictionary in [{"proto": "udp", "port": 8400, "from": "any"}, {"proto": "tcp", "port": 445, "from": "any"}, {"proto": "tcp", "port": 8400, "from": "192.0.2.7"}]:
		state["devices"]["k_rec"]["guard"] = {"on": true, "open": [open]}
		check(GuideCareC2.is_journal_shut(state) and GuideCare.goes_before(state, "clinic_broken"), "not let in: " + str(open))


## The treatment room's computer keeps the copy out after its update. It is told until it works, whichever way, and never about another kind of copy.
func test_the_copy_that_the_update_stopped() -> void:
	var state: Dictionary = _state(Care.FIX, "clinic")
	_update(state, ["k_rec", "k_treat"], [8400])
	_copy_stops(state)
	equal(GuideCare.step(state), "fix_copy", "it does not get there")
	var words: Dictionary = GuideCare.texts(state, "fix_copy")
	check(str(words["where"]).contains("TCP 445") and str(words["say"]).contains("16:45") and str(words["note"]).contains("445"), str(words))
	equal((words["hints"] as Array).size(), 3, "one step further each time")
	_copy_stops(state, "NO_LINK")
	check(GuideCare.step(state) != "fix_copy", "another fault is not this one")
	_copy_stops(state, "OK")
	check(GuideCare.step(state) != "fix_copy", "it works")
	_copy_stops(state)
	for one: Dictionary in state["firm"]["care"]["copies"]:
		one["kind"] = "copy_one"
	state["firm"]["care"]["agreed"] = "copy_one"
	check(GuideCare.step(state) != "fix_copy", "the copy goes somewhere else")
	state = _state(Care.REST, "garage")
	_copy_stops(state)
	equal(GuideCare.step(state), "rest_list", "the rest of the updates go first")
	for text: Array in _all_texts(GuideCareC2.file()["steps"]["fix_copy"]):
		check(not _finds("\\b(later|careful|dangerous|risk|anybody)\\b", str(text[1])), "nobody warns: " + str(text[1]))


## Whoever stands in front of the list is not sent to the office to read it.
func test_the_list_is_here() -> void:
	var words: Dictionary = GuideCare.texts(_state(Care.REST, "office"), "rest_list")
	check(str(words["where"]).contains("Who has the update"), str(words["where"]))
	var with_zeb: Dictionary = _state(Care.REST, "office")
	with_zeb["firm"]["care"]["goer"] = {"who": "zeb", "kind": "zeb", "called": "Zeb"}
	var sent: Dictionary = GuideCare.texts(with_zeb, "rest_list")
	for text: String in [words["say"], words["where"], words["ask"], sent["ask"], words["hints"][0], sent["hints"][0]]:
		check(not text.contains("garage") and not text.contains("map") and not text.contains("our office") and not text.contains("in the office"), text)
	for text: String in [words["ask"], sent["ask"]]:
		check(text.begins_with("Read the list on the wall here."), text)
	equal([str(words["ask"]).contains("with a paper"), str(sent["ask"]).contains("send Zeb with a paper")], [false, true], "somebody is sent only when there is somebody")


## At the sawmill one leaves by the car. The school has a door, and there it is the way out.
func test_the_way_from_the_sawmill_is_the_car() -> void:
	for one: Array in [["mill", "Click your car,"], ["school", "Click the way out,"]]:
		for step_id: String in ["rest_list", "rest_sent"]:
			var state: Dictionary = _state(Care.REST, one[0])
			_update(state, GuideCareC2._left_at(state, one[0]))
			if step_id == "rest_sent":
				state["firm"]["care"]["plan"] = {"sites": ["mill", "school"], "day": int(state["firm"]["day"]) + 1, "at": "02:00"}
			var about: String = "%s at the %s" % [step_id, one[0]]
			equal(GuideCare.step(state), step_id, about)
			var words: Dictionary = GuideCare.texts(state, step_id)
			check(str(words["where"]).begins_with(one[1]), "%s: %s" % [about, words["where"]])
			check(str(words["where"]).contains("our office on the map" if step_id == "rest_list" else "the garage on the map"), "%s says where to: %s" % [about, words["where"]])
			equal(str(words["note"]), "", about + " has nothing to type in")


## When only waiting is left of the updates, a job that waits somewhere else is what the card and the calendar speak of.
func test_waiting_for_the_updates_hides_no_job() -> void:
	var state: Dictionary = _state(Care.REST, "office")
	state["firm"]["care"]["plan"] = {"sites": ["mill", "school"], "day": int(state["firm"]["day"]) + 1, "at": "02:00"}
	equal(GuideCare.step(state), "rest_sent", "it is planned")
	check(not GuideCare.goes_before(state, "waits_elsewhere"), "somebody waits in another place")
	check(GuideCare.goes_before(state, "quiet_office"), "nobody does")


## The list has been read, and stands there until there is something new on it.
func test_the_list_is_read_once_for_each_night() -> void:
	var state: Dictionary = _state(Care.REST, "office")
	var today: int = int(state["firm"]["day"])
	_list(state, {"m_pc": "off", "m_saw": "none"})
	_sees(state, [GuideCareC2.list_key(today - 1)])
	equal(GuideCare.step(state), "rest_missed", "that was yesterday's")
	_sees(state, [GuideCareC2.list_key(today)])
	equal(GuideCare.step(state), "rest_plan", "read")
	_list(state, {"m_pc": "off"})
	_update(state, ["m_pc"])
	equal(GuideCareC2.missed(state), [], "it has it since")
	equal(GuideCareC2.names_of(["s_pc03", "s_office", "s_pc12"]), "the computer in the school office and computers 3 and 12 in the computer room", "by their numbers")
	equal(GuideCareC2.names_of(range(1, 17).map(func(no: int) -> String: return "s_pc%02d" % no)), "all sixteen in the computer room", "all of them")


# ---------------------------------------------------------------------------
# What people say

func test_the_evening_before_all_saints() -> void:
	for one: Array in [[2008, 10, 31, true], [2008, 11, 7, false], [2008, 10, 30, false], [2009, 10, 30, true], [2009, 11, 6, false], [2010, 11, 5, true]]:
		equal(CareLines.is_saints_eve(GameDate.day_of(one[0], one[1], one[2])), one[3], "%d-%d-%d" % one.slice(0, 3))
	var marja: Dictionary = Care.words()["marja"]
	var both: int = 0
	for key: String in marja:
		if not (marja[key] is Dictionary and (marja[key] as Dictionary).has("saints")):
			continue
		both += 1
		equal((marja[key]["late"] as Array).size(), (marja[key]["saints"] as Array).size(), key + " is as long on any other Friday")
		for line: String in marja[key]["late"]:
			check(not line.contains("Saints") and not line.contains("all the candles") and not line.contains("also today"), "%s is not that day: %s" % [key, line])
		for night: Array in [[GameDate.day_of(2008, 10, 31), "saints"], [GameDate.day_of(2008, 11, 14), "late"]]:
			# The day is over at midnight, and she still goes there in the morning.
			for clock: int in [1300, 1520]:
				var state: Dictionary = _night_state("clean", {"day": night[0]})
				state["firm"]["clock"] = clock
				equal(CareLines.marja(state, key), marja[key][night[1]], "%s at %d" % [key, clock])
	equal(both, 4, "what depends on the day")
	equal(CareLines.marja(_night_state("there"), "first_plug"), ["That one."], "and what does not")


func test_the_call_in_the_night() -> void:
	var h: GameHost = at(5)
	var sim: NetworkSim = h._sim
	sim.firm.care.night = NightGuest.SHAPE.duplicate(true).merged({"state": "rang", "day": sim.firm.day}, true)
	check(CareTalk.answers_phone(sim), "somebody calls")
	equal(CareTalk.phone_lines(sim), ["who", "light", "come"], "it is not Eva")
	check(not CareTalk.on_the_phone(sim, "who").has("ends"), "she tells")
	check(str(CareLines.night_opening()[0]).contains("calling so late"), "in her own words")
	equal(CareLines.night_caller().keys(), CareLines.caller().keys(), "the same shape as Eva's call")
	var state: Dictionary = _night_state("rang", {}, "garage")
	state["firm"]["care"]["rings"] = true
	check(CareLines.is_night_call(state) and not CareLines.eva_rings(state), "and Eva does not")
	equal(CareLines.night_choices(state).size(), 3, "three things to say")
	equal(CareTalk.on_the_phone(sim, "come").get("ends", false), true, "and then she waits")
	check(not CareTalk.answers_phone(sim), "it is over")


## [what there is to say now, one of them said, and so on], through the same rules as the command has.
func _talks(sim: NetworkSim, who: String, order: Array) -> void:
	for one: Array in order:
		equal(Array(CareTalk.lines(sim, who)), one[0], "%s before %s" % [who, one[1]])
		if one[1] != "":
			check(bool(CareTalk.check(sim, who, one[1])["ok"]), "%s can be told %s" % [who, one[1]])
			for text: String in CareTalk.say(sim, who, one[1])["text"]:
				check(text != "" and not text.contains("{"), text)


func test_what_can_be_said_to_whom() -> void:
	var sim: NetworkSim = at(5)._sim
	sim.place = OutWork.CLINIC
	sim.firm.care.night = NightGuest.SHAPE.duplicate(true).merged({"state": "held", "day": sim.firm.day}, true)
	_talks(sim, "eva_night", [[[], ""]])
	sim.note_seen("night_screen")
	_talks(sim, "eva_night", [[["told"], "told"], [["no", "copy_first"], "copy_first"], [["bye"], "bye"], [[], ""]])
	_talks(sim, "marja", [[["sit/works", "sit/reijo", "sit/cupboard"], "sit/reijo"], [["sit/works", "sit/cupboard"], "sit/works"]])
	equal(sim.firm.care.night["marja"], ["reijo", "works"], "what has been talked about")
	sim.firm.care.night = {}
	for who: String in ["eva_night", "marja"]:
		_talks(sim, who, [[[], ""]])
	sim.firm.care.stage = Care.MONDAY
	_talks(sim, "eva", [[["monday/mail", "monday/anybody", "monday/reach"], "monday/reach"], [[], ""]])
	sim.firm.care.stage = Care.REST
	sim.place = SchoolDay.SITE
	_talks(sim, "agneta", [[["rest/leave_on"], "rest/leave_on"], [[], ""]])
	check(CareTalk.leaves_on(sim.firm.care, sim.firm.day) and not CareTalk.leaves_on(sim.firm.care, sim.firm.day + 1), "tonight, and no other night")


func _hears(state: Dictionary, who: String, usual: String = "") -> String:
	var found: Dictionary = CareLines.opening(state, who, usual)
	for line: String in found.get("lines", []):
		check(line != "" and not line.contains("{"), "%s: %s" % [who, line])
	if not found.is_empty():
		_sees(state, [CareLines.heard_key(who, str(found["topic"]))])
	return str(found.get("topic", ""))


func test_how_they_begin_on_the_first_evening() -> void:
	var state: Dictionary = _state(Care.FIX, "clinic")
	equal([_hears(state, "birgitta"), _hears(state, "birgitta"), _hears(state, "eva"), _hears(state, "eva")], ["fix_first", "fix_working", "fix_first", ""], "before anything has happened")
	equal(_hears(state, "birgitta", "off"), "", "a cable that is out is told as always")
	_update(state, ["k_rec"])
	_needs(state, ["journal"])
	equal([_hears(state, "birgitta", "off"), _hears(state, "eva", "off")], ["fix_journal", "fix_journal"], "the records do not open")
	_update(state, ["k_rec", "k_treat"], [8400])
	_needs(state, [])
	state["firm"]["care"]["done"][Care.FIX] = int(state["firm"]["day"])
	equal([_hears(state, "birgitta"), _hears(state, "eva")], ["fix_after", "fix_after"], "they do")
	state["firm"]["day"] = int(state["firm"]["day"]) + 1
	equal([_hears(state, "birgitta"), _hears(state, "eva")], ["", ""], "and it is over")


## Birgitta's computer is updated and restarted before anybody has been spoken to. Nobody asks for what has been done.
func test_how_they_begin_when_the_reception_is_done_already() -> void:
	var both: Callable = func(state: Dictionary) -> Array: return [_hears(state, "birgitta"), _hears(state, "eva")]
	var state: Dictionary = _state(Care.FIX, "clinic")
	equal(both.call(state), ["fix_first", "fix_first"], "before the update")
	state = _state(Care.FIX, "clinic")
	_update(state, ["k_rec"], [], true)
	equal(both.call(state), ["fix_first", "fix_first"], "it waits for its restart")
	# Restarted, and its own firewall keeps the treatment room out.
	state = _state(Care.FIX, "clinic")
	_update(state, ["k_rec"])
	_needs(state, ["journal"])
	check(GuideCareC2.is_journal_shut(state), "the records are shut")
	equal([_hears(state, "birgitta", "off"), _hears(state, "eva", "off")], ["fix_journal", "fix_journal"], "both speak of the records at once")
	_update(state, ["k_rec"], [8400])
	_needs(state, [])
	equal(both.call(state), ["fix_working", "fix_working"], "and when they open, nobody begins from the start")
	# The port was opened too, before the first word.
	state = _state(Care.FIX, "clinic")
	_update(state, ["k_rec"], [8400])
	_needs(state, [])
	var said: Array = CareLines.opening(state, "eva", "")["lines"]
	check(not "\n".join(PackedStringArray(said)).contains("hers first"), "hers is done: " + str(said))
	equal(both.call(state), ["fix_working", "fix_working"], "the records open")
	equal(both.call(state), ["fix_working", ""], "Birgitta goes on writing, and Eva has said it")
	state = _state(Care.FIX, "clinic")
	_update(state, ["k_rec", "k_treat"], [8400])
	_needs(state, [])
	equal(_hears(state, "eva"), "", "nobody offers a computer that is done")


## The treatment room's computer is updated and restarted before anybody has been spoken to. Eva does not send anybody to Birgitta first.
func test_how_eva_begins_when_her_own_is_done_already() -> void:
	var state: Dictionary = _state(Care.FIX, "clinic")
	_update(state, ["k_treat"], [], true)
	equal(_hears(state, "eva"), "fix_first", "it waits for its restart")
	state = _state(Care.FIX, "clinic")
	_update(state, ["k_treat"])
	equal([_hears(state, "eva"), _hears(state, "birgitta")], ["", "fix_first"], "hers is done, and Birgitta's is left")
	_update(state, ["k_rec"])
	_needs(state, ["journal"])
	equal(_hears(state, "eva", "off"), "fix_journal", "she still says when the records do not open")
	_update(state, ["k_rec"], [8400])
	_needs(state, [])
	equal(_hears(state, "eva"), "", "and offers nothing when both are done")
	state["firm"]["care"]["done"][Care.FIX] = int(state["firm"]["day"])
	equal(_hears(state, "eva"), "fix_after", "the evening ends as always")


func test_monday_for_every_outcome() -> void:
	for one: Array in [["friday", "copy_many", ["keep_good", ""]], ["days", "disk2", ["keep_good", ""]], ["friday", "disk1", ["keep", ""]], ["days", "copy_treat", ["keep", ""]], ["old", "copy_one", ["keep", "typing"]], ["none", "copy_treat", ["keep", "typing"]]]:
		var state: Dictionary = _state(Care.MONDAY, "clinic")
		var care: Dictionary = state["firm"]["care"]
		care["night"] = {"state": "", "outcome": one[0], "from_copy": [int(care["copies"][0]["id"]), 1]}
		care["copies"][0]["kind"] = one[1]
		equal([_hears(state, "birgitta", "off"), _hears(state, "birgitta"), _hears(state, "birgitta")], ["monday_" + str(one[0]), "monday_again", "monday_again"], "Birgitta, " + str(one))
		equal([_hears(state, "eva"), _hears(state, "eva")], ["monday_first", "monday_waiting"], "Eva asks, " + str(one))
		care["said"].append("eva/monday/mail")
		care["done"][Care.MONDAY] = int(state["firm"]["day"])
		var rest: Array = (one[2] as Array).map(func(topic: String) -> String: return "monday_" + topic if topic != "" else "")
		equal([_hears(state, "eva"), _hears(state, "eva"), _hears(state, "eva"), _hears(state, "eva")], rest + ["", ""], "and gets her answer, " + str(one))


## She calls Birgitta over in the same breath as she takes the answer, because the step is done then.
func test_eva_calls_birgitta_with_every_answer() -> void:
	for answer: String in ["mail", "anybody", "reach"]:
		var sim: NetworkSim = at(5)._sim
		sim.place = OutWork.CLINIC
		sim.firm.care.stage = Care.MONDAY
		var said: Array = CareTalk.say(sim, "eva", "monday/" + answer)["text"]
		equal(said.size(), 2, answer)
		check(str(said[-1]).begins_with("Birgitta, come and sit down"), str(said))


func test_eva_about_the_xray_computer() -> void:
	for had: Array in [["k_rec"], ["k_rec", "k_xray"]]:
		var state: Dictionary = _state(Care.MONDAY, "clinic")
		state["firm"]["care"]["night"] = {"state": "", "outcome": "friday", "from_copy": [], "had": had}
		var said: Array = CareLines.opening(state, "eva", "")["lines"]
		equal(str(said[0]).contains("Corvane"), had.has("k_xray"), str(had))
		equal(said[-1], "Was it something Birgitta did?", "the question comes last")
		_sees(state, [CareLines.heard_key("eva", "monday_first")])
		state["firm"]["care"]["said"].append("eva/monday/mail")
		check(not "\n".join(PackedStringArray(CareLines.opening(state, "eva", "")["lines"])).contains("Corvane"), "once")


func test_jocke_thinks_about_the_light_when_monday_is_over() -> void:
	var state: Dictionary = _state(Care.MONDAY, "garage")
	check(not CareLines.remarks(state).has("light_out"), "not before")
	state["firm"]["care"]["done"][Care.MONDAY] = int(state["firm"]["day"])
	check(CareLines.remarks(state).has("light_out"), "in the garage")
	check(CareLines.remark(state, "light_out").contains("turned her light off"), "in words")
	state["place"]["at"] = "clinic"
	check(not CareLines.remarks(state).has("light_out"), "and nowhere else")
	state["place"]["at"] = "garage"
	_sees(state, ["remark_light_out"])
	check(not CareLines.remarks(state).has("light_out"), "once")


func test_rolf_and_agneta_about_the_update() -> void:
	var state: Dictionary = _state(Care.REST, "mill")
	equal([_hears(state, "rolf"), _hears(state, "rolf")], ["rest_first", ""], "Rolf, once")
	_update(state, ["m_pc"])
	for need: Dictionary in state["firm"]["mill"]["needs"]:
		need["ok"] = str(need["id"]) != MillWork.ORDERS
	_list(state, {"m_pc": "done"})
	equal(_hears(state, "rolf"), "", "the same evening he has not seen it yet")
	state["firm"]["day"] = int(state["firm"]["day"]) + 1
	equal(_hears(state, "rolf", "off"), "rest_stopped", "a morning without orders")
	for need: Dictionary in state["firm"]["mill"]["needs"]:
		need["ok"] = true
	equal([_hears(state, "rolf"), _hears(state, "rolf")], ["rest_after", ""], "they come again")
	state = _state(Care.REST, "school")
	check(_hears(state, "agneta") in ["rest_term", "rest_holiday"], "Agneta")
	equal(_hears(state, "agneta"), "", "once")


# ---------------------------------------------------------------------------
# Zeb, and the card in the morning

func test_zeb_can_tell_everything() -> void:
	var tells: Dictionary = Care.words()["staff"]["tells"]
	for id: String in tells["malin"]:
		check((tells["zeb"] as Dictionary).has(id), "he has no words for " + id)
	for id: String in tells["zeb"]:
		var text: String = str(tells["zeb"][id])
		check(text == text.to_lower() and not text.contains("'"), "that is not how he writes: " + text)


func test_the_card_in_the_morning() -> void:
	var state: Dictionary = _state(Care.MONDAY, "clinic")
	var today: int = int(state["firm"]["day"])
	var card: Callable = func(events: Array) -> Array:
		return DayCard.lines(state, {"ok": true, "days": 1, "events": events}, OutWork.read_file("res://data/days.json"), OutWork.read_file("res://data/letters.json"))
	equal(card.call([{"type": "care", "day": today, "evening": Care.MONDAY, "needs_player": true}]), [state["firm"]["date"]["text"], Care.words()["cards"]["monday"]], "the morning after")
	for evening: String in [Care.LOG, Care.PAPERS, Care.FIX, Care.REST]:
		equal((card.call([{"type": "care", "day": today, "evening": evening, "needs_player": true}]) as Array).size(), 1, evening + " has no line of its own")
	var told: Array = card.call([{"type": "staff_errand", "day": today, "who": "zeb", "at": 885, "errand": "care_mill", "for": "the sawmill", "said": "rolf said hm", "done": true, "needs_player": true}])
	check(told.size() == 2 and str(told[1]).begins_with("Zeb ") and str(told[1]).contains("rolf said hm"), str(told))


## Nothing of it shows on the evenings before it, and those say what they said.
func test_the_evenings_before_know_nothing_of_it() -> void:
	for evening: int in [3, 5]:
		var h: GameHost = at(evening)
		var state: Dictionary = h.get_state()
		equal(GuideCareC2.step(state), "", "evening %d" % evening)
		check(GuideCare.STEPS.has(GuideCare.step(state)), "evening %d has its own step: %s" % [evening, GuideCare.step(state)])
		for who: String in ["eva_night", "marja"]:
			check(not (c(h)["lines"] as Dictionary).has(who), "%s has nothing to say" % who)


## Once Why has said what stops the records, the card says what is to be done about it. October's answer does not do for the night.
func test_the_card_goes_on_after_why() -> void:
	for key: String in GuideCareC2.SEEN:
		check(Firm.is_seen_key(key), key + " can be noted")
	var looked_at: int = 0
	for one: Array in _cases():
		var step_id: String = one[0]
		if not (step_id == "fix_journal" or (step_id == "night_connect" and (one[1] as Array).has("door"))):
			continue
		looked_at += 1
		var state: Dictionary = one[2]
		var is_night: bool = step_id == "night_connect"
		var is_read: bool = (one[1] as Array).any(func(which: String) -> bool: return which.ends_with("read"))
		var about: String = "%s %s" % [step_id, one[1]]
		equal(GuideCare.targets(state, step_id), {"kind": "device", "device": "k_rec" if is_read else "k_treat"}, about)
		var said: Dictionary = GuideCare.texts(state, step_id)
		equal(str(said["where"]).contains("Press Why"), not is_read, "%s: %s" % [about, said["where"]])
		check(GuideCareC2.tells_why(state, "k_treat", "BLOCKED_BY_THE_COMPUTER"), about + ": that is what Why says there")
		check(not GuideCareC2.tells_why(state, "k_rec", "BLOCKED_BY_THE_COMPUTER") and not GuideCareC2.tells_why(state, "k_treat", "NO_LINK"), about + ": and nothing else counts")
		equal(GuideCareC2.why_key(state), "night_why_read" if is_night else "fix_why_read", about)
		if is_read:
			for part: String in ["where", "ask"]:
				check(str(said[part]).contains("Firewall") and str(said[part]).contains("8400"), "%s, %s: %s" % [about, part, said[part]])
			check(str(said["note"]).contains("8400"), about + ": the port is on the note")
			check(str(said["where"]).length() <= 105, "short enough: " + str(said["where"]))
		else:
			_sees(state, ["fix_why_read" if is_night else "night_why_read"])
			equal(GuideCare.targets(state, step_id), {"kind": "device", "device": "k_treat"}, about + ": the other occasion does not count")
	equal(looked_at, 4, "before and after, on both occasions")


## Whoever has the reception PC off the network is not told to begin with its screen, whatever they have looked at.
func test_the_unplugged_reception_is_not_looked_for() -> void:
	for seen: Array in [[], ["guest_wall"]]:
		var state: Dictionary = _night_state("there")
		_sees(state, seen)
		check(GuideCare.step(state) in ["guest_wall", "night_which"], "it is still on the network")
		state["firm"]["care"]["night"]["pairs"] = [["k_treat", "k_xray"]]
		state["devices"]["k_rec"]["ports"]["eth0"]["link"] = false
		equal(GuideCare.step(state), "night_others", "unplugged, having seen %s" % [seen])
		equal(GuideCare.texts(state, "night_others")["task"], "Stop it from reaching the others.", "the card")
		for hint: String in GuideCare.texts(state, "night_others")["hints"]:
			check(not hint.contains("Begin with the reception PC"), hint)
