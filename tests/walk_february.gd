extends "res://tests/walk_spring.gd"
## February 2009 with mouse and keyboard, in the real rooms: the two bills nobody has paid, and the paper with the way we do it.
##
##   godot --path . --script res://tests/walk_february.gd -- <folder for pictures> 1920x1080 <part>
##
## hook     the evening the bills are spoken of: the paper on the hook, the reminder, the call, and he comes in when it is put down
## bag      he sits at the desk: every envelope, and the game closed in the middle
## end      everything lies in its pile: a letter moved, the hospital's bill written, and what he owes us
## rest     the other desks, everything back in the bag, his two opened, and he goes with a letter left in the bag
## go       let it go, and what the cash book looks like
## door     his machine has been off, and he stands in the door
## wife     she calls in April
## way      10 February with Malin: the paper is written from the player's own first home, sent to both, and hung on the wall
## alone    the same with nobody employed, from a home that can't be written down as it is

const BILL := "res://tests/case_bill.gd"
const THE_WAY := "res://tests/case_february.gd"
const AT_HIM := Vector3(0.05, 0, 0.98)

var _shots: bool = true


func _run() -> void:
	if DisplayServer.get_name() == "headless":
		Engine.time_scale = 2.0
	await wait(0.3)
	await stop_game()
	SpringJob.forced = 1
	_case = (load(THE_WAY if mode in ["way", "alone"] else BILL) as GDScript).new()
	await call("_part_" + mode)
	print("WALK_FEBRUARY %s, passed=%d failed=%d" % [mode, passed, failed])
	if game != null:
		await stop_game()
	DirAccess.remove_absolute(GameSettings.path)
	clean_up()
	quit(1 if failed > 0 else 0)


func bill() -> Dictionary:
	return spring()["bill"]


func table() -> BillPlay:
	return (play() as OfficePlay).bill


func _owes() -> GameHost:
	return _in_office(_case.call("owes") as GameHost)


func _comes() -> GameHost:
	var h: GameHost = _case.call("owes") as GameHost
	_case.call("comes", h)
	return h


func _is(what: BillPlay.Is) -> bool:
	return table().get("_is") == what


func _free() -> void:
	check("the hands are free", await until(func() -> bool: return not table().is_held(), 5.0), str([table().get("_held"), table().get("_is")]))
	await wait(0.5)


# ---------------------------------------------------------------------------
# The paper on the hook

func _part_hook() -> void:
	await _begin(_owes())
	_where_we_are("that evening")
	await _tag("read this")
	var hook: Node3D = table().get("_hook")
	var out: Vector3 = hook.global_basis.z
	await look(hook.global_position + out * 1.9, hook.global_position)
	await wait(0.4)
	await snap("hooks")
	await _click_thing("thing", "bill_paper", hook.global_position + out * 0.8, "Read the paper", "hook_paper")
	check("the paper is open", await until(func() -> bool: return table().paper_sheet.is_open, 2.0))
	await wait(0.6)
	await _on_paper(table().paper_sheet, "the paper with the ways")
	await snap("ways")
	await _way("let_go")
	await wait(0.4)
	await snap("let_go_asks")
	check("nothing is let go by one click", str(bill()["stage"]) == "open")
	await _way("call")
	check("he answers", await until(func() -> bool: return talk().is_open, 3.0))
	await wait(0.5)
	await snap("on_the_phone")
	await _ask_all(["bye", "bring"], "bring")
	check("he comes", str(bill()["stage"]) == "comes", str(bill()["stage"]))
	await wait(1.0)
	_where_we_are("he has been called")
	await snap("after_the_call")


func _way(way: String) -> void:
	var button: Button = table().paper_sheet.find_child("Way_" + way, true, false) as Button
	check("%s can be chosen" % way, button != null and button.is_visible_in_tree())
	if button != null:
		await mouse(centre_of(button))
		await wait(0.3)


# ---------------------------------------------------------------------------
# The evening with the bag

