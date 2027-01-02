extends "res://tests/case_site.gd"
## Ways a router is told of by hand: which one it takes, when a spare one takes over, what is refused, and what is said when the answer
## finds no way home. And before all of that: a game without any is what it was.

const M := "255.255.255.0"
const GARAGE_NET := "192.168.1.0"
const OFFICE_NET := "192.168.2.0"
const G_AIR := "192.168.9.1"
const O_AIR := "192.168.9.2"
const LINE := "203.0.113.1"

static var _joined: String = ""


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		Routes.forced = -1
		Roofs.forced = -1


## The garage and the office, each with an R8 and a line, and the two dishes between them with a network of their own. No route yet.
func _two() -> GameHost:
	Routes.forced = 1  # here and not in _init: the case before this one is let go after this one is made
	var h: GameHost = host()
	online(h)
	h._sim._become(h._sim.dev("router5"), "r8")
	h._sim.put_in_place("office")
	h._sim.firm.lines["office"] = {"state": "active", "plan": "foretag", "day": 0, "ip": "203.0.113.72"}
	for id: String in ["o_router", "o_pc", "g_dish", "o_dish"]:
		h._sim.dev(id).present = true
	h._sim._become(h._sim.dev("o_router"), "r8")
	h._sim.air_up = true
	_air(h, "router5", "g_dish", G_AIR)
	_in(h, "office")
	for ends: Array in [["o_fibre/lan", "o_router/wan"], ["o_pc/eth0", "o_router/lan1"]]:
		does(h, ConnectCableCommand.new(ends[0], ends[1]))
	does(h, SetRouterLanCommand.new("o_router", "192.168.2.1", M))
	does(h, SetInternetCommand.new("o_router", "fixed", "203.0.113.72", M, LINE))
	does(h, SetDhcpCommand.new("o_router", true, "192.168.2.100", "192.168.2.150"))
	_air(h, "o_router", "o_dish", O_AIR)
	return h


func _in(h: GameHost, place: String) -> void:
	h._sim.place = place


func _air(h: GameHost, router_id: String, dish: String, ip: String) -> void:
	does(h, ConnectCableCommand.new(router_id + "/lan4", dish + "/lan"))
	does(h, SetRouterNetCommand.new(router_id, 0, net_of(ip, "lan4", 0, "Air")))


## The internet side as it is in a router that nobody has set up yet.
func _no_line(h: GameHost, router_id: String) -> void:
	var box: NetworkSim.SimDevice = h._sim.dev(router_id)
	box.wan_mode = "none"
	box.wan_gateway = -1
	(box.ports[NetworkSim.WAN] as NetworkSim.SimPort).ip = -1
	h._sim._settle()


## A route told where the router stands. Returns its id.
func _route(h: GameHost, device_id: String, to: String, via: String, distance: int = 1, mask: String = M, id: int = 0) -> int:
	_in(h, "office" if device_id.begins_with("o_") else "garage")
	return int(does(h, SetRouteCommand.new(device_id, id, to, mask, via, distance)).get("route_id", 0))


func _no(h: GameHost, command: NetCommand, code: String, says: String, field: String = "") -> void:
	var before: String = JSON.stringify(h.to_save())
	var reply: Dictionary = h.submit(command)
	refused(reply, code, says, field)
	check(str(reply.get("text", "")).contains(says), "%s: says %s in: %s" % [code, says, reply.get("text", "")])
	check(not str(reply.get("text", "")).contains("{"), "%s is filled in" % code)
	equal(JSON.stringify(h.to_save()), before, code + ": nothing is changed")


func _from_office(h: GameHost, to: String = "192.168.1.10") -> Dictionary:
	_in(h, "office")
	return ping(h, "o_pc", to)


func _from_garage(h: GameHost, to: String) -> Dictionary:
	_in(h, "garage")
	return ping(h, "pc1", to)


