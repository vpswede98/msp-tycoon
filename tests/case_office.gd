extends "res://tests/case_clinic.gd"
## The new office as the tests need it: offered, rented with the desk in, wired, and on the internet.


## The clinic has paid, and Gittan has written about her room.
func offered(plan: String = "", brings: Array = []) -> GameHost:
	var h: GameHost = _apart("month", true, brings)
	does(h, InvoiceClinicCommand.new("visit"))
	does(h, InvoiceClinicCommand.new("job"))
	while str(firm(h)["clinic"]["state"]) != "paid":
		end_day(h)
	equal([firm(h)["clinic"]["state"], firm(h)["office"]["state"]], ["paid", "offered"], "she has paid, and there is a room")
	does(h, ReplyMailCommand.new("eva_paid", "garage"))
	if plan != "":
		does(h, GoCommand.new("office"))
		does(h, RentCommand.new())
		does(h, GoCommand.new("garage"))
		does(h, OrderFibreCommand.new(plan, "office"))
		end_day(h)
		equal(Guide.step(h.get_state()).begins_with("micke") or Guide.step(h.get_state()) == "go_desk", true, "Micke's mail or the new office: Eva's letter is still in the post")
		does(h, NoteSeenCommand.new("read_eva_contract_month"))
		does(h, GoCommand.new("office"))
		does(h, SetDeskCommand.new("window"))
	return h


## The office is on the internet and the letters are on the glass, the month's page is read, and Micke stands in
## the door.
func micke_comes() -> GameHost:
	var h: GameHost = _signed()
	for i: int in 60:
		if str(firm(h)["office"]["page"]) != "":
			if place_of(h) != "garage":
				does(h, GoCommand.new("garage"))
			does(h, ReadPageCommand.new())
		if SiteTalk.is_micke_due(h.get_state()):
			break
		end_day(h)
	check(SiteTalk.is_micke_due(h.get_state()), "Micke stands in the door")
	if place_of(h) != "office":
		does(h, GoCommand.new("office"))
	return h


## The evening the letters are on the glass, with the server reached from the new desk, so that only Gittan waits.
func window_painted() -> GameHost:
	var h: GameHost = _signed()
	_reach_server(h)
	while int(firm(h)["office"]["sign_day"]) > int(firm(h)["day"]):
		end_day(h)
	return h


## Let in by a rule, tried from the new desk, and back in the garage with nothing left at the bench.
func _reach_server(h: GameHost) -> void:
	does(h, GoCommand.new("garage"))
	does(h, AddRuleCommand.new("router5", {"action": "allow", "proto": "tcp", "port": 443, "from": "203.0.113.72", "to_ip": str(device(h, "server")["ports"]["eth0"]["ip"])}))
	does(h, GoCommand.new("office"))
	equal(connects(h, "o_pc", "203.0.113.58", 443)["code"], "OK", "the server answers")
	does(h, GoCommand.new("garage"))
	if Guide.step(h.get_state()) == "micke_more":
		_micke_has_more(h)


## On the internet, and Gittan knows what it should say on the window. The player is in the office.
func _signed() -> GameHost:
	var h: GameHost = wired("foretag")
	does(h, SetInternetCommand.new("o_router", "fixed", "203.0.113.72", "255.255.255.0", "203.0.113.1"))
	does(h, SetDhcpCommand.new("o_router", true, "192.168.1.100", "192.168.1.150"))
	_online_again(h)
	while GuideSites._has_mail(h.get_state(), "gittan_sign") == false:
		end_day(h)
	if place_of(h) != "office":
		does(h, GoCommand.new("office"))
	does(h, SetSignCommand.new("Networks"))
	return h


func _online_again(h: GameHost) -> void:
	equal(ping(h, "o_pc", "stadsnat.example")["code"], "OK", "it answers")


## Where the player is.
func place_of(h: GameHost) -> String:
	return str(h.get_state()["place"]["at"])


## The router in place and both cables in.
func wired(plan: String) -> GameHost:
	var h: GameHost = offered(plan)
	does(h, PlaceDeviceCommand.new(int(GuideSites._orders(h.get_state(), "office", "arrived")[0]["id"])))
	does(h, ConnectCableCommand.new("o_fibre/lan", "o_router/wan"))
	does(h, ConnectCableCommand.new("o_pc/eth0", "o_router/lan1"))
	return h


func _from_the_isp(h: GameHost) -> void:
	does(h, SetInternetCommand.new("o_router", "auto"))
	does(h, SetDhcpCommand.new("o_router", true, "192.168.1.100", "192.168.1.150"))


## Set right, and somebody has seen it from the PC there.
func _online(h: GameHost) -> void:
	_from_the_isp(h)
	equal(ping(h, "o_pc", "stadsnat.example")["code"], "OK", "it answers")


## Micke's forum has the memory he asked for, so that nothing else is left at the bench.
func _micke_has_more(h: GameHost) -> void:
	var forum: String = machine_id(h, "micke")
	var old: Dictionary = (device(h, "server")["machines"] as Array).filter(func(made: Dictionary) -> bool: return str(made["id"]) == forum)[0]
	does(h, SetMachinePowerCommand.new(forum, false))
	does(h, SetMachineCommand.new(forum, int(person(h, "micke")["memory"]), int(old["disk"]), str(old["ip"]), str(old["mask"]), str(old["gateway"])))
	does(h, SetMachinePowerCommand.new(forum, true))
	does(h, AskCustomerCommand.new("micke"))
