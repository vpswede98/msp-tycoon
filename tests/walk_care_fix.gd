extends "res://tests/walk_school.gd"
## Plays the October update with mouse and keyboard: the clinic, where the records stop opening, and then the rest of the computers.
##
##   godot --path . --script res://tests/walk_care_fix.gd -- <folder for pictures> 1920x1080 fix_card
##
## fix_card   as the card says: Birgitta's computer first, Why in the treatment room, 8400 let in, the other computer, and the copy on 445
## fix_off    the firewall is switched off instead
## fix_undo   the update is taken off Birgitta's computer again
## fix_half   the game is left and started again between the update and the restart, and with the records shut
## rest_hand  the list, and then the two computers at the sawmill by hand, with the orders let in again
## rest_school  two of the computers in the school's computer room, by hand
## rest_plan  the list, a plan with nothing in it, and one for our own and the sawmill that runs while nobody is there
## rest_send  somebody of ours gets the sawmill's paper from the hooks. It needs dragan, who is employed
## monday     Birgitta and Eva on the Monday after

const FROM: Dictionary[String, String] = {"fix": "fix", "rest": "rest", "monday": "monday"}
const JOURNAL := 8400
const SHARES := 445
const ORDERS := 5150


func _initialize() -> void:
	SAVE_DIR += "_%d" % OS.get_process_id()
	super()


func _run() -> void:
	if DisplayServer.get_name() == "headless":
		Engine.time_scale = 3.0
	await wait(0.3)
	await stop_game()
	var who: String = "dragan" if mode == "rest_send" else "nobody"
	var story: RefCounted = (load("res://tests/case_care_c2.gd") as GDScript).new()
	var h: GameHost = story.call("at", FROM[mode.get_slice("_", 0)], who) as GameHost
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
	print("WALK_CARE_FIX %s passed=%d failed=%d" % [mode, passed, failed])
	await stop_game()
	DirAccess.remove_absolute(GameSettings.path)
	clean_up()
	quit(1 if failed > 0 else 0)


func care() -> Dictionary:
	return firm()["care"] as Dictionary


func paper_state(id: String) -> String:
	for one: Dictionary in firm()["errands"]["papers"]:
		if str(one["id"]) == id:
			return str(one["state"])
	return ""


func row_of(id: String) -> Dictionary:
	for one: Dictionary in care()["updates"]:
		if str(one["device"]) == id:
			return one
	return {}


# ---------------------------------------------------------------------------
# A computer's screen

func screen_of(id: String) -> PcScreen:
	return (game.get("_monitors") as Dictionary)[id].screen


## Whatever part of the screen has a button with these words on it.
func on_screen(id: String, text: String, under: Node = null) -> bool:
	var button: Button = find_button(under if under != null else screen_of(id), text)
	check("%s has '%s'" % [id, text], button != null)
	if button == null:
		return false
	await wait(0.6 * Engine.time_scale)          # sooner than that is the same click
	await screen_click(id, centre_of(button))
	await wait(0.3)
	return true


func box_of(id: String) -> UpdateWindow:
	for node: Node in screen_of(id).find_children("*", "UpdateWindow", true, false):
		if not node.is_queued_for_deletion():
			return node as UpdateWindow
	return null


func has_box(id: String) -> bool:
	return box_of(id) != null and box_of(id).visible


## Seated at it already: Install, and wait for it.
func install(id: String) -> void:
	check("the update waits on " + id, has_box(id))
	await on_screen(id, "Install", box_of(id))
	check("it is installed on " + id, await until(func() -> bool: return int(device(id)["patch"]) == 2, 8.0))
	check("and waits for a restart", bool(device(id)["restart"]) and has_box(id))
	check("with no firewall before that", screen_of(id).guard_window() == null)


func restart(id: String) -> void:
	await on_screen(id, "Restart", box_of(id))
	check("%s has been restarted" % id, await until(func() -> bool: return not bool(device(id)["restart"]), 6.0))
	await wait(2.4)
	check("the box is gone", not has_box(id))
	check("and there is a firewall that is on", bool(device(id)["guard"]["on"]) and screen_of(id).guard_window() != null)


func open_firewall(id: String) -> GuardWindow:
	var window: GuardWindow = screen_of(id).guard_window()
	if window != null and not window.visible:
		await on_screen(id, "Firewall")
	check("the firewall page is open on " + id, window != null and window.visible)
	return window


