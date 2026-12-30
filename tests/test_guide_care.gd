extends "res://tests/story_care.gd"
## The guide on the five evenings of the clinic's autumn. Somebody who follows it gets to the end whatever they choose, is never sent in a
## circle, never meets an evening with nothing in it, and comes back on the day the calendar said. Saved and loaded at every step.

const Calendar := preload("res://ui/sheets/calendar_sheet.gd")


## The box is right and the front row has not asked it again: tests/story_care.gd knows how to do the rest.
func _act_papers(step: String) -> void:
	if step == "paper_school" and let_one_ask(h):
		_write("  DO      one of the computers in the front row asks again")
		return
	super(step)


## As in tests/story_care.gd, with somebody who can do that.
func _story(from: int, changes: Dictionary, until: int = 5) -> RefCounted:
	var story: RefCounted = (get_script() as GDScript).new()
	(story.plan as Dictionary).merge(changes, true)
	story.plan["until"] = until
	var begins: GameHost = at(from)
	if bool(changes.get("visit", false)):
		begins._sim.firm.clinic.contract = "visit"
	story.follow(begins)
	for problem: String in story.problems + story.failures:
		check(false, "%s: %s" % [str(changes), problem])
	return story


## The clinic's own work, from the first ring to the last invoice, with a save at each step.
func test_all_five_evenings_saved_at_every_step() -> void:
	var story: RefCounted = (get_script() as GDScript).new()
	story.reloads = true
	var begins: GameHost = at(1)
	begins._sim.firm.clinic.contract = "visit"
	story.follow(begins)
	for problem: String in story.problems + story.failures:
		check(false, problem)
	for step_id: String in ["care_phone", "go_clinic_xray", "xray_rule", "xray_try", "xray_no_way_back", "xray_served", "xray_bill", "care_home", "log_read", "log_do", "copy_mail", "copy_look", "copy_make",
			"copy_first", "copy_back", "copy_label", "copy_bill", "alone_ask", "alone_parts", "alone_make", "alone_too_much", "alone_show", "alone_bill", "papers", "papers_left", "paper_school", "paper_mill", "paper_tomas", "papers_done"]:
		check((story.steps as PackedStringArray).has(step_id), "it comes to " + step_id)


func test_stellan_drives_there_himself() -> void:
	var story: RefCounted = _story(1, {"stellan": "drive"}, 1)
	check((story.steps as PackedStringArray).has("xray_drives"), "Eva is told")


## Done at once and without asking anybody: nobody is sent back to say what is over.
func test_a_job_that_was_done_another_way_is_done() -> void:
	var h: GameHost = at(1)
	does(h, AnswerPhoneCommand.new("come"))
	drive_to_clinic(h)
	equal(Guide.step(h.get_state()), "xray_rule", "nothing is open yet")
	give_gateway(h, str(device(h, "k_treat")["gateway"]))
	let_in(h)
	equal(Guide.step(h.get_state()), "xray_try", "the gateway was seen to before anybody complained")
	does(h, AskStellanCommand.new("try"))
	equal(Guide.step(h.get_state()), "xray_served", "Eva")
	go(h, "garage")
	check(Guide.is_idle(Guide.step(h.get_state())), "whoever drives away without telling Eva is not sent back: %s" % Guide.step(h.get_state()))


func test_another_port_is_a_way_in() -> void:
	var h: GameHost = at(1)
	does(h, AnswerPhoneCommand.new("come"))
	drive_to_clinic(h)
	var last: String = _through_the_first(h, 15900)
	does(h, AddRuleCommand.new(last, rule(15900 if last == way_in(h)[0] else 5900, address(h, "k_xray"), {"to_port": 5900})))
	equal(Guide.step(h.get_state()), "xray_port", "he has to be told")
	check(str(GuideCare.texts(h.get_state(), "xray_port")["where"]).contains("15900"), "which one")
	does(h, AskStellanCommand.new("port"))
	check(Guide.step(h.get_state()) in ["xray_try", "xray_no_way_back"], "and now he can try: " + Guide.step(h.get_state()))


## What is wrong with the rule is said, and not only that something is.
func test_a_rule_that_does_not_do() -> void:
	var h: GameHost = at(1)
	does(h, AnswerPhoneCommand.new("come"))
	drive_to_clinic(h)
	var last: String = _through_the_first(h, 5900)
	for pair: Array in [["astray", {"from": "any"}, address(h, "k_treat")], ["source", {"from": "192.0.2.44"}, address(h, "k_xray")]]:
		var rule_id: int = int(does(h, AddRuleCommand.new(last, rule(5900, str(pair[2]), pair[1])))["rule_id"])
		equal(GuideCare.variants(h.get_state(), "xray_rule")[0], pair[0], "what is wrong")
		var words: Dictionary = GuideCare.texts(h.get_state(), "xray_rule")
		check(str(words["where"]).contains(str(pair[2]) if pair[0] == "astray" else "192.0.2.44"), str(words["where"]))
		does(h, RemoveRuleCommand.new(last, rule_id))


## The rule on the second router and none on the first: it is said where the rule is, and that he never gets there.
func test_the_rule_on_the_wrong_router() -> void:
	var h: GameHost = at(1)
	does(h, AnswerPhoneCommand.new("come"))
	drive_to_clinic(h)
	var way: Array[String] = way_in(h)
	equal(way.size(), 2, "this clinic has two in a row")
	does(h, AddRuleCommand.new(way[1], rule(5900, address(h, "k_xray"))))
	equal(GuideCare.variants(h.get_state(), "xray_rule")[0], "wrong", "what is wrong")
	var said: String = str(GuideCare.texts(h.get_state(), "xray_rule")["say"])
	check(not said.contains("{") and said.contains("the clinic's own router"), said)


## The clinic has two routers in a row in some games and one in others. This opens the first of two on to the second. Returns the one that is
## next to the X-ray computer.
func _through_the_first(h: GameHost, port: int) -> String:
	var way: Array[String] = way_in(h)
	if way.size() > 1:
		does(h, AddRuleCommand.new(way[0], rule(port, str(device(h, way[1])["wan"]["ip"]), {"to_port": 5900})))
	return way[-1]


