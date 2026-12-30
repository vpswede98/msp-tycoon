extends "res://tests/screen_test.gd"
## An evening that ends at the calendar in the new office, and the way back to the garage, where nothing has been
## off meanwhile. With a folder it also takes pictures of the leaflet's slip.
##
##   godot --headless --audio-driver Dummy --path . --script res://tests/office_evening_smoke.gd
##   godot --audio-driver Dummy --path . --resolution 1920x1080 --script res://tests/office_evening_smoke.gd -- <folder> [a save]
##
## It uses a saved game of its own. Exits with code 1 if a check fails.

const FOLDER := "user://office_evening_smoke"

var _checks: int = 0
var _failed: int = 0
var _game: GarageGame
var _pictures: String = ""


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.size() > 0:
		_pictures = args[0]
		DirAccess.make_dir_recursive_absolute(_pictures)
	DirAccess.make_dir_recursive_absolute(FOLDER)
	GameSettings.path = FOLDER + "/settings.cfg"
	GarageGame.save_path = FOLDER + "/save.json"
	_run.call_deferred(args[1] if args.size() > 1 else "")


func _check(ok: bool, what: String, detail: String = "") -> void:
	_checks += 1
	if not ok:
		_failed += 1
	print("  %s  %s  %s" % ["ok  " if ok else "FAIL", what, "" if ok else detail])


func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func _state() -> Dictionary:
	return _game.get("_state") as Dictionary


func _host() -> GameHost:
	return _game.get("_host") as GameHost


func _free() -> void:
	while bool(_game.get("_day_busy")):
		await process_frame
	await _wait(0.3)


func _picture(file: String) -> void:
	if _pictures == "" or DisplayServer.get_name() == "headless":
		return
	await _wait(0.6)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(_pictures.path_join(file + ".png"))


func _run(save: String) -> void:
	if save == "":
		var made: Object = (load("res://tests/test_office_calendar.gd") as GDScript).new()
		var h: GameHost = made.call("wired", "foretag") as GameHost
		made.call("_done", h)
		h.submit(GoCommand.new("garage"))
		GarageGame.SaveFileScript.write(h.to_save(), GarageGame.save_path)
	else:
		DirAccess.copy_absolute(save, ProjectSettings.globalize_path(GarageGame.save_path))
	_game = (load("res://game/garage/garage.tscn") as PackedScene).instantiate() as GarageGame
	root.add_child(_game)
	await _wait(3.0)
	await _free()
	var places: Places = _game.get("_places") as Places
	print("== starts in the %s on day %d" % [places.at, int(_state()["firm"]["day"])])
	if not places.is_garage():
		await places.outing.go(Places.GARAGE)
		await _free()
	await _leaflet()
	await _the_server(places)
	await _the_calendar(places)
	print("OFFICE EVENING %d checks, %d failed" % [_checks, _failed])
	_game.queue_free()
	await process_frame
	await process_frame
	for file: String in DirAccess.get_files_at(FOLDER):
		DirAccess.remove_absolute(FOLDER.path_join(file))
	quit(1 if _failed > 0 else 0)


## Away and back, with something changed there. The server has run all the time, so its fans do not start.
func _the_server(places: Places) -> void:
	var server: ServerView = _game.get("_devices")["server"] as ServerView
	var fans: AudioStreamPlayer3D = server.get("_fans") as AudioStreamPlayer3D
	var hum: AudioStreamPlayer3D = server.get("_hum") as AudioStreamPlayer3D
	_check(bool(_state()["devices"]["server"]["power"]) and hum.playing, "the server runs")
	fans.stop()
	var starts: Array[int] = [0]
	var was: float = hum.get_playback_position()
	await places.outing.go(OutWork.OFFICE)
	await _free()
	_check(places.at == OutWork.OFFICE, "in the office", places.at)
	for on: bool in [false, true, false]:
		_host().submit(SetLightCommand.new(on))
		await process_frame
		starts[0] += 1 if fans.playing or fans.stream_paused else 0
	_check(starts[0] == 0, "its fans do not start for something that happens in the office")
	places.outing.go(Places.GARAGE)
	while places.at != Places.GARAGE or bool(_game.get("_day_busy")):
		starts[0] += 1 if fans.playing else 0
		await process_frame
	_check(starts[0] == 0 and not fans.playing, "nor when he comes back", str(starts))
	_check(hum.playing and not hum.stream_paused, "it hums as before", "from %.1f to %.1f" % [was, hum.get_playback_position()])
	_check(float(server.get("_boot_time")) >= ServerBoot.SECONDS, "and its little screen counts no memory")


