extends "res://tests/case_site.gd"
## The rules the places outside the garage need: walls, boxes behind boxes, what comes with an
## address, what is forgotten, and several lines from the ISP.

const WEB := "198.51.100.10"


func test_what_is_wrong_in_the_clinic_comes_by_itself() -> void:
	var h: GameHost = clinic()
	equal([address(h, "k_rec"), address(h, "k_card"), address(h, "k_treat")], ["192.168.0.100", "192.168.0.101", "192.168.1.102"], "two networks in one clinic")
	var stopped: Dictionary = ping(h, "k_rec", WEB)
	equal([stopped["code"], stopped["fail_device"]], ["NO_ROUTE", "k_air"], "the reception's way ends at Viktor's box")
	texts_filled(stopped, "no way out")
	check(str(stopped["plain"]).contains("Tallnet W4") and str(stopped["plain"]).contains("internet side"), "and it says what is missing: " + str(stopped["plain"]))
	equal(ping(h, "k_treat", WEB)["code"], "OK", "the treatment room works")
	equal(connects(h, "k_treat", "192.168.1.20", 104)["code"], "OK", "and has its pictures")


func test_through_the_wall() -> void:
	var h: GameHost = clinic()
	var there: Dictionary = connects(h, "k_treat", "192.168.1.20", 104)
	texts_filled(there, "the pictures")
	equal(devices_in(there["forward"]), PackedStringArray(["k_treat", "k_panel", "k_switch", "k_panel", "k_xray"]), "out through one socket and in through another")
	equal([there["forward"][1]["what"], there["forward"][3]["what"]], ["Went through the wall, socket 1.", "Went through the wall, socket 2."], "each is named")
	equal(there["service"], "X-ray pictures", "and so is what it is for")
	equal([(there["cables_forward"] as Array).size(), there["back"].size()], [4, 5], "every cable is counted, and it comes back the same way")
	# Two sockets never lead to each other.
	unplug(h, "k_panel/c4")
	unplug(h, "k_panel/r4")
	does(h, ConnectCableCommand.new("k_switch/20", "k_panel/c4"))
	equal([device(h, "k_switch")["ports"]["20"]["lit"], device(h, "k_switch")["ports"]["4"]["lit"]], [false, true], "no light where nothing is at the other end")
	unplug(h, "k_treat/eth0")
	does(h, ConnectCableCommand.new("k_treat/eth0", "k_panel/r5"))
	for result: Dictionary in [ping(h, "k_treat", WEB), connects(h, "k_treat", "192.168.1.20", 104)]:
		equal([result["code"], result["fail_device"]], ["NO_LINK", "k_treat"], "socket 5 leads nowhere")
		texts_filled(result, "an empty socket")
		check(str(result["plain"]).contains("socket 5 in the cupboard"), "it says where it comes out: " + str(result["plain"]))
	pc(h, "k_treat", "192.168.1.60", "255.255.255.0", "192.168.1.1")
	equal(ping(h, "k_treat", WEB)["code"], "NO_LINK", "the same with an address typed in")
	does(h, ConnectCableCommand.new("k_panel/c5", "k_switch/21"))
	equal(ping(h, "k_treat", WEB)["code"], "OK", "until the other end is in")


func test_a_vlan_goes_through_the_wall() -> void:
	var h: GameHost = clinic()
	h._sim._become(h._sim.dev("k_switch"), "s24v")
	does(h, SetVlanCommand.new("k_switch", 20, "Away"))
	does(h, SetPortVlanCommand.new("k_switch", "5", "access", 20))
	equal(connects(h, "k_treat", "192.168.1.20", 104)["code"], "VLAN_MISMATCH", "in another VLAN")


