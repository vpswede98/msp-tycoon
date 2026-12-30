extends "res://tests/office_evening_smoke.gd"
## The drawings on the office wall in the running game: the player comes from the sawmill with one in the pocket, puts it up with
## a click, reads every paper from where they stand, and finds nothing of it in the garage any more. Then the same drawings in a
## firm that has no office yet. With a folder it takes pictures.
##
##   godot --headless --audio-driver Dummy --path . --script res://tests/wall_smoke.gd
##   godot --audio-driver Dummy --path . --resolution 1920x1080 --script res://tests/wall_smoke.gd -- <folder>

const OWN := "user://wall_smoke"

var _places: Places


func _run(_save: String) -> void:
	DirAccess.make_dir_recursive_absolute(OWN)
	GameSettings.path = OWN + "/settings.cfg"
	GarageGame.save_path = OWN + "/save.json"
	var made: Object = (load("res://tests/test_wall_sheets.gd") as GDScript).new()
	var h: GameHost = made.call("shown_round") as GameHost
	for id: String in ["m_fibre", "m_router", "m_office"]:
		h.submit(LookCommand.new(id))
	h.submit(GoCommand.new("garage"))
	await _open_game(h.to_save())
	await _places.outing.go(OutWork.OFFICE)
	await _free()
	await _wait(1.6)
	await _in_the_office()
	await _close_game()

	var calls: Object = (load("res://tests/test_wall_zeb.gd") as GDScript).new()
	var after: GameHost = calls.call("all_have_rung", true) as GameHost
	_check((calls.get("failures") as Array).is_empty(), "the five calls are played", str(calls.get("failures")))
	after.submit(GoCommand.new("garage"))
	await _open_game(after.to_save())
	await _places.outing.go(OutWork.OFFICE)
	await _free()
	await _with_zebs()
	await _close_game()

	var before: GameHost = made.call("clinic", true) as GameHost
	for id: String in ["k_fibre", "k_router", "k_rec"]:
		before.submit(LookCommand.new(id))
	before.submit(GoCommand.new("garage"))
	await _open_game(before.to_save())
	await _in_the_garage()
	await _close_game()
	print("WALL %d checks, %d failed" % [_checks, _failed])
	for file: String in DirAccess.get_files_at(OWN):
		DirAccess.remove_absolute(OWN.path_join(file))
	quit(1 if _failed > 0 else 0)


func _open_game(saved: Dictionary) -> void:
	GarageGame.SaveFileScript.write(saved, GarageGame.save_path)
	_game = (load("res://game/garage/garage.tscn") as PackedScene).instantiate() as GarageGame
	root.add_child(_game)
	await _wait(3.0)
	await _free()
	_places = _game.get("_places") as Places


func _close_game() -> void:
	await _free()
	_game.queue_free()
	await _wait(0.5)


func _line() -> String:
	var hud: Object = _game.get("_hud") as Object
	return (hud.get("_line_label") as Label).text if (hud.get("_line") as Control).visible else ""


## Stand there, look at the middle of a paper, and say what is asked.
func _look_at(wall: PaperWall, sheet: String, out: float) -> String:
	var player: Player = _game.get_node("Player") as Player
	player.can_walk = false
	player.can_look = false
	player.set_physics_process(false)
	var at: Vector3 = wall.at(sheet)
	var from: Vector3 = at + wall.global_basis.z * out
	player.camera().look_at_from_position(Vector3(from.x, 1.62, from.z), at, Vector3.UP)
	await process_frame
	await process_frame
	var target: Interactable = _game.call("_look_target") as Interactable
	return str((_game.call("_prompt_for", target) as Array)[0]) if target != null else ""


func _click() -> void:
	Pointer.hold()
	for down: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		event.position = root.get_visible_rect().size * 0.5
		root.push_input(event)
		await process_frame
	await _wait(0.7)


