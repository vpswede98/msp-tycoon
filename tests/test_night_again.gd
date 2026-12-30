extends "res://tests/case_night.gd"
## It worked, and then the player did something so that it does not. Micke rings about it, is told
## what it was, and has to be told again when it works. Nothing of it can lock the night.

## Every way to take it down, what Micke is told that it was, and the step that leads back.
const WAYS: Dictionary = {
	"switched off": [NightCall.STOPPED, "", "night_start"],
	"too much": [NightCall.TOO_MUCH, "", "night_plugs"],
	"the server's plug": [NightCall.PLUG, "server", "night_needed"],
	"the switch's plug": [NightCall.PLUG, "switch", "night_needed"],
	"the lead": [NightCall.LEAD, "", "night_lead"],
	"the wall": [NightCall.WALL, "", "night_wall"],
	"a cable": [NightCall.OTHER, "", "night_reach"],
	"the server's button": [NightCall.OTHER, "", "night_reach"],
}


func _break(h: GameHost, way: String) -> void:
	match way:
		"switched off":
			does(h, StopGeneratorCommand.new())
		"too much":
			equal(plug(h, "radiator", true)["tripped"], true, "it stops")
		"the server's plug":
			plug(h, "server", false)
		"the switch's plug":
			plug(h, "switch", false)
		"the lead":
			does(h, GeneratorLeadCommand.new(0))
		"the wall":
			var reply: Dictionary = does(h, WallPlugCommand.new(true))
			equal([reply["tripped"], reply["surge"], reply["surge_again"]], [false, true, true], "it stops, and that is not the first time")
		"a cable":
			unplug(h, "server/eth0")
		"the server's button":
			does(h, SetPowerCommand.new(false))


## Everybody gets in, and Micke has been told or not.
func _works(told: bool) -> GameHost:
	var h: GameHost = woken()
	lit(h)
	if told:
		does(h, NightCallMickeCommand.new())
	return h


## Follow the steps until everybody gets in.
func _mended(h: GameHost) -> void:
	for turn: int in 8:
		if cut_off(h).is_empty():
			return
		follow(h)
	check(false, "it does not come up again: " + step(h))


func _calls(h: GameHost) -> Array:
	var now: Dictionary = night(h)
	return [now["ringing"], now["rings"], now["calls"], now["talks"], now["told"], now["call_due"]]


func test_nobody_rings_before_it_has_worked() -> void:
	var h: GameHost = woken()
	for command: NetCommand in [NightRingCommand.new(), NightAnswerCommand.new(), NightRingOutCommand.new()]:
		check(not h.submit(command)["ok"], command.type_name() + " in the dark")
	does(h, NightDoorCommand.new())
	does(h, RollGeneratorCommand.new())
	does(h, GeneratorLeadCommand.new(1))
	equal(does(h, StartGeneratorCommand.new())["tripped"], true, "the first try is too much")
	equal([night(h)["worked"], night(h)["call_due"]], [false, false], "nobody was in, so nobody has lost anything")
	refused(h.submit(NightRingCommand.new()), "NOT_DUE", "the first trip")
	var evening_before: GameHost = evening()
	for command: NetCommand in [NightRingCommand.new(), NightAnswerCommand.new(), NightRingOutCommand.new()]:
		refused(evening_before.submit(command), "NOT_NIGHT", command.type_name() + " in the evening")