## It stops with this code, and what is said is whole and holds each of `says`.
func _stops(result: Dictionary, code: String, says: Array, label: String) -> void:
	equal(result["code"], code, label)
	texts_filled(result, label)
	var all: String = "%s %s %s %s" % [result["title"], result["plain"], result["text"], result["check"]]
	for part: String in says:
		check(all.contains(part), "%s: says %s in: %s" % [label, part, all])
	check(not all.contains("{") and not all.contains("  "), "%s: no gap in: %s" % [label, all])


func _has_key(value: Variant, key: String) -> bool:
	if value is Dictionary:
		return (value as Dictionary).has(key) or (value as Dictionary).values().any(func(part: Variant) -> bool: return _has_key(part, key))
	return value is Array and (value as Array).any(func(part: Variant) -> bool: return _has_key(part, key))


# ---------------------------------------------------------------------------
# Nothing is different without them

func test_old_saves_and_states_are_what_they_were() -> void:
	Roofs.forced = 0  # the day on the roof needs routes, and stands in the calendar by itself. Here it is only about the routes
	for file: String in DirAccess.get_files_at("res://tests/saves"):
		if not file.ends_with(".json"):
			continue
		var written: Array[String] = []
		for open: int in [0, 1]:
			Routes.forced = open
			var h: GameHost = host()
			var saved: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tests/saves/" + file)) as Dictionary
			if not h.load_save(SaveFile.migrate(saved)):
				continue
			for whole: Dictionary in [h.to_save(), h.get_state()]:
				check(not _has_key(whole, "routes"), file + ": no word of routes")
				check(not _has_key(whole, "g_dish") and not _has_key(whole, "o_dish"), file + ": no dishes")
				written.append(JSON.stringify(whole))
			equal(h.to_save()["version"], NetworkSim.SAVE_VERSION, "the version is what it was")
		Routes.forced = 1
		if written.size() == 4:
			equal(written[2], written[0], file + ": the same save with the switch on")
			equal(written[3], written[1], file + ": the same state with the switch on")
	Roofs.forced = -1


func test_shut_it_is_as_if_there_were_none() -> void:
	var h: GameHost = _two()
	Routes.forced = 0
	_no(h, SetRouteCommand.new("o_router", 0, GARAGE_NET, M, G_AIR), "NO_ROUTES", "can't be told of other networks")
	_no(h, RemoveRouteCommand.new("o_router", 1), "NO_ROUTES", "can't be told of other networks")
	equal(Sites.takes(h._sim, "office", "r8"), {}, "nobody sells an R8 to the office")
	var before: Dictionary = _from_office(h)
	equal(before["code"], "HOST_UNREACHABLE", "it goes out on the internet")
	check(str(before["plain"]).contains("got out onto the internet"), "with the words of today: " + str(before["plain"]))
	check(not before.has("no_route"), "and nothing new in it")
	Routes.forced = 1


# ---------------------------------------------------------------------------
# The day on the roof

