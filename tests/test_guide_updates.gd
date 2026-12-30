extends "res://tests/case_care_c2.gd"
## What the card and Jocke say while somebody does an update: GuideUpdates. What is on the screen is given here as the game gives it.

const SAW := "m_saw"


func before() -> void:
	Care.forced_c2 = 1


func now(h: GameHost, seat: String, box: String = "", at_it: bool = false) -> Dictionary:
	var state: Dictionary = h.get_state()
	var step: String = Guide.step(state)
	return GuideUpdates.texts(state, step, {"seat": seat, "box": box, "at_it": at_it}, str(GuideCare.texts(state, step)["where"]))


## The card and what he answers have to be about this, and neither of them may be about the way there.
func says(h: GameHost, seat: String, box: String, wanted: Array, about: String, not_wanted: Array = []) -> void:
	var found: Dictionary = now(h, seat, box)
	for key: String in ["where", "ask"]:
		var line: String = str(found.get(key, ""))
		check(line != "" and not line.contains("{"), "%s, %s: %s" % [about, key, line])
		check(not line.contains("yard"), "%s, %s does not send anybody there: %s" % [about, key, line])
		for one: String in not_wanted:
			check(not line.contains(one), "%s, %s without %s: %s" % [about, key, one, line])
	for one: String in wanted:
		check(str(found.get("where", "")).contains(one), "%s has %s: %s" % [about, one, found.get("where", "")])


## From the yard to the last click in the saw house, one thing at a time.
func test_the_card_follows_the_yellow_box_in_the_saw_house() -> void:
	var h: GameHost = at(5)
	go(h, "mill")
	equal(Guide.step(h.get_state()), "paper_mill", "the step")
	equal(now(h, ""), {}, "in the yard the card shows the way")
	check(str(now(h, "", "", true)["where"]).contains("to sit down"), "in the saw house: " + str(now(h, "", "", true)))
	check(str(now(h, "m_pc")["where"]).begins_with("Press Esc to stand up. "), "at Rolf's own computer: " + str(now(h, "m_pc")))
	says(h, SAW, "open", ["Press Install", "yellow box"], "with the box there")
	says(h, SAW, "away", ["Updates", "bottom of the screen"], "with the box put away")
	says(h, SAW, "busy", ["installing"], "while it is installing", ["Press"])
	says(h, SAW, "stuck", ["Press Why"], "when it was not fetched")
	says(h, SAW, "refused", ["in red"], "when the box says what is wrong")
	does(h, InstallUpdateCommand.new(SAW))
	says(h, SAW, "open", ["Press Restart"], "when it waits for the restart", ["Install"])
	says(h, SAW, "away", ["Updates"], "put away before the restart")
	check(str(now(h, "", "", true)["where"]).contains("press Restart"), "for somebody who has stood up: " + str(now(h, "", "", true)))
	does(h, RestartPcCommand.new(SAW))
	check(Guide.step(h.get_state()) != "paper_mill", "it is done")
	says(h, SAW, "dark", ["is restarting"], "while it is dark")
	equal(now(h, SAW), {}, "and nothing more is said about it")


## Without a way out the step says what is wrong, also in the saw house, and at the computer it is found with Why.
func test_somebody_without_internet_is_told_that() -> void:
	var h: GameHost = at(5)
	go(h, "mill")
	unplug(h, SAW + "/eth0")
	if Guide.step(h.get_state()) != "paper_mill":
		return  # the sawmill's own steps say what is out
	equal(now(h, "", "", true), {}, "the step's own words stay")


func test_birgitta_is_told_between_the_two() -> void:
	var h: GameHost = at("fix")
	drive_to_clinic(h)
	for step: String in ["fix_one", "fix_two"]:
		equal(Guide.step(h.get_state()), step, "the step")
		var id: String = str(GuideUpdates.devices_of(h.get_state(), step)[-1])
		var name: String = GuideCareC2._name(id)
		check(str(now(h, "k_xray")["where"]).begins_with("Press Esc"), "at the X-ray computer: " + str(now(h, "k_xray")))
		says(h, id, "open", ["Press Install"], "%s, %s" % [step, id])
		does(h, InstallUpdateCommand.new(id))
		says(h, id, "open", ["stand up", "tell Birgitta", name], "%s, %s waits" % [step, id])
		does(h, AskPauseCommand.new(true))
		says(h, id, "open", ["Press Restart", "Birgitta knows"], "%s, she knows" % step)
		var card: Dictionary = GuideCare.texts(h.get_state(), step)
		for key: String in ["ask", "where", "say"]:
			check(not str(card[key]).contains("Ask Birgitta") and not str(card[key]).contains("Tell Birgitta") and not str(card[key]).contains("tell Birgitta"), "she has been told, %s: %s" % [key, card[key]])
		check(str(card["where"]).contains(name) and str(card["where"]).contains("Restart"), "and which one: " + str(card["where"]))
		does(h, RestartPcCommand.new(id))
		equal((firm(h)["clinic"]["cut"] as Array).filter(func(one: Dictionary) -> bool: return int(one["day"]) == int(firm(h)["day"])), [], "nobody was cut off")
		if Guide.step(h.get_state()) == "fix_journal":
			does(h, SetGuardCommand.new("k_rec", true, [JOURNAL]))
		if bool(firm(h)["clinic"]["pause"]):
			does(h, AskPauseCommand.new(false))


