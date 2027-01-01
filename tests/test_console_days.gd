extends "res://tests/case_console.gd"
## The afternoon with the switch from the auction: what Jocke wants next and what the card says, in several orders, with the password and with the
## button, with one of our own, saved and not saved, left half way and gone on with another evening.

const NAMED: Array = ["configure terminal", "hostname " + GIVEN, "end"]
const OUR_WORD := "Nora 5"
const SAVE := "copy running-config startup-config"


func step(h: GameHost) -> String:
	return Guide.step(h.get_state())


func texts(h: GameHost) -> Dictionary:
	return GuideCare.texts(h.get_state(), step(h))


## Everything that is said and shown for the step now, in one. Every hole in it is filled.
func said(h: GameHost) -> String:
	var its: Dictionary = texts(h)
	for key: String in ["say", "ask", "task", "where"]:
		check(str(its[key]) != "", "%s has its %s" % [step(h), key])
	check(not (its["hints"] as Array).is_empty(), step(h) + " has something to answer with")
	var all: String = "\n".join(PackedStringArray(its.values().map(func(one: Variant) -> String: return "\n".join(PackedStringArray(one)) if one is Array else str(one))))
	check(not all.contains("{") and not all.contains("}"), "%s is filled in: %s" % [step(h), all])
	return all


## What stands on the card and what he says by himself. What he answers is not in it.
func shown(h: GameHost) -> String:
	return "%s\n%s" % [spoken(h), texts(h)["note"]]


## The same without the yellow note.
func spoken(h: GameHost) -> String:
	var its: Dictionary = texts(h)
	return "%s\n%s\n%s" % [its["say"], its["task"], its["where"]]


## The host with nobody on the phone and P-O's password in the catalogue, or not.
func with_password(h: GameHost, known: bool) -> GameHost:
	h._sim.firm.auction.password = known
	return h


## What has to be typed to come in, as the note has it: their password after the first line, for as long as it counts.
func way_in_now(h: GameHost) -> Array:
	return ["enable", WORD] if GuideConsole.wants_old_password(h.get_state()) else ["enable"]


func test_the_same_afternoon() -> void:
	var h: GameHost = with_password(at("over"), true)
	equal([h._sim.place, step(h)], ["office", "console_plug"], "they come home to the office with it, and there is its plug")
	check(shown(h).contains("carried in"), "he says that everything is home")
	go(h, "garage")
	equal(step(h), "console_go", "and for whoever goes on home first there is one thing to try")
	check(said(h).contains("carried in"), "with the same news")
	check(Guide.is_idle(step(h)), "nothing waits for it")
	equal(Guide.targets(h.get_state()), {"kind": "map", "place": "office"}, "the way there")
	go(h, "office")
	does(h, PowerPlugCommand.new(K24, true))
	equal(step(h), "console_cable", "the cable")
	said(h)
	does(h, PlugConsoleCommand.new(K24, OFFICE_PC))
	equal(step(h), "console_open", "the password")
	check(said(h).contains("question mark") and str(texts(h)["note"]).contains(WORD), "what to press, and the password on the note")
	sits_down(h)
	type(h, ["enable", WORD])
	equal(step(h), "console_name", "whose it is")
	check(str(texts(h)["note"]).begins_with("enable\n%s\nconfigure terminal\nhostname " % WORD), "what to type stands on the note, with their password")
	check(GuideConsole.where_sitting(h.get_state(), step(h), true).contains("first two lines on the note are done"), "and how far it is done")
	type(h, NAMED)
	equal(step(h), "console_save", "it has a name")
	check(not spoken(h).contains("save") and not spoken(h).contains("copy") and str(texts(h)["ask"]).contains(SAVE), "nobody says that it is not saved before somebody asks: " + spoken(h))
	check(str(texts(h)["note"]).split("\n") == PackedStringArray(["enable", WORD] + NAMED + [SAVE]), "but the note keeps every line that is left to type: " + str(texts(h)["note"]))
	type(h, [SAVE])
	equal(step(h), "console_restart", "and it is saved")
	said(h)
	does(h, PowerPlugCommand.new(K24, false))
	equal([step(h), prompt(h)], ["console_plug", ""], "out, and the window is black")
	check(said(h).contains("again") and not said(h).contains("carried in"), "and in again")
	does(h, PowerPlugCommand.new(K24, true))
	equal([step(h), prompt(h)], ["console_done", GIVEN + ">"], "it still says so")
	check(said(h).contains(GIVEN), "he reads it as well")
	equal(texts(h)["note"], "enable\n" + WORD, "and the way in stays on the note, since it still asks for their password")
	type(h, ["enable", WORD, "configure terminal", "no enable secret"])
	equal(texts(h)["note"], "", "until somebody has taken it away")
	go(h, "garage")
	check(not GuideConsole.owns(step(h)), "and no more is said of it: " + step(h))
	go(h, "office")
	equal(step(h), "console_done", "the same day")
	does(h, EndDayCommand.new())
	for place: String in ["office", "garage"]:
		go(h, place)
		check(not GuideConsole.owns(step(h)), "nor on any other: " + step(h))


