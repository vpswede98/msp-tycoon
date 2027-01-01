extends "res://tests/case_race.gd"
## The cables over the field: every way past the ditch and the way the cars come out, in every order, with and without the small switches, what is driven over and
## what is refused. Anything that works is right.

const LEGS: Array = [[HUT, VAN1, 0], [VAN2, "t_fin/1", 1], [VAN3, "t_kio/1", 1]]


func test_every_way_past() -> void:
	for past: Array in _every_way():
		var h: GameHost = race_at("field")
		for index: int in 3:
			lay(h, LEGS[index][0], LEGS[index][1], past[index], LEGS[index][2])
		short_ones(h)
		equal(race(h)["all"], true, "all of it works, %s" % [past])
		does(h, StartRaceCommand.new())
		var hits: Array = next(h)
		equal(hits.size(), past.count("open"), "what lies in the open is driven over, %s" % [past])
		equal(race(h)["all"], past.count("open") == 0, "and nothing else is, %s" % [past])
		for _mend: int in hits.size():
			equal(race_step(h), "race_mend", "he sees which, %s" % [past])
			does(h, MendRoadCommand.new(GuideRace.broken_road(race(h))))
		equal(race(h)["all"], true, "joined, with the ramp over it, %s" % [past])
		equal(next(h)[0]["type"], "race_heat", "and on it goes, %s" % [past])


func _every_way() -> Array:
	var out: Array = []
	for hut: String in ["pipe", "ramp", "open"]:
		for finish: String in ["pipe", "ramp", "open"]:
			for kiosk: String in ["pipe", "ramp", "open"]:
				out.append([hut, finish, kiosk])
	return out


## The three cables and the four short ones in every order of the cables, from either end. The advice leads on each time.
func test_every_order() -> void:
	for order: Array in [[0, 1, 2], [0, 2, 1], [1, 0, 2], [1, 2, 0], [2, 0, 1], [2, 1, 0]]:
		for turned: bool in [false, true]:
			for shorts_first: bool in [false, true]:
				var h: GameHost = race_at("field")
				if shorts_first:
					short_ones(h)
				for index: int in order:
					var before: String = race_step(h)
					check(before != "" and before != "race_look", "something to do: %s" % before)
					lay(h, LEGS[index][1 if turned else 0], LEGS[index][0 if turned else 1], "pipe", LEGS[index][2])
				if not shorts_first:
					short_ones(h)
				equal([race(h)["all"], race_step(h)], [true, "race_start"], "%s %s %s" % [order, turned, shorts_first])


## Whoever follows the steps gets there, and no step comes back once it is done.
func test_the_advice_leads_there() -> void:
	var does_it: Dictionary = {"race_hut": [HUT, VAN1, 0], "race_finish": [VAN2, "t_fin/1", 1], "race_kiosk": [VAN3, "t_kio/1", 1], "race_laptop": SHORTS[0], "race_sheet": SHORTS[1], "race_times": SHORTS[2], "race_cards": SHORTS[3]}
	var h: GameHost = race_at("field")
	var seen: Array = []
	for _step: int in 12:
		var now: String = race_step(h)
		if now == "race_start":
			break
		check(does_it.has(now) and not seen.has(now), "a new step each time: %s after %s" % [now, seen])
		seen.append(now)
		if not does_it.has(now):
			return
		var ends: Array = does_it[now]
		if ends.size() == 3:
			lay(h, ends[0], ends[1], "pipe", ends[2])
		else:
			does(h, ConnectCableCommand.new(ends[0], ends[1]))
	equal(seen.size(), 7, "three cables to lay and four to plug in: %s" % [seen])
	equal(race_step(h), "race_start", "and then they can start")


## One longer cable instead of a switch is right too.
func test_without_the_small_switches() -> void:
	var h: GameHost = race_at("field")
	lay(h, HUT, VAN1, "pipe", 0)
	lay(h, VAN2, "t_times/eth0", "pipe", 1)
	lay(h, VAN3, "t_cards/eth0", "ramp", 1)
	does(h, ConnectCableCommand.new("t_laptop/eth0", "t_van/4"))
	does(h, ConnectCableCommand.new("t_screen/eth0", "t_van/5"))
	equal([race(h)["all"], race_step(h)], [true, "race_start"], "it works")
	does(h, StartRaceCommand.new())
	for _beat: int in 3:
		next(h)
	var third: Array = next(h)
	equal([third[0]["type"], race(h)["state"], race(h)["loose"]], ["race_heat", "break", -1], "there is no ring that an end could close, so nothing stops")
	equal([race_step(h), (does(h, RaceTalkCommand.new("micke"))["lines"] as Array).size()], ["race_final", 1], "and Micke asks for nothing more")
	does(h, StartRaceCommand.new())
	var hit: Dictionary = next(h)[0]
	equal([hit["had_spare"], race_step(h)], [false, "race_mend"], "the one to the finish line is driven over, and it is the only one")
	does(h, MendRoadCommand.new(int(hit["road"])))
	equal(next(h)[0]["type"], "race_over", "joined, and won")


## With a switch in only one of the places his end goes where there is a hole.
func test_the_end_goes_where_there_is_a_hole() -> void:
	var h: GameHost = race_at("field")
	lay(h, HUT, VAN1, "pipe", 0)
	lay(h, VAN2, "t_times/eth0", "pipe", 1)
	lay(h, VAN3, "t_kio/1", "ramp", 1)
	for ends: Array in [SHORTS[0], SHORTS[1], SHORTS[3]]:
		does(h, ConnectCableCommand.new(ends[0], ends[1]))
	does(h, StartRaceCommand.new())
	for _beat: int in 4:
		next(h)
	var road: Dictionary = RaceRoads.of(h._sim, race(h)["loose"])
	equal([race(h)["state"], road["from"], road["to"]], ["storm", "kiosk", "caravan"], "between the kiosk and the caravan")


