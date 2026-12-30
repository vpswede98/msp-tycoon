extends "res://tests/case_clinic.gd"
## What the evenings of chapter 2, stage (a), are made of: dates that agree, sums that add up, who tells what, and
## nothing said that is not so.


# ---------------------------------------------------------------------------
# The night and the morning after

## Somebody who went home month after month after the night is not called about a power cut from last year.
func test_an_old_night_is_not_what_she_rings_about() -> void:
	for days: int in [10, 14, 15, 40, 370]:
		var h: GameHost = _open()
		h._sim.firm.night_call.day -= days
		rest(h)
		equal(firm(h)["clinic"]["state"], "rang", "%d days: she rings" % days)
		var old: bool = int(firm(h)["day"]) - h._sim.firm.night_call.day > 14
		var gone: int = int(firm(h)["day"]) - 2 if old else h._sim.firm.night_call.day + 1
		equal(str(PlaceTalk.opening(h.get_state())[1]).contains("We have just had"), old, "%d days: what she says" % days)
		rest(h)
		equal(firm(h)["clinic"]["state"], "rang", "%d days: nobody answered, so she rings again" % days)
		does(h, AnswerPhoneCommand.new("come"))
		does(h, GoCommand.new("clinic"))
		does(h, TalkCommand.new("birgitta"))
		equal(firm(h)["clinic"]["called_day"], gone, "%d days: and it is still the same night" % days)
		check(" ".join(PackedStringArray(PlaceTalk.lines(h.get_state(), "birgitta", "evening_1/first"))).contains(" and %s." % GameDate.of(gone)["weekday_name"]), "%d days: Birgitta says that day" % days)
		var loaded: GameHost = host(5)
		check(loaded.load_save(JSON.parse_string(JSON.stringify(h.to_save())) as Dictionary), "%d days: loads" % days)
		equal(loaded.get_state(), h.get_state(), "%d days: the same after loading" % days)
	OutWork.forced = -1


## Whatever day the night fell on, Birgitta and her notebook say the same, and it can be true.
func test_the_morning_on_every_day() -> void:
	var h: GameHost = called()
	var saturday: int = h._sim.firm.night_call.day + 1
	equal(firm(h)["clinic"]["called_day"], saturday, "the day the clinic lost its contact")
	var christmas: int = saturday
	while not GameDate.is_holiday(christmas) or GameDate.weekday_of(christmas) >= 5:
		christmas += 1
	for morning: int in [saturday, saturday + 1, saturday + 2, saturday + 3, saturday + 4, saturday + 5, saturday + 6, christmas]:
		h._sim.firm.night_call.day = morning - 1
		var state: Dictionary = h.get_state()
		var date: String = str(GameDate.of(morning)["text"])
		var told: String = " ".join(PackedStringArray(PlaceTalk.lines(state, "birgitta", "evening_1/first")))
		check(told.contains("between %s and %s." % [GameDate.of(morning - 1)["weekday_name"], GameDate.of(morning)["weekday_name"]]), date + ": which night it was")
		var closed: bool = GameDate.weekday_of(morning) == 6 or GameDate.is_holiday(morning)
		equal([told.contains("Saturday mornings"), told.contains("We were closed")], [GameDate.weekday_of(morning) == 5 and not closed, closed], date + ": what sort of day")
		check(not told.contains("  ") and not told.contains("{"), date + ": no gaps")
		var book: Dictionary = SiteMail.notebook(state).filter(func(day: Dictionary) -> bool: return int(day["day"]) == morning)[0]
		equal(book["date"], date, "the heading")
		var written: String = JSON.stringify(book["lines"])
		equal([written.contains("The first patient"), written.contains("went home")], [not closed, closed], date + ": patients or not")
	OutWork.forced = -1


func test_the_notebook_has_a_date_for_every_day() -> void:
	var h: GameHost = _apart()
	var days: Array = SiteMail.notebook(h.get_state())
	equal(days.map(func(day: Dictionary) -> String: return str(day["date"])), ["Saturday 26 April", "Monday 28 April", "Wednesday 30 April", "Monday 12 May"], "in order, each once")
	check(days.all(func(day: Dictionary) -> bool: return not (day["lines"] as Array).is_empty()), "none of them empty")
	equal((days[2]["lines"] as Array).filter(func(line: Dictionary) -> bool: return bool(line["tick"])).size(), 6, "six ticks")
	OutWork.forced = -1


