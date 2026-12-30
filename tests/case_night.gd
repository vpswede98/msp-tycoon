extends "res://tests/case_firm.gd"
## Base for the tests of the night the power is out. `evening()` is the evening before it, in a
## save from a game that was really played: the servers in a VLAN of their own, everybody pays
## and gets in, and the month's page has been read.

const ALL: PackedStringArray = ["fibre", "router5", "router", "switch", "switch8", "server", "pc1", "pc2", "radiator"]
const ROOM: PackedStringArray = ["light_switch", "garage_door", "trailer", "generator_outlet", "generator_start", "power_strip", "wall_plug", "phone", "calendar"]


func evening() -> GameHost:
	var h: GameHost = host()
	check(h.load_save(_file("v4_month_done")), "the save from the evening before loads")
	return h


func _file(name: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string("res://tests/saves/%s.json" % name)) as Dictionary


## The phone has rung.
func woken() -> GameHost:
	var h: GameHost = evening()
	equal(types(rest(h)), ["night_call"], "the phone rings")
	return h


func night(h: GameHost) -> Dictionary:
	return firm(h)["night"] as Dictionary


func step(h: GameHost) -> String:
	return Guide.step(h.get_state())


func plug(h: GameHost, thing: String, on: bool) -> Dictionary:
	return does(h, PlugCommand.new(thing, on))


## The generator runs, with the lead in and without what is too much for it.
func lit(h: GameHost, out: Array = ["radiator", "pc2"], in_time: bool = false) -> void:
	does(h, NightDoorCommand.new())
	does(h, RollGeneratorCommand.new())
	if in_time:
		does(h, WallPlugCommand.new(false))
	for thing: String in out:
		plug(h, thing, false)
	does(h, GeneratorLeadCommand.new(1))
	if not in_time:
		equal(does(h, StartGeneratorCommand.new())["surge"], true, "the strip is still plugged into the wall")
		does(h, WallPlugCommand.new(false))
	var reply: Dictionary = does(h, StartGeneratorCommand.new())
	equal([reply["tripped"], reply["surge"]], [false, false], "it runs")


func cut_off(h: GameHost) -> Array:
	return (night(h)["cut_off"] as Array).map(func(line: Dictionary) -> String: return str(line["customer"]))


## Save, load and be in the same place.
func again(h: GameHost, label: String) -> GameHost:
	var out: GameHost = host(5)
	check(out.load_save(JSON.parse_string(JSON.stringify(h.to_save())) as Dictionary), label + ": loads")
	equal(out.get_state(), h.get_state(), label + ": the same state")
	return out


## Do exactly what the step says and nothing else.
func follow(h: GameHost, state: Dictionary = h.get_state()) -> void:
	var now: String = Guide.step(state)
	var target: Dictionary = Guide.targets(state)
	var said: Dictionary = Guide.night_values(state)
	if str(target["kind"]) == "thing":
		check(ROOM.has(str(target["thing"])), "%s points at something in the room" % now)
	match now:
		"night_look":
			does(h, NightLookCommand.new(target["thing"]))
		"night_wait":
			does(h, NightLookCommand.new(NightCall.STREET))
		"night_door":
			does(h, NightDoorCommand.new())
		"night_roll":
			does(h, RollGeneratorCommand.new())
		"night_lead":
			does(h, GeneratorLeadCommand.new(2))
		"night_plugs":
			check(not (said["take_out"] as Array).is_empty() and int(said["over"]) > 0, "it says what can come out, and how much too much it is")
			plug(h, said["take_out"][0], false)
		"night_start":
			equal(does(h, StartGeneratorCommand.new())["tripped"], false, "nobody is told to start what will stop again")
		"night_wall":
			var reply: Dictionary = does(h, WallPlugCommand.new(false))
			equal([reply["tripped"], reply["surge"]], [false, false], "pulling a plug stops nothing")
		"night_needed":
			for thing: String in said["take_out"]:
				plug(h, thing, false)
			equal(plug(h, said["needed"], true)["tripped"], false, "and it fits")
		"night_reach":
			_mend(h, state, target)
		"night_ringing":
			does(h, NightAnswerCommand.new())
		"night_tell":
			does(h, NightCallMickeCommand.new())
		"night_home":
			does(h, EndDayCommand.new())
		_:
			check(false, "a step nobody knows: " + now)


func _mend(h: GameHost, state: Dictionary, target: Dictionary) -> void:
	check(str(Guide.night_values(state)["why"]) != "", "it says why")
	match str(target["kind"]):
		"cable":
			if bool(target["pull"]):
				unplug(h, target["from"][0])
				follow(h)
			else:
				does(h, ConnectCableCommand.new(target["from"][0], target["to"][0]))
		"server":
			does(h, SetPowerCommand.new(true))
		_:
			check(false, "nothing to follow: %s, %s" % [target, Guide.night_values(state)])


## Follow him until the night is over. Returns the steps.
func to_morning(h: GameHost, label: String) -> Array[String]:
	var path: Array[String] = []
	var been: Dictionary = {}
	var state: Dictionary = h.get_state()
	while state["firm"]["night"]["state"] == "on" and failures.is_empty():
		var now: String = JSON.stringify([state["firm"]["night"], state["cables"], state["devices"]["server"]["power"]])
		check(not been.has(now) and path.size() < 25, "%s: in a circle: %s" % [label, path])
		been[now] = true
		path.append(Guide.step(state))
		follow(h, state)
		state = h.get_state()
	equal(night(h)["state"], "done", "%s: it is morning, by way of %s" % [label, path])
	return path
