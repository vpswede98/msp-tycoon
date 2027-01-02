extends "res://tests/case_firm.gd"
## The step of keeping the customers' machines away from the firm's own PCs, and the whole
## story played by somebody who does what the friend asks, with addresses, ports and masks of
## their own.

const HIS_OLD: Dictionary = {"ip": "192.168.1.10", "mask": "255.255.255.0", "gateway": "192.168.1.1"}
const PLANS: Dictionary = {
	"as suggested": {"net": "192.168.1.0", "prefix": 24, "router": 1, "lan": "lan1", "pc": 10, "server": 5, "socket": "5", "first": 30},
	"ten": {"net": "10.0.0.0", "prefix": 24, "router": 254, "lan": "lan3", "pc": 7, "server": 200, "socket": "12", "first": 60},
	"a small one": {"net": "172.16.5.64", "prefix": 27, "router": 3, "lan": "lan4", "pc": 2, "server": 9, "socket": "17", "first": 14},
}

var _friend: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/friend.json")) as Dictionary


func _ip(plan: Dictionary, number: int) -> String:
	return Ip.to_text(Ip.parse(str(plan["net"])) + number)


## Jocke's PC follows its cable and the network, the way the game does it for him.
func _jocke(h: GameHost) -> void:
	var state: Dictionary = h.get_state()
	var wanted: Dictionary = Guide.pc2_settings(state, _friend)
	if not Guide.pc2_matches(state, wanted):
		does(h, SetPcAddressCommand.new("pc2", wanted["ip"], wanted["mask"], wanted["gateway"], ""))