# ---------------------------------------------------------------------------
# The electricity meter

## Nobody is needed when all came back. What did not come back breaks in on the way.
func test_the_meter_passes_by() -> void:
	for saved: bool in [true, false]:
		var h: GameHost = _paid(saved)
		var last: Dictionary = {}
		while int(firm(h)["day"]) < 105:
			last = rest(h)
		var event: Array = (last["events"] as Array).filter(func(one: Dictionary) -> bool: return str(one["type"]).begins_with("meter"))
		equal([event[0]["type"], int(firm(h)["day"]) == 105], ["meter_ok" if saved else "meter", not saved], "saved: %s" % saved)
		var card: String = "\n".join(DayCard.lines(h.get_state(), last, {}, {}))
		equal(card.contains("everything came back by itself"), saved, "the card says so: " + card)
	OutWork.forced = -1


## The clinic has paid, Micke has his memory and Eva has her answer.
func _paid(saved: bool = true, contract: String = "month", route: Array = []) -> GameHost:
	var h: GameHost = _apart(contract, saved, route)
	does(h, InvoiceClinicCommand.new("visit"))
	does(h, InvoiceClinicCommand.new("job"))
	while str(firm(h)["clinic"]["state"]) != "paid":
		end_day(h)
	_more_for_micke(h)
	does(h, ReplyMailCommand.new("eva_paid", "garage"))
	return h


func _more_for_micke(h: GameHost) -> void:
	var forum: String = machine_id(h, "micke")
	var now: Dictionary = (device(h, "server")["machines"] as Array).filter(func(made: Dictionary) -> bool: return str(made["id"]) == forum)[0]
	does(h, SetMachinePowerCommand.new(forum, false))
	does(h, SetMachineCommand.new(forum, 512, int(now["disk"]), str(now["ip"]), str(now["mask"]), str(now["gateway"])))
	does(h, SetMachinePowerCommand.new(forum, true))
	does(h, AskMickeCommand.new())


## To the 15th, when Tomas has moved, and his rule is put right.
func test_going_home_without_saving() -> void:
	var h: GameHost = _paid(false)
	check(not SiteLines.remarks(h.get_state()).any(func(id: String) -> bool: return id.contains("saved")), "nobody scolds")
	for text: String in [SiteLines.step(h.get_state(), {}, "save_air", "say"), SiteLines.step(h.get_state(), {}, "save_air", "task"), SiteLines.step(h.get_state(), {}, "save_air", "where"), SiteLines.hint(h.get_state(), {}, "save_air", 0)]:
		check(not text.contains("Save"), "he says what to look at, and not what to press: " + text)
	check(SiteLines.hint(h.get_state(), {}, "save_air", 1).contains("Save button"), "until he is asked again")
	OutWork.forced = -1


# ---------------------------------------------------------------------------
# Money

## The figures on Gittan's paper add up, and they are what the months turn out to be.
func test_our_own_figures() -> void:
	for contract: String in ["month", "visit"]:
		var h: GameHost = _paid(true, contract)
		var office: Dictionary = firm(h)["office"]
		equal(int(office["each_month"]), int(office["month_in"]) - int(office["month_out"]) + (1900 if contract == "month" else 0) - 1600 - 495, "they add up")
		does(h, GoCommand.new("office"))
		does(h, TalkCommand.new("gittan"))
		equal(SiteLines.remarks(h.get_state()).has("room_minus"), false, "not before the paper is read")
		does(h, NoteSeenCommand.new("paper_gittan"))
		equal(SiteLines.remarks(h.get_state()).has("room_minus"), contract == "visit", "he says when it is a minus")
		check(("\n".join(PackedStringArray(SiteMail.letter(h.get_state(), {}, "gittan_terms")["own"]))).contains("Short every month" if contract == "visit" else "Left every month"), "on the paper")
		does(h, RentCommand.new())
		does(h, GoCommand.new("garage"))
		does(h, OrderFibreCommand.new("foretag", "office"))
		_tomas_moved(h)
		while int(firm(h)["day"]) < 118:
			end_day(h)
		var may: Dictionary = (firm(h)["months"] as Array)[-1]
		var once: Array = (may["lines"] as Array).filter(func(line: Dictionary) -> bool: return str(line["kind"]) == "once" and line.has("work")).map(func(line: Dictionary) -> int: return int(line["amount"]))
		equal(once, [900, 4800], "what is paid once is not in the month")
		check(int(may["in"]) < 5000, "nobody is misled by it")
		equal(Guide.step(h.get_state()), "stage_month" if contract == "month" else "stage_month_soon", "and he says what comes")
		while int(firm(h)["day"]) < 149:
			end_day(h)
		var june: Dictionary = (firm(h)["months"] as Array)[-1]
		equal(int(june["in"]) - int(june["out"]), int(office["each_month"]), "June is what the paper said")
	OutWork.forced = -1


