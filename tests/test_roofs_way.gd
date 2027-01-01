extends "res://tests/case_roofs.gd"
## Over the roofs, from the box in the office on: what the first ping comes to, the two routes in any order, the same numbers in both places, and the copy every
## night. It is judged by what reaches what. No test here asks what somebody typed.


# ---------------------------------------------------------------------------
# The numbers

func test_what_he_has_done_in_the_garage() -> void:
	var h: GameHost = at("down")
	var its: Dictionary = roofs(h)
	check(str(its["their_ip"]) != "" and Ip.same_network(Ip.parse(its["their_ip"]), Ip.parse(its["our_ip"]), Ip.parse(M)), "the antenna there is on a network of its own, and he can say its number")
	for net: Dictionary in (devices(h)["router5"]["nets"] as Array) + (devices(h)["o_router"]["nets"] as Array):
		check(str(net["ip"]) == str(its["their_ip"]) or not Ip.overlaps(Ip.parse(its["our_ip"]), Ip.parse(M), Ip.parse(net["ip"]), Ip.parse(net["mask"])), "that nobody else has: %s" % net["ip"])
	equal([str(its["state"]), its["joined"]], ["aimed", false], "nothing in the office is joined to it yet")
	does(h, ConnectCableCommand.new("o_router/lan4", "o_dish/lan"))
	equal(str(roofs(h)["state"]), "lit", "with a cable there is light")


## The state goes forward only, and is reached by what works. Whatever comes first, the last of the three is what makes it whole.
func test_the_routes_in_any_order() -> void:
	for order: Array in [["office", "numbers", "garage"], ["numbers", "office", "garage"], ["numbers", "garage", "office"]]:
		var h: GameHost = at("joined")
		for what: String in order:
			check(str(roofs(h)["state"]) == "lit", "%s: not whole before %s" % [order, what])
			go(h, "garage" if what == "garage" else "office")
			match what:
				"office":
					office_route(h)
				"numbers":
					new_numbers(h)
				"garage":
					garage_route(h)
		equal([str(roofs(h)["state"]), roofs(h)["way"]["code"], roofs(h)["way"]["internet"]], ["over", "OK", false], "%s: the office reaches the server" % [order])
		equal(int(roofs(h)["over_day"]), int(firm(h)["day"]), "today")


## Both routes made on the days before, while nothing hangs on any roof: then the light is all that was missing.
func test_the_routes_before_the_light() -> void:
	var h: GameHost = at("hung")
	does(h, GoDownCommand.new())
	new_numbers(h)
	does(h, SetRouterNetCommand.new("o_router", 0, {"name": "Garage", "port": "lan4", "tag": 0, "ip": roofs(h)["our_ip"], "mask": M}))
	office_route(h)
	does(h, ConnectCableCommand.new("o_router/lan4", "o_dish/lan"))
	garage_route(h)
	equal(str(roofs(h)["state"]), "up", "nobody hears anybody yet")
	go(h, "office")
	does(h, GoUpCommand.new())
	to_tight(h)
	equal(str(roofs(h)["state"]), "over", "it works from the moment the bolts are tight")
	does(h, GoDownCommand.new())
	equal(str(ping(h, "o_pc", roofs(h)["server_ip"])["code"]), "OK", "and it is seen from the desk")


## Numbers of the player's own: another network for the air, a wide route, and new numbers in the garage's router instead of the office's.
func test_other_numbers_count() -> void:
	var h: GameHost = at("down")
	does(h, ConnectCableCommand.new("o_router/lan3", "o_dish/lan"))
	does(h, SetRouterNetCommand.new("o_router", 0, {"name": "Over the town", "port": "lan3", "tag": 0, "ip": str(roofs(h)["their_ip"]).get_basename() + ".77", "mask": M}))
	check(bool(roofs(h)["joined"]), "77 is as good as 2")
	does(h, SetRouteCommand.new("o_router", 0, "192.168.0.0", "255.255.0.0", roofs(h)["their_ip"], 5))
	does(h, SetRouterLanCommand.new("o_router", "10.4.4.1", M))
	does(h, SetDhcpCommand.new("o_router", true, "10.4.4.20", "10.4.4.60"))
	go(h, "garage")
	does(h, SetRouteCommand.new("router5", 0, "10.0.0.0", "255.0.0.0", str(roofs(h)["their_ip"]).get_basename() + ".77", 1))
	equal(str(roofs(h)["state"]), "over", "any network and any mask that leads there")


