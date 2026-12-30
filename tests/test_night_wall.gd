extends "res://tests/case_night.gd"
## The strip's own plug is still in the wall the first time the generator feeds it. The current goes out
## on the street, the generator stops, and that plug has to come out. Whatever comes first, once. Who pulls it in
## time is in test_night_spared.gd.


func _outside() -> GameHost:
	var h: GameHost = woken()
	does(h, NightDoorCommand.new())
	does(h, RollGeneratorCommand.new())
	return h


func _wall(h: GameHost) -> Array:
	var now: Dictionary = night(h)
	return [now["wall"], now["surged"], now["running"], now["tripped"], now["worked"], now["call_due"]]


func _how(reply: Dictionary) -> Array:
	return [reply["tripped"], reply["surge"], reply["surge_again"]]


func _after(h: GameHost, label: String) -> void:
	equal(_wall(h), [true, true, false, false, false, false], label + ": it stopped, and nobody was in")
	equal([step(h), Guide.targets(h.get_state())], ["night_wall", {"kind": "thing", "thing": "wall_plug"}], label + ": the plug in the wall")
	h = again(h, label + ", after the flash")
	var path: Array[String] = to_morning(h, label)
	equal([path[0], path.count("night_wall"), path.slice(-3)], ["night_wall", 1, ["night_start", "night_tell", "night_home"]], label + ": and then as before")


func test_the_lead_first_and_then_the_cord() -> void:
	var h: GameHost = _outside()
	var money: int = int(firm(h)["money"])
	for thing: String in ["radiator", "pc2"]:
		plug(h, thing, false)
	equal(_wall(h), [true, false, false, false, false, false], "it is in the wall from the start")
	does(h, GeneratorLeadCommand.new(1))
	equal(step(h), "night_start", "the step is the one it was")
	equal(_how(does(h, StartGeneratorCommand.new())), [false, true, false], "the cord")
	equal([firm(h)["money"], cut_off(h).size()], [money, 5], "it costs nothing")
	_after(h, "the cord last")


func test_the_cord_first_and_then_the_lead() -> void:
	var h: GameHost = _outside()
	for thing: String in ["radiator", "pc2"]:
		plug(h, thing, false)
	equal(_how(does(h, StartGeneratorCommand.new())), [false, false, false], "it runs with nothing on it")
	equal(_how(does(h, GeneratorLeadCommand.new(2))), [false, true, false], "the lead")
	_after(h, "the lead last")


func test_too_much_first() -> void:
	var h: GameHost = _outside()
	does(h, GeneratorLeadCommand.new(1))
	equal(_how(does(h, StartGeneratorCommand.new())), [true, false, false], "too much is what stops it, as before")
	equal([_wall(h), step(h)], [[true, false, false, true, false, false], "night_plugs"], "and the plugs are the step")
	for thing: String in ["radiator", "pc2"]:
		plug(h, thing, false)
	equal(_how(does(h, StartGeneratorCommand.new())), [false, true, false], "with little enough")
	_after(h, "too much first")


func test_started_again_with_the_plug_in() -> void:
	var h: GameHost = _outside()
	for thing: String in ["radiator", "pc2"]:
		plug(h, thing, false)
	does(h, GeneratorLeadCommand.new(1))
	does(h, StartGeneratorCommand.new())
	for time: int in 3:
		equal([_how(does(h, StartGeneratorCommand.new())), step(h)], [[false, true, true], "night_wall"], "it only stops")
	does(h, GeneratorLeadCommand.new(0))
	equal(_how(does(h, StartGeneratorCommand.new())), [false, false, false], "without the lead it runs")
	equal(step(h), "night_wall", "the plug before the lead")
	equal(_how(does(h, GeneratorLeadCommand.new(1))), [false, true, true], "or it stops at the lead")
	plug(h, "radiator", true)
	equal(step(h), "night_wall", "the plug before the plugs")
	equal(_how(does(h, StartGeneratorCommand.new())), [true, false, false], "too much is still too much")
	does(h, WallPlugCommand.new(false))
	equal(step(h), "night_plugs", "and then the rest")
	to_morning(h, "again and again")


func test_put_back() -> void:
	var h: GameHost = woken()
	lit(h)
	equal(_wall(h), [false, true, true, false, true, false], "it runs")
	equal(_how(does(h, WallPlugCommand.new(true))), [false, true, true], "back in while it runs")
	equal([step(h), night(h)["why"], night(h)["call_due"]], ["night_wall", NightCall.WALL, true], "and Micke has seen it go")
	does(h, WallPlugCommand.new(false))
	does(h, StartGeneratorCommand.new())
	does(h, StopGeneratorCommand.new())
	equal(_how(does(h, WallPlugCommand.new(true))), [false, false, false], "back in while it is still")
	equal([step(h), night(h)["why"]], ["night_wall", NightCall.STOPPED], "it was switched off before that")
	to_morning(h, "put back")
	equal([night(h)["wall"], night(h)["surged"]], [true, false], "in the morning it is where it was")