func test_there_and_back() -> void:
	for first: String in ["o_router", "router5"]:
		var h: GameHost = _two()
		var none: Dictionary = _from_office(h)
		_stops(none, "HOST_UNREACHABLE", ["Tallnet R5 has no route to 192.168.1.10", "needs a route"], "no route at all")
		equal(none["no_route"], "o_router", "ours does not know it")
		if first == "o_router":
			_route(h, "o_router", GARAGE_NET, G_AIR)
			var lost: Dictionary = _from_office(h)
			_stops(lost, "NO_RETURN_ROUTE", ["Tallnet R5 at the garage has no route back to 192.168.2.0 to 192.168.2.255", "out on the internet", O_AIR, "another router than Tallnet R5 at our office"], "no way back")
			equal([lost["no_route"], lost["fail_device"]], ["router5", "router5"], "the one in the garage does not know it")
			check(hop_keys(lost["forward"]).has("forward_route") and hop_keys(lost["forward"]).has("air_out") and hop_keys(lost["forward"]).has("air_in"), "it went by the route: " + str(hop_keys(lost["forward"])))
			_route(h, "router5", OFFICE_NET, O_AIR)
		else:
			_route(h, "router5", OFFICE_NET, O_AIR)
			equal(_from_office(h)["no_route"], "o_router", "one way is still not told of")
			var lost: Dictionary = _from_garage(h, "192.168.2.100")
			_stops(lost, "NO_RETURN_ROUTE", ["Tallnet R5 at our office has no route back to 192.168.1.0 to 192.168.1.255", G_AIR], "from the garage there is no way back")
			equal(lost["no_route"], "o_router", "the one in the office does not know it")
			_route(h, "o_router", GARAGE_NET, G_AIR)
		var there: Dictionary = _from_office(h)
		equal(there["code"], "OK", first + " first: it answers")
		equal([there["internet"], hop_keys((there["forward"] as Array) + (there["back"] as Array)).has("fibre_out")], [false, false], "and nothing of it goes by the internet")
		equal(_from_garage(h, "192.168.2.100")["code"], "OK", "from the garage as well")
		equal(_from_office(h, "192.168.1.1")["code"], "OK", "and the router there")
		_in(h, "office")
		var tried: Dictionary = connects(h, "o_pc", "192.168.1.10", 445)
		equal(tried["code"], "PORT_CLOSED", "a connection gets there too: " + str(tried["plain"]))


func test_a_connection_is_told_the_same() -> void:
	var h: GameHost = _two()
	_route(h, "o_router", GARAGE_NET, G_AIR)
	h._sim.dev("pc1").listens = [{"proto": "tcp", "port": 445}]
	_in(h, "office")
	var lost: Dictionary = connects(h, "o_pc", "192.168.1.10", 445)
	_stops(lost, "NO_RETURN_ROUTE", ["The connection reached PC-1", "no route back to 192.168.2.0"], "a connection without a way back")
	_route(h, "router5", OFFICE_NET, O_AIR)
	_in(h, "office")
	equal(connects(h, "o_pc", "192.168.1.10", 445)["code"], "OK", "and with one")


func test_a_router_without_a_line_drops_the_answer() -> void:
	var h: GameHost = _two()
	_route(h, "o_router", GARAGE_NET, G_AIR)
	_no_line(h, "router5")
	_stops(_from_office(h), "NO_RETURN_ROUTE", ["no route back to 192.168.2.0", "so it dropped the answer"], "no way at all")


## There is a route home, and its port has no light. It came there another way, by a second network between the two.
func test_the_way_home_has_no_light() -> void:
	var h: GameHost = _two()
	_route(h, "o_router", GARAGE_NET, G_AIR)
	h._sim._join("o_router/lan3", "router5/lan3")
	for router_id: String in ["router5", "o_router"]:
		_in(h, "garage" if router_id == "router5" else "office")
		does(h, SetRouterNetCommand.new(router_id, 0, net_of("192.168.8.1" if router_id == "router5" else "192.168.8.2", "lan3", 0, "Cable")))
	_route(h, "router5", OFFICE_NET, "192.168.8.2")
	equal(_from_office(h)["code"], "OK", "there by the air and home by the cable")
	_in(h, "office")
	unplug(h, "o_router/lan3")
	_stops(_from_office(h), "NO_RETURN_ROUTE", ["Tallnet R5 at the garage has a route back to 192.168.2.0 to 192.168.2.255 through 192.168.8.2", "no light on LAN 3, so it sent the answer out"], "no light on the way home")


