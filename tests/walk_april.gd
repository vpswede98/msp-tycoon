extends "res://tests/walk_spring.gd"
## The own pay, 1 April and the last 25th with mouse and keyboard, in the real rooms.
##
##   godot --path . --script res://tests/walk_april.gd -- <folder for pictures> 1920x1080 <part>
##
## pay      the line in the cash book, put to yes, to not yet and back, and the page of the first month
## letter   the letter on the desk, the pad, too dear, a yes, and Micke about the race
## homes    the same evening when it is the homes that write, and only the first one is taken
## end      the last 25th: the page, the drive, Barbro and her cable
## call     a 25th that was not the last: somebody calls about a few hours of work, and the page says why

const APRIL := "res://tests/case_april.gd"
const HER_PC := "b_pc"


func _run() -> void:
	if DisplayServer.get_name() == "headless":
		Engine.time_scale = 2.0
	await wait(0.3)
	await stop_game()
	SpringJob.forced = 1
	RaceDay.forced = 1 if mode == "letter" else 0
	Rings.forced = RaceDay.forced
	_case = (load(APRIL) as GDScript).new()
	await call("_part_" + mode)
	for line: String in _case.get("failures") as PackedStringArray:
		check("the way there: " + line, false)
	print("WALK_APRIL %s, passed=%d failed=%d" % [mode, passed, failed])
	if game != null:
		await stop_game()
	DirAccess.remove_absolute(GameSettings.path)
	clean_up()
	quit(1 if failed > 0 else 0)


## A telephone that rings is answered, and then there is nobody to choose.
func _call_up(who: String, from: Vector3, picture: String = "") -> void:
	await super("" if (game.get("_places") as Places).spring.rings() else who, from, picture)


func _other() -> Dictionary:
	return spring()["other"]


## What Jocke says now, to its end, on a picture.
func _jocke(name: String) -> void:
	await until(func() -> bool: return said() != "" and not (game.get("_hud") as Hud).is_writing(), 20.0)
	await snap("card_" + name)
	print("        JOCKE [%s]: %s" % [step(), _card()])


func _open_book(sheet: String) -> void:
	await use_thing("CashBook", BENCH_FROM, "Open the cash book", sheet)
	await wait(0.5)


func _pay_line() -> OwnPayLine:
	return (game.get("_cashbook_sheet") as Node).get("own_pay") as OwnPayLine


func _part_pay() -> void:
	var h: GameHost = _case.call("came")
	await _begin(h)
	_where_we_are("the days after")
	await _jocke("own_pay")
	await _open_book("_cashbook_sheet")
	await snap("cashbook_new")
	for wants: String in ["yes", "no", "yes", "yes"]:
		await mouse(centre_of(_pay_line().box(wants)))
		await wait(0.4)
		check("the line says %s" % wants, str(spring()["pay"]["answer"]) == wants and _pay_line().get("_answer") == wants)
	await snap("cashbook_yes")
	await esc_closes("_cashbook_sheet")
	check("Jocke has nothing more about it", step() != "own_pay", step())
	await stop_game()
	_case.call("pays", h)
	_case.call("to_day", h, 2009, 2, 25)
	await _begin(h)
	await _jocke("own_month")
	await _open_book("_month_sheet")
	await snap("month_first")
	check("the page has been read", not OwnPay.is_page_new(state()))
	await esc_closes("_month_sheet")
	await _open_book("_cashbook_sheet")
	await snap("cashbook_paid")
	await esc_closes("_cashbook_sheet")
	_where_we_are("the page is read")


func _april(first: String) -> GameHost:
	var h: GameHost = _case.call("came", first)
	_case.call("pays", h)
	_case.call("letter", h)
	h.submit(NoteSeenCommand.new(OwnPay.page_key(int((h.get_state()["firm"]["months"] as Array)[-1]["day"]))))
	return h


## As _read(), for the one that has come now.
func _read_now(which: String, from: Vector3) -> void:
	await _click_thing("thing", "spring_letter_" + which, from, "Pick up")
	await _in_the_hand("the envelope")
	await snap("envelope")
	await click_world()
	check("it is read", await until(func() -> bool: return bool(_other()["read"]) and desk().hand.is_up() and str(desk().get("_doing")) == "reading", 5.0))
	await wait(0.6)
	await snap("letter")
	await click_world()
	await _is_down()