## She asks when the first month after the work is over.
func test_eva_asks_on_the_first_25th() -> void:
	var h: GameHost = _paid(true, "visit")
	_tomas_moved(h)
	while int(firm(h)["day"]) < 118:
		check((firm(h)["clinic"]["mails"] as Array).all(func(mail: Dictionary) -> bool: return str(mail["id"]) != "eva_ask_again"), "not yet")
		end_day(h)
	check((firm(h)["clinic"]["mails"] as Array).any(func(mail: Dictionary) -> bool: return str(mail["id"]) == "eva_ask_again"), "on 25 May")
	does(h, ReadPageCommand.new())
	equal(Guide.step(h.get_state()), "read_contract", "what they agreed on comes first")
	does(h, NoteSeenCommand.new("read_eva_contract_visit"))
	equal(Guide.step(h.get_state()), "ask_again_eva", "after the page")
	OutWork.forced = -1


## Without the room somebody asks something on the evenings that had only a number or a page in them.
func test_the_questions_without_the_room() -> void:
	var h: GameHost = _paid()
	_tomas_moved(h)
	refused(h.submit(ReplyMailCommand.new("birgitta_socket", "yes")), "UNKNOWN_LINE", "one of hers", "choice")
	does(h, ReplyMailCommand.new("birgitta_socket", "ring"))
	while int(firm(h)["day"]) < 118:
		end_day(h)
	does(h, ReadPageCommand.new())
	does(h, NoteSeenCommand.new("read_eva_contract_month"))
	equal(Guide.step(h.get_state()), "answer_gittan", "she wants to know")
	does(h, GoCommand.new("office"))
	does(h, RentCommand.new())
	does(h, GoCommand.new("garage"))
	equal(Guide.step(h.get_state()), "office_line", "renting it is an answer")
	check(SiteMail.mails(h.get_state()).filter(func(mail: Dictionary) -> bool: return str(mail["id"]) == "gittan_keep")[0].get("actions", []).is_empty(), "and the buttons are gone")
	reloaded(h)
	OutWork.forced = -1


# ---------------------------------------------------------------------------
# What Zeb saw

func test_zeb_tells_in_every_way() -> void:
	for way: String in ["A", "B", "C", "D"]:
		var h: GameHost = called()
		does(h, TalkCommand.new("zeb"))
		_mend(h, way)
		does(h, ShowWorkCommand.new("mended"))
		var said: String = ""
		for turn: int in 3:
			said += " ".join(PlaceTalk.lines(h.get_state(), "zeb", str(does(h, TalkCommand.new("zeb"))["topic"])))
		check(said.contains("192.168.1.20") and not said.contains("null"), way + ": " + said)
		equal(SiteTalk.says(h.get_state(), "zeb"), ["tell", "later"] as Array[String], way + ": something to say to him")
		does(h, GoCommand.new("garage"))
		end_day(h)
		var mail: Dictionary = (firm(h)["clinic"]["mails"] as Array)[-1]
		equal(mail["id"], "eva_zeb" if OutWork.is_ok(firm(h)["clinic"], "guest_out") else "eva_off_zeb", way + ": what she writes")
		equal(GuideSites.targets(h.get_state(), "offer")["kind"], "pc", way + ": her mail is read first")
		equal(SiteLines.step(h.get_state(), {}, "offer", "where").contains("mail from Eva"), true, way + ": and the card says so")
	OutWork.forced = -1


