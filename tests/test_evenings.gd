extends "res://tests/case_firm.gd"
## Going home until there is something to do, the time of the evening, the answer to a new
## customer, and which of our addresses a name may be offered.


## A host whose early steps are done, so that the guide follows the firm.
func _guided(stage: String) -> GameHost:
	var saved: Dictionary = at(stage).to_save()
	saved["jobs"] = [true, true, true]
	saved["firm"]["online"] = [true, true, true, true]
	(saved["firm"]["seen"] as Array).append("mail_reply_15")
	var h: GameHost = host()
	check(h.load_save(saved), "loads")
	return h


func _step(h: GameHost) -> String:
	return Guide.step(h.get_state())


func test_idle_steps_are_steps() -> void:
	for id: String in Guide.IDLE:
		check(Guide.STEPS.has(id), id)
		check(Guide.is_idle(id), id)
	for id: String in ["gittan_read", "gittan_answer", "net_fit", "month_end", "chapter_end", "trouble", "minded_read", "box_here"]:
		check(not Guide.is_idle(id), id)


func test_home_until_somebody_writes() -> void:
	var h: GameHost = _guided("micke")
	var day: int = int(firm(h)["day"])
	equal(firm(h)["rest"], {"day": day + 5, "text": GameDate.of(day + 5)["text"], "idle": true, "known": false, "waits": false, "why": "", "passes": false, "over": false, "hooks": [], "soon": -1, "soon_text": ""}, "nobody has said that somebody writes then")
	equal(does(h, EndDayCommand.new(day + 2))["days"], 2, "no further than asked")
	var reply: Dictionary = rest(h)
	equal([reply["day"], reply["days"], _step(h)], [day + 5, 3, "gittan_read"], "until she has written")
	equal(firm(h)["rest"], {"day": day + 6, "text": GameDate.of(day + 6)["text"], "idle": false, "known": true, "waits": true, "why": "", "passes": false, "over": false, "hooks": [], "soon": -1, "soon_text": ""}, "with something to do it is tomorrow")
	equal(rest(h)["days"], 1, "and then one evening is one evening")


func test_a_payment_and_a_bill_do_not_stop_it() -> void:
	var h: GameHost = _guided("gittan")
	until_asked(h, "zeb")
	serve(h, "zeb")
	var sent: int = int(firm(h)["day"])
	var due: int = GameDate.working_day_from(sent + 9)
	equal(firm(h)["rest"]["day"], due + 1, "he pays after nine days and writes the day after")
	var reply: Dictionary = rest(h)
	equal([reply["day"], event_of(reply, "paid")["day"]], [due + 1, due], "in one go, and each thing has its day")
	check(types(reply).has("net_asked"), "that is what ends it")


func test_trouble_ends_it() -> void:
	var h: GameHost = _guided("gittan")
	does(h, SetMachinePowerCommand.new(machine_id(h, "gittan"), false))
	var reply: Dictionary = rest(h)
	equal([reply["days"], _step(h)], [1, "trouble"], "she writes the first night")


func test_a_box_nobody_told_us_to_buy() -> void:
	var h: GameHost = _guided("micke")
	does(h, OrderItemCommand.new("s8"))
	equal([rest(h)["days"], _step(h)], [1, "box_here"], "it stands there")
	equal(Guide.targets(h.get_state())["kind"], "carry", "and the box has a tag")
	var said: Dictionary = firm(h)["rest"]
	equal([rest(h)["days"], _step(h)], [4, "gittan_read"], "left in its box, it is not brought up again")
	equal(said["day"], firm(h)["day"], "and the calendar said which evening that would be")


