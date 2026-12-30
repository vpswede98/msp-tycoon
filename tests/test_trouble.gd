extends "res://tests/case_firm.gd"
## The try at the end of every day, and what a month in trouble costs.


func test_it_comes_and_goes() -> void:
	var h: GameHost = at("gittan")
	var id: String = machine_id(h, "gittan")
	does(h, SetMachinePowerCommand.new(id, false))
	equal(troubles(h), {}, "nobody has noticed yet")
	var day: int = int(firm(h)["day"]) + 1
	equal(event_of(end_day(h), "trouble"), {"type": "trouble", "day": day, "customer": "gittan", "code": "MACHINE_OFF"}, "she writes")
	equal(person(h, "gittan")["trouble"], {"code": "MACHINE_OFF", "day": day}, "in the state")
	equal(event_of(end_day(h), "trouble"), {}, "once")
	does(h, SetMachinePowerCommand.new(id, true))
	does(h, SetPowerCommand.new(false))
	var reply: Dictionary = end_day(h)
	equal(event_of(reply, "trouble")["code"], "MACHINE_OFF", "now it is Micke too")
	does(h, SetPowerCommand.new(true))
	unplug(h, "router5/wan")
	equal(types(end_day(h)).count("trouble"), 2, "something else is wrong, so both write again")
	equal(person(h, "gittan")["trouble"]["day"], day, "but it has been wrong since the first day")
	cable(h, "fibre/lan", "router5/wan")
	ask(h, "gittan")
	equal(troubles(h).keys(), ["micke"], "a try that works ends it")
	equal(event_of(end_day(h), "trouble_over"), {"type": "trouble_over", "day": int(firm(h)["day"]), "customer": "micke"}, "and so does the night")
	var eased: Dictionary = person(h, "micke")["eased"]
	equal([eased["day"], eased["at"]], [int(firm(h)["day"]), -1], "it is kept that he was in trouble and is not any more")
	var again: GameHost = GameHost.new(1)
	check(again.load_save(JSON.parse_string(JSON.stringify(h.to_save())) as Dictionary), "and saved")
	equal(person(again, "micke")["eased"], eased, "with the same days")
	var letters: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/letters.json")) as Dictionary
	var ids: Array = FirmMail.mails(h.get_state(), letters, {}).map(func(mail: Dictionary) -> String: return str(mail["id"]))
	check(ids.any(func(id: String) -> bool: return id.begins_with("micke_trouble_") and id.ends_with("_over")), "he writes that he is in again: " + str(ids))


func test_no_money_for_a_month_in_trouble() -> void:
	var h: GameHost = at("gittan")
	while int(firm(h)["date"]["day"]) != 25:
		end_day(h)
	end_day(h)
	while int(firm(h)["date"]["day"]) != 24:
		end_day(h)
	does(h, SetMachinePowerCommand.new(machine_id(h, "gittan"), false))
	var reply: Dictionary = end_day(h)
	equal(event_of(reply, "not_paid"), {"type": "not_paid", "day": int(firm(h)["day"]), "customer": "gittan"}, "Gittan does not pay")
	equal(event_of(reply, "paid")["customer"], "micke", "Micke does")
	equal((firm(h)["months"] as Array)[-1]["in"], 199, "one of them in the month")
	does(h, SetMachinePowerCommand.new(machine_id(h, "gittan"), true))
	equal(ask(h, "gittan")[-1]["code"], "OK", "mended")
	for day: int in 31:
		reply = end_day(h)
		if int(firm(h)["date"]["day"]) == 25:
			break
	equal((firm(h)["months"] as Array)[-1]["in"], 199 + 349, "and the next month both pay, without the one they missed")


func test_who_moves_a_name_or_an_address_finds_out() -> void:
	var h: GameHost = at("gittan")
	does(h, SetMachineCommand.new(machine_id(h, "gittan"), 128, 10, "192.168.1.77", "255.255.255.0", "192.168.1.1"))
	does(h, PointNameCommand.new("micke", SECOND))
	end_day(h)
	equal(troubles(h), {"micke": "BLOCKED_BY_FIREWALL", "gittan": "HOST_UNREACHABLE"}, "each with their own reason")


func test_a_machine_given_away() -> void:
	var h: GameHost = at("gittan")
	does(h, SetMachineCommand.new(machine_id(h, "micke"), 256, 10, HOME["micke"], "255.255.255.0", "192.168.1.1", "gittan"))
	end_day(h)
	equal(troubles(h), {"micke": "WRONG_MACHINE"}, "it is not his any more")
	does(h, SetMachineCommand.new("vm1", 256, 10, HOME["micke"], "255.255.255.0", "192.168.1.1", "micke"))
	equal(device(h, "server")["machines"][0]["web"], false, "his forum has to go on again")
	equal([ask(h, "micke")[-1]["code"], device(h, "server")["machines"][0]["web"]], ["OK", true], "which he does")


func _left_alone(h: GameHost, label: String) -> void:
	for day: int in 90:
		var reply: Dictionary = end_day(h)
		check(not types(reply).has("trouble"), "%s: trouble on day %d" % [label, int(firm(h)["day"])])
		check(not types(reply).has("not_paid"), "%s: somebody did not pay" % label)
	equal(troubles(h), {}, label + ": no trouble after 90 days")


func test_left_alone_for_90_days() -> void:
	for stage: String in ["micke", "zeb", "ingegerd", "after"]:
		_left_alone(at(stage), stage)


func test_the_isp_moves_the_address() -> void:
	var h: GameHost = host()
	online(h, "villa", "auto")
	_first_customer(h)
	var paid: int = int(firm(h)["day"])
	var old_ip: String = str(device(h, "router5")["wan"]["ip"])
	end_day(h)
	equal(str(device(h, "router5")["wan"]["ip"]), old_ip, "the first day it is the same")
	check(troubles(h).is_empty(), "and he gets in")
	end_day(h)
	equal(int(firm(h)["day"]), paid + 2, "two days after he paid")
	check(str(device(h, "router5")["wan"]["ip"]) != old_ip, "the ISP has moved us")
	equal(troubles(h), {"micke": "NAME_POINTS_ELSEWHERE"}, "he cannot get in, and the name is why")
	does(h, PointNameCommand.new("micke"))
	equal(ask(h, "micke")[-1]["code"], "OK", "with the new address he can")
	check(troubles(h).is_empty(), "and it is over")
	does(h, ChangePlanCommand.new("foretag"))
	end_day(h)
	end_day(h)
	equal(troubles(h), {"micke": "NAME_POINTS_ELSEWHERE"}, "the new plan has an address of its own")
	does(h, PointNameCommand.new("micke"))
	for i: int in 60:
		end_day(h)
	check(troubles(h).is_empty(), "that one stays: " + str(troubles(h)))


func test_the_address_of_a_fixed_plan_stays() -> void:
	var h: GameHost = at("micke")
	var ip: String = str(device(h, "router5")["wan"]["ip"])
	for i: int in 40:
		end_day(h)
	equal(str(device(h, "router5")["wan"]["ip"]), ip, "40 days later")


func test_left_alone_without_a_fixed_plan() -> void:
	for plan: String in ["bas", "villa"]:
		var h: GameHost = host()
		online(h, plan, "auto")
		_first_customer(h)
		for i: int in 90:
			end_day(h)
		equal(troubles(h), {"micke": "NAME_POINTS_ELSEWHERE"}, plan + ": the moved address, and nothing else")