## Do what the step asks for.
func _do(h: GameHost, step: String, plan: Dictionary) -> void:
	var state: Dictionary = h.get_state()
	var target: Dictionary = Guide.targets(state)
	var mask: String = Ip.to_text(Ip.mask_from_prefix(int(plan["prefix"])))
	var gateway: String = _ip(plan, int(plan["router"]))
	var firm_now: Dictionary = state["firm"]
	var who: String = step.get_slice("_", 0)
	match step:
		"cable_pc1", "cable_pc2", "cable_router", "move_pc2", "cable_wan", "cable_lan", "cable_pc2_back", "cable_laptop":
			_plug(h, target, plan)
		"address_pc1":
			pc(h, "pc1", HIS_OLD["ip"], HIS_OLD["mask"])
		"ping_pc2", "ping_far":
			ping(h, "pc1", str(state["devices"]["pc2"]["ports"]["eth0"]["ip"]))
		"address_router":
			router(h, "eth0", HIS_OLD["gateway"])
		"ping_router":
			ping(h, "pc1", HIS_OLD["gateway"])
		"address_eth1":
			router(h, "eth1", str(_friend["pc2_on_router"]["gateway"]))
		"gateway_pc1":
			pc(h, "pc1", HIS_OLD["ip"], HIS_OLD["mask"], HIS_OLD["gateway"])
		"request":
			does(h, NoteSeenCommand.new("micke_mail"))
		"order_fibre":
			does(h, OrderFibreCommand.new("foretag"))
		"router_full":
			does(h, OrderItemCommand.new("r5"))
		"wait_fibre", "wait_router", "wait_server", "wait_micke", "micke_home", "wait_payment", "gittan_address_wait", "full_wait", "stop_tonight", \
				"next_customer", "tyres_wait", "shelf_wait", "month_wait", "first_done", "gittan_pay", "zeb_pay", "tomas_pay", "ingegerd_pay", "net_wait":
			end_day(h)
		"place_router", "place_server", "shelf_up":
			does(h, PlaceDeviceCommand.new(int(target["order"])))
		"router_inside", "router_still_factory":
			does(h, SetRouterLanCommand.new("router5", gateway, mask))
			pc(h, "pc1", _ip(plan, int(plan["pc"])), mask)
		"router_internet":
			internet(h, FIRST)
		"pc_gateway":
			pc(h, "pc1", _ip(plan, int(plan["pc"])), mask, gateway)
		"ping_gateway":
			ping(h, "pc1", "203.0.113.1")
		"nat_off":
			does(h, SetNatCommand.new("router5", false))
			ping(h, "pc1", "203.0.113.1")
		"nat_on":
			does(h, SetNatCommand.new("router5", true))
			equal(ping(h, "pc1", "203.0.113.1")["code"], "OK", "out")
			does(h, NoteSeenCommand.new("ping_out"))
		"ping_name", "ping_name_again":
			ping(h, "pc1", "stadsnat.example")
		"set_dns":
			pc_dns(h, "pc1", _ip(plan, int(plan["pc"])), gateway, "198.51.100.53", mask)
		"online_done":
			does(h, NoteSeenCommand.new("mail_reply_%d" % int(firm_now["day"])))
		"read_ad":
			does(h, BuyServerCommand.new())
		"level_server":
			does(h, LevelServerCommand.new())
		"power_server":
			does(h, SetPowerCommand.new(true))
		"cable_server":
			cable(h, "server/eth0", "switch/" + str(plan["socket"]))
		"server_address":
			does(h, SetServerAddressCommand.new(_ip(plan, int(plan["server"])), mask, gateway))
		"ping_server":
			equal(ping(h, "pc1", _ip(plan, int(plan["server"])))["code"], "OK", "the server answers")
		"talk_micke":
			does(h, NoteSeenCommand.new("micke_talked"))
		"name_firm":
			does(h, SetFirmNameCommand.new("Garaget"))
		"dhcp_on":
			does(h, SetDhcpCommand.new("router5", true, _ip(plan, int(plan["first"]) + 8), _ip(plan, int(plan["first"]) + 12)))
		"make_machine":
			_machine(h, "micke", plan)
		"start_machine":
			does(h, SetMachinePowerCommand.new("vm1", true))
		"micke_inside", "ask_micke":
			equal(tries(h)[-1]["code"], "OK", step)
		"open_door":
			for port: int in [22, 80]:
				allow(h, port, _ip(plan, int(plan["first"])))
		"write_invoice":
			does(h, SendInvoiceCommand.new())
		"gittan_read", "zeb_read", "tomas_read", "ingegerd_read":
			does(h, NoteSeenCommand.new("mail_" + who))
			if who == "ingegerd":
				equal(Guide.targets(h.get_state()), {"kind": "thing", "thing": "paper_letter"}, "her letter is still on the bench")
				does(h, NoteSeenCommand.new("letter_ingegerd"))
		"gittan_answer", "zeb_answer", "tomas_answer", "ingegerd_answer":
			does(h, AnswerCustomerCommand.new(who))
		"gittan_address":
			does(h, OrderExtraAddressCommand.new())
		"gittan_second":
			does(h, SetExtraAddressCommand.new("router5", SECOND))
		"gittan_work", "zeb_work", "tomas_work", "ingegerd_work":
			_serve(h, who, plan)
		"gittan_invoice", "zeb_invoice", "tomas_invoice", "ingegerd_invoice":
			does(h, SendInvoiceCommand.new(who))
		"late_read":
			does(h, NoteSeenCommand.new("mail_tomas_late_%d" % int((firm(h)["stops"] as Array)[-1]["day"])))
		"net_read":
			does(h, NoteSeenCommand.new("mail_net"))
		"net_look":
			var zeb: String = str(Guide.machine_of(state, "zeb")["id"])
			equal(does(h, ReachFromMachineCommand.new(zeb, "pc1"))["trace"]["code"], "OK", "nothing stops his machine yet")
			does(h, NoteSeenCommand.new(Guide.SAW_NO_WALL))
		"net_order":
			equal(Guide.net_values(state)["items"], "Tallnet S24V and Tallnet R8", "what to order")
			for item: String in ["s24v", "r8"]:
				does(h, OrderItemCommand.new(item))
		"net_fit":
			does(h, PlanStopCommand.new(["network"], "tonight", true))
		"net_vlan", "net_router", "net_cable", "net_server", "net_page", "net_address", "net_rules", "net_reach":
			_keep_apart(h, step, Guide.net_values(state))
		"net_proof":
			does(h, NoteSeenCommand.new(Guide.SAW_THE_WALL))
		"full_order":
			for item: String in ["mem2", "disk146"]:
				does(h, OrderItemCommand.new(item))
		"full_fit":
			does(h, PlanStopCommand.new(["mem2", "disk146"], "tonight", true))
		"tyres_read":
			does(h, NoteSeenCommand.new("tyre_note"))
		"shelf_order":
			does(h, OrderItemCommand.new("shelf"))
		"move_server":
			does(h, PlanStopCommand.new(["move"], "tonight", true))
		"month_page":
			does(h, NoteSeenCommand.new(Guide.page_key(state)))
		"chapter_end":
			does(h, CloseChapterCommand.new())
		_:
			check(false, "nothing to do for " + step)


