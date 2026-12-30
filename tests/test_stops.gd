extends "res://tests/case_firm.gd"
## Parts, the shelf and the stops they are put in with, and who minds.


func _written(h: GameHost) -> GameHost:
	until_asked(h, "ingegerd")
	return h


func _ordered(h: GameHost, items: Array) -> void:
	for item: String in items:
		does(h, OrderItemCommand.new(item))


func test_only_for_sale_when_somebody_needs_it() -> void:
	var h: GameHost = at("tomas")
	refused(h.submit(OrderItemCommand.new("mem2")), "NOT_WANTED", "memory too early", "item")
	_written(h)
	refused(h.submit(OrderItemCommand.new("shelf")), "NOT_WANTED", "a shelf too early", "item")
	var id: int = int(does(h, OrderItemCommand.new("mem2"))["order_id"])
	refused(h.submit(OrderItemCommand.new("mem2")), "ALREADY_OWNED", "twice", "item")
	refused(h.submit(PlaceDeviceCommand.new(id)), "NOT_ARRIVED", "unpacking tomorrow's box")
	equal(firm(h)["next"]["text"], "the memory from Datorhallen arrives, the month is added up", "the calendar")
	equal(event_of(end_day(h, int(firm(h)["next"]["day"])), "arrived")["item"], "mem2", "it comes")
	refused(h.submit(PlaceDeviceCommand.new(id)), "GOES_INSIDE", "memory on the bench")
	var money: int = int(firm(h)["money"])
	does(h, ReturnItemCommand.new(id))
	equal(firm(h)["money"], money + 350, "a box that was not opened goes back")
	does(h, OrderItemCommand.new("mem2"))


## Who minded is a list of names. Anything else in a save is refused, and not found out about later.
func test_names_in_a_save_are_text() -> void:
	var h: GameHost = at("tomas")
	var good: Dictionary = {"day": 10, "what": ["mem2"], "when": "now", "told": true, "minded": ["tomas"], "late_told": ["zeb"], "minutes": 30}
	for key: String in ["minded", "late_told"]:
		for wrong: Variant in [[7], [null], [{}], [["tomas"]], ["tomas", 1.5]]:
			var save: Dictionary = h.to_save()
			var stop: Dictionary = good.duplicate(true)
			save["firm"]["stops"] = [stop]
			check(host().load_save(save), "names are taken")
			stop[key] = wrong
			equal(host().load_save(save), false, "%s with %s" % [key, wrong])


func test_refusals() -> void:
	refused(host().submit(PlanStopCommand.new(["mem2"], "now", true)), "SERVER_NOT_HERE", "no server")
	var h: GameHost = _written(at("tomas"))
	refused(h.submit(PlanStopCommand.new([], "now", true)), "BAD_WHAT", "nothing", "what")
	refused(h.submit(PlanStopCommand.new(["mem2"], "later", true)), "BAD_WHEN", "another time", "when")
	refused(h.submit(PlanStopCommand.new(["r5"], "now", true)), "BAD_WHAT", "a router", "what")
	refused(h.submit(PlanStopCommand.new(["mem2", "mem2"], "now", true)), "BAD_WHAT", "the same twice", "what")
	refused(h.submit(PlanStopCommand.new(["mem2", "move"], "now", true)), "BAD_WHAT", "a part and the move", "what")
	refused(h.submit(PlanStopCommand.new(["move"], "now", true)), "NO_SHELF", "nowhere to move to", "what")
	refused(h.submit(PlanStopCommand.new(["mem2"], "now", true)), "NOT_HERE", "never ordered", "what")
	refused(h.submit(CancelStopCommand.new()), "NO_STOP", "calling off nothing")
	_ordered(h, ["mem2"])
	refused(h.submit(PlanStopCommand.new(["mem2"], "tonight", true)), "NOT_ARRIVED", "not here yet", "what")
	delivered(h)
	refused(h.submit(PlanStopCommand.new(["mem2", "disk146"], "now", true)), "NOT_HERE", "one of two", "what")
	does(h, PlanStopCommand.new(["mem2"], "tonight", true))
	refused(h.submit(PlanStopCommand.new(["mem2"], "now", true)), "STOP_PLANNED", "one is planned")
	refused(h.submit(ReturnItemCommand.new(int((firm(h)["orders"] as Array)[-1]["id"]))), "STOP_PLANNED", "sending back what tonight needs")
	does(h, CancelStopCommand.new())
	equal(firm(h)["stop"], {}, "called off")
	does(h, PlanStopCommand.new(["mem2"], "now", true))
	refused(h.submit(PlanStopCommand.new(["mem2"], "now", true)), "ALREADY_FITTED", "again", "what")
	refused(h.submit(ReturnItemCommand.new(int((firm(h)["orders"] as Array)[-1]["id"]))), "NO_RETURN", "sending back what is fitted")