## One line, from this network, typed in and saved.
func let_in(id: String, port: int) -> void:
	var window: GuardWindow = await open_firewall(id)
	if window == null:
		return
	# First what is no port. The page says so, and nothing is sent.
	await screen_click(id, centre_of(window.get("_port") as Control))
	await type("99999")
	await on_screen(id, "Add", window)
	check("99999 is no port", (window.as_shown()["open"] as Array).is_empty())
	await screen_click(id, centre_of(window.get("_port") as Control))
	await tap(KEY_A, 0, true)
	await tap(KEY_DELETE)
	await type(str(port))
	await screen_click(id, centre_of((window.get("_from") as Dictionary)["near"] as Control))
	await on_screen(id, "Add", window)
	check("it is on the list, and not saved", (window.as_shown()["open"] as Array).size() == 1 and (device(id)["guard"]["open"] as Array).is_empty())
	await snap("firewall_%s_%d" % [id, port])
	await on_screen(id, "Save", window)
	check("%d is let in on %s" % [port, id], (device(id)["guard"]["open"] as Array).any(func(one: Dictionary) -> bool: return int(one["port"]) == port and str(one["from"]) == "near"), str(device(id)["guard"]))
	await on_screen(id, "Close", window)


func birgitta(picture: String) -> void:
	await meet("birgitta", Vector3(-0.9, 0, 2.55))
	print("        Birgitta: ", await hear_out())
	await snap(picture)
	await end_talk()


func works(need: String) -> bool:
	return OutWork.is_ok(firm()["clinic"], need)


# ---------------------------------------------------------------------------
# The clinic

func _to_the_clinic() -> void:
	await now_at("fix_go")
	await snap("card_go")
	await drive("clinic", Vector3(-0.2, 0, 1.7))
	await now_at("fix_one")
	await birgitta("birgitta_first")


## Her computer has it, and the treatment room can't open the records.
func _first_one() -> void:
	await _to_the_clinic()
	await sit("k_rec")
	await wait(0.8)
	await snap("the_box")
	await on_screen("k_rec", "Not now", box_of("k_rec"))
	check("it can be clicked away", not has_box("k_rec"))
	await stand()
	await sit("k_rec")
	await wait(0.6)
	await card_has("Press Install in the yellow box")
	await install("k_rec")
	if mode == "fix_card":
		await _tell_her()
		await card_has("Birgitta knows. Press Restart in the yellow box")
	await restart("k_rec")
	await snap("restarted")
	check("the records are shut", not works("journal"))
	await stand()
	await now_at("fix_journal")


## What can be said to her is about the restart, and the card doesn't ask for her again once she knows.
func _tell_her() -> void:
	await card_has("tell Birgitta that you have to restart")
	await snap("tell_her")
	await stand()
	await card_has("Tell Birgitta that you have to restart")
	await wait(0.6)
	await snap("her_tag")
	await meet("birgitta", Vector3(-0.9, 0, 2.55))
	print("        Birgitta: ", await hear_out())
	await snap("what_can_be_said")
	print("        Birgitta, about the restart: ", await say("pause"))
	await snap("she_has_saved")
	await end_talk()
	await card_has("Birgitta knows")
	await snap("she_knows")
	await sit("k_rec")
	await wait(0.6)
	await snap("restart_now")


func card_has(words: String) -> void:
	check("the card says '%s'" % words, await until(func() -> bool: return card_text().contains(words), 2.0), card_text())


func _records_open() -> void:
	check("the records open again", await until(func() -> bool: return works("journal"), 3.0))


## What it says in the treatment room, and where it stops.
func _why_there() -> void:
	await sit("k_treat")
	await wait(0.8)
	await snap("the_records_do_not_open")
	var found: Array[Node] = screen_of("k_treat").find_children("*", "Panel", true, false).filter(func(node: Node) -> bool: return node is FixPlay.RecordsBox and (node as Control).visible)
	check("the program says that it can't get at them", found.size() == 1)
	if found.size() == 1:
		await on_screen("k_treat", "Why?", found[0])
		await wait(3.0)
		var way: Dictionary = game.get("_last_ping")
		check("it stops in Birgitta's computer", str(way.get("code", "")) == "BLOCKED_BY_THE_COMPUTER" and str(way.get("fail_device", "")) == "k_rec", str(way.get("code", "")))
		await snap("why")
		await tap(KEY_ESCAPE)
		await wait(0.6)
	await stand()


