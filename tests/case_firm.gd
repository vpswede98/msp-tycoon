extends "res://tests/case.gd"
## Base for the tests of the firm with several customers. `at()` gives a host where the
## customers up to a given one have been set up the right way and have paid. The way there is
## played once through commands and then loaded from its save.

const ORDER: PackedStringArray = ["micke", "gittan", "zeb", "tomas", "ingegerd"]
const FIRST := "203.0.113.58"
const SECOND := "203.0.113.59"
const HOME: Dictionary = {"micke": "192.168.1.30", "gittan": "192.168.1.31", "zeb": "192.168.1.32",
		"tomas": "192.168.1.33", "ingegerd": "192.168.1.34"}

static var _played: Dictionary = {}


func at(stage: String) -> GameHost:
	if not _played.has(stage):
		var h: GameHost
		if stage == "micke":
			h = host()
			online(h)
			_first_customer(h)
		elif stage == "apart":
			h = at("zeb")
			new_boxes(h)
			office_apart(h)
		elif stage == "moved":
			h = at("ingegerd")
			move_server(h)
		elif stage == "closed":
			h = at("moved")
			while str(firm(h)["chapter"]["state"]) == "open" and int(firm(h)["day"]) < 400:
				end_day(h)
			does(h, CloseChapterCommand.new())
		elif stage == "after":
			h = at("closed")
			equal(types(end_day(h)), ["night_call"], "the power goes")
			through_the_night(h)
		else:
			h = at("apart" if stage == "tomas" else ORDER[ORDER.find(stage) - 1])
			until_asked(h, stage)
			serve(h, stage)
			until_paid(h, stage)
		_played[stage] = JSON.stringify(h.to_save())
	var out: GameHost = host()
	check(out.load_save(JSON.parse_string(_played[stage]) as Dictionary), "the save at " + stage + " loads")
	return out


## The evening after the night, for a player who has done every step on the way there and read every mail.
func after_chapter_1() -> GameHost:
	var saved: Dictionary = at("after").to_save()
	saved["jobs"] = [true, true, true]
	saved["firm"]["online"] = [true, true, true, true]
	(saved["firm"]["seen"] as Array).append_array(["mail_reply_15", Guide.STAMPED, "mail_micke_night"])
	var h: GameHost = host()
	check(h.load_save(saved), "loads")
	equal(Guide.step(h.get_state()), "keep_on", "chapter 1 needs nothing more")
	return h


## The power is out: get everybody in again, tell Micke and go home.
func through_the_night(h: GameHost) -> void:
	for command: NetCommand in [NightDoorCommand.new(), RollGeneratorCommand.new(), PlugCommand.new("radiator", false), PlugCommand.new("pc2", false),
			GeneratorLeadCommand.new(1), StartGeneratorCommand.new(), WallPlugCommand.new(false), StartGeneratorCommand.new(), NightCallMickeCommand.new(), EndDayCommand.new()]:
		does(h, command)


## Until Zeb has written about what he sees, and then both boxes ordered and fitted.
func new_boxes(h: GameHost, told: bool = true) -> void:
	while str(firm(h)["net"]["state"]) == "none" and int(firm(h)["day"]) < 400:
		if types(end_day(h)).has("night_call"):
			through_the_night(h)
	for item: String in ["s24v", "r8"]:
		does(h, OrderItemCommand.new(item))
	delivered(h)
	does(h, PlanStopCommand.new(["network"], "now", told))
	equal(firm(h)["net"]["state"], "fitted", "the boxes are in")


## The firm's own PCs in a VLAN and a network of their own. The customers stay where they are.
func office_apart(h: GameHost) -> void:
	does(h, SetVlanCommand.new("switch", 20, "PCs"))
	var link: String = str(Guide.free_ports(h.get_state(), "switch")[-1])
	var lan: String = str(Guide.free_ports(h.get_state(), "router5", "wan")[0])
	for port: String in [str(device(h, "pc1")["ports"]["eth0"]["peer"]), str(device(h, "pc2")["ports"]["eth0"]["peer"]), link]:
		does(h, SetPortVlanCommand.new("switch", port.get_slice("/", 1), "access", 20))
	does(h, SetRouterNetCommand.new("router5", 0, net_of("10.10.10.1", lan.get_slice("/", 1), 0, "PCs")))
	does(h, ConnectCableCommand.new(link, lan))
	pc_dns(h, "pc1", "10.10.10.10", "10.10.10.1", "198.51.100.53")
	pc_dns(h, "pc2", "10.10.10.20", "10.10.10.1", "198.51.100.53")
	equal(does(h, SetReachCommand.new("router5", 1, 2, false)).get("net_done", false), true, "that was it")


## A network for SetRouterNetCommand.
func net_of(ip: String, port: String, tag: int = 0, name: String = "", mask: String = "255.255.255.0") -> Dictionary:
	return {"name": name, "ip": ip, "mask": mask, "port": port, "tag": tag, "dhcp": {"on": false, "first": "", "last": ""}}


func _first_customer(h: GameHost) -> void:
	micke_gone(h)
	doors(h)
	does(h, SetFirmNameCommand.new("Garaget"))
	equal(tries(h).size(), 2, "Micke is in")
	does(h, SendInvoiceCommand.new())
	skip(h)


func person(h: GameHost, customer: String) -> Dictionary:
	return firm(h)["customers"][customer] as Dictionary