func test_every_order() -> void:
	var save: Dictionary = _outside().to_save()
	var parts: Array = ["lead", "start", "radiator", "pc2", "wall", "again"]
	for what: int in 720:
		var h: GameHost = host()
		h.load_save(save)
		var left: Array = parts.duplicate()
		var order: Array = []
		var number: int = what
		var flashes: int = 0
		var done: Dictionary = {}
		var runs: bool = false
		while not left.is_empty():
			var part: String = left.pop_at(number % left.size())
			number /= left.size() + 1
			order.append(part)
			var command: NetCommand = {"lead": GeneratorLeadCommand.new(1), "start": StartGeneratorCommand.new(), "again": StartGeneratorCommand.new(),
					"radiator": PlugCommand.new("radiator", false), "pc2": PlugCommand.new("pc2", false), "wall": WallPlugCommand.new(false)}[part]
			var reply: Dictionary = h.submit(command)
			# What should have come of it, worked out here and not asked of the game: 721 watts are too much, 531 are not.
			done["start" if part == "again" else part] = true
			runs = runs or part in ["start", "again"]
			var goes_wrong: bool = false
			if runs and done.has("lead"):
				var too_much: bool = not (done.has("radiator") and done.has("pc2"))
				goes_wrong = not too_much and not done.has("wall")
				runs = not too_much and not goes_wrong
			if part == "wall":
				equal(reply["ok"], true, "%s: the plug can be pulled whenever that is" % [order])
			if bool(reply["ok"]):
				equal(bool(reply["surge"]), goes_wrong, "%s: it feeds the street exactly when the plug is in" % [order])
				flashes += int(bool(reply["surge"]) and not bool(reply["surge_again"]))
		var state: Dictionary = h.get_state()
		var path: Array[String] = []
		while state["firm"]["night"]["state"] == "on" and path.size() < 20:
			path.append(Guide.step(state))
			var had: bool = bool(state["firm"]["night"]["surged"])
			follow(h, state)
			state = h.get_state()
			check(had or not bool(state["firm"]["night"]["surged"]), "%s: the plug is out, so nothing happens on the way home" % [order])
		equal([state["firm"]["night"]["state"], flashes <= 1, path.has("night_wall")], ["done", true, false], "%s: it leads home, and it flashes once at the most: %s" % [order, path])
		if not failures.is_empty():
			return


## A file from before the plug counted: whoever has had the generator running does not get the flash later, and nobody has fallen.
func test_older_files() -> void:
	var cases: Dictionary = {"before it ran": [true, false], "it runs": [false, false], "too much": [false, false]}
	for label: String in cases:
		var h: GameHost = _outside()
		does(h, GeneratorLeadCommand.new(1))
		if label == "too much":
			does(h, StartGeneratorCommand.new())
		elif label == "it runs":
			h = woken()
			lit(h)
		var old: Dictionary = h.to_save()
		old["firm"]["night"].erase("wall")
		old["firm"]["night"].erase("surged")
		var read: GameHost = host()
		check(read.load_save(JSON.parse_string(JSON.stringify(old)) as Dictionary), label + ": loads")
		equal([night(read)["wall"], night(read)["surged"]], cases[label], label)
		var path: Array[String] = to_morning(read, label)
		equal(path.count("night_wall"), int(label == "before it ran"), "%s: %s" % [label, path])
	for name: String in ["v5_night", "v5_night_villa"]:
		var h: GameHost = host()
		check(h.load_save(SaveFile.migrate(_file(name))), name + ": loads")
		check(not bool(night(h)["surged"]), name + ": nobody has fallen")
	var over: GameHost = woken()
	lit(over)
	to_morning(over, "over")
	var file: Dictionary = over.to_save()
	file["firm"]["night"].erase("wall")
	file["firm"]["night"].erase("surged")
	var after: GameHost = host()
	check(after.load_save(JSON.parse_string(JSON.stringify(file)) as Dictionary), "a night that is over loads")
	equal(after.get_state(), over.get_state(), "and is as it was")


func test_what_cannot_be_used() -> void:
	var h: GameHost = woken()
	lit(h)
	var good: Dictionary = h.to_save()
	for change: Dictionary in [{"wall": 1}, {"surged": "no"}, {"wall": true}, {"wall": true, "surged": false}, {"surged": 0}, {"wall": null}]:
		var broken: Dictionary = good.duplicate(true)
		(broken["firm"]["night"] as Dictionary).merge(change, true)
		check(not host().load_save(broken), "%s is not taken" % change)
	check(host().load_save(good), "the good one is")
