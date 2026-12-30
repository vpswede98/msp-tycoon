extends "res://tests/walk_clinic.gd"
## Plays the evenings of the clinic's autumn in the real rooms, with mouse and keyboard and a body that walks.
##
##   godot --path . --script res://tests/walk_care.gd -- <folder for pictures> 1920x1080 xray_card
##
## xray, log, copy, alone, and after _ how it is done:
##   card    what the card says, in its order, from the first minute to the way home
##   own     in an order and a way of the player's own
##   half    the game is left and started again in the middle, more than once
## Each begins on its evening, from a real save of the version before (tests/case_care.gd).

const EVENING: Dictionary[String, int] = {"xray": 1, "log": 2, "copy": 3, "alone": 4}
const BY_XRAY := Vector3(-1.40, 0, -2.95)

var evening: String = ""


## The same walk can be played hidden and in a window at the same time.
func _initialize() -> void:
	SAVE_DIR += "_%d" % OS.get_process_id()
	super()


func _run() -> void:
	evening = mode.get_slice("_", 0)
	way = mode.get_slice("_", 1)
	if DisplayServer.get_name() == "headless":
		Engine.time_scale = 3.0
	await wait(0.3)
	await stop_game()
	var story: RefCounted = (load("res://tests/case_care.gd") as GDScript).new()
	var h: GameHost = story.call("at", EVENING[evening]) as GameHost
	check("the evening is there", (story.get("problems") as Array if story.get("problems") is Array else []).is_empty())
	print("        starts on ", h.get_state()["firm"]["date"]["text"], ", step ", Guide.step(h.get_state()))
	check("the start can be saved", SaveFile.write(h.to_save(), SAVE))
	shot_number = 1
	await start_game()
	player = game.get_node("Player") as Player
	await wait(2.0)
	await call("_%s_%s" % [evening, way])
	print("WALK_CARE %s passed=%d failed=%d" % [mode, passed, failed])
	await stop_game()
	DirAccess.remove_absolute(GameSettings.path)
	clean_up()
	quit(1 if failed > 0 else 0)


func care() -> Dictionary:
	return firm()["care"] as Dictionary


## The game is put away and taken out again. Everything has to be as it was.
func again(where: String) -> void:
	var had: Dictionary = care().duplicate(true)
	var before: String = JSON.stringify([had, step(), state()["place"]["at"]])
	game.call("_save")  # as it does when somebody quits
	await stop_game()
	await start_game()
	player = game.get_node("Player") as Player
	await wait(2.5)
	await until(func() -> bool: return places().at == str(state()["place"]["at"]) and (places().is_garage() or play() != null) and not bool(game.get("_day_busy")), 20.0)
	check("after a pause it goes on: " + where, JSON.stringify([care(), step(), state()["place"]["at"]]) == before, step())
	for part: String in had:
		if JSON.stringify(had[part]) != JSON.stringify(care()[part]):
			print("        %s was %s and is %s" % [part, had[part], care()[part]])


# ---------------------------------------------------------------------------
# Evening 1: Stellan and the X-ray pictures

func _eva_rings(lines: Array[String]) -> void:
	await now_at("care_phone")
	var phone: Node3D = game.get_node("Mobile") as Node3D
	var from: Vector3 = phone.global_position + Vector3(0, 0, 0.75)
	check("it rings", await until(func() -> bool: return bool(phone.call("is_ringing")), 14.0))
	await look(from, phone.global_position)
	await snap("phone_rings")
	await click_on("phone", spot_under(phone).target, from, "Answer")
	check("Eva talks", await until(func() -> bool: return talk().is_open))
	await wait(0.8)
	await snap("eva_on_the_phone")
	for line: String in lines:
		print("        Eva: ", await say(line))
	await snap("eva_last_line")
	await end_talk()


func _stellan(lines: Array[String], picture: String = "") -> String:
	var heard: String = ""
	if not talk().is_open:
		await click_on("stellan", "", RECEPTION, "Talk to Stellan")
		check("Stellan answers", await until(func() -> bool: return talk().is_open))
		await wait(0.5)
		if picture != "":
			await snap(picture)
	for line: String in lines:
		heard = await say(line)
		print("        Stellan, %s: %s" % [line, heard])
	return heard


func _allow(id: String, to_ip: String, from_ip: String = "", port: String = "5900") -> void:
	var page: Sheet = await _open_page(id, 2)
	await fill(edit_of(page.get("_rule"), "port"), port)
	await fill(edit_of(page.get("_rule"), "to_ip"), to_ip)
	if from_ip != "":
		await fill(edit_of(page.get("_rule"), "from"), from_ip)
	await snap("rule_" + id)
	await mouse(centre_of(page.get("_rule_go") as Control))
	await wait(0.6)
	check("the rule is there in " + id, (device(id)["rules"] as Array).any(func(one: Dictionary) -> bool: return int(one["port"]) == int(port)), str(device(id)["rules"]))
	await _shut_page()