func test_the_way_in_from_the_street_is_closed_too() -> void:
	var h: GameHost = at(4)
	does(h, ReplyMailCommand.new("eva_alone", "yes"))
	var order_id: int = int(does(h, OrderItemCommand.new("r5w", "clinic"))["order_id"])
	while str(h._sim.firm.order_info(order_id)["state"]) != "arrived":
		end_day(h)
	drive_to_clinic(h)
	equal(Guide.step(h.get_state()), "alone_make", "to begin with")
	does(h, PlaceDeviceCommand.new(order_id))
	var way: Array[String] = way_in(h)
	if way.size() > 1:
		does(h, AddRuleCommand.new(way[0], rule(104, str(device(h, way[1])["wan"]["ip"]))))
	does(h, AddRuleCommand.new(way[-1], rule(104, "192.168.1.21")))
	wall(h)
	check(not (c(h)["street"] as Array).is_empty(), "anybody on the internet gets to the pictures")
	equal(Guide.step(h.get_state()), "alone_street", "from the street")
	equal(Guide.targets(h.get_state()), {"kind": "device", "device": way[0]}, "where the way in begins")
	for one: Dictionary in (device(h, way[0])["rules"] as Array).duplicate():
		if int(one["port"]) == 104:
			does(h, RemoveRuleCommand.new(way[0], int(one["id"])))
	equal(Guide.step(h.get_state()), "alone_show", "closed")


## Every evening left alone for a while: nothing breaks, the same work waits, and the save loads.
func test_an_evening_can_be_left_for_later() -> void:
	for evening: int in [1, 2, 3, 4]:
		var h: GameHost = at(evening)
		var step_id: String = Guide.step(h.get_state())
		check(GuideCare.owns(step_id) and not Guide.is_idle(step_id), "evening %d has something in it: %s" % [evening, step_id])
		for _time: int in 3:
			var said: Dictionary = firm(h)["rest"]
			rest(h)
			equal(int(firm(h)["day"]), int(said["day"]), "evening %d: the calendar" % evening)
			reloaded(h)
			equal(care_of(h).stage, EVENINGS[evening], "the next evening waits")
			check(not Guide.is_idle(Guide.step(h.get_state())), "evening %d is still there: %s" % [evening, Guide.step(h.get_state())])


func test_whoever_is_in_the_office_hears_where_it_waits() -> void:
	for evening: int in [1, 2, 3, 4]:
		var h: GameHost = at(evening)
		go(h, "office")
		equal(Guide.step(h.get_state()), "waits_elsewhere", "evening %d" % evening)
		check(GuideCare.waits(GuideSites.waiting_elsewhere(h.get_state())) != "", "and in which words: " + GuideSites.waiting_elsewhere(h.get_state()))


## Every step and every set of words of it can be filled in: no hole is left in any of them.
func test_no_line_has_a_hole_in_it() -> void:
	var known: Dictionary = {}
	for evening: int in [1, 2, 3, 4, 5]:
		var h: GameHost = at(evening)
		for step_id: String in GuideCare.STEPS:
			for key: String in GuideCare.values(h.get_state(), step_id):
				known[step_id + "/" + key] = true
	var hole := RegEx.create_from_string("\\{([a-z_0-9]+)\\}")
	for step_id: String in GuideCare.STEPS:
		check((GuideCare.file()["steps"] as Dictionary).has(step_id), "words for " + step_id)
		for key: String in GuideCare.file()["steps"][step_id]:
			# These are put into the other words, filled in already.
			if key.begins_with("plain_"):
				continue
			for text: Variant in ([GuideCare.file()["steps"][step_id][key]] if not GuideCare.file()["steps"][step_id][key] is Array else GuideCare.file()["steps"][step_id][key]):
				for found: RegExMatch in hole.search_all(str(text)):
					if not (step_id == "papers_sent" and found.get_string(1) in ["place", "go_date"]):
						check(known.has(step_id + "/" + found.get_string(1)), "%s.%s has {%s}, which nobody fills in" % [step_id, key, found.get_string(1)])
	for step_id: String in GuideCare.file()["steps"]:
		check(GuideCare.STEPS.has(step_id), "a step nobody comes to: " + step_id)


## The school's own work can be in any stage while the clinic's goes on. The guide says the same after loading, and still has something to say.
func test_the_guide_after_loading_whatever_the_school_is_in() -> void:
	for evening: int in [1, 2, 3, 4, 5]:
		for stage: String in Care.SCHOOL_CAN_BE:
			var what: String = "evening %d, the school in %s" % [evening, stage]
			var h: GameHost = at(evening, "nobody" if stage in ["daytime", "note"] else "dragan")
			var job: SchoolJob = h._sim.firm.school
			job.come_to(stage, int(firm(h)["day"]))
			if stage == "planned":
				job.go_day = SchoolDay.next_school_day(job.day)
				job.self_goes = false
			elif stage == "rings":
				h._sim.firm.staff.stuck = "what"
			var before: String = Guide.step(h.get_state())
			var after: GameHost = host(7)
			if not after.load_save(JSON.parse_string(JSON.stringify(h.to_save())) as Dictionary):
				check(false, what + ": the save does not load")
				continue
			equal(Guide.step(after.get_state()), before, what + ": the same step after loading")
			check(before != "", what + ": there is a step")


## The pupil's joke left alone for a week, saved each evening: it stays one paper, and the guide still points at it.
func test_the_last_evening_left_for_a_week() -> void:
	var h: GameHost = at(5)
	for night: int in 7:
		end_day(h)
		var after: GameHost = host(7)
		if not after.load_save(JSON.parse_string(JSON.stringify(h.to_save())) as Dictionary):
			check(false, "the save after %d nights does not load" % (night + 1))
			return
		h = after
		check(GuideCare.open_papers(h.get_state()).has("care_school"), "the paper hangs there after %d nights" % (night + 1))
		check(not Guide.is_idle(Guide.step(h.get_state())), "and the guide has it: " + Guide.step(h.get_state()))


## The box hands out what it did before, and the front row still has nothing. The guide points at one of those computers and says what to do there, and any
## other way of getting them on the internet does as well.
func test_the_front_row_has_to_ask_again() -> void:
	for typed: bool in [false, true]:
		var evening: GameHost = at(5)
		go(evening, "school")
		equal(Guide.targets(evening.get_state()), {"kind": "device", "device": "s_box"}, "first the box")
		does(evening, SetDhcpCommand.new("s_box", true, c(evening)["school"]["before_first"], c(evening)["school"]["before_last"]))
		equal(Guide.step(evening.get_state()), "paper_school", "the same paper")
		equal(GuideCare.variants(evening.get_state(), "paper_school")[0], "renew", "what is left of it")
		equal(Guide.targets(evening.get_state()), {"kind": "device", "device": "s_pc01"}, "then one of the computers")
		var words: Dictionary = GuideCare.texts(evening.get_state(), "paper_school")
		check(str(words["where"]).contains("marked 1, 2, 3 or 4") and words.values().all(func(text: Variant) -> bool: return not (text if text is String else "".join(PackedStringArray(text as Array))).contains("{")), str(words))
		equal(words["note"], "", "nothing to type in")
		if typed:
			for at_pc: int in 4:
				does(evening, SetPcAddressCommand.new("s_pc%02d" % (at_pc + 1), "192.168.10.%d" % (210 + at_pc), "255.255.255.0", "192.168.10.1", "198.51.100.53"))
		else:
			let_one_ask(evening)
		check(bool(firm(evening)["school"]["mended"]), "all sixteen are on the internet")
		equal(GuideCare.variants(evening.get_state(), "paper_school"), ["again"], "and the page is left")