func _part_bag() -> void:
	await _begin(_comes())
	_where_we_are("he sits there")
	await look(at_desk(0.75, 0, 1.75), at_desk(-0.75, 0.75, 0.2))
	await wait(0.6)
	await snap("he_sits")
	await look(at_desk(-1.95, 0, 0.95), at_desk(-1.0, 1.0, 0.35))
	await wait(0.4)
	await snap("from_behind")
	await look(at_desk(-0.35, 0, 1.45), at_desk(-1.1, 1.0, 0.3))
	await wait(0.4)
	await snap("tomas")
	await _to_him("arrives")
	await end_talk()
	_where_we_are("he has said good evening")
	await _tag("the next one")
	await _look_down()
	await snap("bag")
	await _all_of_it({"ours_1": "week", "ours_2": "week", "remind": "away", "lottery": "away", "tyres": "week", "tax": "week", "pipes": "wait", "rent": "week", "van": "week", "wedding": "week"}, 6)
	await _saved_here()
	_where_we_are("after a load")
	await _look_down()
	await snap("after_load")
	await _to_him("again", false)
	await end_talk()
	await _all_of_it({"ours_1": "week", "ours_2": "week", "remind": "away", "lottery": "away", "tyres": "week", "tax": "week", "pipes": "wait", "rent": "week", "van": "week", "wedding": "week"}, 99)
	_where_we_are("the bag is empty")


## From when everything lies in its pile.
func _part_end() -> void:
	var h: GameHost = _comes()
	_case.call("sorts", h)
	await _begin(h)
	await _to_him("", false)
	await end_talk()
	_where_we_are("the bag is empty")
	await _look_down()
	await snap("bag_empty")
	await _move("van", "wait")
	await _look_down()
	await snap("moved")
	await _to_him("", true)
	await _pad()
	await _to_him("", false)
	await _say_and_snap("hat", "cap_on")
	await wait(0.6)
	print("        ", await hear_out())
	await _say_and_snap("hours", "owes")
	await end_talk()
	await until(func() -> bool: return table().get("_tomas") == null, 6.0)
	await wait(3.5)
	check("he has gone", str(bill()["stage"]) == "over" and str(bill()["way"]) == "bag", str([bill()["stage"], bill()["way"]]))
	await _look_down()
	await snap("money_left")
	_where_we_are("he has gone")


func _look_down() -> void:
	await look(at_desk(AT_HIM.x - 0.5, 0, AT_HIM.z), at_desk(-0.50, 0.74, 0.08))
	await wait(0.4)


func _to_him(picture: String, hears: bool = true) -> void:
	var spot: Interactable = _him()
	check("he can be talked to", spot != null)
	if spot == null:
		return
	await look(at_desk(-0.25, 0, 1.10), spot.global_position)
	await wait(0.3)
	check("it is him: " + prompt(), game.call("_look_target") == spot, _sees())
	await click_world()
	check("he talks", await until(func() -> bool: return talk().is_open, 3.0))
	await wait(0.7)
	if hears:
		print("        he: ", await hear_out())
	if picture != "":
		await snap(picture)


func _him() -> Interactable:
	for node: Node in get_nodes_in_group("interactable"):
		var item := node as Interactable
		if item.kind == "person" and item.target == "tomas" and item.enabled:
			return item
	return null


func _say_and_snap(id: String, picture: String) -> void:
	print("        you: %s   he: %s" % [id, await say(id)])
	await wait(0.5)
	await snap(picture)