func _to_cupboard() -> void:
	if not bool(play().room.call("is_door_open", "cupboard")):
		await click_on("door", "cupboard", PASSAGE)
		await wait(1.6)


func _gateway(ip: String) -> void:
	await sit("k_xray")
	await wait(1.0)
	await set_pc("k_xray", str(device("k_xray")["ports"]["eth0"]["ip"]), "255.255.255.0", ip)
	await snap("xray_gateway")
	await stand()


## Where he is let in, one router at a time as the card names them.
func _rules_as_told() -> void:
	for i: int in 3:
		var goal: Dictionary = Guide.targets(state())
		if step() != "xray_rule":
			return
		var id: String = str(goal["device"])
		check("the mark is on a router", mark_texts().size() == 1, "%s %s" % [id, str(mark_texts())])
		if id in ["k_router", "k_r8", "k_r5"]:
			await _to_cupboard()
		var routers: Array = ["k_air", "k_router"].filter(func(one: String) -> bool: return one != id and (device(one)["rules"] as Array).is_empty())
		var to: String = str(device("k_xray")["ports"]["eth0"]["ip"])
		if bool(device(id)["wan_linked"]) and not routers.is_empty():
			to = str(device(routers[0])["ports"]["wan"]["ip"])
		await _allow(id, to)


func _xray_card() -> void:
	await _eva_rings(["june", "sticker", "come"])
	await now_at("go_clinic_xray")
	await wait(1.0)
	await snap("card_go")
	await drive("clinic", Vector3(-0.2, 0, 1.7))
	await snap("clinic_first_look")
	check("somebody waits on the telephone", bool(care()["door"]["on_phone"]))
	await now_at("xray_rule")
	await meet("birgitta", Vector3(-0.9, 0, 2.55))
	await snap("birgitta_first")
	print("        Birgitta: ", await hear_out())
	await end_talk()
	await look(RECEPTION, spot_of("stellan", "").global_position)
	await snap("receiver")
	await _stellan(["router", "address", "what"], "stellan_first")
	await snap("stellan_lines")
	await end_talk()
	await tap(KEY_F1)
	await wait(1.0)
	await snap("jocke_hint")
	await _rules_as_told()
	await now_at("xray_try")
	await wait(1.0)
	await snap("card_try")
	await _stellan(["try"])
	await wait(0.4)
	await snap("stellan_no_answer")
	await mouse(centre_of(talk().get("_why") as Control))
	await wait(3.5)
	await snap("why_no_way_back")
	await tap(KEY_ESCAPE)
	await wait(0.6)
	if talk().is_open:
		await end_talk()
	await now_at("xray_no_way_back")
	await snap("card_no_way_back")
	await _to_cupboard()
	await look(CUPBOARD + Vector3(-0.15, 0, 0.25), spot_of("care_paper", "delivery_note").global_position)
	await snap("cupboard_door_papers")
	await click_on("care_paper", "delivery_note", CUPBOARD + Vector3(-0.15, 0, 0.25), "Read Corvane")
	await snap("delivery_note")
	await tap(KEY_ESCAPE)
	await wait(0.5)
	await _gateway(str(device("k_treat")["gateway"]))
	await now_at("xray_try")
	await _stellan(["try"])
	await snap("stellan_in")
	await end_talk()
	await now_at("xray_served")
	check("the receiver is on the hook", not bool(care()["door"]["on_phone"]) and spot_of("stellan", "") == null)
	await wait(1.0)
	await snap("card_served")
	await look(Vector3(0.55, 0, -1.35), Vector3(-0.35, 1.25, -3.3))
	await wait(0.4)
	await snap("eva_by_the_pictures")
	await sit("k_treat")
	await wait(1.0)
	await snap("picture_program")
	await wait(8.0)
	await snap("picture_program_black")
	await stand()
	await meet("eva", Vector3(0.35, 0, -1.9))
	await hear_out()
	print("        Eva: ", await say("xray/you_served"))
	await snap("eva_sees_it")
	await end_talk()
	await wait(0.6)
	await _way_home_from_xray()


func _way_home_from_xray() -> void:
	if step() == "save_air":
		await snap("card_save_air")
		await _save_air()
	await now_at("care_home")
	await wait(1.0)
	await snap("card_home")
	await drive("garage", BY_DOOR)
	if str(clinic()["contract"]) == "month":
		# She pays by the month, and an evening like this one is in it.
		check("there is nothing to invoice", (care()["due"] as Array).is_empty() and Guide.is_idle(step()), step())
		await snap("evening_over")
		await _home_after("xray")
		return
	await now_at("xray_bill")
	await use_thing("InvoicePad", BENCH_FROM, "Fill in a blank invoice", "_invoice_sheet")
	await wait(0.5)
	await snap("invoice")
	await mouse(centre_of(sheet("_invoice_sheet").get("_post") as Button))
	await wait(0.6)
	check("it is posted", (care()["due"] as Array).is_empty() and (care()["invoices"] as Array).size() == 1, str(care()["due"]))
	await snap("invoice_posted")
	await esc_closes("_invoice_sheet")
	await wait(1.0)
	await snap("evening_over")
	check("the evening leads home", Guide.is_idle(step()), step())
	var card: String = await go_home("Go home", "day_card")
	print("        the card: ", card)
	await wait(1.5)
	check("the next evening comes", str(care()["stage"]) == Care.LOG or Guide.is_idle(step()), step())
	await snap("next_day")


