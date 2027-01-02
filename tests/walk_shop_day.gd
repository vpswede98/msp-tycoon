extends "res://tests/walk_auction.gd"
## The Wednesday at Barometerboden with mouse and keyboard, in the real room.
##
##   godot --path . --script res://tests/walk_shop_day.gd -- <folder for pictures> 1920x1080 <part>
##
## there    the morning at ours: the mail, his page and the telephone. Then the map, the yard, the door, and everything in the room that can be looked at
## copy     the page on his computer, the parcel first, the copy to the disk while the clocks go, the order that comes out of the printer, and a talk with him
## move     the shop is shut, the last piece, the cable of the printer, the button, the tower out in the yard, and the tall clock on the clean square
## end      everything works: goodbye at five, the clocks strike, home, and the pad
## alone    nobody employed: Sixten Lagerlund at the other end of the telephone
## left     the day ends with a good deal left

const DAYS_OF := "res://tests/test_shop_day.gd"
const YARD := Vector3(0.62, 0, 4.0)
const DOOR := Vector3(0.62, 0, 3.4)


func _run() -> void:
	if DisplayServer.get_name() == "headless":
		Engine.time_scale = 2.0
	await wait(0.3)
	await stop_game()
	SpringJob.forced = 1
	_case = (load(DAYS_OF) as GDScript).new()
	await call("_part_" + mode)
	for line: String in _case.get("problems") if "problems" in _case else []:
		print("        the start: ", line)
	print("WALK_SHOP_DAY %s, passed=%d failed=%d" % [mode, passed, failed])
	if game != null:
		await stop_game()
	DirAccess.remove_absolute(GameSettings.path)
	clean_up()
	quit(1 if failed > 0 else 0)


# ---------------------------------------------------------------------------
# Helpers

func day() -> Dictionary:
	return firm()["spring"]["shop_day"]


func baro() -> BaroPlay:
	return play() as BaroPlay


func shop() -> ShopPhone:
	return places().shop


func clock() -> String:
	return GameDate.time_text(int(firm()["clock"]))


func does(h: GameHost, command: NetCommand) -> void:
	var reply: Dictionary = h.submit(command)
	if not bool(reply["ok"]):
		check("%s before the start" % command.type_name(), false, str(reply.get("text", "")))


func works(h: GameHost, what: String, by: String = "you", how: String = "") -> void:
	does(h, ShopWorkCommand.new(what, how, by))


## Everything that is said about the last piece of work, until the clocks stand still and nobody has more to say.
func _heard_all(picture: String = "") -> void:
	var lines: PackedStringArray = []
	var hud: Hud = game.get("_hud") as Hud
	for i: int in 900:
		for now: String in [_spoken(), (hud.get("_line_label") as Label).text if (hud.get("_line") as Control).visible else ""]:
			if now != "" and not lines.has(now):
				lines.append(now)
				_words_are_fit(now, "what is said")
				if picture != "" and lines.size() == 1:
					await snap(picture)
		if i > 12 and shop().is_quiet() and (baro() == null or not baro().is_clock_going()):
			break
		await wait(0.1)
	for line: String in lines:
		print("        | ", line)
	await wait(0.3)


func _on_page(tab: String, picture: String = "") -> void:
	if tab != "":
		await mouse(centre_of(shop().page.tab_button(tab)))
		await wait(0.4)
	await _on_paper(shop().page, "the page, " + tab)
	if picture != "":
		await snap(picture)


## A piece of work on the page of the shop, by the button for it.
func _press(what: String, how: String = "", picture: String = "") -> void:
	if not shop().page.is_open:
		await use_spot("pc", ShopDay.PC)
		check("the page is there", await until(func() -> bool: return shop().page.is_open))
		await wait(0.5)
	var button: Button = shop().page.button_for(what, how)
	if button == null or not button.is_visible_in_tree():
		await mouse(centre_of(shop().page.tab_button("shop" if baro() != null else "ours")))
		await wait(0.4)
		button = shop().page.button_for(what, how)
	check("%s can be pressed" % what, button != null and button.is_visible_in_tree() and not button.disabled, str(button.text) if button != null else "no button")
	if button == null:
		return
	if picture != "":
		await snap(picture)
	await mouse(centre_of(button))
	await wait(0.4)


func _ids() -> Array:
	return (talk().get("_rows") as Node).get_children().filter(func(row: Node) -> bool: return not row.is_queued_for_deletion()).map(func(row: Node) -> String: return str(row.get_meta("id")))


