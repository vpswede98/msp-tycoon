extends "res://tests/case_home_day.gd"
## Each piece of work at Sippbacken by itself: how long it takes with two and alone, what it costs when nobody had seen something, what the house does meanwhile,
## and every way of wiring it that works on real equipment.


## Sit on the chair in the hall until this time.
func waits_until(h: GameHost, time: String) -> void:
	for _half: int in 16:
		if h._sim.firm.clock >= GameDate.minutes_of(time):
			return
		works(h, "wait", "sit")


func offered(h: GameHost, what: String) -> Array:
	for one: Dictionary in h.get_state()["firm"]["spring"]["day_one"]["works"]:
		if str(one["id"]) == what:
			return (one["hows"] as Array).map(func(how: Dictionary) -> String: return str(how["id"]))
	return []


func how_of(h: GameHost, what: String, how: String, key: String = "works") -> Dictionary:
	for one: Dictionary in h.get_state()["firm"]["spring"]["day_one"][key]:
		if str(one["id"]) == what:
			for way: Dictionary in one["hows"]:
				if str(way["id"]) == how:
					return way
	return {}


# ---------------------------------------------------------------------------
# With two and alone

func test_what_stands_there_is_what_it_takes() -> void:
	for who: String in ["dragan", "nobody"]:
		for what: String in ["box", "through", "air", "switch", "lift"]:
			for how: String in HomeDay.value("works")[what]:
				if how == "drill":
					continue
				var h: GameHost = there(who)
				var way: Dictionary = how_of(h, what, how)
				var label: String = "%s/%s with %s" % [what, how, who]
				equal(way.get("why", "not there"), "", label + ": nothing is in the way")
				var reply: Dictionary = works(h, what, how, way["with"])
				equal([reply["halves"], reply["done"]], [way["halves"], true], label + ": as it said")
				equal(int(day(h)["took"]), int(way["halves"]), label + ": and that is counted")


func test_alone_takes_twice_the_time() -> void:
	var h: GameHost = there("malin")
	var reply: Dictionary = works(h, "air", "high", "")
	equal([reply["halves"], ids(reply)], [4, ["alone"]], "two hours, with her beside")
	h = there("nobody")
	reply = works(h, "through", "pipe")
	equal([reply["halves"], reply["pull"]["who"], reply["lost"]], [1, "electrician", []], "at the pipe he feeds the cable")
	check(not (how_of(there("nobody"), "through", "pipe")["offer"] as Dictionary).is_empty(), "he says that he can")
	equal(how_of(h, "through", "pipe_lift")["with"], "", "from the other end nobody pulls")
	refused(h.submit(HomeWorkCommand.new("air", "radio", "electrician")), "HOME_NOT_THEM", "he does not climb", "with_whom")
	refused(h.submit(HomeWorkCommand.new("air", "radio", "malin")), "HOME_NOT_THEM", "she does not work here", "with_whom")
	refused(h.submit(HomeWorkCommand.new("roof", "tiles", "")), "HOME_NO_WORK", "nobody asked for that", "what")
	refused(h.submit(HomeWorkCommand.new("air", "moon", "")), "HOME_NO_WORK", "nor there", "how")


# ---------------------------------------------------------------------------
# What nobody had seen

func test_no_long_cable() -> void:
	var h: GameHost = there("nobody", ["pipe", "air", "visitors"])
	var reply: Dictionary = works(h, "through", "pipe")
	equal([reply["halves"], reply["done"]], [0, false], "it is seen at once")
	refused(h.submit(HomeWorkCommand.new("through", "pipe", "electrician")), "HOME_NO_CABLE", "and then somebody has to drive", "how")
	check(offered(h, "fetch") == ["cable"], "which can be chosen now")
	equal(how_of(h, "air", "radio_socket")["why"], "", "a short one is enough from a socket")
	reply = works(h, "fetch", "cable")
	equal([reply["halves"], ids(reply)], [2, ["length"]], "an hour")
	equal(offered(h, "fetch"), [], "once")
	check(bool(works(h, "through", "pipe")["done"]), "and now it goes")