## Those on our own benches can be done by whoever thinks of them, and the yellow box says how. The card does not send anybody round to them: a screen
## player who had just done two at the clinic called that evening filler.
func test_our_own_computers_are_done_where_they_are() -> void:
	var h: GameHost = at("rest")
	go(h, "garage")
	equal(Guide.step(h.get_state()), "rest_list", "first the list")
	says(h, "pc1", "open", ["Press Install"], "sitting at one of them before that")
	equal(now(h, "pc1", "away"), {}, "whoever puts it away has something else to do")
	go(h, "office")
	does(h, NoteSeenCommand.new(GuideCareC2.list_key(int(firm(h)["day"]))))
	says(h, "o_pc", "open", ["Press Install"], "the one in the office")
	go(h, "garage")
	equal(Guide.step(h.get_state()), "rest_list", "what is left is decided at the list")
	says(h, "pc1", "open", ["Press Install"], "pc1")
	does(h, InstallUpdateCommand.new("pc1"))
	says(h, "pc1", "open", ["Press Restart"], "pc1 waits", ["Birgitta"])
	does(h, RestartPcCommand.new("pc1"))
	equal(Guide.step(h.get_state()), "rest_list", "and nothing has changed about the rest")


## Two screen players were sent to Jocke's computer on 28 December, and nobody but he can sit down at it. A click on it says so.
func test_jocke_does_his_own() -> void:
	var h: GameHost = at("rest")
	go(h, "garage")
	var his: Array = (firm(h)["care"]["updates"] as Array).filter(func(one: Dictionary) -> bool: return str(one["device"]) == "pc2")
	equal([his.size(), str((his[0] as Dictionary)["state"]), str((his[0] as Dictionary)["by"])], [1, "done", "jocke"], "it is on the list, and he has done it")
	check(not GuideCareC2._left_at(h.get_state(), "garage").has("pc2") and not UpdatePlan.left_at(h._sim, "ours").has("pc2"), "nobody is asked to")
	# A game that was saved on that evening before he did: nobody is sent there either.
	h._sim.dev("pc2").patch = 0
	h._sim.firm.care.list.clear()
	go(h, "office")
	does(h, NoteSeenCommand.new(GuideCareC2.list_key(int(firm(h)["day"]))))
	go(h, "garage")
	check(Guide.step(h.get_state()) != "rest_here", "nobody is sent to a chair that is his: " + Guide.step(h.get_state()))


func test_a_plan_for_our_own_leaves_them_alone() -> void:
	var h: GameHost = at("rest")
	go(h, "office")
	does(h, NoteSeenCommand.new(GuideCareC2.list_key(int(firm(h)["day"]))))
	does(h, PlanUpdatesCommand.new(["ours"], int(firm(h)["day"]) + 1, str((Care.c2("updates")["hours"] as Array)[0])))
	go(h, "garage")
	check(Guide.step(h.get_state()) != "rest_here", "they do it by themselves: " + Guide.step(h.get_state()))


func test_the_ones_at_the_school_and_the_sawmill() -> void:
	var h: GameHost = at("rest")
	go(h, "mill")
	equal(Guide.step(h.get_state()), "rest_here", "the sawmill")
	for id: String in ["m_pc", SAW]:
		says(h, id, "open", ["Press Install"], id)
		does(h, InstallUpdateCommand.new(id))
		says(h, id, "open", ["Press Restart"], id, ["Birgitta"])
		does(h, RestartPcCommand.new(id))
		if id == "m_pc":
			does(h, SetGuardCommand.new(id, true, [ORDERS]))
	go(h, "garage")
	go(h, "school")
	equal(Guide.step(h.get_state()), "rest_here", "the school")
	says(h, "s_pc07", "open", ["Press Install"], "one in the computer room")