## Birgitta was asked to do without her things first, as the card says. What is left of the job is still told, and she is only told once that it is over.
func test_shutting_in_while_birgitta_waits() -> void:
	var h: GameHost = at(4)
	does(h, ReplyMailCommand.new("eva_alone", "yes"))
	var order_id: int = int(does(h, OrderItemCommand.new("r5w", "clinic"))["order_id"])
	while str(h._sim.firm.order_info(order_id)["state"]) != "arrived":
		end_day(h)
	drive_to_clinic(h)
	_card_says_tell_her(h, ["box"], true)
	does(h, AskPauseCommand.new(true))
	equal(Guide.step(h.get_state()), "alone_make", "nothing has been done, so there is nothing to tell her")
	_card_says_tell_her(h, ["box_paused", "box"], false)
	check(not _can_tell_her(h), "nor does it stand among the lines")
	does(h, PlaceDeviceCommand.new(order_id))
	_card_says_tell_her(h, ["paused"], false)
	wall(h)
	var id: int = int(does(h, AddRuleCommand.new("k_r5", rule(5900, "192.168.77.20")))["rule_id"])
	equal(Guide.step(h.get_state()), "alone_too_little", "one port too many, and she has her things back")
	does(h, RemoveRuleCommand.new("k_r5", id))
	equal(Guide.step(h.get_state()), "alone_show", "shut in")
	var card: String = h._sim.peer_of("k_card/eth0")
	unplug(h, "k_card/eth0")
	var said: Array = say(h, "birgitta", "alone/you_finished")["text"]
	equal([said[-1], bool(firm(h)["clinic"]["pause"])], [Care.words()["birgitta"]["alone"]["not_yet"]["end"], true], "she does not tick off a card machine that is dead: %s" % [said])
	cable(h, "k_card/eth0", card)
	said = say(h, "birgitta", "alone/you_finished")["text"]
	check(str(said[-1]).contains("ticked everything"), str(said))
	equal([bool(firm(h)["clinic"]["pause"]), GuideCare.step(h.get_state())], [false, "care_home"], "and then it is over")
	check(not _can_tell_her(h), "it is told once")
	does(h, AddRuleCommand.new("k_r5", rule(5900, "192.168.77.20")))
	equal(Guide.step(h.get_state()), "alone_too_little", "and not when it is opened again the same evening")
	check(_can_tell_her(h), "then there is something to tell her again")


## Her old letter said a new date every week, long after the job was done.
func test_the_date_in_evas_letter_stands_still() -> void:
	var h: GameHost = at(4)
	var promised: String = str(GameDate.of(int(firm(h)["clinic"]["next_open"]))["text"])
	var answered_on: int = int(firm(h)["day"])
	does(h, ReplyMailCommand.new("eva_alone", "yes"))
	for turn: int in 3:
		var raw: Dictionary = Array(firm(h)["care"]["mails"]).filter(func(one: Dictionary) -> bool: return str(one["id"]) == "eva_alone")[0]
		var both: Array[Dictionary] = CareLines.mail(h.get_state(), raw)
		check(str(both[0]["sent"]["text"]).contains(promised), "what we wrote, %d: %s" % [turn, both[0]["sent"]["text"]])
		check(" ".join(PackedStringArray(both[1]["lines"] as Array)).contains(promised), "what she wrote, %d: %s" % [turn, both[1]["lines"]])
		if turn == 0:
			# As in a save from before the date was kept.
			(care_of(h).mail("eva_alone")["values"] as Dictionary).erase("date")
			h = reloaded(h)
		h._sim.firm.day += 7
	check(int(firm(h)["day"]) > answered_on + 14, "weeks have gone")


## The day Eva was promised stands on the wall, goes with the parts when they come later, and is rubbed out when the job is done.
func test_the_day_eva_was_promised_is_in_the_calendar() -> void:
	var h: GameHost = at(4)
	equal(_clinic_days(h), [], "nothing before she has her answer")
	var promised: int = int(firm(h)["clinic"]["next_open"])
	does(h, ReplyMailCommand.new("eva_alone", "yes"))
	equal(_clinic_days(h), [promised], "the day in the letter")
	var order_id: int = int(does(h, OrderItemCommand.new("r5w", "clinic"))["order_id"])
	var comes: int = OutWork.open_day_from(h._sim.firm, maxi(int(h._sim.firm.order_info(order_id)["arrive_day"]), int(firm(h)["day"]) + 1))
	equal(_clinic_days(h), [comes], "not before what is needed there")
	h = reloaded(h)
	equal(_clinic_days(h), [comes], "the same after loading")
	while int(firm(h)["day"]) < comes:
		end_day(h)
	equal(_clinic_days(h), [comes], "it stands there on the day itself")
	care_of(h).done["alone"] = comes
	equal(Care.visit_day(h._sim.firm), -1, "and not when it is done")


## The copy: there is a day to wait for from when the disk is ordered.
func test_the_day_the_disk_is_there_is_in_the_calendar() -> void:
	var h: GameHost = at(3)
	equal(_clinic_days(h), [], "nobody has agreed on anything")
	care_of(h).agreed = "disk1"
	equal(Care.visit_day(h._sim.firm), -1, "nothing is ordered")
	var order_id: int = int(does(h, OrderItemCommand.new("disk_usb", "clinic"))["order_id"])
	var comes: int = OutWork.open_day_from(h._sim.firm, maxi(int(h._sim.firm.order_info(order_id)["arrive_day"]), int(firm(h)["day"]) + 1))
	equal(_clinic_days(h), [comes], "the day it is there")
	while int(firm(h)["day"]) < comes:
		end_day(h)
	equal(_clinic_days(h), [comes], "and on that day")