func test_the_drill() -> void:
	var h: GameHost = there("nobody", ["length"])
	equal(offered(h, "through"), ["floor", "drill"], "nobody knows of a pipe")
	equal(int(how_of(h, "through", "drill")["halves"]), 1, "it looks like any wall")
	var reply: Dictionary = works(h, "through", "drill")
	equal([reply["halves"], reply["done"], ids(reply), said_by(reply)], [1, false, ["concrete"], ["electrician"]], "he stops it at the first centimetre")
	equal(offered(h, "through"), ["pipe", "pipe_lift", "floor", "drill"], "and tells about the pipe")
	equal(int(how_of(h, "through", "drill")["halves"]), 6, "whoever goes on with the drill knows what it takes")
	reply = works(h, "through", "drill")
	equal([reply["halves"], reply["done"], ids(reply)], [6, true, ["drill"]], "three hours, and it works")


func test_sockets_and_wireless_and_visitors() -> void:
	var h: GameHost = there("dragan", ["length"])
	var reply: Dictionary = works(h, "switch", "beside")
	equal([reply["halves"], ids(reply)], [4, ["sockets"]], "all eight are tried")
	h = there("dragan", ["length"])
	equal(int(works(h, "switch", "shelf")["halves"]), 2, "on the shelf nobody needs to know")
	reply = works(h, "air", "radio")
	equal([reply["halves"], ids(reply)], [6, ["air", "visitors"]], "it is carried around, and got ready")
	equal(int(works(h, "air", "radio_socket")["halves"]), 2, "the second time it is not")
	# Whoever hears of the visitors today has not got it ready at home.
	h = there("dragan", ["length", "air"])
	does(h, TalkCommand.new("manager", "visitors"))
	equal(ids(works(h, "air", "radio")), ["visitors"], "asked today is as late")


func test_the_alarm() -> void:
	var h: GameHost = there("nobody", [])
	var reply: Dictionary = works(h, "alarm", "line")
	equal([reply["halves"], ids(reply), said_by(reply).filter(func(who: String) -> bool: return who != "")], [4, ["alarm"], ["driver"]], "a car comes, and at twelve the house goes on with its own day")
	h = there("nobody")
	refused(h.submit(HomeWorkCommand.new("alarm", "line", "")), "HOME_CALL_FIRST", "whoever knows it calls first", "how")
	refused(h.submit(HomeMomentCommand.new("cord")), "HOME_NO_WORK", "there is nothing to try yet", "what")
	reply = moment(h, "call_alarm")
	equal([said_by(reply), clock(h)], [["player", "alarm_centre"], "10:00"], "a call, and no time")
	refused(h.submit(HomeMomentCommand.new("call_alarm")), "HOME_NO_WORK", "once", "what")
	equal(int(works(h, "alarm", "line")["halves"]), 2, "and then nobody comes")
	reply = moment(h, "cord")
	check(text_of(reply).contains("old telephone line") and str(day(h)["alarm"]) == "up", "nobody is without the alarm, and it is not the new cable: %s" % text_of(reply))


func test_the_alarms_own_cable() -> void:
	var h: GameHost = there("nobody")
	var reply: Dictionary = moment(h, "cut")
	check(str(reply["ask"]["ask"]).contains("note in red") and str(day(h)["line"]) == "", "it is not cut without a question")
	reply = moment(h, "cut_it")
	equal([reply["halves"], said_by(reply), ids(reply)], [2, ["driver", "electrician"], ["cut"]], "the car, and he joins it")
	refused(h.submit(HomeMomentCommand.new("cut")), "HOME_NO_WORK", "nobody takes hold of it again", "what")
	h = there("nobody")
	moment(h, "call_alarm")
	reply = moment(h, "cut_it")
	equal([reply["halves"], said_by(reply)], [2, ["electrician"]], "they knew that we were here, so no car")


# ---------------------------------------------------------------------------
# The house has a day of its own