func _plug(h: GameHost, target: Dictionary, plan: Dictionary) -> void:
	var from: String = str(target["from"][0])
	var to: String = str(target["to"][0])
	if bool(target["pull"]):
		var held: Dictionary = device(h, from.get_slice("/", 0))["ports"][from.get_slice("/", 1)]
		does(h, DisconnectCableCommand.new(int(held["cable_id"])))
		from = str(held["peer"])
	if to == "router5/lan1":
		to = "router5/" + str(plan["lan"])
	cable(h, from, to)


## The router's network and the first free number for this customer.
func _machine(h: GameHost, customer: String, plan: Dictionary) -> String:
	var box: Dictionary = device(h, "router5")
	var net: Dictionary = Guide.nets_near(box, "server")[0]
	var number: int = int(plan["first"]) + ORDER.find(customer)
	var ip: String = Ip.to_text(Ip.network_of(Ip.parse(net["ip"]), Ip.parse(net["mask"])) + number)
	var wants: Dictionary = person(h, customer)
	var made: Dictionary = does(h, CreateMachineCommand.new(customer, int(wants["memory"]), int(wants["disk"]), "barkbat", ip, net["mask"], net["ip"],
			customer if customer != "micke" else ""))
	if customer != "micke":
		does(h, SetMachinePowerCommand.new(str(made.get("machine_id", "")), true))
	return ip


func _serve(h: GameHost, customer: String, plan: Dictionary) -> void:
	var ip: String = _machine(h, customer, plan)
	var outside: int = 2 if customer in ["gittan", "tomas"] else 1
	var from: String = str(person(h, customer)["only_from"])
	for door: Dictionary in person(h, customer)["doors"]:
		allow(h, int(door["port"]), ip, {"proto": door["proto"], "to_port": door["inside"], "outside": outside, "from": from if from != "" else "any"})
	if customer in ["gittan", "tomas", "ingegerd"]:
		does(h, PointNameCommand.new(customer, SECOND if outside == 2 else FIRST))
	equal(ask(h, customer)[-1]["code"], "OK", customer + " gets in")


## Each step with nothing but the numbers in Jocke's line.
func _keep_apart(h: GameHost, step: String, values: Dictionary) -> void:
	match step:
		"net_vlan":
			does(h, SetVlanCommand.new("switch", int(values["new_vlan"]), "Servers"))
		"net_router":
			does(h, SetRouterNetCommand.new("router5", 0, net_of(values["new_ip"], "lan" + str(values["free_lan"]), 0, "Servers")))
		"net_cable":
			does(h, SetPortVlanCommand.new("switch", values["free_port"], "access", 10))
			cable(h, "switch/" + str(values["free_port"]), "router5/lan" + str(values["net_port"]))
		"net_server":
			does(h, SetPortVlanCommand.new("switch", values["server_port"], "access", 10))
		"net_page":
			does(h, SetServerAddressCommand.new(values["suggest_ip"], "255.255.255.0", values["net_ip"]))
		"net_address":
			for made: Dictionary in device(h, "server")["machines"]:
				if str(made["name"]) == str(values["machine"]):
					does(h, SetMachineCommand.new(made["id"], int(made["memory"]), int(made["disk"]), values["suggest_ip"], "255.255.255.0", values["net_ip"]))
		"net_rules":
			for made: Dictionary in device(h, "router5")["rules"]:
				if int(made["id"]) == int(values["rule_id"]):
					var changed: Dictionary = made.duplicate()
					changed["to_ip"] = values["rule_should"]
					does(h, ChangeRuleCommand.new("router5", int(made["id"]), changed))
		"net_reach":
			does(h, SetReachCommand.new("router5", 2, 1, false))


