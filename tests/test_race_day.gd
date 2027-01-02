extends "res://tests/case_race.gd"
## The rules of race day: when it comes, what is bought for it, the course of the day, the storm, the spare road, the evening and the Monday, for a yes and for a no.
## The ways over the field are in tests/test_race_roads.gd, and saves in tests/test_race_saves.gd.


func test_off() -> void:
	race_opened()
	RaceDay.forced = 0
	var h: GameHost = host()
	check(h.load_save(SaveFile.migrate(old_save())), "loads")
	RaceDay.told(h._sim, true)
	check(not firm(h).has("race") and not (h.to_save()["firm"] as Dictionary).has("race"), "nothing of it in the state or in a save")
	RaceDay.forced = 1
	Rings.forced = 0
	check(not RaceDay.is_open(), "and without rings there is no race")


func test_yes() -> void:
	var h: GameHost = race_at("told")
	equal([race(h)["state"], race(h)["date"]], ["told", "Saturday 18 April"], "the Saturday Micke said")
	equal(race_step(h), "race_order", "there is cable to order")
	no(h, GoToRaceCommand.new(), "RACE_NOT_TODAY")
	no(h, GoCommand.new("track"), "UNKNOWN_PLACE")
	does(h, OrderItemCommand.new("race_drums"))
	check(race_step(h) != "race_order", "and then nothing more to buy: " + race_step(h))
	equal(race(h)["can_order"], false, "once is enough")
	var notes: Dictionary = CalendarSheet.notes_of(firm(h))
	check(Array(notes.get(GameDate.day_of(2009, 4, 18), [])).has("Micke's race"), "the Saturday is marked in the calendar: %s" % str(notes))
	check(notes.values().any(func(words: PackedStringArray) -> bool: return "two drums of cable come" in " / ".join(words) and not "comes" in " / ".join(words)), "two drums come: %s" % str(notes))
	until_race(h)
	equal([firm(h)["date"]["text"], int(firm(h)["clock"]), h._sim.place], ["Saturday 18 April", 7 * 60 + 5, "garage"], "it begins early, in the garage")
	equal(race_step(h), "race_go", "and there is only one thing to do")
	equal([race(h)["cable_from"], race(h)["drums"]], ["order", [100, 100]], "with the two drums")
	equal(race(h)["kr"], 1900, "what the club has")


func test_no_is_an_answer() -> void:
	race_opened()
	var h: GameHost = again(_told_save())
	RaceDay.told(h._sim, false)
	equal(race(h)["state"], "no", "no")
	RaceDay.told(h._sim, true)
	equal(race(h)["state"], "no", "and it is asked once")
	check(race_step(h) != "race_order", "nothing to buy")
	home_until(h, GameDate.day_of(2009, 4, 20))
	equal(RaceTalk.mail(h.get_state()).get("id", ""), "race_without_us", "they drove without us, and Micke tells how it went")


func _told_save() -> String:
	var h: GameHost = race_at("told")
	h._sim.firm.race.reset()
	return JSON.stringify(h.to_save())


func home_until(h: GameHost, day: int) -> void:
	for _day: int in 40:
		if int(firm(h)["day"]) >= day:
			return
		does(h, EndDayCommand.new())


func test_nobody_orders() -> void:
	var h: GameHost = race_at("told")
	var days: Array = []
	while str(race(h)["state"]) == "told" and days.size() < 20:
		does(h, EndDayCommand.new())
		days.append(firm(h)["date"]["text"])
	check(days.size() > 1, "the calendar brings the player back in time to order: %s" % [days])
	equal([race(h)["state"], race(h)["cable_from"], race(h)["kr"]], ["ready", "micke", 1010], "Micke has bought it, and the club has that much less")


func test_stays_at_home() -> void:
	var h: GameHost = race_at("ready")
	does(h, EndDayCommand.new())
	equal(race(h)["state"], "no", "nobody came")
	check(not h._sim.known.has("track") and not h._sim.has_device("t_van"), "and the field is gone")
	check(again(JSON.stringify(h.to_save()))._sim.firm.race.state == "no", "that loads")