func test_the_floor() -> void:
	var h: GameHost = there("malin")
	waits_until(h, "11:30")
	equal(how_of(h, "air", "ceiling")["code"], "HOME_FLOOR_SOON", "whoever knows it does not begin")
	equal(how_of(h, "air", "radio")["why"], "", "the day room has no polisher")
	waits_until(h, "12:00")
	refused(h.submit(HomeWorkCommand.new("air", "ceiling", "malin")), "HOME_FLOOR_NOW", "he is at it", "how")
	waits_until(h, "14:00")
	check(bool(works(h, "air", "ceiling")["done"]), "at two it is ours")


func test_the_floor_and_somebody_who_did_not_know() -> void:
	var h: GameHost = there("nobody", ["length", "air", "visitors"])
	waits_until(h, "11:00")
	var reply: Dictionary = works(h, "air", "ceiling")
	equal([reply["halves"], reply["done"], clock(h), day(h)["at"]["air"]], [4, false, "13:00", ""], "the ladder came down")
	equal([ids(reply), reply["lost"][0]["halves"]], [["floor"], 4], "and it was for nothing")
	check(said_by(reply).has("polisher"), "he waited politely")
	refused(h.submit(HomeWorkCommand.new("air", "high", "")), "HOME_FLOOR_NOW", "not before two", "how")


func test_marita_tells_him_to_wait() -> void:
	var h: GameHost = there("marita")
	waits_until(h, "11:30")
	var reply: Dictionary = works(h, "air", "ceiling")
	equal([reply["done"], clock(h), day(h)["floor"]], [true, "12:30", [750, 870]], "and he does")
	check(said_by(reply).has("marita"), "she says so")
	refused(h.submit(HomeWorkCommand.new("air", "high", "marita")), "HOME_FLOOR_NOW", "now it is his turn", "how")


func test_the_floor_is_polished_on_three_days() -> void:
	var h: GameHost = morning("nobody")
	does(h, EndDayCommand.new())
	does(h, VisitHomeCommand.new())
	waits_until(h, "12:00")
	check(bool(works(h, "air", "ceiling")["done"]), "on a Thursday nobody polishes it")


func test_the_medicine_list() -> void:
	var h: GameHost = there("nobody", EVERYTHING, ["medicine"])
	waits_until(h, "11:30")
	var reply: Dictionary = works(h, "wait", "sit")
	check(said_by(reply).count("manager") == 0 and text_of(reply).contains("medicine list"), "she reads it: %s" % text_of(reply))
	pull(h, "ha_medicine/eth0")
	waits_until(h, "15:30")
	reply = works(h, "wait", "sit")
	check(text_of(reply).contains("16:00") and text_of(reply).contains("on your paper"), "it is gone at four, and it had been promised: %s" % text_of(reply))
	equal(HomeClock.count(h._sim.firm, "list_gone"), 1, "once")
	check(str(HomeEnd.pad(h._sim)).contains("by hand"), "it stands on the pad")


## Putting the new switch in place of the old one takes an hour, and the office is without the list meanwhile.
func test_the_list_while_the_switch_is_changed() -> void:
	for how: String in ["over", "beside"]:
		var h: GameHost = there("nobody")
		waits_until(h, "11:30")
		var reply: Dictionary = works(h, "switch", how)
		equal(HomeClock.count(h._sim.firm, "list_gone"), 1 if how == "over" else 0, "%s: %s" % [how, text_of(reply)])


func test_the_bread() -> void:
	var h: GameHost = there("malin")
	equal(offered(h, "coffee"), [], "it is in the oven")
	waits_until(h, "15:00")
	var took: int = int(day(h)["took"])
	var reply: Dictionary = works(h, "coffee", "sit")
	equal([reply["halves"], int(day(h)["took"]) - took, said_by(reply)], [1, 0, ["aunt"]], "half an hour that is not work")
	equal(offered(h, "coffee"), [], "once a day")


