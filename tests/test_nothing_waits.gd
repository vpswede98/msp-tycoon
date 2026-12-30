extends "res://tests/case_office.gd"
## Nobody is told to go home, in any place, while something can be done this evening in another one. Asked at every
## step of the story, and again with one more thing waiting.

const PLACES: PackedStringArray = ["garage", "clinic", "office", "mill"]
## What may be left lying without a word: a box that can stay in its box, and a page that is only there to be read.
const MAY_LIE: PackedStringArray = ["box_here", "month_page"]
## Steps that name the calendar and are something to do themselves: a paper that may wait another day. It may be told only while nothing but
## itself waits.
const CAN_BE_DONE: Dictionary = {"errands_left": ["errands_left"]}


var _told: Dictionary = {}


class Asked extends "res://tests/story2.gd":
	var states: Dictionary = {}   ## step -> the last state it was told in

	func _act(step: String) -> void:
		states[step] = h.get_state()
		super(step)

	func _go_home() -> bool:
		states["home " + _step() + " " + str(firm(h)["office"]["state"])] = h.get_state()
		return super()


func _seen_from(state: Dictionary, place: String) -> Dictionary:
	var there: Dictionary = state.duplicate(true)
	there["place"]["at"] = place
	return there


## True when the words of this step send the player home for the night.
func _is_over(state: Dictionary, step: String) -> bool:
	return Guide.is_idle(step) or GuideSites.owns(step) and SiteLines.step(state, {}, step, "where").contains("wall calendar")


## True when somebody who stands in this place can do something there now, without going anywhere.
func _is_work(there: Dictionary, step: String) -> bool:
	return not Guide.is_idle(step) and not GuideSites.AT_ANY_DESK.has(step) and not MAY_LIE.has(step) and not step in ["waits_elsewhere", "go_mill_out"] \
			and not step.begins_with("home_") and not str(Guide.targets(there).get("kind", "")) in ["map", "none"]


## Wherever something can be done, everybody in every other place is told of that or of something else, and the map
## marks a place where there is something to do. Not only what the garage knows about.
func _ask_all(state: Dictionary, label: String) -> int:
	var known: Array = state["place"]["known"]
	var steps: Dictionary = {}
	var busy: Array[String] = []
	for place: String in PLACES:
		if place != "garage" and not known.has(place) or place == "clinic" and not bool(state["firm"]["clinic"]["open_tonight"]):
			continue
		var there: Dictionary = _seen_from(state, place)
		steps[place] = Guide.step(there)
		if _is_work(there, steps[place]):
			busy.append(place)
	if busy.is_empty():
		return 0
	for place: String in steps:
		if busy.has(place):
			continue
		var there: Dictionary = _seen_from(state, place)
		var step: String = steps[place]
		check(not _is_over(there, step) and not step.begins_with("quiet_"), "%s: at the %s it says %s, and at the %s there is %s" % [label, place, step, busy[0], steps[busy[0]]])
		if step == "waits_elsewhere":
			var marked: String = str(GuideSites.targets(there, step)["place"])
			check(busy.has(marked) or marked == "garage", "%s: at the %s the map marks the %s, and %s" % [label, place, marked, busy])
			_names_the_job(there, "%s, at the %s" % [label, place])
	return 1


## The card says what waits there, and not only that something does.
func _names_the_job(there: Dictionary, label: String) -> void:
	var words: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/friend.json"))
	var letters: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/letters.json"))
	var isp: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/isp.json"))
	var line: String = FriendLines.new(there, words, isp, letters).step("waits_elsewhere", "ask")
	check(line != "" and not line.contains("{") and not line.contains(": .") and line.ends_with("."), "%s: %s" % [label, line])
	if line.begins_with("There is still something to do") and not _told.has(line):
		_told[line] = true
		print("      " + line)


