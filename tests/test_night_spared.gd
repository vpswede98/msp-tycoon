extends "res://tests/case_night.gd"
## The strip's own plug is pulled out of the wall before the generator feeds it. Nothing goes out on the street,
## the man stays on his ladder, and everything after that fits.


func _ready_to_go(h: GameHost = woken()) -> GameHost:
	for command: NetCommand in [NightDoorCommand.new(), RollGeneratorCommand.new(), PlugCommand.new("radiator", false), PlugCommand.new("pc2", false)]:
		does(h, command)
	return h


func _wall(h: GameHost) -> Array:
	return [night(h)["wall"], night(h)["surged"]]


## From the first second of it, before he is here and before the generator is down.
func test_at_any_time() -> void:
	var h: GameHost = woken()
	refused(evening().submit(WallPlugCommand.new(false)), "NOT_NIGHT", "on an ordinary evening nobody touches it")
	for command: NetCommand in [NightLookCommand.new("pc1"), NightDoorCommand.new(), RollGeneratorCommand.new(), GeneratorLeadCommand.new(1)]:
		var before: String = step(h)
		equal([does(h, WallPlugCommand.new(false))["surge"], _wall(h), step(h)], [false, [false, false], before], before + ": out, and he asks for the same as before")
		refused(h.submit(WallPlugCommand.new(false)), "ALREADY_SO", "it is out")
		h = again(h, before + ", out")
		equal([does(h, WallPlugCommand.new(true))["surge"], _wall(h), step(h)], [false, [true, false], before], before + ": and back in")
		h = again(h, before + ", back in")
		does(h, command)
	var path: Array[String] = to_morning(h, "put back every time")
	equal(path.count("night_wall"), 1, "whoever has put it back gets the flash like everybody: %s" % [path])


func test_pulled_in_time() -> void:
	var h: GameHost = _ready_to_go()
	does(h, WallPlugCommand.new(false))
	does(h, GeneratorLeadCommand.new(1))
	var reply: Dictionary = does(h, StartGeneratorCommand.new())
	equal([reply["surge"], reply["surge_again"], reply["tripped"]], [false, false, false], "it runs at once")
	equal([_wall(h), cut_off(h), step(h)], [[false, false], [], "night_tell"], "and everybody gets in")
	h = again(h, "running")
	equal(to_morning(h, "in time"), ["night_tell", "night_home"] as Array[String], "the rest of the night")
	equal(_wall(h), [true, false], "in the morning it is where it was")
	equal(host_after(h).get_state(), h.get_state(), "and the morning can be saved")


## The morning after is the same, whether he fell or not.
func test_the_morning_is_the_same() -> void:
	var mornings: Array = []
	for in_time: bool in [false, true]:
		var h: GameHost = woken()
		lit(h, ["radiator", "pc2"], in_time)
		to_morning(h, str(in_time))
		var state: Dictionary = h.get_state()
		(state["firm"] as Dictionary).erase("clock")
		mornings.append([state["firm"]["night"], state["firm"]["seen"], state["firm"]["mails"] if state["firm"].has("mails") else [], state["firm"]["day"], state["firm"]["money"], Guide.step(h.get_state())])
	equal(mornings[1], mornings[0], "what is there in the morning")


## Pulled in time, and put back while it runs: then it goes wrong for the first time, as it does for others.
func test_put_back_while_it_runs() -> void:
	var h: GameHost = woken()
	lit(h, ["radiator", "pc2"], true)
	var reply: Dictionary = does(h, WallPlugCommand.new(true))
	equal([reply["surge"], reply["surge_again"], _wall(h), night(h)["running"]], [true, false, [true, true], false], "now he falls")
	equal([step(h), night(h)["why"], night(h)["call_due"]], ["night_wall", NightCall.WALL, true], "and Micke has seen it go")
	h = again(h, "after that")
	does(h, NightRingCommand.new())
	equal(does(h, NightAnswerCommand.new())["call"]["why"], NightCall.WALL, "he is told what it was")
	to_morning(h, "put back while it runs")