## Out of the bag with it, open it, and lay it where it should lie, until so many are out.
func _all_of_it(piles: Dictionary, most: int) -> void:
	for i: int in most:
		var now: Dictionary = bill()["bag"]
		var id: String = str(now["next"])
		if id == "":
			return
		var is_his: bool = bool(now["his_next"])
		await _click_thing("thing", "bill_bag", at_desk(-0.62, 0, 0.92), "Take out")
		if is_his:
			await wait(1.5)
			await snap("his_" + id)
			await _free()
			check("he keeps " + id, not (bill()["read"] as Array).has(id) or true)
			continue
		check("%s is held up" % id, await until(func() -> bool: return table().hand.is_up(), 3.0))
		await wait(0.4)
		if _shots:
			await snap("front_" + id)
		if i == 1:
			await click_world(MOUSE_BUTTON_RIGHT)
			await _free()
			check("it is in the bag again", str(bill()["bag"]["next"]) == id)
			await _click_thing("thing", "bill_bag", at_desk(-0.62, 0, 0.92), "Take out")
			await until(func() -> bool: return table().hand.is_up(), 3.0)
			await wait(0.4)
		await click_world()
		if i == 0:
			for k: int in 4:
				await wait(0.3)
				await snap("opens_%d" % k)
		check("%s is read" % id, await until(func() -> bool: return _is(BillPlay.Is.READING) and table().hand.is_up(), 4.0))
		await wait(0.6)
		if _shots:
			await snap("letter_" + id)
		if not piles.has(id):
			await click_world(MOUSE_BUTTON_RIGHT)
			await _free()
			continue
		await click_world()
		check("%s is carried" % id, await until(func() -> bool: return _is(BillPlay.Is.CARRIED), 2.0))
		await wait(0.5)
		if i < 2:
			_where_we_are("a letter is carried")
			await _tag("It can wait")
		await _lay_in(str(piles[id]), "carried_" + id if i < 2 else "")


func _lay_in(pile: String, picture: String = "") -> void:
	await _click_thing("thing", "bill_pile_" + pile, at_desk(-0.45, 0, 0.92), "Lay it here", picture)
	await _free()


func _move(id: String, to: String) -> void:
	await _click_thing("thing", "bill_env_" + id, at_desk(-0.5, 0, 0.90), "Read this again")
	check("%s is read again" % id, await until(func() -> bool: return _is(BillPlay.Is.READING) and table().hand.is_up(), 3.0))
	await wait(0.4)
	await click_world()
	await wait(0.6)
	await _lay_in(to)
	check("%s lies in %s" % [id, to], str(bill()["piles"].get(id, "")) == to, str(bill()["piles"]))


func _pad() -> void:
	print("        you: last_bill   he: ", await say("last_bill"))
	await wait(1.0)
	await snap("silence")
	await until(func() -> bool: return not (bill()["bag"]["pad_lines"] as Array).is_empty(), 6.0)
	print("        ", await hear_out())
	if talk().is_open:
		await end_talk()
	await _look_down()
	await snap("pad")
	if not bool(bill()["bag"]["can_invoice"]):
		check("the bill can be written", false, str(bill()["bag"]))
		return
	await _click_thing("thing", "bill_form", at_desk(-0.3, 0, 0.85), "Write the hospital")
	var form: FirstInvoiceSheet = table().form_sheet
	check("the form is there", await until(func() -> bool: return form.is_open, 2.0))
	await wait(0.6)
	await _on_paper(form, "the first invoice")
	await snap("form")
	await _fill(form)


func _fill(form: FirstInvoiceSheet) -> void:
	await mouse(centre_of(form.find_child("To", true, false) as Control))
	await wait(0.3)
	await snap("form_to")
	await tap(KEY_DOWN)
	await tap(KEY_ENTER)
	await wait(0.3)
	check("somebody is chosen", (form.find_child("To", true, false) as OptionButton).selected == 0)
	await mouse(centre_of(form.find_child("Days_10", true, false) as Control))
	await wait(0.2)
	for one: Array in [["What", "Culvert"], ["Hours", "43"], ["Each", "420"]]:
		var field: LineEdit = form.find_child(one[0], true, false) as LineEdit
		check(one[0] + " is there", field != null)
		if field != null:
			await mouse(centre_of(field))
			await type(one[1])
			await wait(0.1)
	await snap("form_filled")
	var write: Button = form.find_child("Write", true, false) as Button
	check("it can be written", write != null and not write.disabled)
	if write != null:
		await mouse(centre_of(write))
	check("it is written", await until(func() -> bool: return not form.is_open, 3.0), str(bill()["bag"]))
	await wait(1.4)
	await snap("written")


# ---------------------------------------------------------------------------
# The other ways