func test_the_dishes() -> void:
	var h: GameHost = _two()
	_route(h, "o_router", GARAGE_NET, G_AIR)
	_route(h, "router5", OFFICE_NET, O_AIR)
	equal([device(h, "o_dish")["ports"]["air"]["lit"], device(h, "g_dish")["ports"]["air"]["lit"]], [true, true], "each hears the other")
	h._sim.air_up = false
	equal([device(h, "o_dish")["ports"]["air"]["lit"], device(h, "o_dish")["ports"]["lan"]["lit"]], [false, true], "turned away, only the cable has light")
	_stops(_from_office(h), "GATEWAY_UNREACHABLE", ["next router, 192.168.9.1", "192.168.1.0 to 192.168.1.255"], "nobody at the other end")
	h._sim.air_up = true
	equal(_from_office(h)["code"], "OK", "turned back")
	check(not bool(h.submit(ConnectCableCommand.new("o_router/lan2", "o_dish/air"))["ok"]), "nothing goes in on the air side")
	# Tags go through the air like everything else.
	_in(h, "garage")
	var tagged: Dictionary = net_of("192.168.8.1", "lan4", 8, "Tagged")
	does(h, SetRouterNetCommand.new("router5", 0, tagged))
	_in(h, "office")
	tagged["ip"] = "192.168.8.2"
	does(h, SetRouterNetCommand.new("o_router", 0, tagged))
	_route(h, "o_router", GARAGE_NET, "192.168.8.1", 1, M, 1)
	_route(h, "router5", OFFICE_NET, "192.168.8.2", 1, M, 1)
	equal(_from_office(h)["code"], "OK", "over a network with a tag")


# ---------------------------------------------------------------------------
# Which way

func test_the_longest_mask_goes_before_what_it_counts_as() -> void:
	var h: GameHost = _two()
	var wide: int = _route(h, "o_router", "192.168.0.0", "192.168.9.9", 1, "255.255.0.0")
	var narrow: int = _route(h, "o_router", GARAGE_NET, G_AIR, 200)
	var device_there: NetworkSim.SimDevice = h._sim.dev("o_router")
	equal(Walk._nat_route(h._sim, device_there, Ip.parse("192.168.1.10")).get("route"), narrow, "the narrow one, though it counts as 200")
	equal(Walk._nat_route(h._sim, device_there, Ip.parse("192.168.7.10")).get("route"), wide, "the wide one for the rest")
	equal(Walk._nat_route(h._sim, device_there, Ip.parse("192.168.2.10")).has("route"), false, "its own network needs none")
	equal(str(Walk._nat_route(h._sim, device_there, Ip.parse("198.51.100.80"))["side"]), "default", "and the internet is where it was")
	var half: int = _route(h, "o_router", "192.168.2.128", G_AIR, 1, "255.255.255.128")
	equal(Walk._nat_route(h._sim, device_there, Ip.parse("192.168.2.130")).get("route"), half, "half of its own network can lie elsewhere, as on a real one")


func test_the_lowest_number_of_two() -> void:
	var h: GameHost = _two()
	var spare: int = _route(h, "o_router", GARAGE_NET, "192.168.9.7", 20)
	var better: int = _route(h, "o_router", GARAGE_NET, G_AIR, 5)
	var there: NetworkSim.SimDevice = h._sim.dev("o_router")
	equal(Walk._nat_route(h._sim, there, Ip.parse("192.168.1.10")).get("route"), better, "5 before 20")
	equal(_now(h, "o_router"), {spare: "waits", better: "used"}, "and the page says so")
	_route(h, "o_router", GARAGE_NET, G_AIR, 30, M, better)
	equal(Walk._nat_route(h._sim, there, Ip.parse("192.168.1.10")).get("route"), spare, "20 before 30")


func _now(h: GameHost, device_id: String) -> Dictionary:
	var out: Dictionary = {}
	for route: Dictionary in device(h, device_id)["routes"]:
		out[int(route["id"])] = route["now"]
	return out