## Nobody got the password. The button is the way in, and then there is nothing left of them.
func test_with_the_button() -> void:
	var h: GameHost = with_password(connected(), false)
	equal(step(h), "console_open", "it wants a password")
	check(not said(h).contains("button") and str(texts(h)["note"]) == "enable" and not said(h).contains(WORD), "nobody knows yet that it wants one, so nobody speaks of a button")
	equal(Guide.targets(h.get_state()), {"kind": "device", "device": OFFICE_PC}, "the computer is where to begin")
	does(h, NoteSeenCommand.new(Console.ASKED))
	check(said(h).contains("button") and str(texts(h)["note"]) == "" and not said(h).contains(WORD), "it has asked, nobody has it, and the button is spoken of")
	for sitting: bool in [false, true]:
		check(GuideConsole.where_sitting(h.get_state(), step(h), sitting).contains("button"), "also to whoever sits there")
	equal(Guide.targets(h.get_state())["thing"], "k24_button", "and pointed at")
	does(h, EmptyDeviceCommand.new(K24))
	equal(step(h), "console_name", "empty")
	check(said(h).contains("K24") and not said(h).contains("DYGNET"), "it does not say their name any more")
	sits_down(h)
	equal(str(texts(h)["note"]).split("\n")[1], "configure terminal", "nothing asks for a password")
	type(h, way_in_now(h) + NAMED + [SAVE])
	replug(h)
	equal([step(h), box(h)["called"], texts(h)["note"]], ["console_done", GIVEN, ""], "the same end")


## Whoever forgets to save finds the old name again, and is told why only if they ask.
func test_not_saved() -> void:
	for by_button: bool in [false, true]:
		var h: GameHost = with_password(emptied() if by_button else opened_up(), not by_button)
		var old: String = "K24" if by_button else "DYGNET"
		sits_down(h)
		check(not str(texts(h)["task"]).contains("again"), "the first time it is only asked for")
		type(h, way_in_now(h) + NAMED)
		replug(h)
		equal([step(h), prompt(h)], ["console_name", old + ">"], "it has forgotten")
		equal(texts(h)["task"], "The switch says %s again. Give it our name once more" % old, "the card says what can be seen before it asks")
		check(spoken(h).contains(old + " again") and not spoken(h).contains("save") and not spoken(h).contains("copy"), "what it says, and not why: " + spoken(h))
		check(str(texts(h)["ask"]).contains("saved") and (texts(h)["hints"] as Array)[0] == texts(h)["ask"] and said(h).contains(SAVE), "whoever asks is told")
		equal(str(texts(h)["note"]).split("\n").slice(0, 2), PackedStringArray(["enable", "configure terminal"] if by_button else ["enable", WORD]), "the way in stands first on the note")
		type(h, way_in_now(h) + NAMED + [SAVE, "reload", "y"])
		equal(step(h), "console_done", "told to restart is as good as the plug")


## Saved, and then given another name: nobody says that what it is called now is saved, and it is not sent back for the cable.
func test_another_name_after_it_was_saved() -> void:
	for loose: bool in [false, true]:
		var h: GameHost = with_password(opened_up(), true)
		does(h, SetNameCommand.new(K24, GIVEN))
		does(h, SaveSettingsCommand.new(K24))
		equal(step(h), "console_restart", "saved")
		does(h, SetNameCommand.new(K24, "Siv"))
		if loose:
			does(h, PlugConsoleCommand.new(K24, ""))
		equal(step(h), "console_save", "this name is not")
		check(said(h).contains("Siv") and not said(h).contains(GIVEN) and not spoken(h).contains("saved"), "nobody says that it is: " + spoken(h))
		if not loose:
			does(h, SaveSettingsCommand.new(K24))
			equal(step(h), "console_restart", "now it is")
		replug(h)
		equal([step(h), box(h)["called"]], ["console_done", GIVEN if loose else "Siv"], "and it comes back with what was saved")
		check(said(h).contains(str(box(h)["called"])), "which is the name he reads")