## He has been told on the phone by whoever goes there. The gateway first, then the address of Corvane only, and a port of the player's own.
func _xray_own() -> void:
	await _eva_rings(["come"])
	await drive("clinic", Vector3(-0.2, 0, 1.7))
	check("he can walk to the treatment room", await walk([Vector3(0.9, 0, 2.3), Vector3(1.4, 0, 0.3), PASSAGE, Vector3(0.45, 0, -1.50), Vector3(0.15, 0, -2.5)]))
	await meet("eva", Vector3(-0.2, 0, -2.2))
	print("        Eva: ", await hear_out())
	await end_talk()
	await meet("eva", Vector3(-0.2, 0, -2.2))
	print("        Eva again: ", await hear_out())
	await end_talk()
	await _gateway(str(device("k_treat")["gateway"]))
	await _stellan(["address", "updates"], "stellan_first")
	await _stellan(["try"])
	await snap("stellan_not_let_in")
	await end_talk()
	var strict: String = "192.0.2.150"
	await _to_cupboard()
	await _allow("k_router", str(device("k_xray")["ports"]["eth0"]["ip"]), strict)
	if (device("k_air")["rules"] as Array).is_empty() and step() == "xray_rule":
		await _allow("k_air", str(device("k_router")["ports"]["wan"]["ip"]), strict)
	await now_at("xray_try")
	print("        Birgitta meanwhile")
	await meet("birgitta", Vector3(-0.9, 0, 2.55))
	print("        Birgitta: ", await hear_out())
	await end_talk()
	await _stellan(["try"])
	await end_talk()
	await now_at("xray_served")
	await meet("birgitta", Vector3(-0.9, 0, 2.55))
	print("        Birgitta after: ", await hear_out())
	await snap("birgitta_after")
	await end_talk()
	# Home without having asked Eva.
	await drive("garage", BY_DOOR)
	await wait(1.5)
	await snap("home_without_eva")
	print("        step ", step(), ": ", said())


func _xray_half() -> void:
	await _eva_rings(["come"])
	await again("after the call")
	await drive("clinic", Vector3(-0.2, 0, 1.7))
	await again("at the clinic, Stellan waits")
	check("the receiver still lies there", spot_of("stellan", "") != null)
	await _stellan(["router"])
	await end_talk()
	await again("he has been greeted")
	await _rules_as_told()
	await again("the rules are there")
	await _stellan(["try"])
	await end_talk()
	await again("no way back")
	await now_at("xray_no_way_back")
	await _stellan(["drive", "drive/yes"])
	await snap("stellan_drives")
	if talk().is_open:
		await end_talk()
	await now_at("xray_drives")
	await again("he comes himself")
	await meet("eva", Vector3(-0.2, 0, -2.2))
	await hear_out()
	print("        Eva: ", await say("xray/you_drives"))
	await end_talk()
	await _way_home_from_xray()


## In a hurry the clock of the game runs faster than the one a double click is measured with.
func say(id: String) -> String:
	await hear_out()
	var paper: Rect2 = (talk().get("_paper") as Control).get_global_rect()
	if not root.get_visible_rect().encloses(paper):
		check("the whole talk is on the screen", false, "%s in %s" % [paper, root.get_visible_rect()])
	await wait(0.6 * Engine.time_scale)
	return await super(id)


func end_talk() -> void:
	await wait(0.6 * Engine.time_scale)
	await mouse(centre_of(talk().get("_leave") as Control))
	if not await until(func() -> bool: return not talk().is_open, 3.0):
		print("        Leave had to be clicked twice, focus ", root.gui_get_focus_owner(), " leave ", (talk().get("_leave") as Button).get_global_rect(), " under the mouse ", root.gui_get_hovered_control(), " mouse mode ", Input.mouse_mode, " said: ", said())
		await wait(0.6 * Engine.time_scale)
		await mouse(centre_of(talk().get("_leave") as Control))
	check("the talk is over", await until(func() -> bool: return not talk().is_open))
	await wait(0.4)


# ---------------------------------------------------------------------------
# Evening 2: the router's log

func _log() -> Dictionary:
	return care()["log"] as Dictionary


func _log_sheet() -> LogSheet:
	return places().errands.get("_sheet") as LogSheet


