extends "res://tests/case_race.gd"
## From the storm to the evening there is an order for everything: which cable is pulled out, whether it lies there or is rolled up, which switch stands in the
## caravan, whether both cables are in when the car comes, and what else is pulled out afterwards. From every one of them Jocke's advice leads to the end of
## the final: never to a cable that closes a ring, never twice to the same place, and never to a plug that is nowhere.

const MOST_STEPS := 14
## At the storm: which of the four cables is pulled (the hut is 0, Bengan's is 3), and whether it is rolled up as well. His own nobody may roll up.
const PULLED: Array = [[1, false], [1, true], [2, false], [2, true], [3, false]]
## Before the final: as it is, with the switch from the car and one cable, with it and both, or both on the small one, which goes round.
const BREAKS: PackedStringArray = ["plain", "big", "both", "small_both"]
## There are 16 ways into the final, since a cable that is rolled up can't be the second one. When the car has been over one cable, 13 of them have two cables left in
## and 3, those with both in the switch from the car, have three. Each goes on as it is, or with any one of those pulled out: 13 x 3 + 3 x 4.
const ORDERS := 51
## Which cable in a ring is pulled out when he asks for one of them.
var turn: int = 0


func test_every_order_leads_to_the_evening() -> void:
	var tried: int = 0
	for pulled: Array in PULLED:
		for at_break: String in BREAKS:
			for also: int in range(-1, 4):
				if _goes(pulled, at_break, also, "pipe"):
					tried += 1
	equal(tried, ORDERS, "as many orders as the game has")


## The other ways past where the cars come out: round behind them, where the car in the final never gets, so that another cable is driven over, or none.
func test_with_the_cables_another_way() -> void:
	for pulled: Array in PULLED:
		for at_break: String in ["plain", "both"]:
			for round_there: String in ["finish", "kiosk", "all"]:
				_goes(pulled, at_break, -1, round_there)


## Both the cable from the hut and one in the ring are out. The hut comes first: with the other one in first it could go round again.
func test_the_hut_as_well() -> void:
	for index: int in [1, 2, 3]:
		var h: GameHost = race_at("storm")
		var roads: Array = race(h)["roads"]
		does(h, PlugRoadCommand.new(int(roads[0]["id"]), "b", ""))
		does(h, PlugRoadCommand.new(int(roads[index]["id"]), "b", ""))
		equal(race_step(h), "race_plug_back", "the one from the hut, %d" % index)
		equal(GuideRace.loose_plug(race(h))["road"], roads[0]["id"], "and no other, %d" % index)
		_follow_to(h, RaceDay.BREAK, "the hut and %d" % index)


## The one that was found by reading, word for word: ours to the finish line lies with a plug out, Bengan's is in, and the car takes the one from the hut.
func test_the_hut_is_driven_over() -> void:
	var h: GameHost = _at_break([1, false])
	does(h, StartRaceCommand.new())
	next(h)
	equal(RaceRoads.of(h._sim, int(race(h)["crushed"]))["from"], "hut", "the one from the hut")
	equal(race_step(h), "race_mend", "it has to be joined, and the other one would close the ring")
	does(h, MendRoadCommand.new(GuideRace.broken_road(race(h))))
	equal([race(h)["all"], race_step(h)], [true, "race_last"], "and on it goes")


## Nothing lies there that could be a second way, so he asks for none.
func test_no_second_cable_to_ask_for() -> void:
	for pulled: Array in [[1, true], [2, true]]:
		var h: GameHost = _at_break(pulled)
		equal(race_step(h), "race_final", "it is rolled up, %s" % [pulled])


## Both on the small switch in the break, and pulled out again: any of the three, and he goes on from there.
func test_any_cable_in_the_ring() -> void:
	for which: int in 3:
		turn = which
		_goes([3, false], "small_both", -1, "pipe")
	turn = 0


# ---------------------------------------------------------------------------

## One order, to the end of it. False when the game does not have it.
func _goes(pulled: Array, at_break: String, also: int, past: String) -> bool:
	var label: String = "%s, %s, then %d, %s" % [pulled, at_break, also, past]
	if at_break in ["both", "small_both"] and bool(pulled[1]):
		return false                       # there is only one left
	var h: GameHost = _at_break(pulled, past)
	if at_break in ["big", "both"]:
		does(h, RaceSwitchCommand.new(true))
	if at_break in ["both", "small_both"]:
		var plug: Dictionary = GuideRace.second_way(race(h))
		does(h, PlugRoadCommand.new(int(plug["road"]), str(plug["end"]), _free(h, str(plug["spot"]))))
	if at_break == "small_both":
		equal(race_step(h), "race_twice", label + ": it goes round")
		_do_step(h, "race_twice", label)
	check(bool(race(h)["all"]), label + ": they can start")
	does(h, StartRaceCommand.new())
	next(h)
	if also >= 0:
		var roads: Array = (race(h)["roads"] as Array).filter(func(road: Dictionary) -> bool: return int(road["cable"]) >= 0)
		if also >= roads.size():
			return false
		does(h, PlugRoadCommand.new(int(roads[also]["id"]), "b", ""))
	_follow_to(h, RaceDay.EVENING, label)
	return true


