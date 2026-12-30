extends "res://tests/case_office.gd"
## One more fixed address: ticked on the slip together with the plan, for the garage and for the office.

const HERE := "203.0.113.72"
const MORE := "203.0.113.74"


func _line(h: GameHost) -> Dictionary:
	return firm(h)["lines"]["office"]


func test_the_first_order() -> void:
	var h := GameHost.new(1)
	refused(h.submit(OrderFibreCommand.new("bas", "garage", true)), "NO_FIXED_PLAN", "not with Bas", "extra")
	does(h, OrderFibreCommand.new("foretag", "garage", true))
	equal([firm(h)["fibre"]["extra"]["state"], firm(h)["fibre"]["extra"]["ip"]], ["ordered", ""], "with the line")
	reloaded(h)
	var events: Array = []
	while str(firm(h)["fibre"]["state"]) != "installed":
		events = does(h, EndDayCommand.new(int(firm(h)["day"]) + 1))["events"]
	equal(events.filter(func(event: Dictionary) -> bool: return str(event["type"]) in ["fibre_installed", "extra_active"]).size(), 2, "both the same day")
	equal(firm(h)["fibre"]["extra"]["ip"], "203.0.113.59", "ours")
	while int(firm(h)["date"]["day"]) != 25:
		events = does(h, EndDayCommand.new(int(firm(h)["day"]) + 1))["events"]
	equal(event_of({"events": events}, "extra_bill")["amount"], 60, "and paid for")


func test_with_a_change_of_plan() -> void:
	var h: GameHost = host()
	online(h, "villa", "auto")
	refused(h.submit(ChangePlanCommand.new("bas", true)), "NO_FIXED_PLAN", "not with Bas", "extra")
	does(h, ChangePlanCommand.new("foretag", true))
	does(h, ChangePlanCommand.new("villa"))
	equal(firm(h)["fibre"]["extra"]["state"], "none", "called off with the plan")
	does(h, ChangePlanCommand.new("foretag", true))
	end_day(h)
	equal([firm(h)["fibre"]["plan"], firm(h)["fibre"]["extra"]["state"]], ["foretag", "active"], "both")


func _with_extra() -> GameHost:
	var h: GameHost = offered()
	does(h, GoCommand.new("office"))
	does(h, RentCommand.new())
	does(h, GoCommand.new("garage"))
	does(h, OrderFibreCommand.new("foretag", "office", true))
	end_day(h)
	return h


func test_the_office() -> void:
	var h: GameHost = _with_extra()
	equal(_line(h)["extra"], {"state": "active", "day": int(firm(h)["day"]), "ip": MORE}, "with the line")
	reloaded(h)
	var isp: Dictionary = OutWork.read_file("res://data/isp.json")
	check("\n".join(PackedStringArray(SiteMail.letter(h.get_state(), isp, "isp_office")["lines"])).contains("Second IP address:  " + MORE), "in their letter")
	var reply: Dictionary = {}
	while int(firm(h)["date"]["day"]) != 25:
		reply = does(h, EndDayCommand.new(int(firm(h)["day"]) + 1))
	equal(event_of(reply, "line_extra_bill")["amount"], 60, "paid on the 25th")
	check((firm(h)["months"][-1]["lines"] as Array).any(func(row: Dictionary) -> bool: return str(row["text"]).contains("second address at") and int(row["amount"]) == -60), "on a row of its own")


## It is no use before it stands in a router, and then the ISP finds the way to it.
func test_it_works_there() -> void:
	var h: GameHost = _with_extra()
	does(h, NoteSeenCommand.new("read_eva_contract_month"))
	does(h, GoCommand.new("office"))
	does(h, SetDeskCommand.new("window"))
	does(h, PlaceDeviceCommand.new(int(GuideSites._orders(h.get_state(), "office", "arrived")[0]["id"])))
	does(h, ConnectCableCommand.new("o_fibre/lan", "o_router/wan"))
	does(h, ConnectCableCommand.new("o_pc/eth0", "o_router/lan1"))
	does(h, SetInternetCommand.new("o_router", "fixed", HERE, "255.255.255.0", "203.0.113.1"))
	does(h, SetDhcpCommand.new("o_router", true, "192.168.1.100", "192.168.1.150"))
	does(h, GoCommand.new("garage"))
	check(str(ping(h, "pc1", MORE)["code"]) != "OK", "nothing answers to it")
	does(h, GoCommand.new("office"))
	does(h, SetExtraAddressCommand.new("o_router", MORE))
	equal(device(h, "o_router")["wan"]["extra_ip"], MORE, "an R5 holds two")
	does(h, GoCommand.new("garage"))
	equal(ping(h, "pc1", MORE)["code"], "OK", "it answers from the garage")
	equal(ping(h, "pc1", HERE)["code"], "OK", "and so does the first")
	reloaded(h)


func test_later_for_the_office() -> void:
	var h: GameHost = offered()
	refused(h.submit(OrderExtraAddressCommand.new("office")), "NOT_OURS", "not rented", "site")
	does(h, GoCommand.new("office"))
	does(h, RentCommand.new())
	refused(h.submit(OrderExtraAddressCommand.new("office")), "NOT_INSTALLED", "no line")
	does(h, GoCommand.new("garage"))
	does(h, OrderFibreCommand.new("foretag", "office"))
	check(not _line(h).has("extra"), "not asked for")
	var each: int = int(OutWork.each_month(h._sim.firm)["each_month"])
	does(h, OrderExtraAddressCommand.new("office"))
	equal([_line(h)["extra"]["state"], int(_line(h)["extra"]["day"])], ["ordered", int(_line(h)["day"])], "it starts with the line")
	equal(int(OutWork.each_month(h._sim.firm)["each_month"]), each - 60, "counted in what is left every month")
	end_day(h)
	equal(_line(h)["extra"]["state"], "active", "in use")
	refused(h.submit(OrderExtraAddressCommand.new("office")), "ALREADY_ORDERED", "twice")
	var saved: Dictionary = JSON.parse_string(JSON.stringify(h.to_save()))
	saved["firm"]["lines"]["office"]["extra"] = {"state": "maybe", "day": 1}
	check(not GameHost.new(1).load_save(saved), "a broken save is not taken")


func test_not_with_a_changing_address() -> void:
	var h: GameHost = offered("bas")
	refused(h.submit(OrderExtraAddressCommand.new("office")), "NO_FIXED_PLAN", "Bas")