# ---------------------------------------------------------------------------
# What has been seen

func test_what_the_first_pings_come_to() -> void:
	var h: GameHost = at("joined")
	equal(roofs(h)["seen"], [], "nothing has been tried")
	check(str(ping(h, "o_pc", roofs(h)["server_ip"])["code"]) != "OK", "the first does not get there")
	equal(roofs(h)["seen"], ["stop"], "it stopped on the way there")
	office_route(h)
	check(str(ping(h, "o_pc", roofs(h)["server_ip"])["code"]) != "OK", "now it arrives, and nothing comes back")
	equal(roofs(h)["seen"], ["stop", "back"], "and that is something else")
	equal([roofs(h)["knows_way"], roofs(h)["knows_back"], roofs(h)["same"]], [true, true, true], "the garage has those numbers itself")
	new_numbers(h)
	equal([roofs(h)["same"], roofs(h)["knows_back"]], [false, false], "with other numbers the router there knows nothing of the office")


## There is an R8 in the office and one in the garage. Whoever reads where the answer stopped has the wrong one on the table.
func test_the_trace_says_which_of_the_two_routers() -> void:
	var h: GameHost = at("joined")
	office_route(h)
	var result: Dictionary = ping(h, "o_pc", roofs(h)["server_ip"])
	equal([str(devices(h)["o_router"]["name"]), str(devices(h)["router5"]["name"])], ["Tallnet R8", "Tallnet R8"], "two of a kind")
	check(str(result["code"]) == "NO_RETURN_ROUTE" and str(result["plain"]).contains("Tallnet R8 at the garage"), "the one in the garage: %s" % result["plain"])
	texts_filled(result, "with its place")


## A ping to somebody else, or before there is a cable, is not about this.
func test_other_pings_say_nothing() -> void:
	var h: GameHost = at("down")
	ping(h, "o_pc", roofs(h)["server_ip"])
	ping(h, "o_pc", "192.168.77.5")
	equal(roofs(h)["seen"], [], "without the cable it says nothing about routers")


# ---------------------------------------------------------------------------
# The copy

func test_the_copy_every_night() -> void:
	var h: GameHost = at("reached")
	equal([str(roofs(h)["state"]), roofs(h)["copy"]["ok"], roofs(h)["nights"]], ["over", true, []], "ready for the night")
	var reply: Dictionary = does(h, EndDayCommand.new())
	var events: Array = reply["events"]
	check(events.any(func(one: Dictionary) -> bool: return str(one["type"]) == "roofs_copied"), "the first one is told of")
	var card: String = "\n".join(DayCard.lines(h.get_state(), reply, OutWork.read_file("res://data/days.json"), OutWork.read_file("res://data/letters.json")))
	check(card.contains("It took 22 minutes.") and not card.contains("{"), "in words, on the card in the morning: " + card)
	var told: Dictionary = events.filter(func(one: Dictionary) -> bool: return str(one["type"]) == "roofs_copied")[0]
	equal([str(told["took"]), RoofWay.took(220)], ["22 minutes", "3 h 40 min"], "and how long it took, in hours when it is that long")
	var today: int = int(firm(h)["day"])
	equal((roofs(h)["nights"] as Array).back(), {"day": today, "state": "done", "minutes": 22, "share": 100}, "heard as well as that, it takes no longer")
	for night: Dictionary in roofs(h)["nights"]:
		equal([int(night["day"]) <= today, str(night["state"]), int(night["minutes"])], [true, "done", 22], "every night the same")
	events = does(h, EndDayCommand.new())["events"]
	check(not events.any(func(one: Dictionary) -> bool: return str(one["type"]) == "roofs_copied"), "and the next night nobody says so")
	does(h, DisconnectCableCommand.new(cable_in(h, "g_dish/lan")))
	does(h, EndDayCommand.new())
	equal(str((roofs(h)["nights"] as Array)[-1]["state"]), "none", "without the cable there is none")
	for _night: int in 9:
		does(h, EndDayCommand.new())
	equal((roofs(h)["nights"] as Array).size(), 7, "a week of them is kept")
	check(host().load_save(JSON.parse_string(JSON.stringify(h.to_save())) as Dictionary), "and that game loads")


