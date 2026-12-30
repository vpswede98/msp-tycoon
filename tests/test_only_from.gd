extends "res://tests/case_firm.gd"
## Tomas: only his office may get in.


func test_the_way_to_a_door_of_his_own() -> void:
	var h: GameHost = at("zeb")
	until_asked(h, "tomas")
	var result: Dictionary = ask(h, "tomas")[0]
	fails(result, "WRONG_MACHINE", "22 on the first address is Micke's")
	equal([person(h, "tomas")["name_ip"], result["fail_device"]], [FIRST, "vm1"], "his name starts at the first address")
	machine_for(h, "tomas")
	equal(device(h, "server")["disk"]["free"], 0, "the disk is full now")
	does(h, PointNameCommand.new("tomas", SECOND))
	var stopped: Dictionary = ask(h, "tomas")[0]
	fails(stopped, "BLOCKED_BY_FIREWALL", "Micke's rule is for the first address only")
	check(str(stopped["plain"]).contains("it is for what comes to %s, and this came to %s" % [FIRST, SECOND]), "and it says so: " + str(stopped["plain"]))
	var his: int = allow(h, 22, HOME["tomas"], {"outside": 2})
	var both: Array = ask(h, "tomas")
	equal([both.size(), both[0]["code"], both[0]["from"]], [2, "OK", "net:tomas"], "he gets in, by a rule for anyone")
	var open: Dictionary = both[1]
	fails(open, "OPEN_TO_STRANGERS", "and so does anyone")
	equal([open["from"], open["fail_device"], open["target"]], ["net:unknown", machine_id(h, "tomas"), SECOND], "with the stranger's path")
	check(str(open["plain"]).contains("TCP port 22 from anyone, to " + SECOND), "it names the rule: " + str(open["plain"]))
	check(str(open["check"]).contains("192.0.2.90"), "and his address: " + str(open["check"]))
	equal(person(h, "tomas")["state"], "asked", "that does not count")
	refused(h.submit(SendInvoiceCommand.new("tomas")), "NOT_REACHED", "so no invoice")
	var narrow: Dictionary = rule(22, HOME["tomas"], {"outside": 2, "from": "192.0.2.90"})
	var extra: int = int(does(h, AddRuleCommand.new("router5", narrow))["rule_id"])
	equal(ask(h, "tomas")[-1]["code"], "OPEN_TO_STRANGERS", "a second rule beside it does not help")
	does(h, RemoveRuleCommand.new("router5", extra))
	does(h, ChangeRuleCommand.new("router5", his, narrow))
	var alone: Array = ask(h, "tomas")
	equal([alone.size(), alone[0]["code"], person(h, "tomas")["state"]], [1, "OK", "reached"], "only him")
	equal(tries(h)[-1]["code"], "OK", "and Micke's rule can stay as it is")
	end_day(h)
	equal(troubles(h), {}, "nobody has trouble")


func test_his_rule_above_mickes_on_one_address() -> void:
	var h: GameHost = at("zeb")
	until_asked(h, "tomas")
	machine_for(h, "tomas")
	var his: int = allow(h, 22, HOME["tomas"], {"from": "192.0.2.90"})
	fails(ask(h, "tomas")[0], "WRONG_MACHINE", "Micke's rule stands above it and decides")
	while int((device(h, "router5")["rules"] as Array)[0]["id"]) != his:
		does(h, MoveRuleCommand.new("router5", his, -1))
	var alone: Array = ask(h, "tomas")
	equal([alone.size(), alone[0]["code"]], [1, "OK"], "above it, he gets his own, and a stranger ends up at Micke's as before")
	equal([tries(h)[-1]["code"], Guide.hint(h.get_state(), "tomas")], ["OK", "ask"], "so does Micke")


func test_a_rule_for_everything_is_named_too() -> void:
	var h: GameHost = at("tomas")
	var wide: int = allow(h, 0, HOME["tomas"], {"proto": "any", "outside": 2})
	var open: Dictionary = ask(h, "tomas")[-1]
	check(str(open["plain"]).contains("TCP and UDP all ports from anyone"), "the wide one: " + str(open["plain"]))
	var event: Dictionary = event_of(end_day(h), "trouble")
	equal([event["customer"], event["code"]], ["tomas", "OPEN_TO_STRANGERS"], "he sees it in his log the same night")
	does(h, RemoveRuleCommand.new("router5", wide))
	equal([ask(h, "tomas").size(), troubles(h)], [1, {}], "and it is over")
