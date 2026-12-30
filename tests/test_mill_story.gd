extends "res://tests/case_sawmill.gd"
## The sawmill's evenings: when Rolf comes, what is said, what the guide looks at first, and older saves.
## What is done there, and the bill for it, is in test_mill_done.gd.


func test_shut_until_it_is_opened() -> void:
	var h: GameHost = micke_sits(false)
	for evening: int in 6:
		rest(h)
	equal([mill(h)["state"], h.get_state()["place"]["known"].has("mill")], ["none", false], "nobody comes")
	check(not (firm(h)["price_list"] as Array).has("fibre_set"), "nothing of it is on the price list")
	check(not str(firm(h)["next"].get("text", "")).contains("somebody may"), "nor in the calendar")
	MillWork.forced = -1
	equal(MillWork.is_open(), bool(OutWork.read_file(OutWork.PATH)["open_b"]), "the file decides")


func test_he_comes_again_until_somebody_is_there() -> void:
	var h: GameHost = in_the_door()
	check(GameDate.is_working_day(int(firm(h)["day"])), "on a working day")
	step(h, "rolf_door")
	end_day(h)
	while not GameDate.is_working_day(int(firm(h)["day"])):
		equal(mill(h)["state"], "none", "not at the weekend")
		end_day(h)
	equal(mill(h)["state"], "door", "there again")
	does(h, GoCommand.new("office"))
	step(h, "rolf_first")
	refused(h.submit(TalkCommand.new("rolf", "look")), "UNKNOWN_LINE", "he talks first", "line")
	does(h, TalkCommand.new("rolf"))
	step(h, "rolf_ask")
	refused(h.submit(GoCommand.new("mill")), "UNKNOWN_PLACE", "not before he has asked them", "place")
	does(h, TalkCommand.new("rolf", "far"))
	does(h, TalkCommand.new("rolf", "which"))
	equal(SiteTalk.says(h.get_state(), "rolf"), ["look"], "what is left")
	does(h, TalkCommand.new("rolf", "look"))
	check(not SiteTalk.present(h.get_state()).has("rolf"), "he has gone out to the car")
	equal(h.get_state()["place"]["known"], ["garage", "clinic", "office", "mill"], "on the map")
	equal(GuideSites.waiting_elsewhere(h.get_state()), "go_mill", "and that is what waits")
	reloaded(h)


## Micke never got in, because nobody wrote the words for the window.
func test_he_comes_without_micke() -> void:
	var h: GameHost = micke_sits()
	h._sim.firm.office.micke = false
	h._sim.firm.office.micke_day = -1
	h._sim.firm.office.sign_text = ""
	h._sim.firm.office.sign_day = -1
	var days: int = 0
	while str(mill(h)["state"]) == "none" and days < 12:
		end_day(h, int(firm(h)["day"]) + 1)
		days += 1
	equal(mill(h)["state"], "door", "he comes all the same")


func test_the_guide_looks_first() -> void:
	var h: GameHost = in_the_door()
	does(h, GoCommand.new("office"))
	does(h, TalkCommand.new("rolf"))
	does(h, TalkCommand.new("rolf", "look"))
	does(h, GoCommand.new("mill"))
	step(h, "mill_first")
	does(h, TalkCommand.new("rolf"))
	step(h, "look_saw")
	does(h, LookCommand.new("m_saw"))
	step(h, "look_saw", "the list is still there")
	see_it_go(h)
	step(h, "look_cable")
	equal(does(h, LookCommand.new("mark_office")).get("metres"), 12, "at the office")
	step(h, "look_cable")
	equal(does(h, LookCommand.new("mark_saw")).get("metres"), 152, "in the saw house")
	step(h, "mill_choose")
	equal(does(h, LookCommand.new("mark_shed")).get("metres"), 83, "at the post")
	refused(h.submit(LookCommand.new("m_half")), "NOT_THERE", "a box that is in the bag")
	refused(h.submit(LookCommand.new("mark_moon")), "UNKNOWN_DEVICE", "nothing")
	# The numbers and the rules say the same.
	var marks: Dictionary = mill(h)["marks"]
	var far: Dictionary = h._sim.site_info("mill")["distances"]
	equal([marks["mark_shed"] - marks["mark_office"], marks["mark_saw"] - marks["mark_shed"], marks["mark_saw"] - marks["mark_office"]],
			[int(far["office"]["shed"]), int(far["shed"]["saw"]), int(far["office"]["saw"])], "as long as the engine says")


func test_what_is_said_about_the_price() -> void:
	var h: GameHost = shown_round()
	equal(SiteTalk.says(h.get_state(), "rolf"), ["mill_when", "mill_same", "far"], "only questions before it has been looked into")
	does(h, LookCommand.new("mark_office"))
	does(h, LookCommand.new("mark_saw"))
	equal(SiteTalk.says(h.get_state(), "rolf"), ["half", "fibre", "copper"], "three things to say")
	does(h, TalkCommand.new("rolf", "half"))
	equal(SiteTalk.says(h.get_state(), "rolf"), ["worse_lightning", "worse_box", "worse_nothing", "other_way"], "he asks what is worse")
	does(h, TalkCommand.new("rolf", "worse_nothing"))
	equal(mill(h)["told"], ["nothing"], "remembered")
	for state_words: Dictionary in PlaceTalk.choices(h.get_state(), "rolf"):
		check(not str(state_words["text"]).contains("{"), "filled in: " + str(state_words["text"]))
	for line: String in PlaceTalk.lines(h.get_state(), "rolf", "say/fibre"):
		check(not line.contains("{"), "filled in: " + line)


func test_an_older_save() -> void:
	var saved: Dictionary = micke_sits().to_save()
	saved["version"] = 6
	(saved["firm"] as Dictionary).erase("mill")
	var h: GameHost = host()
	check(h.load_save(JSON.parse_string(JSON.stringify(saved)) as Dictionary), "a save from before the sawmill loads")
	rest(h)
	equal(mill(h)["state"], "door", "and Rolf comes")


func test_a_save_that_cannot_be() -> void:
	var saved: Dictionary = shown_round().to_save()
	for change: Array in [["state", "none"], ["state", "gone"], ["way", "air"], ["looked", [3]], ["yard", {"copper": "cut", "office": "", "saw": "", "new": false}],
			["yard", {"copper": "whole", "office": "m_office/5", "saw": "", "new": false}], ["mails", ["x"]], ["invoices", [{}]]]:
		var broken: Dictionary = saved.duplicate(true)
		broken["firm"]["mill"][change[0]] = change[1]
		check(not host().load_save(broken), "refused: %s" % [change])


## Every topic and every line has its words.
func test_words() -> void:
	var found := RegEx.create_from_string("\"((?:mill|door)/\\w+)\"")
	for one: RegExMatch in found.search_all(FileAccess.get_file_as_string("res://sim/mill_talk.gd")):
		check(SiteTalk.at("rolf/" + one.get_string(1)) is Array, one.get_string(1) + " has words")
	for id: String in ["which", "far", "look", "mill_when", "mill_same", "half", "fibre", "copper", "too_long", "works_now", "did_old", "did_new", "did_fibre"] + MillTalk.HONEST.keys():
		check(SiteTalk.at("rolf/say/" + id) is Dictionary, id + " can be said")
	for type: String in ["mill_boxes", "mill_paid", "mill_off", "mill_off_internet"]:
		check((OutWork.read_file(OutWork.CARDS_PATH)["days"] as Dictionary).has(type), type + " has a line on the card")
	for id: String in MillGuide.STEPS:
		check(GuideSites.owns(id), id)