func test_the_kiosk_by_way_of_the_finish_line() -> void:
	var h: GameHost = race_at("field")
	lay(h, HUT, VAN1, "pipe", 0)
	lay(h, VAN2, "t_fin/1", "pipe", 1)
	lay(h, "t_fin/3", "t_kio/1", "plank", 1)
	short_ones(h)
	equal(race(h)["all"], true, "any way round")
	does(h, StartRaceCommand.new())
	for _beat: int in 4:
		next(h)
	equal(race(h)["state"], "storm", "and an end closes a ring there too")


func test_what_the_host_does_not_take() -> void:
	var h: GameHost = race_at("field")
	no(h, ConnectCableCommand.new(HUT, VAN1), "RACE_TOO_FAR")
	no(h, LayCableCommand.new(HUT, VAN1, "pipe", 20, 0), "RACE_TOO_SHORT")
	no(h, LayCableCommand.new(HUT, VAN1, "pipe", 101, 0), "RACE_DRUM_OUT")
	no(h, LayCableCommand.new(HUT, VAN1, "plank", 90, 0), "RACE_NO_WAY")
	no(h, LayCableCommand.new(HUT, VAN1, "", 90, 0), "RACE_NO_WAY")
	no(h, LayCableCommand.new(HUT, VAN1, "pipe", 90, 2), "RACE_NO_DRUM")
	for way: Array in [[1], [1, 5000], ["a", 2], range(700)]:
		no(h, LayCableCommand.new(HUT, VAN1, "pipe", 90, 0, way), "RACE_NO_WAY")
	no(h, LayCableCommand.new(HUT, "switch/1", "pipe", 90, 0), "UNKNOWN_PORT")
	no(h, LayCableCommand.new(HUT, "t_big/1", "pipe", 90, 0), "UNKNOWN_PORT")
	no(h, LayCableCommand.new(VAN1, VAN2, "", 5, 0), "SAME_DEVICE")
	lay(h, HUT, VAN1, "pipe", 0)
	no(h, LayCableCommand.new(VAN2, "t_kio/1", "pipe", 45, 0), "RACE_DRUM_OUT")
	no(h, LayCableCommand.new(VAN1, "t_kio/1", "pipe", 45, 1), "PORT_IN_USE")
	no(h, NextHeatCommand.new(), "RACE_NOT_YET")
	no(h, RaceSwitchCommand.new(true), "RACE_NOT_YET")
	no(h, MendRoadCommand.new(1), "RACE_NOTHING_TO_MEND")
	no(h, MendRoadCommand.new(7), "UNKNOWN_CABLE")
	no(h, RollUpCommand.new(7), "UNKNOWN_CABLE")
	no(h, LeaveRaceCommand.new(), "RACE_NOT_YET")
	no(h, RacePayCommand.new(), "RACE_NOT_YET")


## Pulled out, put in another hole, rolled up and laid again.
func test_changing_ones_mind() -> void:
	var h: GameHost = race_at("works")
	var road: Dictionary = race(h)["roads"][1]
	does(h, DisconnectCableCommand.new(int(road["cable"]), str(road["b"])))
	equal([race(h)["roads"].size(), race_step(h)], [3, "race_plug_back"], "it lies there with a plug out")
	no(h, ConnectCableCommand.new(str(road["a"]), "t_screen/eth0"), "PORT_IN_USE")
	no(h, PlugRoadCommand.new(int(road["id"]), "a", "t_van/8"), "RACE_PLUG_IN")
	no(h, PlugRoadCommand.new(int(road["id"]), "b", "t_kio/5"), "RACE_END_ELSEWHERE")
	no(h, ConnectCableCommand.new(str(road["a"]), "t_van/8"), "RACE_PLUG_THERE")
	does(h, PlugRoadCommand.new(int(road["id"]), "b", "t_fin/6"))
	equal(race(h)["all"], true, "another hole does as well")
	var left: int = int(race(h)["drums"][1])
	does(h, RollUpCommand.new(int(road["id"])))
	equal(int(race(h)["drums"][1]) - left, int(road["metres"]), "the metres are back on the drum")
	equal(race_step(h), "race_finish", "and it can be laid again")
	lay(h, "t_fin/1", VAN2, "pipe", 1)
	equal(race(h)["all"], true, "another way")


## A cable in the open can have the ramp put over it before anybody drives.
func test_the_ramp_in_time() -> void:
	var h: GameHost = race_at("field")
	lay(h, HUT, VAN1, "open", 0)
	does(h, MendRoadCommand.new(1))
	equal(race(h)["roads"][0]["past"], "ramp", "under the ramp")
	lay(h, VAN2, "t_fin/1", "pipe", 1)
	lay(h, VAN3, "t_kio/1", "ramp", 1)
	short_ones(h)
	does(h, StartRaceCommand.new())
	equal(next(h), [], "nothing is driven over")


## With the drum that was never used at the sawmill there is one, with all of it on.
func test_one_drum() -> void:
	var h: GameHost = race_at("told")
	h._sim.firm._orders.append({"id": 9100, "item": "drum", "name": "Outdoor network cable, 200 m", "price": 790, "state": "arrived", "arrive_day": 100, "return_until": 114, "site": "mill"})
	equal([race(h)["can_order"], race_step(h) == "race_order"], [false, false], "there is cable already")
	until_race(h)
	equal([race(h)["cable_from"], race(h)["drums"]], ["unused", [200]], "two hundred metres on one drum")
	does(h, GoToRaceCommand.new())
	for leg: Array in LEGS:
		lay(h, leg[0], leg[1], "pipe", 0)
	short_ones(h)
	equal(race(h)["all"], true, "which is enough")