## Left at a poor number it works, and is slow. Somebody can go up another day.
func test_a_poor_aim_is_slow() -> void:
	var h: GameHost = at("hung")
	equal(aim(h, -23.0, 1.0), 76, "a false top")
	does(h, ClampDishCommand.new(true))
	to_down(h)
	to_joined(h)
	to_reached(h)
	equal([str(roofs(h)["state"]), roofs(h)["quality"]], ["over", "slow"], "it is done all the same")
	var events: Array = does(h, EndDayCommand.new())["events"]
	var night: Dictionary = roofs(h)["nights"][0]
	equal([str(night["state"]), int(night["minutes"]) == 240 or int(night["minutes"]) == 205], ["done" if int(night["share"]) == 100 else "part", true], "it takes hours: %s" % night)
	check(events.any(func(one: Dictionary) -> bool: return str(one["type"]) in ["roofs_copied", "roofs_slow"]), "told of once")
	go(h, "office")
	does(h, GoUpCommand.new())
	does(h, ClampDishCommand.new(false))
	check(str(roofs(h)["way"]["code"]) != "OK", "loose again it is gone, and the state remembers that it has worked: %s" % roofs(h)["state"])
	equal(str(roofs(h)["state"]), "over", "forward only")
	to_tight(h)
	does(h, GoDownCommand.new())
	go(h, "garage")
	does(h, EndDayCommand.new())
	equal([str((roofs(h)["nights"] as Array)[-1]["state"]), int((roofs(h)["nights"] as Array)[-1]["minutes"])], ["done", 22], "now it is quick")


## That the server is shut in is said while it is so, and not after somebody has opened for it.
func test_he_says_that_the_server_is_shut_in() -> void:
	var h: GameHost = at("reached")
	var shut: String = str(Roofs.words()["asked"]["more"]["shut"])
	equal(RoofTalk.answer(h.get_state(), RoofTalk.MORE)[-1], shut, "the router keeps the customers' machines from the antenna")
	does(h, SetReachCommand.new("router5", RoofWay.server_net(h._sim).id, RoofWay.their_net(h._sim).id, true))
	check(not RoofTalk.answer(h.get_state(), RoofTalk.MORE).has(shut), "and now it doesn't")


## What Jocke says when he is asked what else it can do: one more route, and the office gets out on the internet through the garage when its own line is gone.
func test_the_spare_road_he_tells_of() -> void:
	var h: GameHost = at("reached")
	check(" ".join(RoofTalk.answer(h.get_state(), RoofTalk.MORE)).contains("count as %d" % int(Roofs.value("spare")["distance"])), "the number he says is the one tried here")
	go(h, "office")
	var id: int = int(does(h, SetRouteCommand.new("o_router", 0, "0.0.0.0", "0.0.0.0", roofs(h)["their_ip"], int(Roofs.value("spare")["distance"])))["route_id"])
	var now := func() -> String:
		return str((devices(h)["o_router"]["routes"] as Array).filter(func(route: Dictionary) -> bool: return int(route["id"]) == id)[0]["now"])
	equal([now.call(), str(ping(h, "o_pc", "198.51.100.80")["code"])], ["waits", "OK"], "it waits while the line is there")
	unplug(h, "o_router/wan")
	var round_about: Dictionary = ping(h, "o_pc", "198.51.100.80")
	equal([now.call(), str(round_about["code"])], ["used", "OK"], "without the line it takes over: %s" % round_about["plain"])
	check((round_about["forward"] as Array).any(func(hop: Dictionary) -> bool: return str(hop["device"]) == "router5"), "and goes out through the garage")
	equal([str(roofs(h)["state"]), roofs(h)["way"]["code"]], ["over", "OK"], "the copy goes as before")
