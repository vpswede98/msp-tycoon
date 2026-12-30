extends "res://tests/office_evening_smoke.gd"
## Micke sits under the drying hood in the running game. First nobody wakes him: the card of the next evening names his
## mail. Then the same evening again, and the player wakes him: he gets up and goes.
##
##   godot --headless --audio-driver Dummy --path . --script res://tests/office_micke_smoke.gd
##   godot --audio-driver Dummy --path . --resolution 1920x1080 --script res://tests/office_micke_smoke.gd -- <folder>


const OWN := "user://office_micke_smoke"


func _begin(saved: Dictionary) -> PlacePlay:
	GarageGame.SaveFileScript.write(saved, GarageGame.save_path)
	_game = (load("res://game/garage/garage.tscn") as PackedScene).instantiate() as GarageGame
	root.add_child(_game)
	await _wait(3.0)
	await _free()
	return (_game.get("_places") as Places).play()


func _hud_words() -> String:
	var hud: Object = _game.get("_hud") as Object
	return "%s / %s" % [(hud.get("_card_task") as Label).text, (hud.get("_card_where") as Label).text]


func _run(_save: String) -> void:
	DirAccess.make_dir_recursive_absolute(OWN)
	GameSettings.path = OWN + "/settings.cfg"
	GarageGame.save_path = OWN + "/save.json"
	var made: Object = (load("res://tests/test_early_evening.gd") as GDScript).new()
	var h: GameHost = made.call("_seated") as GameHost
	h.submit(PlugHoodCommand.new(true))
	var saved: Dictionary = h.to_save()
	var play: PlacePlay = await _begin(saved.duplicate(true))
	_check(play != null and (play.get("people") as Dictionary).has("micke"), "he sits there")
	_check(_hud_words().contains("woken"), "the card says what he asked for", _hud_words())
	await _picture("micke_sits")
	_game.get("_evenings").call("_end_day", int(_state()["firm"]["day"]) + 1)
	await _wait(3.0)
	await _picture("dark_card")
	await _free()
	await _wait(1.5)
	_check(_hud_words().contains("mail from"), "the next evening the card names the mail", _hud_words())
	await _picture("next_evening")
	_game.queue_free()
	await _wait(0.5)

	play = await _begin(saved)
	play.talk_to("micke")
	await _wait(1.0)
	var talks: Conversation = (_game.get("_places") as Places).talks
	await _picture("he_talks")
	(talks.sheet as Object).emit_signal("line_chosen", "wake")
	await _wait(1.0)
	await _picture("he_wakes")
	_check((play.get("people") as Dictionary).has("micke"), "he finishes what he says first")
	talks.sheet.call("close_sheet")
	await _wait(3.0)
	_check(not (play.get("people") as Dictionary).has("micke") and play.get("_seated") == null, "and then the chair is empty")
	_check(not _hud_words().contains("woken") and not _hud_words().contains("sitting"), "and the card knows it", _hud_words())
	await _picture("empty_chair")
	print("OFFICE MICKE %d checks, %d failed" % [_checks, _failed])
	_game.queue_free()
	await process_frame
	await process_frame
	for file: String in DirAccess.get_files_at(OWN):
		DirAccess.remove_absolute(OWN.path_join(file))
	quit(1 if _failed > 0 else 0)
