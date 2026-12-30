extends "res://tests/case_clinic.gd"
## When no answer comes back because a router on the way passes a private address on with its translation
## off, that router is named, and nothing else is blamed. What it says to do has to help.

const WEB := "198.51.100.80"
const M := "255.255.255.0"


func _all(result: Dictionary) -> String:
	return "%s %s %s" % [result["plain"], result["text"], result["check"]]


## The new router with a network for the waiting room on LAN 2, and the wireless box behind it as a router.
func _behind_r8(ip: String = "192.168.2.1") -> GameHost:
	var h: GameHost = asked("month", ["r8"])
	does(h, SwapDeviceCommand.new(int(GuideSites._orders(h.get_state(), "clinic", "arrived")[0]["id"])))
	var id: int = waiting_room(h, "lan2", 0, ip)
	no_reach(h, id)
	for end: String in ["k_air/lan1", "k_panel/c4"]:
		unplug(h, end)
	does(h, ConnectCableCommand.new("k_router/lan2", "k_panel/c4"))
	does(h, SetDhcpCommand.new("k_air", true, "192.168.0.100", "192.168.0.150"))
	does(h, SetInternetCommand.new("k_air", "auto"))
	return h


func _guest_out(h: GameHost) -> Dictionary:
	return (firm(h)["clinic"]["needs"] as Array).filter(func(need: Dictionary) -> bool: return str(need["id"]) == "guest_out")[0]


func test_the_wireless_box_behind_the_new_router() -> void:
	var h: GameHost = _behind_r8()
	equal([judged(h)["apart"], Guide.step(h.get_state())], [true, "show_apart"], "with NAT on it is right")
	does(h, SetNatCommand.new("k_air", false))
	var result: Dictionary = SiteCheck.trace(h._sim, "clinic", "guest_out")
	equal([result["code"], result["fail_device"], result.get("nat_off", "")], ["NO_RETURN_ROUTE", "k_air", "k_air"], "the box is where it went wrong")
	for part: String in ["Tallnet W4", "NAT", "Internet page"]:
		check(str(result["plain"]).contains(part) and str(result["check"]).contains(part), "%s is named: %s" % [part, _all(result)])
	for part: String in ["compare", "mask", "R8", "{"]:
		check(not _all(result).contains(part), "nothing about %s: %s" % [part, _all(result)])
	check(str(result["text"]).contains("192.168.0.100"), "and with which address: " + str(result["text"]))
	texts_filled(result, "NAT off on the box")
	equal(_guest_out(h).get("nat_off", ""), "k_air", "the state says so")
	var state: Dictionary = h.get_state()
	equal(Guide.step(state), "keep_apart_no_nat", "the step")
	for key: String in ["say", "ask", "where"]:
		var said: String = SiteLines.step(state, Firm._read_json("res://data/isp.json"), "keep_apart_no_nat", key)
		check(said.contains("the wireless box") and not said.contains("{"), "%s names it: %s" % [key, said])
	# What he said stays up a moment after its cable was pulled out, and still names it.
	var out_of_it: GameHost = reloaded(h)
	unplug(out_of_it, "k_air/wan")
	state = out_of_it.get_state()
	check(Guide.step(state) != "keep_apart_no_nat", "without its cable that is not the step")
	var late: String = SiteLines.step(state, Firm._read_json("res://data/isp.json"), "keep_apart_no_nat", "where")
	check(late.contains("the wireless box") and not late.contains("{"), "the words that are still up: " + late)
	# By number and by name, from the laptop itself.
	equal(h._sim.ping("k_guest", Ip.parse(WEB))["fail_device"], "k_air", "a ping says the same")
	check(str(h._sim.lookup("k_guest", "stadsnat.example")["text"]) != "", "and a name has words")
	does(h, SetNatCommand.new("k_air", true))
	equal([judged(h)["apart"], Guide.step(h.get_state()), _guest_out(h).has("nat_off")], [true, "show_apart", false], "what it says to do helps")
	OutWork.forced = -1


