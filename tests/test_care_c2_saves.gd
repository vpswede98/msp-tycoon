extends "res://tests/case_care_c2.gd"
## Saved and loaded in the middle of it: the same state, the same save, and the same end as without it.


func _at_the_start() -> GameHost:
	var h: GameHost = at("night")
	h._sim.dev("k_treat").patch = 1
	h._sim.dev("k_treat").guard = {"on": false, "open": []}
	care_of(h).evenings = "night"
	settled(h)
	return h


## The whole night, saved and loaded at each of these points, or at none.
func _play(points: Array) -> GameHost:
	var h: GameHost = _at_the_start()
	go(h, "garage")
	end_day(h)
	if points.has("rang"):
		h = reloaded(h)
	drive_there(h)
	if points.has("there"):
		h = reloaded(h)
	hold(h)
	h._sim.firm.clock = 1520
	h._sim.after_command("ping")
	if points.has("01:20"):
		equal(GameDate.time_text(h._sim.firm.clock), "01:20", "after midnight")
		h = reloaded(h)
	h._sim.firm.clock = 1570
	h._sim.after_command("ping")
	for id: String in ["k_rec", "k_treat"]:
		if h._sim.dev(id).ill:
			does(h, WipePcCommand.new(id))
	if points.has("clean"):
		h = reloaded(h)
	var best: Dictionary = {}
	for one: Dictionary in c(h)["night"]["nights"]:
		if bool(one["good"]) and (best.is_empty() or int(one["night"]) > int(best["night"])):
			best = one
	check(not best.is_empty(), "there is something to put back")
	does(h, PutBackCommand.new("k_rec", int(best["copy_id"]), int(best["night"])))
	equal(night(h)["state"], NightGuest.OVER, "it is over")
	if points.has("over"):
		h = reloaded(h)
	end_day(h)
	return h


func test_the_five_points() -> void:
	var straight: Dictionary = _play([]).to_save()
	for points: Array in [["rang"], ["there"], ["01:20"], ["clean"], ["over"], ["rang", "there", "01:20", "clean", "over"]]:
		var saved: Dictionary = _play(points).to_save()
		for key: String in ["night", "copies", "done", "stage", "said"]:
			equal(JSON.stringify(saved["firm"]["care"][key]), JSON.stringify(straight["firm"]["care"][key]), "%s: %s" % [str(points), key])
		equal([saved["firm"]["day"], saved["firm"]["money"]], [straight["firm"]["day"], straight["firm"]["money"]], "%s: the day and the money" % str(points))


func test_each_evening_loads() -> void:
	for evening: String in LATER:
		reloaded(at(evening))


func test_a_plan_is_kept() -> void:
	var h: GameHost = at("rest")
	does(h, PlanUpdatesCommand.new(["mill", "ours"], h._sim.firm.day + 2, "12:00"))
	h = reloaded(h)
	equal(c(h)["plan"], {"sites": ["mill", "ours"], "day": h._sim.firm.day + 2, "at": "12:00"}, "the plan")


func test_a_night_that_cannot_be() -> void:
	var h: GameHost = _at_the_start()
	called_out(h)
	var saved: Dictionary = JSON.parse_string(JSON.stringify(h.to_save()))
	check(host().load_save(saved.duplicate(true)), "as it is it loads")
	for one: Array in [["state", "asleep"], ["state", ""], ["off", ["pc1"]], ["records", "gone"], ["cables", [["k_rec/eth0"]]], ["outcome", "well"], ["had", [3]], ["from_copy", [1]]]:
		var bad: Dictionary = saved.duplicate(true)
		bad["firm"]["care"]["night"][one[0]] = one[1]
		check(not host().load_save(bad), "%s is %s" % [one[0], str(one[1])])


func test_what_it_was_once_loads_when_it_is_switched_off() -> void:
	var h: GameHost = _at_the_start()
	called_out(h)
	var saved: String = JSON.stringify(h.to_save())
	Care.forced_c2 = 0
	var after: GameHost = host()
	check(after.load_save(JSON.parse_string(saved) as Dictionary), "it loads")
	equal(JSON.stringify(after.to_save()), saved, "with nothing lost")
