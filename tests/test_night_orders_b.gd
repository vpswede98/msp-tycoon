extends "res://tests/case_night_orders.gd"
## The other half of the combinations, with the plugs and the cable first, and every set of plugs.


func _init() -> void:
	backwards = true


## Whatever is plugged in: when the customers get in it is right, and else the advice leads there.
func test_any_set_of_plugs() -> void:
	var h: GameHost = woken()
	lit(h, ["radiator", "pc2"])
	var from: Dictionary = h.to_save()
	var good: int = 0
	for what: int in 1 << ALL.size():
		if h._sim.firm.night_call.state == NightCall.DONE:
			check(h.load_save(from), "loads")
		var night_now: NightCall = h._sim.firm.night_call
		for index: int in ALL.size():
			night_now.plugs[ALL[index]] = what & (1 << index) != 0
		var fits: bool = night_now.watts() <= night_now.capacity()
		night_now.running = fits
		night_now.tripped = not fits
		h._sim._night = {}
		var enough: bool = fits and ["fibre", "router5", "switch", "server"].all(func(thing: String) -> bool: return bool(night_now.plugs[thing]))
		equal((h._sim.who_is_in()["cut_off"] as Array).is_empty(), enough, "with %s" % [night_now.plugs])
		if enough:
			equal(step(h), "night_tell", "any set that works is fine")
			good += 1
		elif what % 7 == 0:
			to_morning(h, str(night(h)["plugs"]))
		if not failures.is_empty():
			return
	equal(good, 12, "that many sets work")