func test_the_morning_one_step_at_a_time() -> void:
	var h: GameHost = race_at("ready")
	does(h, GoToRaceCommand.new())
	equal(race_step(h), "race_meet", "Micke first")
	does(h, RaceTalkCommand.new("micke"))
	equal(race_step(h), "race_hut", "then the hut")
	no(h, StartRaceCommand.new(), "RACE_NOT_WORKING")
	no(h, EndDayCommand.new(), "RACE_NOT_HOME")
	no(h, GoCommand.new("garage"), "RACE_NOT_HOME")
	var steps: Array = []
	lay(h, HUT, VAN1, "pipe", 0)
	steps.append(race_step(h))
	lay(h, VAN2, "t_fin/1", "pipe", 1)
	lay(h, VAN3, "t_kio/1", "ramp", 1)
	for ends: Array in SHORTS:
		does(h, ConnectCableCommand.new(ends[0], ends[1]))
		steps.append(race_step(h))
	equal(steps, ["race_laptop", "race_times", "race_times", "race_cards", "race_start"], "what is missing, in the order it is needed")


func test_the_heats_and_the_storm() -> void:
	var h: GameHost = race_at("heats")
	equal(next(h), [], "they come out, and nothing lies in their way")
	equal([next(h)[0]["no"], next(h)[0]["no"]], [1, 2], "two heats")
	var came: Array = next(h)
	equal(came[0]["type"], "race_storm", "and in the third it stops")
	check((came[0]["ports"] as Array).size() >= 6, "on all three switches: %s" % [came])
	equal(race(h)["works"].values(), [false, false, false, false], "nothing answers")
	equal([race(h)["roads"].size(), RaceRoads.of(h._sim, race(h)["loose"])["by"]], [4, "bengan"], "there are four cables, and one of them is his")
	equal(race_step(h), "race_storm", "nobody says what it is")
	equal(str(ping(h, "t_laptop", "192.168.1.1")["code"]), "LOOP", "a ping says so")
	equal(race_step(h), "race_storm_known", "and after that it is known")
	no(h, NextHeatCommand.new(), "RACE_NOT_YET")
	no(h, StartRaceCommand.new(), "RACE_NOT_YET")
	no(h, RollUpCommand.new(race(h)["loose"]), "RACE_LEAVE_IT")


func test_any_of_them_mends_it() -> void:
	for index: int in 4:
		for end: String in ["a", "b", "both"]:
			var h: GameHost = race_at("storm")
			var road: Dictionary = race(h)["roads"][index]
			does(h, DisconnectCableCommand.new(int(road["cable"]), "" if end == "both" else str(road[end])))
			var is_needed: bool = index == 0  # the one from the hut is not in the ring, so that alone helps nobody
			equal(str(race(h)["state"]), "storm" if is_needed else "mended", "road %d, %s" % [index, end])
			if not is_needed:
				equal(race_step(h), "race_again", "and they drive again")
				var told: Dictionary = GuideRace.values(h.get_state(), "race_again")
				equal([told["race_from"], told["race_to"]], ["the finish line", "the kiosk"], "and it is Zeb's cable that is told about, whichever was pulled out")
				equal(next(h)[0]["no"], 3, "the third heat")
				equal(race(h)["state"], "break", "and then the break")


func test_both_roads_and_the_final() -> void:
	var h: GameHost = race_at("break")
	equal(race_step(h), "race_both", "Micke asks for both")
	does(h, RaceSwitchCommand.new(true))
	equal([race(h)["big"], race(h)["all"]], ["s24v", true], "Jocke's own, and everything still works")
	equal(race_step(h), "race_spare", "now the other one can go back")
	equal(GuideRace.values(h.get_state(), "race_spare")["race_spot"], "the kiosk", "and he says where its plug lies, also when it is the one Bengan found")
	does(h, PlugRoadCommand.new(race(h)["loose"], "b", "t_kio/8"))
	equal([race(h)["all"], (race(h)["waits"] as Array).size()], [true, 1], "one lamp waits")
	equal(race_step(h), "race_final", "and that is all")
	does(h, StartRaceCommand.new())
	var hit: Dictionary = next(h)[0]
	equal([hit["type"], hit["had_spare"], race(h)["all"], (race(h)["waits"] as Array).size()], ["race_crushed", true, true, 0], "one road is gone, and the clock goes on")
	equal(does(h, RaceTalkCommand.new("zeb"))["lines"], RaceTalk.people()["zeb"]["says"]["spared"], "Zeb crosses out number three")
	equal(next(h)[0]["type"], "race_over", "it is won")
	equal(race(h)["state"], "evening", "and then it is evening")