func test_nothing_on_its_way() -> void:
	OutWork.forced = 0  # chapter 1 by itself
	var h: GameHost = _guided("after")
	rest(h)
	equal(_step(h), "micke_more", "Micke wants more")
	h._sim.firm.customers.note_worked("micke", int(firm(h)["day"]), true)
	var ids: Array = FirmMail.mails(h.get_state(), JSON.parse_string(FileAccess.get_file_as_string("res://data/letters.json")), {}).map(func(mail: Dictionary) -> String: return str(mail["id"]))
	check(ids.has("micke_more") and ids.has("micke_more_done"), "what he wrote stays, and he says thanks")
	var again: GameHost = host()
	check(again.load_save(h.to_save()), "loads")
	equal(firm(again)["customers"]["micke"]["granted"], firm(h)["customers"]["micke"]["granted"], "also after loading")
	var free: GameHost = host()
	equal([rest(free)["days"], firm(free)["rest"]["day"]], [1, 2], "one evening at a time")
	OutWork.forced = -1


func test_the_month_is_on_its_way() -> void:
	var h: GameHost = _guided("moved")
	equal(_step(h), "month_page", "the 25th was the evening of the other work, so the page of March is read now")
	does(h, NoteSeenCommand.new(Guide.page_key(h.get_state())))
	equal([_step(h), GameDate.of(int(firm(h)["rest"]["day"]))["day"], firm(h)["next"]["text"], firm(h)["rest"]["known"]],
			["month_wait", 25, "the month is added up", true], "until the 25th, and Jocke has said so")
	var reply: Dictionary = rest(h)
	equal([firm(h)["date"]["day"], _step(h), types(reply).has("chapter_closed")], [25, "chapter_end", true], "one click")
	equal(Guide.targets(h.get_state()), {"kind": "thing", "thing": "cashbook"}, "and it points at the cash book")


## The least that comes in with everybody getting in: Tomas has a month for nothing.
func test_a_month_with_everybody_in_is_never_short() -> void:
	var h: GameHost = _guided("moved")
	var saved: Dictionary = h.to_save()
	saved["firm"]["customers"]["tomas"]["free_months"] = 3
	check(h.load_save(saved), "loads")
	rest(h)
	var month: Dictionary = (firm(h)["months"] as Array)[-1]
	check(int(month["in"]) > int(month["out"]), "%d in, %d out" % [month["in"], month["out"]])
	equal(firm(h)["chapter"]["state"], "closed", "so it closes")


func test_the_clock() -> void:
	var h: GameHost = host()
	equal(firm(h)["clock"], 16 * 60 + 10, "every evening begins")
	cable(h, "pc1/eth0", "switch/1")
	equal(firm(h)["clock"], 972, "a cable")
	cable(h, "pc1/eth0", "switch/2")
	equal(firm(h)["clock"], 972, "nothing that is refused takes time")
	pc(h, "pc1", "192.168.1.10")
	ping(h, "pc1", "192.168.1.20")
	equal(firm(h)["clock"], 976, "an address and a ping")
	pc(h, "pc2", "192.168.1.20")
	equal(firm(h)["clock"], 976, "Jocke sets his own PC while you do something else")
	end_day(h)
	equal(firm(h)["clock"], 970, "the next evening")
	for i: int in 300:
		cable(h, "pc1/eth0", "switch/1")
		unplug(h, "pc1/eth0")
	equal(firm(h)["clock"], 1439, "it never gets past midnight")
	equal([GameDate.time_text(970), GameDate.time_text(1600), GameDate.minutes_of("02:40")], ["16:10", "02:40", 160], "as text")