func test_what_the_parts_give() -> void:
	var h: GameHost = _written(at("tomas"))
	_ordered(h, ["mem2", "disk146"])
	delivered(h)
	var before: Array = device(h, "server")["machines"]
	var reply: Dictionary = does(h, PlanStopCommand.new(["disk146"], "now", true))
	var day: int = int(firm(h)["day"])
	equal(reply["events"], [{"type": "stop_done", "day": day, "what": ["disk146"], "when": "now", "told": true, "minutes": 180,
			"planned": 180, "took": 180, "back_at": 970 + 180, "late_told": []}], "three hours, and nobody minds")
	equal(reply["stop"], {"day": day, "what": ["disk146"], "when": "now", "told": true, "minded": [], "late_told": [], "minutes": 180,
			"planned": 180, "took": 180, "back_at": 970 + 180, "minded_at": 970 + 180}, "the stop")
	equal(firm(h)["clock"], 970 + 180, "and the evening is three hours older")
	var server_now: Dictionary = device(h, "server")
	equal([server_now["disk"]["total"], server_now["disk"]["free"], server_now["memory"]["total"], server_now["parts"]], [146, 73, 1024, ["disk146"]], "disk")
	refused(h.submit(CreateMachineCommand.new("i", 128, 15, "barkbat", HOME["ingegerd"], "255.255.255.0", "192.168.1.1", "ingegerd")), "NOT_ENOUGH_MEMORY", "that is only half of it", "memory")
	equal(does(h, PlanStopCommand.new(["mem2"], "now", true))["events"][0]["minutes"], 20, "twenty minutes")
	server_now = device(h, "server")
	equal([server_now["memory"]["total"], server_now["memory"]["free"], server_now["power"], server_now["place"]], [2048, 1088, true, "tyres"], "memory")
	equal(server_now["machines"], before, "every machine as it was")
	equal((firm(h)["stops"] as Array).size(), 3, "two stops, after the one for the switch and the router")


func test_who_minds() -> void:
	var h: GameHost = _written(at("tomas"))
	_ordered(h, ["mem2", "disk146"])
	delivered(h)
	var now: Dictionary = does(h, PlanStopCommand.new(["mem2"], "now", false))
	equal(types(now), ["stop_done", "minded", "minded"], "in the middle of the day")
	equal(now["stop"]["minded"], ["micke", "zeb"], "Micke, and Zeb's friends")
	var tonight: Dictionary = does(h, PlanStopCommand.new(["disk146"], "tonight", false))
	equal([tonight["stop"], tonight["events"]], [{"what": ["disk146"], "when": "tonight", "told": false}, []], "planned, nothing done")
	equal(firm(h)["next"], {"day": int(firm(h)["day"]) + 1, "text": "the server is stopped tonight"}, "the calendar")
	equal([device(h, "server")["disk"]["total"], person(h, "tomas")["free_months"]], [73, 0], "not yet")
	var reply: Dictionary = end_day(h)
	var evening: int = int(firm(h)["day"]) - 1
	equal(event_of(reply, "minded"), {"type": "minded", "day": evening, "customer": "tomas", "when": "tonight"}, "Tomas's copy failed")
	equal([device(h, "server")["disk"]["total"], person(h, "tomas")["free_months"], firm(h)["stop"], troubles(h)], [146, 1, {}, {}], "done, and a month free")
	equal((firm(h)["stops"] as Array)[-1], {"day": evening, "what": ["disk146"], "when": "tonight", "told": false, "minded": ["tomas"], "late_told": [], "minutes": 180,
			"planned": 180, "took": 180, "back_at": 120, "minded_at": -1}, "written down")
	var free: Dictionary = {}
	while free.is_empty() and int(firm(h)["day"]) < evening + 70:
		free = event_of(end_day(h), "free_month")
	equal([free["customer"], person(h, "tomas")["free_months"]], ["tomas", 0], "one month, and then it is used up")


func test_only_customers_mind() -> void:
	var h: GameHost = at("gittan")
	equal(h.get_state()["firm"]["stops"], [], "no stops")
	var c := Customers.new()
	equal(c.mind("now") + c.mind("tonight"), [] as Array[String], "nobody uses it yet")