func test_the_whole_story_with_addresses_of_ones_own() -> void:
	for label: String in PLANS:
		var h: GameHost = host()
		var met: Array[String] = []
		var last: String = ""
		var again: int = 0
		for turn: int in 400:
			_jocke(h)
			var step: String = Guide.step(h.get_state())
			if step in ["keep_on", "micke_more", "tomas_moved"]:
				break
			again = again + 1 if step == last else 0
			if again > 40 or not failures.is_empty():
				check(false, "%s: stuck at %s after %s" % [label, step, str(met.slice(-6))])
				return
			if step != last:
				met.append(step)
			last = step
			_do(h, step, PLANS[label])
		equal([firm(h)["chapter"]["state"], troubles(h), firm(h)["net"]["state"]], ["closed", {}, "done"], label + ": played to the end")
		for step: String in ["net_read", "net_look", "net_order", "net_wait", "net_fit", "net_vlan", "net_router", "net_cable", "net_server", "net_page", "net_address", "net_rules", "net_reach"]:
			check(met.has(step), "%s: met %s" % [label, step])
		check(met.find("tomas_read") > met.find("net_reach"), label + ": Tomas waits for it")
		equal(firm(h)["net"]["beside"], [], label + ": nobody is beside anybody")
		var office: Dictionary = Guide.own_net(h.get_state(), "pc2")
		check(not office.is_empty(), label + ": Jocke followed")


func test_when_it_is_brought_up() -> void:
	var h: GameHost = at("zeb")
	var day: int = int(firm(h)["day"])
	equal([firm(h)["net"]["state"], firm(h)["net"]["day"], firm(h)["next"]["day"]], ["none", day + 1, day + 1], "the day after he paid")
	check(str(firm(h)["next"]["text"]).contains("Zeb"), "the calendar says so")
	refused(h.submit(OrderItemCommand.new("s24v")), "NOT_WANTED", "not on the list yet", "item")
	refused(h.submit(PlanStopCommand.new(["network"], "now", true)), "NOT_HERE", "nothing to fit", "what")
	var reply: Dictionary = end_day(h)
	equal(event_of(reply, "net_asked"), {"type": "net_asked", "day": day + 1, "customer": "zeb"}, "he writes")
	equal(firm(h)["net"]["missing"], ["Tallnet S24V", "Tallnet R8"], "what it takes")
	equal([firm(h)["net"]["apart"], (firm(h)["net"]["reaches"] as Array).size()], [false, 6], "three machines, two PCs")
	for wait: int in 12:
		end_day(h)
	equal([firm(h)["net"]["state"], person(h, "tomas")["state"], person(h, "tomas")["ask_day"]], ["asked", "none", -1], "Tomas waits as long as it takes")