func test_an_answer_comes_first() -> void:
	var h: GameHost = _guided("micke")
	refused(h.submit(AnswerCustomerCommand.new("gittan")), "NOT_WRITTEN", "before she has written", "customer")
	refused(h.submit(AnswerCustomerCommand.new("lasse")), "UNKNOWN_CUSTOMER", "somebody else", "customer")
	refused(h.submit(AnswerCustomerCommand.new("micke")), "ALREADY_ANSWERED", "Micke was told in the garage", "customer")
	equal(person(h, "gittan")["needs"], {}, "nothing to say yet")
	until_asked(h, "gittan")
	equal(person(h, "gittan")["needs"], {"memory": 128, "disk": 10, "system": "barkbat", "system_name": "Barkbåt Linux 2.6", "systems": ["barkbat", "tjader"],
			"doors": [{"proto": "tcp", "port": 80, "inside": 80}]}, "from the day she writes")
	does(h, NoteSeenCommand.new("mail_gittan"))
	equal(_step(h), "gittan_answer", "first an answer")
	refused(h.submit(AskCustomerCommand.new("gittan")), "NOT_ANSWERED", "a try", "customer")
	refused(h.submit(PointNameCommand.new("gittan")), "NOT_ANSWERED", "a name", "customer")
	var reply: Dictionary = does(h, AnswerCustomerCommand.new("gittan"))
	equal([reply["answered_at"], reply["reply_at"]], [976, 985], "six minutes to write, and she takes nine")
	equal([person(h, "gittan")["answered_day"], person(h, "gittan")["answered_at"], person(h, "gittan")["reply_at"], firm(h)["clock"]], [int(firm(h)["day"]), 976, 985, 985], "in the state")
	equal(_step(h), "gittan_address", "and then the work")
	refused(h.submit(AnswerCustomerCommand.new("gittan")), "ALREADY_ANSWERED", "twice", "customer")
	serve(h, "gittan")
	check(int(person(h, "gittan")["reached_at"]) > 976, "she got in later the same evening")


func test_the_line_on_the_invoice() -> void:
	var h: GameHost = at("apart")
	until_asked(h, "tomas")
	machine_for(h, "tomas")
	door_for(h, "tomas", 2)
	ask(h, "tomas")
	does(h, PointNameCommand.new("tomas", SECOND))
	ask(h, "tomas")
	refused(h.submit(SendInvoiceCommand.new("tomas", "x".repeat(41))), "BAD_NOTE", "too long", "note")
	refused(h.submit(SendInvoiceCommand.new("tomas", "one\ntwo")), "BAD_NOTE", "two lines", "note")
	does(h, SendInvoiceCommand.new("tomas", "  Nightly COPY of the files "))
	var sent: Dictionary = (firm(h)["invoices"] as Array)[-1]
	equal([sent["note"], sent["noted"]], ["Nightly COPY of the files", "yes"], "what he asked for")
	var again: GameHost = host()
	check(again.load_save(JSON.parse_string(JSON.stringify(h.to_save()))), "loads")
	equal(again.get_state(), h.get_state(), "saved, time and all")


func test_which_address_a_name_may_get() -> void:
	var h: GameHost = _guided("micke")
	until_asked(h, "gittan")
	equal(Guide.name_choices(h.get_state(), "gittan"), [] as Array[String], "our only one is Micke's on port 80")
	second_address(h)
	machine_for(h, "gittan")
	equal([Guide.hint(h.get_state(), "gittan"), Guide.name_choices(h.get_state(), "gittan")], ["door", [] as Array[String]], "no rule leads to her yet")
	door_for(h, "gittan", 2)
	equal([Guide.hint(h.get_state(), "gittan"), Guide.name_choices(h.get_state(), "gittan")], ["name", [SECOND] as Array[String]], "now one does, and it is not where her name leads")
	does(h, AnswerCustomerCommand.new("gittan"))
	does(h, PointNameCommand.new("gittan", SECOND))
	equal(ask(h, "gittan")[-1]["code"], "OK", "she gets in")
	does(h, SendInvoiceCommand.new("gittan"))
	equal(Guide.name_choices(h.get_state(), "gittan"), [] as Array[String], "she has it")
	equal(Guide.name_choices(h.get_state(), "micke"), [] as Array[String], "and 80 there is hers")
	until_paid(h, "gittan")
	var micke: int = int(rule_for(h, "micke", 80)["id"])
	does(h, ChangeRuleCommand.new("router5", micke, rule(80, "192.168.1.99")))
	equal(Guide.name_choices(h.get_state(), "gittan"), [] as Array[String], "Micke's stays Micke's while his rule leads nowhere")
	does(h, ChangeRuleCommand.new("router5", micke, rule(80, HOME["micke"])))
	until_asked(h, "zeb")
	machine_for(h, "zeb")
	var way_in: int = allow(h, 28500, HOME["zeb"], {"proto": "udp"})
	equal([Guide.hint(h.get_state(), "zeb"), Guide.name_choices(h.get_state(), "zeb")], ["ask", [] as Array[String]], "his name leads there already")
	does(h, ChangeRuleCommand.new("router5", way_in, rule(28500, HOME["zeb"], {"proto": "udp", "outside": 2})))
	equal([Guide.hint(h.get_state(), "zeb"), Guide.name_choices(h.get_state(), "zeb")], ["name", [SECOND] as Array[String]], "through the second one is as good, and he has to know")