## The office's line dies, and everything goes through the garage instead.
func test_a_spare_way_takes_over_and_gives_back() -> void:
	var h: GameHost = _two()
	_in(h, "office")
	does(h, SetInternetCommand.new("o_router", "auto"))
	var spare: int = _route(h, "o_router", "0.0.0.0", G_AIR, 10, "0.0.0.0")
	_route(h, "router5", OFFICE_NET, O_AIR)
	equal(_now(h, "o_router"), {spare: "waits"}, "it waits while the line is there")
	equal(hop_of(_from_office(h, "198.51.100.80")["forward"], "o_router")["key"], "nat_out", "by its own line")
	h._sim.firm.lines["office"].merge({"state": "ordered", "day": 99}, true)
	h._sim._settle()
	equal(_now(h, "o_router"), {spare: "used"}, "the line is dead and its address is gone")
	var round_about: Dictionary = _from_office(h, "198.51.100.80")
	equal(round_about["code"], "OK", "it gets out through the garage: " + str(round_about["plain"]))
	equal([hop_of(round_about["forward"], "o_router")["key"], hop_of(round_about["forward"], "router5")["key"]], ["forward_route", "nat_out"], "and only the garage changes the sender")
	h._sim.firm.lines["office"]["state"] = "active"
	h._sim._settle()
	equal(_now(h, "o_router"), {spare: "waits"}, "it gives back")
	equal(hop_of(_from_office(h, "198.51.100.80")["forward"], "o_router")["key"], "nat_out", "by its own line again")


## With the address typed in, the port still has light, and nothing takes over.
func test_a_typed_address_does_not_see_that_the_line_is_dead() -> void:
	var h: GameHost = _two()
	var spare: int = _route(h, "o_router", "0.0.0.0", G_AIR, 10, "0.0.0.0")
	_route(h, "router5", OFFICE_NET, O_AIR)
	h._sim.firm.lines["office"].merge({"state": "ordered", "day": 99}, true)
	h._sim._settle()
	equal(_now(h, "o_router"), {spare: "waits"}, "it still waits")
	_stops(_from_office(h, "198.51.100.80"), "GATEWAY_UNREACHABLE", ["still has light", "route through 192.168.9.1", "from the ISP"], "it is told why")
	_in(h, "office")
	unplug(h, "o_router/wan")
	equal(_now(h, "o_router"), {spare: "used"}, "with the cable out there is no light, and it takes over")
	equal(_from_office(h, "198.51.100.80")["code"], "OK", "through the garage")


func test_a_port_without_light() -> void:
	var h: GameHost = _two()
	var id: int = _route(h, "o_router", GARAGE_NET, G_AIR)
	_in(h, "office")
	unplug(h, "o_router/lan4")
	equal(_now(h, "o_router"), {id: "down"}, "no light, no way")
	_stops(_from_office(h), "HOST_UNREACHABLE", ["no light on LAN 4", "192.168.9.1"], "it says which port")
	does(h, ConnectCableCommand.new("o_router/lan4", "o_dish/lan"))
	_route(h, "router5", OFFICE_NET, O_AIR)
	equal(_from_office(h)["code"], "OK", "with the cable back")
	_in(h, "garage")
	unplug(h, "router5/lan4")
	_in(h, "office")
	_stops(_from_office(h), "GATEWAY_UNREACHABLE", ["next router, 192.168.9.1"], "nobody at the far end of the air")


func test_two_that_point_at_each_other() -> void:
	var h: GameHost = _two()
	_route(h, "o_router", "192.168.50.0", G_AIR)
	_route(h, "router5", "192.168.50.0", O_AIR)
	_stops(_from_office(h, "192.168.50.4"), "HOST_UNREACHABLE", ["back and forth", "Read the routes in Tallnet R5 at our office and in Tallnet R5 at the garage"], "round and round")
	# The same with the answer: the way there is right, and the way back leads in a ring.
	_route(h, "o_router", GARAGE_NET, G_AIR)
	_route(h, "router5", OFFICE_NET, O_AIR)
	equal(_from_office(h)["code"], "OK", "what has nothing to do with it goes on")


func test_through_somebody_who_is_no_router() -> void:
	var h: GameHost = _two()
	_route(h, "o_router", "192.168.50.0", "192.168.2.100")
	_stops(_from_office(h, "192.168.50.4"), "GATEWAY_UNREACHABLE", ["192.168.2.100 is not a router", "that is the office PC, which passes nothing on"], "a computer passes nothing on")