func _ask(id: String) -> void:
	await wait(0.8)
	await hear_out()
	check("%s can be said" % id, _ids().has(id), str(_ids()))
	if _ids().has(id):
		await say(id)
		await wait(0.4)


func _hang_up() -> void:
	await hear_out()
	if talk().is_open or places().spring.list.is_open:
		await tap(KEY_ESCAPE)
	await wait(0.8)
	check("nothing is open any more", not talk().is_open and not places().spring.list.is_open)


## The telephone in the garage. With more than one to call the name is found in its display first.
func _call_up(who: String, picture: String) -> void:
	await use_spot("phone", "")
	await wait(0.8)
	var list: PhoneListSheet = places().spring.list
	if list.is_open:
		await snap(picture + "_list")
		var row: Button = list.row_of(who)
		check("%s is in the display" % who, row != null)
		if row != null:
			await mouse(centre_of(row))
	check("somebody answers", await until(func() -> bool: return talk().is_open, 3.0))
	await wait(1.0)
	await hear_out()
	await snap(picture)
	print("        ", _ids())


func _to_the_table() -> void:
	await drive("barometerboden", Vector3(0.0, 0, 2.2))


func _open_door() -> void:
	await _use_kind("door", "yard", DOOR, "Open the door")
	await wait(1.2)


# ---------------------------------------------------------------------------

func _part_there() -> void:
	await _begin(_case.call("shop", "malin") as GameHost)
	print("        ", step(), " | ", _card())
	await snap("morning")
	check("Jocke is at work, and not in his chair", SiteTalk.where_is_jocke(state()) == SiteTalk.AT_WORK)
	await _call_up(ShopPhone.WITH, "telephone")
	check("Malin can be asked to go", _ids().has("go//ours"), str(_ids()))
	await _hang_up()
	await _to_the_table()
	await snap("yard")
	print("        ", step(), " | ", _card(), " | ", clock())
	await _open_door()
	await look(Vector3(0.62, 0, 1.9), Vector3(-0.8, 1.2, -1.2))
	await snap("just_inside")
	await _heard_all("good_morning")
	for view: Array in [["room", Vector3(0.9, 0, 1.2), Vector3(-1.0, 1.2, -1.0)], ["back", Vector3(-1.2, 0, -1.2), Vector3(0.6, 1.2, 2.2)]]:
		await look(view[1] as Vector3, view[2] as Vector3)
		await wait(1.6)
		await snap(view[0])
	check("the door has shut behind us", not baro().baro().is_door_open())
	for id: String in ["b_calendar", "b_shelf_list", "b_parcels", "b_packing", "b_barograph", "b_hygrometer", "b_barometer", "b_tall", "b_under_table", "b_printer_bell"]:
		var spot: Interactable = spot_of("look", id)
		if spot == null or not spot.enabled or not spot.is_visible_in_tree():
			check("%s is there" % id, false)
			continue
		if await use_spot("look", id):
			await _heard_all("look_" + id)
	await tap(KEY_TAB)
	await wait(1.2)
	await snap("pad")
	await click_world()
	await wait(0.8)
	await snap("pad_left")
	await tap(KEY_TAB)
	await wait(0.6)
	check("the pad is away", not baro().pad.is_read())


func _part_copy() -> void:
	var h: GameHost = _case.call("shop", "malin") as GameHost
	does(h, ShopDriveCommand.new("table"))
	await _begin(h)
	check("we are in the yard", places().at == "barometerboden", places().at)
	await _open_door()
	await _heard_all()
	await use_spot("pc", ShopDay.PC, "screen")
	await wait(0.6)
	for tab: String in ["shop", "names", "orders", "ours"]:
		if shop().page.tab_button(tab) != null:
			await _on_page(tab, "page_" + tab)
	await _press("out", "", "")
	await wait(0.8)
	await snap("clocks_go")
	await _heard_all("copied")
	check("the disk lies on the table", (baro().room.get_node("Places/PutDrive") as Node3D) != null and str(day()["on_disk"]["at"]) == "table", str(day()["on_disk"]))
	await look(Vector3(-0.2, 0, -0.1), (baro().room.get_node("Places/PutDrive") as Node3D).global_position)
	await wait(0.4)
	await snap("disk")
	await use_spot("person", "sixten")
	await wait(1.2)
	await snap("talk")
	print("        ", _ids())
	await _ask("wait/hour/you") if _ids().has("wait/hour/you") else await _ask("wait/quarter/you")
	await wait(0.6)
	await _heard_all("after_waiting")
	print("        ", clock(), " ", (day()["orders"] as Array).map(func(one: Dictionary) -> String: return str(one["id"])))
	await wait(4.0)
	var sheet: Interactable = spot_of("look", "b_sheet")
	check("an order has come out of the printer", sheet != null and sheet.is_visible_in_tree())
	if sheet != null and sheet.is_visible_in_tree():
		await use_spot("look", "b_sheet", "sheet")
		await _heard_all("order")
	# It is a quarter to twelve, and his clocks strike. The telephone waits for them.
	check("the clocks fall silent", await until(func() -> bool: return not prompt().contains("Wait until") and not bool(baro().room.call("is_striking")), 40.0))
	await use_spot("call", "shop", "phone_there")
	await wait(1.0)
	await hear_out()
	await snap("malin")
	print("        ", _ids())
	await _ask("machines/server/ours")
	await _hang_up()
	await _heard_all()
	check("she has begun", not (day()["own"] as Dictionary).is_empty(), str(day()["own"]))


