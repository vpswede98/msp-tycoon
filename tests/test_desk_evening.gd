extends "res://tests/case_office.gd"
## The evening with the desk: it is put together part by part and can be left in the middle, the lamp on it has a switch
## of its own, a cable in the wrong port is pointed at, the brown paper is taken down by hand, and Jocke is the last one out.


## The two of them have begun, and nothing is in place.
func begun() -> GameHost:
	var h: GameHost = offered()
	does(h, GoCommand.new("office"))
	does(h, RentCommand.new())
	does(h, GoCommand.new("garage"))
	does(h, OrderFibreCommand.new("bas", "office"))
	end_day(h)
	does(h, NoteSeenCommand.new("read_eva_contract_month"))
	does(h, GoCommand.new("office"))
	does(h, SetDeskCommand.new("sink", true))
	return h


func _left(h: GameHost) -> Array:
	return firm(h)["office"]["desk_left"]


func test_part_by_part() -> void:
	var h: GameHost = begun()
	equal([_left(h).size(), Guide.step(h.get_state())], [7, "desk_rest"], "all of it lies on the floor")
	refused(h.submit(BuildDeskCommand.new("leaf")), "TOO_EARLY", "no trestles yet")
	refused(h.submit(BuildDeskCommand.new("lamp")), "TOO_EARLY", "nothing to stand on")
	refused(h.submit(SetLightCommand.new(false, "desk")), "NOT_THERE", "the lamp is on the floor")
	does(h, BuildDeskCommand.new("trestle_b"))
	refused(h.submit(BuildDeskCommand.new("trestle_b")), "ALREADY_SO", "it stands there")
	refused(h.submit(BuildDeskCommand.new("leaf")), "TOO_EARLY", "one trestle holds no door")
	does(h, BuildDeskCommand.new("trestle_a"))
	does(h, BuildDeskCommand.new("leaf"))
	for part: String in ["lamp", "keyboard", "pc", "monitor"]:
		equal(GuideSites.office_left(h.get_state()), "", "no word about cables before it is done")
		does(h, BuildDeskCommand.new(part))
	equal([_left(h), Guide.step(h.get_state())], [[], "office_wire_r5"], "and then the router")
	refused(h.submit(BuildDeskCommand.new()), "ALREADY_SO", "it is finished")


## Out in the middle of it, for a day, and with the game closed: nothing that is done is undone, and Jocke is there.
func test_left_in_the_middle() -> void:
	var h: GameHost = begun()
	does(h, BuildDeskCommand.new("trestle_a"))
	does(h, BuildDeskCommand.new("trestle_b"))
	var left: Array = _left(h).duplicate()
	does(h, GoCommand.new("garage"))
	equal([GuideSites._in_garage(h.get_state()), GuideSites.targets(h.get_state(), "go_desk_rest")], ["go_desk_rest", {"kind": "map", "place": "office"}], "the way back")
	refused(h.submit(BuildDeskCommand.new("leaf")), "NOBODY", "not from the garage")
	end_day(h)
	var again := GameHost.new(1)
	check(again.load_save(JSON.parse_string(JSON.stringify(h.to_save()))), "it loads")
	does(again, GoCommand.new("office"))
	equal([_left(again), SiteTalk.present(again.get_state()).has("jocke")], [left, true], "as it was, and he waits")
	does(again, BuildDeskCommand.new())
	equal(_left(again), [], "he does the rest when he is asked")


## Saves from before this have a finished desk, a lit lamp, and the paper up until the letters came.
func test_older_saves() -> void:
	var h: GameHost = offered("bas")
	var saved: Dictionary = JSON.parse_string(JSON.stringify(h.to_save()))
	for key: String in ["desk_left", "desk_lamp", "paper"]:
		(saved["firm"]["office"] as Dictionary).erase(key)
	var again := GameHost.new(1)
	check(again.load_save(saved), "it loads")
	var office: Dictionary = firm(again)["office"]
	equal([office["desk"], office["desk_left"], office["desk_lamp"], office["paper"]], ["window", [], true, true], "as it was")
	saved["firm"]["office"]["desk_left"] = ["door"]
	check(not GameHost.new(1).load_save(saved), "a part that does not exist")


func test_the_lamp_has_its_own_switch() -> void:
	var h: GameHost = offered("bas")
	does(h, SetLightCommand.new(false))
	equal([firm(h)["office"]["light"], firm(h)["office"]["desk_lamp"]], [false, true], "the ceiling only")
	does(h, SetLightCommand.new(false, "desk"))
	does(h, SetLightCommand.new(true))
	equal([firm(h)["office"]["light"], firm(h)["office"]["desk_lamp"]], [true, false], "and the other way round")
	reloaded(h)


## The plug that is in the wrong port is what is pointed at, and not the router's pages.
func test_a_cable_in_the_wrong_port() -> void:
	for plan: String in ["bas", "foretag"]:
		var h: GameHost = offered(plan)
		does(h, PlaceDeviceCommand.new(int(GuideSites._orders(h.get_state(), "office", "arrived")[0]["id"])))
		does(h, ConnectCableCommand.new("o_fibre/lan", "o_router/lan2"))
		does(h, ConnectCableCommand.new("o_pc/eth0", "o_router/lan1"))
		equal(GuideSites.office_left(h.get_state()), "port", "the fibre is in LAN 2")
		equal(Guide.targets(h.get_state()), {"kind": "cable", "from": ["o_router/lan2"], "to": ["o_router/wan"], "to_group": false, "pull": true}, "pull that one, then INTERNET")
		does(h, DisconnectCableCommand.new(cable_in(h, "o_fibre/lan")))
		does(h, ConnectCableCommand.new("o_fibre/lan", "o_router/wan"))
		equal(str(Guide.targets(h.get_state())["kind"]), "device", "and then its pages")