func test_every_way_down_and_back() -> void:
	for told: bool in [false, true]:
		for way: String in WAYS:
			var label: String = "%s, %s" % [way, "told" if told else "not told"]
			var h: GameHost = _works(told)
			refused(h.submit(NightRingCommand.new()), "NOT_DUE", label + ": while it works")
			_break(h, way)
			equal([night(h)["why"], night(h)["why_thing"], step(h)], WAYS[way], label)
			equal(_calls(h), [false, 0, 0, 0, told, true], label + ": he has seen it and not rung yet")
			refused(h.submit(EndDayCommand.new()), "NOT_WORKING", label + ": nobody goes home from it")
			h = again(h, label + ", before he rings")
			does(h, NightRingCommand.new())
			equal(_calls(h), [true, 1, 1, 0, false, false], label + ": he rings, and what he was told is no longer so")
			equal([step(h), Guide.targets(h.get_state())], ["night_ringing", {"kind": "thing", "thing": "phone"}], label + ": take the call")
			refused(h.submit(NightRingCommand.new()), "NOT_DUE", label + ": it rings already")
			refused(h.submit(NightCallMickeCommand.new()), "RINGING", label + ": nor can he be phoned")
			h = again(h, label + ", while it rings")
			equal(does(h, NightAnswerCommand.new())["call"], {"why": WAYS[way][0], "thing": WAYS[way][1], "works": false, "told_before": told, "missed": false, "first": true, "last": false}, label + ": what it is about")
			equal(_calls(h), [false, 2, 1, 1, false, false], label + ": he knows, and waits")
			equal(step(h), WAYS[way][2], label + ": and the way back is the same")
			refused(h.submit(NightAnswerCommand.new()), "NOT_RINGING", label + ": once")
			refused(h.submit(NightRingCommand.new()), "NOT_DUE", label + ": he does not ring about it again")
			h = again(h, label + ", after the call")
			_mended(h)
			equal([step(h), night(h)["why"], night(h)["rings"]], ["night_tell", "", 0], label + ": he has to be told")
			refused(h.submit(EndDayCommand.new()), "NOT_TOLD", label + ": before anybody goes home")
			equal(does(h, NightCallMickeCommand.new())["tells"], 2 if told else 1, label + ": told")
			equal(step(h), "night_home", label)
			equal(to_morning(again(h, label + ", told again"), label), ["night_home"] as Array[String], label + ": home")
			if not failures.is_empty():
				return


func test_up_again_before_he_rings() -> void:
	for told: bool in [false, true]:
		var h: GameHost = _works(told)
		for turn: int in 5:
			_break(h, "switched off")
			does(h, StartGeneratorCommand.new())
		equal(_calls(h), [false, 0, 0, 0, told, false], "nothing to ring about")
		equal([step(h), night(h)["why"]], ["night_home" if told else "night_tell", ""], "and nothing to tell him about it")


func test_up_again_while_it_rings() -> void:
	for told: bool in [false, true]:
		var h: GameHost = _works(told)
		_break(h, "switched off")
		does(h, NightRingCommand.new())
		does(h, StartGeneratorCommand.new())
		equal([step(h), _calls(h)], ["night_ringing", [true, 1, 1, 0, false, false]], "it does not stop ringing for that")
		refused(h.submit(EndDayCommand.new()), "RINGING", "home from a phone that rings")
		var other: GameHost = again(h, "up while it rings")
		var call: Dictionary = does(h, NightAnswerCommand.new())["call"]
		equal([call["works"], call["why"], call["told_before"]], [true, NightCall.STOPPED, told], "he hears both that it was switched off and that it is back")
		equal([step(h), _calls(h), night(h)["tells"]], ["night_home", [false, 0, 1, 1, true, false], 2 if told else 1], "so he need not be phoned")
		does(other, NightRingOutCommand.new())
		equal([step(other), _calls(other)], ["night_tell", [false, 0, 1, 0, false, false]], "nobody took it, so he is phoned")
		to_morning(h, "answered")
		to_morning(other, "not answered")


func test_nobody_answers() -> void:
	var h: GameHost = _works(true)
	_break(h, "the server's plug")
	does(h, NightRingCommand.new())
	does(h, NightRingOutCommand.new())
	equal([_calls(h), step(h)], [[false, 1, 1, 0, false, true], "night_needed"], "he will ring once more, and nothing waits for it")
	refused(h.submit(NightRingOutCommand.new()), "NOT_RINGING", "it is quiet")
	h = again(h, "between the two")
	var other: GameHost = again(h, "the same")
	does(h, NightRingCommand.new())
	equal(_calls(h), [true, 2, 1, 0, false, false], "the second time about the same thing")
	equal(does(again(h, "the second"), NightAnswerCommand.new())["call"]["missed"], true, "he says that he has rung before")
	does(h, NightRingOutCommand.new())
	equal([_calls(h), step(h)], [[false, 2, 1, 0, false, false], "night_needed"], "and then he lets it be")
	refused(h.submit(NightRingCommand.new()), "NOT_DUE", "not a third time")
	for one: GameHost in [h, other]:
		equal(to_morning(one, "nobody answered"), ["night_needed", "night_tell", "night_home"] as Array[String], "the way home is open")