func _in_the_office() -> void:
	var sketch: SketchSheet = _game.get("_sketch_sheet") as SketchSheet
	var wall: PaperWall = _places.current().get_node("Papers/Wall") as PaperWall
	_check(wall.visible and not wall.has_sheet("mill") and wall.has_sheet("clinic") and wall.has_sheet("garage"), "it is in the pocket, the others hang there", str(wall.sheets()))
	# He has something to say when the player comes in: that is read first.
	var talk: float = 0.0
	var hud: Object = _game.get("_hud") as Object
	_game.set("_remark", "Hang on, there is one thing I have to say about the van before you put anything up on that wall.")
	_game.set("_remark_ready_at", 0.0)
	var talked: bool = false
	while not _line().contains("the sawmill") and talk < 40.0:
		talked = talked or str(hud.call("spoken_text")).contains("about the van")
		await process_frame
		talk += root.get_process_delta_time()
	_check(talked, "he says what he has to say before the line about the pocket")
	_check(not bool(hud.call("is_writing")) and float((_game.get("_desk") as Desk).call("_now")) > float(_game.get("_line_ends_at")), "and there has been time to read it")
	_check(_line().contains("the sawmill"), "somebody who comes in with a drawing is told where it goes", _line())
	await _picture("office_pocket")
	var asked: String = await _look_at(wall, "mill", 1.5)
	_check(asked == "Tape up the drawing of the sawmill", "the tape on the wall is for it", asked)
	await _click()
	_check(wall.has_sheet("mill") and WallSheets.pocket(_state()).is_empty(), "a click puts it up", str(wall.sheets()))
	_check((wall.get("_hung")["mill"] as Node3D).position.distance_to((wall.call("_transform_of", "mill") as Transform3D).origin) < 0.05, "and it is on the wall, not on the way there")
	for i: int in 200:
		if wall.is_drawn():
			break
		await process_frame
	_check(wall.is_drawn(), "all of them are drawn")
	for sheet: String in wall.sheets():
		if DisplayServer.get_name() != "headless":
			_check(wall.pictures[sheet][2] != null, sheet + " has a picture")
		asked = await _look_at(wall, sheet, 1.5)
		_check(asked == "Look at the drawing of " + (_game.get("_desk") as Desk).sheet_name(sheet) or sheet.begins_with("contract") and asked == "Read the agreement with the clinic", "one may read " + sheet, asked)
		await _click()
		var open: Sheet = _game.get("_open_sheet") as Sheet
		_check(open != null and open.is_open, "%s opens" % sheet)
		if not sheet.begins_with("contract"):
			_check(open == sketch and _check_words(sketch, sheet), "%s is a drawing with nothing on top of anything else" % sheet)
		await _picture("open_" + sheet.replace(":", "_"))
		if open != null:
			open.close_sheet()
			await _wait(0.5)
	# While somebody is on the phone, from anywhere.
	(_game.get("_desk") as Desk).open_wall_sheet("clinic")
	await _wait(0.5)
	_check(sketch.is_open and sketch.heading() != "", "and any of them can be opened without the wall")
	sketch.close_sheet()
	await _wait(0.5)
	# A change at the customer's shows on the wall, and one that is not on the drawing costs nothing.
	var was: int = wall.pictures["clinic"][1]
	_host().submit(SetLightCommand.new(not bool(_state()["firm"]["office"]["light"])))
	await _wait(0.4)
	_check(wall.pictures["clinic"][1] == was, "the light switch draws nothing again")
	# Something is pulled out at two customers': the wall shows it.
	for sheet: String in ["mill", "clinic"]:
		was = wall.pictures[sheet][1]
		# Both have been looked at: what nobody has seen is not on the drawing, and changes nothing there.
		var cable: int = int(_state()["devices"]["m_pc" if sheet == "mill" else "k_rec"]["ports"]["eth0"]["cable_id"])
		# Straight into the network: through the host the game would drive there first.
		DisconnectCableCommand.new(cable).apply(_host()._sim)
		_host().submit(SetLightCommand.new(not bool(_state()["firm"]["office"]["light"])))
		await _wait(0.6)
		_check(wall.pictures[sheet][1] != was, "the drawing of the %s on the wall is another one" % sheet)
	await _picture("office_wall")
	_check(not (_game.get_node("Firm/Papers") as PaperWall).visible, "nothing of it hangs in the garage")