## The card of somebody who already sits there does not send them there, and at the open window it only says what is wanted.
func test_the_card_from_the_chair() -> void:
	var h: GameHost = with_password(connected(), true)
	for command: NetCommand in [null, OpenConsoleCommand.new(K24, WORD)]:
		if command != null:
			does(h, command)
		var closed: String = GuideConsole.where_sitting(h.get_state(), step(h), false)
		var typing: String = GuideConsole.where_sitting(h.get_state(), step(h), true)
		check(str(texts(h)["where"]).begins_with("Sit down") and str(texts(h)["where"]).contains("Terminal"), step(h) + ": the way there")
		check(closed.begins_with("Click Terminal"), "%s: %s" % [step(h), closed])
		check(typing != "" and not typing.contains("Terminal") and not typing.contains("Sit down"), "%s: %s" % [step(h), typing])
	does(h, SetNameCommand.new(K24, GIVEN))
	check(GuideConsole.where_sitting(h.get_state(), step(h), true).contains("on the note"), "the rest of the note before the plug")
	equal(GuideConsole.where_sitting(h.get_state(), step(h), false), "", "and with the window shut only the plug")
	does(h, SaveSettingsCommand.new(K24))
	equal([step(h), GuideConsole.where_sitting(h.get_state(), step(h), true), GuideConsole.where_sitting(h.get_state(), "quiet_office", true)], ["console_restart", "", ""], "what is done standing has only its own words")


## What it is decides, not the order. All orders of what can be done in any order lead to the same end, and what the player did is never asked for again.
func test_every_order() -> void:
	var before: Dictionary = {"plug": PowerPlugCommand.new(K24, true), "cable": PlugConsoleCommand.new(K24, OFFICE_PC)}
	for first: String in before:
		for in_by: String in ["word", "button"]:
			for loose: bool in [false, true]:
				var label: String = "%s first, in by the %s, cable %s" % [first, in_by, "out at the end" if loose else "in"]
				var h: GameHost = with_password(counter(), in_by == "word")
				does(h, before[first])
				equal(step(h), "console_cable" if first == "plug" else "console_plug", label)
				if in_by == "button" and first == "plug":
					does(h, EmptyDeviceCommand.new(K24))  # before the cable
					equal(step(h), "console_cable", label + ": there is still nothing to type on")
				does(h, before["cable" if first == "plug" else "plug"])
				if in_by == "word":
					does(h, OpenConsoleCommand.new(K24, WORD))
				elif first == "cable":
					does(h, EmptyDeviceCommand.new(K24))
				does(h, SaveSettingsCommand.new(K24))  # saving what is not ours yet leads nowhere
				equal(step(h), "console_name", label)
				does(h, SetNameCommand.new(K24, "dygnet"))
				equal(step(h), "console_name", label + ": their name in small letters is still theirs")
				does(h, SetNameCommand.new(K24, GIVEN))
				does(h, SaveSettingsCommand.new(K24))
				if loose:
					does(h, PlugConsoleCommand.new(K24, ""))
				equal(step(h), "console_restart", label)
				does(h, PowerPlugCommand.new(K24, false))
				equal(step(h), "console_plug", label)
				does(h, PowerPlugCommand.new(K24, true))
				equal([step(h), box(h)["called"]], ["console_done", GIVEN], label)