## Everything is copied, at a quarter to one.
func _copied() -> GameHost:
	var h: GameHost = _case.call("shop", "malin") as GameHost
	_case.call("copied", h)
	return h


func _part_move() -> void:
	await _begin(_copied())
	await _open_door()
	await use_spot("pc", ShopDay.PC)
	await wait(0.6)
	await _on_page("", "page_copied")
	await _press("shut")
	await _heard_all("shut")
	await _press("last")
	await _heard_all("full_stop")
	check("the old one has nothing of its own any more", int(day()["copy"]) > 0)
	await use_spot("look", "b_under_table")
	await _heard_all("under")
	await _press("empty")
	await _heard_all()
	await use_spot("look", "b_pc_button", "button")
	await _heard_all("dark")
	check("it is off", not bool(day()["old"]["on"]))
	await _cable()
	await use_spot("look", "b_under_table", "lift")
	check("it is in the arms", baro().is_holding(), prompt())
	await wait(0.8)
	await look(Vector3(0.3, 0, 0.9), Vector3(0.62, 1.2, 2.4))
	await wait(0.5)
	await snap("carried")
	if not baro().baro().is_door_open():
		await _use_kind("door", "yard", Vector3(0.62, 0, 1.3), "Open the door")
		await wait(1.2)
	await look(Vector3(0.62, 0, 3.4), BaroPlay.PUT_DOWN.origin + Vector3(0, 0.2, 0))
	await wait(0.6)
	await snap("to_the_yard")
	await _use_kind("put_down", "tower", Vector3(0.62, 0, 3.7), "Put it down")
	await _heard_all()
	check("it is out of the house", not bool(day()["old"]["here"]))
	await snap("put_down")
	await look(Vector3(0.5, 0, 0.6), Vector3(-0.6, 0.4, -1.0))
	await wait(1.4)
	await snap("clean_square")
	await use_spot("look", "b_clean_square")
	await _heard_all("square")
	await use_spot("look", "b_tall", "tall_before")
	check("the tall clock stands there", await until(func() -> bool: return bool(day()["tall"]), 12.0))
	await wait(1.6)
	await snap("tall_clock")
	await _heard_all()
	await use_spot("laptop", ShopDay.LAPTOP, "laptop")
	await wait(0.5)
	check("his own computer has the page", shop().page.is_open)
	await _on_page("names", "names_there")
	await tap(KEY_ESCAPE)


## The printer into the small router, with the ordinary cable from the pocket.
func _cable() -> void:
	var from: Interactable = spot_of("port", ShopDay.PRINTER + "/eth0")
	check("the printer has a socket", from != null)
	if from == null:
		return
	if await reach(from):
		await wait(0.3)
		await snap("printer_socket")
		await click_world()
		await wait(0.5)
	var free: String = ""
	for id: String in ["b_router", "bb_router", "bb_box"]:
		if not (state()["devices"] as Dictionary).has(id):
			continue
		for port: String in state()["devices"][id]["ports"]:
			if port.begins_with("lan") or port.begins_with("LAN"):
				if str(state()["devices"][id]["ports"][port].get("peer", "")) == "" and free == "":
					free = id + "/" + port
	print("        a free socket: ", free)
	var to: Interactable = spot_of("port", free)
	check("the router has a free socket", to != null, free)
	if to != null and await reach(to):
		await click_world()
		await wait(1.0)
		await snap("printer_cable")
	check("the printer is on the network", str(day()["printer"]) != "" and not (day()["faults"] as Array).any(func(one: Dictionary) -> bool: return str(one["id"]) == "printer"), str(day()["printer"]))