func test_ordering_sending_back_and_fitting() -> void:
	var h: GameHost = at("zeb")
	end_day(h)
	var money: int = int(firm(h)["money"])
	var one: int = int(does(h, OrderItemCommand.new("s24v"))["order_id"])
	equal([firm(h)["net"]["state"], money - int(firm(h)["money"]), firm(h)["net"]["missing"]], ["asked", 1295, ["Tallnet R8"]], "one of two")
	var two: int = int(does(h, OrderItemCommand.new("r8"))["order_id"])
	equal([firm(h)["net"]["state"], money - int(firm(h)["money"])], ["ordered", 2790], "both")
	refused(h.submit(OrderItemCommand.new("r8")), "ALREADY_OWNED", "one is enough", "item")
	refused(h.submit(PlanStopCommand.new(["network"], "now", true)), "NOT_ARRIVED", "not here", "what")
	end_day(h)
	equal(firm(h)["net"]["state"], "here", "by the door")
	refused(h.submit(PlaceDeviceCommand.new(one)), "GOES_INSIDE", "it takes a stop")
	does(h, ReturnItemCommand.new(two))
	equal(firm(h)["net"]["state"], "asked", "sent back again")
	two = int(does(h, OrderItemCommand.new("r8"))["order_id"])
	end_day(h)
	var old: Dictionary = {}
	for order: Dictionary in firm(h)["orders"]:
		if str(order["item"]) == "r5":
			old = order
	does(h, PlanStopCommand.new(["network"], "tonight", false))
	refused(h.submit(ReturnItemCommand.new(two)), "STOP_PLANNED", "needed tonight")
	var reply: Dictionary = end_day(h)
	var done: Dictionary = event_of(reply, "stop_done")
	equal([done["what"], done["minutes"]], [["network"], 30], "half an hour")
	equal(firm(h)["net"]["state"], "fitted", "in")
	refused(h.submit(ReturnItemCommand.new(two)), "NO_RETURN", "it stays")
	refused(h.submit(PlanStopCommand.new(["network"], "now", true)), "ALREADY_FITTED", "once is enough", "what")
	var nets: Array = device(h, "router5")["nets"]
	if int(firm(h)["day"]) <= int(old["return_until"]):
		does(h, ReturnItemCommand.new(int(old["id"])))
		refused(h.submit(OrderItemCommand.new("r5")), "ALREADY_OWNED", "no place for it", "item")
	else:
		refused(h.submit(ReturnItemCommand.new(int(old["id"]))), "TOO_LATE", "the old one is ours")
	equal([device(h, "router5")["model"], device(h, "router5")["nets"]], ["r8", nets], "and the new one is not touched")


func test_an_old_box_that_came_late_has_no_place() -> void:
	var h: GameHost = at("zeb")
	h._sim.firm._order(1)["state"] = "returned"
	var late: int = int(does(h, OrderItemCommand.new("r5g"))["order_id"])
	new_boxes(h)
	refused(h.submit(PlaceDeviceCommand.new(late)), "PLACE_TAKEN", "the new one stands there")
	equal(ask(h, "zeb")[-1]["code"], "OK", "and works")
	does(h, ReturnItemCommand.new(late))
	equal(ask(h, "zeb")[-1]["code"], "OK", "also after it went back")


func test_with_the_parts_in_the_same_stop() -> void:
	var h: GameHost = at("zeb")
	h._sim.firm.customers.of("ingegerd")["state"] = "asked"
	does(h, OrderItemCommand.new("disk146"))
	end_day(h)
	for item: String in ["s24v", "r8"]:
		does(h, OrderItemCommand.new(item))
	end_day(h)
	equal(does(h, PlanStopCommand.new(["network", "disk146"], "now", true))["events"][0]["minutes"], 180, "the longest of them")
	equal([firm(h)["net"]["state"], device(h, "server")["parts"]], ["fitted", ["disk146"]], "both are in")


func test_done_is_the_result_and_nothing_else() -> void:
	var h: GameHost = at("apart")
	equal([firm(h)["net"]["state"], firm(h)["net"]["reaches"], firm(h)["net"]["cut_off"], firm(h)["net"]["beside"]], ["done", [], [], []], "done")
	var day: int = int(firm(h)["day"])
	check(int(person(h, "tomas")["ask_day"]) >= day + 2, "and Tomas writes in a few days")
	does(h, SetReachCommand.new("router5", 1, 2, true))
	equal([firm(h)["net"]["state"], firm(h)["net"]["apart"]], ["done", false], "it stays done, and it can be seen that it is open again")
	var line: Dictionary = firm(h)["net"]["reaches"][0]
	equal([line["customer"], line["machine_ip"], line["pc"], line["pc_ip"], line["way"], line["from_net"], line["to_net"]],
			["micke", HOME["micke"], "pc1", "10.10.10.10", "router", "Office", "PCs"], "who, what and how")


func test_pulling_the_plug_proves_nothing() -> void:
	var h: GameHost = at("zeb")
	end_day(h)
	unplug(h, "pc1/eth0")
	unplug(h, "pc2/eth0")
	equal([firm(h)["net"]["state"], firm(h)["net"]["idle"], firm(h)["net"]["reaches"]], ["asked", "office", []], "the office has to be online")


