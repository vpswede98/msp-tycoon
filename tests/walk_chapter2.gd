extends "res://tests/walk_clinic.gd"
## Chapter 2 from the morning after the power cut until Micke sits under the hood, as one game that is never
## broken off: every click, key and letter is an event, and nothing goes through the host behind the screen.
## What is done next is what the card in the corner says. In every evening the game is quit from its menu once
## and loaded again.
##
##   godot --path . --script res://tests/walk_chapter2.gd -- <folder for pictures> 1920x1080 <way> <save>
##
## <way> is how the waiting room is kept apart, P to S. The save is copied and never written to.
## It fails on a script error, a card that says nothing is waiting while something is, two evenings in a row
## with nothing new, and a step that nothing leads on from.

const EVENINGS_AT_MOST := 16
const ACTS_AT_MOST := 30
## The game is quit and loaded after the first of these in an evening, so that it happens in every place.
const QUITS_AFTER: PackedStringArray = ["find_air", "visit_invoice", "boxes", "keep_apart", "go_office", "go_desk", "office_server", "stage_month", "stage_month_rent",
		"micke_more", "tomas_moved", "meter_there"]
## What has nothing for Jocke to say.
const SILENT: PackedStringArray = ["stage_end"]
const CLINIC_FROM := Vector3(-0.2, 0, 1.7)

var evenings: Array[Dictionary] = []   ## {"date", "card", "acts": [], "loaded"}
var _slip_since: float = 0.0
var _slips: PackedStringArray = PackedStringArray()
var _seen_card: String = ""
var _over: bool = false
var _faults: PackedStringArray = PackedStringArray()


func _run() -> void:
	await wait(0.3)
	await stop_game()
	OutWork.forced = 1
	var args: PackedStringArray = OS.get_cmdline_user_args()
	way = mode
	check("the save is copied", DirAccess.copy_absolute(args[3], SAVE) == OK, args[3])
	process_frame.connect(_watch_the_screen)
	shot_number = 1
	await start_game()
	await wait(2.0)
	check("the save is taken: the firm and the day are the player's own", int(firm()["day"]) > 80 and str(firm().get("name", "")) != "", str(firm()["day"]))
	_begin_evening("")
	await _calm()
	if card_text().contains("read the one from Micke"):
		await _read_micke()
	while evenings.size() <= EVENINGS_AT_MOST and not _over:
		if not await _one_evening():
			break
	check("Micke sits under the hood", bool(office()["micke"]), "it ended on %s, at %s" % [firm()["date"]["text"], step()])
	check("every save on the way was written", not could_not_save, SaveFile.last_error)
	print("\n== the evenings")
	for evening: Dictionary in evenings:
		print("  %s  %s" % [evening["date"], ", ".join(PackedStringArray(evening["acts"] as Array))])
	print("== explained on the way: ", ", ".join(_slips))
	for fault: String in _faults:
		print("FAULT  ", fault)
	print("WALK_CHAPTER2 %s passed=%d failed=%d" % [mode, passed, failed])
	await stop_game()
	DirAccess.remove_absolute(GameSettings.path)
	clean_up()
	quit(1 if failed > 0 else 0)


func check(what: String, ok: bool, detail: String = "") -> void:
	super(what, ok, detail)
	if not ok and not evenings.is_empty():
		_faults.append("evening %d (%s), step %s: %s  %s" % [evenings.size() - 1, evenings[-1]["date"], step() if game != null else "", what, detail])