func test_a_cable_on_the_floor() -> void:
	var h: GameHost = there("nobody")
	works(h, "through", "floor", "")
	plug(h, "ha_run1/office", "ha_old/8")
	waits_until(h, "14:30")
	var reply: Dictionary = works(h, "wait", "sit")
	check(said_by(reply).has("aunt") and said_by(reply).has("electrician"), "she does not fall")
	equal([day(h)["runs"], h._sim.is_present("ha_run1"), h._sim.peer_of("ha_old/8")], [[], false, ""], "it is taken away")
	check(not offered(h, "through").has("floor"), "and nobody does it again")
	works(h, "through", "pipe")
	check(h._sim.is_present("ha_run1"), "another way for it")


func test_low_on_the_wall() -> void:
	var h: GameHost = there("nobody")
	works(h, "air", "low", "")
	equal(day(h)["at"]["air"], "low", "it hangs there")
	works(h, "wait", "sit")
	var reply: Dictionary = works(h, "wait", "sit")
	check(text_of(reply).contains("linen cart") and ids(reply) == ["low"], "an hour later it does not")
	equal([day(h)["at"]["air"], h._sim.is_present("ha_air"), offered(h, "air").has("low")], ["", false, false], "and not there again")
	check(bool(works(h, "air", "radio", "")["done"]), "it still works")
	equal(h._sim.peer_of("ha_air/air"), "ha_phone/wlan", "and the phone finds it")


func test_supper() -> void:
	var h: GameHost = there("nobody")
	waits_until(h, "16:30")
	refused(h.submit(HomeWorkCommand.new("box", "shelf", "")), "HOME_SUPPER", "an hour does not fit in half of one", "how")
	var reply: Dictionary = works(h, "lift", "line")
	check(bool(reply["done"]) and text_of(reply).contains("It's five"), "half an hour does")
	refused(h.submit(HomeWorkCommand.new("wait", "sit", "")), "HOME_SUPPER", "nobody waits for nothing", "how")


# ---------------------------------------------------------------------------
# Whoever came along

func test_they_hang_the_wireless_meanwhile() -> void:
	for who: String in ["malin", "kent_ove", "dragan", "marita"]:
		var h: GameHost = there(who)
		var takes: int = 2 if who == "kent_ove" else 4
		equal(int(how_of(h, "air", "high", "own_works")["halves"]), takes, who + ": alone on the ladder")
		var reply: Dictionary = does(h, HomeAskCommand.new("air", "high"))
		equal([said_by(reply), clock(h)], [[who], "10:00"], who + ": says yes, and it costs nothing")
		refused(h.submit(HomeAskCommand.new("numbers")), "HOME_BUSY", who + ": has two hands", "what")
		refused(h.submit(HomeWorkCommand.new("air", "radio", "")), "HOME_OURS_AT_IT", who + ": is doing that", "how")
		refused(h.submit(HomeWorkCommand.new("through", "pipe", who)), "HOME_BUSY", who + ": cannot hold a cable too", "with_whom")
		works(h, "box", "shelf")
		equal(str(day(h)["at"]["air"]), "high" if takes == 2 else "", who + ": after an hour")
		reply = works(h, "switch", "shelf")
		if takes == 4:
			check(said_by(reply).has(who) and text_of(reply).contains("high up on the wall"), who + ": says that it is up: %s" % text_of(reply))
		equal([str(day(h)["at"]["air"]), day(h)["own"]], ["high", {}], who + ": and is free again")


func test_they_take_the_ladder_down() -> void:
	var h: GameHost = there("dragan", ["length", "air", "visitors", "medicine"])
	works(h, "box", "shelf")
	does(h, HomeAskCommand.new("air", "ceiling"))
	var reply: Dictionary = works(h, "switch", "shelf")
	check(said_by(reply).has("dragan") and ids(reply) == ["floor"], "the floor: %s" % text_of(reply))
	equal([day(h)["own"]["what"], day(h)["at"]["air"]], ["tidy", ""], "he is on his way down")
	works(h, "alarm", "line")
	equal(day(h)["own"], {}, "and free an hour later")