func test_the_next_router_can_be_left_behind() -> void:
	var h: GameHost = _two()
	var id: int = _route(h, "o_router", GARAGE_NET, G_AIR)
	_in(h, "office")
	var air: Dictionary = device(h, "o_router")["nets"][1]
	does(h, SetRouterNetCommand.new("o_router", int(air["id"]), net_of("192.168.7.2", "lan4", 0, "Air")))
	equal(_now(h, "o_router"), {id: "lost"}, "it is on none of its networks any more")
	equal(_from_office(h)["no_route"], "o_router", "and leads nowhere")
	h._sim.air_up = false
	same(reloaded(h).to_save()["devices"]["o_router"]["routes"], h.to_save()["devices"]["o_router"]["routes"], "it is kept in a save all the same")


func test_nothing_leads_there() -> void:
	var h: GameHost = _two()
	_route(h, "o_router", "192.168.50.0", G_AIR)
	_no_line(h, "o_router")
	_stops(_from_office(h, "192.168.60.4"), "NO_ROUTE", ["none of its routes lead there"], "no line and no route")


# ---------------------------------------------------------------------------
# What is refused

func test_what_is_refused() -> void:
	var h: GameHost = _two()
	_in(h, "office")
	var r := "o_router"
	_no(h, SetRouteCommand.new("o_fibre", 0, GARAGE_NET, M, G_AIR), "UNKNOWN_DEVICE", "has no such settings")
	_no(h, SetRouteCommand.new(r, 4, GARAGE_NET, M, G_AIR), "UNKNOWN_ROUTE", "not in the router any more")
	_no(h, RemoveRouteCommand.new(r, 4), "UNKNOWN_ROUTE", "not in the router any more")
	_no(h, SetRouteCommand.new(r, 0, "", M, G_AIR), "BAD_ADDRESS", "Type the network", "to")
	_no(h, SetRouteCommand.new(r, 0, "the garage", M, G_AIR), "BAD_ADDRESS", "is not a network", "to")
	_no(h, SetRouteCommand.new(r, 0, "192.168.1.10", M, G_AIR), "BAD_ADDRESS", "With this mask that is 192.168.1.0", "to")
	_no(h, SetRouteCommand.new(r, 0, GARAGE_NET, "", G_AIR), "BAD_MASK", "Type a subnet mask", "mask")
	_no(h, SetRouteCommand.new(r, 0, GARAGE_NET, "255.0.255.0", G_AIR), "BAD_MASK", "is not a subnet mask", "mask")
	_no(h, SetRouteCommand.new(r, 0, "0.0.0.0", M, G_AIR), "BAD_MASK", "means everything else", "mask")
	_no(h, SetRouteCommand.new(r, 0, GARAGE_NET, "0.0.0.0", G_AIR), "BAD_MASK", "means everything else", "mask")
	_no(h, SetRouteCommand.new(r, 0, "203.0.113.0", M, G_AIR), "OVERLAPS", "on the internet side", "to")
	_no(h, SetRouteCommand.new(r, 0, GARAGE_NET, M, ""), "BAD_GATEWAY", "Type the address of the next router", "via")
	_no(h, SetRouteCommand.new(r, 0, GARAGE_NET, M, "there"), "BAD_GATEWAY", "is not an IP address", "via")
	_no(h, SetRouteCommand.new(r, 0, GARAGE_NET, M, O_AIR), "BAD_GATEWAY", "itself", "via")
	_no(h, SetRouteCommand.new(r, 0, GARAGE_NET, M, "203.0.113.72"), "BAD_GATEWAY", "itself", "via")
	_no(h, SetRouteCommand.new(r, 0, GARAGE_NET, M, "192.168.9.255"), "BAD_GATEWAY", "from 192.168.9.1 to 192.168.9.254", "via")
	_no(h, SetRouteCommand.new(r, 0, GARAGE_NET, M, "192.168.1.1"), "OFF_NETWORK", "192.168.9.0 to 192.168.9.255", "via")
	_no(h, SetRouteCommand.new(r, 0, GARAGE_NET, M, G_AIR, 0), "BAD_DISTANCE", "from 1 to 254", "distance")
	_no(h, SetRouteCommand.new(r, 0, GARAGE_NET, M, G_AIR, 255), "BAD_DISTANCE", "from 1 to 254", "distance")
	_no(h, SetRouteCommand.new(r, 0, "0.0.0.0", "0.0.0.0", G_AIR), "ROUTE_EXISTS", "such as 10", "distance")
	var id: int = _route(h, r, GARAGE_NET, G_AIR)
	_no(h, SetRouteCommand.new(r, 0, GARAGE_NET, M, "192.168.9.7"), "ROUTE_EXISTS", "through 192.168.9.1", "distance")
	equal(_route(h, r, GARAGE_NET, "192.168.9.7", 1, M, id), id, "over itself it can be written")
	for i: int in 15:
		_route(h, r, "10.%d.0.0" % i, G_AIR, 1, "255.255.0.0")
	_no(h, SetRouteCommand.new(r, 0, "10.99.0.0", "255.255.0.0", G_AIR), "TOO_MANY_ROUTES", "already has 16")
	does(h, RemoveRouteCommand.new(r, id))
	equal((device(h, r)["routes"] as Array).size(), 15, "one is gone")
	h._sim._become(h._sim.dev(r), "r5")
	equal([(device(h, r)["routes"] as Array).size(), Routes.room_for("r5"), Routes.room_for("r3"), Routes.room_for("w4")], [4, 4, 0, 0], "an R5 holds four, and the small ones none")


