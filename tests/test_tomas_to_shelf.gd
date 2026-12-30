extends "res://tests/case_firm.gd"
## What is said and written from Tomas's first mail to the shelf: nothing of a mail before it is
## read, no way before a try, and only what is so.


## His own rule on the first address, over Micke's: he gets in, and a stranger lands at Micke's.
func test_his_wife_got_to_micke() -> void:
	var h: GameHost = at("zeb")
	until_asked(h, "tomas")
	answer(h, "tomas")
	machine_for(h, "tomas")
	door_for(h, "tomas", 1)
	var his: int = int(rule_for(h, "tomas", 22)["id"])
	while int(device(h, "router5")["rules"][0]["id"]) != his:
		does(h, MoveRuleCommand.new("router5", his, -1))
	does(h, PointNameCommand.new("tomas"))
	equal(ask(h, "tomas")[-1]["code"], "OK", "he gets in, and only he")
	equal(person(h, "tomas")["beside"], "micke", "a stranger ends up at Micke's")
	check(_text_of(h, "tomas_works").contains("another customer"), "his mail says what she saw")
	var other: GameHost = at("tomas")
	equal(person(other, "tomas")["beside"], "", "on an address of his own nobody answers her")
	check(not _text_of(other, "tomas_works").contains("another customer"), "and his mail says so")


func test_the_card_waits_for_the_mail() -> void:
	var h: GameHost = _guided("zeb")
	until_asked(h, "tomas")
	equal(Guide.step(h.get_state()), "tomas_read", "his mail has not been opened")
	for word: String in ["40", "399", "copy", "backup", "office"]:
		check(not _told(h, "tomas_read").to_lower().contains(word), "'%s' is in the mail" % word)


func test_the_way_comes_when_asked_for() -> void:
	var h: GameHost = _guided("zeb")
	until_asked(h, "tomas")
	does(h, NoteSeenCommand.new("mail_tomas"))
	answer(h, "tomas")
	machine_for(h, "tomas")
	equal(Guide.step(h.get_state()), "tomas_work", "the rule is next")
	var lines: FriendLines = _lines(h)
	var card: String = lines.step("tomas_work", "where")
	check(not card.contains("Came in at") and not card.contains("Action"), "the card says what has to be reached: " + card)


func test_paid_when_the_post_has_come() -> void:
	var customers: Customers = ((at("zeb").get("_sim") as NetworkSim).firm as Firm).customers
	const SUNDAY := 48  # 16 March
	equal(customers.pay_day("tomas", SUNDAY), SUNDAY + 2, "posted on a Sunday, there on Monday, paid on Tuesday")
	equal(customers.pay_day("tomas", SUNDAY + 1), SUNDAY + 2, "posted on a Monday")


func test_ingegerd_sends_paper_first() -> void:
	var h: GameHost = _guided("tomas")
	until_asked(h, "ingegerd")
	does(h, NoteSeenCommand.new("mail_ingegerd"))
	equal(Guide.step(h.get_state()), "ingegerd_read", "the letter is not read yet")
	equal(Guide.targets(h.get_state())["thing"], "paper_letter", "and it is what is marked")
	does(h, NoteSeenCommand.new("letter_ingegerd"))
	equal(Guide.step(h.get_state()), "ingegerd_answer", "both are read")
	answer(h, "ingegerd")
	equal(_lines(h).step("full_order", "where").contains(" 0 GB"), false, "'no disk', not '0 GB'")


func test_her_page_opens_from_the_mail() -> void:
	var h: GameHost = at("ingegerd")
	var page: Array = _mail(h, "ingegerd_works").get("actions", [])
	equal(page.map(func(action: Dictionary) -> String: return str(action["id"])), ["page"], "a button for the page")
	var words: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/heritage_page.json"))
	equal((words["backs"] as Array).filter(func(back: Dictionary) -> bool: return back.has("right")).size(), 2, "she found two mistakes")
	check(str(page[0]["text"]).contains(str(Guide.machine_of(h.get_state(), "ingegerd")["ip"])), "at the machine's own address")
	equal(does(h, ConnectCommand.new("pc1", str(HOME["ingegerd"]), 80))["connect"]["code"], "OK", "it answers from in here")
	does(h, SetPowerCommand.new(false))
	check(str(does(h, ConnectCommand.new("pc1", str(HOME["ingegerd"]), 80))["connect"]["code"]) != "OK", "not while the server is off")


## The month's page is offered on the 25th, and waits while they stay for the server.
func test_the_month_waits_for_the_server() -> void:
	var h: GameHost = _guided("tomas")
	until_asked(h, "ingegerd")
	for paper: String in ["mail_ingegerd", "letter_ingegerd"]:
		does(h, NoteSeenCommand.new(paper))
	answer(h, "ingegerd")
	for item: String in ["mem2", "disk146"]:
		does(h, OrderItemCommand.new(item))
	while int(firm(h)["date"]["day"]) != 25:
		end_day(h)
	equal([Guide.is_page_new(h.get_state()), Guide.step(h.get_state())], [true, "full_fit"], "the parts first")
	does(h, PlanStopCommand.new(["mem2", "disk146"], "tonight", true, true))
	equal(Guide.step(h.get_state()), "fit_off", "at eleven")
	does(h, SetPowerCommand.new(false))
	does(h, DoStopCommand.new())
	does(h, SetPowerCommand.new(true))
	equal(Guide.step(h.get_state()), "stop_tonight", "home, and no page at midnight")
	end_day(h)
	equal([Guide.is_page_new(h.get_state()), Guide.step(h.get_state())], [true, "ingegerd_work"], "it still waits")


func _guided(stage: String) -> GameHost:
	var saved: Dictionary = at(stage).to_save()
	saved["jobs"] = [true, true, true]
	saved["firm"]["online"] = [true, true, true, true]
	(saved["firm"]["seen"] as Array).append("mail_reply_15")
	var h: GameHost = host()
	check(h.load_save(saved), "loads")
	return h


func _data(name: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string("res://data/%s.json" % name)) as Dictionary


func _lines(h: GameHost) -> FriendLines:
	return FriendLines.new(h.get_state(), _data("friend"), _data("isp"), _data("letters"))


func _told(h: GameHost, step: String) -> String:
	var lines: FriendLines = _lines(h)
	return " ".join([lines.step(step, "say"), lines.step(step, "ask"), lines.step(step, "task"), lines.step(step, "where"), " ".join(lines.note(step))])


func _mail(h: GameHost, id: String) -> Dictionary:
	for mail: Dictionary in FirmMail.mails(h.get_state(), _data("letters"), {}):
		if str(mail["id"]) == id:
			return mail
	return {}


func _text_of(h: GameHost, id: String) -> String:
	return " ".join(_mail(h, id).get("lines", []))
