extends "res://tests/case_race.gd"
## Race day in a save: at every point of it, in the middle of a heat and of the storm, what is refused, and older saves that know nothing of it.


func test_every_point_loads_the_same() -> void:
	for stage: String in RACE_STAGES:
		var h: GameHost = race_at(stage)
		var one: String = JSON.stringify(h.to_save())
		var other: GameHost = again(one, stage)
		equal(JSON.stringify(other.to_save()), one, "%s is the same after it has been loaded" % stage)
		equal(JSON.stringify(other.get_state()), JSON.stringify(h.get_state()), "and looks the same, %s" % stage)


## The whole day with a save and a load after every single command.
func test_saved_after_every_command() -> void:
	var h: GameHost = race_at("field")
	var way: Array = [LayCableCommand.new(HUT, VAN1, "pipe", 90, 0, [-540, 230, 28, -48, 112, -48, 250, 60]), LayCableCommand.new(VAN2, "t_fin/1", "open", 34, 1), LayCableCommand.new(VAN3, "t_kio/1", "ramp", 46, 1)]
	for ends: Array in SHORTS:
		way.append(ConnectCableCommand.new(ends[0], ends[1]))
	way.append_array([StartRaceCommand.new(), NextHeatCommand.new(), MendRoadCommand.new(2), NextHeatCommand.new(), NextHeatCommand.new(), NextHeatCommand.new(), PlugRoadCommand.new(4, "b", ""), NextHeatCommand.new(),
			RaceSwitchCommand.new(true), PlugRoadCommand.new(4, "b", "t_kio/8"), StartRaceCommand.new(), NextHeatCommand.new(), NextHeatCommand.new(), RollUpCommand.new(1), RollUpCommand.new(2), RollUpCommand.new(3),
			RollUpCommand.new(4), RacePayCommand.new(), LeaveRaceCommand.new()])
	for command: NetCommand in way:
		does(h, command)
		h = again(JSON.stringify(h.to_save()), "after " + command.type_name())
	equal(race(h)["state"], "over", "to the end")


func test_what_no_game_could_have_written() -> void:
	var good: Dictionary = JSON.parse_string(JSON.stringify(race_at("storm").to_save())) as Dictionary
	check(host().load_save(good), "as it is")
	var bad: Array = [
		func(its: Dictionary) -> void: its["state"] = "won",
		func(its: Dictionary) -> void: its["state"] = "told",
		func(its: Dictionary) -> void: its["state"] = "over",
		func(its: Dictionary) -> void: its["day"] = int(its["day"]) + 1,
		func(its: Dictionary) -> void: its["beat"] = 9,
		func(its: Dictionary) -> void: its["drums"] = [-5, 100],
		func(its: Dictionary) -> void: its.erase("roads"),
		func(its: Dictionary) -> void: its["roads"] = [],
		func(its: Dictionary) -> void: its["roads"][0]["cable"] = 999,
		func(its: Dictionary) -> void: its["roads"][0]["a"] = "switch/3",
		func(its: Dictionary) -> void: its["roads"][0]["past"] = "tunnel",
		func(its: Dictionary) -> void: its["roads"][0]["broken"] = true,
		func(its: Dictionary) -> void: its["roads"][1]["id"] = its["roads"][0]["id"],
		func(its: Dictionary) -> void: its["roads"][1]["b"] = "",
		func(its: Dictionary) -> void: its["big_in"] = true,
	]
	for at: int in bad.size():
		var data: Dictionary = good.duplicate(true)
		(bad[at] as Callable).call(data["firm"]["race"])
		check(not host().load_save(data), "refused, number %d" % at)


## With it switched on and off a save from before is the same to the letter.
func test_older_saves_know_nothing_of_it() -> void:
	race_opened()
	var text: String = JSON.stringify(SaveFile.migrate(old_save()))
	var said: Array = []
	for on: int in [0, 1]:
		RaceDay.forced = on
		var h: GameHost = again(text, "the old one")
		check(not firm(h).has("race"), "nothing of it")
		said.append(JSON.stringify(h.to_save()))
	equal(said[0], said[1], "the same")
