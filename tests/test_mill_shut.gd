extends "res://tests/case_care_c2.gd"
## The update gives Rolf's computer a firewall, and the saw house gets no list. A ping gets there all the same, so the card may not send anybody to
## ping: a screen player did, on 3 December, and stood in the yard with nothing to press. Every way the update can get there leads to the same step,
## and every way of letting the saw house in ends it.


func _state(h: GameHost) -> Dictionary:
	return h.get_state()


func _step(h: GameHost) -> String:
	return Guide.step(_state(h))


func _says(h: GameHost, key: String) -> String:
	return SiteLines.step(_state(h), {}, _step(h), key)


## The night has been, the update ran by itself, and the player drives out.
func _after_the_night(at_hour: String = "02:00") -> GameHost:
	var h: GameHost = at("rest")
	does(h, PlanUpdatesCommand.new(["mill"], int(firm(h)["day"]) + 1, at_hour))
	for _day: int in 4:
		if (c(h)["plan"] as Dictionary).is_empty():
			break
		end_day(h)
	return h


func test_the_card_does_not_send_anybody_to_ping() -> void:
	var h: GameHost = _after_the_night()
	go(h, "mill")
	equal(str(ping(h, "m_pc", address(h, "m_saw"))["code"]), "OK", "a ping gets there")
	equal(_step(h), "mill_shut", "the step")
	var card: String = _says(h, "where")
	check(card.contains("Firewall") and card.contains("TCP 5150") and not card.contains("ing "), "the card says what to do: " + card)
	equal("\n".join(SiteLines.note(_state(h), {}, "mill_shut")), "Rolf's firewall\nTCP 5150\nfrom this network", "the yellow note")
	equal(str(MillGuide.targets(_state(h), "mill_shut").get("device", "")), "m_pc", "the tag hangs at Rolf's computer")


func test_rolf_knows_what_stopped_it_the_same_day() -> void:
	for hour: String in ["02:00", "12:00", "17:00"]:
		var h: GameHost = _after_the_night(hour)
		go(h, "mill")
		equal(str(CareLines.opening(_state(h), "rolf", "off").get("topic", "")), "rest_stopped", "after a plan at " + hour)


func test_it_does_not_come_out_of_nowhere() -> void:
	var h: GameHost = _after_the_night()
	if str(_state(h)["place"]["at"]) != "garage":
		go(h, "garage")
	if _step(h) == "go_mill_broken":
		check(_says(h, "say").contains("since the update"), "what Rolf called about: " + _says(h, "say"))
	check(str(SiteLines._data()["waits"]["go_mill_broken"]).contains("called"), "and from another place")


func test_every_way_of_letting_it_in_ends_it() -> void:
	var saw: String = address(_after_the_night(), "m_saw")
	for open: Dictionary in [ORDERS, {"proto": "tcp", "port": 5150, "from": "any"}, {"proto": "tcp", "port": 5150, "from": saw}, {"proto": "tcp", "port": 0, "from": "near"}]:
		var h: GameHost = _after_the_night()
		go(h, "mill")
		does(h, SetGuardCommand.new("m_pc", true, [open]))
		check(MillWork.off(h._sim).is_empty(), "the list comes: " + str(open))
		check(_step(h) != "mill_shut" and _step(h) != "mill_broken", "and the step is over: " + _step(h))
	var off: GameHost = _after_the_night()
	go(off, "mill")
	does(off, SetGuardCommand.new("m_pc", false, []))
	check(_step(off) != "mill_shut" and _step(off) != "mill_broken", "the firewall off: " + _step(off))


## A player let the saw house in and nobody said a word: Rolf was only heard by whoever happened to click him.
func test_rolf_hears_that_the_orders_are_back() -> void:
	for talks_first: bool in [true, false]:
		for off: bool in [false, true]:
			var h: GameHost = _after_the_night()
			go(h, "mill")
			if talks_first:
				h._sim.firm.note_seen("care_rolf_rest_stopped")
			does(h, SetGuardCommand.new("m_pc", not off, [] if off else [ORDERS]))
			equal(_step(h), "mill_tell", "somebody has to tell him")
			equal(_says(h, "say").contains("everything else gets in too"), off, "what it costs to switch it off: " + _says(h, "say"))
			equal(str(MillGuide.targets(_state(h), "mill_tell").get("who", "")), "rolf", "the tag hangs over him")
			equal(str(CareLines.opening(_state(h), "rolf", "").get("topic", "")), "rest_after", "and he has an answer")
			h._sim.firm.note_seen("care_rolf_rest_after")
			check(_step(h) != "mill_tell", "once: " + _step(h))


func test_nobody_is_told_what_nobody_missed() -> void:
	var h: GameHost = at("rest")
	go(h, "mill")
	does(h, InstallUpdateCommand.new("m_pc"))
	does(h, RestartPcCommand.new("m_pc"))
	does(h, SetGuardCommand.new("m_pc", true, [ORDERS]))
	check(_step(h) != "mill_tell", "it was opened before anybody was without orders: " + _step(h))


func test_the_wrong_port_leaves_the_step() -> void:
	var h: GameHost = _after_the_night()
	go(h, "mill")
	does(h, SetGuardCommand.new("m_pc", true, [SHARES]))
	equal(_step(h), "mill_shut", "TCP 445 is what copies come in on, and no list")


## A cable that is out as well is found first or afterwards, and neither hides the other for good.
func test_a_cable_out_as_well() -> void:
	var h: GameHost = _after_the_night()
	go(h, "mill")
	unplug(h, "m_pc/eth0")
	check(_step(h) in ["mill_loose", "mill_shut", "mill_broken", "mill_no_internet"], "something to do: " + _step(h))
	does(h, SetGuardCommand.new("m_pc", true, [ORDERS]))
	check(_step(h) in ["mill_loose", "mill_broken", "mill_no_internet"], "the cable is left: " + _step(h))


func test_the_screens_say_the_port() -> void:
	var words: Dictionary = OutWork.read_file("res://data/mill_orders.json")
	for key: String in ["kept_here", "tries_again"]:
		check(str(words[key]).contains("TCP %d" % MillGuide.ORDERS_PORT), key)
	var needs: Array = (OutWork.read_file("res://data/sites.json")["mill"]["needs"] as Array).filter(func(need: Dictionary) -> bool: return str(need["id"]) == MillWork.ORDERS)
	equal(int(needs[0]["port"]), MillGuide.ORDERS_PORT, "the same port as in the network")
