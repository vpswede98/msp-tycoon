extends SceneTree
## Plays random games from fixed seeds and writes down everything that is answered on the way, one line for each command, to the file after "--".
## Two versions of the game answer the same when the two files are the same to the letter.

const COMMANDS := 12

var _out: FileAccess
var _count: int = 0
var _taken: int = 0


func _init() -> void:
	_out = FileAccess.open(OS.get_cmdline_user_args()[0], FileAccess.WRITE)
	var made: RefCounted = load("res://tests/save_player.gd").new()
	var at_school: RefCounted = load("res://tests/case_school.gd").new()
	var day_off: GameHost = made.daytime()
	made.does(day_off, SayCommand.new("agneta", "come"))
	if int(made.s(day_off)["go_day"]) >= 0:
		made.home_until(day_off, func() -> bool: return int(made.firm(day_off)["day"]) >= int(made.s(day_off)["go_day"]))
	made.go(day_off, "school")
	_plays("day off", day_off, 22)
	for day: int in [0, 1, 4]:
		_plays("bare %d" % day, at_school.school(day), 6)
	_plays("hired", made.with("dragan"), 4)
	_plays("mill", made.shown_round(), 8)
	_plays("clinic", at_school.clinic(true), 8)
	print("ANSWERS %d games, %d commands tried, %d ms in judge" % [_count, _taken, _spent / 1000])
	_out.close()
	quit()


var _spent: int = 0


func _plays(label: String, from: GameHost, games: int) -> void:
	var save: String = JSON.stringify(from.to_save())
	for number: int in games:
		_count += 1
		var player: RefCounted = load("res://tests/save_player.gd").new()
		player.rng.seed = 1000 + number
		var h: GameHost = player.host()
		if not h.load_save(JSON.parse_string(save) as Dictionary):
			_out.store_line("REFUSED " + label)
			return
		player.plain = h
		var sim: NetworkSim = h._sim
		if number % 3 > 0 and sim.place in ["school", "clinic"]:
			# A router with several networks and a switch with VLANs lie there, and are put in.
			for item: String in ["r8", "s24v"] if number % 3 == 1 else ["r5"]:
				h.submit(SwapDeviceCommand.new(sim.firm.bring(item, sim.place)) if item != "r5" else PlaceDeviceCommand.new(sim.firm.bring(item, sim.place)))
		_note(h, "%s %d start" % [label, number], {})
		var done: int = 0
		for turn: int in 2000:
			if done == COMMANDS:
				break
			var wanted: Dictionary = player._with_the_network(sim) if player.rng.randf() < 0.93 else player._wish()
			if label == "bare" and str(wanted["type"]) == "go":
				continue
			var command: NetCommand = NetCommand.from_dict(wanted)
			if command == null:
				continue
			var reply: Dictionary = h.submit(command)
			_taken += 1
			if bool(reply["ok"]):
				done += 1
				_note(h, "%s %d.%d %s" % [label, number, done, JSON.stringify(command.to_dict())], reply)
		for command: NetCommand in [GoCommand.new("garage"), EndDayCommand.new(sim.firm.day + 1), EndDayCommand.new(sim.firm.day + 2)]:
			_note(h, "%s %d %s" % [label, number, command.type_name()], h.submit(command))


func _note(h: GameHost, at: String, reply: Dictionary) -> void:
	var sim: NetworkSim = h._sim
	var line: PackedStringArray = [at]
	line.append("reply " + _hash(reply))
	line.append("save " + _hash(h.to_save()))
	var state: Dictionary = h.get_state()
	line.append("state " + _hash(state))
	for site: String in sim.known:
		if site != "garage":
			line.append(site + " " + _text(sim.how_site(site)))
	if sim.known.has("school"):
		sim._school_found = {}
		var from: int = Time.get_ticks_usec()
		sim.how_site("school")
		_spent += Time.get_ticks_usec() - from
		line.append("again " + _hash(sim.how_site("school")))
	line.append("after %s %s" % [_hash(h.to_save()), sim._rng.state])
	for id: String in sim._device_order:
		for net: RouterNet in sim.dev(id).nets:
			line.append("%s %d %s %s" % [id, net.id, _hash(net.leases), _hash(net.renewed)])
	_out.store_line("\n  ".join(line))


## The order things stand in counts as well.
func _text(what: Variant) -> String:
	return JSON.stringify(what, "", false)


func _hash(what: Variant) -> String:
	return _text(what).md5_text()