func test_a_router_behind_a_router_gets_its_address_from_it() -> void:
	var h: GameHost = clinic()
	unplug(h, "k_air/lan1")
	unplug(h, "k_air/wan")
	does(h, ConnectCableCommand.new("k_desk/5", "k_air/wan"))
	equal(device(h, "k_air")["wan"]["ip"], "", "it has not been told to ask")
	does(h, SetInternetCommand.new("k_air", "auto"))
	var air: Dictionary = device(h, "k_air")
	equal([air["wan"]["ip"].get_slice(".", 2), air["wan"]["gateway"], air["wan"]["from"], air["wan"]["up"], air["dns"]], ["1", "192.168.1.1", "k_router", true, "198.51.100.53"], "from the clinic's router")
	check(device(h, "k_router")["dhcp"]["leases"].any(func(lease: Dictionary) -> bool: return lease["device"] == "k_air"), "which has it on its list")
	equal(h._sim.connect_port("k_guest", Ip.parse(WEB), 80)["code"], "OK", "the waiting room is on the internet, through both")
	equal(h._sim.lookup("k_guest", "stadsnat.example")["code"], "OK", "names too")
	reloaded(h)
	# It gives the address back when it stops asking.
	does(h, SetInternetCommand.new("k_air", "fixed", "192.168.1.200", "255.255.255.0", "192.168.1.1"))
	check(not device(h, "k_router")["dhcp"]["leases"].any(func(lease: Dictionary) -> bool: return lease["device"] == "k_air"), "the address is free again")
	equal(h._sim.connect_port("k_guest", Ip.parse(WEB), 80)["code"], "OK", "typed in works as well")
	does(h, SetInternetCommand.new("k_air", "auto"))
	does(h, SetDhcpCommand.new("k_router", false))
	equal(device(h, "k_air")["wan"]["ip"], "", "nobody hands out, nobody gets")


## A box with no address left makes no offer, and then the other one's is taken.
func test_a_full_box_does_not_stop_another() -> void:
	var h: GameHost = clinic()
	does(h, SetDhcpCommand.new("k_air", true, "192.168.0.100", "192.168.0.100"))
	var got: Array = ["k_rec", "k_card", "k_guest"].map(func(id: String) -> String: return address(h, id))
	equal(got.filter(func(ip: String) -> bool: return ip == "192.168.0.100").size(), 1, "one of them has the only address (%s)" % [got])
	equal(got.filter(func(ip: String) -> bool: return ip.begins_with("192.168.1.1")).size(), 2, "the others have theirs from the clinic's router")
	equal(got.filter(func(ip: String) -> bool: return got.count(ip) > 1), [], "no two the same")
	var again: GameHost = reloaded(h)
	equal(["k_rec", "k_card", "k_guest"].map(func(id: String) -> String: return address(again, id)), got, "and it is so after loading")
	does(h, SetDhcpCommand.new("k_air", true, "192.168.0.100", "192.168.0.150"))
	equal(address(h, "k_rec").begins_with("192.168.0."), true, "with addresses left the nearest one answers first again")


## The same behind a router: one that would give an address of the router's own inside network is passed over.
func test_a_router_passes_over_what_it_cannot_use() -> void:
	var h: GameHost = clinic()
	attic(h)
	unplug(h, "k_air/lan1")
	unplug(h, "k_air/wan")
	# The old router is nearer than the clinic's, and has the wireless box's own numbers inside.
	var devices: Dictionary = h.get_state()["devices"]
	var free: Array = (devices["k_desk"]["ports"] as Dictionary).keys().filter(func(port: String) -> bool: return not bool(devices["k_desk"]["ports"][port]["link"]))
	does(h, SetRouterLanCommand.new("k_r5", "192.168.0.1", "255.255.255.0"))
	does(h, SetDhcpCommand.new("k_r5", true, "192.168.0.100", "192.168.0.150"))
	does(h, ConnectCableCommand.new("k_desk/" + free[0], "k_air/wan"))
	does(h, ConnectCableCommand.new("k_desk/" + free[1], "k_r5/lan1"))
	does(h, SetInternetCommand.new("k_air", "auto"))
	var wan: Dictionary = device(h, "k_air")["wan"]
	equal([str(wan["ip"]).begins_with("192.168.1."), wan["from"]], [true, "k_router"], "from the clinic's router")
	equal(h._sim.connect_port("k_guest", Ip.parse(WEB), 80)["code"], "OK", "and the waiting room is on the internet")
	reloaded(h)


