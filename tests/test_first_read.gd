extends "res://tests/case_office.gd"
## What somebody found who read the whole story for the first time: two lines that did not agree, and things nobody could know.
## It asks only for what the release that was read (78c7b04) has too, so that it can be run there.

const Calendar := preload("res://ui/sheets/calendar_sheet.gd")


func _all_strings(from: Variant, out: PackedStringArray = []) -> PackedStringArray:
	if from is Dictionary:
		for key: Variant in from as Dictionary:
			out = _all_strings(from[key], out)
	elif from is Array:
		for one: Variant in from as Array:
			out = _all_strings(one, out)
	elif from is String:
		out.append(from)
	return out


func _step(id: String, key: String) -> String:
	return str(OutWork.read_file("res://data/site_steps.json")["steps"][id][key])


## Eva has the address on the evening she asks. She writes the agreement the working day after, and the post takes a night.
func test_the_letter_has_a_night_in_the_post() -> void:
	var h: GameHost = offered()
	var answered: int = int(firm(h)["day"])
	var due: int = GameDate.add_working_days(answered, 2)
	var came: int = -1
	for i: int in 6:
		if GuideSites.unread_letter(h.get_state()) != "":
			came = int(firm(h)["day"])
			break
		end_day(h)
	equal(came, due, "two working days after the answer")
	var date: String = str(SiteMail.letter(h.get_state(), OutWork.read_file("res://data/isp.json"), "eva_contract_month")["date"])
	var written: int = due - 1
	while not GameDate.is_working_day(written):
		written -= 1
	equal(date, str(GameDate.of(written)["text"]), "it has the date it was written")
	check(written > answered, "and that is after she got the address")
	OutWork.forced = -1


## The letter with the numbers for the new line comes first now. Eva's still comes, and only once.
func test_the_letter_comes_after_the_isps() -> void:
	var h: GameHost = offered()
	does(h, GoCommand.new("office"))
	does(h, RentCommand.new())
	does(h, GoCommand.new("garage"))
	does(h, OrderFibreCommand.new("foretag", "office"))
	for i: int in 5:
		end_day(h)
	var ids: Array = (firm(h)["clinic"]["letters"] as Array).map(func(letter: Dictionary) -> String: return str(letter["id"]))
	equal(ids, ["isp_office", "eva_contract_month"], "both, each once")
	OutWork.forced = -1


func _reloaded(h: GameHost, change: Callable) -> GameHost:
	var saved: Dictionary = JSON.parse_string(JSON.stringify(h.to_save()))
	change.call(saved)
	var again := GameHost.new(1)
	check(again.load_save(saved), "it loads")
	return again


## Saves from before: one where the letter came the day after, and one where the day of the answer was not written down.
func test_old_saves_in_the_middle_of_it() -> void:
	var old: GameHost = offered()
	end_day(old)
	old._sim.firm.clinic.letters.append({"id": "eva_contract_month", "day": old._sim.firm.day})
	var h: GameHost = _reloaded(old, func(_saved: Dictionary) -> void: pass)
	check(GuideSites.unread_letter(h.get_state()) != "", "it still lies there")
	for i: int in 4:
		end_day(h)
	equal((firm(h)["clinic"]["letters"] as Array).size(), 1, "and there is no other")
	h = offered()
	h._sim.firm.clinic.mail("eva_paid").erase("reply_day")
	h = _reloaded(h, func(_saved: Dictionary) -> void: pass)
	for i: int in 6:
		end_day(h)
	equal((firm(h)["clinic"]["letters"] as Array).size(), 1, "it comes there too")
	OutWork.forced = -1