## The days from today on with "to the clinic" on them.
func _clinic_days(h: GameHost) -> Array:
	var notes: Dictionary = Calendar.notes_of(firm(h))
	return notes.keys().filter(func(day: int) -> bool: return day >= int(firm(h)["day"]) and (notes[day] as PackedStringArray).has("to the clinic"))


## The card only asks for what has not been done: she has put her things down, or she has not.
func _card_says_tell_her(h: GameHost, which: Array, wanted: bool) -> void:
	var state: Dictionary = h.get_state()
	equal(Array(GuideCare.variants(state, "alone_make")), which, "what holds")
	var card: String = str(GuideCare.texts(state, "alone_make")["where"])
	equal(card.contains("Tell Birgitta"), wanted, card)
	equal(card.contains("Unpack it."), which.has("box"), card)


## The last way in is closed while the page is open: the step is still asked about, and there is nobody left to name.
func test_nobody_gets_in_any_more_and_the_step_is_still_asked_about() -> void:
	var state: Dictionary = at(4).get_state().duplicate(true)
	state["firm"]["care"]["gets_at"] = []
	equal(GuideCare._who_gets_in(state), {}, "nobody")
	equal(GuideCare.variants(state, "alone_too_little"), ["shut"], "it has words of its own")
	var said: Dictionary = GuideCare.texts(state, "alone_too_little")
	for key: String in GuideCare.PARTS:
		check(str(said[key]) != "" and not str(said[key]).contains("{") and not str(said[key]).contains(": ."), "%s: %s" % [key, said[key]])


## Cables were pulled first and Birgitta was asked afterwards. What was off already when she was asked has to come back too.
func test_what_went_off_before_she_was_asked_is_not_ticked() -> void:
	var h: GameHost = at(4)
	does(h, ReplyMailCommand.new("eva_alone", "yes"))
	var order_id: int = int(does(h, OrderItemCommand.new("r5w", "clinic"))["order_id"])
	while str(h._sim.firm.order_info(order_id)["state"]) != "arrived":
		end_day(h)
	drive_to_clinic(h)
	var socket: String = h._sim.peer_of("k_rec/eth0")
	unplug(h, "k_rec/eth0")
	does(h, AskPauseCommand.new(true))
	check(not h._sim.firm.clinic.had.has("journal"), "the records were gone when she was asked")
	does(h, PlaceDeviceCommand.new(order_id))
	wall(h)
	check(bool(c(h)["pictures_work"]) and (c(h)["gets_at"] as Array).is_empty(), "the X-ray computer is shut in")
	var not_yet: Dictionary = SiteTalk.at("birgitta/not_yet")
	var said: Array = say(h, "birgitta", "alone/you_finished")["text"]
	check(str(said[0]).contains(not_yet["journal"]) and str(said[0]).contains(not_yet["rec_out"]), "she says what is missing: %s" % [said])
	equal(said[-1], Care.words()["birgitta"]["alone"]["not_yet"]["end"], "and does not tick it")
	check(not (c(h)["said"] as Array).has("birgitta/" + CareTalk.TICKED), "nothing is ticked")
	cable(h, "k_rec/eth0", socket)
	said = say(h, "birgitta", "alone/you_finished")["text"]
	check(str(said[-1]).contains("ticked everything"), "when it is back she does: %s" % [said])


## Where our drawing of the clinic hangs is said, and it hangs where he says.
func test_he_says_where_the_drawing_hangs() -> void:
	var state: Dictionary = at(4).get_state().duplicate(true)
	for one: Array in [["", "garage", "over my table", "over Jocke's table"], ["mirrors", "office", "wall in our office", "office's long wall"]]:
		state["firm"]["office"]["desk"] = one[0]
		equal(WallSheets.wall_place(state["firm"]), one[1], "the wall")
		var words: Dictionary = GuideCare.texts(state, "alone_parts")
		check(str(words["say"]).contains(one[2]), str(words["say"]))
		check(str(words["where"]).contains(one[3]), str(words["where"]))


func _can_tell_her(h: GameHost) -> bool:
	return (h.get_state()["firm"]["care"]["lines"].get("birgitta", []) as Array).has("alone/you_finished")


## The note has the three things the rule asks for: who, which port and where to. The address is on it once Stellan has said it.
func test_the_note_has_the_whole_rule() -> void:
	var h: GameHost = at(1)
	does(h, AnswerPhoneCommand.new("come"))
	drive_to_clinic(h)
	var way: Array[String] = way_in(h)
	equal(way.size(), 2, "this clinic has two in a row")
	for one: Array in [["", "Source: ask Stellan"], ["address", "Source: 192.0.2.150"]]:
		if one[0] != "":
			does(h, AskStellanCommand.new(one[0]))
		var note: String = str(GuideCare.texts(h.get_state(), "xray_rule")["note"])
		equal([note.count(one[1]), note.count("Port: TCP 5900")], [2, 2], "a rule in each: " + note)
		check(note.contains("Destination: " + str(device(h, way[1])["wan"]["ip"])) and note.contains("Destination: " + address(h, "k_xray")), "and where each leads: " + note)
		var one_router: Dictionary = h.get_state().duplicate(true)
		one_router["devices"][way[1]]["present"] = false
		equal(GuideCare.texts(one_router, "xray_rule")["note"], "%s\nPort: TCP 5900\nDestination: %s" % [one[1], address(h, "k_xray")], "with one router")
	# A rule that leads somewhere else in the second: the note still begins with the first.
	does(h, AddRuleCommand.new(_through_the_first(h, 5900), rule(5900, address(h, "k_treat"))))
	var state: Dictionary = h.get_state()
	equal(GuideCare.variants(state, "xray_rule")[0], "astray", "it leads somewhere else")
	check(str(GuideCare.texts(state, "xray_rule")["note"]).begins_with("on %s\n" % GuideCare._called(state, way[0])), str(GuideCare.texts(state, "xray_rule")["note"]))


## Something else at the clinic stops in the middle of it. The card is about that, and the note still has what is being typed in.
func test_the_note_stays_when_something_else_goes_first() -> void:
	var h: GameHost = at(1)
	does(h, AnswerPhoneCommand.new("come"))
	drive_to_clinic(h)
	does(h, AskStellanCommand.new("address"))
	unplug(h, "k_card/eth0")
	equal(Guide.step(h.get_state()), "clinic_broken", "the card machine goes first")
	var data: Array = ["friend", "isp", "letters"].map(func(one: String) -> Dictionary: return OutWork.read_file("res://data/%s.json" % one))
	var note: String = "\n".join(FriendLines.new(h.get_state(), data[0], data[1], data[2]).note("clinic_broken"))
	check(note.contains("Source: 192.0.2.150") and note.contains("TCP 5900") and note.contains(address(h, "k_xray")), "the note: " + note)
	let_in(h, {"from": "192.0.2.150"})
	equal(GuideCare.note_under(h.get_state(), "clinic_broken"), "", "with the rule there, nothing is left to type in")