func test_not_the_same_network_on_both_sides() -> void:
	var h: GameHost = clinic()
	does(h, SetRouterLanCommand.new("k_air", "192.168.1.1", "255.255.255.0"))
	unplug(h, "k_air/lan1")
	unplug(h, "k_air/wan")
	does(h, ConnectCableCommand.new("k_desk/5", "k_air/wan"))
	var reply: Dictionary = h.submit(SetInternetCommand.new("k_air", "auto"))
	refused(reply, "OVERLAPS", "asking for an address from its own network", "mode")
	check(str(reply["text"]).contains("both of its sides") and str(reply["text"]).contains("192.168.1.0 to 192.168.1.255"), "it says why: " + str(reply["text"]))
	refused(h.submit(SetInternetCommand.new("k_air", "fixed", "192.168.1.200", "255.255.255.0", "192.168.1.1")), "OVERLAPS", "typing it in", "ip")
	does(h, SetRouterLanCommand.new("k_air", "192.168.5.1", "255.255.255.0"))
	does(h, SetDhcpCommand.new("k_air", true, "192.168.5.100", "192.168.5.150"))
	does(h, SetInternetCommand.new("k_air", "auto"))
	equal(h._sim.connect_port("k_guest", Ip.parse(WEB), 80)["code"], "OK", "with another network inside it works")
	refused(h.submit(SetRouterLanCommand.new("k_air", "192.168.1.1", "255.255.255.0")), "OVERLAPS", "and it is not taken back", "ip")
	# The other way there: the settings came first, and then the cable or the other router was changed.
	does(h, SetRouterLanCommand.new("k_router", "192.168.5.1", "255.255.255.0"))
	does(h, SetDhcpCommand.new("k_router", true, "192.168.5.100", "192.168.5.150"))
	var stopped: Dictionary = h._sim.connect_port("k_guest", Ip.parse(WEB), 80)
	equal([stopped["code"], stopped["fail_device"], device(h, "k_air")["wan"]["same_inside"]], ["SAME_ON_BOTH_SIDES", "k_air", true], "the trace stops there")
	texts_filled(stopped, "the same on both sides")
	check(str(stopped["text"]).contains("both of its sides"), "with the same words")
	reloaded(h)


func test_the_isp_gives_one_address_on_a_line() -> void:
	var h: GameHost = clinic()
	unplug(h, "k_fibre/lan")
	does(h, ConnectCableCommand.new("k_fibre/lan", "k_desk/8"))
	unplug(h, "k_air/lan1")
	unplug(h, "k_air/wan")
	does(h, ConnectCableCommand.new("k_air/wan", "k_desk/7"))
	does(h, ConnectCableCommand.new("k_router/wan", "k_desk/6"))
	unplug(h, "k_desk/1")
	does(h, SetInternetCommand.new("k_router", "auto"))
	does(h, SetInternetCommand.new("k_air", "auto"))
	equal([device(h, "k_router")["wan"]["ip"], device(h, "k_air")["wan"]["ip"]], ["203.0.113.71", ""], "the first that asked has it")
	does(h, SetInternetCommand.new("k_router", "fixed", "203.0.113.99", "255.255.255.0", "203.0.113.1"))
	unplug(h, "k_air/wan")
	does(h, ConnectCableCommand.new("k_air/wan", "k_desk/7"))
	equal(device(h, "k_air")["wan"]["ip"], "203.0.113.71", "and then it is free")


func test_the_name_server_comes_with_the_address() -> void:
	var h: GameHost = clinic()
	equal([device(h, "k_treat")["dns"], device(h, "k_rec")["dns"], device(h, "k_xray")["dns"]], ["198.51.100.53", "192.168.0.1", ""], "from the router each one hears")
	equal(ping(h, "k_treat", "kortcentral.example")["code"], "OK", "names work where the router knows of a name server")
	var asked: Dictionary = ping(h, "k_rec", "stadsnat.example")
	equal([asked["code"], asked["cause"], asked["fail_device"]], ["DNS_NO_ANSWER", "NOT_A_NAME_SERVER", "k_air"], "it leads to the box that hands out, not to the PC")
	texts_filled(asked, "a router that knows no name server")
	does(h, SetDhcpCommand.new("k_air", false))
	equal(device(h, "k_rec")["dns"], "198.51.100.53", "and it changes with the address")
	equal(ping(h, "k_rec", "stadsnat.example")["code"], "OK", "names work")