func test_three_times_and_no_more() -> void:
	var h: GameHost = _works(true)
	for time: int in 3:
		_break(h, "switched off")
		does(h, NightRingCommand.new())
		h = again(h, "call %d" % (time + 1))
		var call: Dictionary = does(h, NightAnswerCommand.new())["call"]
		equal([call["first"], call["last"]], [time == 0, time == 2], "call %d" % (time + 1))
		does(h, StartGeneratorCommand.new())
		if time != 1:
			equal(does(h, NightCallMickeCommand.new())["tells"], 2 if time == 0 else 3, "told after call %d" % (time + 1))
	for way: String in WAYS:
		_break(h, way)
		equal([night(h)["call_due"], night(h)["told"]], [false, true], way + ": he has said that he will not ring")
		refused(h.submit(NightRingCommand.new()), "NOT_DUE", way)
		refused(h.submit(EndDayCommand.new()), "NOT_WORKING", way + ": but nobody goes home from it")
		_mended(h)
		equal(step(h), "night_home", way)
	to_morning(h, "after three calls")
	equal([night(h)["calls"], night(h)["tells"], night(h)["worked"]], [0, 0, false], "and in the morning nothing is left of it")


func test_the_last_call_can_be_missed_too() -> void:
	var h: GameHost = _works(false)
	for time: int in 3:
		_break(h, "too much")
		for ring: int in 2:
			does(h, NightRingCommand.new())
			does(h, NightRingOutCommand.new())
		refused(h.submit(NightRingCommand.new()), "NOT_DUE", "time %d" % time)
		_mended(h)
	_break(h, "too much")
	refused(h.submit(NightRingCommand.new()), "NOT_DUE", "a fourth time")
	to_morning(h, "never answered")


## Every line he can say exists, and nothing in it is left open.
func test_there_are_words_for_all_of_it() -> void:
	var scene := NightScene.new()
	scene.words = JSON.parse_string(FileAccess.get_file_as_string(NightScene.WORDS_FILE)) as Dictionary
	var friend: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/friend.json")) as Dictionary
	var said: Dictionary = {}
	for why: String in NightCall.REASONS:
		for what: int in 32:
			var call: Dictionary = {"why": why, "thing": "server" if why == NightCall.PLUG else "", "works": bool(what & 1), "told_before": bool(what & 2), "missed": bool(what & 4), "first": bool(what & 8), "last": bool(what & 16)}
			var lines: Array = scene.call_lines(call, str(friend["night_things"].get(call["thing"], "")))
			check(lines.size() >= 3 and lines.size() <= 5, "%d lines for %s" % [lines.size(), call])
			for line: String in lines:
				said[line] = true
				check(line != "" and not line.contains("{") and not line.contains("!") and not line.contains("  ") and line == line.to_lower(), "in his way: " + line)
	check(said.size() >= 20, "%d different lines" % said.size())
	equal([scene.told_lines(1), scene.told_lines(2), scene.told_lines(3), scene.told_lines(9)], [scene.words["tell"], scene.words["tell_again"], scene.words["tell_more"], scene.words["tell_more"]], "each time shorter")
	for remark: String in ["night_stopped", "night_rang_out", "night_rang_out_last", "night_rang_out_works"]:
		check(str(friend["remarks"].get(remark, "")) != "", remark)
	scene.free()
	var h: GameHost = _works(true)
	_break(h, "switched off")
	does(h, NightRingCommand.new())
	does(h, NightAnswerCommand.new())
	does(h, StartGeneratorCommand.new())
	equal(FriendLines.new(h.get_state(), friend, {}, {}, {}).words_key("night_tell"), "night_tell_again", "the step has other words too")
	equal(FriendLines.new(_works(true).get_state(), friend, {}, {}, {}).words_key("night_tell"), "night_tell", "and its own the first time")