## The cable between the two routers is out, so only one of them is on the way in. The note still says which router its numbers belong to.
func test_the_note_names_the_router_that_is_left() -> void:
	var h: GameHost = at(1)
	does(h, AnswerPhoneCommand.new("come"))
	drive_to_clinic(h)
	does(h, AskStellanCommand.new("address"))
	var way: Array[String] = way_in(h)
	equal(way, ["k_air", "k_router"], "two in a row")
	var last: String = _through_the_first(h, 5900)
	equal(GuideCare.variants(h.get_state(), "xray_rule")[0], "inner", "one rule is left to make")
	check(str(GuideCare.texts(h.get_state(), "xray_rule")["note"]).contains("on the clinic's own router"), "with both on the way")
	var before: String = JSON.stringify(h.to_save())
	for port_name: String in ["lan1", "wan"]:
		var out: GameHost = host()
		check(out.load_save(JSON.parse_string(before) as Dictionary), "loads")
		unplug(out, "%s/%s" % [last, port_name])
		var state: Dictionary = out.get_state()
		var own: String = "on the clinic's own router\nSource: 192.0.2.150\nPort: TCP 5900\nDestination: " + address(out, "k_xray")
		check(GuideCare.note_under(state, "clinic_broken").ends_with(own), "%s is out: %s" % [port_name, GuideCare.note_under(state, "clinic_broken")])
		if port_name == "lan1":
			equal([GuideCare.way_in(state).size(), GuideCare.note_under(state, "clinic_broken")], [1, own], "only the one that is left")


## Once Stellan has said his address, nothing sends the player back to the telephone to ask for it.
func test_the_card_after_he_has_said_his_address() -> void:
	var h: GameHost = at(1)
	does(h, AnswerPhoneCommand.new("come"))
	drive_to_clinic(h)
	check(str(GuideCare.texts(h.get_state(), "xray_rule")["where"]).contains("on the telephone"), "first he is asked")
	does(h, AskStellanCommand.new("address"))
	var state: Dictionary = h.get_state()
	var one_router: Dictionary = state.duplicate(true)
	one_router["devices"][way_in(h)[1]]["present"] = false
	for now: Dictionary in [state, one_router]:
		var words: Dictionary = GuideCare.texts(now, "xray_rule")
		for text: String in [words["say"], words["ask"], words["where"]] + (words["hints"] as Array):
			check(text != "" and not text.contains("{") and not text.contains("telephone") and not text.contains("can tell you"), text)
		check(str(words["where"]).contains("the wireless box"), "where the first rule goes: " + str(words["where"]))
		equal((words["hints"] as Array).size(), 2, "and he can be asked for more")
	check(str(GuideCare.texts(state, "xray_rule")["where"]).contains("the clinic's own router"), "and the second")
	does(h, AddRuleCommand.new(_through_the_first(h, 5900), rule(5900, address(h, "k_xray"), {"from": "192.0.2.44"})))
	equal(GuideCare.variants(h.get_state(), "xray_rule")[0], "source_known", "the wrong address under Source")
	for key: String in ["ask", "where"]:
		var line: String = str(GuideCare.texts(h.get_state(), "xray_rule")[key])
		check(line.contains("192.0.2.150") and not line.contains("telephone") and not line.contains("{"), line)


## Whoever has pressed Why is told what is wrong and what to type in, also after loading. Nobody is told to press it again.
func test_the_card_after_why() -> void:
	var h: GameHost = at(1)
	does(h, AnswerPhoneCommand.new("come"))
	drive_to_clinic(h)
	let_in(h, {"from": "192.0.2.150"})
	equal(does(h, AskStellanCommand.new("try"))["connect"]["code"], "NO_RETURN_ROUTE", "no answer gets out")
	equal([Guide.step(h.get_state()), GuideCare.variants(h.get_state(), "xray_no_way_back")], ["xray_no_way_back", []], "Why has not been read")
	check(str(GuideCare.texts(h.get_state(), "xray_no_way_back")["where"]).begins_with("Press Why"), "so that comes first")
	equal(GuideCare.texts(h.get_state(), "xray_no_way_back")["note"], "", "and there is nothing to type in yet")
	does(h, NoteSeenCommand.new(GuideCare.WHY_READ))
	h = reloaded(h)
	var gateway: String = str(device(h, "k_treat")["gateway"])
	var words: Dictionary = GuideCare.texts(h.get_state(), "xray_no_way_back")
	for key: String in ["ask", "where", "note"]:
		check(str(words[key]).contains("X-ray computer") and str(words[key]).contains(gateway) and not str(words[key]).contains("Press Why") and not str(words[key]).contains("{"), "%s: %s" % [key, words[key]])
	give_gateway(h, "192.168.1.99")
	equal(GuideCare.variants(h.get_state(), "xray_no_way_back"), ["wrong"], "a wrong gateway has its own words")
	give_gateway(h, gateway)
	equal(Guide.step(h.get_state()), "xray_try", "and then he tries again")


## Eva says that the pictures are pale for as long as they are. When Stellan has been in she asks how it went.
func test_eva_does_not_say_pale_when_it_is_done() -> void:
	var h: GameHost = at(1)
	does(h, AnswerPhoneCommand.new("come"))
	drive_to_clinic(h)
	equal(CareLines.opening(h.get_state(), "eva", "")["topic"], "xray_first", "she shows the picture")
	does(h, NoteSeenCommand.new(CareLines.heard_key("eva", "xray_first")))
	check(str(CareLines.opening(h.get_state(), "eva", "")["lines"]).contains("pale"), "they still are")
	let_in(h, {"from": "192.0.2.150"})
	give_gateway(h, str(device(h, "k_treat")["gateway"]))
	does(h, AskStellanCommand.new("try"))
	equal(Guide.step(h.get_state()), "xray_served", "he is done")
	var opens: Dictionary = CareLines.opening(h.get_state(), "eva", "")
	equal(opens["topic"], "xray_finished", "she asks")
	check(str(opens["lines"]).contains("How did it go") and not str(opens["lines"]).contains("pale"), str(opens["lines"]))
	say(h, "eva", "xray/you_served")
	equal(CareLines.opening(h.get_state(), "eva", "")["topic"], "xray_after", "and then she has a patient")