## Pull the paper there and put a ring round the first line that belongs to `what`.
func _ring(what: String, picture: String = "") -> void:
	var lines: Array = _log()["lines"]
	for number: int in lines.size():
		if str(lines[number]["who"]) != what:
			continue
		_log_sheet().go_to(number)
		await wait(0.6 * Engine.time_scale)
		await mouse(_log_sheet().place_of(number))
		await wait(0.8)
		check("a ring round one that is %s" % what, (_log()["marks"] as Array).has(lines[number]["id"]))
		print("        Jocke: ", _log_sheet().said())
		if picture != "":
			await snap(picture)
		return
	check("there is one that is " + what, false)


func _ring_micke(lines: Array[String]) -> void:
	var phone: Node3D = game.get_node("Mobile") as Node3D
	var from: Vector3 = phone.global_position + Vector3(0, 0, 0.75)
	await look(from, phone.global_position)
	await click_on("phone", spot_under(phone).target, from, "Call Micke")
	check("Micke answers", await until(func() -> bool: return talk().is_open))
	await wait(0.6)
	await snap("micke_answers")
	for line: String in lines:
		print("        Micke, %s: %s" % [line, await say(line)])
	await snap("micke_talks")
	if talk().is_open:
		await end_talk()


func _micke_rule() -> int:
	for rule: Dictionary in device("router5")["rules"]:
		if int(rule["port"]) == 22 and str(rule["to_ip"]) == str(_micke_line()["machine_ip"]):
			return int(rule["id"])
	return rule_id(22)


func _micke_line() -> Dictionary:
	var out: Dictionary = {"machine_ip": ""}
	for machine: Dictionary in device("server").get("machines", []) as Array:
		if str(machine.get("customer", "")) == "micke":
			out["machine_ip"] = str(machine.get("ip", ""))
	return out


func _look_at_the_paper() -> void:
	await look(Vector3(0.75, 0, 1.2), Vector3(-0.1, 0.3, -1.6))
	await wait(1.0)
	await snap("paper_through_the_garage")
	await look(Vector3(0.45, 0, -0.35), Vector3(-0.12, 0.45, -2.3))
	await wait(0.5)
	await snap("paper_from_the_bench")
	await look(Vector3(0.45, 0, 1.0), Vector3(-0.12, 0.05, 1.85))
	await wait(0.5)
	await snap("paper_where_the_car_stood")


func _log_card() -> void:
	await now_at("log_read")
	await snap("log_begins")
	await _look_at_the_paper()
	check("one mark, on the paper", Array(mark_texts()) == ["read this"], str(mark_texts()))
	await click_on("thing", "log", Vector3(0.05, 0, -1.75), "Read the router's log")
	check("the pages are up", _log_sheet().is_open)
	await wait(0.6)
	await snap("log_first_page")
	for what: String in _log()["to_find"]:
		await _ring(what, "ring_" + what)
	await now_at("log_do")
	await snap("log_all_found")
	await tap(KEY_ESCAPE)
	await wait(0.8)
	await snap("log_do")
	await _ring_micke(["up", "tries", "password", "change", "from", "work_address"])
	await _only_micke()
	await wait(1.5)
	print("        after the rules: ", step(), " ", said(), " micke ", care()["micke"])
	await snap("only_micke")
	check("he gets in from both, and nobody else does", bool(care()["micke"]["home"]) and bool(care()["micke"]["work"]) and not bool(care()["micke"]["stranger"]), str(care()["micke"]))
	await _home_after("log")


## One rule from his home, and a copy of it from his work.
func _only_micke() -> void:
	await use_router5()
	await open_tab(2)
	var page: Sheet = sheet("_router5_sheet")
	var id: int = _micke_rule()
	var people: Dictionary = {}
	for one: Dictionary in _log()["people"]:
		people[str(one["name"])] = str(one["ip"])
	print("        the slip: ", people)
	var home: String = str(people.get("Micke", ""))
	await add_rule({"from": home}, false, id)
	await add_rule({"from": "192.0.2.46"}, false, id)
	await mouse(centre_of(page.call("row_button", id, "Remove") as Control))
	await wait(0.6)
	await snap("rules_for_micke")
	await _shut_page()


func _home_after(what: String) -> void:
	check("the evening is over", Guide.is_idle(step()), step())
	var before: String = str(care()["stage"])
	var card: String = await go_home("Go home", "day_card_after_" + what)
	print("        the card: ", card)
	await wait(1.5)
	print("        then: ", firm()["date"]["text"], ", ", care()["stage"], ", ", step(), ": ", said())
	await snap("day_after_" + what)
	if str(care()["stage"]) == before and not Guide.is_idle(step()):
		print("        something came in between")


