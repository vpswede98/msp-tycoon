extends "res://tests/office_evening_smoke.gd"
## Somebody rings about their network, and the player sits at the office. Is there anything in the room that shows it? The test
## knows nothing of how: it asks every thing that can be clicked, clicks it, and looks whether a drawing of that place opens.
##
##   godot --headless --audio-driver Dummy --path . --script res://tests/office_lookup_smoke.gd [-- <folder> <a save>]

const CUSTOMERS: Dictionary = {"clinic": "clinic", "mill": "sawmill"}


func _run(save: String) -> void:
	if save == "":
		var made: Object = (load("res://tests/case_sawmill.gd") as GDScript).new()
		var h: GameHost = made.call("shown_round") as GameHost
		h.submit(LookCommand.new("m_office"))
		h.submit(GoCommand.new("office"))
		h.submit(GoCommand.new("garage"))
		GarageGame.SaveFileScript.write(h.to_save(), GarageGame.save_path)
	else:
		DirAccess.copy_absolute(save, ProjectSettings.globalize_path(GarageGame.save_path))
	_game = (load("res://game/garage/garage.tscn") as PackedScene).instantiate() as GarageGame
	root.add_child(_game)
	await _wait(3.0)
	await _free()
	var places: Places = _game.get("_places") as Places
	if places.at != OutWork.OFFICE:
		await places.outing.go(OutWork.OFFICE)
		await _free()
	var sketch: SketchSheet = _game.get("_sketch_sheet") as SketchSheet
	for customer: String in CUSTOMERS:
		var shown: bool = false
		for node: Node in get_nodes_in_group("interactable"):
			var spot := node as Interactable
			if shown or spot.kind != "thing" or not spot.enabled or not spot.is_visible_in_tree():
				continue
			var words: String = str((_game.call("_prompt_for", spot) as Array)[0]).to_lower()
			if not words.contains("drawing") or not words.contains(str(CUSTOMERS[customer])):
				continue
			_game.call("_use", spot)
			await _wait(0.6)
			shown = sketch.is_open and not sketch.words_on_it().is_empty()
			if _game.get("_open_sheet") != null:
				(_game.get("_open_sheet") as Sheet).close_sheet()
			await _wait(0.5)
		_check(shown, "the drawing of the %s can be looked up at the office" % CUSTOMERS[customer])
	print("OFFICE LOOKUP %d checks, %d failed" % [_checks, _failed])
	_game.queue_free()
	await process_frame
	await process_frame
	for file: String in DirAccess.get_files_at(FOLDER):
		DirAccess.remove_absolute(FOLDER.path_join(file))
	quit(1 if _failed > 0 else 0)