func test_a_rule_that_lets_everybody_in() -> void:
	var h: GameHost = at("apart")
	until_asked(h, "tomas")
	machine_for(h, "tomas")
	var id: int = allow(h, 22, HOME["tomas"], {"outside": 2})
	equal([Guide.hint(h.get_state(), "tomas"), Guide.name_choices(h.get_state(), "tomas")], ["door", [SECOND] as Array[String]], "it leads to him, and to anyone else")
	does(h, ChangeRuleCommand.new("router5", id, rule(22, HOME["tomas"], {"outside": 2, "from": str(person(h, "tomas")["only_from"])})))
	equal([Guide.hint(h.get_state(), "tomas"), Guide.name_choices(h.get_state(), "tomas")], ["name", [SECOND] as Array[String]], "only him, and his name leads to the first address")


func test_a_name_that_is_not_ours() -> void:
	var h: GameHost = at("tomas")
	until_asked(h, "ingegerd")
	equal(Guide.name_choices(h.get_state(), "ingegerd"), [] as Array[String], "nothing to lead to yet")
	parts_in(h)
	machine_for(h, "ingegerd")
	equal(Guide.name_choices(h.get_state(), "ingegerd"), [FIRST, SECOND] as Array[String], "Per has it wrong, so any of ours is better")
	door_for(h, "ingegerd", 1)
	equal(Guide.name_choices(h.get_state(), "ingegerd"), [FIRST] as Array[String], "the one with the rule")
	does(h, AnswerCustomerCommand.new("ingegerd"))
	does(h, PointNameCommand.new("ingegerd", FIRST))
	equal(Guide.name_choices(h.get_state(), "ingegerd"), [] as Array[String], "and then none")


## Told about half an hour, and it took nearly five. The mail about it waits for the evening the
## month is added up. Whoever was told nothing has a complaint to read the day after.
func test_a_late_night_is_read_about_at_the_end_of_the_month() -> void:
	var h: GameHost = _guided("ingegerd")
	rest(h)
	does(h, NoteSeenCommand.new("tyre_note"))
	equal(_step(h), "shelf_order", "the tyres are wanted back")
	var id: int = int(does(h, OrderItemCommand.new("shelf"))["order_id"])
	equal(_step(h), "shelf_up", "the shelf is here the same evening")
	does(h, PlaceDeviceCommand.new(id))
	does(h, PlanStopCommand.new(["move"], "tonight", true))
	var night: int = int(firm(h)["day"])
	equal([firm(h)["rest"]["day"], firm(h)["rest"]["known"]], [int(firm(h)["rest"]["day"]), true], "the day is known")
	var reply: Dictionary = rest(h)
	check(not (reply["months"] as Array).is_empty(), "the month is added up that evening")
	equal([int(reply["days"]) > 1, _step(h), Guide.late_for(h.get_state())], [true, "late_read", "tomas"], "he had been told, and it was off when he copied")
	equal([person(h, "tomas")["free_months"], Guide.minded_by(h.get_state())], [0, ""], "he does not mind")
	does(h, NoteSeenCommand.new("mail_tomas_late_%d" % night))
	check(_step(h) in ["month_page", "chapter_end"], "read, and then the month: " + _step(h))
	does(h, NoteSeenCommand.new(Guide.page_key(h.get_state())))
	check(_step(h) != "late_read", "read")


## The mail about a stop is read before the work goes on, but not before somebody gets in again.
func test_what_goes_before_a_mail_about_a_stop() -> void:
	var h: GameHost = _guided("zeb")
	new_boxes(h, false)
	equal(_step(h), "minded_read", "before the VLAN work")
	var machine_id_of: String = machine_id(h, "gittan")
	does(h, SetMachinePowerCommand.new(machine_id_of, false))
	check(_step(h) != "minded_read", "somebody is cut off: " + _step(h))
	does(h, SetMachinePowerCommand.new(machine_id_of, true))
	equal(_step(h), "minded_read", "and back")