func _mend(h: GameHost, way: String) -> void:
	match way:
		"A":
			does(h, SetDhcpCommand.new("k_air", false))
		"B":
			unplug(h, "k_air/lan1")
			unplug(h, "k_air/wan")
			does(h, ConnectCableCommand.new("k_desk/5", "k_air/wan"))
			does(h, SetInternetCommand.new("k_air", "auto"))
		"C":
			unplug(h, "k_desk/5")
		"D":
			equal(SiteLines.note(h.get_state(), {}, "mend").size(), 0, "no note for somebody who types nothing")
			does(h, NoteSeenCommand.new("typing_k_rec"))
			check(SiteLines.remarks(h.get_state()).has("xray_taken"), "he says that 20 is taken when a number is about to be typed in")
			equal(SiteLines.note(h.get_state(), {}, "mend").size(), 2, "and then it is on the note")
			does(h, SetPcAddressCommand.new("k_rec", "192.168.1.30", "255.255.255.0", "192.168.1.1", "198.51.100.53"))
			does(h, SetCardMachineCommand.new(false, "192.168.1.31", "255.255.255.0", "192.168.1.1"))


# ---------------------------------------------------------------------------
# In the clinic

func test_the_sockets_are_easy_to_come_across() -> void:
	var h: GameHost = asked("month")
	does(h, TalkCommand.new("birgitta"))
	equal(PlaceTalk.choices(h.get_state(), "birgitta").map(func(choice: Dictionary) -> String: return str(choice["id"])).has("sockets"), true, "it can be asked")
	var topic: String = str(does(h, TalkCommand.new("birgitta", "sockets"))["topic"])
	check(" ".join(PlaceTalk.lines(h.get_state(), "birgitta", topic)).contains("behind the aquarium"), "and answered")
	equal([SiteTalk.says(h.get_state(), "birgitta"), SiteTalk.topic(h.get_state(), "birgitta") != "evening_3/sockets"], [[] as Array[String], true], "once")
	h = asked("month")
	does(h, TalkCommand.new("birgitta"))
	equal(does(h, TalkCommand.new("birgitta"))["topic"], "evening_3/sockets", "or she says it by herself")
	OutWork.forced = -1


func test_what_an_address_was_before() -> void:
	var h: GameHost = called()
	does(h, LookCommand.new("k_rec"))
	equal(firm(h)["clinic"]["was_ip"]["k_rec"], [], "nothing before the first time")
	does(h, SetPcAddressCommand.new("k_rec", "192.168.1.30", "255.255.255.0", "192.168.1.1"))
	does(h, LookCommand.new("k_rec"))
	does(h, LookCommand.new("k_rec"))
	does(h, SetPcAddressCommand.new("k_rec", "192.168.1.31", "255.255.255.0", "192.168.1.1"))
	does(h, LookCommand.new("k_rec"))
	equal([firm(h)["clinic"]["was_ip"]["k_rec"], firm(h)["clinic"]["seen_ip"]["k_rec"]], [["192.168.0.100", "192.168.1.30"], "192.168.1.31"], "oldest first, each once")
	reloaded(h)
	OutWork.forced = -1


func test_the_routers_list_corrects_the_drawing() -> void:
	var h: GameHost = called()
	does(h, LookCommand.new("k_rec"))
	var old: String = str(firm(h)["clinic"]["seen_ip"]["k_rec"])
	does(h, SetDhcpCommand.new("k_air", false))  # until now the wireless box has lent it its address
	does(h, SetRouterLanCommand.new("k_router", "192.168.7.1", "255.255.255.0"))
	does(h, SetDhcpCommand.new("k_router", true, "192.168.7.100", "192.168.7.150"))
	var now: String = str(h.get_state()["devices"]["k_rec"]["ports"]["eth0"]["ip"])
	check(now.begins_with("192.168.7."), "it has been lent another: " + now)
	equal(firm(h)["clinic"]["seen_ip"]["k_rec"], old, "not before somebody reads")
	does(h, LookCommand.new("k_router"))
	equal([firm(h)["clinic"]["seen_ip"]["k_rec"], firm(h)["clinic"]["was_ip"]["k_rec"]], [now, [old]], "the list says so")
	check(not (firm(h)["clinic"]["looked"] as Array).has("k_card"), "and nothing new is drawn")
	reloaded(h)
	OutWork.forced = -1


func test_the_card_machine_is_no_pc() -> void:
	var h: GameHost = called()
	for wrong: Array in [["192.168.9.1", "GATEWAY_OFF_NETWORK"], ["192.168.1.31", "BAD_GATEWAY"]]:
		var no: Dictionary = h.submit(SetCardMachineCommand.new(false, "192.168.1.31", "255.255.255.0", wrong[0]))
		refused(no, wrong[1], "a gateway that cannot be", "gateway")
		check(str(no["text"]).contains("card machine") and not str(no["text"]).contains("PC"), str(no["text"]))
	OutWork.forced = -1