## The stranger first, a wrong one, and Micke shut out by a rule for his home alone.
func _log_own() -> void:
	await _ring_micke_not_yet()
	await look(Vector3(0.45, 0, 1.0), Vector3(-0.12, 0.05, 1.85))
	await wait(0.3)
	check("the heap says the same as the bench", prompt() == "Read the router's log", prompt())
	await click_world()
	await wait(0.6)
	check("the pages are up from the heap too", _log_sheet().is_open)
	await _ring("got")
	await _ring("stranger")
	await _ring("")
	await tap(KEY_ESCAPE)
	await wait(0.6)
	print("        half way: ", step(), " ", said())
	await use_router5()
	var page: Sheet = sheet("_router5_sheet")
	await open_tab(2)
	await snap("router_with_a_log")
	await mouse(centre_of((page.get("_log_row") as Control).get_child(-1) as Control))
	await wait(0.8)
	check("the router's page leads to the log", _log_sheet().is_open)
	for what: String in _log()["to_find"]:
		if not (_log()["found"] as Array).has(what):
			await _ring(what)
	await tap(KEY_ESCAPE)
	await wait(0.6)
	await use_router5()
	await open_tab(2)
	var id: int = _micke_rule()
	await add_rule({"from": str((_log()["people"] as Array).filter(func(one: Dictionary) -> bool: return str(one["name"]) == "Micke")[0]["ip"])}, false, id)
	await mouse(centre_of(page.call("row_button", id, "Remove") as Control))
	await _shut_page()
	await wait(1.0)
	await _home_after("log")
	for i: int in 4:
		if step() == "log_micke_shut":
			break
		await go_home("Go home", "")
	await now_at("log_micke_shut")
	await snap("card_micke_shut")
	await sit("pc1")
	await wait(0.5)
	await open_mail("micke_shut")
	await snap("mail_micke_shut")
	await stand()
	await use_router5()
	await open_tab(2)
	await add_rule({"from": "192.0.2.46"}, false, _micke_rule())
	await _shut_page()
	await wait(0.6)
	check("with a rule for his work as well, nothing is left of it", step() != "log_micke_shut", step())
	await snap("micke_in_again")


func _ring_micke_not_yet() -> void:
	var phone: Node3D = game.get_node("Mobile") as Node3D
	check("nobody can be rung before he has been found", not spot_under(phone).enabled)


func _log_half() -> void:
	await click_on("thing", "log", Vector3(0.05, 0, -1.75), "Read the router's log")
	var all: Array = _log()["to_find"]
	await _ring(str(all[0]))
	await _ring(str(all[1]))
	await tap(KEY_ESCAPE)
	await wait(0.5)
	await again("two rings")
	await click_on("thing", "log", Vector3(0.05, 0, -1.75), "Read the router's log")
	await snap("rings_are_still_there")
	for i: int in range(2, all.size()):
		await _ring(str(all[i]))
	await tap(KEY_ESCAPE)
	await wait(0.5)
	await again("all are found")
	await _ring_micke(["up", "password", "change", "bye"])
	await again("Micke has a new password")
	await _home_after("log")


# ---------------------------------------------------------------------------
# Evening 3: the copies

func _copies() -> CareWindow:
	return ((play() as ClinicPlay).get("_care") as CarePlay).get("_copies") as CareWindow


func _task(key: String) -> Control:
	return (_copies().get("_tasks") as Dictionary)[key] as Control


func _on_screen(control: Control) -> void:
	await screen_click("k_rec", centre_of(control))
	await wait(0.5)


func _pick_copy(kind: String) -> void:
	var table: Control = _copies().get("_table")
	await screen_click("k_rec", table.global_position + Vector2(200, CareWindow.HEAD_ROW + CareWindow.ROW * (float(CareWindow.KINDS.find(kind)) + 0.5)))
	await wait(0.5)
	check("the place is chosen: " + kind, str(_copies().get("_chosen")) == kind)


func _copy_button(key: String) -> void:
	var button: Button = (_copies().get("_buttons") as Dictionary)[key]
	check("the button %s can be used" % key, button.is_visible_in_tree() and not button.disabled, button.text)
	await _on_screen(button)
	await wait(1.6)


func _to_the_clinic(picture: String) -> void:
	await drive("clinic", Vector3(-0.2, 0, 1.7))
	await wait(0.8)
	await snap(picture)


func _viktors_disk() -> void:
	await meet("birgitta", Vector3(-0.9, 0, 2.55))
	print("        Birgitta: ", await hear_out())
	await snap("birgitta_copy")
	print("        Birgitta: ", await say("copy/disk"))
	await snap("birgitta_disk")
	await end_talk()
	await sit("k_rec")
	await wait(0.5)
	await _on_screen(_task("copies"))
	await snap("copies_window")
	await _pick_copy("viktor")
	await _copy_button("back")
	await snap("old_page_back")
	await _copy_button("open_page")
	await snap("patients_old")
	await stand()


