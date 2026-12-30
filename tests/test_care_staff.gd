extends "res://tests/case_care.gd"
## Somebody of ours takes the school's paper or the sawmill's: sim/care_errand.gd.

const PEOPLE: PackedStringArray = ["malin", "kent_ove", "dragan", "marita"]


## The day of the three papers, with this person working here.
func with(who: String) -> GameHost:
	var h: GameHost = at(5, "dragan")
	h._sim.firm.staff.hired = who
	return h


func sheet(h: GameHost, id: String) -> Dictionary:
	for one: Dictionary in firm(h)["errands"]["papers"]:
		if str(one["id"]) == id:
			return one
	return {}


## Send them, and go home until they have been there. Returns what they came back with.
func send(h: GameHost, errand: String, lines: Array) -> Dictionary:
	var day: int = int(does(h, SendErrandCommand.new(errand, lines))["go_day"])
	for _day: int in 5:
		for event: Dictionary in end_day(h)["events"]:
			if str(event["type"]) == "staff_errand":
				equal([event["errand"], event["day"], int(firm(h)["day"])], [errand, day, day], "it is on the day that was said, and that evening comes")
				equal(bool(event["needs_player"]), not bool(event["done"]), "the player is called back when something is left to do, and only then")
				check(str(event["said"]) != "" and not str(event["said"]).contains("{") and not str(event["said"]).contains("!"), "%s: %s" % [event["who"], event["said"]])
				return event
	check(false, "nobody went")
	return {}


func told(h: GameHost, errand: String) -> Array:
	return ((sheet(h, errand).get("tells", {}) as Dictionary).get("said", []) as Array).map(func(one: Dictionary) -> String: return str(one["id"]))


func test_what_is_on_the_paper_for_the_sawmill_is_what_is_done() -> void:
	# [the lines, what they tell, whether the update is in, whether it still waits, the paper]
	var papers: Array = [
		[["update", "restart", "saw_off"], "mill_done", 1, false, "done"],
		[["saw_off", "update"], "mill_no_restart", 1, true, "open"],
		[["restart", "saw_off"], "mill_no_update", 0, false, "open"],
		[["saw_off"], "mill_no_update", 0, false, "open"],
		[["update", "restart"], "mill_saw_on", 0, false, "open"],
		[["update"], "mill_saw_on", 0, false, "open"],
	]
	for at_paper: int in papers.size():
		var one: Array = papers[at_paper]
		var who: String = PEOPLE[at_paper % PEOPLE.size()]
		var h: GameHost = with(who)
		var clock: int = int(firm(h)["clock"])
		var event: Dictionary = send(h, "care_mill", one[0])
		equal(told(h, "care_mill"), [one[1]], "%s with %s" % [who, str(one[0])])
		equal([device(h, "m_saw")["patch"], device(h, "m_saw")["restart"], sheet(h, "care_mill")["state"], event["done"]], [one[2], one[3], one[4], one[4] == "done"], "what came of %s" % str(one[0]))
		equal(c(h)["yellow_box"], one[4] != "done", "the yellow box after %s" % str(one[0]))
		check(int(firm(h)["clock"]) < clock + 60 and str(h.get_state()["place"]["at"]) == "garage", "the evening is the player's own, and so is the place")
		check(not h._sim.people.has(who), "they have gone home")
		check(not sheet(h, "care_mill").has("sent"), "nobody is on their way any more")
		reloaded(h)


func test_everybody_has_words_for_everything() -> void:
	var words: Dictionary = Care.words()["staff"]["tells"]
	var ids: Array = (words["marita"] as Dictionary).keys()
	for id: String in ["range", "range_typed", "password", "password_missing", "refused", "still", "front_row_off", "already", "mill_done", "mill_no_restart", "mill_no_update", "mill_saw_on", "mill_not_fetched"]:
		check(ids.has(id), "there are words for " + id)
	for who: String in PEOPLE:
		equal((words[who] as Dictionary).size(), ids.size(), "%s has as many" % who)
		for id: String in ids:
			check((words[who] as Dictionary).has(id), "%s can tell %s" % [who, id])


func test_an_update_that_cannot_be_fetched() -> void:
	var h: GameHost = with("kent_ove")
	go(h, "mill")
	unplug(h, "m_router/wan")
	go(h, "garage")
	var event: Dictionary = send(h, "care_mill", ["update", "restart", "saw_off"])
	equal([told(h, "care_mill"), device(h, "m_saw")["patch"]], [["mill_not_fetched"], 0], "nothing was installed")
	check(str(event["said"]).contains("can't fetch the update"), "he says why: " + str(event["said"]))


## The player installed it and forgot the restart. Whoever is sent has only that left.
func test_the_rest_of_what_the_player_began() -> void:
	var h: GameHost = with("malin")
	go(h, "mill")
	does(h, InstallUpdateCommand.new("m_saw"))
	go(h, "garage")
	send(h, "care_mill", ["restart", "saw_off"])
	equal([told(h, "care_mill"), sheet(h, "care_mill")["state"]], [["mill_done"], "done"], "a restart was enough")