func test_the_note_the_shelf_and_the_move() -> void:
	var h: GameHost = at("ingegerd")
	var paid: int = int(firm(h)["day"])
	var noted: int = GameDate.working_day_from(paid + 4)
	equal([firm(h)["move"], firm(h)["next"]["day"]], [{"state": "none", "day": noted}, noted], "four days after Ingegerd paid, when the shop is open")
	equal(event_of(skip(h), "note"), {"type": "note", "day": noted}, "the note is there")
	equal(firm(h)["move"], {"state": "note", "day": noted}, "in the state")
	var id: int = int(does(h, OrderItemCommand.new("shelf"))["order_id"])
	equal([Guide.bought(h.get_state(), ["shelf"])["state"], Guide.bought(h.get_state(), ["shelf"])["arrive_day"]], ["arrived", noted], "here the same evening")
	refused(h.submit(PlanStopCommand.new(["move"], "now", true)), "NO_SHELF", "still in its box", "what")
	equal(does(h, PlaceDeviceCommand.new(id))["device_id"], "shelf", "up it goes")
	equal(firm(h)["move"], {"state": "shelf_up", "day": noted}, "on the wall")
	refused(h.submit(PlaceDeviceCommand.new(id)), "ALREADY_PLACED", "twice")
	refused(h.submit(ReturnItemCommand.new(id)), "NO_RETURN", "screws and all")
	does(h, PlanStopCommand.new(["move"], "now", true))
	var there: Dictionary = device(h, "server")
	equal([there["place"], there["power"], there["ports"]["eth0"]["link"], firm(h)["move"]], ["shelf", true, true, {"state": "done", "day": noted}], "moved, cable and all")
	equal((firm(h)["stops"] as Array)[-1]["minutes"], 30, "half an hour, as planned")
	refused(h.submit(PlanStopCommand.new(["move"], "now", true)), "ALREADY_MOVED", "again", "what")
	end_day(h)
	equal(troubles(h), {}, "everyone gets in as before")


## [what, when, told] and then [planned, took, back at, who minds]. Tomas copies at 02:00.
func test_each_kind_of_stop() -> void:
	var parts: Dictionary = _written(at("tomas")).to_save()
	var loaded: GameHost = host()
	loaded.load_save(parts)
	_ordered(loaded, ["mem2", "disk146"])
	delivered(loaded)
	parts = loaded.to_save()
	var wall: GameHost = at("ingegerd")
	skip(wall)
	var shelf: int = int(does(wall, OrderItemCommand.new("shelf"))["order_id"])
	does(wall, PlaceDeviceCommand.new(shelf))
	var move: Dictionary = wall.to_save()
	for line: Array in [
			[parts, ["mem2"], "tonight", 20, 20, "23:20", []], [parts, ["disk146"], "tonight", 180, 180, "02:00", ["tomas"]],
			[parts, ["mem2", "disk146"], "tonight", 180, 180, "02:00", ["tomas"]], [parts, ["mem2"], "now", 20, 20, "16:30", ["micke", "zeb"]],
			[move, ["move"], "tonight", 30, 280, "03:40", ["tomas"]], [move, ["move"], "now", 30, 30, "16:49", ["micke", "zeb"]]]:
		for told: bool in [true, false]:
			var h: GameHost = host()
			h.load_save(line[0])
			var label: String = "%s %s, told %s" % [line[1], line[2], told]
			var free: int = int(person(h, "tomas")["free_months"])
			var reply: Dictionary = does(h, PlanStopCommand.new(line[1], line[2], told))
			if line[2] == "tonight":
				reply = end_day(h)
			var stop: Dictionary = (firm(h)["stops"] as Array)[-1]
			var minds: Array = [] if told else line[6]
			equal([stop["planned"], stop["took"], GameDate.time_text(int(stop["back_at"])), stop["minded"]], [line[3], line[4], line[5], minds], label)
			var late: Array = ["tomas"] if told and line[4] > line[3] else []
			equal(stop["late_told"], late, label + ": who had been told and lost by it all the same")
			var event: Dictionary = event_of(reply, "stop_done")
			equal([event["planned"], event["took"], event["back_at"]], [stop["planned"], stop["took"], stop["back_at"]], label + ": the event says the same")
			equal(int(person(h, "tomas")["free_months"]) - free, 1 if minds.has("tomas") else 0, label + ": his month")


func test_the_network_at_night() -> void:
	var c := Customers.new()
	var f := Firm.new()
	equal([f.stop_minutes(["network"], "tonight"), f.stop_minutes(["network"], "now")], [{"planned": 30, "took": 30}, {"planned": 30, "took": 30}], "half an hour")
	c.come_to("reached", "tomas", 1)
	c.clock = 0
	equal([c.who_minds("tonight", 1380, 1410), c.who_minds("tonight", 1380, 1559), c.who_minds("tonight", 1380, 1560)],
			[[] as Array[String], [] as Array[String], ["tomas"] as Array[String]], "it hits nobody before two")
