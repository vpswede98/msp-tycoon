extends "res://tests/case_firm.gd"
## The customers after Micke: when they write, whose machine they end up on, and all five
## at once on two addresses.


func test_they_write_one_at_a_time() -> void:
	var h: GameHost = at("micke")
	var paid: int = int(firm(h)["day"])
	equal(firm(h)["current"], "", "nobody is being set up")
	equal([person(h, "gittan")["state"], person(h, "gittan")["ask_day"]], ["none", paid + 5], "five days after Micke paid")
	equal(firm(h)["next"]["text"], "somebody Micke talked to may write", "the calendar does not say who")
	refused(h.submit(AskCustomerCommand.new("gittan")), "NOT_WRITTEN", "asking too early", "customer")
	refused(h.submit(AskCustomerCommand.new("lasse")), "UNKNOWN_CUSTOMER", "asking somebody else", "customer")
	refused(h.submit(PointNameCommand.new("gittan")), "NOT_WRITTEN", "a name too early", "customer")
	refused(h.submit(PointNameCommand.new("lasse")), "UNKNOWN_CUSTOMER", "a name for nobody", "customer")
	refused(h.submit(SendInvoiceCommand.new("lasse")), "UNKNOWN_CUSTOMER", "an invoice to nobody", "customer")
	refused(h.submit(CreateMachineCommand.new("g", 128, 10, "barkbat", "192.168.1.31", "255.255.255.0", "192.168.1.1", "gittan")), "NOT_WRITTEN", "a machine too early", "customer")
	refused(h.submit(CreateMachineCommand.new("g", 128, 10, "barkbat", "192.168.1.31", "255.255.255.0", "192.168.1.1", "lasse")), "UNKNOWN_CUSTOMER", "a machine for nobody we know", "customer")
	refused(h.submit(SetMachineCommand.new("vm1", 256, 10, "192.168.1.30", "255.255.255.0", "192.168.1.1", "gittan")), "NOT_WRITTEN", "handing one over too early", "customer")
	equal(event_of(skip(h), "asked"), {"type": "asked", "day": paid + 5, "customer": "gittan"}, "the letter")
	equal([firm(h)["current"], person(h, "gittan")["state"]], ["gittan", "asked"], "being set up")
	refused(h.submit(SendInvoiceCommand.new("gittan")), "NOT_REACHED", "an invoice for nothing")
	days_until(h, paid + 60)
	equal([person(h, "gittan")["state"], person(h, "zeb")["state"], person(h, "zeb")["ask_day"]], ["asked", "none", -1], "nobody else writes meanwhile")


func test_what_the_state_says_about_them() -> void:
	var gittan: Dictionary = person(host(), "gittan")
	equal(gittan, {"state": "none", "ask_day": -1, "answered_day": -1, "answered_at": -1, "reply_at": -1, "reached_day": -1, "reached_at": -1,
			"called": "Gittan", "host_name": "gittansgarn.example", "size_why": "All her pictures of the yarn have to fit on the disk.", "needs": {}, "name_ip": "", "price": 349, "memory": 128, "disk": 10,
			"doors": [{"proto": "tcp", "port": 80, "inside": 80}], "only_from": "", "home": "192.0.2.61", "trouble": {},
			"free_months": 0, "want": "", "want_day": -1, "granted": {}, "eased": {}, "named_day": -1, "named_at": -1, "beside": ""}, "Gittan")
	equal([person(host(), "tomas")["only_from"], person(host(), "ingegerd")["doors"]],
			["192.0.2.90", [{"proto": "tcp", "port": 8080, "inside": 80}]], "Tomas's address and Ingegerd's door")


func test_micke_without_an_owner_on_his_machine() -> void:
	var h: GameHost = at("micke")
	equal(device(h, "server")["machines"][0]["customer"], "micke", "the machine he got in on is his")