# ---------------------------------------------------------------------------
# At the new office

func _online() -> GameHost:
	var h: GameHost = _paid()
	does(h, GoCommand.new("office"))
	does(h, RentCommand.new())
	does(h, GoCommand.new("garage"))
	does(h, OrderFibreCommand.new("foretag", "office"))
	end_day(h)
	equal(Guide.step(h.get_state()), "go_desk", "the drive: Eva's letter is still in the post")
	does(h, NoteSeenCommand.new("read_eva_contract_month"))
	does(h, GoCommand.new("office"))
	does(h, SetDeskCommand.new("window"))
	does(h, PlaceDeviceCommand.new(int(GuideSites._orders(h.get_state(), "office", "arrived")[0]["id"])))
	does(h, ConnectCableCommand.new("o_fibre/lan", "o_router/wan"))
	does(h, ConnectCableCommand.new("o_pc/eth0", "o_router/lan1"))
	does(h, SetInternetCommand.new("o_router", "fixed", "203.0.113.72", "255.255.255.0", "203.0.113.1"))
	does(h, SetDhcpCommand.new("o_router", true, "192.168.1.100", "192.168.1.150"))
	ping(h, "o_pc", "stadsnat.example")
	return h


func test_a_rule_on_the_phone() -> void:
	var h: GameHost = _online()
	var server: String = str(device(h, "server")["ports"]["eth0"]["ip"])
	var wanted: Dictionary = rule(443, server, {"from": "203.0.113.72"})
	refused(h.submit(DictateRuleCommand.new(wanted)), "NOBODY", "he is still here")
	does(h, GoCommand.new("garage"))
	refused(h.submit(DictateRuleCommand.new(wanted)), "NOT_THERE", "in the garage it is typed in")
	_tomas_moved(h)
	equal(GuideSites._in_garage(h.get_state()), "sign", "the window and the server on one evening")
	does(h, GoCommand.new("clinic"))
	refused(h.submit(DictateRuleCommand.new(wanted)), "NOT_THERE", "nor from the clinic")
	does(h, GoCommand.new("office"))
	equal(h.submit(DictateRuleCommand.new(wanted), 2)["code"], "NOT_YOURS", "from somebody else")
	var before: int = (device(h, "router5")["rules"] as Array).size()
	var no: Dictionary = h.submit(DictateRuleCommand.new(rule(443, "10.9.9.9")))
	refused(no, str(no["code"]), "checked as at the router", "to_ip")
	check(str(no["code"]) != "OK", "refused")
	refused(h.submit(DictateRuleCommand.new(wanted, 999)), "UNKNOWN_RULE", "a rule that is not there")
	equal((device(h, "router5")["rules"] as Array).size(), before, "nothing has changed")
	# A wrong address is typed in as it was said, and read back as it was said.
	var wrong: Dictionary = wanted.duplicate()
	wrong["from"] = "203.0.113.99"
	var reply: Dictionary = does(h, DictateRuleCommand.new(wrong))
	var said: String = SiteLines.read_back(h.get_state(), reply)
	check(said.contains("203.0.113.99") and said.contains("443") and said.contains(server) and not said.contains("{"), said)
	check(connects(h, "o_pc", "203.0.113.58", 443)["code"] != "OK", "so it does not work")
	equal(Guide.step(h.get_state()), "office_server_stopped", "and he helps")
	does(h, DictateRuleCommand.new(wanted, int(reply["rule_id"])))
	equal((device(h, "router5")["rules"] as Array).size(), before + 1, "the same rule, put right")
	equal(connects(h, "o_pc", "203.0.113.58", 443)["code"], "OK", "it opens")
	reloaded(h)
	OutWork.forced = -1