## The school or the sawmill is done last and only Tomas is left. Before he has been called the map shows our office, where his paper hangs. After that
## it shows the garage, where the router is.
func test_the_map_shows_where_tomas_is_finished() -> void:
	for has_called: bool in [false, true]:
		var h: GameHost = at(5)
		go(h, "office")
		if has_called:
			say(h, "tomas", "old")
		go(h, "mill")
		h._sim.dev("m_saw").patch = 1
		h._sim.dev("m_saw").restart = false
		h._sim.after_command("restart_pc")
		equal(Guide.targets(h.get_state()), {"kind": "map", "place": SchoolDay.SITE}, "the school goes first")
		var card: String = str(GuideCare.texts(h.get_state(), "papers_left")["where"])
		check(card.contains("your car") and not card.contains("the way out"), "one leaves the sawmill by the car: " + card)
		go(h, "school")
		does(h, SetDhcpCommand.new("s_box", true, c(h)["school"]["before_first"], c(h)["school"]["before_last"]))
		check(let_one_ask(h), "one of them can")
		say(h, "agneta", "prison/you_done")
		does(h, SetPasswordCommand.new("s_box"))
		var state: Dictionary = h.get_state()
		equal([GuideCare.open_papers(state), Guide.step(state)], [["care_tomas"], "papers_left"], "only Tomas is left")
		equal(Guide.targets(state), {"kind": "map", "place": NetworkSim.GARAGE if has_called else OutWork.OFFICE}, "called: %s" % has_called)
		var words: Dictionary = GuideCare.texts(state, "papers_left")
		equal(str(words["where"]).contains("the garage"), has_called, "the card says the same as the map: " + str(words["where"]))
		if not has_called:
			check(str(words["where"]).contains("our office"), "uncalled card names our office: " + str(words["where"]))
		for key: String in GuideCare.PARTS:
			check(str(words[key]) != "" and not str(words[key]).contains("{"), "%s: %s" % [key, words[key]])
		if has_called:
			go(h, "garage")
			equal([Guide.step(h.get_state()), Guide.targets(h.get_state())], ["paper_tomas", {"kind": "router5", "field": "rules"}], "and there the router is marked")


## Tomas is called first. In our office the other papers go on being what is left, and his rule comes first in the garage.
func test_a_call_to_tomas_does_not_push_the_others_aside() -> void:
	var h: GameHost = at(5)
	go(h, "office")
	var before: String = Guide.step(h.get_state())
	for line: String in ["old", "take"]:
		say(h, "tomas", line)
	var state: Dictionary = h.get_state()
	equal([Guide.step(state), Guide.targets(state)], ["papers_left", {"kind": "map", "place": SchoolDay.SITE}], "the school is next, after " + before)
	var words: Dictionary = GuideCare.texts(state, "papers_left")
	for place: String in ["the school", "the sawmill", "the garage"]:
		check(str(words["where"]).contains(place), "%s is on the card: %s" % [place, words["where"]])
	check(not str(words["where"]).contains("call Tomas"), "he has been called: " + str(words["where"]))
	go(h, "garage")
	state = h.get_state()
	equal([Guide.step(state), Guide.targets(state)], ["paper_tomas", {"kind": "router5", "field": "rules"}], "in the garage the router is one step away")
	words = GuideCare.texts(state, "paper_tomas")
	for key: String in ["ask", "where", "note"]:
		check(str(words[key]).contains("192.0.2.94") and str(words[key]).contains("port 22"), "%s names his address and the port: %s" % [key, words[key]])
		check(not str(words[key]).contains("{") and not str(words[key]).contains("two rules"), "%s: %s" % [key, words[key]])


## Micke has been called, and the card does not ask for it again. When the rules stop him where he said he logs in, it says so.
func test_the_evening_of_the_log_after_the_call() -> void:
	var h: GameHost = at(2)
	for id: String in c(h)["log"]["to_find"]:
		if not (c(h)["log"]["found"] as Array).has(id):
			var line: String = id
			for one: Dictionary in c(h)["log"]["lines"]:
				if str(one["who"]) == id:
					line = str(one["id"])
			does(h, MarkLogCommand.new(line))
	equal(Guide.step(h.get_state()), "log_do", "every ring is there")
	check(str(GuideCare.texts(h.get_state(), "log_do")["where"]).contains("call Micke"), "he can be called")
	say(h, "micke", "up")
	equal(GuideCare.variants(h.get_state(), "log_do"), [], "he has not said where he logs in from")
	for key: String in ["ask", "where"]:
		check(str(GuideCare.texts(h.get_state(), "log_do")[key]).to_lower().contains("call "), "so the card still offers the call: " + key)
	for line: String in ["password", "from"]:
		say(h, "micke", line)
	var words: Dictionary = GuideCare.texts(h.get_state(), "log_do")
	equal(GuideCare.variants(h.get_state(), "log_do"), ["called"], "he has been")
	for key: String in GuideCare.PARTS:
		check(not str(words[key]).to_lower().contains("call micke") and not str(words[key]).contains("{"), "%s: %s" % [key, words[key]])
	var to: String = ""
	for one: Dictionary in (device(h, "router5")["rules"] as Array).duplicate():
		if int(one["port"]) == 22 and int(one["outside"]) == 1:
			to = str(one["to_ip"])
			does(h, RemoveRuleCommand.new("router5", int(one["id"])))
	does(h, AddRuleCommand.new("router5", rule(22, to, {"from": "192.0.2.44"})))
	equal(GuideCare.variants(h.get_state(), "log_do")[0], "unasked", "his address at work is not known yet")
	equal(Guide.targets(h.get_state()), {"kind": "thing", "thing": "phone"}, "so he is called")
	say(h, "micke", "work_address")
	equal(GuideCare.variants(h.get_state(), "log_do")[0], "shut", "now it is")
	equal([Guide.step(h.get_state()), Guide.targets(h.get_state())], ["log_do", {"kind": "router5", "field": "rules"}], "and the router is marked")
	words = GuideCare.texts(h.get_state(), "log_do")
	for key: String in ["say", "ask", "where"]:
		check(str(words[key]).contains("192.0.2.46") and not str(words[key]).contains("net:") and not str(words[key]).contains("192.0.2.44") and not str(words[key]).contains("{"), "%s: %s" % [key, words[key]])
	does(h, AddRuleCommand.new("router5", rule(22, to, {"from": "192.0.2.46"})))
	equal(GuideCare._micke_is_out(h.get_state()), {}, "he gets in from both")
	check(not GuideCare.variants(h.get_state(), "log_do").has("shut"), "and nothing more is asked for")
	equal(Guide.targets(h.get_state()), {"kind": "thing", "thing": "calendar"}, "the evening can end")