## The same with a password of our own: given before the name, between, or after it was saved. Whoever types what stands on the note comes to the end, and
## so does whoever has forgotten the word, by the button that the card tells of.
func test_every_order_with_a_password_of_our_own() -> void:
	var does_it: Dictionary[String, String] = {"secret": "enable secret " + OUR_WORD, "name": "hostname " + GIVEN, "save": "do " + SAVE}
	var lost_it: int = 0
	for order: Array in [["secret", "name", "save"], ["secret", "save", "name"], ["name", "secret", "save"], ["name", "save", "secret"], ["save", "secret", "name"], ["save", "name", "secret"]]:
		for by_button: bool in [false, true]:
			for forgets: bool in [false, true]:
				var label: String = "%s, by the button: %s, forgets it: %s" % [order, by_button, forgets]
				var h: GameHost = with_password(emptied() if by_button else connected(), not by_button)
				sits_down(h)
				type(h, (["enable"] if by_button else ["enable", WORD]) + ["configure terminal"])
				for one: String in order:
					equal(type(h, [does_it[one]]).filter(func(line: String) -> bool: return line.begins_with("%")), [] as Array[String], "%s: %s is taken" % [label, one])
				type(h, ["end", "exit"])
				var kept: bool = order.find("secret") < order.find("save")
				equal(box(h)["console"], "asks", label + ": it asks for ours")
				replug(h)
				equal(box(h)["console"], "asks" if kept or not by_button else "", label + ": and after the plug for what was saved")
				equal(GuideConsole.wants_old_password(h.get_state()), not kept and not by_button, label + ": ours or theirs")
				lost_it += int(_to_the_end(h, forgets, label))
	equal(lost_it, 2, "the button is needed only where our password was saved and the name was not, with their password and without it")


## Does what the card and the note say until nothing more is wanted. Returns whether the button had to be used.
func _to_the_end(h: GameHost, forgets: bool, label: String) -> bool:
	var pressed: bool = false
	for _round: int in 6:
		var now: String = step(h)
		if now == "console_done":
			equal(Console.is_ours(str(box(h)["called"])), true, label + ": the end, with a name of ours")
			var asks_for_ours: bool = box(h)["console"] == "asks" and not GuideConsole.wants_old_password(h.get_state())
			equal([str(texts(h)["where"]).contains("button"), str(texts(h)["ask"]).contains("button")], [asks_for_ours, asks_for_ours], label + ": the way in for whoever has forgotten ours is told of here too")
			return pressed
		if now == "console_restart":
			replug(h)
			continue
		check(now in ["console_name", "console_save"], "%s: %s" % [label, now])
		var is_ours: bool = box(h)["console"] == "asks" and not GuideConsole.wants_old_password(h.get_state())
		for said_by: String in [str(texts(h)["ask"]), GuideConsole.where_sitting(h.get_state(), now, true)]:
			equal(said_by.contains("button"), is_ours, "%s: the button is told of when ours is asked for: %s" % [label, said_by])
		if is_ours and forgets:
			does(h, EmptyDeviceCommand.new(K24))
			pressed = true
			continue
		sits_down(h)
		for line: String in str(texts(h)["note"]).split("\n"):
			var answer: Array[String] = type(h, [line])
			if prompt(h) == "Password: " and is_ours:
				answer = type(h, [OUR_WORD])
			check(not answer.any(func(one: String) -> bool: return one.begins_with("%")), "%s: '%s' on the note works: %s" % [label, line, answer])
	check(false, label + ": it never ends, at " + step(h))
	return pressed


## Left at any point, and gone on with on another evening, also out of a save.
func test_left_half_way() -> void:
	var does_it: Array[Callable] = [
		func(h: GameHost) -> void: does(h, PowerPlugCommand.new(K24, true)),
		func(h: GameHost) -> void: does(h, PlugConsoleCommand.new(K24, OFFICE_PC)),
		func(h: GameHost) -> void: does(h, OpenConsoleCommand.new(K24, WORD)),
		func(h: GameHost) -> void: does(h, SetNameCommand.new(K24, GIVEN)),
		func(h: GameHost) -> void: does(h, SaveSettingsCommand.new(K24)),
		func(h: GameHost) -> void: replug(h),
	]
	var steps: Array = ["console_plug", "console_cable", "console_open", "console_name", "console_save", "console_restart"]
	for stop: int in does_it.size():
		var h: GameHost = with_password(counter(), true)
		for index: int in stop:
			does_it[index].call(h)
		equal(step(h), steps[stop], "left at this")
		var told: Dictionary = EndDayCommand.rest(h._sim, h.get_state())
		equal([told["idle"], told["waits"]], [true, false], "%s: going home is as if it were not there" % steps[stop])
		does(h, EndDayCommand.new())
		h = reloaded(h)
		for _evening: int in 40:
			go(h, "garage")
			if step(h) == "console_go":
				break
			check(not GuideConsole.owns(step(h)), "in the garage it is only offered")
			does(h, EndDayCommand.new())
		equal(step(h), "console_go", "%s: offered again on a quiet evening" % steps[stop])
		check(not said(h).contains("carried in"), "and not as if they came home today")
		go(h, "office")
		equal(step(h), steps[stop], "it stands there as it was left")
		for index: int in range(stop, does_it.size()):
			does_it[index].call(h)
		equal(step(h), "console_done", "%s: and gets done" % steps[stop])