func pad_sheet() -> PriceSheet:
	return (game.get("_places") as Places).price.sheet


## Leafs through the pad and writes on each page. `texts` are the numbers by field.
func _on_the_pad(numbers: Dictionary, picture: String) -> void:
	await _click_thing("thing", "spring_pad", at_desk(-0.45, 0, 0.80), "Work out the price")
	check("the pad lies there", await until(func() -> bool: return pad_sheet().is_open, 3.0))
	await wait(0.4)
	pad_sheet().at_page = 0
	pad_sheet().call("_lay_out")
	var pages: int = (pad_sheet().get("_pages") as Array).size()
	for at: int in pages:
		for line: String in numbers:
			var field: LineEdit = (pad_sheet().get("_fields") as Dictionary)[line]
			if field.is_visible_in_tree():
				await fill(field, str(numbers[line]))
		await wait(0.3)
		if picture != "":
			await snap("%s_%d" % [picture, at])
		if at < pages - 1:
			await mouse(centre_of(pad_sheet().get("_next") as Control))
			await wait(0.35)
	await mouse(centre_of(pad_sheet().get("_put_in") as Control))
	await wait(0.6)
	check("the pad is put down", not pad_sheet().is_open)


func _part_letter() -> void:
	await _begin(_april("homes"))
	_where_we_are("1 April, in the garage")
	await _jocke("other_read")
	await home_to("office")
	await wait(1.0)
	await look(at_desk(0.1, 0, 0.95), at_desk(0.1, 0.74, 0.05))
	await wait(0.4)
	await snap("desk")
	await _read_now("shop", at_desk(0.55, 0, 0.72))
	await _jocke("other_price")
	await _on_the_pad({"hours": 16, "boxes": 1190, "month": 5000, "once": 60000, "monthly": 9000}, "pad")
	await look(at_desk(-0.1, 0, 0.95), at_desk(-0.2, 0.74, 0.05))
	await wait(0.4)
	await snap("pad_lies")
	await _jocke("other_call")
	await _call_up("shop", at_desk(0.3, 0, 0.80))
	await wait(0.6)
	await snap("on_the_phone")
	await _ask_all(["price", "first", "no"], "price")
	check("that was too dear, and he waits for another", str(_other()["answer"]) == "")
	await _saved_here()
	await _on_the_pad({"once": 9500, "monthly": 6200}, "")
	await _call_up("shop", at_desk(0.3, 0, 0.80))
	await _ask_all(["price", "first", "no"], "price")
	check("he said yes", str(_other()["answer"]) == "yes", str(_other()["answer"]))
	await wait(1.0)
	check("the letter is gone from the desk", spot_of("thing", "spring_letter_shop") == null and spot_of("thing", "spring_pad") == null)
	await _jocke("race_call")
	check("the telephone rings", (game.get("_places") as Places).spring.rings())
	await _call_up("micke", at_desk(0.3, 0, 0.80))
	await wait(0.8)
	await snap("micke")
	await _ask_all(["race_yes", "race_no"], "race_yes")
	check("he has had his answer", str(_other()["race"]) == "yes")
	await wait(1.0)
	_where_we_are("all is said")
	await snap("all_is_said")


func _part_homes() -> void:
	await _begin(_in_office(_april("shop")))
	await wait(0.6)
	await _read_now("homes", at_desk(0.72, 0, 0.72))
	await _on_the_pad({"hours": 33, "boxes": 8370, "driving": 2000, "month": 4000, "once": 24000, "monthly": 8700}, "pad")
	await _call_up("homes", at_desk(0.3, 0, 0.80))
	await _ask_all(["price", "first", "no"], "first")
	check("only Sippbacken", str(_other()["answer"]) == "first", str(_other()["answer"]))
	await wait(0.8)
	_where_we_are("only the first one")
	await snap("only_the_first")