## Micke rings about the other ways it goes down just the same.
func test_micke_rings_all_the_same() -> void:
	for way: String in ["stop", "lead", "server", "too much"]:
		var h: GameHost = woken()
		lit(h, ["radiator", "pc2"], true)
		var command: NetCommand = {"stop": StopGeneratorCommand.new(), "lead": GeneratorLeadCommand.new(0), "server": PlugCommand.new("server", false),
				"too much": PlugCommand.new("radiator", true)}[way]
		does(h, command)
		equal([night(h)["why"], night(h)["call_due"]], [{"stop": NightCall.STOPPED, "lead": NightCall.LEAD, "server": NightCall.PLUG, "too much": NightCall.TOO_MUCH}[way], true], way)
		h = again(h, way)
		does(h, NightRingCommand.new())
		h = again(h, way + ", and it rings")
		does(h, NightAnswerCommand.new())
		var path: Array[String] = to_morning(h, way)
		check(not path.has("night_wall"), "%s: nobody asks for a plug that is out: %s" % [way, path])


## Out, back in and out again among everything else, in every order, saved and loaded after each.
func test_out_and_in_and_out_in_every_order() -> void:
	var save: Dictionary = woken().to_save()
	var orders: Array = []
	_every_order(["lead", "start", "plugs", "wall", "wall", "wall"], [], orders)
	equal(orders.size(), 120, "every order")
	for order: Array in orders:
		var h: GameHost = host()
		h.load_save(save)
		does(h, NightDoorCommand.new())
		does(h, RollGeneratorCommand.new())
		var fell: bool = false
		for part: String in order:
			var commands: Array = {"lead": [GeneratorLeadCommand.new(1)], "start": [StartGeneratorCommand.new()], "wall": [WallPlugCommand.new(not bool(night(h)["wall"]))],
					"plugs": [PlugCommand.new("radiator", false), PlugCommand.new("pc2", false)]}[part]
			for command: NetCommand in commands:
				var reply: Dictionary = does(h, command)
				if bool(reply["surge"]):
					equal([reply["surge_again"], night(h)["wall"]], [fell, true], "%s: he falls once, and only when the plug is in" % [order])
					fell = true
			equal(night(h)["surged"], fell, "%s: the state knows it" % [order])
			equal(step(h) == "night_wall", fell and bool(night(h)["wall"]), "%s, after %s: he asks for the plug exactly when it has gone wrong and is in" % [order, part])
			h = again(h, "%s, after %s" % [order, part])
		var path: Array[String] = to_morning(h, str(order))
		check(not path.has("night_wall"), "%s: it is out at the end: %s" % [order, path])
		if not failures.is_empty():
			return


func _every_order(left: Array, so_far: Array, out: Array) -> void:
	if left.is_empty():
		out.append(so_far)
	var tried: Array = []
	for i: int in left.size():
		if not tried.has(left[i]):
			tried.append(left[i])
			_every_order(left.slice(0, i) + left.slice(i + 1), so_far + [left[i]], out)


## Nothing that is said or shown before it goes wrong gives the plug away.
func test_nobody_points_at_it() -> void:
	var h: GameHost = woken()
	var words: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/friend.json")) as Dictionary
	while step(h) != "night_wall" and failures.is_empty():
		var now: String = step(h)
		check(str(Guide.targets(h.get_state()).get("thing", "")) != "wall_plug", now + ": no mark on it")
		for line: String in words["online"][now].values():
			check(not (line.contains("own plug") or line.contains("own cord") or line.contains("brown")), "%s says nothing about it: %s" % [now, line])
		follow(h)
	equal(step(h), "night_wall", "and then he does")


func host_after(h: GameHost) -> GameHost:
	var out: GameHost = host(3)
	check(out.load_save(JSON.parse_string(JSON.stringify(h.to_save())) as Dictionary), "loads")
	return out


## A save from before the plug counted: it is taken as out, but the player has never pulled it, and is not told so.
func test_an_old_save_is_not_thanked() -> void:
	var h: GameHost = host()
	check(h.load_save(SaveFile.migrate(_file("v5_night_villa"))), "it loads")
	for label: String in ["the old one", "a save made from it"]:
		var told := Told.new(h)
		told.stop()
		told.start()
		equal(told.said, ["night_light"], label + ": he sees the light, and nobody has pulled a plug")
		told.free_all()
		h = again(h, label)