## Both places are 192.168.1.0. The words are those the player got when two routers had the same network.
func test_the_same_numbers_in_both_places() -> void:
	var h: GameHost = _two()
	_in(h, "office")
	does(h, SetDhcpCommand.new("o_router", false))
	does(h, SetRouterLanCommand.new("o_router", "192.168.1.1", M))
	var no := SetRouteCommand.new("o_router", 0, GARAGE_NET, M, G_AIR)
	_no(h, no, "OVERLAPS", "cannot tell them apart. Give one of them another network first.", "to")
	check(str(OutWork.read_file("res://data/command_errors.json")["OVERLAPS_BOTH_SIDES"]).ends_with("Give one of them another network first."), "the words from before")
	does(h, SetRouterLanCommand.new("o_router", "192.168.2.1", M))
	equal(bool(h.submit(no)["ok"]), true, "with new numbers it can")


## A sender who lies: from elsewhere, for somebody else, and with things that are no numbers.
func test_a_sender_who_lies() -> void:
	var h: GameHost = _two()
	_in(h, "garage")
	_no(h, SetRouteCommand.new("o_router", 0, GARAGE_NET, M, G_AIR), "NOT_THERE", "You are not where")
	_no(h, RemoveRouteCommand.new("o_router", 1), "NOT_THERE", "You are not where")
	refused(h.submit(SetRouteCommand.new("router5", 0, OFFICE_NET, M, O_AIR), 2), "NOT_YOURS", "another player")
	for data: Dictionary in [
			{"type": "set_route"}, {"type": "remove_route"}, {"type": "set_route", "device_id": ["router5"], "to": {}, "mask": [], "via": null, "distance": "x", "id": {}},
			{"type": "set_route", "device_id": "router5", "to": OFFICE_NET, "mask": M, "via": O_AIR, "distance": 1.5},
			{"type": "set_route", "device_id": "router5", "to": OFFICE_NET, "mask": M, "via": O_AIR, "distance": 1e20},
			{"type": "set_route", "device_id": "router5", "id": -3, "to": OFFICE_NET, "mask": M, "via": O_AIR},
			{"type": "set_route", "device_id": "pc1", "to": OFFICE_NET, "mask": M, "via": O_AIR},
			{"type": "remove_route", "device_id": "router5", "id": "all"}]:
		var before: String = JSON.stringify(h.to_save())
		var command: NetCommand = NetCommand.from_dict(data)
		check(command == null or not bool(h.submit(command)["ok"]), "refused: " + str(data))
		equal(JSON.stringify(h.to_save()), before, "and nothing is changed")