## The school, and everybody Zeb has rung from.
func _with_zebs() -> void:
	var wall: PaperWall = _places.current().get_node("Papers/Wall") as PaperWall
	for i: int in 600:
		if wall.is_drawn():
			break
		await process_frame
	var folder: DrawingsSheet = (_game.get("_zeb") as ZebPlay).drawings
	_check(wall.has_sheet("school"), "the school hangs there", str(wall.sheets()))
	var spots: Array[Vector3] = []
	for id: String in Zeb.order():
		var sheet: String = WallSheets.CALL + id
		_check(wall.has_sheet(sheet), "so does " + sheet, str(wall.sheets()))
		if not wall.has_sheet(sheet):
			continue
		_check(not spots.has(wall.at(sheet)), sheet + " has a place of its own")
		spots.append(wall.at(sheet))
		if DisplayServer.get_name() != "headless":
			_check(wall.pictures[sheet][2] != null, sheet + " has a picture")
		var asked: String = await _look_at(wall, sheet, 1.5)
		_check(asked == "Look at the drawing of " + (_game.get("_desk") as Desk).sheet_name(sheet), "one may read " + sheet, asked)
		await _picture("near_" + sheet.replace(":", "_"))
		await _click()
		_check(_game.get("_open_sheet") == folder and folder.is_open, sheet + " opens the sheet from his folder")
		_check(str((folder.get("_ids") as Array)[int(folder.get("_at"))]) == id and (folder.get("_ids") as Array).size() == Zeb.order().size(), "with it on top and the others under it", str(folder.get("_ids")))
		await _picture("open_" + sheet.replace(":", "_"))
		folder.close_sheet()
		await _wait(0.5)
	var player: Player = _game.get_node("Player") as Player
	var middle: Vector3 = wall.to_global(Vector3(2.0, 1.75, 0))
	player.camera().look_at_from_position(wall.to_global(Vector3(1.7, 1.62, 2.3)), middle, Vector3.UP)
	await _wait(0.5)
	await _picture("office_zeb")


func _in_the_garage() -> void:
	var wall: PaperWall = _game.get_node("Firm/Papers") as PaperWall
	_check(wall.visible and not wall.has_sheet("garage") and not wall.has_sheet("clinic"), "before there is an office they hang in the garage", str(wall.sheets()))
	var asked: String = await _look_at(wall, "clinic", 1.5)
	_check(asked == "Tape up the drawing of the clinic", "with a place for the new one", asked)
	await _click()
	_check(wall.has_sheet("clinic"), "a click puts it up there too")
	for sheet: String in wall.sheets():
		asked = await _look_at(wall, sheet, 1.5)
		_check(asked == "Look at the drawing of " + (_game.get("_desk") as Desk).sheet_name(sheet), "one may read %s in the garage" % sheet, asked)
	await _picture("garage_wall")
	# What the tubes throw on it is theirs: it is out whenever they are, in the night, at the switch and when the street is dark.
	var spill: Light3D = _game.get_node("Lights/ByTheDrawingsLight") as Light3D
	var season: Node = _game.get("_season") as Node
	_check(spill.visible and spill.light_energy > 0.1, "the tubes reach the drawings", str(spill.light_energy))
	var lit: float = spill.light_energy
	spill.light_energy = 0.0
	await _picture("garage_wall_before")
	spill.light_energy = lit
	for how: String in ["the switch", "the night", "the power cut"]:
		if how == "the switch":
			season.call("set_tube", false, false)
		elif how == "the night":
			season.call("set_night", true)
		else:
			season.call("set_power", false, PackedStringArray(), true)
		await _wait(0.3)
		_check(not spill.visible or spill.light_energy < 0.001, "nothing of it is left after " + how, str(spill.light_energy))
		if how == "the switch":
			season.call("set_tube", true, false)
		elif how == "the night":
			season.call("set_night", false)
		else:
			season.call("set_power", true, PackedStringArray(), true)
		await _wait(0.3)
		_check(spill.visible and absf(spill.light_energy - lit) < 0.01, "and it is back again", str(spill.light_energy))


## Every word is on the paper, and clear of every other word.
func _check_words(sheet: SketchSheet, label: String) -> bool:
	var ok: bool = not sheet.words_on_it().is_empty()
	var words: Array[Dictionary] = sheet.words_on_it()
	var paper := Rect2(Vector2.ZERO, SketchSheet.SIZE / float(sheet.get("_zoom")))
	for i: int in words.size():
		if not paper.encloses(words[i]["rect"]):
			ok = false
			print("    %s: '%s' is outside the paper" % [label, words[i]["text"]])
		for j: int in i:
			if (words[i]["rect"] as Rect2).intersects(words[j]["rect"]):
				ok = false
				print("    %s: '%s' lies on '%s'" % [label, words[i]["text"], words[j]["text"]])
	if WallSheets.is_customer(_state(), label):
		ok = ok and words.all(func(word: Dictionary) -> bool: return (word["rect"] as Rect2).end.y * SketchSheet.CARD_ZOOM < SketchSheet.STRIP_HIGH)
	return ok