func _fix_card() -> void:
	await _first_one()
	await _why_there()
	await sit("k_rec")
	await wait(0.6)
	await let_in("k_rec", JOURNAL)
	await _records_open()
	await stand()
	await now_at("fix_two")
	await sit("k_treat")
	await wait(0.6)
	await install("k_treat")
	await restart("k_treat")
	await stand()
	await now_at("fix_copy")
	await snap("card_copy")
	await sit("k_treat")
	await wait(0.6)
	await let_in("k_treat", SHARES)
	await stand()
	check("the copy gets there again", not GuideCareC2.is_copy_shut(state()))
	check("the evening is done", (care()["done"] as Dictionary).has(Care.FIX))
	await birgitta("birgitta_after")
	await _xray_says_no()


## Corvane's computer asks for it as the others do, and may not have it.
func _xray_says_no() -> void:
	await sit("k_xray")
	await wait(0.6)
	if has_box("k_xray"):
		await on_screen("k_xray", "Install", box_of("k_xray"))
		await wait(3.0)
		check("nothing is installed on it", int(device("k_xray")["patch"]) < 2)
		check("and there is no Install any more", not (box_of("k_xray").get("_go") as Button).visible)
		await snap("not_that_one")
	await stand()


func _fix_off() -> void:
	await _first_one()
	await sit("k_rec")
	await wait(0.6)
	var window: GuardWindow = await open_firewall("k_rec")
	await screen_click("k_rec", centre_of((window.get("_choice") as Dictionary)["off"] as Control))
	await on_screen("k_rec", "Cancel", window)
	check("Cancel changes nothing", bool(device("k_rec")["guard"]["on"]))
	await open_firewall("k_rec")
	await screen_click("k_rec", centre_of((window.get("_choice") as Dictionary)["off"] as Control))
	await on_screen("k_rec", "Save", window)
	check("it is off", not bool(device("k_rec")["guard"]["on"]))
	await on_screen("k_rec", "Close", window)
	await _records_open()
	await stand()
	await now_at("fix_two")


func _fix_undo() -> void:
	await _first_one()
	await sit("k_rec")
	await wait(0.6)
	var window: GuardWindow = await open_firewall("k_rec")
	await on_screen("k_rec", "Take the update off", window)
	await on_screen("k_rec", "Keep it", window)
	check("it is still there", int(device("k_rec")["patch"]) == 2)
	await on_screen("k_rec", "Take the update off", window)
	await on_screen("k_rec", "Take it off", window)
	check("the update is off", await until(func() -> bool: return int(device("k_rec")["patch"]) == 1, 6.0))
	await wait(2.4)
	check("and its firewall with it", screen_of("k_rec").guard_window() == null)
	await _records_open()
	await stand()


func _left_and_back(where: String) -> void:
	game.call("_save")
	await stop_game()
	await start_game()
	player = game.get_node("Player") as Player
	await wait(2.5)
	check("the game goes on, " + where, await until(func() -> bool: return places().at == str(state()["place"]["at"]) and play() != null and not bool(game.get("_day_busy")), 20.0))


func _fix_half() -> void:
	await _to_the_clinic()
	await sit("k_rec")
	await wait(0.6)
	await install("k_rec")
	await stand()
	await _left_and_back("with a restart left")
	await sit("k_rec")
	await wait(0.6)
	check("it still wants its restart", has_box("k_rec"))
	await restart("k_rec")
	await stand()
	await _left_and_back("with the records shut")
	await now_at("fix_journal")
	await _why_there()


# ---------------------------------------------------------------------------
# The rest

func list_sheet() -> UpdateListSheet:
	return places().errands.updates.list


func _read_the_list() -> void:
	await now_at("rest_list")
	await home_to("office")
	await use_spot("thing", FixPlay.LIST, "list_on_the_wall")
	check("the list is open", list_sheet().is_open)
	await _on_paper(list_sheet(), "the list")
	await snap("list")
	check("that it has been read is noted", (firm()["seen"] as Dictionary).has(GuideCareC2.list_key(int(firm()["day"]))))