## A slip that explains something holds everything else until it has been read. A player presses the space bar.
func _watch_the_screen() -> void:
	could_not_save = could_not_save or SaveFile.last_error != ""
	if game == null or not is_instance_valid(game):
		return
	var words: Label = game.get("_day_label") as Label
	if words != null and words.is_visible_in_tree() and words.text != _seen_card:
		_seen_card = words.text
		var high: float = words.get_minimum_size().y
		check("the card between two evenings has room on the screen", high <= root.get_visible_rect().size.y, "%d of %d high, %d lines" % [high, root.get_visible_rect().size.y, words.get_line_count()])
	var slip: FirstLook = game.get("_first_look") as FirstLook
	if slip == null or not slip.is_open:
		_slip_since = 0.0
		return
	_slip_since += root.get_process_delta_time()
	if _slip_since > 0.8:
		_slip_since = -1.0
		_slips.append(str(slip.get_meta("which")))
		tap(KEY_SPACE)


# ---------------------------------------------------------------------------
# An evening

func _begin_evening(card: String) -> void:
	evenings.append({"date": str(firm()["date"]["text"]), "card": card, "acts": [], "loaded": false})
	print("\n== evening %d, %s" % [evenings.size() - 1, evenings[-1]["date"]])
	if card != "":
		print("        the card: ", card.replace("\n", " / "))


## Do what the card says until nothing is left to do, then go home. False when it cannot go on.
func _one_evening() -> bool:
	var evening: Dictionary = evenings[-1]
	for i: int in ACTS_AT_MOST:
		await _calm()
		var now: String = step()
		_judge_card(now)
		if now == "stage_end":
			await _the_end()
			return false
		if Guide.is_idle(now) or now == "box_here":
			break
		(evening["acts"] as Array).append(now)
		print("     -- ", now, " | ", card_text().replace("\n", " | "))
		if not SILENT.has(now):
			check("Jocke or the card tells what to do at " + now, card_text() != "" or said() != "")
		var before: String = JSON.stringify(state(), "", true)
		await _act(now)
		await _calm()
		if step() == now and JSON.stringify(state(), "", true) == before:
			check("there is a way on from " + now, false, "[%s] in %s, prompt [%s]" % [card_text(), places().at, prompt()])
			await snap("stuck_at_" + now)
			return false
		if not bool(evening["loaded"]) and QUITS_AFTER.has(now):
			await _quit_and_load()
		if i == ACTS_AT_MOST - 1:
			check("the evening comes to an end", false, str(evening["acts"]))
			return false
	if not bool(evening["loaded"]):
		await _quit_and_load()
	if evenings.size() > 2 and (evening["acts"] as Array).is_empty() and (evenings[-2]["acts"] as Array).is_empty():
		check("something new in one of two evenings", false, "%s and %s" % [evenings[-2]["date"], evening["date"]])
	if not places().is_garage():
		await _go("garage")
		await _calm()
		if not Guide.is_idle(step()):
			return true
	var day: int = int(firm()["day"])
	var card: String = await go_home("Go home", "card_%02d" % evenings.size())
	if int(firm()["day"]) == day:
		check("going home leads on", false, card_text())
		return false
	_begin_evening(card)
	return true


## Until nothing is being changed, and the guide has made up its mind.
func _calm() -> void:
	await wait(0.6)
	await until(func() -> bool: return not bool(game.get("_day_busy")) and not places().is_changing() and not (game.get("_first_look") as FirstLook).is_open, 20.0)
	await wait(0.4)


func card_text() -> String:
	return (game.get("_hud") as Hud).step_text()


## The card in the corner says what the rules say, and "nothing is waiting" only when nothing is.
func _judge_card(now: String) -> void:
	var text: String = card_text()
	var truth: String = Guide.step(state())
	check("the card is about %s" % truth, now == truth, "the game shows " + now)
	if not text.contains("Nothing is waiting"):
		return
	var waits := PackedStringArray()
	if not (clinic()["due"] as Array).is_empty():
		waits.append("an invoice")
	if GuideSites.unread_letter(state()) != "":
		waits.append("a letter")
	if str(clinic()["state"]) == "rang":
		waits.append("the phone")
	if str(office()["page"]) != "":
		waits.append("the month's page")
	for mail: Dictionary in clinic()["mails"]:
		if str(mail["id"]) in ["eva_paid", "eva_ask_again", "birgitta_socket"] and str(mail["reply"]) == "":
			waits.append("the mail " + str(mail["id"]))
	for order: Dictionary in firm()["orders"]:
		if str(order["state"]) == "arrived" and str(order.get("site", "")) == places().at:
			waits.append("a box, " + str(order["item"]))
	check("nothing is waiting when the card says so", waits.is_empty(), ", ".join(waits))