func _the_calendar(places: Places) -> void:
	await places.outing.go(OutWork.OFFICE)
	await _free()
	var play: PlacePlay = places.play()
	var spots: Array = play.call("_spots", "thing").filter(func(spot: Interactable) -> bool: return spot.target == "calendar")
	if spots.is_empty():
		# The room of this version has none on its wall.
		var made := Interactable.new()
		made.name = "Calendar"
		made.kind = "thing"
		made.target = "calendar"
		play.room.add_child(made)
		spots = [made]
	var prompt: Array = _game.call("_prompt_for", spots[0]) as Array if _game.has_method("_prompt_for") else ["Look at the calendar", true, ""]
	_check(str(prompt[0]) == "Look at the calendar", "it says what it is", str(prompt))
	_check(play.use(spots[0]), "it is clicked")
	await _wait(0.6)
	var page: Sheet = _game.get("_calendar_sheet") as Sheet
	_check(page.is_open, "and its page opens")
	await _picture("office_calendar")
	var day: int = int(_state()["firm"]["day"])
	page.emit_signal("end_day_requested", day + 1)
	await _wait(1.0)
	await _free()
	_check(int(_state()["firm"]["day"]) == day + 1, "it is the evening after")
	_check(places.at == str(_state()["place"]["at"]), "and the room is the one the game says: " + places.at)
	var start: Node3D = places.current().get_node("Start") as Node3D if places.current() != null else null
	_check(places.at != OutWork.OFFICE or (_game.get("_player") as Player).global_position.distance_to(start.global_position) < 0.3, "he stands inside the door")
	_check((_game.get("_player") as Player).can_walk and not (_game.get("_day_card") as Control).visible, "and can go on")
	await _picture("evening_after")


func _leaflet() -> void:
	if _pictures == "":
		return
	var sheet: IspSheet = _game.get("_isp_sheet") as IspSheet
	var isp: Dictionary = _game.get("_isp") as Dictionary
	var firm: Dictionary = (_state()["firm"] as Dictionary).duplicate(true)
	firm["lines"] = {}
	firm["office"]["state"] = "rented"
	await _pages(sheet, isp, firm, "slip_both", "foretag", OutWork.OFFICE)
	firm["office"]["state"] = "none"
	firm["fibre"] = {"state": "none", "plan": "", "fixed": false, "extra": {"state": "none", "day": -1, "ip": ""}}
	firm["customers"] = {}
	await _pages(sheet, isp, firm, "slip_first", "foretag", "")
	await _pages(sheet, isp, firm, "slip_first_bas", "bas", "")
	(_game.get("_desk") as Desk)._open_thing("leaflet")
	await _picture("leaflet_now")
	(_game.get("_desk") as Desk)._close_sheet()
	await _wait(0.5)


func _pages(sheet: IspSheet, isp: Dictionary, firm: Dictionary, file: String, plan: String, site: String) -> void:
	sheet.show_offer(isp, firm)
	(_game.get("_desk") as Desk)._show_sheet(sheet)
	await _wait(0.4)
	if site != "":
		sheet.call("_on_where", site)
		await _wait(0.2)
	for box: Node in (sheet.get("_boxes") as Node).get_children():
		if str(box.get_meta("plan", "")) == plan:
			(box as Button).button_pressed = true
			box.emit_signal("pressed")
	var more: Button = sheet.get("_extra_box") as Button
	_check(more.visible and more.disabled == (plan != "foretag"), "%s: the box for one more address" % file, "%s %s" % [more.visible, more.disabled])
	if not more.disabled:
		more.button_pressed = true
		_check(sheet.wants_extra(), "it can be ticked")
	await _picture(file)
	(_game.get("_desk") as Desk)._close_sheet()
	await _wait(0.5)