func test_apart_by_luck_is_told() -> void:
	var h: GameHost = at("zeb")
	new_boxes(h)
	# Two networks on one wire: other addresses, a router between them, and no VLAN.
	does(h, SetRouterNetCommand.new("router5", 0, net_of("10.10.10.1", "lan2", 0, "PCs")))
	cable(h, "switch/23", "router5/lan2")
	for id: String in ["pc1", "pc2"]:
		pc_dns(h, id, "10.10.10.%d" % (10 if id == "pc1" else 20), "10.10.10.1", "198.51.100.53")
	does(h, SetReachCommand.new("router5", 1, 2, false))
	equal([firm(h)["net"]["state"], (firm(h)["net"]["beside"] as Array).size()], ["done", 6], "nothing gets through, but they share a wire")


func test_already_apart_when_he_would_have_written() -> void:
	var h: GameHost = at("zeb")
	# One PC without an address, and a machine for nobody in between, is not enough. A firewall is.
	h._sim._become(h._sim._devices["switch"], "s24v")
	h._sim._become(h._sim._devices["router5"], "r8")
	h._sim.firm.net.state = "asked"
	office_apart(h)
	h._sim.firm.net.reset()
	h._sim.firm.net.day = int(firm(h)["day"]) + 1
	h._sim.firm.customers.of("tomas")["ask_day"] = -1
	var reply: Dictionary = end_day(h)
	equal([event_of(reply, "net_asked"), firm(h)["net"]["state"]], [{}, "done"], "nobody has seen anything")
	check(int(person(h, "tomas")["ask_day"]) >= 0, "and Tomas is on his way")


## Everything the shop sells can be found on its list at some time, and what is on the list
## is what the host takes an order for.
func test_the_list_and_the_orders_agree() -> void:
	var shop: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/shop.json")) as Dictionary
	var found: Dictionary = {}
	for stage: String in ["micke", "gittan", "zeb", "apart", "tomas", "ingegerd", "after"]:
		var h: GameHost = at(stage)
		for evening: int in 12:
			for raw: Variant in shop["items"] as Array:
				if (raw as Dictionary).has("only"):
					continue  # sold for one place alone, see tests/test_mill_ways.gd
				var item: String = str((raw as Dictionary)["id"])
				var listed: bool = (firm(h)["price_list"] as Array).has(item)
				var code: String = str(OrderItemCommand.new(item).validate(h.get("_sim") as NetworkSim)["code"])
				check(listed == not code in ["NOT_WANTED", "UNKNOWN_ITEM"], "%s, %s: on the list %s, an order says %s" % [stage, item, listed, code])
				if listed:
					found[item] = true
			end_day(h)
	for raw: Variant in shop["items"] as Array:
		# What is for the clinic's spring or the race day is not sold in these stages: tests/test_race_day.gd orders the drums.
		check(found.has(str((raw as Dictionary)["id"])) or (raw as Dictionary).has("sold_by") or (raw as Dictionary).has("only") or str((raw as Dictionary).get("from", "")) in ["care_c3", "race"], "%s can be bought at some time" % (raw as Dictionary)["id"])


## Whoever has spent everything can still buy both boxes: Jocke lends what is missing.
func test_nobody_is_too_poor_for_the_boxes() -> void:
	var h: GameHost = at("zeb")
	for evening: int in 20:
		if str(firm(h)["net"]["state"]) == "asked":
			break
		end_day(h)
	equal(str(firm(h)["net"]["state"]), "asked", "Zeb has written")
	(h.get("_sim") as NetworkSim).firm.money = 0
	for item: String in ["s8", "s24v", "r8"]:
		if (firm(h)["price_list"] as Array).has(item) and not (firm(h)["orders"] as Array).any(func(order: Dictionary) -> bool: return str(order["item"]) == item):
			check(bool(h.submit(OrderItemCommand.new(item))["ok"]), "%s with an empty account" % item)
	check(int(firm(h)["money"]) >= 0 and int(firm(h)["loan"]) > 0, "Jocke lends the rest: %s kr, owed %s kr" % [firm(h)["money"], firm(h)["loan"]])
	end_day(h)
	for order: Dictionary in firm(h)["orders"]:
		check(str(order["state"]) != "ordered", "%s is here the next evening" % order["item"])