## Only what gets through counts. With the box as an antenna its translation is not used, and nobody mentions it.
func test_it_is_judged_by_what_gets_through() -> void:
	var h: GameHost = _behind_r8()
	unplug(h, "k_air/wan")
	does(h, SetDhcpCommand.new("k_air", false))
	does(h, ConnectCableCommand.new("k_panel/r4", "k_air/lan1"))
	does(h, SetNatCommand.new("k_air", false))
	equal([judged(h)["apart"], Guide.step(h.get_state())], [true, "show_apart"], "right with NAT off")
	OutWork.forced = -1


func test_both_are_off() -> void:
	var h: GameHost = _behind_r8()
	does(h, SetNatCommand.new("k_air", false))
	does(h, SetNatCommand.new("k_router", false))
	var result: Dictionary = SiteCheck.trace(h._sim, "clinic", "guest_out")
	equal([result["code"], _guest_out(h).get("nat_off", "")], ["NO_NAT", "k_router"], "the one by the fibre first")
	check(SiteLines.step(h.get_state(), Firm._read_json("res://data/isp.json"), Guide.step(h.get_state()), "ask").contains("the R8"), "Jocke names it")
	does(h, SetNatCommand.new("k_router", true))
	equal(_guest_out(h).get("nat_off", ""), "k_air", "then the other")
	does(h, SetNatCommand.new("k_air", true))
	equal(Guide.step(h.get_state()), "show_apart", "and then it works")
	OutWork.forced = -1


## No internet for another reason: the step is as it was.
func test_another_reason_keeps_its_words() -> void:
	var h: GameHost = _behind_r8()
	unplug(h, "k_air/wan")
	equal([Guide.step(h.get_state()), _guest_out(h).has("nat_off")], ["keep_apart_no_internet", false], "no cable")
	does(h, SetNatCommand.new("k_air", false))
	equal([Guide.step(h.get_state()), _guest_out(h).has("nat_off")], ["keep_apart_no_internet", false], "no cable, and NAT off")
	OutWork.forced = -1


## The old router from the attic between the two: three in a row, and the one in the middle is off.
func test_the_one_in_the_middle() -> void:
	var h: GameHost = clinic()
	attic(h)
	for end: String in ["k_air/lan1", "k_air/wan"]:
		unplug(h, end)
	var devices: Dictionary = h.get_state()["devices"]
	var free: Array = (devices["k_switch"]["ports"] as Dictionary).keys().filter(func(port: String) -> bool: return not bool(devices["k_switch"]["ports"][port]["link"]))
	does(h, ConnectCableCommand.new("k_switch/" + str(free[0]), "k_r5/wan"))
	does(h, ConnectCableCommand.new("k_panel/r4", "k_air/wan"))
	unplug(h, "k_panel/c4")
	does(h, ConnectCableCommand.new("k_panel/c4", "k_r5/lan2"))
	does(h, SetInternetCommand.new("k_r5", "auto"))
	does(h, SetDhcpCommand.new("k_air", true, "192.168.0.100", "192.168.0.150"))
	does(h, SetInternetCommand.new("k_air", "auto"))
	equal(h._sim.connect_port("k_guest", Ip.parse(WEB), 443)["code"], "OK", "all three translate")
	does(h, SetNatCommand.new("k_r5", false))
	var middle: Dictionary = h._sim.connect_port("k_guest", Ip.parse(WEB), 443)
	equal([middle["code"], middle.get("nat_off", "")], ["NO_RETURN_ROUTE", "k_r5"], "the middle one is named: " + _all(middle))
	check(str(middle["text"]).contains(str(device(h, "k_air")["wan"]["ip"])), "with the address that was on it there: " + str(middle["text"]))
	does(h, SetNatCommand.new("k_air", false))
	equal(h._sim.connect_port("k_guest", Ip.parse(WEB), 443).get("nat_off", ""), "k_air", "with two off, the first")
	does(h, SetNatCommand.new("k_air", true))
	does(h, SetNatCommand.new("k_r5", true))
	equal(h._sim.connect_port("k_guest", Ip.parse(WEB), 443)["code"], "OK", "and back")


