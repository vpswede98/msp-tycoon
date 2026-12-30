extends "res://tests/screen_test.gd"
## Drives between all the places in the real game and listens to what is played: every trip begins with the car
## door and the starter while the place is still seen, and ends with the arrival, for the right ground and the right
## weather, and no longer than it may take.
##
##   godot --headless --audio-driver Dummy --path . --script res://tests/car_trip_smoke.gd -- <a save where all places are known> [the places to go to]

const FOLDER := "user://car_trip_smoke"
const LONGEST := 10.0        ## it was 8.4 s before, and may be a second and a half longer
const ROUND: Array[String] = ["office", "garage", "mill", "garage", "mill", "office", "mill", "garage"]

var _checks: int = 0
var _failed: int = 0
var _game: GarageGame
var _heard: Array[Array] = []   ## [file, when, how dark it is]


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(FOLDER)
	GameSettings.path = FOLDER + "/settings.cfg"
	GarageGame.save_path = FOLDER + "/save.json"
	_run.call_deferred()


func _check(ok: bool, what: String, detail: String = "") -> void:
	_checks += 1
	if not ok:
		_failed += 1
	print("  %s  %s  %s" % ["ok  " if ok else "FAIL", what, "" if ok else detail])


func _listen(node: Node) -> void:
	if not node is AudioStreamPlayer:
		return
	var player: AudioStreamPlayer = node as AudioStreamPlayer
	await process_frame
	while is_instance_valid(player) and not player.playing:
		await process_frame
	if is_instance_valid(player) and player.stream != null:
		_heard.append([player.stream.resource_path.get_file().get_basename(), Time.get_ticks_msec() / 1000.0, _game._day_card.modulate.a if _game._day_card.visible else 0.0])


func _find(sound: String) -> Array:
	return _heard.filter(func(one: Array) -> bool: return str(one[0]).begins_with(sound))


func _run() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var raw: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(args[0])) as Dictionary
	SaveFile.write(raw, GarageGame.save_path)
	_game = (load("res://game/garage/garage.tscn") as PackedScene).instantiate() as GarageGame
	root.add_child(_game)
	await create_timer(3.0).timeout
	node_added.connect(_listen)
	var places: Places = _game._places
	var last: Dictionary[String, String] = {}
	var day: int = int(_game._state["firm"]["day"])
	for to: String in (Array(args.slice(1)) if args.size() > 1 else ROUND as Array):
		if places.at == to:
			continue
		var from: String = places.at
		_heard.clear()
		var began: float = Time.get_ticks_msec() / 1000.0
		await places.outing.go(to)
		var took: float = Time.get_ticks_msec() / 1000.0 - began
		var way: String = "%s to %s" % [from, to]
		_check(places.at == to, "%s: there" % way, places.at)
		if places.at != to:
			continue
		var start: Array = _find("car_start_")
		var end: Array = _find("car_arrive_")
		print("        %.1f s  %s" % [took, str(_heard.filter(func(one: Array) -> bool: return str(one[0]).begins_with("car_")).map(func(one: Array) -> String: return "%s at %.2f (dark %.1f)" % [one[0], float(one[1]) - began, one[2]]))])
		_check(start.size() == 1 and end.size() == 1 and _find("car_door").size() == 2, "%s: the door, the start, the arrival, the door" % way, str(_heard))
		if start.is_empty() or end.is_empty():
			continue
		_check(float(start[0][2]) < 0.6, "%s: it is started while one still sees the place" % way, str(start))
		_check(str(start[0][0]).contains("_%s_" % CarTrip.ground(from, day)) and str(end[0][0]).contains("_%s_" % CarTrip.ground(to, day)), "%s: the ground is right" % way, str(start) + str(end))
		_check(str(start[0][0]).contains("_cold_") == CarTrip.is_cold(day), "%s: so is the weather" % way)
		_check(took < LONGEST or float(places.took["load"]) + float(places.took["swap"]) > 4.0, "%s: not longer than it may take" % way, "%.1f s %s" % [took, str(places.took)])
		for one: Array in [start[0], end[0]]:
			var kind: String = str(one[0]).left(-2)
			_check(last.get(kind, "") != str(one[0]), "%s: not the same %s as last time" % [way, kind], str(one[0]))
			last[kind] = str(one[0])
		await create_timer(0.6).timeout
	# The host may say no in the dark: the clinic is only open some evenings.
	var stays: String = places.at
	_heard.clear()
	if stays != "clinic" and not bool(GoCommand.new("clinic").validate(_game._host._sim)["ok"]):
		await places.outing.go("clinic")
		await create_timer(0.6).timeout
		_check(places.at == stays and _find("car_arrive_").is_empty(), "the clinic is closed: nobody arrives", str(_heard))
	else:
		print("  --    the clinic is open tonight, so nobody was turned away")
	_check(_game._sounds.get_children().filter(func(one: Node) -> bool: return one is CarTrip).is_empty(), "no trip is left behind")
	# The next place may take its time, and somebody may change their mind.
	_heard.clear()
	var slow: CarTrip = CarTrip.begin(_game._sounds, "garage", "mill", 170)
	await create_timer(7.5).timeout
	_check(slow.is_on_the_road(), "when it takes long one is still on the way")
	await slow.arrive()
	_check(_find("car_arrive_gravel").size() == 1, "and arrives all the same")
	var none: CarTrip = CarTrip.begin(_game._sounds, "garage", "mill", 170)
	await create_timer(1.2).timeout
	none.break_off()
	await create_timer(0.6).timeout
	_check(not is_instance_valid(none), "nobody goes: it is quiet again")
	print("CAR_TRIP %d checks, %d failed" % [_checks, _failed])
	_game.queue_free()
	await create_timer(0.3).timeout
	quit(1 if _failed > 0 or not crashes.seen().is_empty() else 0)