func test_a_new_address_that_stays() -> void:
	var h: GameHost = host()
	online(h, "bas", "auto")
	_first_customer(h)
	var saved: Dictionary = h.to_save()
	saved["jobs"] = [true, true, true]
	saved["firm"]["online"] = [true, true, true, true]
	(saved["firm"]["seen"] as Array).append("mail_reply_15")
	check(h.load_save(saved), "loads")
	does(h, ChangePlanCommand.new("foretag"))
	end_day(h)
	equal([_step(h), Guide.in_trouble(h.get_state()), person(h, "micke")["trouble"]], ["address_stays", "micke", {}], "before Micke has noticed")
	equal(Guide.name_choices(h.get_state(), "micke"), [FIRST] as Array[String], "and there is something to send him")
	does(h, PointNameCommand.new("micke", FIRST))
	equal(Guide.in_trouble(h.get_state()), "", "done")


func test_holidays() -> void:
	for date: Array in [[2008, 3, 21], [2008, 3, 23], [2008, 3, 24], [2008, 5, 1], [2008, 5, 11], [2008, 6, 6], [2008, 12, 25], [2008, 12, 26], [2009, 1, 1],
			[2009, 1, 6], [2009, 4, 10], [2009, 4, 13], [2009, 5, 21], [2010, 4, 5], [2011, 4, 25]]:
		check(GameDate.is_holiday(GameDate.day_of(date[0], date[1], date[2])), "a holiday: " + str(date))
	for date: Array in [[2008, 3, 20], [2008, 3, 25], [2008, 4, 25], [2009, 3, 20]]:
		check(GameDate.is_working_day(GameDate.day_of(date[0], date[1], date[2])), "a working day: " + str(date))
	equal(GameDate.of(GameDate.working_day_from(GameDate.day_of(2008, 3, 21)))["text"], "Tuesday 25 March", "after Easter")
	var f := Firm.new()
	f.day = GameDate.day_of(2008, 3, 20)
	equal([GameDate.of(f.delivery_day("mem2"))["text"], f.delivery_day("shelf"), f.delivery_day("t140")], ["Tuesday 25 March", f.day, f.day + 1], "the shop is closed over Easter")


func test_when_micke_was_answered() -> void:
	var h: GameHost = host()
	equal(Guide.reply_times(h.get_state()), {"at": -1, "back_at": -1}, "not yet")
	does(h, NoteSeenCommand.new(Guide.REPLY_KEY + "0"))
	equal(Guide.reply_times(h.get_state()), {"at": 976, "back_at": 981}, "he takes five minutes")
	does(h, NoteSeenCommand.new(Guide.REPLY_KEY + "0"))
	var again: GameHost = host()
	check(again.load_save(JSON.parse_string(JSON.stringify(h.to_save()))), "loads")
	equal([Guide.reply_times(again.get_state()), firm(again)["clock"]], [{"at": 976, "back_at": 981}, 981], "once, and saved")


func test_the_sums_of_the_month() -> void:
	equal(Guide.month_values(host().get_state()), {}, "none yet")
	var v: Dictionary = Guide.month_values(at("closed").get_state())
	equal([v["month_in"], v["month_out"]], ["1\u00a0%d\u00a0kr" % (int(v["in"]) - 1000), "%d\u00a0kr" % v["out"]], "as text")


func test_the_ports_that_are_left() -> void:
	var h: GameHost = at("zeb")
	new_boxes(h)
	does(h, SetVlanCommand.new("switch", 10, "Servers"))
	var plan: Dictionary = {"step": "net_server", "vlan": 10, "link": {"port": "9"}}
	equal(ApartPlan._ports_text(h.get_state(), plan, "x"), "port 5 and port 9", "both")
	does(h, SetPortVlanCommand.new("switch", "9", "access", 10))
	equal(ApartPlan._ports_text(h.get_state(), plan, "x"), "port 5", "the server's")