## Dragan gave the box a time of eight hours. The morning after the joke the others come first and take the few addresses, so the whole room is without.
func test_the_school() -> void:
	for one: Array in [[["range", "password"], ["range", "password"], 16, "done"], [["range"], ["range", "password_missing"], 16, "open"], [["password"], ["front_row_off", "password"], 0, "open"]]:
		var h: GameHost = with("marita" if (one[0] as Array).size() == 2 else "kent_ove")
		var before: Dictionary = c(h)["school"]
		send(h, "care_school", one[0])
		equal([told(h, "care_school"), int(firm(h)["school"]["now"]), sheet(h, "care_school")["state"]], [one[1], one[2], one[3]], "with %s" % str(one[0]))
		equal(device(h, "s_box")["password"], "own" if (one[0] as Array).has("password") else "", "the password")
		if (one[0] as Array).has("range"):
			var pool: Dictionary = device(h, "s_box")["nets"][0]["dhcp"] if device(h, "s_box")["nets"][0].has("dhcp") else {}
			if not pool.is_empty():
				equal([pool["first"], pool["last"]], [before["before_first"], before["before_last"]], "what it hands out")
		reloaded(h)


## Somebody who typed in addresses there finds another gateway typed in.
func test_the_school_with_typed_addresses() -> void:
	var h: GameHost = with("dragan")
	var care: Care = care_of(h)
	go(h, "school")
	does(h, SetDhcpCommand.new("s_box", true, str(c(h)["school"]["before_first"]), str(c(h)["school"]["before_last"])))
	for at_pc: int in 16:
		does(h, SetPcAddressCommand.new("s_pc%02d" % (at_pc + 1), "192.168.10.%d" % (210 + at_pc), "255.255.255.0", "192.168.10.1", "198.51.100.53"))
	equal(int(firm(h)["school"]["now"]), 16, "all of them work")
	care.school = SchoolPrank.blank()
	care.school["day"] = care.day - 1
	SchoolPrank._type_gateway(h._sim)
	h._sim.after_command("set_dhcp")
	go(h, "garage")
	equal(int(firm(h)["school"]["now"]), 12, "the front row is out")
	var event: Dictionary = send(h, "care_school", ["range", "password"])
	equal([told(h, "care_school"), int(firm(h)["school"]["now"]), sheet(h, "care_school")["state"]], [["range_typed", "password"], 16, "done"], "the gateway is the right one again")
	check(str(event["said"]).contains("192.168.13.37"), "he says what was typed in")


func test_one_person_is_in_one_place_a_day() -> void:
	var h: GameHost = with("dragan")
	var first: int = int(does(h, SendErrandCommand.new("care_school", ["range"]))["go_day"])
	var second: int = int(does(h, SendErrandCommand.new("care_mill", ["update"]))["go_day"])
	equal([first, second], [GameDate.working_day_from(int(firm(h)["day"]) + 1), GameDate.working_day_from(first + 1)], "one after the other")
	equal(does(h, SendErrandCommand.new("care_school", ["password", "range"]))["go_day"], first, "another paper is the same day")
	equal(sheet(h, "care_school")["sent"], {"who": "dragan", "lines": ["range", "password"], "day": first}, "the paper that he takes along")
	h = reloaded(h)
	days_until(h, second)
	equal([told(h, "care_school"), told(h, "care_mill")], [["range", "password"], ["mill_saw_on"]], "he has been to both")
	does(h, SendErrandCommand.new("care_mill", ["update", "restart", "saw_off"]))
	end_day(h, GameDate.working_day_from(int(firm(h)["day"]) + 1))
	equal([told(h, "care_mill"), sheet(h, "care_mill")["state"]], [["mill_done"], "done"], "the second time it says when")


## Agneta's own work and one of the papers on the same day: he is at the school, and the sawmill gets the day after.
func test_the_schools_own_work_goes_first() -> void:
	var h: GameHost = with("dragan")
	var first: int = int(does(h, SendErrandCommand.new("care_mill", ["update", "restart", "saw_off"]))["go_day"])
	var job: SchoolJob = h._sim.firm.school
	job.come_to(SchoolJob.AGAIN, job.day)
	equal(int(does(h, WritePaperCommand.new(["vouch"]))["go_day"]), first, "the same day")
	end_day(h, first)
	equal([told(h, "care_mill"), sheet(h, "care_mill")["sent"]["day"]], [[], GameDate.working_day_from(first + 1)], "the sawmill waits a day")