func _copy_card() -> void:
	await now_at("copy_mail")
	await snap("copy_begins")
	await sit("pc1")
	await open_mail("birgitta_disk")
	await snap("birgitta_mail")
	await stand()
	await now_at("care_go")
	await _to_the_clinic("clinic_for_the_copy")
	await now_at("copy_look")
	await _viktors_disk()
	await now_at("copy_old")
	await snap("card_old_page")
	await meet("birgitta", Vector3(-0.9, 0, 2.55))
	await hear_out()
	print("        Birgitta: ", await say("copy/you_page"))
	await snap("birgitta_old_page")
	for line: String in ["copy/when", "copy/stopped"]:
		if (care()["lines"]["birgitta"] as Array).has(line):
			print("        Birgitta, %s: %s" % [line, await say(line)])
	print("        what else: ", care()["lines"]["birgitta"])
	await end_talk()
	await now_at("copy_make")
	await tap(KEY_F1)
	await wait(1.0)
	await snap("copy_make_hint")
	await meet("eva", play().people["eva"].global_position + _to_her())
	print("        Eva: ", await hear_out())
	print("        Eva: ", await say("copy/copy_treat"))
	await snap("eva_asks_what_it_cannot")
	print("        Eva: ", await say("copy/catch/one_night"))
	await end_talk()
	await sit("k_rec")
	await wait(0.4)
	await _on_screen(_task("copies"))
	await _pick_copy("copy_treat")
	await snap("copies_treat")
	await _copy_button("set")
	await _copy_button("now")
	await snap("copy_made")
	await now_at("copy_back")
	await _copy_button("back")
	await _copy_button("open_page")
	await snap("patients_new")
	await stand()
	await now_at("copy_label")
	await wait(1.0)
	await snap("card_label")
	await _put_label()
	await meet("birgitta", Vector3(-0.9, 0, 2.55))
	await hear_out()
	print("        Birgitta: ", await say("copy/done_you"))
	await end_talk()
	check("home, or the W4 first, which nobody has saved in this game", step() in ["care_home", "save_air"], step())
	await drive("garage", BY_DOOR)
	await now_at("copy_bill")
	await use_thing("InvoicePad", BENCH_FROM, "Fill in a blank invoice", "_invoice_sheet")
	await wait(0.5)
	await snap("copy_invoice")
	await mouse(centre_of(sheet("_invoice_sheet").get("_post") as Button))
	await wait(0.6)
	await esc_closes("_invoice_sheet")
	await wait(1.0)
	await _home_after("copy")


## In front of Eva, where there is floor to stand on.
func _to_her() -> Vector3:
	var at: Vector3 = play().people["eva"].global_position
	return play().people["eva"].global_basis.z * 0.85 if at.z < 0.0 else Vector3(0.7, 0, 0.5)


func _put_label() -> void:
	await _to_cupboard()
	await click_on("care_label", "", CUPBOARD + Vector3(-0.15, 0, 0.25), "Put up a label")
	await wait(0.6)
	var maker: LabelSheet = ((play() as ClinicPlay).get("_care") as CarePlay).get("_label_sheet") as LabelSheet
	check("the label maker is out", maker.is_open)
	await fill(maker.field("name"), str(firm()["name"]))
	await fill(maker.field("phone"), str(care()["phone"]))
	await snap("label_typed")
	await mouse(maker.place_of("print"))
	await wait(1.2)
	check("it is the right number", bool(care()["label_right"]), str(care()["label"]))
	await snap("label_up")
	await tap(KEY_ESCAPE)
	await wait(0.6)
	await look(CUPBOARD + Vector3(-0.15, 0, 0.25), spot_of("care_label", "").global_position)
	await snap("label_on_the_door")


# ---------------------------------------------------------------------------
# Evening 4: the computer that is shut in

const MASK := "255.255.255.0"


func _answer_eva() -> void:
	await now_at("alone_ask")
	await sit("pc1")
	await open_mail("eva_alone")
	await snap("eva_asks")
	await screen_click("pc1", centre_of((pc().get("_mail_actions") as Array).filter(func(one: Button) -> bool: return one.is_visible_in_tree())[0] as Control))
	await wait(0.8)
	await snap("eva_is_answered")
	await stand()
	if step() == "copy_bill":
		await use_thing("InvoicePad", BENCH_FROM, "Fill in a blank invoice", "_invoice_sheet")
		await wait(0.5)
		await mouse(centre_of(sheet("_invoice_sheet").get("_post") as Button))
		await wait(0.6)
		if sheet("_invoice_sheet").is_open:
			await esc_closes("_invoice_sheet")
	await now_at("alone_parts")
	print("        he says: ", GuideCare.texts(state(), "alone_parts")["say"])
	await wait(1.2)
	await snap("card_parts")


## From the price list, or the one of our own that is written under it.
func _have_sent(item: String) -> void:
	await use_thing("PriceList", BENCH_FROM, "Read Datorhallen's price list", "_shop_sheet")
	await wait(0.4)
	await snap("price_list")
	var list: Sheet = sheet("_shop_sheet")
	var button: Button = null
	for one: Node in list.find_children("*", "Button", true, false):
		if str(one.get_meta("item", "")) == item and (one as Button).is_visible_in_tree():
			button = one as Button
	check(item + " can be had", button != null)
	if button != null:
		await mouse(centre_of(button))
		await wait(0.9)
	check(item + " is on its way", (firm()["orders"] as Array).any(func(one: Dictionary) -> bool: return str(one["item"]) == item and str(one.get("site", "")) == "clinic"), str(firm()["orders"]))
	await snap("price_list_after")
	if list.is_open:
		await esc_closes("_shop_sheet")