func _ask(state: Dictionary, label: String, places: PackedStringArray = PLACES) -> int:
	var known: Array = state["place"]["known"]
	var waiting: String = Guide.step(_seen_from(state, "garage"))
	var asked: int = 0
	for place: String in places:
		if place != "garage" and not known.has(place):
			continue
		var there: Dictionary = _seen_from(state, place)
		var step: String = Guide.step(there)
		if not _is_over(there, step) or MAY_LIE.has(waiting):
			continue
		asked += 1
		check(Guide.is_idle(waiting) or (CAN_BE_DONE.get(step, []) as Array).has(waiting), "%s: at the %s it says %s, and %s waits" % [label, place, step, waiting])
		if GuideSites.owns(step):
			for key: String in ["ask", "task", "where"]:
				var line: String = SiteLines.step(there, {}, step, key)
				check(line != "" and not line.contains("{"), "%s at the %s: %s" % [step, place, line])
			if place == "office" and not CAN_BE_DONE.has(step) and str(state["firm"]["office"]["state"]) == "signed":
				equal(GuideSites.targets(there, step), {"kind": "thing", "thing": "calendar"}, "%s: %s at the office points at the calendar" % [label, step])
	return asked


## The same evening with one more thing on it, as the story can bring it on any evening once the clinic has paid.
func _with(state: Dictionary, what: String) -> Dictionary:
	var out: Dictionary = state.duplicate(true)
	var clinic: Dictionary = out["firm"]["clinic"]
	match what:
		"an invoice":
			(clinic["due"] as Array).append({"kind": "job", "cut": 0, "amount": 1000})
		"a mail":
			(clinic["mails"] as Array).append({"id": "eva_ask_again", "day": int(out["firm"]["day"]), "reply": ""})
		"a letter":
			(clinic["letters"] as Array).append({"id": "eva_contract_other", "day": int(out["firm"]["day"])})
		"the page":
			out["firm"]["office"]["page"] = "month"
		"the meter":
			clinic["meter"] = "off"
			clinic["open_tonight"] = true
		"the meter, and an invoice":
			clinic["meter"] = "off"
			clinic["open_tonight"] = false
			(clinic["due"] as Array).append({"kind": "job", "cut": 0, "amount": 1000})
		"the clinic, and Rolf":
			clinic["open_tonight"] = false
			for need: Dictionary in clinic["needs"]:
				need["ok"] = false
			out["firm"]["mill"]["state"] = MillJob.ASKED
		"Rolf":
			out["firm"]["mill"]["state"] = MillJob.ASKED
	return out


func test_nobody_is_sent_home_too_early() -> void:
	var asked: int = 0
	var told: Dictionary = {}
	for choices: Dictionary in [{}, {"apart": "Q", "brings": ["r5_attic"], "plan": "bas", "contract": "visit"}, {"rents": "later"}]:
		var story := Asked.new()
		story.route.merge(choices, true)
		story.play_on(after_chapter_1())
		for step: String in story.states:
			var state: Dictionary = story.states[step]
			asked += _ask(state, step)
			_ask_all(state, step)
			told[step] = true
			if str(state["firm"]["clinic"]["state"]) != "paid":
				continue
			for what: String in ["an invoice", "a mail", "a letter", "the page", "the meter", "the meter, and an invoice", "the clinic, and Rolf", "Rolf"]:
				asked += _ask(_with(state, what), "%s with %s" % [step, what])
				_ask_all(_with(state, what), "%s with %s" % [step, what])
	OutWork.forced = -1
	check(told.size() > 40 and asked > 40, "%d steps, asked %d times" % [told.size(), asked])


## The evening Micke sits under the hood is the end of a stage, and still not the end of the evening.
func test_micke_sits_and_something_waits() -> void:
	var story := Asked.new()
	story.play_on(after_chapter_1())
	var state: Dictionary = _seen_from(story.h.get_state(), "office")
	equal(Guide.step(state), "stage_end", "with nothing left it is the end")
	for what: String in ["an invoice", "a mail", "a letter", "the page", "the meter", "Rolf"]:
		var next: String = Guide.step(_with(state, what))
		check(next in ["waits_elsewhere", "go_mill_out", "ask_again_eva"], "%s waits, and it says %s" % [what, next])
	OutWork.forced = -1