func test_one_road_and_the_final() -> void:
	var h: GameHost = race_at("final")
	var hit: Dictionary = next(h)[0]
	equal([hit["had_spare"], hit["lamp"], race(h)["all"]], [false, "", false], "the clock stops, and nobody says that it did not")
	equal(race_step(h), "race_stopped", "and there is another cable")
	var said: Dictionary = GuideRace.values(h.get_state(), "race_stopped")
	equal([said["race_from"], said["race_to"], said["race_spot"]], ["the caravan", "the finish line", "the kiosk"], "the one that is flat, and where the other one's plug lies")
	equal(said["race_gone"], "the clock has stopped", "and what that means, in words for people")
	no(h, NextHeatCommand.new(), "RACE_NOT_WORKING")
	does(h, PlugRoadCommand.new(race(h)["loose"], "b", "t_kio/7"))
	equal(race(h)["all"], true, "it goes on")
	equal(next(h)[0]["type"], "race_over", "and is won")
	# Or the one that was driven over is joined again.
	h = race_at("final")
	next(h)
	does(h, MendRoadCommand.new(race(h)["crushed"]))
	equal([race(h)["all"], next(h)[0]["type"]], [true, "race_over"], "that works too")


## The switch from Gävle, as it came: with a line in its settings that nobody has read.
func test_the_line_from_november() -> void:
	var h: GameHost = _with_k24(false)
	does(h, RaceSwitchCommand.new(true))
	equal([race(h)["big"], race(h)["all"]], ["k24", true], "everything works with one road")
	does(h, PlugRoadCommand.new(race(h)["loose"], "b", "t_kio/8"))
	equal([(race(h)["ring"] as Array).is_empty(), race(h)["all"]], [false, false], "and with two it goes round once more")
	equal(race_step(h), "race_twice", "he says why, as far as he knows")
	does(h, PlugRoadCommand.new(race(h)["loose"], "b", ""))
	equal(race(h)["all"], true, "one road is enough")
	equal(race_step(h), "race_final", "and nobody asks for the same again")
	does(h, RaceSwitchCommand.new(false))
	equal(race_step(h), "race_final", "not with the small one back either")


func test_the_one_that_was_emptied() -> void:
	var h: GameHost = _with_k24(true)
	does(h, RaceSwitchCommand.new(true))
	does(h, PlugRoadCommand.new(race(h)["loose"], "b", "t_kio/8"))
	equal([race(h)["big"], race(h)["all"], (race(h)["waits"] as Array).size()], ["k24", true, 1], "it shuts one of them")


func _with_k24(emptied: bool) -> GameHost:
	var h: GameHost = race_at("mended")
	Auction.forced = 1
	h._sim.firm.auction.owns_lots = ["21"]
	Auction.put_out(h._sim)
	if emptied:
		var ours: NetworkSim.SimDevice = h._sim.dev(Auction.K24)
		Sites.take_settings(h._sim, ours, Console.blank(ours))
		ours.kept = Sites.settings(ours)
		ours.locked = false
	next(h)
	return h


func test_the_small_one_back() -> void:
	var h: GameHost = race_at("break")
	var before: Dictionary = race(h).duplicate(true)
	does(h, RaceSwitchCommand.new(true))
	no(h, RaceSwitchCommand.new(true), "RACE_SWITCH_IN")
	does(h, RaceSwitchCommand.new(false))
	no(h, RaceSwitchCommand.new(false), "RACE_SWITCH_OUT")
	equal([race(h)["all"], race(h)["waits"], (race(h)["roads"] as Array).size()], [true, [], (before["roads"] as Array).size()], "as it was")


func test_the_evening() -> void:
	var h: GameHost = race_at("evening")
	equal(race_step(h), "race_roll", "there is cable to roll up")
	equal([GuideRace.values(h.get_state(), "race_roll")["race_left"], GuideRace.values(h.get_state(), "race_roll")["race_kr"]], ["four cables", "1 900"], "how much is left to do and to get")
	no(h, LayCableCommand.new(HUT, VAN1, "pipe", 90, 0), "RACE_IS_OVER")
	var money: int = int(firm(h)["money"])
	var out: Array = race(h)["roads"]
	for road: Dictionary in out:
		does(h, RollUpCommand.new(int(road["id"])))
	equal(race_step(h), "race_pay", "then Lasse")
	does(h, RacePayCommand.new())
	no(h, RacePayCommand.new(), "RACE_PAID")
	equal(int(firm(h)["money"]) - money, 1900, "all of it")
	equal(race_step(h), "race_home", "and home")
	does(h, LeaveRaceCommand.new())
	equal([h._sim.place, race(h)["state"], h._sim.has_device("t_van")], ["garage", "over", false], "the field is empty")
	home_until(h, GameDate.day_of(2009, 4, 20))
	equal(RaceTalk.mail(h.get_state()).get("id", ""), "race_monday", "one winner")