func test_gittan_gets_mickes_forum() -> void:
	var h: GameHost = at("micke")
	until_asked(h, "gittan")
	var result: Dictionary = ask(h, "gittan")[0]
	fails(result, "WRONG_MACHINE", "Micke has port 80")
	check(str(result["title"]).contains("Gittan") and str(result["title"]).contains("Micke's"), "with both names: " + str(result["title"]))
	equal([result["from"], result["fail_device"], person(h, "gittan")["name_ip"], person(h, "gittan")["state"]],
			["net:gittan", "vm1", FIRST, "asked"], "through her name, and it does not count")
	equal((result["forward"] as Array)[-1]["ok"], false, "the last hop says no")
	second_address(h)
	machine_for(h, "gittan")
	fails(ask(h, "gittan")[0], "WRONG_MACHINE", "her name still leads to the first address")
	allow(h, 80, HOME["gittan"], {"outside": 2})
	does(h, PointNameCommand.new("gittan", SECOND))
	equal(h.submit(LookupCommand.new("pc1", "gittansgarn.example"))["lookup"]["resolved"], SECOND, "and nslookup says the same")
	var works: Dictionary = ask(h, "gittan")[0]
	equal([works["code"], works["target"], hop_of(works["back"], "router5")["key"]], ["OK", SECOND, "forward_back"], "in, and out the same way")
	texts_filled(works, "Gittan is in")
	equal([person(h, "gittan")["state"], person(h, "gittan")["reached_day"]], ["reached", int(firm(h)["day"])], "reached today")
	equal(tries(h)[-1]["code"], "OK", "Micke still gets his own")
	equal(does(h, SendInvoiceCommand.new("gittan"))["invoice_id"], 2, "invoice 2")
	refused(h.submit(SendInvoiceCommand.new("gittan")), "ALREADY_SENT", "twice")
	equal(firm(h)["next"]["text"], "the month is added up, Gittan pays invoice 2", "the calendar")
	equal(event_of(skip(h), "paid")["customer"], "gittan", "the next day the bank is open")
	check((firm(h)["book"] as Array).any(func(line: Dictionary) -> bool: return str(line["text"]) == "Gittan Lindqvist, first invoice, no. 2"), "in the book")


func test_a_machine_that_is_nobodys_or_too_small() -> void:
	var h: GameHost = at("micke")
	until_asked(h, "gittan")
	second_address(h)
	var id: String = machine(h, "shop", HOME["gittan"], 64, 5)
	allow(h, 443, HOME["gittan"])
	allow(h, 80, HOME["gittan"], {"outside": 2})
	answer(h, "gittan")
	does(h, PointNameCommand.new("gittan", SECOND))
	var result: Dictionary = ask(h, "gittan")[0]
	fails(result, "WRONG_MACHINE", "nobody's machine")
	check(str(result["plain"]).contains("pick Gittan"), "says how: " + str(result["plain"]))
	does(h, SetMachineCommand.new(id, 64, 5, HOME["gittan"], "255.255.255.0", "192.168.1.1", "gittan"))
	equal([device(h, "server")["machines"][1]["customer"], device(h, "server")["machines"][1]["web"]], ["gittan", true], "hers, page and all")
	result = ask(h, "gittan")[0]
	fails(result, "MACHINE_TOO_SMALL", "and too small")
	check(str(result["plain"]).contains("Gittan") and not str(result["plain"]).contains("forum"), "in her words: " + str(result["plain"]))
	does(h, SetMachinePowerCommand.new(id, false))
	fails(ask(h, "gittan")[0], "MACHINE_OFF", "stopped")
	does(h, SetMachineCommand.new(id, 128, 10, HOME["gittan"], "255.255.255.0", "192.168.1.1"))
	equal(device(h, "server")["machines"][1]["customer"], "gittan", "an empty choice leaves it as it is")
	does(h, SetMachinePowerCommand.new(id, true))
	equal(ask(h, "gittan")[0]["code"], "OK", "big enough")


