extends "res://tests/walk_care_fix.gd"
## Plays the two evenings of the start lamp with mouse and keyboard: from Micke's note on the counter to a green lamp in the window, and
## from a red one to a plug that is back in at the clinic.
##
##   godot --path . --script res://tests/walk_care_lamp.gd -- <folder for pictures> 1920x1080 lamp_hang
##
## lamp_hang   the note, the lamp put back once and then hung up, a watch on the clinic from PC-1, and green in the window
## lamp_red    red when the player comes in, the call, the question about the plug, green again, and the card

const LAMP := "start_lamp"


func _run() -> void:
	if DisplayServer.get_name() == "headless":
		Engine.time_scale = 3.0
	await wait(0.3)
	await stop_game()
	var story: RefCounted = (load("res://tests/case_care_c3.gd") as GDScript).new()
	var h: GameHost = story.call("at", "watched" if mode == "lamp_red" else "lamp") as GameHost
	story.call("go", h, "garage")
	print("        starts on ", h.get_state()["firm"]["date"]["text"], ", step ", Guide.step(h.get_state()))
	check("the start can be saved", SaveFile.write(h.to_save(), SAVE))
	shot_number = 1
	await start_game()
	player = game.get_node("Player") as Player
	await wait(2.0)
	if has_method("_" + mode):
		await call("_" + mode)
	else:
		check("there is a walk called " + mode, false)
	print("WALK_CARE_LAMP %s passed=%d failed=%d" % [mode, passed, failed])
	await stop_game()
	DirAccess.remove_absolute(GameSettings.path)
	clean_up()
	quit(1 if failed > 0 else 0)


func lamp() -> Dictionary:
	return care()["lamp"] as Dictionary


func our_office() -> OfficePlay:
	return play() as OfficePlay


func lamp_view() -> StartLampView:
	return (our_office().room as OfficeRoom).start_lamp()


func watch_state(id: int) -> String:
	for one: Dictionary in care()["watches"]:
		if int(one["id"]) == id:
			return str(one["state"])
	return ""


func is_quiet() -> bool:
	return not bool(game.get("_day_busy"))


## A choice on the strip. What comes after it is up to the caller.
func pick(id: String) -> void:
	await hear_out()
	await wait(0.6 * Engine.time_scale)          # sooner than that is the same click
	for row: Node in (talk().get("_rows") as Node).get_children():
		if str(row.get_meta("id", "")) == id and not (row as Button).disabled:
			await mouse(centre_of(row as Control))
			await wait(0.4)
			return
	check("'%s' can be chosen" % id, false, str((talk().get("_rows") as Node).get_children().map(func(row: Node) -> String: return str(row.get_meta("id", "")))))


# ---------------------------------------------------------------------------
# The first evening

func _read_the_note() -> void:
	await use_spot("lamp_note", "lamp_note", "note_on_the_lamp")
	check("Micke's note can be read", sheet("_paper_sheet").is_open)
	await _on_paper(sheet("_paper_sheet"), "Micke's note")
	await snap("note")
	await tap(KEY_ESCAPE)
	await wait(0.6)
	check("and is put down", not sheet("_paper_sheet").is_open)


func _hang_it() -> void:
	await use_spot("lamp", LAMP, "lamp_on_the_counter")
	check("it is in the arms", our_office().lamp.is_held())
	check("the card says where it goes", card_text() != "", card_text())
	await wait(0.5)
	await snap("in_the_arms")
	await click_world(MOUSE_BUTTON_RIGHT)
	await wait(0.5)
	check("the right button puts it back", not our_office().lamp.is_held() and not bool(lamp()["hangs"]))
	await use_spot("lamp", LAMP)
	check("and it is lifted again", our_office().lamp.is_held())
	await use_spot("put", LAMP, "the_hooks")
	check("it hangs", bool(lamp()["hangs"]) and not our_office().lamp.is_held() and not player.carrying)
	check("no lamp is lit yet", lamp_view().is_hanging() and lamp_view().shown(1) == Watch.DARK, lamp_view().shown(1))
	await wait(1.5)
	await snap("in_the_window")


func _set_the_watch() -> void:
	await sit("pc1")
	await open_window("server")
	var window: Control = pc().get("_server") as Control
	if str(window.get("_connected_ip")) == "":
		await screen_edit(window.get("_address") as LineEdit, str(device("server")["ports"]["eth0"]["ip"]))
		await screen_press("pc1", "Connect")
		await wait(0.8)
	await screen_press("pc1", "Watch")
	await wait(0.4)
	var row: Control = window.find_child("Lamp1", true, false) as Control
	check("there is a row for lamp 1", row != null and row.is_visible_in_tree())
	if row == null:
		return
	await snap("watch_page")
	await screen_edit(row.get_node("To") as LineEdit, GuideCare.clinic_ip(state()))
	await screen_edit(row.get_node("Label") as LineEdit, "clinic")
	await wait(0.6 * Engine.time_scale)
	await screen_click("pc1", centre_of(row.get_node("Save") as Control))
	check("the clinic answers", await until(func() -> bool: return watch_state(1) == Watch.OK), watch_state(1))
	await wait(0.4)
	await snap("watch_set")
	await stand()


func _lamp_hang() -> void:
	await now_at("lamp_ask")
	await home_to("office")
	await now_at("lamp_hang")
	await _read_the_note()
	await _hang_it()
	await now_at("lamp_watch")
	await home_to("garage")
	await now_at("lamp_watch")
	await _set_the_watch()
	check("the evening is done", (care()["done"] as Dictionary).has(Care.LAMP))
	await home_to("office")
	check("lamp 1 is green in the window", await until(func() -> bool: return lamp_view().shown(1) == Watch.OK, 6.0), lamp_view().shown(1))
	await wait(0.6)
	await snap("green")
	print("        step ", step(), ": ", card_text())


# ---------------------------------------------------------------------------
# The second evening

func _lamp_red() -> void:
	await now_at("lamp_red")
	check("nothing says who is there", not card_text().contains("cleaner"), card_text())
	await home_to("office")
	check("lamp 1 turns red", await until(func() -> bool: return lamp_view().shown(1) == Watch.NO, 6.0), lamp_view().shown(1))
	await now_at("lamp_call")
	await snap("red")
	await use_spot("phone", "", "phone_on_the_desk")
	check("somebody answers", await until(func() -> bool: return talk().is_open and talk().visible, 20.0))
	print("        The phone: ", await hear_out())
	await snap("on_the_phone")
	print("        The phone: ", await say("right"))
	await pick("plug")
	print("        The phone: ", await hear_out())
	check("the plug is back in", await until(func() -> bool: return watch_state(1) == Watch.OK, 6.0), watch_state(1))
	check("and the lamp turns green", await until(func() -> bool: return lamp_view().shown(1) == Watch.OK, 12.0), lamp_view().shown(1))
	await snap("green_again")
	check("she hangs up by herself", await until(func() -> bool: return not talk().is_open, 8.0))
	var card: Label = game.get("_day_label") as Label
	check("a card sums it up", await until(func() -> bool: return not is_quiet() and card.text != "", 10.0))
	print("        card: ", card.text)
	await snap("card")
	check("and then the room is back", await until(is_quiet, 30.0))
	check("the evening is done", (care()["done"] as Dictionary).has(Care.WATCHED) and bool(lamp()["called"]))
	check("nobody is called twice", spot_of("phone", "") == null)
	await snap("after")