# --- in the garage ---

## PC-1 behind the new router, and PC-2 on the other side of the old one.
func _two_in_the_garage() -> GameHost:
	var h: GameHost = host()
	fibre(h)
	buy(h, "r5")
	for pair: Array in [["pc1/eth0", "router5/lan1"], ["router5/wan", "router/eth0"], ["pc2/eth0", "router/eth1"]]:
		check(bool(cable(h, pair[0], pair[1])["ok"]), "%s to %s" % pair)
	does(h, SetRouterLanCommand.new("router5", "192.168.1.1", M))
	does(h, SetRouterPortCommand.new("eth0", "10.0.0.1", M))
	does(h, SetRouterPortCommand.new("eth1", "10.0.1.1", M))
	does(h, SetInternetCommand.new("router5", "fixed", "10.0.0.2", M, "10.0.0.1"))
	pc(h, "pc1", "192.168.1.10", M, "192.168.1.1")
	pc(h, "pc2", "10.0.1.20", M, "10.0.1.1")
	return h


func test_the_new_router_in_front_of_the_old_one() -> void:
	var h: GameHost = _two_in_the_garage()
	equal(ping(h, "pc1", "10.0.1.20")["code"], "OK", "with NAT on")
	does(h, SetNatCommand.new("router5", false))
	var result: Dictionary = ping(h, "pc1", "10.0.1.20")
	equal([result["code"], result["fail_device"]], ["NO_RETURN_ROUTE", "router5"], "the new router is named")
	check(str(result["plain"]).contains("Tallnet R5") and str(result["check"]).contains("NAT") and str(result["text"]).contains("192.168.1.10"), _all(result))
	texts_filled(result, "in the garage")
	does(h, SetNatCommand.new("router5", true))
	equal(ping(h, "pc1", "10.0.1.20")["code"], "OK", "and it helps")


## A machine at the far end that cannot answer anybody is to blame itself, whatever the router does.
func test_the_far_end_is_blamed_for_its_own_fault() -> void:
	var h: GameHost = _two_in_the_garage()
	for nat: bool in [true, false]:
		does(h, SetNatCommand.new("router5", nat))
		pc(h, "pc2", "10.0.1.20", M, "")
		var result: Dictionary = ping(h, "pc1", "10.0.1.20")
		equal([result["code"], result.has("nat_off")], ["NO_RETURN_ROUTE", false], "no gateway, NAT %s" % nat)
		check(not _all(result).contains("NAT") and _all(result).contains("gateway"), _all(result))
		pc(h, "pc2", "10.0.1.20", M, "10.0.1.99")
		result = ping(h, "pc1", "10.0.1.20")
		equal([result["code"], result.has("nat_off")], ["NO_RETURN_ROUTE", false], "a gateway that nobody has, NAT %s" % nat)
		check(_all(result).contains("10.0.1.99"), _all(result))


## Straight to the fibre with NAT off is told as it always was.
func test_out_on_the_internet_from_the_garage() -> void:
	var h: GameHost = host()
	online(h)
	does(h, SetNatCommand.new("router5", false))
	var result: Dictionary = ping(h, "pc1", "203.0.113.1")
	equal([result["code"], result["fail_device"]], ["NO_NAT", "isp"], "as before")


## A trace that begins somewhere else than in the garage says so.
func test_the_trace_says_which_place() -> void:
	var sheet: GDScript = load("res://ui/sheets/trace_sheet.gd") as GDScript
	var said: Array = ["k_guest", "k_router", "pc1", "router5", "isp", "net:web", "o_pc"].map(func(id: String) -> String: return str(sheet.call("_side", {"device": id})))
	equal(said, ["At the clinic", "At the clinic", "In the garage", "In the garage", "Out on the internet", "Out on the internet", "At our office"], "each where it is")