## Nobody knows which day Gittan writes. The way home leads there all the same, and past every empty evening.
func test_nobody_knows_when_gittan_writes() -> void:
	var h: GameHost = wired("foretag")
	h._sim.firm.customers.of("micke")["want"] = ""
	h._sim.firm.customers.of("tomas")["want"] = ""
	_online(h)
	does(h, GoCommand.new("garage"))
	equal(Guide.step(h.get_state()), "wait_window", "what is waited for")
	var home: Dictionary = firm(h)["rest"]
	equal(home["known"], false, "the button says: until something happens")
	check(int(home["soon"]) < 0 or str(home["soon_text"]) != "", "and no other day is given away: %s" % home)
	for key: String in ["say", "ask", "task", "where"]:
		check(not _step("wait_window", key).contains("{date}"), key + " names no day")
	var marked: Array = _all_strings(Calendar.notes_of(firm(h)).values().map(func(words: PackedStringArray) -> Array: return Array(words)))
	check(not marked.any(func(words: String) -> bool: return words.contains("writes") or words.contains("window")), "it is not in the calendar")
	h = _reloaded(h, func(_saved: Dictionary) -> void: pass)
	equal([Guide.step(h.get_state()), firm(h)["rest"]], ["wait_window", home], "the same after loading")
	var came: Dictionary = rest(h)
	equal(int(firm(h)["day"]), int(home["day"]), "it goes there")
	check(types(came).has("asked_gittan") and not Guide.is_idle(Guide.step(h.get_state())), "and there is something to do")
	OutWork.forced = -1


func test_one_story_each() -> void:
	var talk: Dictionary = OutWork.read_file("res://data/office_talk.json")
	var paper: String = " ".join(_all_strings(OutWork.read_file("res://data/site_mails.json")["letters"]["gittan_terms"]))
	check(" ".join(_all_strings(talk)).contains("There are two") and paper.contains("I keep the other"), "she has the other key, and says so in both places")
	var power: String = " ".join(_all_strings(OutWork.read_file("res://data/clinic_talk.json")["birgitta"]["evening_1"]))
	check(power.contains("half past six") and " ".join(_all_strings(OutWork.read_file("res://data/friend.json")["online"]["keep_on_after"])).contains("half past six"), "the power came back at one time")
	var come: Array = (OutWork.read_file("res://data/clinic_talk.json")["phone_eva"]["say"] as Array).filter(func(one: Dictionary) -> bool: return str(one["id"]) == "come")
	check(str(come[0]["you"]).contains("two hours"), "she is told about two hours before the work")


## She asks and answers herself in two mails and no more: the yes to the offer, and the answer about the garage.
func test_eva_answers_herself_in_two() -> void:
	var own := RegEx.create_from_string("\\? (Yes|No|It is|It does|We are|They do|A little|I hope|I suppose|I think|I thought|I don't|She never|You would)\\b")
	var found: Array[String] = []
	var mails: Dictionary = OutWork.read_file("res://data/site_mails.json")["mails"]
	for id: String in mails:
		if str(mails[id]["from"]) == "Eva Norling" and own.search(" ".join(_all_strings(mails[id]))) != null:
			found.append(id)
	equal(found, ["eva_yes_month", "eva_yes_visit", "eva_paid"], "only one of the first two comes")


## He says it about the school's box, when the time has been made shorter and at no other time.
func test_a_shorter_time_at_the_school() -> void:
	var h: GameHost = offered()
	var state: Dictionary = h.get_state().duplicate(true)
	var most: int = 0
	for facts: Dictionary in OutWork.read_file("res://data/sites.json")["school"]["devices"]:
		if str(facts["id"]) == "s_box":
			most = int(facts["lan"]["dhcp"]["minutes"])
	check(most > 480, "eight days from the start: %d" % most)
	state["devices"]["s_box"] = {"nets": [{"dhcp": {"minutes": most}}]}
	for one: Array in [["school", most, false], ["school", 480, true], ["school", most * 2, false], ["school", 0, false], ["garage", 480, false]]:
		state["place"]["at"] = one[0]
		state["devices"]["s_box"]["nets"][0]["dhcp"]["minutes"] = one[1]
		equal(SiteLines.remarks(state).has("lease_shorter"), one[2], str(one))
	state["place"]["at"] = "school"
	state["devices"]["s_box"]["nets"][0]["dhcp"]["minutes"] = 480
	state["firm"]["seen"]["remark_lease_shorter"] = true
	check(not SiteLines.remarks(state).has("lease_shorter"), "once")
	OutWork.forced = -1
