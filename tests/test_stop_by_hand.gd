extends "res://tests/case_firm.gd"
## The parts and the move, done by the player: off, the work, on again, and what is in the way of
## each. The same stops without anybody's hands are in test_stops.gd.


func test_the_parts_tonight() -> void:
	var h: GameHost = _with_parts()
	does(h, PlanStopCommand.new(["mem2", "disk146"], "tonight", true, true))
	equal([_step(h), int(firm(h)["clock"])], ["fit_off", 1380], "they stay until 23:00")
	refused(h.submit(EndDayCommand.new(-1)), "STOP_OPEN", "nobody goes home from it")
	refused(h.submit(DoStopCommand.new()), "SERVER_RUNNING", "not while it runs")
	does(h, SetPowerCommand.new(false))
	equal(_step(h), "fit_in", "now the lid comes off")
	does(h, DoStopCommand.new())
	equal([_step(h), device(h, "server")["memory"]["total"], device(h, "server")["disk"]["total"]], ["fit_on", 2048, 146], "everything is in")
	refused(h.submit(CancelStopCommand.new()), "BEGUN", "it is too late to call it off")
	refused(h.submit(DoStopCommand.new()), "NOT_BY_HAND", "once is enough")
	refused(h.submit(EndDayCommand.new(-1)), "STOP_OPEN", "and it is still off")
	does(h, SetPowerCommand.new(true))
	var before: int = (firm(h)["stops"] as Array).size()
	equal([_step(h), firm(h)["stop"]["hands"]], ["stop_tonight", "started"], "it copies, and they go home")
	var reply: Dictionary = end_day(h)
	var done: Dictionary = event_of(reply, "stop_done")
	equal([done["what"], done["minutes"], done["back_at"]], [["mem2", "disk146"], 180, 120], "until two, as they were told")
	equal([firm(h)["stop"], (firm(h)["stops"] as Array).size()], [{}, before + 1], "over")


func test_the_parts_now() -> void:
	var h: GameHost = _with_parts()
	does(h, PlanStopCommand.new(["mem2"], "now", false, true))
	does(h, SetPowerCommand.new(false))
	does(h, SetPowerCommand.new(true))
	equal(_step(h), "fit_off", "switched on again before anything was done")
	does(h, CancelStopCommand.new())
	equal(_step(h), "full_fit", "called off, and it can be planned again")
	does(h, PlanStopCommand.new(["mem2"], "now", false, true))
	does(h, SetPowerCommand.new(false))
	does(h, DoStopCommand.new())
	var at: int = int(firm(h)["clock"])
	does(h, SetPowerCommand.new(true))
	var stop: Dictionary = firm(h)["stops"][-1]
	equal([stop["when"], stop["took"], stop["by_hand"], int(firm(h)["clock"]) - at], ["now", 20, true, 21], "twenty minutes")
	check((stop["minded"] as Array).has("micke"), "nobody had told him")
	equal(firm(h)["stop"], {}, "over")


## Many pull every cable before they open a server.
func test_the_parts_with_the_cable_out() -> void:
	for when: String in ["now", "tonight"]:
		var h: GameHost = _with_parts()
		var port: String = str(device(h, "server")["ports"]["eth0"]["peer"])
		does(h, PlanStopCommand.new(["mem2", "disk146"], when, true, true))
		does(h, SetPowerCommand.new(false))
		unplug(h, "server/eth0")
		does(h, DoStopCommand.new())
		equal([_step(h), Guide.targets(h.get_state())["to"]], ["fit_plug", [port]], when + ": the cable first")
		does(h, SetPowerCommand.new(true))
		equal(_step(h), "fit_plug", when + ": it runs, and nobody gets in")
		check(str(h.submit(EndDayCommand.new(-1))["text"]).contains("cable"), when + ": and that is what they hear")
		does(h, ConnectCableCommand.new("server/eth0", port))
		check(not _step(h) in ["fit_plug", "fit_on"], when + ": over, " + _step(h))
		check(bool(h.submit(EndDayCommand.new(-1))["ok"]), when + ": and they can go home")


## Called off at 23:00 and begun again "now": it is still night, and the night's copy fails as it would have.
func test_now_after_eleven_is_tonight() -> void:
	var h: GameHost = _with_parts()
	does(h, PlanStopCommand.new(["mem2"], "tonight", true, true))
	does(h, CancelStopCommand.new())
	does(h, PlanStopCommand.new(["mem2"], "now", true, true))
	equal(firm(h)["stop"]["when"], "tonight", "no way round the night")