## What ends the call stands under everything that can still be asked, also when a new question comes up during it.
func test_goodbye_is_the_last_line_to_micke() -> void:
	var h: GameHost = at(2)
	var sheet := TalkSheet.new()
	for line: String in ["up", "password", "from", "work_address"]:
		say(h, "micke", line)
		sheet._choices = CareLines.choices(h.get_state(), "micke")
		sheet._keep_list()
		check(not sheet._list.is_empty() and str(sheet._list[-1]["id"]) == "bye", "after %s: %s" % [line, sheet._list.map(func(entry: Dictionary) -> String: return str(entry["id"]))])
	sheet.free()


## A game from before the clinic's autumn has nothing about it in its state. Everything that asks still gets an answer.
func test_nothing_asks_for_the_autumn_before_it_comes() -> void:
	var was: int = Care.forced
	Care.forced = 0
	for save: String in ["", "v2_paid", "v3_zeb", "v4_month_done", "v5_online", "v5_two_networks", "v7_july", "v7_nobody"]:
		var h: GameHost = host()
		if save != "":
			check(h.load_save(SaveFile.migrate(JSON.parse_string(FileAccess.get_file_as_string("res://tests/saves/%s.json" % save)) as Dictionary)), save + " loads")
		var state: Dictionary = h.get_state()
		var what: String = save if save != "" else "a new game"
		check(not (state["firm"] as Dictionary).has("care"), what + ": nothing about the autumn")
		check(Guide.step(state) != "", what + ": there is a step")
		for who: String in CareLines.PEOPLE:
			equal(CareLines.opening(state, who, ""), {}, "%s: %s says nothing about it" % [what, who])
			equal(CareLines.choices(state, who).size(), 0, "%s: nor is there anything to say to %s" % [what, who])
		equal(GuideCareC3.lamp(state), {}, what + ": no lamp")
		equal(GuideCareC3.watches(state), [], what + ": nothing is watched")
	Care.forced = was


## What Jocke says when he is asked again and again while the X-ray computer is shut in.
func _shutting_hints(h: GameHost, step_id: String = "alone_make") -> Array:
	var hints: Array = GuideCare.texts(h.get_state(), step_id)["hints"]
	for hint: String in hints:
		check(hint != "" and not hint.contains("{") and hint.length() < 330, "%d letters: %s" % [hint.length(), hint])
	return hints


## True when each of the words is in a hint of its own, and in this order.
func _in_order(hints: Array, words: Array) -> bool:
	var at_word: int = 0
	for hint: String in hints:
		if at_word < words.size() and hint.contains(str(words[at_word])):
			at_word += 1
	return at_word == words.size()


## A new R8 on the shelf and nothing in it: whoever asked was told how to try it, and not where to begin.
func test_he_says_where_to_begin_with_the_new_box() -> void:
	for swapped: bool in [false, true]:
		var h: GameHost = at(4)
		does(h, ReplyMailCommand.new("eva_alone", "yes"))
		drive_to_clinic(h)
		equal(Guide.step(h.get_state()), "alone_make", "nothing is done")
		check(_in_order(_shutting_hints(h), ["An R5 is enough", "INTERNET on the R5", "one rule", "sit down at one computer"]), "with nothing new: %s" % [_shutting_hints(h)])
		var order: int = h._sim.firm.bring("r8", "clinic")
		check(_in_order(_shutting_hints(h), ["on the floor", "page Networks", "gateway", "only TCP 104", "sit down at one computer"]), "in its box: %s" % [_shutting_hints(h)])
		does(h, SwapDeviceCommand.new(order) if swapped else PlaceDeviceCommand.new(order))
		equal(Guide.step(h.get_state()), "alone_make", "it is on the shelf")
		var hints: Array = _shutting_hints(h)
		var way: Array = ["needs a network of its own", "gateway", "only TCP 104", "sit down at one computer"] if swapped else ["INTERNET on the R8", "page Internet", "one rule", "sit down at one computer"]
		check(_in_order(hints, way) and str(hints[0]).contains(str(way[0])), "swapped %s: %s" % [swapped, hints])
		var ask: String = str(GuideCare.texts(h.get_state(), "alone_make")["ask"])
		check(ask.contains("network of its own"), "and the first thing he says is where to begin: " + ask)


## The cable has been moved and the pictures are gone. He still knows what comes next.
func test_he_goes_on_when_the_cable_has_been_moved() -> void:
	var h: GameHost = at(4)
	does(h, ReplyMailCommand.new("eva_alone", "yes"))
	drive_to_clinic(h)
	does(h, PlaceDeviceCommand.new(h._sim.firm.bring("r5w", "clinic")))
	unplug(h, "k_xray/eth0")
	equal(Guide.step(h.get_state()), "alone_too_much", "Eva gets no pictures")
	check(_in_order(_shutting_hints(h, "alone_too_much"), ["press Why", "page Internet", "From outside"]), str(_shutting_hints(h, "alone_too_much")))


## What Jocke's words of the shutting in are, filled in as they stand now.
func _plain(h: GameHost, keys: Array) -> Array:
	var words: Dictionary = GuideCare.file()["steps"]["alone_make"]
	var filled: Dictionary = GuideCare.values(h.get_state(), "alone_make")
	return keys.map(func(key: String) -> String: return GuideCare.fill(str(words[key]), filled))


## The cable is out and there is no router to use, or it is still in its box. Nobody is told how to set up one that is not there.
func test_he_gets_the_router_first_when_the_pictures_are_gone() -> void:
	for item: String in ["", "s24v", "r5w", "r8"]:
		var h: GameHost = at(4)
		does(h, ReplyMailCommand.new("eva_alone", "yes"))
		drive_to_clinic(h)
		unplug(h, "k_xray/eth0")
		if item != "":
			h._sim.firm.bring(item, "clinic")
		equal(Guide.step(h.get_state()), "alone_too_much", "Eva gets no pictures: " + item)
		var hints: Array = _shutting_hints(h, "alone_too_much")
		check(str(hints[0]).contains("press Why"), str(hints[0]))
		var way: Array = {"r5w": ["plain_box", "plain_front", "plain_front_address", "plain_front_open"], "r8": ["plain_box_r8", "plain_net", "plain_net_address", "plain_net_open"]}.get(item, ["plain_none"])
		equal(hints.slice(1), _plain(h, way), "with '%s' on the floor" % item)


