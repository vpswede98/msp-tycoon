extends "res://tests/walk_office.gd"
## Plays Zeb's calls with the mouse and the keyboard, in parts that can run side by side:
##
##   godot --path . --script res://tests/walk_zeb.gd -- <folder for screenshots> 1920x1080 <part>
##
## "ask"    his mail, the answer, and the florist from the first ring until he goes home. Everything is asked, and the game is left and
##          loaded again in the middle.
## "guess"  the driving school: bad advice first, half of it with the keyboard, no as an answer to his question, and home for the day.
## "bag"    the bowling hall, at our own office: boxes from his bag, put in and taken out again.

## "draw"   the shop that moves: a careful one asks where the sockets come out, and draws it so that it works at once. The game is left
##          and loaded in the middle of the drawing.
## "trust"  the same shop by somebody quick, who believes what the sockets say and lets Jocke warn in vain. Loaded after it is built.
## "odd"    the same shop drawn in a way that nobody would, and that works. Half of it with the keyboard.
## "first"  two customers in one evening: a careful one asks both, takes the router and goes to the bakery first. Loaded on the road.
## "fast"   the same evening by somebody quick: the cheap box, the petrol station first, and the addresses afterwards. Loaded at the bakery.
## "late"   the same with the keyboard, and with the wrong things first: he fetches the other box half way, and pulls about cables in the old one.
## "letter" the flower shop in October: the lines on the paper, in the wrong order first and then without a restart, so that he puts the old box back.
##          Loaded with that paper on the desk. The next paper is right.
## "cash"   the same by somebody who forgets the restart and the way back: the shop only takes cash until it is mended on the phone.

var case: RefCounted
var _seen_wrong: int = 0


func _run() -> void:
	await wait(0.3)
	await stop_game()
	process_frame.connect(func() -> void: could_not_save = could_not_save or SaveFile.last_error != "")
	case = (load("res://tests/case_zeb.gd") as GDScript).new()
	var h: GameHost
	if mode in ["letter", "cash"]:
		case = (load("res://tests/test_zeb_letter.gd") as GDScript).new()
		h = case.call("letter") as GameHost
		check("he is at the flower shop", (case.get("failures") as PackedStringArray).is_empty(), str(case.get("failures")))
	else:
		h = case.call("written") as GameHost if mode == "ask" else case.call("on_phone", {"guess": "driving", "bag": "bowling", "draw": "sewing", "trust": "sewing", "odd": "sewing", "first": "two", "fast": "two", "late": "two"}[mode]) as GameHost
	if mode == "bag" and str(h.get_state()["place"]["at"]) != OutWork.OFFICE:
		check("the office can be driven to", bool(h.submit(GoCommand.new(OutWork.OFFICE))["ok"]))
	SaveFile.write(h.to_save(), SAVE)
	Zeb.forced = 1
	OutWork.forced = 1
	MillWork.forced = 1
	Errands.forced = 0
	shot_number = 1
	await start_game()
	await wait(2.5)
	await call("_walk_" + mode)
	check("every save on the way was written", not could_not_save, SaveFile.last_error)
	print("WALK_ZEB %s passed=%d failed=%d" % [mode, passed, failed])
	await stop_game()
	DirAccess.remove_absolute(GameSettings.path)
	clean_up()
	quit(1 if failed > 0 else 0)


func zeb() -> Dictionary:
	return state()["firm"]["zeb"]


func call_now() -> Dictionary:
	return zeb()["call"]


func call_sheet() -> CallSheet:
	return (game.get("_zeb") as ZebPlay).sheet


func needs_ok() -> int:
	return (call_now()["needs"] as Array).filter(func(one: Dictionary) -> bool: return bool(one["ok"])).size()


# ---------------------------------------------------------------------------
# On the drawing

func on_paper(at: Vector2) -> Vector2:
	return call_sheet().paper.get_global_transform() * at


func spot_place(spot: String) -> Vector2:
	var one: Dictionary = call_sheet().paper.spot(spot)
	if one.is_empty():
		check("there is something called " + spot, false)
		return Vector2.ZERO
	var rect: Rect2 = one["rect"]
	return on_paper(rect.get_center() if spot.contains("/") else rect.position + Vector2(rect.size.x * 0.5, 9.0))


func point_at(spot: String) -> void:
	await mouse(spot_place(spot))
	await wait(0.2)


## Read on until he has said everything and it is drawn, as somebody who clicks when they have read.
func hear_him() -> void:
	for turn: int in 40:
		var sheet_now: CallSheet = call_sheet()
		if not sheet_now.is_waiting() and not sheet_now.strip.has_more() and not sheet_now.paper.is_busy():
			break
		await mouse(on_paper(Vector2(700, 40)))
		await wait(0.12)
	check("he comes to an end", not call_sheet().is_waiting() and not call_sheet().strip.has_more() and not call_sheet().paper.is_busy())
	await wait(0.35)


func rows() -> PackedStringArray:
	var out := PackedStringArray()
	if call_sheet().scrap.visible:
		for row: CallRow in call_sheet().scrap.rows:
			out.append(row.text)
	return out


func press_row(text: String) -> bool:
	await wait(0.48)
	for row: CallRow in call_sheet().scrap.rows + call_sheet().pad.rows:
		if row.is_visible_in_tree() and row.text.replace("\u00a0", " ") == text and not row.disabled:
			await mouse(row.get_global_transform() * Vector2(70, 16))
			return true
	check("one can say: " + text, false, str(rows()))
	return false


func ask_about(spot: String, text: String) -> void:
	await point_at(spot)
	var before: int = (call_now()["said"] as Array).size()
	if await press_row(text):
		await wait(0.15)
		check("he is asked: %s, %s" % [spot, text], (call_now().get("said", []) as Array).size() > before, str(rows()))
		await hear_him()


func pull(from: String, to: String) -> void:
	await pull_to(from, spot_place(to))


func pull_to(from: String, end: Vector2) -> void:
	await wait(0.48)
	var start: Vector2 = spot_place(from)
	await _button(start, true)
	for i: int in 9:
		await _move(start.lerp(end, float(i + 1) / 9.0))
	await _button(end, false)
	await wait(0.3)