## Nearly everything is done, and it is the afternoon.
func _done() -> GameHost:
	var h: GameHost = _copied()
	_case.call("keeps", h, 5)
	works(h, "shut")
	works(h, "last")
	works(h, "open", "ours")
	_case.call("name_all", h)
	works(h, "printer")
	works(h, "test", "you", "shop_clocks")
	works(h, "empty")
	works(h, "off")
	works(h, "carry")
	works(h, "tall")
	return h


func _part_end() -> void:
	await _begin(_done())
	print("        ", clock(), " ", (day()["faults"] as Array))
	print("        ", step(), " | ", _card())
	await _open_door()
	await look(Vector3(0.2, 0, 0.9), Vector3(-0.8, 1.0, -0.9))
	await wait(1.0)
	await snap("done")
	await use_spot("person", "sixten")
	await _ask("five//you")
	await wait(2.0)
	await snap("time_goes")
	await _until_home("strikes")
	check("home in the garage", places().is_garage(), places().at)
	check("the day is over", str(day()["stage"]) == "over", str(day()["stage"]))
	check("the pad comes up", await until(func() -> bool: return places().shop_evening.is_held(), 15.0))
	await wait(1.5)
	await snap("evening_pad")
	for i: int in 4:
		if not places().shop_evening.is_held():
			break
		await click_world()
		await wait(0.9)
		if places().shop_evening.is_held():
			await snap("evening_pad_next")
	check("the pad is put away", await until(func() -> bool: return not places().shop_evening.is_held(), 5.0))
	print("        ", step(), " | ", _card())
	await snap("evening")


## The clocks go to five and strike, he says goodbye, and the car goes home.
func _until_home(picture: String) -> void:
	var shots: int = 0
	var lines: PackedStringArray = []
	for i: int in 700:
		var hud: Hud = game.get("_hud") as Hud
		for now: String in [_spoken(), (hud.get("_line_label") as Label).text if (hud.get("_line") as Control).visible else ""]:
			if now != "" and not lines.has(now):
				lines.append(now)
		if baro() != null and baro().baro().is_striking() and shots == 0:
			shots = 1
			await snap(picture)
		if baro() != null and str(baro().get("_ends")) == "goodbye" and shots < 2 and _spoken() != "":
			shots = 2
			await snap("goodbye")
		if places().is_garage() and not bool(game.get("_day_busy")):
			break
		await wait(0.1)
	for line: String in lines:
		print("        | ", line)


func _part_alone() -> void:
	var h: GameHost = _case.call("shop", "nobody") as GameHost
	does(h, ShopDriveCommand.new("table"))
	works(h, "out")
	does(h, ShopDriveCommand.new("ours"))
	_case.call("built", h)
	works(h, "in")
	await _begin(h)
	print("        ", clock(), " ", step(), " | ", _card())
	await _call_up(ShopPhone.HIM, "him")
	await _ask("shut//sixten")
	await _ask("last//sixten")
	await snap("him_done")
	await _hang_up()
	await _heard_all()
	print("        ", clock(), " ", step(), " | ", _card())
	shop().open_page()
	await wait(0.6)
	await _on_page("ours", "page_at_ours")
	await _press("open")
	await wait(0.6)
	await snap("opened")
	check("the shops are open", bool(day()["open"]))
	await _on_page("names", "names_at_ours")
	for owner_id: String in ShopDay.SHOPS:
		var field: LineEdit = shop().page.field_of(owner_id)
		await mouse(centre_of(field))
		field.text = str((day()["ours"] as Array)[ShopDay.SHOPS.find(owner_id) % (day()["ours"] as Array).size()])
		await mouse(centre_of(shop().page.save_button(owner_id)))
		await wait(0.4)
	await snap("names_saved")
	print("        ", (day()["names"] as Array))
	await tap(KEY_ESCAPE)
	await wait(0.6)
	print("        ", step(), " | ", _card())


func _part_left() -> void:
	var h: GameHost = _case.call("shop", "malin") as GameHost
	does(h, ShopDriveCommand.new("table"))
	works(h, "out")
	await _begin(h)
	await _open_door()
	await use_spot("person", "sixten")
	await _ask("five//you")
	await _until_home("strikes")
	check("home in the garage", places().is_garage(), places().at)
	check("and it goes on another day", str(day()["stage"]) == "waiting", str(day()["stage"]))
	await wait(3.0)
	print("        ", step(), " | ", _card())
	await snap("evening")