## The evenings after it are the same evenings, with the switch left as it came and without any such switch.
func test_no_evening_waits_for_it() -> void:
	var calendars: Array = []
	for console: int in [0, 1]:
		Console.forced = console
		var h: GameHost = at("over")
		var days: Array = []
		for _evening: int in 12:
			var reply: Dictionary = does(h, EndDayCommand.new())
			go(h, "garage")
			days.append([reply["day"], (reply["events"] as Array).map(func(event: Dictionary) -> String: return str(event["type"]))])
		calendars.append(days)
	equal(calendars[1], calendars[0], "the way home leads to the same days")
	Console.forced = 1


## Somebody who needs us goes first, wherever the player is.
func test_others_go_first() -> void:
	var state: Dictionary = opened_up().get_state()
	equal(GuideConsole.step(state), "console_name", "in the middle of it")
	for other: String in ["go_clinic_broken", "trouble", "zeb_rings", "month_page", "phone_eva", "lamp_red"]:
		check(not GuideConsole.goes_before(state, other), "not before " + other)
	for other: String in ["quiet_office", "auction_after", "errands_left", "waits_elsewhere"]:
		check(GuideConsole.goes_before(state, other), "before " + other)
	var untouched: Dictionary = counter().get_state()
	check(not GuideConsole.goes_before(untouched, "errands_left") and GuideConsole.goes_before(untouched, "quiet_office"), "nobody has begun with it, and then what hangs there goes first")
	var home: GameHost = at("over")
	go(home, "garage")
	for other: String in ["wait_salary", "wait_eva", "month_red", "errands_left"]:
		check(not GuideConsole.goes_before(home.get_state(), other), "at home not before " + other)
	go(home, "garage")
	var over: Dictionary = home.get_state()
	over["firm"]["rest"] = {"over": true}
	check(GuideConsole.goes_before(over, "quiet_garage"), "it is there on the evenings after the end as well")
	over["firm"]["months"][-1]["day"] = over["firm"]["day"]
	check(not GuideConsole.goes_before(over, "quiet_garage"), "but on the evening the story ends that is said")


func test_nothing_of_it_while_it_is_off() -> void:
	Console.forced = 0
	var h: GameHost = at("over")
	equal(step(h), "auction_after", "the evening is over as before")
	for id: String in GuideConsole.STEPS:
		equal(GuideCare.note_of(h.get_state(), id), "", "no note at " + id)
	Console.forced = 1
	equal(GuideCare.note_of(connected().get_state(), "console_open"), "command_line", "and one with it")
	check(FileAccess.file_exists("res://data/notes/command_line.json"), "which is there")


func test_the_words_are_all_there() -> void:
	equal((GuideConsole.file()["steps"] as Dictionary).keys(), Array(GuideConsole.STEPS), "words for every step, and no others")
	var others: Array = Array(Guide.STEPS + GuideSites.STEPS + MillGuide.STEPS + GuideErrands.STEPS + GuideZeb.STEPS + GuideCare.STEPS + GuideCareC2.STEPS + GuideCareC3.STEPS + GuideAuction.STEPS)
	for id: String in GuideConsole.STEPS:
		check(GuideCare.owns(id) and not others.has(id), id + " is asked for, and is nobody else's")
		equal(GuideCare.is_idle(id), GuideConsole.IDLE.has(id), id)
		check(GuideCare.place_of(id) >= GuideCare.STEPS.size() + GuideCareC2.STEPS.size() + GuideCareC3.STEPS.size(), id + " comes after the others")


## The name on the note is one the switch takes, whatever the firm is called.
func test_the_name_on_the_note() -> void:
	var h: GameHost = opened_up()
	for pair: Array in [["Kabel & Kaffe", "Kabel-Kaffe"], ["Nät och Ström", "Nat-och-Strom"], ["112 IT", "IT"], ["&&&", "Office"], ["", "Office"], ["Dygnet", "Office"], ["A very long name for a firm", "A-very-long-name-for"]]:
		var state: Dictionary = h.get_state()
		state["firm"]["name"] = pair[0]
		equal(GuideConsole.suggested(state), pair[1], "'%s'" % pair[0])
		check(Console.is_name(GuideConsole.suggested(state)), "it can be typed")
