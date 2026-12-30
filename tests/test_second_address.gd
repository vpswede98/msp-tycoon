extends "res://tests/case_firm.gd"
## The second address from the ISP, and what the router does with two.


func test_ordering() -> void:
	var h: GameHost = host()
	refused(h.submit(OrderExtraAddressCommand.new()), "NOT_INSTALLED", "no fibre")
	online(h, "villa", "auto")
	refused(h.submit(OrderExtraAddressCommand.new()), "NO_FIXED_PLAN", "a plan without a fixed address")
	does(h, ChangePlanCommand.new("foretag"))
	refused(h.submit(OrderExtraAddressCommand.new()), "NO_FIXED_PLAN", "a plan that has not started")
	refused(h.submit(SetExtraAddressCommand.new("router5", SECOND)), "NOT_ORDERED", "typed in before it is ordered", "ip")
	end_day(h)
	var day: int = int(firm(h)["day"])
	var reply: Dictionary = does(h, OrderExtraAddressCommand.new())
	equal([reply["start_day"], reply["ip"]], [day, SECOND], "the same evening")
	equal(firm(h)["fibre"]["extra"], {"state": "active", "day": day, "ip": SECOND}, "with its number")
	refused(h.submit(OrderExtraAddressCommand.new()), "ALREADY_ORDERED", "twice")
	does(h, SetExtraAddressCommand.new("router5", SECOND))
	equal(event_of(end_day(h), "extra_active"), {}, "and nothing is left for tomorrow")


## A game saved while the ISP still took a day over it.
func test_one_ordered_the_day_before() -> void:
	var h: GameHost = at("gittan")
	var saved: Dictionary = h.to_save()
	var day: int = int(firm(h)["day"])
	saved["firm"]["fibre"]["extra"] = {"state": "ordered", "day": day + 1, "ip": ""}
	saved["devices"]["router5"]["extra_ip"] = ""
	check(h.load_save(saved), "it loads")
	refused(h.submit(SetExtraAddressCommand.new("router5", SECOND)), "NOT_ACTIVE", "too early", "ip")
	equal(event_of(end_day(h), "extra_active"), {"type": "extra_active", "day": day + 1, "ip": SECOND}, "in use")


func test_typing_it_in() -> void:
	var h: GameHost = at("gittan")
	equal(device(h, "router5")["wan"]["extra_ip"], SECOND, "in the router")
	for bad: Array in [["203.0.113", "BAD_ADDRESS"], ["203.0.113.0", "BAD_ADDRESS"], [FIRST, "SAME_ADDRESS"], ["192.168.1.7", "BAD_ADDRESS"],
			["203.0.113.1", "BAD_ADDRESS"]]:
		refused(h.submit(SetExtraAddressCommand.new("router5", bad[0])), bad[1], bad[0], "ip")
	refused(h.submit(SetExtraAddressCommand.new("router", SECOND)), "UNKNOWN_DEVICE", "the old router")
	refused(internet(h, SECOND), "SAME_ADDRESS", "the second one as the first", "ip")
	does(h, SetExtraAddressCommand.new("router5", ""))
	equal(device(h, "router5")["wan"]["extra_ip"], "", "taken away")
	fails(ask(h, "gittan")[0], "NAME_POINTS_ELSEWHERE", "the router does not answer to it")
	refused(h.submit(PointNameCommand.new("gittan", SECOND)), "NOT_OWN_ADDRESS", "not the router's now", "ip")
	refused(h.submit(PointNameCommand.new("gittan", "home")), "BAD_ADDRESS", "not an address", "ip")
	refused(h.submit(AddRuleCommand.new("router5", rule(81, HOME["gittan"], {"outside": 2}))), "NO_SECOND_ADDRESS", "a rule on it", "outside")
	does(h, SetExtraAddressCommand.new("router5", "203.0.113.60"))
	does(h, PointNameCommand.new("gittan", "203.0.113.60"))
	fails(ask(h, "gittan")[0], "HOST_UNREACHABLE", "a number the ISP never gave")
	does(h, SetExtraAddressCommand.new("router5", SECOND))
	does(h, PointNameCommand.new("gittan", SECOND))
	equal(ask(h, "gittan")[0]["code"], "OK", "the right one again")
	equal(ping(h, "pc1", SECOND)["code"], "OK", "it answers a ping from inside as well")
	fails(connects(h, "pc1", SECOND, 80), "PORT_CLOSED", "but its rules are for what comes from outside")


func test_no_address_at_all() -> void:
	var h: GameHost = at("micke")
	until_asked(h, "gittan")
	answer(h, "gittan")
	does(h, SetInternetCommand.new("router5", "auto"))
	unplug(h, "router5/wan")
	refused(h.submit(AskCustomerCommand.new("gittan")), "NO_INTERNET_ADDRESS", "a try with nothing to try")
	refused(h.submit(PointNameCommand.new("gittan")), "NO_INTERNET_ADDRESS", "a name to nowhere")


func test_rules_on_each_address() -> void:
	var h: GameHost = at("gittan")
	refused(h.submit(AddRuleCommand.new("router5", rule(81, HOME["gittan"], {"outside": 3}))), "BAD_OUTSIDE", "a third address", "outside")
	equal(does(h, AddRuleCommand.new("router5", rule(443, HOME["gittan"], {"outside": 2})))["text"], "", "reached")
	allow(h, 0, HOME["gittan"], {"outside": 2, "proto": "any"})
	equal([ask(h, "micke")[-1]["code"], ask(h, "gittan")[-1]["code"]], ["OK", "OK"], "all ports on one address does not touch the other")
	does(h, RemoveRuleCommand.new("router5", int(rule_for(h, "micke", 80)["id"])))
	var result: Dictionary = ask(h, "micke")[-1]
	fails(result, "BLOCKED_BY_FIREWALL", "80 is only on the other address")
	check(str(result["text"]).contains(SECOND) and str(result["text"]).contains(FIRST), "and it says so: " + str(result["text"]))


func test_the_bill_and_a_change_of_plan() -> void:
	var h: GameHost = at("gittan")
	while int(firm(h)["date"]["day"]) != 24:
		end_day(h)
	var bill: Dictionary = event_of(end_day(h), "extra_bill")
	equal(bill["amount"], 60, "60 on the 25th")
	check((firm(h)["months"] as Array)[-1]["lines"].any(func(line: Dictionary) -> bool: return str(line["text"]).contains("second address")), "a line for it")
	does(h, ChangePlanCommand.new("villa"))
	refused(h.submit(OrderExtraAddressCommand.new()), "ALREADY_ORDERED", "still there today")
	var next: Dictionary = end_day(h)
	check(types(next).has("extra_over"), "it goes with the fixed address")
	equal(firm(h)["fibre"]["extra"], {"state": "none", "day": -1, "ip": ""}, "gone")
	fails(ask(h, "gittan")[0], "HOST_UNREACHABLE", "nothing is delivered for it")
	end_day(h)
	check(troubles(h).has("gittan"), "and she notices")