## What he said in one game has not been said in the next one, begun with Start over.
func test_a_new_game_has_heard_nothing() -> void:
	var told := Told.new(_ready_to_go())
	told.wall()
	does(told.host, GeneratorLeadCommand.new(1))
	told.start()
	equal(told.said, ["night_spared"], "pulled in time")
	told.stop()
	equal(told.said, ["night_stopped"], "what it means to switch it off")
	told.wall()
	for game: String in ["the second game", "the third game"]:
		told.go_on(_ready_to_go())
		does(told.host, GeneratorLeadCommand.new(1))
		told.start()
		equal(told.said, ["night_surge"], game + ": he has not touched the plug, and is not told that he put it back")
		told.wall()
		equal(told.said, ["night_wall_out"], game + ": that was the one")
		told.start()
		equal(told.said, ["night_light"], game + ": he sees the light")
		told.stop()
		equal(told.said, ["night_stopped"], game + ": and what it means to switch it off")
	told.go_on(_ready_to_go())
	told.wall()
	does(told.host, GeneratorLeadCommand.new(1))
	told.start()
	equal(told.said, ["night_spared"], "whoever thinks of it in the last one is told what it was worth")
	told.free_all()


## Pulled in time is worth one long line, also when the game was saved and loaded after it.
func test_spared_is_said_once() -> void:
	var h: GameHost = _ready_to_go()
	does(h, WallPlugCommand.new(false))
	does(h, GeneratorLeadCommand.new(1))
	h = again(h, "saved before it ran")
	var first := Told.new(h)
	first.start()
	equal(first.said, ["night_spared"], "the first time")
	first.free_all()
	h = again(h, "saved after it ran")
	var second := Told.new(h)
	second.stop()
	second.start()
	check(not second.said.has("night_spared"), "the second time: %s" % [second.said])
	second.free_all()
	var third := Told.new(again(h, "once more"))
	third.wall()
	equal(third.said, ["night_surge_back_told"], "and he still knows that he has said it")
	third.free_all()


## An old save in which everybody has been in, and only then does the player pull the plug himself.
func test_an_old_save_and_then_pulled() -> void:
	var h: GameHost = host()
	check(h.load_save(SaveFile.migrate(_file("v5_night_villa"))), "it loads")
	for command: NetCommand in [StopGeneratorCommand.new(), WallPlugCommand.new(true), WallPlugCommand.new(false)]:
		does(h, command)
	h = again(h, "in and out while it stood still")
	var back := Told.new(again(h, "for the one who puts it back"))
	does(back.host, StartGeneratorCommand.new())
	back.wall()
	equal(back.said, ["night_surge_back"], "nobody has spoken of a man on the line")
	back.free_all()
	var told := Told.new(h)
	told.start()
	equal(told.said, ["night_spared"], "now he has pulled it, and is told what it was worth")
	h = again(h, "told")
	told.free_all()
	told = Told.new(h)
	told.wall()
	equal(told.said, ["night_surge_back_told"], "and from then on he knows of the man")
	told.free_all()


## It worked while nobody was told: a customer's cable was out when it started, or the game was saved while the engine caught.
func test_it_worked_and_nothing_was_said() -> void:
	for way: String in ["a cable was out", "saved while the engine caught"]:
		var h: GameHost = _ready_to_go()
		does(h, WallPlugCommand.new(false))
		does(h, GeneratorLeadCommand.new(1))
		if way == "a cable was out":
			var far: String = str((h._sim.firm.night_call.wires as Dictionary)["server/eth0"])
			unplug(h, "server/eth0")
			var first := Told.new(h)
			first.start()
			equal(first.said, [], way + ": nobody gets in, so there is nothing to see")
			first.free_all()
			cable(h, "server/eth0", far)
		else:
			does(h, StartGeneratorCommand.new())
		equal([night(h)["worked"], cut_off(h)], [true, []], way + ": everybody is in")
		h = again(h, way)
		var back := Told.new(again(h, way + ", for the one who puts it back"))
		back.wall()
		equal(back.said, ["night_surge_back"], way + ": nobody has spoken of a man on the line")
		back.free_all()
		var told := Told.new(h)
		told.stop()
		told.start()
		equal(told.said, ["night_spared"], way + ": it is said the first time there is something to see")
		told.free_all()


