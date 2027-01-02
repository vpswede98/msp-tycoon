extends "res://tests/case_home_day.gd"
## The day at Sippbacken in a save: every point of it is the same after loading, what could not have come to be is refused, and a save without it has nothing of it.


## One host at each point worth saving: before, at the door, in the middle, with somebody on a ladder, shown, home in between, and over.
func _points() -> Dictionary:
	var out: Dictionary = {"morning": morning("malin"), "there": there("malin", [])}
	var h: GameHost = there("malin")
	moment(h, "call_alarm")
	works(h, "box", "shelf")
	works(h, "through", "floor")
	works(h, "air", "low")
	out["middle"] = h
	h = there("dragan", ["length"])
	works(h, "switch", "over")
	does(h, HomeAskCommand.new("air", "radio"))
	works(h, "lift", "line")
	out["ladder"] = h
	h = there("nobody", EVERYTHING, ["password"])
	works(h, "box", "office")
	does(h, LeaveHomeCommand.new())
	out["waiting"] = h
	h = _done()
	out["shown"] = h
	h = _done()
	does(h, LeaveHomeCommand.new())
	out["over"] = h
	return out


func _done() -> GameHost:
	var h: GameHost = there("kent_ove", EVERYTHING, ["lift"])
	moment(h, "call_alarm")
	for pair: Array in [["box", "shelf"], ["through", "pipe"], ["switch", "shelf"], ["alarm", "line"], ["lift", "line"], ["air", "high"]]:
		works(h, pair[0], pair[1])
	plain(h, true)
	check(bool(moment(h, "show")["done"]), "it is done")
	return h


func test_every_point_is_saved() -> void:
	var points: Dictionary = _points()
	for point: String in points:
		var h: GameHost = points[point]
		var again: GameHost = reloaded(h)
		same(again.get_state(), h.get_state(), point)
		equal(JSON.stringify(again.to_save()), JSON.stringify(h.to_save()), point + ": the same save once more")
		if HomeDay.is_there(h._sim.firm) and point != "shown":
			works(again, "wait", "sit")
			works(h, "wait", "sit")
			same(again.get_state(), h.get_state(), point + ", half an hour later")


func _spoiled(h: GameHost, change: Callable, label: String) -> void:
	var data: Dictionary = JSON.parse_string(JSON.stringify(h.to_save()))
	change.call(data)
	check(not host().load_save(data), label + " is refused")


func test_spoiled_ones_are_refused() -> void:
	var h: GameHost = there("malin")
	moment(h, "call_alarm")
	works(h, "box", "shelf")
	works(h, "through", "pipe")
	check(host().load_save(JSON.parse_string(JSON.stringify(h.to_save()))), "as it is, it loads")
	var values: Dictionary = {"stage": "gone", "day": 3, "nth": 3, "missed": -1, "with": "stellan", "found": {"moon": "looked"}, "looked": ["moon"], "cable": "blue", "at": {"box": "shelf"}, "runs": [], "alarm": "off", "line": "old", "low": [1],
			"own": {"what": "air", "how": "moon", "left": 2, "late": []}, "floor": [720], "coffee": 9, "lost": [{"id": "moon", "halves": 1, "nth": 1}], "log": [{"id": 3}], "took": -1, "left": [4], "billed": -2}
	for key: String in values:
		_spoiled(h, func(data: Dictionary) -> void: data["firm"]["spring"]["day_one"][key] = values[key], key)
	_spoiled(h, func(data: Dictionary) -> void: data["firm"]["spring"]["day_one"].erase("lost"), "one with something missing")
	_spoiled(h, func(data: Dictionary) -> void: data["firm"]["spring"]["day_one"] = "yes", "a word")
	_spoiled(h, func(data: Dictionary) -> void: data["firm"]["spring"].erase("day_one"), "a player in a place nobody knows of")
	_spoiled(h, func(data: Dictionary) -> void: data["firm"]["spring"]["stage"] = "shop", "a day before anybody was chosen")
	_spoiled(h, func(data: Dictionary) -> void: data["place"]["at"] = "garage", "somebody in two places")
	_spoiled(h, func(data: Dictionary) -> void: data["firm"]["spring"]["day_one"]["at"]["switch"] = "over", "a switch that is still in its box")


## January up to the last answer has nothing of the day in it, and neither has a home that never came.
func test_there_is_nothing_of_it_before_it_comes() -> void:
	var h: GameHost = on("over")
	check(not (h.to_save()["firm"]["spring"] as Dictionary).has("day_one") and not (its(h) as Dictionary).has("day_one"), "nothing in the save or the state")
	check(not (h.get_state()["place"]["known"] as Array).has("sippbacken"), "nor on the map")


## In a save where the paper for the homes has been written, somebody has been told that the first of them is done.
func test_it_does_not_come_after_the_paper() -> void:
	var h: GameHost = on("over")
	StandardRun.begin(h._sim, true)
	equal([HomeDay.waiting(h._sim.firm), HomeDay.is_awaited(h._sim.firm)], [[], false], "nobody waits for it")
	for _day: int in 10:
		does(h, EndDayCommand.new(h._sim.firm.day + 1))
	check(not HomeDay.is_on(h._sim.firm), "and it never comes")
	reloaded(h)


## The other way round the paper waits until the first home has been done.
func test_the_paper_waits_for_it() -> void:
	Standard.forced = 1
	var h: GameHost = on("over")
	check(HomeDay.is_awaited(h._sim.firm), "it is ahead")
	until_morning(h)
	check(not h._sim.firm.standard.is_on(), "nobody has written any paper")
	does(h, VisitHomeCommand.new())
	does(h, LeaveHomeCommand.new())
	does(h, EndDayCommand.new())
	does(h, VisitHomeCommand.new())
	does(h, LeaveHomeCommand.new())
	does(h, EndDayCommand.new())
	while not h._sim.firm.standard.is_on() and h._sim.firm.day < GameDate.day_of(2009, 2, 16):
		does(h, EndDayCommand.new())
	check(h._sim.firm.standard.is_on(), "and then it is written")
	check(Standard.works(h._sim, "sippbacken"), "from a home that works")
	reloaded(h)
	Standard.forced = -1
