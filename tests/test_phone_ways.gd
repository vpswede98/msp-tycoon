extends "res://tests/case_phone.gd"
## Every answer, and none, to each of the calls, forty times over for each way the night can begin: whatever is said the night ends, nothing is said that
## has a hole in it, and the weekend is over. On its own because it takes long: the other tests of that weekend are in test_phone_week.gd.


func test_every_way_through_ends_for_the_homes() -> void:
	_every_way("homes", false)


func test_every_way_through_ends_for_the_homes_with_the_letter_read() -> void:
	_every_way("homes", true)


func test_every_way_through_ends_for_the_shop() -> void:
	_every_way("shop", false)


func test_every_way_through_ends_for_the_shop_with_the_letter_read() -> void:
	_every_way("shop", true)


func _every_way(first: String, reads: bool) -> void:
	var start: String = JSON.stringify(night(first, "malin", reads).to_save())
	for draw: int in 40:
		var h: GameHost = host()
		check(h.load_save(JSON.parse_string(start) as Dictionary), "it loads")
		var dice := RandomNumberGenerator.new()
		dice.seed = draw
		var way: PackedStringArray = []
		var steps: int = 0
		while PhoneNight.is_on(h._sim.firm) and steps < 120:
			steps += 1
			var can: Array = []
			for line: String in PhoneNight.lines(h._sim):
				can.append(PhoneSayCommand.new(line))
			for what: String in PhoneNight.DOES:
				var one := PhoneNightCommand.new(what)
				if bool(one.validate(h._sim)["ok"]):
					can.append(one)
			if can.is_empty():
				can.append(EndDayCommand.new())
			var command: NetCommand = can[dice.randi() % can.size()]
			way.append(str(command.to_dict().values()[-1]))
			var before: int = h._sim.firm.clock
			var reply: Dictionary = h.submit(command)
			if not bool(reply["ok"]) or (PhoneNight.is_on(h._sim.firm) and h._sim.firm.clock < before):
				check(false, "%s %s: %s" % [first, way, reply])
				break
			for said: Dictionary in reply.get("says", []):
				if str(said["text"]).contains("{") or str(said["text"]) == "":
					check(false, "a whole sentence: %s" % [said])
			if draw % 8 == 0 and PhoneNight.is_on(h._sim.firm):
				var again: GameHost = host()
				if not again.load_save(JSON.parse_string(JSON.stringify(h.to_save())) as Dictionary):
					check(false, "a save in the middle: %s" % [way])
					break
				h = again
			if steps == 119:
				does(h, EndDayCommand.new())
		check(not PhoneNight.is_on(h._sim.firm) and h._sim.firm.day >= PhoneWeek.monday(h._sim.firm), "%s %d ends, on the Monday or later: %s" % [first, draw, way])