func _rest_hand() -> void:
	await _read_the_list()
	await tap(KEY_ESCAPE)
	await wait(0.6)
	check("the step after the list", step() in ["rest_plan", "rest_paper"], step())
	await home_to("mill")
	await at_spot_now("yard")
	await now_at("rest_here")
	await over_to("office")
	await sit("m_pc")
	await wait(0.6)
	await install("m_pc")
	await restart("m_pc")
	check("the orders have stopped", not OutWork.is_ok(firm()["mill"], MillWork.ORDERS))
	await let_in("m_pc", ORDERS)
	check("the orders come again", await until(func() -> bool: return OutWork.is_ok(firm()["mill"], MillWork.ORDERS), 3.0))
	await stand()
	check("nobody missed them yet, so Rolf has nothing to say", step() == "rest_here", step())
	await over_to("yard")
	await over_to("saw")
	await sit("m_saw")
	await wait(0.6)
	check("there is one box and not two", screen_of("m_saw").find_children("*", "UpdateWindow", true, false).size() == 1)
	await install("m_saw")
	await restart("m_saw")
	await stand()
	check("the paper is done", paper_state("rest_mill") == "done", paper_state("rest_mill"))


## To see that the box and the firewall come to the screen somebody sits at, and go with it.
func _rest_school() -> void:
	await now_at("rest_list")
	await home_to("school")
	await _sit_at("s_pc07")
	await wait(0.6)
	await install("s_pc07")
	await restart("s_pc07")
	await stand()
	check("it is on the list", str(row_of("s_pc07")["state"]) == "done", str(row_of("s_pc07")))
	await _sit_at("s_pc08")
	await wait(0.6)
	check("the next one has its own box", has_box("s_pc08"))
	await stand()


## Nobody does sixteen: Agneta leaves them on, the list gets a time, and the day after Rolf has had no orders and hears that they are back.
func _rest_night() -> void:
	await now_at("rest_list")
	await home_to("school")
	await card_has("ask her to leave the computers on")
	await snap("card_school")
	var small: Array = range(1, 17).filter(func(number: int) -> bool: return not bool(game.find_child("Screen%02d" % number, true, false).get_meta("flat")))
	check("there are small screens", not small.is_empty())
	var id: String = "s_pc%02d" % small[0]
	await _sit_at(id)
	await wait(0.6)
	var box: Rect2 = box_of(id).get_rect()
	check("the box leaves the settings and Ask again free", not box.intersects((screen_of(id).get("_windows")["settings"] as Control).get_rect()), str(box))
	await snap("small_screen")
	await stand()
	await use_spot("person", "agneta")
	check("Agneta talks", await until(func() -> bool: return talk().is_open))
	print("        Agneta: ", await hear_out())
	print("        Agneta, leave_on: ", await say("rest/leave_on"))
	if talk().is_open:
		await end_talk()
	await card_has("pick tomorrow at 02:00")
	await snap("card_left_on")
	await home_to("office")
	await use_spot("thing", FixPlay.LIST, "list_on_the_wall")
	var sheet_there: UpdateListSheet = list_sheet()
	await wait(0.6 * Engine.time_scale)
	await press(sheet_there, "Plan")
	await wait(0.6 * Engine.time_scale)
	var boxes: Dictionary = sheet_there.get("_boxes")
	for place: String in ["mill", "school"]:
		if not (boxes[place] as BaseButton).button_pressed:
			await mouse(centre_of(boxes[place] as Control))
	await mouse(centre_of((sheet_there.get("_hours") as Dictionary)["02:00"] as Control))
	await snap("plan_tonight")
	await press(sheet_there, "Plan it")
	await wait(0.6 * Engine.time_scale)
	check("both are planned", (care()["plan"].get("sites", []) as Array).size() == 2 and str(care()["plan"].get("at", "")) == "02:00", str(care()["plan"]))
	await tap(KEY_ESCAPE)
	await home_to("garage")
	await go_home("Go home", "the_night_it_ran")
	await wait(1.5)
	check("the school has it", str(row_of("s_pc01")["state"]) == "done" and str(row_of("s_office")["state"]) == "done", str(row_of("s_pc01")))
	print("        step ", step(), ": ", card_text())
	await home_to("mill")
	await at_spot_now("yard")
	await over_to("office")
	await now_at("mill_shut")
	await sit("m_pc")
	await wait(0.6)
	await let_in("m_pc", ORDERS)
	check("the orders come again", await until(func() -> bool: return OutWork.is_ok(firm()["mill"], MillWork.ORDERS), 3.0))
	await now_at("mill_tell")
	await snap("seated_and_told_to_tell")
	await stand()
	await card_has("Rolf is in the office")
	await use_spot("person", "rolf")
	check("Rolf talks", await until(func() -> bool: return talk().is_open))
	print("        Rolf: ", await hear_out())
	await snap("rolf_after")
	await end_talk()
	check("and then it is over", step() != "mill_tell", step())
	var eye: Vector3 = player.global_position
	print("        step ", step(), ": ", card_text(), " at ", eye)
	await snap("office_window")