## Sixteen times the same, half an hour each, is no evening. The card leads to the one who can leave them on, then to the list, and then away from there.
func test_the_card_knows_a_better_way_than_sixteen_times() -> void:
	var h: GameHost = at("rest")
	go(h, "school")
	var state: Dictionary = h.get_state()
	equal([Guide.step(state), str(Guide.targets(state).get("who", ""))], ["rest_here", "agneta"], "she can leave them on")
	check(str(GuideCare.texts(state, "rest_here")["ask"]).contains("leave the computers on"), "and the card says so")
	say(h, "agneta", "rest/leave_on")
	state = h.get_state()
	equal([Guide.step(state), str(Guide.targets(state).get("place", ""))], ["rest_here", "office"], "then they need a time")
	go(h, "office")
	does(h, NoteSeenCommand.new(GuideCareC2.list_key(int(firm(h)["day"]))))
	check(Guide.step(h.get_state()) in ["rest_plan", "rest_paper"], "the list: " + Guide.step(h.get_state()))
	does(h, PlanUpdatesCommand.new(["school"], int(firm(h)["day"]) + 1, "02:00"))
	go(h, "school")
	check(Guide.step(h.get_state()) != "rest_here", "nothing more to do there tonight: " + Guide.step(h.get_state()))


## Planned for the middle of a school day they are on as it is, and nobody has to be asked.
func test_a_plan_for_a_school_day_needs_nobody() -> void:
	var h: GameHost = at("rest")
	go(h, "office")
	does(h, NoteSeenCommand.new(GuideCareC2.list_key(int(firm(h)["day"]))))
	var day: int = int(firm(h)["day"]) + 1
	while not SchoolDay.is_school_day(day):
		day += 1
	does(h, PlanUpdatesCommand.new(["school"], day, "12:00"))
	go(h, "school")
	check(Guide.step(h.get_state()) != "rest_here", "nothing to ask Agneta for: " + Guide.step(h.get_state()))


## In any step and at any computer that is not about an update nothing is added.
func test_other_steps_keep_their_words() -> void:
	for evening: int in [1, 2, 3, 4]:
		var h: GameHost = at(evening)
		equal(now(h, "pc1", ""), {}, "evening %d" % evening)


func can_say(h: GameHost) -> Dictionary:
	var out: Dictionary = {}
	for one: Dictionary in PlaceTalk.choices(h.get_state(), "birgitta"):
		out[str(one["id"])] = str(one["text"])
	return out


## The card says to tell her about a restart, so that is what can be said, and she answers to that.
func _tells(h: GameHost, about: String, she_says: String) -> void:
	var says_it: String = str(can_say(h)["pause"])
	check(says_it.contains("restart") and says_it.contains(about) and not says_it.contains("network"), "%s: %s" % [about, says_it])
	var reply: Dictionary = does(h, AskPauseCommand.new(true))
	var answer: String = " ".join(PackedStringArray(PlaceTalk.lines(h.get_state(), "birgitta", str(reply["topic"]))))
	check(answer.contains(she_says) and not answer.contains("switch it off") and not answer.contains("{"), "she answers to it: " + answer)
	check(str(can_say(h)["back"]).contains("restarting") and not str(can_say(h)["back"]).contains("after all"), "whoever changes their mind: " + str(can_say(h)["back"]))


func test_what_can_be_said_to_birgitta_is_about_the_restart() -> void:
	var h: GameHost = at("fix")
	drive_to_clinic(h)
	check(str(can_say(h)["pause"]).contains("both computers"), "before anything is installed: " + str(can_say(h)["pause"]))
	does(h, InstallUpdateCommand.new("k_treat"))
	equal(Guide.targets(h.get_state()), {"kind": "person", "who": "birgitta"}, "the tag is on her when she is to be told")
	_tells(h, "both computers", "You can begin")
	equal(Guide.targets(h.get_state()), {"kind": "device", "device": "k_treat"}, "and on the computer when she knows")
	does(h, RestartPcCommand.new("k_treat"))
	equal(can_say(h)["back"], SiteTalk.words("birgitta/pause/you_end"), "when it is on again")
	equal(Guide.step(h.get_state()), "fix_two", "she has said yes to both, and nobody has to go to her between them")
	# Whoever does so all the same asks again, for the one that is left.
	does(h, AskPauseCommand.new(false))
	does(h, InstallUpdateCommand.new("k_rec"))
	_tells(h, "your computer", "restart mine")
	does(h, RestartPcCommand.new("k_rec"))
	does(h, SetGuardCommand.new("k_rec", true, [JOURNAL]))
	equal(Guide.step(h.get_state()), "fix_copy", "the copy comes before she is told that it is back")
	does(h, SetGuardCommand.new("k_treat", true, [SHARES]))
	equal(Guide.step(h.get_state()), "clinic_back", "and then she is")
	does(h, AskPauseCommand.new(false))
	check(str(can_say(h)["pause"]).contains("network"), "with both done it is about the network again, as on any evening: " + str(can_say(h)["pause"]))
	check(not str(SiteTalk.words("birgitta/pause/you_did_not")).contains("after all"), "nobody understood that")
	h = at("fix")
	drive_to_clinic(h)
	does(h, InstallUpdateCommand.new("k_rec"))
	does(h, RestartPcCommand.new("k_rec"))
	does(h, SetGuardCommand.new("k_rec", true, [JOURNAL]))
	does(h, InstallUpdateCommand.new("k_treat"))
	_tells(h, "treatment room", "She has closed")