func _part_end() -> void:
	var h: GameHost = _april("homes")
	_case.call("answers", h, "no")
	_case.call("goes_on", h, func() -> bool: return ThirdMonth.is_today(h._sim.firm))
	h.submit(GoCommand.new("garage"))
	await _begin(h)
	_where_we_are("the last 25th")
	check("the page first", step() == "last_page", step())
	await _jocke("last_page")
	await _open_book("_month_sheet")
	await snap("month_third")
	await esc_closes("_month_sheet")
	await wait(1.0)
	check("then to her", step() == "last_door", step())
	await _jocke("last_door")
	check("he keeps his word", said().contains("I need another word"), said())
	await home_to("office")
	await wait(1.2)
	await _jocke("last_here")
	await _look_at_her()
	await _to_her()
	await click_world()
	await _hears("she_says")
	await _says("last_yes")
	await wait(0.6)
	check("it stands on the counter", bool(device(HER_PC)["present"]))
	await _jocke("last_cable")
	await look_from(Vector3(0.75, 0, 0.95), Vector3(1.85, 0.98, 1.15), "on_the_counter")
	var free: Array = Guide.free_ports(state(), OutWork.OFFICE_ROUTER, NetworkSim.WAN)
	if await use_spot("port", HER_PC + "/eth0"):
		await use_spot("port", str(free[-1]))
	check("the cable is in", await until(func() -> bool: return bool(port(HER_PC, "eth0")["link"]), 4.0), prompt())
	await wait(0.8)
	check("and it works", bool(spring()["third"]["worked"]))
	await look_from(Vector3(0.95, 0, 0.85), Vector3(1.87, 0.96, 1.05), "wired")
	await _jocke("last_pull")
	await use_spot("port", HER_PC + "/eth0")
	await wait(1.2)
	check("it is out again", str(port(HER_PC, "eth0")["peer"]) == "", prompt())
	await _jocke("last_give")
	await _to_her()
	await click_world()
	await _hears("can_i_buy_one")
	await _says("last_nothing")
	check("she goes", await until(func() -> bool: return place().people.get(WalkIn.WHO) == null and not bool(game.get("_day_busy")), 15.0))
	await wait(1.0)
	await _jocke("after")
	_where_we_are("after her")
	check("the story is told to its end", (game.get("_host") as GameHost)._sim.firm.is_story_over())


func _her() -> Node3D:
	return place().people.get(WalkIn.WHO) as Node3D if place() != null else null


func _look_at_her() -> void:
	var her: Node3D = _her()
	check("she is there", her != null)
	if her != null:
		await look_from(her.global_transform * Vector3(0.05, 0, 1.75), her.global_position + Vector3(0, 0.80, 0), "barbro")


func _to_her() -> void:
	var her: Node3D = _her()
	await look(her.global_transform * Vector3(0, 0, 1.2), her.global_position + Vector3(0, 1.05, 0))
	await wait(0.3)
	var seen: Interactable = game.call("_look_target") as Interactable
	check("she can be spoken to", seen != null and seen.kind == "person" and seen.target == WalkIn.WHO, "[%s]" % prompt())


func _hears(picture: String) -> void:
	check("the conversation is up", await until(func() -> bool: return talk().is_open, 4.0), prompt())
	await wait(0.6)
	print("        SHE SAYS ", await hear_out())
	await wait(0.4)
	await snap(picture)


func _says(line: String) -> void:
	print("        AND TO THAT ", await say(line))
	await hear_out()
	if talk().is_open:
		await end_talk()


func _part_call() -> void:
	var h: GameHost = _case.call("came", "homes", "malin", 1500)
	_case.call("letter", h)
	_case.call("answers", h, "no")
	_case.call("goes_on", h, func() -> bool: return not ThirdMonth.open_call(h._sim.firm).is_empty())
	await _begin(_in_office(h))
	await _jocke("work_call")
	check("the telephone rings", (game.get("_places") as Places).spring.rings())
	await _call_up("gittan", at_desk(0.3, 0, 0.80))
	await wait(0.6)
	await _ask_all(["work_yes", "work_no"], "work_yes")
	check("a morning's work", str((spring()["third"]["calls"] as Array)[-1]["answer"]) == "yes")
	await wait(0.8)
	_where_we_are("said")
	await snap("said")