func test_the_garage_still_types_its_name_servers_in() -> void:
	var h: GameHost = host()
	online(h, "foretag", "auto")
	h._sim.dev("laptop").present = true
	dhcp(h)
	equal([address(h, "laptop"), device(h, "laptop")["dns"]], ["192.168.1.100", ""], "Micke's laptop has no name server")


func test_a_pc_asks_or_is_told() -> void:
	var h: GameHost = clinic()
	pc(h, "k_rec", "192.168.1.30", "255.255.255.0", "192.168.1.1")
	var typed: Dictionary = device(h, "k_rec")
	equal([typed.get("auto", false), address(h, "k_rec"), typed["dns"]], [false, "192.168.1.30", ""], "typed in")
	equal(ping(h, "k_rec", WEB)["code"], "OK", "past Viktor's box")
	check(not device(h, "k_air")["dhcp"]["leases"].any(func(lease: Dictionary) -> bool: return lease["device"] == "k_rec"), "the address it had is free")
	reloaded(h)
	does(h, SetPcAutoCommand.new("k_rec"))
	equal([device(h, "k_rec")["auto"], address(h, "k_rec")], [true, "192.168.0.100"], "asking again")
	equal([h._sim.may_choose("k_treat"), h._sim.may_choose("k_xray"), h._sim.may_choose("k_guest"), h._sim.may_choose("pc1"), h._sim.may_choose("laptop")], [true, false, false, false, false], "who may choose")


func test_what_nobody_saved_is_forgotten() -> void:
	var h: GameHost = clinic()
	does(h, SetDhcpCommand.new("k_air", false))
	equal([device(h, "k_air")["unsaved"], address(h, "k_rec")], [true, "192.168.1.100"], "mended, and not saved")
	h._sim.restart_site("clinic", 360)
	equal([device(h, "k_air")["dhcp"]["on"], device(h, "k_air")["unsaved"], address(h, "k_rec")], [true, false, "192.168.0.100"], "back to the factory, since nothing was ever saved")
	equal(device(h, "k_air")["started"], {"day": 0, "minutes": 360}, "and the page tells when")
	does(h, SetDhcpCommand.new("k_air", false))
	does(h, SaveSettingsCommand.new("k_air"))
	equal(device(h, "k_air")["unsaved"], false, "saved")
	does(h, SetRouterLanCommand.new("k_air", "192.168.7.1", "255.255.255.0"))
	equal(device(h, "k_air")["unsaved"], true, "changed after that")
	h = reloaded(h)
	h._sim.restart_site("clinic", 361)
	equal([device(h, "k_air")["lan"]["ip"], device(h, "k_air")["dhcp"]["on"], address(h, "k_rec")], ["192.168.0.1", false, "192.168.1.100"], "back to what was saved last, and no further")
	equal(device(h, "k_router")["wan"]["ip"], "203.0.113.71", "the clinic's own router remembers by itself")


func test_the_power_cut_is_the_garages_alone() -> void:
	var h: GameHost = at("closed")
	h._sim.put_in_place("clinic")
	equal(types(end_day(h)), ["night_call"], "the power goes")
	check(not h._sim.has_power("pc1"), "the garage is dark")
	check(h._sim.has_power("k_rec") and bool(device(h, "k_rec")["powered"]), "this rule is only for the garage")
	check(not h._sim.plugged_things().any(func(thing: String) -> bool: return thing.begins_with("k_")), "nothing of the clinic's hangs on the generator")
	equal(h._sim.connect_port("k_treat", Ip.parse(WEB), 80)["code"], "OK", "its line is its own")