## Esc and "Quit to desktop", or the window's own cross every second time, and the game started again from what is on the disk.
func _quit_and_load() -> void:
	evenings[-1]["loaded"] = true
	await _calm()
	print("     -- quit and load in the %s, at %s" % [places().at, step()])
	var was: Dictionary = JSON.parse_string(JSON.stringify(state(), "", true)) as Dictionary
	var place: String = places().at
	var now: String = step()
	var drawn: int = (game.get("_cables") as Dictionary).size()
	if evenings.size() % 2 == 1:
		await tap(KEY_ESCAPE)
		await wait(0.6)
		var menu: PauseMenu = game.get("_pause") as PauseMenu
		check("Esc opens the menu in the " + place, menu.is_open)
		# What the game does before it ends, without ending the test.
		menu.quit_requested.disconnect(game._quit)
		menu.quit_requested.connect(game._before_quit)
		await press(menu, "Quit to desktop")
		await wait(0.3)
	else:
		print("        this time the window is closed")
		auto_accept_quit = true  # or the walk would end with it
		game.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	await stop_game()
	check("the save is on the disk", FileAccess.file_exists(SAVE))
	await start_game()
	await wait(2.0)
	var then: Dictionary = JSON.parse_string(JSON.stringify(state(), "", true)) as Dictionary
	var differs := PackedStringArray()
	_differences(was, then, "", differs)
	check("the loaded game is the same", differs.is_empty(), "\n          ".join(differs.slice(0, 8)))
	check("in the same place, at the same step", places().at == place and step() == now, "%s, %s" % [places().at, step()])
	check("with the same cables", (game.get("_cables") as Dictionary).size() == drawn, "%d, and %d before" % [(game.get("_cables") as Dictionary).size(), drawn])
	await snap("loaded_in_" + place)


func _differences(a: Variant, b: Variant, path: String, into: PackedStringArray) -> void:
	if a is Dictionary and b is Dictionary:
		for key_name: Variant in (a as Dictionary).keys() + (b as Dictionary).keys().filter(func(one: Variant) -> bool: return not (a as Dictionary).has(one)):
			_differences((a as Dictionary).get(key_name), (b as Dictionary).get(key_name), "%s/%s" % [path, key_name], into)
	elif path.begins_with("/firm/seen/remark_") and a == null:
		pass  # Jocke has begun to talk since it was loaded
	elif JSON.stringify(a, "", true) != JSON.stringify(b, "", true):
		into.append("%s: %s, and now %s" % [path, JSON.stringify(a).left(120), JSON.stringify(b).left(120)])


# ---------------------------------------------------------------------------
# What somebody does who reads the card

func _go(to: String) -> void:
	if places().at == OutWork.CLINIC:
		await drive(to, BY_DOOR)
	elif to == OutWork.CLINIC:
		await drive(to, CLINIC_FROM)
	else:
		await drive_to(to)
	await snap("in_" + to)