func test_they_drive_for_the_cable() -> void:
	var h: GameHost = there("malin", ["pipe", "alarm", "floor", "medicine"])
	var reply: Dictionary = works(h, "through", "pipe")
	equal(day(h)["cable"], "noticed", "there is none")
	does(h, HomeAskCommand.new("fetch", "cable"))
	reply = works(h, "box", "office")
	check(text_of(reply).contains("a hundred metres") and str(day(h)["cable"]) == "here", "she is back: %s" % text_of(reply))
	equal([ids(reply), reply["lost"][0]["halves"]], [["length"], 0], "it cost the player nothing, and it stands on the pad")


func test_they_move_the_plugs() -> void:
	var h: GameHost = there("malin")
	refused(h.submit(HomeAskCommand.new("plugs")), "HOME_NO_SWITCH", "to what", "what")
	works(h, "switch", "beside")
	plug(h, "ha_old/8", "ha_switch/1")
	var reply: Dictionary = does(h, HomeAskCommand.new("plugs"))
	equal(text_of(reply), "i moved the office computer, the computer with the medicine list, the computer in the day room and the printer to the new switch. they're in ports 1, 2, 3 and 4", "she says where")
	check(HomeEnd.gets_through(h._sim, "medicine") and HomeEnd.gets_through(h._sim, "print"), "and the office has everything")
	refused(h.submit(HomeAskCommand.new("plugs")), "HOME_NOTHING_TO_MOVE", "the old one is empty", "what")
	# The ports that have been given to the visitors are not taken for the home's own things.
	h = there("dragan")
	works(h, "switch", "beside")
	does(h, SetVlanCommand.new("ha_switch", 30, "Visitors"))
	does(h, SetPortVlanCommand.new("ha_switch", "2", "access", 30))
	does(h, HomeAskCommand.new("plugs"))
	equal([h._sim.peer_of("ha_switch/2"), HomeEnd.gets_through(h._sim, "medicine")], ["", true], "port 2 is somebody else's")


func test_they_read_and_try() -> void:
	var h: GameHost = there("marita")
	var reply: Dictionary = does(h, HomeAskCommand.new("numbers"))
	check(["192.168.10.20", "192.168.10.30", "192.168.10.50", "192.168.10.77"].all(func(ip: String) -> bool: return text_of(reply).contains(ip)), "the four with a sticker: %s" % text_of(reply))
	check(text_of(does(h, HomeAskCommand.new("phone"))).contains("can't find any wireless"), "there is none yet")
	works(h, "air", "radio_socket")
	plug(h, "ha_air/lan1", "ha_panel/r4")
	plug(h, "ha_panel/c4", "ha_old/5")
	check(text_of(does(h, HomeAskCommand.new("phone"))).contains("no pages open"), "and now it leads nowhere")
	refused(there("kent_ove").submit(HomeAskCommand.new("phone")), "HOME_NOT_KENT_OVE", "he does not touch a page", "what")
	refused(there("nobody").submit(HomeAskCommand.new("numbers")), "HOME_NOBODY", "nobody came along")


func test_dragan_on_a_thursday() -> void:
	var h: GameHost = morning("dragan")
	does(h, EndDayCommand.new())
	does(h, VisitHomeCommand.new())
	waits_until(h, "13:30")
	equal(how_of(h, "air", "high")["code"], "HOME_SON", "that would take until half past two")
	var reply: Dictionary = works(h, "wait", "sit")
	check(text_of(reply).contains("my son") and str(day(h)["with"]) == "", "at two he goes")
	refused(h.submit(HomeAskCommand.new("numbers")), "HOME_NOBODY", "and is gone")
	var early: GameHost = there("dragan")
	waits_until(early, "11:00")
	check(HomeClock.was_today(early._sim.firm, "talked") and HomeDay.knows(early._sim.firm, "medicine"), "on any day he has talked to everybody by eleven")


# ---------------------------------------------------------------------------
# Cables, and ways that work