## The host decides whether there was anything to tell.
func test_who_may_say_so() -> void:
	var saying: NetCommand = NetCommand.from_dict({"type": "night_spared"})
	check(saying != null, "there is a command for it")
	if saying == null:
		return
	refused(evening().submit(saying), "NOT_NIGHT", "on an ordinary evening")
	var h: GameHost = _ready_to_go()
	does(h, WallPlugCommand.new(false))
	does(h, saying)
	equal(night(h).get("spared_told"), false, "not before it runs")
	does(h, GeneratorLeadCommand.new(1))
	does(h, StartGeneratorCommand.new())
	does(h, saying)
	equal(night(h).get("spared_told"), true, "now")
	var file: Dictionary = h.to_save()
	(file["firm"]["night"] as Dictionary).erase("spared_told")
	var before: GameHost = host()
	check(before.load_save(file), "a save from the build before this one loads")
	equal(night(before).get("spared_told"), true, "and there he had said it when everybody had been in")
	for change: Dictionary in [{"spared_told": 1}, {"spared_told": null}, {"spared_told": true, "worked": false}]:
		var broken: Dictionary = h.to_save().duplicate(true)
		(broken["firm"]["night"] as Dictionary).merge(change, true)
		check(not host().load_save(broken), "%s is not taken" % change)
	to_morning(h, "told")
	equal(night(h).get("spared_told"), false, "in the morning it is forgotten")
	var fell: GameHost = woken()
	lit(fell)
	does(fell, saying)
	equal(night(fell).get("spared_told"), false, "whoever has fed the street is not thanked")


func test_pulled_and_in_cannot_be() -> void:
	var good: Dictionary = _ready_to_go().to_save()
	for change: Dictionary in [{"pulled": true}, {"pulled": 1}, {"pulled": null}]:
		var broken: Dictionary = good.duplicate(true)
		(broken["firm"]["night"] as Dictionary).merge(change, true)
		check(not host().load_save(broken), "%s is not taken" % change)
	(good["firm"]["night"] as Dictionary).erase("pulled")
	check(host().load_save(good), "a file without it is")


## The night's own part of the game, with nothing to see or hear: what Jocke says, by the names of his lines.
class Told:
	var host: GameHost
	var said: Array = []
	var _game: GarageGame = GarageGame.new()
	var _play: NightPlay
	var _plug: Interactable = Interactable.new()

	func _init(first: GameHost) -> void:
		_game._friend_data = JSON.parse_string(FileAccess.get_file_as_string("res://data/friend.json")) as Dictionary
		_play = NightPlay.new(_game)
		_game._talk = Lines.new(_game)
		(_game._talk as Lines).told = self
		_game._steps = Still.new(_game)
		_game._sounds = Silence.new()
		_game._night = Dark.new()
		(_game._night as Dark).play = _play
		_plug.kind = "wall_plug"
		go_on(first)

	## A new game, or a saved one: the same garage, another host.
	func go_on(with: GameHost) -> void:
		_let_go()
		host = with
		said.clear()
		_game._host = host
		_game._state = host.get_state()
		host.state_changed.connect(_follow)
		# As the game does it. Before there was an enter() of its own it went straight to the picture.
		if _play.has_method("enter"):
			_play.call("enter")
		else:
			_game._night.enter(_game._firm()["night"] as Dictionary)

	func wall() -> void:
		said.clear()
		_play._use_in_the_night(_plug)

	func start() -> void:
		said.clear()
		_play._pull_the_cord()

	func stop() -> void:
		said.clear()
		var engine: Interactable = Interactable.new()
		engine.kind = "generator"
		engine.target = "start"
		_play._use_in_the_night(engine)
		engine.free()

	func _follow(state: Dictionary) -> void:
		_game._state = state

	func _let_go() -> void:
		if host != null:
			host.state_changed.disconnect(_follow)

	func free_all() -> void:
		_let_go()
		for node: Node in [_plug, _game._night, _game._sounds, _game]:
			node.free()


class Lines extends Talk:
	var told: Told

	func _friend_check() -> void:
		pass

	func _say_first(text: String) -> void:
		told.said.append((_game._friend_data["remarks"] as Dictionary).find_key(text))


class Still extends StepView:
	func _refresh_guide() -> void:
		pass


class Silence extends SoundBank:
	func play_at(_sound: String, _where: Vector3, _volume_db: float = 0.0, _pitch: float = 1.0) -> void:
		pass


class Dark extends NightScene:
	var play: NightPlay

	func enter(_night: Dictionary) -> void:
		pass

	func show_state(_night: Dictionary, _at_once: bool = false) -> void:
		pass

	func pull_the_cord(_night: Dictionary, reply: Dictionary) -> void:
		_starting = false
		if bool(reply["surge"]):
			play._on_street_was_fed(bool(reply["surge_again"]))

	func feed_the_street(again: bool) -> void:
		_starting = false
		play._on_street_was_fed(again)