func _act(now: String) -> void:
	if now.begins_with("keep_apart"):
		await _keep_apart()
		return
	match now:
		"phone_eva":
			await _phone()
		"go_clinic", "go_clinic_again", "go_clinic_2", "go_clinic_job", "go_clinic_broken", "meter":
			await _go(OutWork.CLINIC)
		"home_clinic":
			await _last_words()
			await _go("garage")
		"home_clinic_2", "home_meter", "home_meter_visit", "home_office", "office_line_out", "office_wire_buy", "wait_boxes":
			await _go("garage")
		"ask_birgitta":
			await meet("birgitta", Vector3(-0.9, 0, 2.55))
			await hear_out()
			await end_talk()
		"look_rec":
			await sit("k_rec")
			await wait(1.5)
			await stand()
		"look_treat_shut":
			await click_on("look", "k_desk", RECEPTION)
			await wait(1.5)
		"look_treat":
			await sit("k_treat")
			await wait(1.5)
			await stand()
		"find_air":
			await click_on("router5", "k_air", RECEPTION)
			await _shut_page()
		"mend":
			await _mend_A()
		"show_mended", "clinic_back":
			await meet("birgitta", Vector3(-0.9, 0, 2.55))
			await say("mended")
			await end_talk()
		"visit_invoice", "visit_invoice_cut", "job_invoice", "job_invoice_cut":
			await use_thing("InvoicePad", BENCH_FROM, "Fill in a blank invoice", "_invoice_sheet")
			await wait(0.5)
			await snap(now)
			await mouse(centre_of(sheet("_invoice_sheet").get("_post") as Button))
			await wait(0.5)
			await esc_closes("_invoice_sheet")
		"offer_ask_first", "ask_again_eva", "answer_birgitta", "answer_gittan":
			await _answer_the_mail()
		"offer":
			await _offer()
		"boxes", "boxes_r5":
			await _warn_her()
			await _open_cupboard()
			for item: String in BRINGS[way]:
				await _unpack(item)
		"show_apart":
			await _zeb_tries("after")
			await meet("birgitta", Vector3(-0.9, 0, 2.55))
			await say("finished")
			await snap("job_shown")
			await end_talk()
		"save_air":
			await _save_air()
		"meter_there":
			await meet("birgitta", Vector3(-0.9, 0, 2.55))
			await hear_out()
			await end_talk()
			await _air_again()
		"address_eva":
			await _walk_answers()
		"read_contract":
			await use_thing("EvaLetter", BENCH_FROM, "Read the letter from Eva", "_paper_sheet")
			await wait(0.6)
			await snap("letter")
			await esc_closes("_paper_sheet")
		"go_office":
			await _walk_rent()
		"office_line":
			await _order_line()
		"office_wire_order":
			await _order_router()
		"go_desk":
			await _walk_desk()
		"back_to_office", "sign", "office_server_try", "see_window", "micke_door":
			if now == "micke_door":
				await _walk_to_micke()
			else:
				await _go(OutWork.OFFICE)
		"office_wire_new":
			await _walk_boxed()
		"office_server":
			await _walk_server()
		"window_there":
			await click_spot("person", "gittan", (place().people["gittan"] as Node3D).global_position + Vector3(-0.8, 0, -1.0), "Talk to Gittan")
			await leave_talk(await talk_through("gittan_and_the_window"))
		"sign_there":
			await _write_the_sign()
		"stage_month", "stage_month_red", "stage_month_rent", "stage_month_soon":
			await use_thing("CashBook", BENCH_FROM, "Open the cash book", "_month_sheet")
			await wait(0.8)
			await snap("month")
			await esc_closes("_month_sheet")
		"tomas_moved":
			await _tomas_moved()
		_:
			check("somebody who reads the card knows what to do at " + now, false, card_text())


## The morning after: he has written.
func _read_micke() -> void:
	await sit("pc1")
	await open_window("mail")
	var unread: Array = (pc().get("_mails") as Array).filter(func(mail: Dictionary) -> bool: return bool(mail["unread"]) and str(mail["id"]).begins_with("micke"))
	check("there is a mail from Micke that is not read", not unread.is_empty())
	if not unread.is_empty():
		await open_mail(str(unread[-1]["id"]))
		await wait(0.5)
		check("the card no longer says that it is not read", not card_text().contains("read the one from Micke"), card_text())
	await stand()


