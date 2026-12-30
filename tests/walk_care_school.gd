extends "res://tests/walk_school.gd"
## Plays the fifth evening of the clinic's autumn from the papers on the hooks: Tomas is called from his own, and the school is put right.
##
##   godot --path . --script res://tests/walk_care_school.gd -- <folder for pictures> 1920x1080 card|own
##
## card   what the card says: Agneta, the front row, the addresses, one that asks again, the password, and Agneta again
## own    straight to the box, the password first, the game left and started again in the middle, and Agneta only when it is done


func _initialize() -> void:
	SAVE_DIR += "_%d" % OS.get_process_id()
	super()


func _run() -> void:
	if DisplayServer.get_name() == "headless":
		Engine.time_scale = 3.0
	await wait(0.3)
	await stop_game()
	var story: RefCounted = (load("res://tests/case_care.gd") as GDScript).new()
	var h: GameHost = story.call("at", 5) as GameHost
	print("        starts on ", h.get_state()["firm"]["date"]["text"], ", step ", Guide.step(h.get_state()))
	check("the start can be saved", SaveFile.write(h.to_save(), SAVE))
	shot_number = 1
	await start_game()
	player = game.get_node("Player") as Player
	await wait(2.0)
	print("        card: ", card_text())
	await call("_" + mode)
	print("WALK_CARE_SCHOOL %s passed=%d failed=%d" % [mode, passed, failed])
	await stop_game()
	DirAccess.remove_absolute(GameSettings.path)
	clean_up()
	quit(1 if failed > 0 else 0)


func care() -> Dictionary:
	return firm()["care"] as Dictionary


func _state_of(id: String) -> String:
	for one: Dictionary in firm()["errands"]["papers"]:
		if str(one["id"]) == id:
			return str(one["state"])
	return ""


func _card() -> void:
	await home_to("office")
	await wait(1.0)
	await snap("hooks")
	await use_spot("errand", "hook_care_tomas")
	check("his paper is up", page().is_open)
	await _on_paper(page(), "Tomas's paper")
	await snap("paper_tomas")
	await choose_on_page("Call")
	check("he answers", await until(func() -> bool: return talk().is_open))
	for line: String in ["old", "take"]:
		print("        Tomas: ", await say(line))
	await snap("tomas")
	if talk().is_open:
		await end_talk()
	await use_spot("errand", "hook_care_tomas")
	await snap("paper_tomas_rung")
	await esc_closes_page()
	await use_spot("errand", "hook_care_school")
	await _on_paper(page(), "the school's paper")
	await snap("paper_school")
	await choose_on_page("Drive there")
	check("the map comes up", places().outing.map.is_open)
	await _click_map("school")
	check("at the school", await until(func() -> bool: return places().at == "school" and not bool(game.get("_day_busy")), 40.0))
	await wait(1.2)
	await snap("school")
	_signs()
	await now_at("paper_school")
	print("        card: ", card_text())
	await _agneta(["prison/how", "prison/who", "prison/password"], "agneta_first")
	await _sit_at("s_pc12")
	await wait(1.0)
	await snap("front_row")
	await stand()
	await _range()
	print("        card: ", card_text())
	await _open_box()
	await _to_inside()
	await _password()
	check("the paper is done", _state_of("care_school") == "done", _state_of("care_school"))
	await _she_saw()
	await snap("page_after")
	await tap(KEY_ESCAPE)
	await wait(0.6)
	print("        step ", step(), ": ", card_text())
	await _agneta([], "agneta_done")
	await wait(0.6)
	print("        step ", step(), ": ", card_text())
	await home_to("garage")
	await wait(1.0)
	print("        step ", step(), ": ", card_text())
	await snap("home")


func _own() -> void:
	await home_to("school")
	await wait(0.5)
	await _open_box()
	await _to_inside()
	await _press_password()
	check("the password alone is not enough", _state_of("care_school") == "open")
	await tap(KEY_ESCAPE)
	await wait(0.5)
	var before: String = JSON.stringify([care(), step()])
	game.call("_save")
	await stop_game()
	await start_game()
	player = game.get_node("Player") as Player
	await wait(2.5)
	check("still at the school", places().at == "school", places().at)
	check("as it was", JSON.stringify([care(), step()]) == before)
	_signs()
	await _range()
	await wait(0.4)
	check("the paper is done", _state_of("care_school") == "done", _state_of("care_school"))
	await _she_saw()
	print("        step ", step(), ": ", card_text())
	await _agneta([], "agneta_done")
	await home_to("garage")
	print("        step ", step(), ": ", card_text())