## Go home until this customer has written.
func until_asked(h: GameHost, customer: String) -> void:
	if customer == "tomas" and str(firm(h)["net"]["state"]) == "none":
		# He waits until the customers cannot get at the firm's own PCs.
		new_boxes(h)
		office_apart(h)
	while str(person(h, customer)["state"]) == "none" and int(firm(h)["day"]) < 400:
		end_day(h)
	equal(person(h, customer)["state"], "asked", customer + " has written")


func until_paid(h: GameHost, customer: String) -> void:
	while str(person(h, customer)["state"]) != "paid" and int(firm(h)["day"]) < 400:
		end_day(h)


## The right machine, doors and name for a customer, a try that works, and the invoice.
func serve(h: GameHost, customer: String) -> void:
	answer(h, customer)
	match customer:
		"gittan":
			second_address(h)
			machine_for(h, customer)
			door_for(h, customer, 2)
			does(h, PointNameCommand.new(customer, SECOND))
		"zeb":
			machine_for(h, customer)
			door_for(h, customer, 1)
		"tomas":
			machine_for(h, customer)
			door_for(h, customer, 2)
			does(h, PointNameCommand.new(customer, SECOND))
		"ingegerd":
			parts_in(h)
			machine_for(h, customer)
			door_for(h, customer, 1)
			does(h, PointNameCommand.new(customer))
	equal(ask(h, customer)[-1]["code"], "OK", customer + " gets in")
	does(h, SendInvoiceCommand.new(customer))


func second_address(h: GameHost) -> void:
	does(h, OrderExtraAddressCommand.new())
	does(h, SetExtraAddressCommand.new("router5", SECOND))


## A running machine of the size the customer asked for. Returns its id.
func machine_for(h: GameHost, customer: String, ip: String = "") -> String:
	var wants: Dictionary = person(h, customer)
	var made: Dictionary = does(h, CreateMachineCommand.new(customer, int(wants["memory"]), int(wants["disk"]), "barkbat",
			ip if ip != "" else str(HOME[customer]), "255.255.255.0", "192.168.1.1", customer))
	does(h, SetMachinePowerCommand.new(str(made.get("machine_id", "")), true))
	return str(made.get("machine_id", ""))


## The rule for each door the customer named.
func door_for(h: GameHost, customer: String, outside: int) -> void:
	var from: String = str(person(h, customer)["only_from"])
	for door: Dictionary in person(h, customer)["doors"]:
		allow(h, int(door["port"]), str(HOME[customer]), {"proto": door["proto"], "to_port": door["inside"], "outside": outside,
				"from": from if from != "" else "any"})


## The rule that leads to this customer's machine on a port, or {}.
func rule_for(h: GameHost, customer: String, port: int) -> Dictionary:
	for found: Dictionary in device(h, "router5")["rules"]:
		if str(found["to_ip"]) == str(HOME[customer]) and int(found["port"]) == port:
			return found
	return {}


## Both parts ordered and fitted in one stop that everyone was told about.
func parts_in(h: GameHost) -> void:
	for item: String in ["mem2", "disk146"]:
		does(h, OrderItemCommand.new(item))
	delivered(h)
	does(h, PlanStopCommand.new(["mem2", "disk146"], "now", true))


## Go home until everything that was ordered is here.
func delivered(h: GameHost) -> void:
	while (firm(h)["orders"] as Array).any(func(order: Dictionary) -> bool: return str(order["state"]) == "ordered"):
		end_day(h)


## From the note on the tyres to the server on the wall.
func move_server(h: GameHost) -> void:
	while str(firm(h)["move"]["state"]) == "none" and int(firm(h)["day"]) < 400:
		end_day(h)
	var order_id: int = int(does(h, OrderItemCommand.new("shelf"))["order_id"])
	delivered(h)
	does(h, PlaceDeviceCommand.new(order_id))
	does(h, PlanStopCommand.new(["move"], "tonight", true))
	end_day(h)
	does(h, NoteSeenCommand.new("mail_tomas_late_%d" % int((firm(h)["stops"] as Array)[-1]["day"])))


## Say yes to a customer who has not been answered yet.
func answer(h: GameHost, customer: String) -> void:
	if customer != "micke" and int(person(h, customer)["answered_day"]) < 0:
		does(h, AnswerCustomerCommand.new(customer))


## Let a customer try. They have been told yes first.
func ask(h: GameHost, customer: String) -> Array:
	answer(h, customer)
	return does(h, AskCustomerCommand.new(customer)).get("tries", [{"code": ""}]) as Array


func troubles(h: GameHost) -> Dictionary:
	var out: Dictionary = {}
	for customer: String in firm(h)["customers"]:
		if not (person(h, customer)["trouble"] as Dictionary).is_empty():
			out[customer] = person(h, customer)["trouble"]["code"]
	return out


func types(reply: Dictionary) -> Array:
	return (reply["events"] as Array).map(func(event: Dictionary) -> String: return str(event["type"]))


func event_of(reply: Dictionary, type: String) -> Dictionary:
	for event: Dictionary in reply["events"]:
		if str(event["type"]) == type:
			return event
	return {}


## A failed try: its code, its words, and that nothing counts as reached.
func fails(result: Dictionary, code: String, label: String) -> void:
	equal(result["code"], code, label)
	texts_filled(result, label)
	check(str(result["check"]) != "", label + ": says what to do")
	check(not str(result["text"]).contains("  ") and not str(result["plain"]).contains("  "), label + ": no gap in the text")


## Take a way through a router or a machine apart and put it back: the machine's id.
func machine_id(h: GameHost, customer: String) -> String:
	for made: Dictionary in device(h, "server")["machines"]:
		if str(made["customer"]) == customer:
			return str(made["id"])
	return ""