func _phone() -> void:
	var phone: Node3D = game.get_node("Mobile") as Node3D
	check("the phone rings", await until(func() -> bool: return bool(phone.call("is_ringing")), 14.0))
	await click_on("phone", spot_under(phone).target, phone.global_position + Vector3(0, 0, 0.75), "Answer")
	check("Eva talks", await until(func() -> bool: return talk().is_open))
	await wait(0.8)
	await snap("phone_call")
	await say("screen")
	await say("else")
	await say("come")
	await end_talk()


## Zeb and Eva have something to say before the player goes, which is what the next evening is about.
func _last_words() -> void:
	await meet("zeb", Vector3(0.3, 0, 2.2))
	await hear_out()
	if (talk().get("_rows") as Node).get_children().any(func(row: Node) -> bool: return str(row.get_meta("id", "")) == "tell"):
		await say("tell")
	await end_talk()
	var eva: Node3D = play().people["eva"]
	await meet("eva", eva.global_position + Vector3(0.75, 0, 0.75) if eva.global_position.z > 0.0 else eva.global_position + eva.global_basis.z * 0.85)
	await say("son")
	await end_talk()


## The mail that waits for an answer, and the first of the answers there are.
func _answer_the_mail() -> void:
	await sit("pc1")
	var id: String = str({"offer_ask_first": "eva_quiet", "ask_again_eva": "eva_ask_again", "answer_birgitta": "birgitta_socket", "answer_gittan": "gittan_keep"}[step()])
	await open_mail(id)
	await snap(id)
	var answers: Array = (pc().get("_mail_actions") as Array).filter(func(one: Button) -> bool: return one.is_visible_in_tree())
	check("the mail can be answered", not answers.is_empty(), id)
	if not answers.is_empty():
		await screen_click("pc1", centre_of(answers[0] as Control))
		await wait(0.6)
	await stand()


func _offer() -> void:
	var asks: Array = (clinic()["mails"] as Array).filter(func(mail: Dictionary) -> bool: return OutWork.ASKS.has(str(mail["id"])))
	if not asks.is_empty() and not (firm()["seen"] as Dictionary).has("mail_" + str(asks[0]["id"])):
		await sit("pc1")
		await open_mail(str(asks[0]["id"]))
		await snap("eva_asks")
		await stand()
	await use_thing("Offer", BENCH_FROM, "Write the offer to Eva", "_offer_sheet")
	await wait(0.6)
	var paper: Sheet = sheet("_offer_sheet")
	await mouse(centre_of((paper.get("_pays") as Dictionary)["month"] as Control))
	await wait(0.2)
	var brings: Dictionary = paper.get("_things")
	var wanted: String = {"P": "nothing", "Q": "r5", "R": "r8", "S": "r8_s24v"}[way]
	check("the offer has " + wanted, brings.has(wanted), str(brings.keys()))
	if brings.has(wanted):
		await mouse(centre_of(brings[wanted] as Control))
	await wait(0.2)
	await snap("offer")
	await mouse(centre_of(paper.get("_send") as Button))
	await wait(0.5)
	check("Eva has it", str(clinic()["contract"]) == "month", str(clinic()["contract"]))
	await esc_closes("_offer_sheet")


func _warn_her() -> void:
	if bool(clinic()["pause"]):
		return
	await meet("birgitta", Vector3(-0.9, 0, 2.55))
	await hear_out()
	await say("pause")
	await end_talk()


## Its door is shut again when the game has been loaded.
func _open_cupboard() -> void:
	await look(PASSAGE, spot_of("door", "cupboard").global_position)
	await wait(0.2)
	if prompt().begins_with("Open"):
		await click_world()
		await wait(1.6)
	await snap("cupboard")


func _keep_apart() -> void:
	await _warn_her()
	await _open_cupboard()
	await _zeb_tries("before")
	await call("_apart_" + way)
	await wait(1.0)
	await snap("apart_" + way)