## What Micke says about the light is so, and he stays.
func test_micke_and_the_lamp() -> void:
	for lit: bool in [true, false]:
		var h: GameHost = _online()
		if not lit:
			does(h, SetLightCommand.new(false))
		does(h, GoCommand.new("garage"))
		refused(h.submit(SetLightCommand.new(true)), "NOT_THERE", "the switch is there")
		_tomas_moved(h)
		does(h, GoCommand.new("office"))
		allow_from_office(h)
		connects(h, "o_pc", "203.0.113.58", 443)
		does(h, SetSignCommand.new("Networks"))
		does(h, GoCommand.new("garage"))
		while int(firm(h)["day"]) < 118:
			end_day(h)
		does(h, ReadPageCommand.new())
		equal(GuideSites._in_garage(h.get_state()), "micke_door", "somebody is there")
		equal(SiteLines.step(h.get_state(), {}, "micke_door", "say").contains("a light on"), lit, "what Gittan saw")
		does(h, GoCommand.new("office"))
		does(h, SetLightCommand.new(true))
		does(h, TalkCommand.new("micke"))
		equal(Guide.step(h.get_state()) != "stage_end", true, "he has not sat down")
		var topic: String = str(does(h, TalkCommand.new("micke"))["topic"])
		equal(topic, "seated", "in the chair")
		var why: String = "forum" if lit else "forum_dark"
		check(SiteTalk.says(h.get_state(), "micke").has(why), "he can be asked why he came")
		equal(" ".join(PlaceTalk.lines(h.get_state(), "micke", "say/" + why)).contains("the light was on"), lit, "and why he came")
		equal([GuideSites.step(h.get_state()), SiteLines.step(h.get_state(), {}, "stage_end", "say"), SiteTalk.present(h.get_state()).has("micke")], ["stage_end", "", true], "that is the end")
		does(h, GoCommand.new("garage"))
		equal(GuideSites.step(h.get_state()), "stage_end", "also when the player has driven home")
		reloaded(h)
	OutWork.forced = -1


func allow_from_office(h: GameHost) -> void:
	does(h, DictateRuleCommand.new(rule(443, str(device(h, "server")["ports"]["eth0"]["ip"]), {"from": "203.0.113.72"})))


## The same line is not said word for word on one evening after the other.
func test_he_varies_it() -> void:
	var h: GameHost = _online()
	h._sim.firm.office.jocke_left = true  # the evenings after the one he stood there himself
	var before: Array[String] = []
	for day: int in 3:
		h._sim.firm.clinic.trips.append({"place": "office", "day": 200 + day, "from": 0, "until": 0, "km": 0})
		for step: String in ["quiet_office", "wait_month", "quiet_garage"]:
			var said: String = SiteLines.step(h.get_state(), {}, step, "say")
			check(not before.has(said) and not said.contains("{"), step + ": " + said)
			before.append(said)
	OutWork.forced = -1



## At every step of the story: whoever drives somewhere else first is not told that nothing is waiting.
class Detours extends "res://tests/story2.gd":
	## Steps that are over by leaving: the way home itself, Jocke's question, and the room Gittan keeps until later.
	const FREE: PackedStringArray = ["home_clinic", "home_clinic_2", "home_meter", "home_meter_visit", "home_office", "save_air", "rent"]
	var tried: Dictionary = {}   ## "step at place" -> the step there
	var faults: PackedStringArray = PackedStringArray()

	func _act(step: String) -> void:
		for place: String in ["clinic", "office", "garage"]:
			_look_from(place, step)
		super(step)

	func _look_from(place: String, step: String) -> void:
		if str(h.get_state()["place"]["at"]) == place:
			return
		var copy := GameHost.new(1)
		copy.load_save(JSON.parse_string(JSON.stringify(h.to_save())) as Dictionary)
		if not bool(copy.submit(GoCommand.new(place))["ok"]):
			return
		var there: String = Guide.step(copy.get_state())
		tried["%s at %s" % [step, place]] = there
		if (there.begins_with("quiet_") or there == "stage_end") and not FREE.has(step):
			faults.append("%s, and at the %s it says %s" % [step, place, there])
		if there == "waits_elsewhere":
			var card := FriendLines.new(copy.get_state(), OutWork.read_file("res://data/friend.json"), OutWork.read_file("res://data/isp.json"), OutWork.read_file("res://data/letters.json"))
			for key: String in ["say", "ask", "task", "where"]:
				var line: String = card.step(there, key)
				if line.contains("{") or line == "":
					faults.append("%s at the %s: %s" % [step, place, line])


func test_nothing_waits_means_nothing_waits() -> void:
	for choices: Dictionary in [{}, {"hears_zeb": false, "saves": false}, {"apart": "Q", "brings": ["r5_attic"], "plan": "bas"}]:
		var story := Detours.new()
		story.route.merge(choices, true)
		story.play_on(_open())
		equal(story.faults, PackedStringArray(), "nobody is told that nothing is waiting, %s" % str(choices))
		check(story.tried.values().has("waits_elsewhere"), str(story.tried))
	OutWork.forced = -1