## She stands there and has tried one of them herself.
func _she_saw() -> void:
	check("she says so", await until(func() -> bool: return line_text() != "", 3.0), line_text())
	await wait(3.0)
	print("        aloud: ", line_text())
	await snap("she_saw")


func esc_closes_page() -> void:
	await tap(KEY_ESCAPE)
	await wait(0.5)


## What the pupil has put up hangs there, on the door and on the cabinet, and is flat against both.
func _signs() -> void:
	var room: Node = places().current()
	var hung: Node3D = room.find_child("PrisonSign", true, false) as Node3D
	var label: Node3D = room.find_child("BoxAddress", true, false) as Node3D
	check("the sign is on the door", hung != null)
	check("the address is on the cabinet", label != null and str((label.get_child(0) as Label3D).text) == str(device("s_box")["lan"]["ip"]))
	if hung != null and label != null:
		print("        sign at %s, label at %s" % [hung.global_position, label.global_position])


func _agneta(lines: Array[String], picture: String) -> void:
	await use_spot("person", "agneta")
	check("Agneta talks", await until(func() -> bool: return talk().is_open))
	print("        Agneta: ", await hear_out())
	await snap(picture)
	for line: String in lines:
		print("        Agneta, %s: %s" % [line, await say(line)])
	await snap(picture + "_said")
	for row: Node in (talk().get("_rows") as Node).get_children():
		if not (row as Button).disabled and not row.is_queued_for_deletion() and str(row.get_meta("id")).contains("own_password"):
			print("        Agneta: ", await say(str(row.get_meta("id"))))
			break
	if talk().is_open:
		await end_talk()


func _range() -> void:
	await _open_box()
	await _to_inside()
	await snap("inside")
	var fields: Dictionary = sheet("_router5_sheet").get("_dhcp")
	await fill(edit_of(fields, "first"), str(care()["school"]["before_first"]))
	await fill(edit_of(fields, "last"), str(care()["school"]["before_last"]))
	await _press_lending()
	await wait(0.8)
	check("the front row has not asked again", (firm()["school"]["can_ask"] as Array).size() == 4, str(firm()["school"]["can_ask"]))
	await snap("range")
	await esc_closes_page()
	print("        card: ", card_text())
	await _renew_one()
	check("all sixteen", (firm()["school"]["stopped"] as Dictionary).is_empty(), str(firm()["school"]["stopped"]))


func _password() -> void:
	await _press_password()


func _press_password() -> void:
	var button: Button = sheet("_router5_sheet").get("_page_go") as Button
	check("the button for a password is there", button != null and button.is_visible_in_tree())
	if button == null:
		return
	await _into_view(button)
	await mouse(centre_of(button))
	await wait(0.4)
	check("nothing is changed while nothing is typed", str(device("s_box")["password"]) == "")
	check("and it says why", str((sheet("_router5_sheet").get("_status") as Label).text) != "")
	await mouse(centre_of(sheet("_router5_sheet").get("_page_word") as Control))
	await type("Elljusspar 2,5 km")
	check("but not about the next one", str((sheet("_router5_sheet").get("_status") as Label).text) == "")
	await wait(0.3)
	await snap("password_typed")
	await mouse(centre_of(button))
	await wait(0.6)
	await snap("password_changed")
	check("it has one of its own", str(device("s_box")["password"]) != "", str(device("s_box")["password"]))


## Scrolled to with the wheel, as anybody does.
func _into_view(control: Control) -> void:
	var around: Node = control.get_parent()
	while around != null and not around is ScrollContainer:
		around = around.get_parent()
	if around == null:
		return
	var shown: ScrollContainer = around as ScrollContainer
	for i: int in 40:
		if shown.get_global_rect().encloses(control.get_global_rect()):
			return
		for down: bool in [true, false]:
			var wheel := InputEventMouseButton.new()
			wheel.button_index = MOUSE_BUTTON_WHEEL_DOWN
			wheel.pressed = down
			wheel.position = root.get_final_transform() * centre_of(shown)
			wheel.global_position = wheel.position
			Input.parse_input_event(wheel)
		await process_frame