func _until_the_day() -> void:
	for i: int in 6:
		if step() == "care_go":
			break
		print("        the card: ", await go_home("Go home", "day_card_%d" % i))
		await wait(1.2)
	await now_at("care_go")


func _other_end(port_id: String) -> String:
	for cable: Dictionary in state()["cables"]:
		if [cable["a"], cable["b"]].has(port_id):
			return str(cable["b"] if str(cable["a"]) == port_id else cable["a"])
	check(port_id + " has a cable", false)
	return ""


func _tell_birgitta() -> void:
	await meet("birgitta", Vector3(-0.9, 0, 2.55))
	print("        Birgitta: ", await hear_out())
	await say("pause")
	await snap("birgitta_has_paper")
	await end_talk()


## The box from the floor. The R8 takes the place of the clinic's router, the R5 stands beside it.
func _unpack_router(item: String) -> void:
	await _to_cupboard()
	await wait(0.6)
	await snap("box_on_the_floor")
	if item == "r8":
		await _unpack("r8")
		return
	await click_on("box", item, CUPBOARD, "Unpack")
	await wait(1.0)
	check("the router is on the shelf", bool(device("k_r5").get("present", false)))
	await look(CUPBOARD, Vector3(1.40, 1.05, -3.40))
	await snap("router_on_the_shelf")


func _xray_address(ip: String, gateway: String) -> void:
	await sit("k_xray")
	await wait(0.8)
	await set_pc("k_xray", ip, MASK, gateway)
	await wait(0.4)
	check("the X-ray computer is " + ip, str(device("k_xray")["ports"]["eth0"]["ip"]) == ip)
	await snap("xray_address")
	await stand()


func _pictures_window() -> PictureWindow:
	return ((play() as ClinicPlay).get("_care") as CarePlay).get("_pictures") as PictureWindow


## Where the program in the treatment room asks for the pictures.
func _pictures_from(ip: String, picture: String) -> void:
	await sit("k_treat")
	await wait(0.6)
	var window: PictureWindow = _pictures_window()
	if not window.visible:
		await screen_click("k_treat", centre_of(window.get("_task") as Control))
		await wait(0.5)
	await snap(picture + "_before")
	await screen_click("k_treat", centre_of(window.get("_edit") as Control))
	await tap(KEY_A, 0, true)
	await tap(KEY_DELETE)
	await type(ip)
	await screen_click("k_treat", centre_of(window.get("_use") as Control))
	await wait(1.0)
	await snap(picture)
	check("the pictures come from " + ip, str(care()["pictures"]) == ip, str(care()["pictures"]))
	await stand()


func _what_gets_in(when: String) -> void:
	print("        %s: step %s, pictures %s, in: %s, street: %s" % [when, step(), care()["pictures_work"],
			(care()["gets_at"] as Array).map(func(one: Dictionary) -> String: return "%s %s %s" % [one["from"], one["ask"], one["way"]]), (care()["street"] as Array).size()])


func _ends_well() -> void:
	check("only the pictures get through", bool(care()["alone"]), str(care()["gets_at"]))
	for need: Dictionary in clinic()["needs"]:
		check("%s works" % need["id"], bool(need["ok"]), str(need["text"]))
	await now_at("alone_show")
	await meet("birgitta", Vector3(-0.9, 0, 2.55))
	print("        Birgitta: ", await hear_out())
	print("        Birgitta tried: ", await say("alone/you_finished"))
	await snap("birgitta_tried")
	await end_talk()
	# The W4 may have a setting that was never saved. That has nothing to do with this, and is said on the way out.
	check("the evening can end", await until(func() -> bool: return step() in ["care_home", "save_air"]), step())
	await drive("garage", BY_DOOR)
	await now_at("alone_bill")
	await use_thing("InvoicePad", BENCH_FROM, "Fill in a blank invoice", "_invoice_sheet")
	await wait(0.5)
	await snap("alone_invoice")
	await mouse(centre_of(sheet("_invoice_sheet").get("_post") as Button))
	await wait(0.6)
	await esc_closes("_invoice_sheet")
	await wait(1.0)
	await _home_after("alone")


