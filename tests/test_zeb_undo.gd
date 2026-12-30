extends "res://tests/case_zeb.gd"
## Whatever Zeb has been told to move, he can be told to move back: every cable, every box and every room, at every customer.


func _links(h: GameHost) -> Array:
	var out: Array = ZebCall._lines(h._sim).map(func(cable: Dictionary) -> String:
		var ends: Array = [str(cable["a"]), str(cable["b"])]
		ends.sort()
		return "%s %s" % ends)
	out.sort()
	return out


## As the player points at it: a computer by itself, and a hole by its number.
func _named(id: String, port_id: String) -> String:
	var thing: String = ZebCall.thing_at(id, port_id)
	return thing if ZebCall.is_host(id, thing) else port_id


## Every cable that is missing is drawn once, from its loose end to where it was. What was not there comes out.
func _put_back(h: GameHost, before: Array) -> void:
	var id: String = str(call_of(h)["id"])
	for link: String in before:
		if not _links(h).has(link):
			h.submit(SuggestZebCommand.new("cable", _named(id, link.get_slice(" ", 0)), _named(id, link.get_slice(" ", 1)), true))
	for link: String in _links(h):
		if not before.has(link):
			h.submit(SuggestZebCommand.new("take_out", _named(id, link.get_slice(" ", 0)), "", true))


func _undo_all(h: GameHost, what: String) -> int:
	var before: Array = _links(h)
	var start: String = JSON.stringify(h.to_save())
	var tried: int = 0
	var bad: Array[String] = []
	for one: Dictionary in call_of(h)["can_suggest"]:
		var kind: String = str(one["kind"])
		if not kind in ["cable", "take_out", "box", "stand"]:
			continue
		for to: String in (one["to"] if not (one["to"] as Array).is_empty() else [""]):
			if kind == "box" and to == "bun_old" and h._sim.dev("bun_old").dead:
				continue  # nobody puts a dead box back
			h._sim.firm.clock = GameDate.minutes_of("12:00")  # or he goes home in the middle of it
			var reply: Dictionary = h.submit(SuggestZebCommand.new(kind, str(one["from"]), to, true))
			if kind == "box":
				h.submit(SuggestZebCommand.new("take_back", str(Zeb.info(str(call_of(h)["id"]))["brings"][one["from"]]), "", true))
			elif kind == "stand":
				var was: String = str(((JSON.parse_string(start) as Dictionary)["firm"]["zeb"]["call"]["told"] as Dictionary).get("stands:" + str(one["from"]), ""))
				if was != "":
					h.submit(SuggestZebCommand.new("stand", str(one["from"]), was, true))
			_put_back(h, before)
			tried += 1
			if _links(h) != before:
				bad.append("%s %s > %s (%s)" % [kind, one["from"], to, str(reply.get("text", "")).left(90)])
				h.load_save(JSON.parse_string(start) as Dictionary)
	check(bad.is_empty(), "%s, %d of %d can't be undone:\n        %s" % [what, bad.size(), tried, "\n        ".join(PackedStringArray(bad.slice(0, 12)))])
	return tried


func _at_all(id: String) -> void:
	var tried: int = 0
	for way: int in range(-1, (WAYS[id] as Array).size()):
		var h: GameHost = on_phone(id)
		var done: Array = [] if way < 0 else WAYS[id][way]
		if way < 0 and id == "two":
			done = (WAYS[id][0] as Array).slice(0, 3)
		look_around(h)
		for step: Array in done:
			tell(h, step)
		if way >= 0 and str(call_of(h).get("paper", false)) == "true":
			send(h)
		ask_all(h)
		tried += _undo_all(h, "%s, way %d" % [id, way])
	check(tried > 10, "%s: only %d were tried" % [id, tried])


func test_at_the_florist() -> void:
	_at_all("florist")


func test_at_the_driving_school() -> void:
	_at_all("driving")


func test_at_the_bowling_hall() -> void:
	_at_all("bowling")


func test_at_the_sewing_machines() -> void:
	_at_all("sewing")


func test_at_the_petrol_station_and_the_bakery() -> void:
	_at_all("two")


## As a player had it: the cable from the shoe counter ends in a box past the lanes. The hole it came from is right beside the computer.
func test_a_cable_that_ends_in_the_other_room() -> void:
	for taken: bool in [false, true]:
		var h: GameHost = on_phone("bowling")
		ask_all(h)
		tell(h, ["box", "s8", "b_kiosk"])
		tell(h, ["take_out", "b_desk", ""])
		h._sim.connect_cable("b_desk/eth0", "b_s8/5")
		if taken:
			tell(h, ["cable", "b_cam", "b_box/lan1"])
		var says: String = str(tell(h, ["cable", "b_desk", "b_box/lan1"])["text"])
		equal(h._sim.peer_of("b_desk/eth0"), "b_box/lan1", "it is back: " + says)
		check(says.contains("new one"), "and he says that he took another cable: " + says)
		equal(h._sim.peer_of("b_s8/5"), "", "nothing is left in the box past the lanes")
	# From the shoe counter to the kiosk there is still no cable that long.
	var far: GameHost = on_phone("bowling")
	ask_all(far)
	var no: String = str(far.submit(SuggestZebCommand.new("cable", "b_card", "b_box/lan1", true))["text"])
	equal(far._sim.peer_of("b_card/eth0"), "", "that is too far: " + no)