# ---------------------------------------------------------------------------
# Kept

func test_a_save_keeps_them() -> void:
	var h: GameHost = _two()
	var a: int = _route(h, "o_router", GARAGE_NET, G_AIR, 7)
	_route(h, "o_router", "0.0.0.0", G_AIR, 10, "0.0.0.0")
	_route(h, "router5", OFFICE_NET, O_AIR)
	equal(h.to_save()["devices"]["o_router"]["routes"][0], {"id": a, "to": GARAGE_NET, "mask": M, "via": G_AIR, "distance": 7}, "as plain values")
	h._sim.air_up = false  # whoever turns the dishes says so again after a save has been read
	var again: GameHost = reloaded(h)
	again._sim.air_up = true
	equal(_from_office(again)["code"], "OK", "and it leads the same way")
	# Off again, a save that has them still loads.
	Routes.forced = 0
	equal(host().load_save(JSON.parse_string(JSON.stringify(h.to_save())) as Dictionary), true, "shut, it still loads")
	Routes.forced = 1
	for bad: Dictionary in [{"to": "192.168.1.7"}, {"mask": "255.0.255.0"}, {"via": ""}, {"distance": 0}, {"distance": 255}, {"id": 0}, {"id": 2}, {"to": 5}]:
		var broken: Dictionary = JSON.parse_string(JSON.stringify(h.to_save())) as Dictionary
		(broken["devices"]["o_router"]["routes"][0] as Dictionary).merge(bad, true)
		equal(host().load_save(broken), false, "not one that no command could have made: " + str(bad))
	_in(h, "garage")
	does(h, RemoveRouteCommand.new("router5", 1))
	equal(h.to_save()["devices"]["router5"].has("routes"), false, "without any, the save says nothing about them")


func test_what_a_box_remembers() -> void:
	var h: GameHost = _two()
	_route(h, "o_router", GARAGE_NET, G_AIR)
	var box: NetworkSim.SimDevice = h._sim.dev("o_router")
	var kept: Dictionary = Sites.settings(box)
	box.routes = []
	equal(Sites.take_settings(h._sim, box, kept), true, "it takes them back")
	equal(box.routes.size(), 1, "and the route with them")
	check(not Sites.settings(h._sim.dev("router5")).has("routes"), "one without says nothing")


# ---------------------------------------------------------------------------
# The office's new router

func test_the_office_gets_an_r8_in_the_place_of_its_r5() -> void:
	var h: GameHost = _two()
	h._sim._become(h._sim.dev("o_router"), "r5")
	h._sim.firm.rented.append("office")
	h._sim.firm.office.state = OfficeStep.RENTED
	h._sim.firm._orders.append({"id": 900, "item": "r5", "name": "Tallnet R5", "price": 695, "state": "placed", "arrive_day": 0, "return_until": 999, "site": "office", "device": "o_router"})
	_in(h, "office")
	var before: Dictionary = device(h, "o_router")
	var order: int = h._sim.firm.bring("r8", "office")
	_no(h, PlaceDeviceCommand.new(order), "TAKES_A_PLACE", "goes where the Tallnet R5 is now")
	does(h, SwapDeviceCommand.new(order))
	var after: Dictionary = device(h, "o_router")
	equal([after["model"], after["name"]], ["r8", "Tallnet R8"], "it stands there")
	for key: String in ["lan", "wan", "nets", "rules", "ports", "dhcp"]:
		same(after[key], before[key], key + " is as it was")
	_no(h, UnplaceDeviceCommand.new(900), "TOOK_A_PLACE", "is not in use any more")
	_no(h, UnplaceDeviceCommand.new(order), "TOOK_A_PLACE", "The new router has taken over from the old one")
	does(h, ReturnItemCommand.new(900))
	equal([device(h, "o_router")["model"], device(h, "o_router")["present"]], ["r8", true], "the old one goes back to the shop and the new one stays")
	h._sim.air_up = false
	reloaded(h)