## The night is over, and the game was saved before anybody knew that he could ring.
func test_older_files_from_after_the_night() -> void:
	for version: int in [5, 6]:
		var h: GameHost = _works(true)
		to_morning(h, "the first time")
		does(h, EndDayCommand.new())
		equal([night(h)["state"], night(h)["told"]], [NightCall.DONE, true], "it is over, and he had been told")
		var old: Dictionary = h.to_save()
		for key: String in ["tells", "worked", "why", "why_thing", "ringing", "rings", "calls", "talks"]:
			old["firm"]["night"].erase(key)
		if version == 5:
			old = SaveFile.migrate(JSON.parse_string(FileAccess.get_file_as_string("res://tests/saves/v4_month_done.json")) as Dictionary)
			for key: String in ["tells", "worked", "why", "why_thing", "ringing", "rings", "calls", "talks"]:
				old["firm"]["night"].erase(key)
			(old["firm"]["night"] as Dictionary).merge({"state": NightCall.DONE, "day": old["firm"]["day"], "looked": true, "told": true}, true)
		var read: GameHost = host()
		check(read.load_save(JSON.parse_string(JSON.stringify(old)) as Dictionary), "an older save from after the night loads, %d" % version)
		equal(_calls(read), [false, 0, 0, 0, true, false], "and nobody rings any more")
		if version == 6:
			equal(read.get_state(), h.get_state(), "the same game")


func test_saves_from_before_he_rang() -> void:
	for told: bool in [false, true]:
		for down: bool in [false, true]:
			var h: GameHost = _works(told)
			if down:
				_break(h, "the lead")
			var old: Dictionary = h.to_save()
			for key: String in ["tells", "worked", "why", "why_thing", "ringing", "rings", "calls", "talks"]:
				old["firm"]["night"].erase(key)
			var label: String = "told %s, down %s" % [told, down]
			var read: GameHost = host()
			check(read.load_save(JSON.parse_string(JSON.stringify(old)) as Dictionary), label + ": loads")
			equal(read.to_save()["version"], h.to_save()["version"], label + ": the same kind of save")
			# Nobody can know that it had worked when he was not told and it is down.
			equal(_calls(read), [false, 0, 0, 0, told, told and down], label + ": he has not rung")
			if told or not down:
				equal(read.get_state(), h.get_state(), label + ": the same night")
				if not down:
					_break(read, "switched off")
				does(read, NightRingCommand.new())
			to_morning(read, label)


## Files of version 5 that were really made before that. The test above has the same for version 6.
func test_older_files_in_the_night() -> void:
	for path: String in ["res://tests/saves/v5_night.json", "res://tests/saves/v5_night_villa.json", "res://tests/golden/starts/a_night_look.json",
			"res://tests/golden/starts/a_night_plugs.json", "res://tests/golden/starts/b_night_tell.json"]:
		var file: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path)) as Dictionary
		check(not (file["firm"]["night"] as Dictionary).has("ringing"), path + ": it says nothing about him ringing")
		var h: GameHost = host()
		check(h.load_save(SaveFile.migrate(file)), path + ": loads")
		var told: bool = bool(night(h)["told"])
		equal([night(h)["ringing"], night(h)["rings"], night(h)["calls"], night(h)["talks"], night(h)["tells"]], [false, 0, 0, 0, int(told)], path + ": he has not rung")
		equal(host_from(h).get_state(), h.get_state(), path + ": and the same when it is saved now")
		if str(night(h)["state"]) == NightCall.ON:
			to_morning(h, path)


func host_from(h: GameHost) -> GameHost:
	var out: GameHost = host()
	check(out.load_save(JSON.parse_string(JSON.stringify(h.to_save())) as Dictionary), "what is saved now loads")
	return out