## Another port that works is as good as the one it had.
func test_the_move_to_a_port_that_works() -> void:
	var h: GameHost = _with_shelf()
	does(h, PlanStopCommand.new(["move"], "now", true, true))
	does(h, SetPowerCommand.new(false))
	var was: String = str(device(h, "server")["ports"]["eth0"]["peer"])
	unplug(h, "server/eth0")
	does(h, DoStopCommand.new())
	does(h, SetPowerCommand.new(true))
	var other: String = ""
	for port: String in device(h, "router5" if was.begins_with("switch") else "switch")["ports"]:
		var id: String = ("router5/" if was.begins_with("switch") else "switch/") + port
		if port.begins_with("wan") or bool(device(h, id.get_slice("/", 0))["ports"][port]["link"]) or str(device(h, id.get_slice("/", 0))["ports"][port].get("peer", "")) != "":
			continue
		does(h, ConnectCableCommand.new("server/eth0", id))
		if _step(h) != "move_plug":
			other = id
			break
		unplug(h, "server/eth0")
	check(other != "", "a port on the other box ends it too")


func test_the_move_with_its_cable() -> void:
	var h: GameHost = _with_shelf()
	var port: String = str(device(h, "server")["ports"]["eth0"]["peer"])
	does(h, PlanStopCommand.new(["move"], "now", true, true))
	equal(_step(h), "move_off", "off first")
	does(h, SetPowerCommand.new(false))
	equal([_step(h), Guide.targets(h.get_state())["from"]], ["move_pull", ["server/eth0"]], "then the cable")
	refused(h.submit(DoStopCommand.new()), "CABLE_IN", "it hangs in its cable")
	unplug(h, "server/eth0")
	equal(_step(h), "move_lift", "nothing holds it")
	does(h, DoStopCommand.new())
	equal([device(h, "server")["place"], _step(h), Guide.targets(h.get_state())["to"]], ["shelf", "move_plug", [port]], "back in the port it had")
	var before: int = (firm(h)["stops"] as Array).size()
	does(h, SetPowerCommand.new(true))
	equal([_step(h), (firm(h)["stops"] as Array).size()], ["move_plug", before], "it runs, and nobody can reach it")
	does(h, ConnectCableCommand.new("server/eth0", port))
	equal([firm(h)["stop"], firm(h)["move"]["state"], firm(h)["stops"][-1]["took"]], [{}, "done", 30], "over, in the other order too")


## Whatever is half done is still half done after a break.
func test_a_break_in_the_middle() -> void:
	for left: int in 4:
		var h: GameHost = _with_parts()
		does(h, PlanStopCommand.new(["mem2", "disk146"], "tonight", true, true))
		var steps: Array[NetCommand] = [SetPowerCommand.new(false), DoStopCommand.new(), SetPowerCommand.new(true)]
		for i: int in left:
			does(h, steps[i])
		var again: GameHost = host()
		check(again.load_save(JSON.parse_string(JSON.stringify(h.to_save()))), "it loads after %d" % left)
		equal([_step(again), firm(again)["stop"]], [_step(h), firm(h)["stop"]], "the same step after %d" % left)
	var moved: GameHost = _with_shelf()
	does(moved, PlanStopCommand.new(["move"], "now", true, true))
	does(moved, SetPowerCommand.new(false))
	unplug(moved, "server/eth0")
	does(moved, DoStopCommand.new())
	var back: GameHost = host()
	check(back.load_save(JSON.parse_string(JSON.stringify(moved.to_save()))), "and on the shelf")
	equal(_step(back), "move_plug", "with the cable out")


func test_the_network_is_not_done_that_way() -> void:
	var h: GameHost = _with_parts()
	refused(h.submit(PlanStopCommand.new(["network"], "now", true, true)), "BAD_WHAT", "that is another job", "what")


## A host whose early steps are done, so that the guide follows the firm.
func _guided(stage: String) -> GameHost:
	var saved: Dictionary = at(stage).to_save()
	saved["jobs"] = [true, true, true]
	saved["firm"]["online"] = [true, true, true, true]
	(saved["firm"]["seen"] as Array).append("mail_reply_15")
	var h: GameHost = host()
	check(h.load_save(saved), "loads")
	return h


func _with_parts() -> GameHost:
	var h: GameHost = _guided("tomas")
	until_asked(h, "ingegerd")
	does(h, NoteSeenCommand.new("mail_ingegerd"))
	does(h, NoteSeenCommand.new("letter_ingegerd"))
	does(h, AnswerCustomerCommand.new("ingegerd"))
	for item: String in ["mem2", "disk146"]:
		does(h, OrderItemCommand.new(item))
	end_day(h, int(firm(h)["orders"][-1]["arrive_day"]))
	return h


func _with_shelf() -> GameHost:
	var h: GameHost = _guided("ingegerd")
	rest(h)
	does(h, NoteSeenCommand.new("tyre_note"))
	does(h, PlaceDeviceCommand.new(int(does(h, OrderItemCommand.new("shelf"))["order_id"])))
	return h


func _step(h: GameHost) -> String:
	return Guide.step(h.get_state())