## Whoever starts the evening at the desk is told who stands outside.
func test_who_stands_there() -> void:
	var state: Dictionary = micke_comes().get_state()
	var reply: Dictionary = {"ok": true, "days": 1, "events": [{"type": "rolf_door", "day": state["firm"]["day"]}, {"type": "micke_there", "day": state["firm"]["day"]}]}
	var card: String = "\n".join(DayCard.lines(_seen_from(state, "office"), reply, {}, {}))
	check(card.contains("plastic bag") and card.contains("Micke"), card)
	card = "\n".join(DayCard.lines(_seen_from(state, "garage"), reply, {}, {}))
	check(not card.contains("plastic bag"), "Jocke says it in the garage: " + card)
	OutWork.forced = -1


## The room is rented and has no line: the card says what to do, and where the leaflet is.
func test_the_leaflet_is_in_the_garage() -> void:
	var h: GameHost = offered()
	does(h, GoCommand.new("office"))
	does(h, RentCommand.new())
	equal([Guide.step(h.get_state()), Guide.targets(h.get_state())], ["office_line_out", {"kind": "map", "place": "garage"}], "it is ordered there")
	check(SiteLines.step(h.get_state(), {}, "office_line_out", "where").contains("leaflet"), "and with what")
	OutWork.forced = -1


## Gittan stands by the painted window. The player looked in, went out again and drove to the dentist's.
func test_gittan_waits_by_the_window() -> void:
	var h: GameHost = window_painted()
	does(h, GoCommand.new("office"))
	equal(Guide.step(h.get_state()), "window_there", "she waits")
	for place: String in ["clinic", "garage"]:
		var there: Dictionary = _seen_from(h.get_state(), place)
		var step: String = Guide.step(there)
		equal([step, GuideSites.targets(there, step)], ["waits_elsewhere" if place == "clinic" else "see_window", {"kind": "map", "place": "office"}], "from the " + place)
		for key: String in ["ask", "where"] if place == "clinic" else ["say", "ask"]:
			check(SiteLines.step(there, {}, step, key).contains("Gittan"), "%s: %s" % [place, SiteLines.step(there, {}, step, key)])
	does(h, TalkCommand.new("gittan"))
	check(Guide.is_idle(Guide.step(h.get_state())), "and then it is over: " + Guide.step(h.get_state()))
	OutWork.forced = -1


## A task inside a sentence begins with a small letter, but not when it begins with somebody's name or with PC-1.
func test_a_task_inside_a_sentence() -> void:
	for one: Array in [["Write the invoice to Rolf", "write the invoice to Rolf"], ["Micke can't get in", "Micke can't get in"], ["PC-1 is on another network", "PC-1 is on another network"], ["NAT is off", "NAT is off"],
			["Rolf's saw house gets no orders", "Rolf's saw house gets no orders"], ["", ""]]:
		equal(FriendLines.within(one[0]), one[1], "inside a sentence")


## Every task that begins with a name is known to begin with one. Anybody new in a task is put in FriendLines.NAMES.
func test_the_names_a_task_begins_with() -> void:
	for file: String in ["friend.json", "site_steps.json", "care_steps.json", "care_steps_c2.json"]:
		var found: Array = []
		_tasks(JSON.parse_string(FileAccess.get_file_as_string("res://data/" + file)), "", found)
		check(not found.is_empty(), file + " has tasks")
		for task: String in found:
			var next: String = task.get_slice(" ", 1)
			var is_somebody: bool = next in ["is", "has", "can't", "cannot", "wants", "waits", "gets"] and task.get_slice(" ", 0).left(1) != "{"
			check(not is_somebody or FriendLines.within(task) == task or task.get_slice(" ", 0) in ["Somebody", "Nobody", "Nothing", "Something", "Everything", "It", "That", "This", "The"], "%s: %s" % [file, task])


func _tasks(from: Variant, key: String, found: Array) -> void:
	if from is Dictionary:
		for name_of: String in from:
			_tasks(from[name_of], name_of, found)
	elif from is Array:
		for one: Variant in from:
			_tasks(one, key, found)
	elif from is String and (key == "task" or key.ends_with("_task")) and from != "":
		found.append(from)