## In the final one of the cables is driven over while the other waits, or it is the waiting one itself. Zeb says which, and only when it was so.
func test_what_became_of_the_yellow_lamp() -> void:
	var seen: Array = []
	for finish_first: bool in [true, false]:
		var h: GameHost = race_at("field")
		lay(h, HUT, VAN1, "pipe", 0)
		lay(h, VAN2 if finish_first else VAN3, "t_fin/1", "pipe", 1)
		lay(h, VAN3 if finish_first else VAN2, "t_kio/1", "ramp", 1)
		short_ones(h)
		does(h, StartRaceCommand.new())
		to_race_storm(h)
		to_race_mended(h)
		next(h)
		does(h, RaceSwitchCommand.new(true))
		does(h, PlugRoadCommand.new(race(h)["loose"], "b", "t_kio/8"))
		var waits: String = str((race(h)["waits"] as Array)[0])
		does(h, StartRaceCommand.new())
		var hit: Dictionary = next(h)[0]
		var road: Dictionary = RaceRoads.of(h._sim, int(hit["road"]))
		equal(hit["lamp"], "dark" if waits in [road["a"], road["b"]] else "turned", "%s waited, and the one from %s to %s was driven over" % [waits, road["from"], road["to"]])
		check(str(RaceDay.words()["play"]["calls"]["lamp_" + str(hit["lamp"])]) != "", "and there is a line for it")
		seen.append(hit["lamp"])
	seen.sort()
	equal(seen, ["dark", "turned"], "both can happen")


## The club has less when Micke had to buy the cable, and Lasse says why before he counts.
func test_lasse_says_what_the_cable_was() -> void:
	var h: GameHost = race_at("evening")
	equal((does(h, RaceTalkCommand.new("lasse"))["lines"] as Array).size(), 2, "nothing of it when we brought the cable")
	h = race_at("evening")
	h._sim.firm.race.cable_from = RaceDay.MICKE
	var line: String = str(does(h, RaceTalkCommand.new("lasse"))["lines"][0])
	for sum: String in ["1 010", "1 900", "890"]:
		check(line.contains(sum), "%s in: %s" % [sum, line])
	var money: int = int(firm(h)["money"])
	does(h, RacePayCommand.new())
	equal(int(firm(h)["money"]) - money, 1010, "and that is what he pays")
	check(JSON.stringify(h.to_save()["firm"]).contains("less 890 kr for the cable"), "it is in the cash book too")


## Whoever drives home at once is paid too, and Zeb rolls it up.
func test_home_at_once() -> void:
	var h: GameHost = race_at("evening")
	var money: int = int(firm(h)["money"])
	does(h, LeaveRaceCommand.new())
	equal(int(firm(h)["money"]) - money, 1900, "Lasse forgets nobody")
	check(host().load_save(h.to_save()), "and that loads")


func test_everybody_has_something_to_say() -> void:
	for stage: String in ["field", "works", "heats", "storm", "mended", "break", "final", "evening"]:
		var h: GameHost = race_at(stage)
		for who: String in RaceTalk.people():
			check(not (does(h, RaceTalkCommand.new(who))["lines"] as Array).is_empty(), "%s, %s" % [who, stage])
	no(race_at("field"), RaceTalkCommand.new("eva"), "UNKNOWN_PERSON")
	no(race_at("ready"), RaceTalkCommand.new("micke"), "RACE_NOT_THERE")


## The lamp of the second cable to the garage's switch.
func test_the_yellow_lamp_is_told_once() -> void:
	var h: GameHost = race_at("told")
	does(h, OrderItemCommand.new("race_drums"))
	if GuideRace.yellow_port(h.get_state()) == "":
		return
	equal(GuideRace.step(h.get_state()), "race_yellow", "he says what it is")
	var home: Dictionary = firm(h)["rest"]
	check(bool(home["idle"]), "and it keeps nobody there")
	does(h, NoteSeenCommand.new(GuideRace.YELLOW))
	equal(GuideRace.step(h.get_state()), "", "once")