## A router of the clinic's own in front of the X-ray computer, as Jocke says it.
func _wall(half: bool = false) -> void:
	var treat: String = str(device("k_treat")["ports"]["eth0"]["ip"])
	var gateway: String = str(device("k_treat")["gateway"])
	await _pull("k_panel/c2")
	await _plug("k_r5/wan")
	await _lead("k_r5/lan1", "k_panel/c2")
	await look(CUPBOARD, Vector3(1.40, 1.05, -3.40))
	await snap("cupboard_with_the_wall")
	if half:
		await again("the cables are moved")
		await _to_cupboard()
	_what_gets_in("the cables are moved")
	var page: Sheet = await _open_page("k_r5", 0)
	await fill(edit_of(page.get("_lan"), "ip"), "192.168.77.1")
	await press(page, "Apply")
	await wait(0.6)
	check("a network nobody else uses", str(device("k_r5")["ports"]["lan1"]["ip"]) == "192.168.77.1", str(device("k_r5")["ports"]["lan1"]))
	await _shut_page()
	await _internet_fixed("k_r5", "192.168.1.21", gateway)
	await _allow("k_r5", "192.168.77.20", treat, "104")
	if half:
		await again("the rule is there")
	await _xray_address("192.168.77.20", "192.168.77.1")
	_what_gets_in("it has moved")
	await now_at("alone_too_much")
	await wait(1.0)
	await snap("card_pictures_stopped")
	if half:
		await again("no pictures")
	await _pictures_from("192.168.1.21", "pictures_again")
	_what_gets_in("the pictures are back")


func _alone_card() -> void:
	await _answer_eva()
	var ours: bool = GuideCare._has_spare_r5(state())
	await _have_sent("r5_attic" if ours else "r5w")
	await _until_the_day()
	await _to_the_clinic("clinic_to_shut_in")
	await now_at("alone_make")
	await wait(1.0)
	await snap("card_unpack")
	check("the mark is on the box", mark_texts().size() == 1, str(mark_texts()))
	await _tell_birgitta()
	await _unpack_router("r5_attic" if ours else "r5w")
	await tap(KEY_F1)
	await wait(1.2)
	await snap("jocke_first_hint")
	await _wall()
	await _ends_well()


## The new network, and what may get into it.
func _xray_net() -> void:
	var page: Sheet = await _open_page("k_router", 3)
	for pair: Array in [["name", "X-ray"], ["ip", "192.168.30.1"], ["mask", MASK]]:
		await fill(edit_of(page.get("_net"), pair[0]), pair[1])
	await mouse(centre_of(page.get("_net")["port"]["boxes"]["lan3"] as Control))
	await mouse(centre_of(page.get("_net_go") as Control))
	await wait(0.6)
	check("the X-ray computer has a network", (device("k_router")["nets"] as Array).size() == 2, str(device("k_router")["nets"]))
	await snap("xray_net")
	await _shut_page()


## What gets from the clinic's own network to the X-ray computer's. `typed` is what is written in the field.
func _only_ports(typed: String, picture: String) -> void:
	var page: Sheet = await _open_page("k_router", 3)
	var own: int = int((device("k_router")["nets"] as Array)[-1]["id"])
	await mouse(centre_of(page.call("pair_button", 1, own) as Control))
	await wait(0.4)
	await fill(edit_of(page.get("_pair_ports"), "ports"), typed)
	await snap(picture + "_typed")
	await mouse(centre_of(find_button(page.get("_pair_part") as Control, "Save")))
	await wait(0.7)
	await snap(picture)
	print("        the router says: ", (page.get("_state") as Dictionary)["nets"])
	await _shut_page()


## The R8, in an order of the player's own: the address first, then the program, then the cables, everything open to begin with, and one port that is wrong.
func _alone_own() -> void:
	await _answer_eva()
	await _have_sent("r8")
	await _until_the_day()
	await _to_the_clinic("clinic_with_an_r8")
	await _tell_birgitta()
	await _xray_address("192.168.30.20", "192.168.30.1")
	_what_gets_in("only another address")
	await wait(0.8)
	await snap("card_no_pictures")
	await _pictures_from("192.168.30.20", "pictures_wrong")
	await _unpack_router("r8")
	await _xray_net()
	await _pull(_other_end("k_panel/c2"))
	await _plug("k_router/lan3")
	_what_gets_in("a network of its own, open to all")
	await now_at("alone_too_little")
	await wait(1.0)
	await snap("card_still_gets_in")
	await _only_ports("104, 5900", "two_ports")
	_what_gets_in("two ports")
	await now_at("alone_too_little")
	await sit("k_rec")
	await wait(0.5)
	await console("k_rec", "ping 192.168.30.20")
	await wait(2.0)
	await snap("reception_pings_in_vain")
	await stand()
	await _only_ports("5900", "wrong_port")
	await now_at("alone_too_much")
	await _only_ports("tcp 104", "only_the_pictures")
	_what_gets_in("only the pictures")
	await _ends_well()


## The game is left and started again in the middle, with the box unopened, with cables moved and with the pictures gone.
func _alone_half() -> void:
	await _answer_eva()
	await again("Eva is answered")
	await _have_sent("r5w")
	await again("it is ordered")
	await _until_the_day()
	await _to_the_clinic("clinic_half")
	await again("the box is unopened")
	await _unpack_router("r5w")
	await _wall(true)
	await again("it is shut in")
	await _ends_well()