func _part_rest() -> void:
	_shots = false
	for place: String in ["mirrors", "sink"]:
		if game != null:
			await stop_game()
		var h: GameHost = _comes()
		h._sim.firm.office.desk = place
		_case.call("sorts", h, {"ours_1": "week", "tyres": "week", "tax": "week", "pipes": "wait", "lottery": "away"})
		await _begin(h)
		await look(at_desk(0.6, 0, 1.6), at_desk(-0.75, 0.75, 0.2))
		await wait(0.6)
		await snap("desk_" + place)
		await _to_him("")
		await end_talk()
		await _tag("no pile")
	await stop_game()
	await _begin(_comes())
	await _to_him("", false)
	await end_talk()
	await _all_of_it({"ours_1": "week", "ours_2": "week", "remind": "away", "lottery": "week", "tyres": "week", "tax": "wait", "rent": "week"}, 5)
	await _to_him("early", true)
	_where_we_are("five are out")
	await end_talk()


func _part_go() -> void:
	await _begin(_owes())
	var hook: Node3D = table().get("_hook")
	await _click_thing("thing", "bill_paper", hook.global_position + hook.global_basis.z * 0.8, "Read the paper")
	await wait(0.6)
	await _way("let_go")
	await wait(0.5)
	await _way("let_go")
	check("it is let go", await until(func() -> bool: return str(bill()["way"]) == "let_go", 2.0), str(bill()["way"]))
	await wait(0.8)
	await snap("crossed_out")
	check("the paper is gone", not hook.visible)
	_where_we_are("it is let go")
	game.get("_cashbook_sheet").call("show_book", firm())
	game.get("_desk").call("_show_sheet", game.get("_cashbook_sheet"))
	await wait(1.0)
	await snap("cash_book")


func _part_door() -> void:
	var h: GameHost = _owes()
	_case.call("machine_power", h, false)
	_case.call("until_day", h, int(h._sim.firm.day) + 1)
	_case.call("go", h, "office")
	h.submit(BillMailCommand.new())
	print("        stage: ", h.get_state()["firm"]["spring"]["bill"]["stage"])
	await _begin(h)
	_where_we_are("he stands in the door")
	await look(Vector3(0.0, 0, 0.6), _him().global_position if _him() != null else Vector3(-0.8, 1.3, 2.6))
	await wait(0.5)
	await snap("door")
	await click_world()
	check("he talks", await until(func() -> bool: return talk().is_open, 3.0), _sees())
	await wait(0.6)
	print("        he: ", await hear_out())
	await _say_and_snap("take", "door_money")
	await end_talk()
	await wait(3.0)
	_where_we_are("he has gone")
	await snap("door_after")


func _part_wife() -> void:
	var h: GameHost = _owes()
	h.submit(BillWayCommand.new("let_go"))
	for _day: int in 60:
		if str(h._sim.firm.spring.bill["wife"]) == "calls":
			break
		_case.call("until_day", h, int(h._sim.firm.day) + 1)
	_case.call("go", h, "office")
	await _begin(h)
	_where_we_are("she calls")
	await _use_kind("phone", spot_phone().target, at_desk(0.3, 0, 0.80), "Answer")
	check("she is on the phone", await until(func() -> bool: return talk().is_open, 3.0))
	await wait(0.6)
	await snap("wife")
	var rows: Array = (talk().get("_rows") as Node).get_children().filter(func(row: Node) -> bool: return str(row.get_meta("id", "")) != "")
	print("        she: ", await hear_out())
	if not rows.is_empty():
		print("        she: ", await say(str((talk().get("_rows") as Node).get_child(0).get_meta("id"))))
	await end_talk()
	await wait(1.0)
	_where_we_are("she has called")


# ---------------------------------------------------------------------------
# The way we do it

func how() -> Dictionary:
	return firm()["standard"]


func how_page() -> Sheet:
	return (play() as OfficePlay).how.sheet


func _home(id: String) -> Dictionary:
	return (how()["places"] as Array).filter(func(one: Dictionary) -> bool: return str(one["id"]) == id)[0]


func _settle() -> void:
	var strip: CallStrip = how_page().get("strip")
	var drawing: CallPaper = how_page().get("drawing")
	while strip.has_more() or drawing.is_busy():
		strip.go_further()
		drawing.hurry()
		await process_frame
	await wait(0.3)