func _rest_plan() -> void:
	await _read_the_list()
	var sheet_there: UpdateListSheet = list_sheet()
	var day: int = int(firm()["day"])
	await press(sheet_there, "Write ours on the list too")
	await wait(0.6 * Engine.time_scale)
	await press(sheet_there, "Plan")
	await wait(0.6 * Engine.time_scale)
	await _on_paper(sheet_there, "the plan")
	var boxes: Dictionary = sheet_there.get("_boxes")
	await mouse(centre_of(boxes["mill"] as Control))
	await press(sheet_there, "Plan it")
	await wait(0.6 * Engine.time_scale)
	check("a plan for nowhere is refused, and the page says why", (care()["plan"] as Dictionary).is_empty() and (sheet_there.get("_plan_problem") as Label).text != "")
	await snap("plan_refused")
	await mouse(centre_of(boxes["mill"] as Control))
	await mouse(centre_of(boxes["ours"] as Control))
	await mouse(centre_of((sheet_there.get("_hours") as Dictionary)["12:00"] as Control))
	await press(sheet_there, "Plan it")
	await wait(0.6 * Engine.time_scale)
	var plan: Dictionary = care()["plan"]
	check("it is planned for the next day", plan.get("sites", []) == ["mill", "ours"] and int(plan.get("day", -1)) == day + 1 and str(plan.get("at", "")) == "12:00", str(plan))
	await _on_paper(sheet_there, "the list with a plan")
	await snap("planned")
	await tap(KEY_ESCAPE)
	await wait(0.6)
	check("the school is still to be decided about, and the card says so", GuideCare.step(state()) in ["rest_paper", "rest_plan"], GuideCare.step(state()))
	await home_to("garage")
	await go_home("Go home", "the_night_it_ran")
	await wait(1.5)
	check("the plan has run", (care()["plan"] as Dictionary).is_empty())
	check("the list says how it went", str(row_of("m_pc")["state"]) in ["done", "off", "no_way_out"], str(row_of("m_pc")))
	print("        step ", step(), ": ", card_text())


func _rest_send() -> void:
	await _read_the_list()
	await tap(KEY_ESCAPE)
	await wait(0.6)
	await now_at("rest_paper")
	await use_spot("errand", "hook_rest_mill")
	await _on_paper(page(), "the sawmill's paper")
	await choose_on_page("Send")
	var along: FixPlay.TakeAlong = places().errands.updates.paper
	check("the paper to write is up", along.is_open)
	await _on_paper(along, "the paper to take along")
	check("an empty one can't be given", along.give.disabled)
	for id: String in ["update_rest", "restart_rest", "let_in", "saw_off", "try_after"]:
		for row: CallRow in along.pad.rows:
			if str(row.get_meta("slip")) == id:
				await mouse(centre_of(row))
				break
		await wait(0.3)
	check("all five lines are on it", along.pad.ids().size() == 5, str(along.pad.ids()))
	await _on_paper(along, "the written paper")
	await snap("paper_written")
	await mouse(centre_of(along.give))
	await wait(0.8)
	check("somebody goes with it", not places().errands.updates.sent("rest_mill").is_empty())
	check("the school is still to be decided about, and the card says so", GuideCare.step(state()) in ["rest_paper", "rest_plan"], GuideCare.step(state()))
	await use_spot("errand", "hook_rest_mill")
	await snap("paper_that_is_on_its_way")
	await tap(KEY_ESCAPE)
	await wait(0.6)
	await home_to("garage")
	for _day: int in 4:
		if paper_state("rest_mill") == "done":
			break
		await go_home("Go home", "they_went")
		await wait(1.5)
	check("the paper is done", paper_state("rest_mill") == "done", paper_state("rest_mill"))


# ---------------------------------------------------------------------------
# The Monday

func _monday() -> void:
	print("        step ", step(), " in the ", places().at)
	if places().at != "clinic":
		await drive("clinic", Vector3(-0.2, 0, 1.7))
	await now_at("monday")
	await birgitta("birgitta_monday")
	await meet("eva", play().people["eva"].global_position + play().people["eva"].global_basis.z * 1.2)
	print("        Eva: ", await hear_out())
	await snap("eva_monday")
	print("        Eva: ", await say("monday/reach"))
	await end_talk()
	check("the Monday is done", (care()["done"] as Dictionary).has(Care.MONDAY))