func test_a_cable_goes_between_things_in_one_room() -> void:
	var h: GameHost = there("nobody")
	refused(h.submit(ConnectCableCommand.new("ha_fibre/lan", "ha_box/wan")), "UNKNOWN_PORT", "it is in its box", "")
	works(h, "box", "office")
	refused(h.submit(ConnectCableCommand.new("ha_fibre/lan", "ha_box/wan")), "HOME_THROUGH", "there is concrete between them")
	refused(h.submit(ConnectCableCommand.new("ha_day/eth0", "ha_box/lan1")), "HOME_OTHER_ROOM", "nor to the day room")
	refused(h.submit(ConnectCableCommand.new("ha_alarm/eth0", "ha_fibre/lan")), "HOME_ALARM_CABLE", "nobody has put one up")
	refused(h.submit(ConnectCableCommand.new("ha_lift/eth0", "ha_fibre/lan")), "HOME_LIFT_CABLE", "nor there")
	works(h, "through", "pipe")
	plug(h, "ha_fibre/lan", "ha_run1/lift")
	plug(h, "ha_run1/office", "ha_box/wan")
	sets_router(h)
	check(h._sim.port_address("ha_box/wan") >= 0, "the router is on the fibre")


## The router in the office, with one cable for the fibre and one back to the alarm box.
func test_the_router_in_the_office() -> void:
	var h: GameHost = there("nobody", EVERYTHING, ["lift"])
	moment(h, "call_alarm")
	for pair: Array in [["box", "office"], ["through", "pipe"], ["through", "pipe"], ["switch", "shelf"], ["alarm", "line"], ["lift", "line"], ["air", "radio_socket"]]:
		works(h, pair[0], pair[1])
	refused(h.submit(HomeWorkCommand.new("through", "pipe", "electrician")), "HOME_TWO_CABLES", "two is what the pipe takes", "how")
	for pair: Array in [["ha_fibre/lan", "ha_run1/lift"], ["ha_run1/office", "ha_box/wan"], ["ha_box/lan1", "ha_old/8"], ["ha_box/lan2", "ha_run2/office"], ["ha_run2/lift", "ha_switch/1"], ["ha_switch/3", "ha_alarm/eth0"],
			["ha_switch/4", "ha_lift/eth0"], ["ha_box/lan3", "ha_panel/c4"], ["ha_panel/r4", "ha_air/lan1"]]:
		plug(h, pair[0], pair[1])
	sets_router(h, true)
	visitors_net(h, "lan3", 0)
	equal(wrong(h), [], "a port of the router's own for the visitors, and no VLAN")
	equal([HomeEnd.how_it_is(h._sim)["visitors"]["tag"], HomeEnd.how_it_is(h._sim)["visitors"]["hole"]], [0, "lan3"], "and it can be told how")


func test_the_new_switch_for_the_old_one() -> void:
	var h: GameHost = there("nobody")
	moment(h, "call_alarm")
	for pair: Array in [["box", "shelf"], ["through", "pipe"], ["switch", "over"], ["alarm", "line"], ["air", "radio"]]:
		works(h, pair[0], pair[1])
	equal([h._sim.is_present("ha_old"), h._sim.peer_of("ha_switch/2")], [false, "ha_panel/c3"], "every cable sits in the same number")
	check(HomeEnd.gets_through(h._sim, "medicine"), "nobody has lost anything")
	for pair: Array in [["ha_fibre/lan", "ha_box/wan"], ["ha_box/lan1", "ha_run1/lift"], ["ha_run1/office", "ha_switch/8"], ["ha_box/lan2", "ha_alarm/eth0"], ["ha_box/lan3", "ha_air/lan1"]]:
		plug(h, pair[0], pair[1])
	sets_router(h)
	visitors_net(h, "lan3", 0)
	equal(wrong(h), [], "all of it works")
	works(h, "switch", "shelf")
	equal([h._sim.is_present("ha_old"), h._sim.peer_of("ha_old/2"), h._sim.peer_of("ha_old/8"), h._sim.peer_of("ha_switch/2")], [true, "ha_panel/c3", "ha_run1/office", ""], "moved to the shelf, the old one is back")
	equal(wrong(h), [], "and it works like that too")