func test_what_listens() -> void:
	var h: GameHost = clinic()
	equal(connects(h, "k_treat", CARD_COMPANY, 443)["code"], "OK", "the card company")
	equal(connects(h, "k_treat", "192.168.1.20", 8400)["code"], "PORT_CLOSED", "the journal is not on the X-ray computer")
	does(h, SetDhcpCommand.new("k_air", false))
	equal(connects(h, "k_treat", address(h, "k_rec"), 8400)["code"], "OK", "the journal")
	equal(h._sim.connect_port("k_card", Ip.parse(CARD_COMPANY), 443)["code"], "OK", "the card machine gets out")


# ---------------------------------------------------------------------------
# Several lines

func test_each_line_has_its_own_address() -> void:
	var h: GameHost = clinic(true)
	var web: Dictionary = h._sim.connect_port("k_treat", Ip.parse(WEB), 80)
	equal([web["code"], devices_in(web["back"]).has("k_fibre"), devices_in(web["back"]).has("fibre")], ["OK", true, false], "the answer comes down the clinic's line")
	h._sim.place = "garage"
	equal(connects(h, "pc1", WEB, 80)["code"], "OK", "and the garage's down its own")
	h._sim.place = "clinic"
	does(h, SetInternetCommand.new("k_router", "fixed", FIRST, "255.255.255.0", "203.0.113.1"))
	var stolen: Dictionary = h._sim.connect_port("k_treat", Ip.parse(WEB), 80)
	check(str(stolen["code"]) != "OK", "somebody else's address gives nothing")
	h._sim.place = "garage"
	equal(connects(h, "pc1", WEB, 80)["code"], "OK", "and takes nothing from the garage")
	for customer: String in ORDER:
		equal(h._sim.stopped_at_door(customer), {}, customer + " still gets in")


func test_from_one_place_to_another() -> void:
	var h: GameHost = clinic(true)
	h._sim.place = "garage"
	allow(h, 8443, str(device(h, "server")["ports"]["eth0"]["ip"]), {"to_port": 443, "from": "203.0.113.71"})
	var page: Dictionary = h._sim.connect_port("k_treat", Ip.parse(FIRST), 8443)
	equal(page["code"], "OK", "from the clinic to the garage's server and back")
	equal(devices_in(page["forward"]).slice(3, 9), PackedStringArray(["k_router", "k_fibre", "isp", "fibre", "router5", "switch"]), "through both lines")
	texts_filled(page, "between two lines")
	h._sim.place = "clinic"
	does(h, AddRuleCommand.new("k_router", rule(8400, address(h, "k_treat"))))
	h._sim.place = "garage"
	equal(connects(h, "pc1", "203.0.113.71", 8401)["code"], "BLOCKED_BY_FIREWALL", "the clinic's router decides what comes in there")
	equal(connects(h, "pc1", "203.0.113.71", 8400)["code"], "PORT_CLOSED", "and this got to the treatment room")
	equal(ping(h, "pc1", "203.0.113.71")["code"], "OK", "a ping too")


func test_a_line_to_the_premises() -> void:
	var h: GameHost = clinic(true)
	h._sim.put_in_place("office")
	OutWork.rent(h._sim)
	h._sim.firm.order_line("office", "foretag")
	equal(firm(h)["lines"]["office"], {"plan": "foretag", "state": "ordered", "day": int(firm(h)["day"]) + 1, "ip": "203.0.113.72"}, "ordered")
	check(str(firm(h)["next"]["text"]).contains("the line to Storgatan 18 is opened"), "it is in the calendar")
	var money: int = int(firm(h)["money"])
	check(types(end_day(h)).has("line_active"), "opened the day after")
	equal([firm(h)["lines"]["office"]["state"], int(firm(h)["money"]) - money], ["active", -200], "for a fee")
	while int(firm(h)["date"]["day"]) != 25:
		end_day(h)
	var lines: Array = (firm(h)["book"] as Array).map(func(line: Dictionary) -> String: return str(line["text"]))
	check(lines.any(func(text: String) -> bool: return text.contains("Företag at Storgatan 18 for")), "and paid every month")
	check(not lines.any(func(text: String) -> bool: return text.contains("the clinic")), "the clinic pays for its own")
	reloaded(h)