func _air_again() -> void:
	if way == "P":
		await _internet_fixed("k_air", "203.0.113.71", "203.0.113.1")
	else:
		await _internet_auto("k_air")
	await _box_hands_out("k_air", "192.168.0.")


func _order_line() -> void:
	await use_thing("Leaflet", BENCH_FROM, "Read the leaflet from Gästrike Stadsnät", "_isp_sheet")
	await wait(0.5)
	var leaflet: Sheet = sheet("_isp_sheet")
	await mouse(centre_of(button_with(leaflet, "", "site", "office")))
	await wait(0.4)
	await mouse(centre_of(button_starting(leaflet, "Företag")))
	await wait(0.3)
	await snap("leaflet")
	await mouse(centre_of(leaflet.get("_post") as Button))
	await wait(0.5)
	await esc_closes("_isp_sheet")


func _order_router() -> void:
	await use_thing("PriceList", BENCH_FROM, "Read Datorhallen's price list", "_shop_sheet")
	await wait(0.5)
	var shop: Sheet = sheet("_shop_sheet")
	await mouse(centre_of(button_with(shop, "", "site", OutWork.OFFICE)))
	await wait(0.5)
	await mouse(centre_of(button_with(shop, "", "item", "r5")))
	await wait(0.5)
	await snap("price_list")
	await esc_closes("_shop_sheet")


func _write_the_sign() -> void:
	await click_spot("thing", "sign", Vector3(0.75, 0, 2.1), "Write the line for the window")
	var paper: SignSheet = place().get("_sign_sheet") as SignSheet
	await type("Computers and coffee")
	await wait(0.3)
	await snap("sign")
	await mouse(centre_of(paper.get("_give") as Control))
	await wait(0.5)
	check("she has the line", str(office()["sign"]) == "Computers and coffee", str(office()["sign"]))
	await tap(KEY_ESCAPE)
	await wait(0.5)


## As _walk_micke, up to where he sits and the stage is over.
func _walk_to_micke() -> void:
	await drive_to("office")
	await expect_step("micke_here", "That's Micke")
	await click_spot("person", "micke", (place().people["micke"] as Node3D).global_position + Vector3(0.7, 0, 1.1), "Talk to Micke")
	var sheet_up: TalkSheet = await talk_through("micke_asks")
	await leave_talk(sheet_up)
	check("he sits down and goes on", await until(func() -> bool: return sheet_up.is_open and not bool(game.get("_day_busy")), 8.0))
	await talk_through("micke_under_the_hood")
	await leave_talk(sheet_up)


func _the_end() -> void:
	_over = true
	(evenings[-1]["acts"] as Array).append("stage_end")
	if not bool(evenings[-1]["loaded"]):
		await _quit_and_load()
	await look_from(Vector3(-0.6, 0, -0.2), Vector3(1.66, 0.8, -0.74), "stage_end")
	check("he is still there after loading", place() != null and place().people.has("micke"))


func _tomas_moved() -> void:
	await sit("pc1")
	await open_mail("tomas_moved")
	await snap("tomas_moved")
	await stand()
	await use_router5()
	await open_tab(2)
	var page: Sheet = sheet("_router5_sheet")
	for rule: Dictionary in device("router5")["rules"]:
		if int(rule["port"]) == 22 and str(rule["from"]) != str(customer("tomas")["only_from"]):
			await mouse(centre_of(page.call("row_button", int(rule["id"]), "Edit") as Control))
			await wait(0.3)
			await fill(edit_of(page.get("_rule"), "from"), str(customer("tomas")["only_from"]))
			await mouse(centre_of(page.get("_rule_go") as Control))
			await wait(0.5)
			break
	await esc_closes("_router5_sheet")
	await sit("pc1")
	await open_mail("tomas_moved")
	await screen_press("pc1", ask_text("tomas"))
	await wait(0.8)
	await stand()