func test_the_two_cables_the_wrong_way_round() -> void:
	var h: GameHost = offered("bas")
	does(h, PlaceDeviceCommand.new(int(GuideSites._orders(h.get_state(), "office", "arrived")[0]["id"])))
	does(h, ConnectCableCommand.new("o_fibre/lan", "o_router/lan1"))
	does(h, ConnectCableCommand.new("o_pc/eth0", "o_router/wan"))
	equal(GuideSites.office_left(h.get_state()), "taken", "INTERNET is taken")
	var target: Dictionary = Guide.targets(h.get_state())
	equal([target["from"], target["pull"], (target["to"] as Array).has("o_router/lan1")], [["o_router/wan"], true, false], "that one goes first, to a free port")
	check(SiteLines.step(h.get_state(), {}, Guide.step(h.get_state()), "where").begins_with("INTERNET on the router has the wrong cable"), "and the card says so")


func test_the_brown_paper() -> void:
	var h: GameHost = wired("bas")
	refused(h.submit(TakePaperCommand.new()), "TOO_EARLY", "nobody has said anything")
	_online(h)
	refused(h.submit(TakePaperCommand.new()), "TOO_EARLY", "she has not written")
	check(SiteLines.step(h.get_state(), {}, "wait_window", "say").contains("in the window here"), "here, and not over there")
	does(h, GoCommand.new("garage"))
	check(SiteLines.step(h.get_state(), {}, "wait_window", "say").contains("the new office"), "and from the garage it is over there")
	while not GuideSites._has_mail(h.get_state(), "gittan_sign"):
		end_day(h)
	refused(h.submit(TakePaperCommand.new()), "NOT_THERE", "from the garage")
	does(h, GoCommand.new("office"))
	check(SiteLines.step(h.get_state(), {}, "sign_there", "say").contains("brown paper"), "he mentions it")
	does(h, TakePaperCommand.new())
	refused(h.submit(TakePaperCommand.new()), "ALREADY_SO", "once")
	check(not SiteLines.step(h.get_state(), {}, "sign_there", "say").contains("brown paper"), "and not when it is down")
	reloaded(h)


## The first evening on the internet ends there. He pulls the plug of the hood, and the morning is lit.
func test_the_last_one_out() -> void:
	var h: GameHost = wired("bas")
	_online(h)
	does(h, PlugHoodCommand.new(true))
	does(h, SetLightCommand.new(false))
	end_day(h)
	equal([place_of(h), firm(h)["office"]["hood"]["on"], firm(h)["office"]["light"]], ["office", false, true], "the morning after")
	check(not GuideSites._has_mail(h.get_state(), "gittan_hood"), "and Gittan has heard nothing")
	reloaded(h)


## With the lamp off when the player went out it is dark there, as before.
func test_dark_when_left_dark() -> void:
	var h: GameHost = wired("bas")
	_online(h)
	does(h, SetLightCommand.new(false))
	does(h, GoCommand.new("garage"))
	end_day(h)
	does(h, GoCommand.new("office"))
	equal(firm(h)["office"]["light"], false, "nobody has been there")


func test_what_he_says_that_morning_is_short() -> void:
	var words: Dictionary = OutWork.read_file(OutWork.STEPS_PATH)["steps"]["office_server"]
	check(str(words["phone_where"]).length() < 230, "the card: %d letters" % str(words["phone_where"]).length())
	check(str(words["phone_say"]).length() < 320 and str(words["phone_say"]).contains("443"), "what he says: %d letters" % str(words["phone_say"]).length())


## Jocke carries the other half of it in the same small room. He goes round whoever stands in his way.
func test_he_goes_round_the_player() -> void:
	for stands: Vector3 in [Vector3(0, 0, 0), Vector3(0.3, 1.6, 0.2), Vector3(-0.4, 0, -0.5)]:
		var he := Vector3(0.1, 0, 2.4)
		var to := Vector3(-0.1, 0, -2.4)
		var nearest: float = INF
		var steps: int = 0
		while he.distance_to(to) > 0.03 and steps < 900:
			var way: Vector3 = to - he
			he += DeskShow.round_somebody(he, way.normalized() * minf(0.0175, way.length()), to, stands)
			nearest = minf(nearest, Vector2(he.x - stands.x, he.z - stands.z).length())
			steps += 1
		check(steps < 420, "he gets there in seven seconds: %d steps past %s" % [steps, stands])
		check(nearest > 0.9, "and keeps off: %.2f m from %s" % [nearest, stands])
	# The player stands where he wants to be: he waits a step away.
	equal(DeskShow.round_somebody(Vector3(0, 0, 1.0), Vector3(0, 0, -0.02), Vector3.ZERO, Vector3(0, 0, 0.06)), Vector3.ZERO, "he waits")
	# The player has walked up to him: he may always go away from there.
	equal(DeskShow.round_somebody(Vector3(0, 0, 0.5), Vector3(0, 0, 0.02), Vector3(0, 0, 2), Vector3.ZERO), Vector3(0, 0, 0.02), "and is never stuck")