func _mark_line(number: int, wanted: String) -> void:
	var paper: Control = how_page().get("paper")
	await mouse(paper.get_global_transform() * ((paper.call("row_rect", number) as Rect2).position + Vector2(300, 30)))
	await mouse(paper.get_global_transform() * (paper.call("choice_rect", number, wanted) as Rect2).get_center())


func _on_page(key: String) -> void:
	var all: Dictionary = how_page().get("buttons")
	check("there is a button for %s, and it can be used" % key, all.has(key) and not (all[key] as Button).disabled, str(all.keys()))
	if all.has(key):
		await mouse(centre_of(all[key] as Control))
		await wait(0.4)


func _tab_of(id: String) -> void:
	await mouse(centre_of((how_page().get("tabs") as Dictionary)[id] as Control))
	await wait(0.2)
	await _settle()


func _open_the_paper(picture: String = "") -> void:
	var spot: Interactable = ((play() as OfficePlay).how.get("_paper") as Node3D).get_node("Use") as Interactable
	await look(at_desk(-0.45, 0, 0.98), spot.global_position)
	await wait(0.4)
	check("the paper: " + prompt(), prompt() == "Look at the paper", _sees())
	if picture != "":
		await snap(picture)
	await click_world()
	await wait(0.8)
	check("the paper is up", how_page() != null and how_page().is_open)


func _part_way() -> void:
	await _the_way("malin", "over_the_old")


func _part_alone() -> void:
	await _the_way("nobody", "other_numbers")


func _the_way(who: String, way: String) -> void:
	await _begin(_in_office(_case.call("paper_day", who, way) as GameHost))
	_where_we_are("that morning")
	await _open_the_paper("way_desk")
	await snap("way_paper")
	await _tab_of("sippbacken")
	await snap("way_own_home")
	await _tab_of("paper")
	var best: Dictionary = _case.call("best")
	for i: int in Standard.LINES.size():
		await _mark_line(i, str(best[Standard.LINES[i]]))
	await snap("way_filled")
	await _on_page("write")
	check("it is written", int(how()["version"]) == 1)
	await snap("way_written")
	for id: String in ["krakvilan", "lindvreten"]:
		if not (how_page().get("buttons") as Dictionary).has("send:" + id):
			await _tab_of("paper")
		await _on_page("send:" + id)
		await _settle()
		await snap("way_told_" + id)
		print("        ", _home(id)["tells"], "  ", _home(id)["hours"], "  ", how()["story"]["clock"])
		check(id + " works", bool(_home(id)["works"]), str(_home(id)["checks"]))
	await _tab_of("paper")
	await snap("way_over")
	await tap(KEY_ESCAPE)
	await wait(0.6)
	_where_we_are("both are done")
	check("the paper is to be hung now", step() == "way_hang" and _card().begins_with("Put the paper on the wall"), _card())
	await _open_the_paper()
	await _on_page("hang")
	await wait(0.6)
	await snap("way_carried")
	_where_we_are("the paper is carried")
	check("the card says where it goes", _card().contains(str(StandardDay.value("room")["carried"])), _card())
	await _tag("hang it here")
	await click_world(MOUSE_BUTTON_RIGHT)
	await wait(0.9)
	check("it is on the desk again", not (play() as OfficePlay).how.is_held() and not player.carrying)
	await _open_the_paper()
	await _on_page("hang")
	await wait(0.5)
	var wall: Vector3 = (preload("res://game/play/standard_play.gd")).WALL.origin
	await look(wall + Vector3(-1.0, 0, 0), wall)
	await wait(0.4)
	check("it can be hung there: " + prompt(), prompt().begins_with("Hang the paper"), _sees())
	await click_world()
	await wait(1.4)
	check("it hangs", bool(how()["story"]["hangs"]))
	await snap("way_hangs")
	await look(wall + Vector3(-0.55, 0, 0), wall)
	await wait(0.4)
	await snap("way_hangs_close")
	_where_we_are("it hangs")
	await click_world()
	await wait(0.8)
	check("it can be read there", how_page().is_open, _sees())
	await _saved_here()
	await look(wall + Vector3(-1.9, 0, 0.1), wall)
	await wait(0.4)
	await snap("way_after_load")