func _move(where: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.position = root.get_final_transform() * where
	event.global_position = event.position
	event.button_mask = MOUSE_BUTTON_MASK_LEFT
	Input.parse_input_event(event)
	await process_frame


func _button(where: Vector2, down: bool) -> void:
	await _move(where)
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = down
	event.position = root.get_final_transform() * where
	event.global_position = event.position
	Input.parse_input_event(event)
	await process_frame


## Say it to him, and yes when he asks whether that is right.
func tell_him() -> void:
	await press_row("Do it like that.")
	await wait(0.15)
	await hear_him()
	if rows().has("Yes, do it."):
		await press_row("Yes, do it.")
		await wait(0.15)
		await hear_him()


# ---------------------------------------------------------------------------
# The phone

func phone_node() -> Node3D:
	return game.get_node("Mobile") as Node3D if game._places.is_garage() else game._places.current().get_node("ZebPhone") as Node3D


func look_at_phone() -> void:
	var at: Vector3 = phone_node().global_position
	var from := Vector3(0.05, 0, 0.75)
	if not game._places.is_garage():
		from = (game._places.current().get_node("Desk") as Node3D).global_basis * Vector3(0.0, 0, 0.75)
	await look(at + from, at)
	await wait(0.2)


func answer_phone() -> void:
	var play: ZebPlay = game.get("_zeb")
	check("the phone rings by itself", await until(func() -> bool: return bool(play.get("_ringing")), 9.0))
	await look_at_phone()
	await snap("phone_rings")
	check("the phone can be answered", prompt() == "Answer the phone", prompt())
	check("and is pointed out", Array(mark_texts()).has("the phone rings"), str(mark_texts()))
	await click_world()
	await wait(0.4)
	check("the drawing lies there", call_sheet().is_open and not call_now().is_empty())
	check("it has stopped ringing", not bool(play.get("_ringing")))
	await wait(0.9)
	await snap("he_begins")
	await wait(2.0)
	await snap("he_tells")
	await hear_him()
	await snap("he_has_told")


## A customer calls the firm, and Zeb is called and sent there.
func a_customer_calls() -> void:
	await days_until(func() -> bool: return not (zeb().get("wants", {}) as Dictionary).is_empty())
	check("nobody has sent him anywhere yet", not bool(zeb()["rings"]) and call_now().is_empty())
	check("the customer rings", await until(func() -> bool: return bool((game.get("_zeb") as ZebPlay).get("_ringing")), 9.0))
	await look_at_phone()
	await snap("a_customer_rings")
	check("it can be answered", prompt() == "Answer the phone", prompt())
	var wants: Dictionary = (zeb()["wants"] as Dictionary).duplicate(true)
	await click_world()
	await wait(0.6)
	var page: Sheet = game._errands.page
	check("they say what they want", page.is_open)
	await snap("what_they_want")
	await press(page, str(wants["answer"]))
	await wait(0.8)
	await look_at_phone()
	await snap("one_for_zeb")
	check("now Zeb can be called", prompt().begins_with("Call Zeb about"), prompt())
	await click_world()
	await wait(0.6)
	await snap("zeb_is_sent")
	await press(page, "Hang up")
	await wait(0.8)
	check("the sheet is put away", not page.is_open and Pointer.is_held())


func hang_up(text: String) -> void:
	await press_row(text)
	await wait(0.2)
	check("the call is over", call_now().is_empty())
	await hear_him()
	await snap("good_bye")
	await tap(KEY_ESCAPE)
	await wait(0.8)
	check("the drawing is put away", not call_sheet().is_open and game.get("_open_sheet") == null and Pointer.is_held())


# ---------------------------------------------------------------------------

func _walk_ask() -> void:
	check("he has written", str(zeb()["stage"]) == Zeb.ASKED)
	await expect_step("zeb_asks", "Zeb has written")
	await sit("pc1")
	await open_mail("zeb_work_1")
	await snap("his_mail")
	await screen_press("pc1", "Answer Zeb ...")
	await wait(0.6)
	var page: Sheet = game._errands.page
	check("every answer has its price", page.is_open and has_label(page, "Left for us"))
	await snap("answers")
	await press(page, "Your server is free, and you get paid by the hour.")
	await wait(0.7)
	check("it is agreed", str(zeb()["deal"]) == "both" and not page.is_open)
	var screen: PcScreen = game._monitors["pc1"].screen
	check("his answer is what the screen shows", str((screen._mails[screen._mail_at] as Dictionary)["id"]) == "zeb_work_1_said", str(screen._mails[screen._mail_at]))
	check("and Mail is in front, not the prompt", screen._active == "mail", screen._active)
	await snap("sent")
	await open_mail("zeb_work_1_said")
	await snap("he_answers")
	await stand()
	await a_customer_calls()
	await days_until(func() -> bool: return bool(zeb()["rings"]))
	await wait(1.0)
	await snap("the_phone_rings")
	await answer_phone()

	# A click beside everything, on the same thing twice, and with the right button.
	await point_at("f_box")
	check("one can ask about the box", rows().size() >= 4, str(rows()))
	await snap("box_questions")
	await point_at("f_box")
	check("the same click again puts it away", rows().is_empty())
	await point_at("f_till")
	await mouse(on_paper(Vector2(700, 740)))
	await wait(0.2)
	check("a click beside puts it away", rows().is_empty())
	await point_at("f_card/eth0")
	await mouse(on_paper(Vector2(700, 740)), MOUSE_BUTTON_RIGHT)
	await wait(0.2)
	check("the right button too", rows().is_empty())
	await pull_to("f_box/lan2", on_paper(Vector2(1000, 600)))
	check("a line to nowhere is said to be one", call_sheet().scrap.visible and rows() == PackedStringArray(["Never mind."]), str(rows()))
	await snap("line_to_nowhere")
	await press_row("Never mind.")

	# The phone lies on the desk for a moment. He does not begin from the start, and the card says to pick it up.
	await tap(KEY_ESCAPE)
	await wait(0.8)
	await look_at_phone()
	await snap("down_on_the_desk")
	await click_world()
	await wait(1.0)
	check("he is still there, and does not say all of it again", call_sheet().strip.shown_text().strip_edges() == "im still here", call_sheet().strip.shown_text())
	await hear_him()

	# Jocke is asked twice, with the key and with the mouse, and says two things.
	await wait(0.5)
	await tap(KEY_F1)
	await wait(0.3)
	var first: String = call_sheet().strip.shown_text()
	check("F1 is Jocke, and he begins with where to look", first.begins_with("The card machine and the counter stopped"), first)
	await hear_him()
	await snap("jocke_helps")
	await mouse(call_sheet().note.row.get_global_transform() * Vector2(60, 16))
	await wait(0.3)
	check("the next time he says the next thing", call_sheet().strip.shown_text() != first and call_sheet().strip.shown_text().contains("fibre box"), call_sheet().strip.shown_text())
	await hear_him()

	await ask_about("f_till/eth0", "Where does its cable go?")
	check("the line is drawn", (call_now()["drawing"]["lines"] as Array).size() == 1)
	await snap("one_cable")
	await point_at("f_box")
	await press_row("What goes in all the holes?")
	await wait(0.3)
	await snap("he_looks")
	await wait(1.6)
	await snap("he_tells_all")
	await hear_him()

	# The phone is put down, the game is left, and it goes on where it was.
	var said_before: int = (call_now()["said"] as Array).size()
	await tap(KEY_ESCAPE)
	await wait(0.8)
	check("Esc puts the phone down, and he is still there", not call_sheet().is_open and not call_now().is_empty() and Pointer.is_held())
	await look_at_phone()
	await snap("phone_put_down")
	check("the phone can be picked up again", prompt() == "Pick up the phone again", prompt())
	await stop_game()
	await start_game()
	await wait(2.5)
	check("the saved game is in the middle of the call", (call_now()["said"] as Array).size() == said_before)
	await look_at_phone()
	check("the phone can be picked up after loading", prompt() == "Pick up the phone again", prompt())
	await click_world()
	await wait(0.6)
	await hear_him()
	check("the drawing is as it was", call_sheet().is_open and (call_now()["drawing"]["lines"] as Array).size() >= 3)

	await _ask_everything()
	check("everything on the pad has been asked", (call_now()["can_ask"] as Array).all(func(one: Dictionary) -> bool: return str(one["about"]) != "customer" or bool(one["asked"])))
	check("what has to work is known, and does not", (call_now()["needs"] as Array).size() == 3 and needs_ok() == 0)
	await point_at("f_till")
	await press_row("Can it reach ...")
	await wait(0.3)
	await snap("point_out_which")
	await point_at("f_back")
	await wait(0.2)
	await hear_him()
	check("he tried from the counter to the back room", (call_now()["drawing"]["tried"] as Array).any(func(one: Dictionary) -> bool: return str(one["from"]) == "f_till" and str(one["to"]) == "f_back"))
	await point_at("f_box/lan2")
	await snap("cable_in_two")
	await point_at("f_box/lan2")
	await pull("f_box/lan2", "f_box/wan")
	check("the suggestion is drawn, and nothing is done yet", rows() == PackedStringArray(["Do it like that.", "No. Take it off."]) and call_sheet().paper.has_wish() and int(call_now()["tries"]) == 0, str(rows()))
	await wait(0.9)
	await snap("suggestion")
	await press_row("No. Take it off.")
	check("it can be rubbed out", not call_sheet().paper.has_wish() and rows().is_empty())
	await pull("f_box/lan2", "f_box/wan")
	await tell_him()
	await snap("it_works")
	check("it works", bool(call_now()["works"]) and needs_ok() == 3)
	await hang_up("Good. You can go home.")
	check("the call is in the book of calls", (zeb()["calls"] as Array).size() == 1)
	await _look_in_folder()


## Every question there is, once, by pointing at everything.
func _ask_everything() -> void:
	for turn: int in 100:
		var next: Dictionary = {}
		for one: Dictionary in call_now()["can_ask"]:
			if not bool(one["asked"]) and (str(one["what"]) != "reach" or str(one["to"]) == "internet"):
				next = one
				break
		if next.is_empty():
			check("everything has been asked after %d questions" % turn, true)
			return
		var before: int = (call_now()["said"] as Array).size()
		var about: String = next["about"]
		var what: String = next["what"]
		if about == "customer":
			for one: Dictionary in call_now()["customer_asks"]:
				if str(one["what"]) == what:
					await press_row(str(one["text"]))
		else:
			var paper: CallPaper = call_sheet().paper
			var alone: bool = paper.layout.things.has(about) and CallLayout.ONE_CABLE.has(str(paper.layout.things[about]["look"]))
			var spot: String = about
			if about == "place":
				spot = "room:" + str(call_now()["drawing"]["rooms"][0]["id"])
			elif alone and what in ["goes", "lamps"]:
				spot = str(paper.layout.things[about]["ends"][0]["id"])
			await point_at(spot)
			var row: CallRow = null
			var words: PackedStringArray = {"goes": ["Where does its cable go?", "What goes in here?", "Where does this one go?"], "all": ["What goes in all the holes?"], "says": ["What does it say on it?"], "lamps": ["Which lamps are lit?", "Is there a lamp by the cable?"],
					"address": ["What address does it have?"], "reach": ["Does it get out on the internet?"], "around": ["What else is there?"]}[what]
			for one: CallRow in call_sheet().scrap.rows:
				if words.has(one.text):
					row = one
			check("%s about %s stands there" % [what, about], call_sheet().scrap.visible and row != null, str(rows()))
			if row == null:
				return
			await press_row(row.text)
		await wait(0.1)
		if (call_now()["said"] as Array).size() <= before:
			check("%s about %s is asked" % [what, about], false)
			return
		await hear_him()
	check("there is an end to what can be asked", false)


func _look_in_folder() -> void:
	var folder: Node3D = (game.get("_zeb") as ZebPlay).get("_folder") as Node3D
	check("there is a folder", folder != null)
	if game._places.is_garage():
		var told: bool = false
		for turn: int in 100:
			told = told or str((game.get("_hud") as Hud).call("spoken_text")).contains("red folder")
			await wait(0.25)
		check("Jocke says where it is the first time, and not again", told == ((zeb()["calls"] as Array).size() == 1 and call_now().is_empty()))
	if folder == null:
		return
	var from := Vector3(0.1, 0, 0.7) if game._places.is_garage() else (game._places.current().get_node("Desk") as Node3D).global_basis * Vector3(0.1, 0, 0.75)
	await look(folder.global_position + from, folder.global_position)
	await wait(0.2)
	await snap("folder")
	check("it can be opened", prompt() == "Look at the drawings from Zeb's calls", prompt())
	await click_world()
	await wait(0.7)
	var drawings: Sheet = (game.get("_zeb") as ZebPlay).drawings
	check("the drawing lies in it", drawings.is_open)
	await snap("folder_open")
	if (zeb()["drawings"] as Dictionary).size() > 1:
		await press(drawings, "The next drawing")
		await wait(0.3)
		await snap("folder_next")
	await tap(KEY_ESCAPE)
	await wait(0.6)
	check("Esc puts it back", not drawings.is_open and Pointer.is_held())


# ---------------------------------------------------------------------------

## An arrow until this is pointed at, as somebody with a keyboard does it.
func go_to(spot: String) -> void:
	for turn: int in 30:
		if call_sheet().paper.pointed() == spot:
			return
		var paper: CallPaper = call_sheet().paper
		var from: Vector2 = Vector2(200, 80) if paper.pointed() == "" else (paper.spot(paper.pointed())["rect"] as Rect2).get_center()
		var way: Vector2 = (paper.spot(spot)["rect"] as Rect2).get_center() - from
		var was: String = paper.pointed()
		await tap((KEY_RIGHT if way.x > 0.0 else KEY_LEFT) if absf(way.x) > absf(way.y) else (KEY_DOWN if way.y > 0.0 else KEY_UP))
		if paper.pointed() == was:
			await tap((KEY_DOWN if way.y > 0.0 else KEY_UP) if absf(way.x) > absf(way.y) else (KEY_RIGHT if way.x > 0.0 else KEY_LEFT))
	check("the arrows come to " + spot, call_sheet().paper.pointed() == spot, call_sheet().paper.pointed())


## With the keyboard: down to this line, and enter.
func key_row(text: String) -> void:
	await wait(0.48)
	for turn: int in 9:
		var on: Control = root.gui_get_focus_owner()
		if on is CallRow and (on as CallRow).text == text:
			await tap(KEY_ENTER)
			await wait(0.15)
			return
		await tap(KEY_DOWN)
	check("the keyboard comes to " + text, false, str(rows()))


func key_on() -> void:
	for turn: int in 40:
		if not call_sheet().is_waiting() and not call_sheet().strip.has_more() and not call_sheet().paper.is_busy():
			break
		await tap(KEY_SPACE)
		await wait(0.1)
	await wait(0.35)


func _walk_guess() -> void:
	check("he is on the phone already", not call_now().is_empty())
	await look_at_phone()
	await click_world()
	await wait(0.6)
	await key_on()
	check("the call goes on", call_sheet().is_open)
	# What the customer thinks: theory computer 2 takes the printer.
	await point_at("d_two/eth0")
	await press_row("Take this cable out.")
	await wait(0.9)
	await snap("take_it_out")
	await press_row("Do it like that.")
	await wait(0.15)
	await hear_him()
	check("he asks first", not (call_now()["asks"] as Dictionary).is_empty() and rows().has("No, leave it as it is."), str(rows()))
	await snap("you_sure")
	await press_row("No, leave it as it is.")
	await wait(0.3)
	check("no is an answer", rows().is_empty() and not call_sheet().paper.has_wish() and int(call_now()["tries"]) == 0)
	await point_at("d_two/eth0")
	await press_row("Take this cable out.")
	await tell_him()
	check("he did it, and it did not help", int(call_now()["tries"]) == 1 and not bool(call_now()["works"]))
	await snap("cable_is_out")
	# And back in another hole, by mouse, from the computer to the box.
	await pull("d_two/eth0", "d_switch/8")
	await tell_him()
	check("it hangs in number 8 now", (call_now()["drawing"]["lines"] as Array).any(func(line: Dictionary) -> bool: return [str(line["a"]), str(line["b"])].has("d_switch/8")), str(call_now()["drawing"]["lines"]))
	await snap("in_another_hole")

	# The rest with the keyboard.
	await tap(KEY_RIGHT)
	await go_to("d_two")
	await tap(KEY_ENTER)
	await wait(0.2)
	check("enter asks about it", rows().has("What address does it have?"), str(rows()))
	await key_row("What address does it have?")
	await key_on()
	await snap("address_by_keyboard")
	check("he read it out", (call_now()["drawing"]["things"] as Array).any(func(one: Dictionary) -> bool: return str(one["id"]) == "d_two" and bool(one["address"]["known"])))
	await go_to("d_two")
	await tap(KEY_ENTER)
	await key_row("Give it an address like ...")
	await wait(0.3)
	await snap("like_which")
	await go_to("d_print")
	await tap(KEY_ENTER)
	await wait(0.4)
	check("a computer like the printer, that is a suggestion", rows().has("Do it like that."), str(rows()))
	await tap(KEY_ESCAPE)
	await wait(0.2)
	check("Esc rubs it out and keeps the phone", call_sheet().is_open and rows().is_empty() and not call_sheet().paper.has_wish())
	await go_to("d_print")
	await tap(KEY_ENTER)
	await key_row("Give it an address like ...")
	await go_to("d_one")
	await tap(KEY_ENTER)
	await wait(0.9)
	await snap("printer_like_one")
	await key_row("Do it like that.")
	await key_on()
	if rows().has("Yes, do it."):
		await key_row("Yes, do it.")
		await key_on()
	check("the printer has another address", int(call_now()["tries"]) >= 2)
	await snap("printer_moved")
	# Home for the day, and he rings again.
	await hang_up("Leave it for today. Go home, and call me when you're back there.")
	await _look_in_folder()
	await days_until(func() -> bool: return bool(zeb()["rings"]))
	await wait(1.0)
	await answer_phone()
	check("what was drawn yesterday is still there", (call_now()["drawing"]["things"] as Array).size() >= 4 and (call_now()["drawing"]["lines"] as Array).size() >= 1)
	await point_at("d_two")
	await press_row("Let it ask for an address by itself.")
	await wait(0.8)
	await snap("ask_by_itself")
	await tell_him()
	check("now it works", bool(call_now()["works"]), str(call_now()["needs"]))
	await snap("it_works")
	await hang_up("Good. You can go home.")


# ---------------------------------------------------------------------------

func _walk_bag() -> void:
	check("we are at the office", game._places.at == OutWork.OFFICE)
	await look_at_phone()
	await snap("office_phone")
	check("the phone lies on the desk there too", prompt() == "Pick up the phone again", prompt())
	await click_world()
	await wait(0.6)
	await hear_him()
	await press_row("What has to work?")
	await wait(0.1)
	await hear_him()
	await snap("bag")
	# A click on the box in the bag, and then on where it goes.
	await press_row("Tallnet S8, 249 kr")
	await wait(0.3)
	await snap("where_does_it_go")
	await mouse(on_paper(Vector2(700, 800)))
	await wait(0.2)
	check("a click beside puts it back in the bag", rows().is_empty())
	# Dragged from the bag to the kiosk computer.
	var row: CallRow = null
	for one: CallRow in call_sheet().pad.rows:
		if one.text.begins_with("Tallnet S8"):
			row = one
	await wait(0.48)
	var from: Vector2 = row.get_global_transform() * Vector2(80, 50)
	await _button(from, true)
	for i: int in 8:
		await _move(from.lerp(spot_place("b_kiosk"), float(i + 1) / 8.0))
	await _button(spot_place("b_kiosk"), false)
	await wait(2.6)
	check("the box is drawn where it would stand", rows().has("Do it like that."), str(rows()))
	await snap("box_suggested")
	await tell_him()
	check("it is in use", (call_now()["bag"] as Array).any(func(one: Dictionary) -> bool: return bool(one["used"])), str(call_now()["bag"]))
	await snap("box_is_in")
	await point_at("b_s8")
	await press_row("Take it out again.")
	await wait(0.7)
	await snap("take_it_back")
	await tell_him()
	check("it is in the bag again", (call_now()["bag"] as Array).all(func(one: Dictionary) -> bool: return not bool(one["used"])))
	await press_row("Tallnet S8, 249 kr")
	await wait(0.2)
	await point_at("b_kiosk")
	await tell_him()
	await ask_about("room:" + str(call_now()["drawing"]["rooms"][0]["id"]), "What else is there?")
	await ask_about("b_box", "What goes in all the holes?")
	await snap("shoe_counter")
	await point_at("b_card/eth0")
	await press_row("This one should go to ...")
	await wait(0.3)
	await snap("point_out_a_hole")
	await point_at("b_s8")
	await wait(0.9)
	await snap("card_to_the_box")
	await tell_him()
	await snap("bowling_works")
	check("the card machine works", bool(call_now()["works"]), str(call_now()["needs"]))
	await hang_up("Good. You can go home.")
	check("three calls", (zeb()["calls"] as Array).size() == 3)
	await _look_in_folder()


# ---------------------------------------------------------------------------
# The shop that moves: first there is only a paper

func lines() -> Array:
	var out: Array = []
	for one: Dictionary in call_now()["drawing"]["lines"]:
		if str(one["known"]) == "told":
			var pair: Array = [str(one["a"]), str(one["b"])]
			pair.sort()
			out.append("%s|%s" % pair)
	return out


func has_line(a: String, b: String) -> bool:
	var pair: Array = [end_id(a), end_id(b)]
	pair.sort()
	return lines().has("%s|%s" % pair)


func end_id(what: String) -> String:
	return call_sheet()._end_of(what)


## A line on the paper. Nothing is asked and nothing is waited for.
func draw_line(a: String, b: String) -> void:
	await pull(end_id(a), end_id(b))
	check("a line from %s to %s" % [a, b], has_line(a, b), str(lines()))
	check("and it was only drawn, without a question", not call_sheet().scrap.visible, str(rows()))


func carry(from: Vector2, to: Vector2, picture: String) -> void:
	await wait(0.48)
	await _button(from, true)
	for i: int in 9:
		await _move(from.lerp(to, float(i + 1) / 9.0))
	if picture != "":
		await wait(0.15)
		await snap(picture)
	await _button(to, false)
	await wait(0.4)


func middle_of(thing: String) -> Vector2:
	return on_paper((call_sheet().paper.layout.bodies[thing] as Rect2).position + Vector2(200, 30))


func room_of(thing: String) -> String:
	for one: Dictionary in call_now()["drawing"]["things"]:
		if str(one["id"]) == thing:
			return str(one["room"])
	return "?"


func bag_row() -> Vector2:
	for one: CallRow in call_sheet().pad.rows:
		if one.text.begins_with("Tallnet S8"):
			return one.get_global_transform() * Vector2(80, 50)
	return Vector2.ZERO


func pick_up_again() -> void:
	await look_at_phone()
	check("the phone can be picked up again", prompt() == "Pick up the phone again", prompt())
	await click_world()
	await wait(0.6)
	await hear_him()


func leave_and_load() -> void:
	var before: Array = lines()
	var said_before: int = (call_now()["said"] as Array).size()
	var where: String = room_of("sew_box")
	await tap(KEY_ESCAPE)
	await wait(0.8)
	check("Esc puts the phone down", not call_sheet().is_open)
	await stop_game()
	await start_game()
	await wait(2.5)
	await pick_up_again()
	check("everything is as it was drawn", lines() == before and (call_now()["said"] as Array).size() == said_before and room_of("sew_box") == where, "%s and %s" % [before, lines()])


func take_it() -> void:
	await press_row(TAKE)
	await wait(0.4)


const TAKE := "That's how it should be. Take the drawing with you."


## He goes home with it, builds it the next day and rings.
func until_built() -> void:
	check("the call is over for today", call_now().is_empty())
	await hear_him()
	await snap("he_takes_it")
	await tap(KEY_ESCAPE)
	await wait(0.8)
	check("the paper is gone from the desk", not call_sheet().is_open and Pointer.is_held())
	await days_until(func() -> bool: return bool(zeb()["rings"]))
	await wait(1.0)
	await answer_phone()
	check("it has been built", not bool(call_now()["paper"]))
	check("what was drawn is there", (call_now()["drawing"]["lines"] as Array).any(func(one: Dictionary) -> bool: return bool(one["planned"])))


func _walk_draw() -> void:
	check("he is on the phone, and there is only a paper", not call_now().is_empty() and bool(call_now()["paper"]))
	await look_at_phone()
	await click_world()
	await wait(0.6)
	await hear_him()
	await snap("empty_paper")
	check("nothing can be taken before there is a line", not (call_now()["can_end"] as Array).any(func(one: Dictionary) -> bool: return str(one["how"]) == "take"))
	await press_row("What has to work?")
	await wait(0.1)
	await hear_him()
	await press_row("Who put the wires in the wall?")
	await wait(0.1)
	await hear_him()
	await ask_about("sew_wall/v1", "Where does it come out on the other side?")
	await ask_about("sew_wall/v2", "Where does it come out on the other side?")
	check("he found that they are crossed", (call_now()["drawing"]["lines"] as Array).filter(func(one: Dictionary) -> bool: return str(one["known"]) == "wall").size() == 2)
	await snap("crossed_wires")
	await point_at("sew_box")
	check("a box that stands nowhere can be put in either room", rows().has("Put it in the shop.") and rows().has("Put it in the vault."), str(rows()))
	await snap("router_questions")
	await tap(KEY_ESCAPE)
	await carry(middle_of("sew_box"), on_paper(Vector2(890, 500)), "")
	check("not in the middle of the wall", rows() == PackedStringArray(["Never mind."]) and room_of("sew_box") == "", str(rows()))
	await snap("not_in_the_wall")
	await press_row("Never mind.")
	await carry(middle_of("sew_box"), on_paper(Vector2(560, 320)), "carrying")
	check("it stands in the shop", room_of("sew_box") == "shop")
	await snap("in_the_shop")
	await draw_line("sew_fibre", "sew_wall/v1")
	await draw_line("sew_wall/s2", "sew_box/wan")
	await draw_line("sew_till", "sew_box/lan1")
	await draw_line("sew_card", "sew_box/lan1")
	check("the till had to go from there", not has_line("sew_till", "sew_box/lan1"), str(lines()))
	# Rubbed out by clicking on the line itself.
	var spot: String = "line:sew_box/lan1|sew_card/eth0"
	await mouse(on_paper((call_sheet().paper.spot(spot)["rect"] as Rect2).get_center()))
	await wait(0.2)
	check("the line can be clicked", rows() == PackedStringArray(["Take it off."]), str(rows()))
	await snap("rub_it_out")
	await press_row("Take it off.")
	await wait(0.5)
	check("it is rubbed out", not has_line("sew_card", "sew_box/lan1"))
	await leave_and_load()
	await snap("loaded_half_drawn")
	await draw_line("sew_till", "sew_box/lan1")
	await draw_line("sew_card", "sew_box/lan2")
	await draw_line("sew_rose", "sew_box/lan3")
	await draw_line("sew_box/lan4", "sew_wall/s1")
	await draw_line("sew_wall/v2", "sew_back")
	await wait(1.2)
	await snap("all_drawn")
	await take_it()
	check("Jocke has nothing to say about it", not call_sheet().scrap.visible, str(rows()))
	await until_built()
	check("it works at once", bool(call_now()["works"]), str(call_now()["needs"]))
	await snap("ticked_off")
	await hang_up("Good. You can go home.")
	check("four calls", (zeb()["calls"] as Array).size() == 4)
	await _look_in_folder()


func _walk_trust() -> void:
	await look_at_phone()
	await click_world()
	await wait(0.2)
	# Somebody who does not read: clicks until he is quiet, and begins.
	for turn: int in 12:
		await mouse(on_paper(Vector2(700, 40)))
		await wait(0.05)
	check("he has been clicked through", not call_sheet().strip.has_next_page())
	await carry(middle_of("sew_box"), on_paper(Vector2(560, 320)), "")
	check("the router stands in the shop", room_of("sew_box") == "shop")
	for one: Array in [["sew_wall/s1", "sew_box/wan"], ["sew_till", "sew_box/lan1"], ["sew_card", "sew_box/lan2"], ["sew_rose", "sew_box/lan3"], ["sew_box/lan4", "sew_wall/s2"], ["sew_wall/v2", "sew_back"]]:
		await draw_line(one[0], one[1])
	await take_it()
	check("Jocke sees that the fibre box has no cable", rows().has("I'll look at it again.") and not call_now().is_empty(), str(rows()))
	await snap("jocke_warns")
	await press_row("I'll look at it again.")
	await wait(0.2)
	check("the paper is still there", not call_now().is_empty() and rows().is_empty())
	await pull("sew_till/eth0", "sew_back/eth0")
	check("from room to room there is no cable, and he says why", not has_line("sew_till", "sew_back"))
	await hear_him()
	await snap("through_the_wall")
	await draw_line("sew_fibre", "sew_wall/v1")
	await take_it()
	check("the labels cannot be seen through on the paper, so nobody warns", not call_sheet().scrap.visible, str(rows()))
	await until_built()
	check("it does not work", not bool(call_now()["works"]))
	await snap("built_and_wrong")
	await leave_and_load()
	await snap("loaded_after_it_was_built")
	await tap(KEY_F1)
	await wait(0.3)
	await hear_him()
	await snap("jocke_helps")
	await ask_about("sew_wall/v1", "Where does this one go?")
	await ask_about("sew_wall/v2", "Where does this one go?")
	await snap("what_he_found")
	await pull("sew_wall/s1", "sew_wall/s2")
	await wait(0.8)
	await snap("swap_them")
	await tell_him()
	check("now it works", bool(call_now()["works"]), str(call_now()["needs"]))
	await snap("found_out_and_works")
	await hang_up("Good. You can go home.")
	await _look_in_folder()


func _walk_odd() -> void:
	await look_at_phone()
	await click_world()
	await wait(0.6)
	await key_on()
	# With the keyboard: first the wrong room, with two lines, and then the other one.
	await tap(KEY_DOWN)
	await go_to("sew_box")
	await tap(KEY_ENTER)
	await key_row("Put it in the shop.")
	await key_on()
	check("the keyboard can put it in a room", room_of("sew_box") == "shop")
	await go_to("sew_till/eth0")
	await tap(KEY_ENTER)
	await key_row("This one should go to ...")
	await wait(0.2)
	await go_to("sew_box/lan2")
	await tap(KEY_ENTER)
	await key_on()
	check("and draw a line", has_line("sew_till", "sew_box/lan2"), str(lines()))
	await snap("line_by_keyboard")
	await go_to("sew_box")
	await tap(KEY_ENTER)
	await key_row("Put it in the vault.")
	await key_on()
	check("in the other room its line is gone", room_of("sew_box") == "vault" and lines().is_empty(), str(lines()))
	await snap("moved_to_the_vault")
	# And back again, with the mouse, because it is only a paper.
	await carry(middle_of("sew_box"), on_paper(Vector2(560, 320)), "")
	check("back in the shop", room_of("sew_box") == "shop")
	# The box from the bag, first beside the rooms and then in the shop.
	await carry(bag_row(), on_paper(Vector2(600, 855)), "box_outside")
	check("the box has to stand in a room", rows() == PackedStringArray(["Never mind."]), str(rows()))
	await press_row("Never mind.")
	await carry(bag_row(), on_paper(Vector2(500, 640)), "box_carried")
	check("the switch is on the paper", room_of("sew_s8") == "shop")
	await snap("box_drawn")
	# All three machines in the switch, though there are holes enough in the router.
	await draw_line("sew_box/lan1", "sew_s8/8")
	await draw_line("sew_till", "sew_s8/3")
	await draw_line("sew_card", "sew_s8/1")
	await draw_line("sew_rose", "sew_s8/6")
	await draw_line("sew_s8/4", "sew_wall/s1")
	await draw_line("sew_wall/v2", "sew_back")
	await draw_line("sew_fibre", "sew_wall/v1")
	await draw_line("sew_wall/s2", "sew_box/wan")
	await pull("sew_box/lan2", "sew_s8/2")
	check("a second way between the two boxes is not drawn, and he says why", not has_line("sew_box/lan2", "sew_s8/2"))
	await hear_him()
	await snap("round_and_round")
	await take_it()
	check("Jocke believes the labels, because nobody has asked where the sockets come out", rows().has("Zeb can take it as it is."), str(rows()))
	await snap("jocke_believes_the_labels")
	await press_row("Zeb can take it as it is.")
	await wait(0.4)
	await until_built()
	check("it works, with a box too many", bool(call_now()["works"]), str(call_now()["needs"]))
	await snap("odd_and_works")
	await leave_and_load()
	check("and it is loaded so", bool(call_now()["works"]))
	await hang_up("Good. You can go home.")
	await _look_in_folder()


# ---------------------------------------------------------------------------
# Two customers in one evening

func bag_button(what: String) -> void:
	await wait(0.48)
	for row: CallRow in call_sheet().pad.rows:
		if row.text.replace("\u00a0", " ").begins_with(what):
			await mouse(row.get_global_transform() * Vector2(80, 50))
			await wait(0.3)
			return
	check("there is a box called " + what, false)


func has_with_him(item: String) -> bool:
	return (call_now()["bag"] as Array).any(func(one: Dictionary) -> bool: return str(one["item"]) == item and bool(one["carried"]))


func ask_customer(what: String) -> void:
	await press_row(str(Zeb.info("two")["customer_asks"][what]["you"]))
	await wait(0.15)
	await hear_him()


func petrol_is_mended() -> void:
	check("he has mended the petrol station himself", (call_now()["drawing"]["lines"] as Array).any(func(one: Dictionary) -> bool: return bool(one.get("alone", false))), str(lines()))
	check("and nothing there asks to be done", not (call_now()["can_suggest"] as Array).any(func(one: Dictionary) -> bool: return str(one["from"]).begins_with("pump_")))


func load_again() -> void:
	var before: Dictionary = call_now()
	await tap(KEY_ESCAPE)
	await wait(0.8)
	await stop_game()
	await start_game()
	await wait(2.5)
	await pick_up_again()
	for what: String in ["at", "bag", "drawing", "needs"]:
		check("after loading it is the same: " + what, JSON.stringify(call_now()[what]) == JSON.stringify(before[what]))


func _walk_first() -> void:
	await pick_up_again()
	await snap("two_papers")
	for what: String in ["petrol_now", "bakery_now", "bakery_looks"]:
		await ask_customer(what)
	await snap("asked_on_the_road")
	await bag_button("Tallnet R5")
	await hear_him()
	check("he has the other box with him", has_with_him("r5") and not has_with_him("s8"), str(call_now()["bag"]))
	await load_again()
	await _send_first("bakery")
	await snap("he_drives")
	await hear_him()
	check("he is at the bakery", str(call_now()["at"]) == "bakery")
	await snap("at_the_bakery")
	await ask_about("bun_old", "What goes in all the holes?")
	await snap("holes")
	await bag_button("Tallnet R5")
	await point_at("bun_old")
	await wait(1.2)
	await snap("instead_of_the_grey_one")
	await tell_him()
	await snap("router_is_in")
	await send_or_ask("petrol")
	petrol_is_mended()
	await snap("petrol_mended")
	await point_at("pump_box")
	await wait(0.2)
	await snap("nothing_to_do_there")
	await press_row("Never mind.")
	check("both of them work", bool(call_now()["works"]), str(call_now()["needs"]))
	await hang_up("Good. You can go home.")
	await _look_in_folder()


## The papers have a button each before he has been there.
func _send_first(room: String) -> void:
	await wait(0.48)
	var at: int = 0 if room == "petrol" else 1
	await mouse(call_sheet().go_rows[at].get_global_transform() * Vector2(90, 18))
	await wait(0.3)


## Back to a place that is drawn already: a click in the room, and then he is sent.
func send_or_ask(room: String) -> void:
	if not call_sheet().go_rows.is_empty():
		await _send_first("petrol")
	else:
		await point_at("room:" + room)
		await press_row("Go to the %s." % {"bakery": "bakery", "petrol": "petrol station"}[room])
	await wait(0.2)
	await hear_him()
	check("he is there: " + room, str(call_now()["at"]) == room, str(call_now()["at"]))


func _walk_fast() -> void:
	await pick_up_again()
	if not has_with_him("s8"):
		await bag_button("Tallnet S8")
		await hear_him()
	await _send_first("petrol")
	await wait(1.4)
	await snap("he_tells_what_he_did")
	await hear_him()
	petrol_is_mended()
	await snap("petrol_mended")
	await send_or_ask("bakery")
	await bag_button("Tallnet S8")
	await point_at("bun_old")
	await tell_him()
	check("the switch alone is not enough", not bool(call_now()["works"]))
	await snap("no_addresses")
	await load_again()
	for pc: String in ["bun_shop", "bun_oven"]:
		await point_at(pc)
		await wait(0.2)
		await snap("what_to_do_with_" + pc)
		await press_row(_address_row())
		await wait(0.3)
		if not rows().has("Do it like that."):
			await point_at("bun_print")
		await wait(1.0)
		await snap("address_" + pc)
		await tell_him()
	check("with addresses it works", bool(call_now()["works"]), str(call_now()["needs"]))
	await snap("works")
	await hang_up("Good. You can go home.")
	await _look_in_folder()


func _address_row() -> String:
	for row: String in rows():
		if row.contains("address") and row.contains("like"):
			return row
	return "an address like another one has"


func _walk_late() -> void:
	await pick_up_again()
	if not has_with_him("s8"):
		await bag_button("Tallnet S8")
		await hear_him()
	await tap(KEY_DOWN)
	await go_to("room:petrol")
	await tap(KEY_ENTER)
	await wait(0.2)
	await snap("room_by_keyboard")
	await key_row("Go to the petrol station.")
	await key_on()
	petrol_is_mended()
	await bag_button("Tallnet R5")
	await snap("fetch_the_other")
	check("the way back for it is said first", rows().size() == 2 and not has_with_him("r5"), str(rows()))
	await tell_him()
	check("he has fetched it", has_with_him("r5"), str(call_now()["bag"]))
	await send_or_ask("bakery")
	await go_to("bun_old")
	await tap(KEY_ENTER)
	await snap("the_grey_one")
	await key_row(rows()[0])
	await key_on()
	await pull("bun_print/eth0", "bun_old/5")
	await wait(1.0)
	if not rows().is_empty():
		await tell_him()
	await snap("cable_in_a_dead_box")
	check("that changes nothing", not bool(call_now()["works"]))
	await load_again()
	# The box beside the old one, by hand, and the cables one by one.
	await bag_button("Tallnet R5")
	await point_at("bun_old")
	await wait(1.0)
	await tell_him()
	await point_at("bun_oven")
	await press_row(_address_row())
	await wait(0.3)
	if not rows().has("Do it like that."):
		await point_at("bun_print")
	await wait(1.0)
	await tell_him()
	check("one with a typed address and one without, and it works", bool(call_now()["works"]), str(call_now()["needs"]))
	await snap("late_and_works")
	await hang_up("Good. You can go home.")


# ---------------------------------------------------------------------------
# The flower shop in October: a paper instead of a phone

const RESTART := "Turn it off and on again."


func on_the_paper() -> Array:
	return call_sheet().slips.ids()


## A click on a line: it is written last, or rubbed out when it is on the paper already.
func click_slip(id: String) -> void:
	await wait(0.48)
	for row: CallRow in call_sheet().slips.rows:
		if str(row.get_meta("slip")) == id:
			var was_on: bool = on_the_paper().has(id)
			await mouse(row.get_global_transform() * Vector2(70, 16))
			await wait(0.1)
			check("%s is %s" % [id, "rubbed out" if was_on else "written last"], not on_the_paper().has(id) if was_on else not on_the_paper().is_empty() and on_the_paper()[-1] == id, str(on_the_paper()))
			return
	check("there is a line called " + id, false)


func can_give_paper() -> bool:
	return call_sheet().pad.rows.any(func(row: CallRow) -> bool: return row.text.replace("\u00a0", " ") == str(Zeb.info("letter")["take"]))


## He takes it down with him, and calls when he has come up again.
func give_paper() -> void:
	await press_row(str(Zeb.info("letter")["take"]))
	await wait(0.4)
	check("he is in the cellar, and not on the phone", call_now().is_empty())
	await hear_him()
	check("the paper is not on the desk any more", not call_sheet().slips.visible)
	await snap("he_folds_it")
	await tap(KEY_ESCAPE)
	await wait(0.6)
	check("the drawing is put away", not call_sheet().is_open)
	await snap("he_is_down_there")
	await answer_phone()


func jocke_says(part: String) -> void:
	await wait(0.5)
	await tap(KEY_F1)
	await wait(0.3)
	check("Jocke says: " + part, call_sheet().strip.shown_text().contains(part), call_sheet().strip.shown_text())
	await hear_him()


func _walk_letter() -> void:
	await pick_up_again()
	check("the paper lies there, and it is empty", call_sheet().slips.visible and call_sheet().slips.rows.size() == 6 and on_the_paper().is_empty(), str(on_the_paper()))
	check("an empty paper cannot be given to him", not can_give_paper())
	await snap("empty_slips")
	await jocke_says("Ask Ros-Marie what has to work")
	await press_row(str(Zeb.info("letter")["customer_asks"]["need"]["you"]))
	await wait(0.15)
	await hear_him()
	check("what has to work is known, and works with the old box", needs_ok() == 3 and not bool(call_now()["works"]), str(call_now()["needs"]))
	await jocke_says("in the right order")
	# The wrong way round, seen in time: one line is rubbed out and written again, so it comes last.
	await click_slip("new_in")
	await click_slip("old_out")
	check("in the order they were clicked", on_the_paper() == ["new_in", "old_out"], str(on_the_paper()))
	check("now he can be given it", can_give_paper())
	await snap("wrong_way_round")
	await click_slip("new_in")
	await click_slip("new_in")
	await click_slip("try_card")
	await click_slip("back")
	var first: Array = ["old_out", "new_in", "try_card", "back"]
	check("the old box comes out first now", on_the_paper() == first, str(on_the_paper()))
	await snap("first_paper")
	await tap(KEY_ESCAPE)
	await wait(0.8)
	await pick_up_again()
	check("the lines are still there when the phone has been on the desk", on_the_paper() == first, str(on_the_paper()))
	await give_paper()
	check("nobody turned the card machine off and on, so the old box is back", not bool(call_now()["works"]) and needs_ok() == 3, str(call_now()["needs"]))
	check("the last paper is there to be changed", call_sheet().slips.visible and on_the_paper() == first, str(on_the_paper()))
	await snap("he_put_it_back")
	await leave_and_load()
	check("also after loading", on_the_paper() == first, str(on_the_paper()))
	await jocke_says("still had the address")
	for id: String in ["try_card", "back", "card_on", "pcs_on", "try_card", "back"]:
		await click_slip(id)
	check("this one is right", on_the_paper() == ["old_out", "new_in", "card_on", "pcs_on", "try_card", "back"], str(on_the_paper()))
	await snap("second_paper")
	await give_paper()
	check("the shop works with the new box", bool(call_now()["works"]) and needs_ok() == 3, str(call_now()["needs"]))
	check("there is nothing more to write", not call_sheet().slips.visible)
	await snap("shop_works")
	await _shop_is_done()


func _walk_cash() -> void:
	await pick_up_again()
	await press_row(str(Zeb.info("letter")["customer_asks"]["need"]["you"]))
	await wait(0.15)
	await hear_him()
	for id: String in ["old_out", "new_in", "try_card"]:
		await click_slip(id)
	await give_paper()
	check("nothing in the shop gets out", needs_ok() == 0 and not bool(call_now()["works"]), str(call_now()["needs"]))
	check("it is mended on the phone, and not with another paper", not call_sheet().slips.visible)
	await snap("only_cash")
	await jocke_says("got from the other box")
	var good: int = 0
	for thing: String in ["h_card", "h_till", "h_back"]:
		await point_at(thing)
		await press_row(RESTART)
		await tell_him()
		good += 1
		check("one more works after " + thing, needs_ok() == good, str(call_now()["needs"]))
	check("all of the shop works", bool(call_now()["works"]))
	await snap("shop_works")
	await _shop_is_done()


func _shop_is_done() -> void:
	await hang_up("Good. You can go home.")
	check("seven calls", (zeb()["calls"] as Array).size() == 7)
	await _look_in_folder()