## Other numbers than those in the story, typed into everything that has any.
func test_other_numbers() -> void:
	var h: GameHost = there("nobody")
	moment(h, "call_alarm")
	for pair: Array in [["air", "high"], ["box", "shelf"], ["through", "pipe"], ["switch", "shelf"], ["alarm", "line"]]:
		works(h, pair[0], pair[1])
	plain(h)
	does(h, SetRouterLanCommand.new("ha_box", "10.0.5.1", MASK))
	does(h, SetDhcpCommand.new("ha_box", true, "10.0.5.100", "10.0.5.150"))
	check(not wrong(h).is_empty(), "the old numbers do not fit any more")
	var number: int = 10
	for id: String in ["ha_office", "ha_day", "ha_medicine", "ha_print", "ha_alarm"]:
		does(h, SetPcAddressCommand.new(id, "10.0.5.%d" % number, MASK, "10.0.5.1"))
		number += 1
	for rule: Dictionary in Standard.rules_for(h._sim, "sippbacken", "alarm"):
		does(h, RemoveRuleCommand.new("ha_box", int(rule["id"])))
	opens(h, "alarm", 5200, "10.0.5.14")
	equal(wrong(h), [], "and now they do")


# ---------------------------------------------------------------------------
# Her round

func test_her_round_says_what_is_wrong() -> void:
	var h: GameHost = there("malin", EVERYTHING, ["lift", "password"])
	var reply: Dictionary = moment(h, "show")
	equal(ids(reply, "faults"), ["net_office", "net_day", "net_medicine", "phone", "alarm_none", "lift", "password"], "what was there still works, and the rest is not done")
	check(not bool(reply["done"]) and not text_of(reply).contains("{"), "in their own words")
	moment(h, "call_alarm")
	# The two that cannot stay are put up last: at three somebody is on her way to the coffee, and the linen cart goes past within the hour.
	for pair: Array in [["box", "shelf"], ["switch", "shelf"], ["alarm", "line"], ["lift", "line"], ["through", "floor"], ["air", "low"]]:
		works(h, pair[0], pair[1])
	plain(h, true)
	moment(h, "password")
	reply = moment(h, "show")
	equal(ids(reply, "faults"), ["floor", "low"], "both of them have to go another way")
	equal([day(h)["runs"], day(h)["at"]["air"]], [[], ""], "and are taken away")


func test_what_visitors_and_others_get_at() -> void:
	var h: GameHost = there("nobody")
	moment(h, "call_alarm")
	for pair: Array in [["box", "shelf"], ["through", "pipe"], ["switch", "shelf"], ["alarm", "line"], ["air", "radio"]]:
		works(h, pair[0], pair[1])
	plain(h)
	does(h, SetPortVlanCommand.new("ha_switch", "6", "access", 1))
	equal(wrong(h), ["apart"], "the visitors are in with the medicine list")
	check(str(HomeEnd.faults(h._sim)[0]["text"]).contains("medicine list"), "the worst one first: %s" % HomeEnd.faults(h._sim)[0]["text"])
	does(h, SetPortVlanCommand.new("ha_switch", "6", "access", 30))
	does(h, AddRuleCommand.new("ha_box", {"action": FirewallRule.ALLOW, "from": "any", "outside": 1, "proto": "tcp", "port": 9100, "to_ip": "192.168.10.20"}))
	equal(wrong(h), ["nobody"], "anybody can print there")


## What nobody had promised is noticed when it is done.
func test_more_than_was_promised() -> void:
	var h: GameHost = there("nobody")
	moment(h, "call_alarm")
	for pair: Array in [["box", "shelf"], ["through", "pipe"], ["switch", "shelf"], ["alarm", "line"], ["lift", "line"], ["air", "radio"]]:
		works(h, pair[0], pair[1])
	plain(h, true)
	moment(h, "password")
	var text: String = text_of(moment(h, "show"))
	check(text.contains("lift firm called") and text.contains("wasn't on my paper"), "she noticed: %s" % text)