## The other way round, all of it by commands. The player mends the room and leaves the box with two addresses to hand out, so Agneta writes that the
## staff are without. Dragan gets her paper first and the sawmill's after it.
func test_the_sawmill_is_not_on_the_day_he_is_at_the_school() -> void:
	var h: GameHost = with("dragan")
	go(h, "school")
	for at_pc: int in 16:
		does(h, SetPcAddressCommand.new("s_pc%02d" % (at_pc + 1), "192.168.10.%d" % (210 + at_pc), "255.255.255.0", "192.168.10.1", "198.51.100.53"))
	does(h, SetDhcpCommand.new("s_box", true, "192.168.10.137", "192.168.10.138"))
	does(h, SetPasswordCommand.new("s_box"))
	go(h, "garage")
	for _day: int in 4:
		if firm(h)["school"]["stage"] != "again":
			end_day(h)
	equal([firm(h)["school"]["stage"], sheet(h, "care_mill")["state"]], ["again", "open"], "Agneta has written, and the sawmill still waits")
	var at_school: int = int(does(h, WritePaperCommand.new(["vouch"]))["go_day"])
	var at_mill: int = int(does(h, SendErrandCommand.new("care_mill", ["update", "restart", "saw_off"]))["go_day"])
	equal(at_mill, GameDate.working_day_from(at_school + 1), "the sawmill is said to be the day after")


func test_nobody_goes_for_nothing() -> void:
	var h: GameHost = with("malin")
	var day: int = int(does(h, SendErrandCommand.new("care_mill", ["update", "restart", "saw_off"]))["go_day"])
	go(h, "mill")
	does(h, InstallUpdateCommand.new("m_saw"))
	does(h, RestartPcCommand.new("m_saw"))
	go(h, "garage")
	days_until(h, day)
	equal([told(h, "care_mill"), sheet(h, "care_mill").has("sent")], [[], false], "the player was there first")
	refused(h.submit(SendErrandCommand.new("care_mill", ["update"])), "NO_SUCH_ERRAND", "it is done", "errand")
	h = with("malin")
	does(h, SendErrandCommand.new("care_mill", ["update"]))
	h._sim.firm.staff.end_day = int(firm(h)["day"])
	refused(h.submit(SendErrandCommand.new("care_school", ["range"])), "NOBODY", "it is her last day")
	for _day: int in 4:
		end_day(h)
	equal([told(h, "care_mill"), sheet(h, "care_mill").has("sent")], [[], false], "she does not work here any more")
	refused(at(5).submit(SendErrandCommand.new("care_mill", ["update"])), "NOBODY", "nobody works here")


## A save somebody has written in by hand must not stop the game.
func test_a_spoiled_paper_is_an_ordinary_paper() -> void:
	var good: Dictionary = with("dragan").to_save()
	for spoil: Array in [["sent", "dragan"], ["sent", {"who": 3, "lines": [], "day": 4}], ["sent", {"who": "dragan", "lines": 7, "day": 4}], ["tells", []], ["tells", {"who": "nobody", "said": [{"id": "x"}, 3]}]]:
		var bad: Dictionary = good.duplicate(true)
		for one: Dictionary in bad["firm"]["errands"]["papers"]:
			if str(one["id"]) == "care_mill":
				one[spoil[0]] = spoil[1]
		var h: GameHost = host()
		if h.load_save(bad):
			end_day(h)
			equal([CareErrand.sent(h._sim, "care_mill"), CareErrand.told(h._sim, "care_mill")], [{}, []], "nobody goes with " + str(spoil))


## The game as it is: no note hangs in the window. A save with somebody in it goes on without them, and the evenings come all the same.
func test_nobody_works_here_when_nobody_can_be_looked_for() -> void:
	opened()
	var h: GameHost = host()
	check(h.load_save(SaveFile.migrate(old_save("dragan"))), "the save loads")
	equal([h._sim.firm.staff.hired, firm(h).get("staff", {}).get("answers", [])], ["", []], "he does not work here")
	come_to(h, "xray")
	h = at(5)
	refused(h.submit(SendErrandCommand.new("care_school", ["range"])), "NOBODY", "nobody can be sent")
	check(not GuideCare.variants(h.get_state(), "papers").has("send"), "and nobody says so")
	reloaded(h)


## The phone rings from somebody who does not work here any more. It can be answered, and the evening goes on.
func test_a_call_from_nobody_is_over_when_it_is_answered() -> void:
	for answer: String in ["come_home", "let_ring", "what"]:
		var h: GameHost = at(1, "dragan")
		h._sim.firm.school.come_to(SchoolJob.RINGS, int(firm(h)["day"]))
		h._sim.firm.staff.stuck = Staff.WHAT
		h._sim.firm.staff.hired = ""
		h._sim.firm.staff.paper = {}
		does(h, AnswerStaffCommand.new(answer, "time", "480"))
		equal([h._sim.firm.staff.stuck, h._sim.firm.school.stage], ["", SchoolJob.DAYTIME], "somebody still has to go there, after " + answer)
		var day: int = int(firm(h)["day"])
		end_day(h, day + 1)
		equal(int(firm(h)["day"]), day + 1, "and the day ends")