## The break, after that cable was pulled out in the storm. `past`: "pipe" for the usual ways, or whose cable goes round behind the cars.
func _at_break(pulled: Array, past: String = "pipe") -> GameHost:
	var h: GameHost
	if past == "pipe":
		h = race_at("storm")
	else:
		h = race_at("field")
		lay(h, HUT, VAN1, "round" if past == "all" else "pipe", 0)
		lay(h, VAN2, "t_fin/1", "round" if past in ["all", "finish"] else "pipe", 1)
		lay(h, VAN3, "t_kio/1", "round" if past in ["all", "kiosk"] else "ramp", 1)
		short_ones(h)
		does(h, StartRaceCommand.new())
		to_race_storm(h)
	var id: int = int(race(h)["roads"][int(pulled[0])]["id"])
	if bool(pulled[1]):
		does(h, RollUpCommand.new(id))
	else:
		does(h, PlugRoadCommand.new(id, "b", ""))
	equal(race(h)["state"], RaceDay.MENDED, "one of them out is enough, %s" % [pulled])
	next(h)
	equal(race(h)["state"], RaceDay.BREAK, "the break, %s" % [pulled])
	return h


## Does what he says until the day has come that far.
func _follow_to(h: GameHost, state: String, label: String) -> void:
	var been: Array[String] = []
	var said: Array[String] = []
	for _step: int in MOST_STEPS:
		if str(race(h)["state"]) == state:
			return
		var now: String = _as_it_is(h)
		if been.has(now):
			check(false, "%s: in a circle: %s" % [label, said])
			return
		been.append(now)
		var step: String = race_step(h)
		said.append(step)
		if not _do_step(h, step, label):
			return
	check(false, "%s: it never ends: %s" % [label, said])


func _as_it_is(h: GameHost) -> String:
	var its: Dictionary = race(h)
	return JSON.stringify([its["state"], its["beat"], its["big_in"], (its["roads"] as Array).map(func(road: Dictionary) -> Array: return [road["id"], road["a"], road["b"], road["broken"]])])


func _do_step(h: GameHost, step: String, label: String) -> bool:
	var its: Dictionary = race(h)
	var said: Dictionary = GuideRace.values(h.get_state(), step)
	match step:
		"race_mend":
			check(str(said["race_from"]) != "" and str(said["race_to"]) != "", label + ": he says which is flat")
			does(h, MendRoadCommand.new(GuideRace.broken_road(its)))
			equal(race(h)["ring"], [], label + ": joined, and nothing goes round")
		"race_plug_back", "race_stopped", "race_spare":
			var plug: Dictionary = GuideRace.plug_of_step(its, step)
			check(not plug.is_empty() and str(said["race_spot"]) != "" and str(said["race_from"]) != "", "%s: %s says where: %s" % [label, step, said])
			if plug.is_empty():
				return false
			does(h, PlugRoadCommand.new(int(plug["road"]), str(plug["end"]), _free(h, str(plug["spot"]))))
			equal(race(h)["ring"], [], "%s: %s, and nothing goes round" % [label, step])
		"race_twice", "race_storm_known":
			var round_there: Array = (its["roads"] as Array).filter(func(road: Dictionary) -> bool: return (its["ring"] as Array).has(road["a"]) and (its["ring"] as Array).has(road["b"]))
			does(h, PlugRoadCommand.new(int(round_there[turn % round_there.size()]["id"]), "b", ""))
		"race_both":
			does(h, RaceSwitchCommand.new(true))
		"race_final":
			does(h, StartRaceCommand.new())
		"race_again", "race_last":
			next(h)
		_:
			check(false, "%s: \"%s\" leads nowhere here: %s" % [label, step, its["roads"]])
			return false
	return true


## A free hole in the switch, or in the router, that stands there.
func _free(h: GameHost, spot: String) -> String:
	for id: String in ["t_router", RaceDay.VAN, RaceDay.BIG, RaceDay.FINISH, RaceDay.KIOSK]:
		if not h._sim.is_present(id):
			continue
		for name: String in h._sim.dev(id).port_order:
			var port: String = id + "/" + name
			if name != "wan" and RaceRoads.spot_of(h._sim, port) == spot and not h._sim.port_in_use(port) and RaceRoads.with_plug(h._sim, port).is_empty():
				return port
	return ""