## The R5 is already the first router at the fibre box, and there is no room for a second. An R8 is what helps, and another R5 on the floor is not.
func test_an_r5_that_has_a_job_is_left_alone() -> void:
	var h: GameHost = at(4)
	does(h, ReplyMailCommand.new("eva_alone", "yes"))
	drive_to_clinic(h)
	for end: String in ["k_fibre/lan", "k_router/wan", "k_air/wan", "k_air/lan2"]:
		unplug(h, end)
	does(h, PlaceDeviceCommand.new(h._sim.firm.bring("r5w", "clinic")))
	does(h, SetRouterLanCommand.new("k_r5", "192.168.5.1", "255.255.255.0"))
	does(h, SetDhcpCommand.new("k_r5", true, "192.168.5.100", "192.168.5.150"))
	for pair: Array in [["k_fibre/lan", "k_r5/wan"], ["k_r5/lan1", "k_router/wan"], ["k_r5/lan2", "k_panel/c4"], ["k_panel/r4", "k_air/wan"]]:
		does(h, ConnectCableCommand.new(pair[0], pair[1]))
	does(h, SetInternetCommand.new("k_r5", "fixed", "203.0.113.71", "255.255.255.0", "203.0.113.1"))
	for id: String in ["k_router", "k_air"]:
		does(h, SetInternetCommand.new(id, "auto"))
	check(bool(device(h, "k_r5")["wan_linked"]), "the R5 is at the fibre box")
	equal(Guide.step(h.get_state()), "alone_make", "nothing is shut in")
	var way: Array = ["plain_taken", "plain_net", "plain_net_address", "plain_net_open", "plain_test"]
	equal(_shutting_hints(h), _plain(h, way), "an R8, and a network on it")
	h._sim.firm.bring("r5_attic", "clinic")
	equal(_shutting_hints(h), _plain(h, way), "a second R5 changes nothing")
	var socket: String = h._sim.peer_of("k_xray/eth0")
	unplug(h, "k_xray/eth0")
	equal(Guide.step(h.get_state()), "alone_too_much", "Eva gets no pictures")
	equal(_shutting_hints(h, "alone_too_much").slice(1), _plain(h, ["plain_taken"]), "the R8 comes first then too")
	cable(h, "k_xray/eth0", socket)
	h._sim.firm.bring("r8", "clinic")
	equal(_shutting_hints(h), _plain(h, ["plain_box_r8", "plain_net", "plain_net_address", "plain_net_open", "plain_test"]), "the R8 has come")


## With an S24V the network goes on the cable to the switch. Nobody moves the X-ray computer's cable then.
func test_he_says_vlan_with_both_boxes() -> void:
	var h: GameHost = at(4)
	does(h, ReplyMailCommand.new("eva_alone", "yes"))
	drive_to_clinic(h)
	for item: String in ["r8", "s24v"]:
		does(h, SwapDeviceCommand.new(h._sim.firm.bring(item, "clinic")))
	var hints: Array = _shutting_hints(h)
	equal(hints, _plain(h, ["plain_net_vlan", "plain_net_address", "plain_net_open", "plain_test"]), "a network with a tag")
	check(str(hints[0]).contains("with a VLAN tag") and str(hints[0]).contains("the same number"), str(hints[0]))


## On an evening when nobody has tried to drive there, he says what is waited for and does not turn anybody away.
func test_waiting_for_the_clinic_is_no_refusal() -> void:
	var h: GameHost = at(4)
	does(h, ReplyMailCommand.new("eva_alone", "yes"))
	end_day(h, h._sim.firm.day + 1)
	var state: Dictionary = h.get_state().duplicate(true)
	state["firm"]["clinic"]["open_tonight"] = false
	state["firm"]["care"]["due"] = []
	state["place"]["at"] = "garage"
	equal(GuideCare.step(state), "care_wait", "the day after the answer")
	var date: String = str(GuideCare.values(state, "care_wait")["date"])
	equal(GuideCare.variants(state, "care_wait"), [], "nothing is on its way")
	var say: String = str(GuideCare.texts(state, "care_wait")["say"])
	check(say.contains("a job for us at the clinic") and say.contains(date) and not say.contains("isn't open"), say)
	(state["firm"]["orders"] as Array).append({"id": 99, "item": "r8", "name": "Tallnet R8", "state": "arrived", "site": "clinic", "arrive_day": 0})
	equal(GuideCare.variants(state, "care_wait"), ["here"], "the box has come")
	say = str(GuideCare.texts(state, "care_wait")["say"])
	check(say.contains("What you ordered is at the clinic already") and say.contains(date) and not say.contains("{"), say)


## The fourth evening is about the X-ray computer, so it is on the drawing, and so is the switch it hangs on. Nobody has looked at either by itself.
func test_the_x_ray_computer_is_on_the_drawing() -> void:
	var h: GameHost = at(4)
	does(h, ReplyMailCommand.new("eva_alone", "yes"))
	drive_to_clinic(h)
	does(h, PlaceDeviceCommand.new(h._sim.firm.bring("r8", "clinic")))
	h = reloaded(h)
	var clinic: Dictionary = firm(h)["clinic"]
	equal(clinic["seen_ip"].get("k_xray", ""), address(h, "k_xray"), "with the address it has")
	check((clinic["looked"] as Array).has("k_switch"), "and the switch beside the new box")
	var sheet := SketchSheet.new()
	sheet.lay_out("clinic", h.get_state())
	var texts: Array = sheet.words_on_it().map(func(word: Dictionary) -> String: return str(word["text"]))
	sheet.free()
	for text: String in ["X-ray computer", address(h, "k_xray"), "Tallnet S24"]:
		check(texts.has(text), "%s is on it: %s" % [text, texts])


## Before Stellan has been let in nothing is drawn that nobody has looked at.
func test_the_drawing_before_the_x_ray_computer() -> void:
	var h: GameHost = at(1)
	check(not (firm(h)["clinic"]["looked"] as Array).has("k_xray"), "it has not been seen")
	finish_xray(h)
	check((firm(h)["clinic"]["looked"] as Array).has("k_xray"), "it has now")


func test_the_old_router_goes_on_top() -> void:
	var ask: String = str(OutWork.read_file("res://data/site_steps.json")["steps"]["boxes_r5"]["ask"])
	check(ask.contains("on top of") and not ask.contains("next to"), ask)
