extends "res://tests/case_auction.gd"
## Base for the tests of race day. race_at("told"), "ready", "field", "laid", "works", "heats", "storm", "mended", "break", "final", "evening" and "over" give a host at that point,
## played there through the host from a real save (tests/saves/v7_nobody.json) with race day switched on. Micke's call belongs to another evening, so here
## RaceDay.told() is what stands for it, on the first evening in April.
##
## At "laid" the three cables lie there the way Jocke says, and at "works" the four things are plugged in as well.

const RACE_STAGES: PackedStringArray = ["told", "ready", "field", "laid", "works", "heats", "storm", "mended", "break", "final", "evening", "over"]
const HUT := "t_router/lan1"
const VAN1 := "t_van/1"
const VAN2 := "t_van/2"
const VAN3 := "t_van/3"
const SHORTS: Array = [["t_laptop/eth0", "t_van/4"], ["t_screen/eth0", "t_van/5"], ["t_times/eth0", "t_fin/2"], ["t_cards/eth0", "t_kio/2"]]


## The race and nothing else of that spring: two letters, the homes and the antennas have tests of their own, and would stand before it on the card.
func race_opened() -> void:
	auction_opened()
	Auction.forced = 0
	SpringJob.forced = 0
	Standard.forced = 0
	Roofs.forced = 0
	Rings.forced = 1
	RaceDay.forced = 1


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		for one: GDScript in [Rings, RaceDay, Auction, Console, Care, SpringJob, Standard, Roofs]:
			one.forced = -1


func race_at(stage: String) -> GameHost:
	race_opened()
	var key: String = "race_" + stage
	if not _kept.has(key):
		var h: GameHost
		if stage == "told":
			h = host()
			check(h.load_save(SaveFile.migrate(old_save())), "the old save loads")
			until_april(h)
			RaceDay.told(h._sim, true)
		else:
			h = race_at(RACE_STAGES[RACE_STAGES.find(stage) - 1])
			call("to_race_" + stage, h)
		_kept[key] = JSON.stringify(h.to_save())
	return again(_kept[key], stage)


## The same game after it has been saved and loaded, which has to be the same to the letter.
func again(text: String, what: String = "it") -> GameHost:
	var out: GameHost = host()
	check(out.load_save(JSON.parse_string(text) as Dictionary), "%s loads" % what)
	return out


func race(h: GameHost) -> Dictionary:
	return firm(h).get("race", {})


func race_step(h: GameHost) -> String:
	return Guide.step(h.get_state())


func no(h: GameHost, command: NetCommand, code: String) -> void:
	var reply: Dictionary = h.submit(command)
	refused(reply, code, "%s %s" % [command.type_name(), command.to_dict()], str(reply.get("field", "")))


func until_april(h: GameHost) -> void:
	go(h, "garage")
	for _day: int in 260:
		var left: int = GameDate.day_of(2009, 4, 1) - int(firm(h)["day"])
		if left <= 0:
			return
		does(h, EndDayCommand.new(int(firm(h)["day"]) + mini(left, h._sim.firm.rest_max())))
	check(false, "April never comes: %s" % firm(h)["date"]["text"])


func to_race_ready(h: GameHost) -> void:
	does(h, OrderItemCommand.new("race_drums"))
	until_race(h)


func until_race(h: GameHost) -> void:
	for _day: int in 20:
		if str(race(h)["state"]) == RaceDay.READY:
			return
		does(h, EndDayCommand.new())
	check(false, "the Saturday never comes: %s" % firm(h)["date"]["text"])


func to_race_field(h: GameHost) -> void:
	does(h, GoToRaceCommand.new())
	does(h, RaceTalkCommand.new("micke"))


## As far as it is straight over the field, and a little more, the way somebody walks.
func far(a: String, b: String) -> int:
	return ceili(RaceRoads.straight(a, b)) + 2


func lay(h: GameHost, from: String, to: String, past: String, drum: int = 0) -> Dictionary:
	return does(h, LayCableCommand.new(from, to, past, far(RaceRoads.spot_of(h._sim, from), RaceRoads.spot_of(h._sim, to)), drum))


func to_race_laid(h: GameHost) -> void:
	lay(h, HUT, VAN1, "pipe", 0)
	lay(h, VAN2, "t_fin/1", "pipe", 1)
	lay(h, VAN3, "t_kio/1", "ramp", 1)


func short_ones(h: GameHost) -> void:
	for ends: Array in SHORTS:
		does(h, ConnectCableCommand.new(ends[0], ends[1]))


func to_race_works(h: GameHost) -> void:
	short_ones(h)


func to_race_heats(h: GameHost) -> void:
	does(h, StartRaceCommand.new())


func next(h: GameHost) -> Array:
	return (does(h, NextHeatCommand.new())["events"] as Array)


func to_race_storm(h: GameHost) -> void:
	for _beat: int in 4:
		next(h)


## The plug that Bengan put in the kiosk's switch.
func to_race_mended(h: GameHost) -> void:
	var road: Dictionary = RaceRoads.of(h._sim, int(race(h)["loose"]))
	does(h, DisconnectCableCommand.new(int(road["cable"]), str(road["b"])))


func to_race_break(h: GameHost) -> void:
	next(h)


func to_race_final(h: GameHost) -> void:
	does(h, StartRaceCommand.new())


func to_race_evening(h: GameHost) -> void:
	next(h)
	if not bool(race(h)["all"]):
		does(h, PlugRoadCommand.new(int(race(h)["loose"]), "b", "t_kio/8"))
	next(h)


func to_race_over(h: GameHost) -> void:
	for road: Dictionary in race(h)["roads"]:
		does(h, RollUpCommand.new(int(road["id"])))
	does(h, RacePayCommand.new())
	does(h, LeaveRaceCommand.new())