func test_ingegerds_name_was_wrong_from_the_start() -> void:
	var h: GameHost = at("tomas")
	equal(h.submit(LookupCommand.new("pc1", "hembygden.example"))["lookup"]["code"], "NAME_NOT_FOUND", "no such name yet")
	until_asked(h, "ingegerd")
	equal(person(h, "ingegerd")["name_ip"], "203.0.113.95", "her nephew has pointed it")
	equal(h.submit(LookupCommand.new("pc1", "hembygden.example"))["lookup"]["resolved"], "203.0.113.95", "nslookup shows it")
	var full: Dictionary = device(h, "server")
	equal([full["memory"]["free"], full["disk"]["free"]], [64, 0], "the server is full")
	refused(h.submit(CreateMachineCommand.new("i", 128, 15, "barkbat", HOME["ingegerd"], "255.255.255.0", "192.168.1.1", "ingegerd")), "NOT_ENOUGH_MEMORY", "she does not fit", "memory")
	parts_in(h)
	machine_for(h, "ingegerd")
	var leaflet: int = allow(h, 8080, HOME["ingegerd"])
	var result: Dictionary = ask(h, "ingegerd")[0]
	fails(result, "NAME_POINTS_ELSEWHERE", "somebody else's address")
	check(str(result["text"]).contains("wrong number") and str(result["plain"]).contains(FIRST), "says what is wrong and where to: " + str(result["plain"]))
	does(h, PointNameCommand.new("ingegerd"))
	fails(ask(h, "ingegerd")[0], "PORT_CLOSED", "8080 on a machine that answers on 80")
	does(h, ChangeRuleCommand.new("router5", leaflet, rule(8080, HOME["ingegerd"], {"to_port": 80})))
	equal(ask(h, "ingegerd")[0]["code"], "OK", "8080 outside, 80 inside")


func test_all_five_at_once() -> void:
	var h: GameHost = at("ingegerd")
	for customer: String in ORDER:
		equal([ask(h, customer)[-1]["code"], person(h, customer)["state"]], ["OK", "paid"], customer)
	equal(troubles(h), {}, "nobody has trouble")
	for day: int in 40:
		end_day(h)
	equal(troubles(h), {}, "nor forty days later")
	equal(firm(h)["current"], "", "nobody is being set up")
	equal((firm(h)["invoices"] as Array).map(func(sent: Dictionary) -> String: return str(sent["customer"])), Array(ORDER), "one invoice each")


func test_the_wishes_after_the_first_year_page() -> void:
	OutWork.forced = 0  # chapter 1 by itself
	var h: GameHost = at("after")
	var closed: int = int(firm(h)["chapter"]["day"])
	equal(firm(h)["next"], {"day": closed + 10, "text": "Micke may write again"}, "ten days later")
	equal(event_of(skip(h), "want"), {"type": "want", "day": closed + 10, "customer": "micke", "want": "more"}, "Micke writes")
	equal([person(h, "micke")["want"], person(h, "micke")["want_day"], person(h, "micke")["memory"]], ["more", closed + 10, 512], "he wants 512")
	end_day(h)
	equal(troubles(h), {}, "asking for more is not trouble")
	fails(ask(h, "micke")[0], "MACHINE_TOO_SMALL", "but a try now says so")
	var id: String = machine_id(h, "micke")
	does(h, SetMachinePowerCommand.new(id, false))
	does(h, SetMachineCommand.new(id, 512, 10, HOME["micke"], "255.255.255.0", "192.168.1.1"))
	does(h, SetMachinePowerCommand.new(id, true))
	equal(ask(h, "micke")[-1]["code"], "OK", "big enough now")
	equal([person(h, "micke")["want"], person(h, "micke")["want_day"], person(h, "micke")["memory"]], ["", -1, 512], "and it stays 512")
	var mended: int = int(firm(h)["day"])
	while str(person(h, "tomas")["want"]) == "" and int(firm(h)["day"]) < mended + 20:
		end_day(h)
	equal([firm(h)["day"], person(h, "tomas")["want_day"], person(h, "tomas")["home"], person(h, "tomas")["only_from"]],
			[mended + 10, mended + 10, "192.0.2.94", "192.0.2.94"], "Tomas has moved")
	fails(ask(h, "tomas")[0], "BLOCKED_BY_FIREWALL", "the rule is for the old office")
	end_day(h)
	equal(troubles(h), {"tomas": "BLOCKED_BY_FIREWALL"}, "his copy cannot get in")
	does(h, ChangeRuleCommand.new("router5", int(rule_for(h, "tomas", 22)["id"]), rule(22, HOME["tomas"], {"outside": 2, "from": "192.0.2.94"})))
	equal(ask(h, "tomas")[-1]["code"], "OK", "in from the new one")
	equal([person(h, "tomas")["want"], troubles(h)], ["", {}], "all is well")
	days_until(h, mended + 80)
	equal([troubles(h), firm(h)["next"]["text"]], [{}, "the month is added up"], "and nobody writes after that")
	OutWork.forced = -1