func test_what_cannot_be_used() -> void:
	var h: GameHost = _works(true)
	_break(h, "the server's plug")
	does(h, NightRingCommand.new())
	var good: Dictionary = h.to_save()
	for change: Dictionary in [{"ringing": 1}, {"rings": 3}, {"rings": 0}, {"rings": 1.5}, {"rings": -1}, {"calls": 4}, {"calls": 0}, {"talks": 2}, {"tells": "1"},
			{"why": "rain"}, {"why": ""}, {"why_thing": "lamp"}, {"why_thing": ""}, {"worked": false}, {"told": true}, {"calls": INF}]:
		var broken: Dictionary = good.duplicate(true)
		(broken["firm"]["night"] as Dictionary).merge(change, true)
		check(not host().load_save(broken), "%s is not taken" % change)
	check(host().load_save(good), "the good one is")


## Anything in any order, from many starts. Repeatable, the same after a save, and the advice always leads home.
func test_random_orders() -> void:
	var things: Array = Array(ALL)
	var rang: int = 0
	for round_no: int in 60:
		var dice := RandomNumberGenerator.new()
		dice.seed = 4100 + round_no
		var h: GameHost = _works(round_no % 2 == 0)
		var from: Dictionary = h.to_save()
		var done: int = h.get_log().size()
		var before_calls: int = 0
		for turn: int in 24:
			var command: NetCommand
			match dice.randi_range(0, 10):
				0, 1:
					command = StartGeneratorCommand.new()
				2:
					command = StopGeneratorCommand.new()
				3:
					var thing: String = things[dice.randi_range(0, things.size() - 1)]
					command = PlugCommand.new(thing, not bool(night(h)["plugs"][thing]))
				4:
					command = GeneratorLeadCommand.new(dice.randi_range(0, 2))
				5, 6:
					command = NightRingCommand.new()
				7:
					command = NightAnswerCommand.new()
				8:
					command = NightRingOutCommand.new()
				9:
					command = NightCallMickeCommand.new()
				10:
					command = WallPlugCommand.new(not bool(night(h)["wall"]))
			h.submit(command)
			var now: Dictionary = night(h)
			var up: bool = cut_off(h).is_empty()
			check(int(now["calls"]) <= 3 and int(now["calls"]) >= before_calls and int(now["rings"]) <= 2, "never more than that")
			check(not (bool(now["told"]) and bool(now["ringing"])), "nobody rings about what he has been told")
			check((str(now["why"]) == "") == (up and not bool(now["ringing"])), "%d/%d: there is a reason exactly when it is down" % [round_no, turn])
			if not up:
				check(not h._sim.firm.night_call.is_call_due() == not bool(now["call_due"]), "due")
				check(not NightRules.check_home(h._sim)["ok"], "nobody goes home from it")
			before_calls = int(now["calls"])
		rang += before_calls
		var second: GameHost = host(9)
		check(second.load_save(from), "loads")
		for entry: Dictionary in h.get_log().slice(done):
			does(second, NetCommand.from_dict(entry))
		equal(second.to_save(), h.to_save(), "round %d: the same again" % round_no)
		to_morning(again(h, "round %d" % round_no), "round %d" % round_no)
		if not failures.is_empty():
			return
	check(rang > 40, "he rang %d times in all" % rang)


## The ways down in many orders of three, each answered, missed or mended before he rings.
func test_orders_of_three() -> void:
	var ways: Array = ["switched off", "too much", "the server's plug", "the lead"]
	var from: Array = [_works(false).to_save(), _works(true).to_save()]
	for what: int in range(0, 4 * 4 * 4 * 27 * 2, 23):  # 151 of them, spread over all
		var h: GameHost = host()
		h.load_save(from[what % 2])
		var rest_of: int = what / 2
		var label: String = str(what)
		var rung: int = 0
		for time: int in 3:
			var way: String = ways[rest_of % 4]
			rest_of /= 4
			_break(h, way)
			var how: int = rest_of % 3
			rest_of /= 3
			label += ", %s %s" % [way, ["mended", "answered", "missed"][how]]
			if how > 0:
				rung += 1
				does(h, NightRingCommand.new())
				does(h, NightAnswerCommand.new() if how == 1 else NightRingOutCommand.new())
			_mended(h)
		equal([night(h)["calls"], step(h)], [rung, "night_home" if rung == 0 and what % 2 == 1 else "night_tell"], label)
		to_morning(h, label)
		if not failures.is_empty():
			return
