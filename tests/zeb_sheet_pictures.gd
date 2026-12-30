extends "res://tests/screen_test.gd"
## Pictures of the desk while Zeb is on the phone, without the game round it: the sheet, and a host behind it.
##
##   godot --path . --script res://tests/zeb_sheet_pictures.gd -- <folder> 1920x1080 <which>
##
## <which>: florist, driving, bowling, sewing, two, league, league_other, letter, alone, mack (one network) or mack_apart (one for each house)

## One network for each house, with a typed address for the till that its router does not lend. The other way at Bergs Mack is the first in case_zeb.gd.
const MACK_APART: Array = [["new_numbers", "mk_wash_r", "192.168.2.0"], ["address", "mk_till", "outside"], ["open_for", "mk_wash_r", "mk_till"]]

var window_size := Vector2i(1920, 1080)
var folder: String
var h: GameHost
var sheet: CallSheet
var number: int = 0


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	folder = args[0]
	DirAccess.make_dir_recursive_absolute(folder)
	window_size = Vector2i(int(args[1].get_slice("x", 0)), int(args[1].get_slice("x", 1)))
	DisplayServer.window_set_size(window_size)
	_run.call_deferred(args[2])


func _run(which: String) -> void:
	var id: String = which
	var case: RefCounted = (load("res://tests/case_zeb.gd") as GDScript).new()
	if id == "league_other":
		# The bowling hall as it is after the other way in the summer.
		h = (load("res://tests/test_zeb_idea.gd") as GDScript).new().call("idea", 1) as GameHost
		id = "league"
	elif id == "mack_apart":
		id = "mack"
		h = case.call("on_phone", id) as GameHost
	else:
		h = case.call("on_phone", id) as GameHost
	var back := ColorRect.new()
	back.color = Color("6b5138")
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(back)
	sheet = CallSheet.new()
	root.add_child(sheet)
	sheet.asked.connect(func(about: String, what: String, to: String) -> void: _heard(h.submit(AskZebCommand.new(about, what, to)), what))
	sheet.suggested.connect(func(kind: String, from: String, to: String, sure: bool) -> void: _heard(h.submit(SuggestZebCommand.new(kind, from, to, sure)), kind))
	sheet.ended.connect(func(how: String) -> void:
		var before: Dictionary = call_now()
		var reply: Dictionary = h.submit(HangUpZebCommand.new(how))
		sheet.last_words(h.get_state()["firm"]["zeb"]["drawings"].get(id, before["drawing"]), str(Zeb.file()["you"][how]), Array(str(reply["text"]).split("\n"))))
	sheet.show_call(call_now(), Zeb.file()["you"], Zeb.info(id), _lines(), true)
	await wait(0.9)
	await snap("ring")
	await wait(2.2)
	await snap("told")
	while id == "two" and sheet.strip.has_more():
		# His longest line, about the two boxes.
		if sheet.strip.shown_text().contains("tallnet") and not sheet.strip.is_writing():
			await snap("two_boxes")
		sheet._hurry_him()
		await wait(0.15)
	await settle()
	await snap("start")
	if id == "sewing":
		await _sewing(case)
		return
	if id == "two":
		await _two()
		return
	if id == "league":
		await _league(case)
		return
	if id == "letter":
		await _letter(case)
		return
	if id == "alone":
		await _alone(case)
		return
	if id == "mack":
		await _mack(case, which == "mack_apart")
		return
	var spots: Array = {"florist": ["f_box", "f_till/eth0", "f_box/lan2"], "driving": ["d_two", "d_switch/2", "d_print"], "bowling": ["b_wall/k1", "b_kiosk", "b_box"]}[id]
	await click(spots[0])
	await snap("questions")
	await press(sheet.scrap.rows[0])
	await wait(0.5)
	await snap("looks")
	await wait(1.9)
	await snap("tells")
	await settle()
	h.submit(AskZebCommand.new("place", "around", ""))
	for one: Dictionary in call_now()["can_ask"]:
		if str(one["what"]) in ["goes", "address", "says"] or (str(one["what"]) == "reach" and str(one["to"]) == "internet") or str(one["about"]) == "customer":
			h.submit(AskZebCommand.new(one["about"], one["what"], one["to"]))
	_heard(h.submit(AskZebCommand.new("customer", "need", "")), "customer")
	await wait(3.0)
	await settle()
	await snap("everything")
	for spot: String in spots:
		await click(spot)
		await snap("at_" + spot.replace("/", "_"))
		await click(spot)
	var way: Array = (case.get("WAYS") as Dictionary)[id][1 if id == "bowling" else 0]
	for one: Array in way:
		await _tell(one)
	print("ZEB_PICTURES %s works=%s no_way=%d" % [id, call_now()["works"], 0])
	await _goes_home()
	quit(0)


## Draw it, tell him to do it, and say yes when he asks whether he really should.
func _tell(one: Array) -> void:
	sheet._make_wish({"kind": one[0], "from": one[1], "to": one[2]})
	await wait(1.6)
	await snap("wish_%s" % one[0])
	await press(sheet.scrap.rows[0])
	await wait(1.0)
	await settle()
	await snap("done_%s" % one[0])
	if sheet.scrap.visible and not (call_now()["asks"] as Dictionary).is_empty():
		await press(sheet.scrap.rows[0])
		await wait(1.0)
		await settle()
		await snap("sure")


## Everything on such a list in case_zeb.gd is asked.
func _ask_these(asks: Array) -> void:
	for one: Array in asks:
		_heard(h.submit(AskZebCommand.new(one[0], one[1], one[2])), one[1])
		await wait(0.5)
		await settle()


## It works, he is told that he can go home, and the drawing goes away.
func _goes_home() -> void:
	while sheet.strip.has_more():
		sheet._hurry_him()
		await wait(0.15)
	await settle()
	await wait(1.0)
	await snap("works")
	await press(sheet.pad.rows[0])
	await wait(2.5)
	await settle()
	await snap("last")
	while sheet.strip.has_more():
		sheet._hurry_him()
		await wait(0.15)
	sheet.close_sheet()
	await wait(0.25)
	await snap("filed")


func _place_of(spot: String) -> Vector2:
	return sheet.paper.get_global_transform() * (sheet.paper.spot(sheet._end_of(spot) if spot != "sew_box" else spot)["rect"] as Rect2).get_center()


func drag(from: Vector2, to: Vector2, stop: String = "") -> void:
	await _press(from, true)
	for i: int in 8:
		await _move_to(from.lerp(to, float(i + 1) / 8.0), true)
	if stop != "":
		await wait(0.2)
		await snap(stop)
	await _press(to, false)
	await wait(0.1)


func pull(from: String, to: String, stop: String = "") -> void:
	await drag(_place_of(from), _place_of(to), stop)
	await wait(0.4)


func _move_to(where: Vector2, down: bool) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = root.get_final_transform() * where
	motion.global_position = motion.position
	motion.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
	Input.parse_input_event(motion)
	await process_frame


func _press(where: Vector2, down: bool) -> void:
	await _move_to(where, not down)
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = down
	event.position = root.get_final_transform() * where
	event.global_position = event.position
	Input.parse_input_event(event)
	await process_frame


func _sewing(case: RefCounted) -> void:
	var to_paper: Transform2D = sheet.paper.get_global_transform()
	await drag(_place_of("sew_box"), to_paper * Vector2(560, 300), "carry_router")
	await wait(1.2)
	await snap("router_stands")
	await click("sew_wall/v1")
	await snap("socket_questions")
	await click("sew_wall/v1")
	await pull("sew_fibre", "sew_wall/v1", "pull_line")
	await wait(1.0)
	await snap("first_line")
	for pair: Array in [["sew_wall/s1", "sew_box/wan"], ["sew_till/eth0", "sew_box/lan1"], ["sew_card/eth0", "sew_box/lan2"], ["sew_rose/eth0", "sew_box/lan3"], ["sew_box/lan4", "sew_wall/s2"]]:
		await pull(pair[0], pair[1])
	await wait(1.5)
	await snap("almost")
	await mouse(to_paper * (sheet.paper.spot("line:sew_box/lan3|sew_rose/eth0")["rect"] as Rect2).get_center())
	await wait(0.3)
	await snap("line_clicked")
	for row: CallRow in sheet.pad.rows:
		if row.text.contains("Take the drawing"):
			await wait(0.5)
			await press(row)
	await wait(0.3)
	await snap("jocke_warns")
	await press(sheet.scrap.rows[0])
	await pull("sew_wall/v2", "sew_back")
	await wait(1.0)
	await snap("drawn")
	for row: CallRow in sheet.pad.rows:
		if row.text.contains("Take the drawing"):
			await wait(0.5)
			await press(row)
	await wait(1.0)
	await snap("he_takes_it")
	await settle()
	case.call("until", h, func() -> bool: return bool(h.get_state()["firm"]["zeb"]["rings"]))
	h.submit(AnswerZebCommand.new())
	sheet.show_call(call_now(), Zeb.file()["you"], Zeb.info("sewing"), _lines(), false, true)
	await wait(2.4)
	await snap("he_ticks")
	await settle()
	await snap("built")
	for socket: String in ["sew_wall/v1", "sew_wall/v2"]:
		_heard(h.submit(AskZebCommand.new(socket, "goes", "")), "goes")
		await wait(2.0)
		await settle()
	await snap("crossed")
	await pull("sew_wall/s1", "sew_wall/s2")
	await wait(1.0)
	await snap("swap_wish")
	await press(sheet.scrap.rows[0])
	await wait(1.0)
	await settle()
	await snap("works")
	print("ZEB_PICTURES sewing works=%s" % call_now()["works"])
	quit(0)


func _pad_row(text: String) -> CallRow:
	for row: CallRow in sheet.pad.rows:
		if row.text.contains(text):
			return row
	return null


## His own drawing: ask about it, say yes to it, hear what came of it, and put it right. Then what the other box looks like.
func _league(case: RefCounted) -> void:
	for spot: String in ["l_air", "l_phone", "l_box"]:
		await click(spot)
		await wait(0.3)
		await snap("at_" + spot)
		await click(spot)
	for one: Array in [["customer", "private", ""], ["l_phone", "reach", "l_desk"], ["l_phone", "reach", "l_kiosk"], ["l_phone", "reach", "internet"]]:
		_heard(h.submit(AskZebCommand.new(one[0], one[1], one[2])), one[1])
		await wait(2.4)
		await settle()
	await snap("followed")
	for one: Array in [["box", "r8", "l_box"], ["cable", "l_lanes", "l_s8"], ["cable", "l_air/wan", "l_r8/lan2"], ["own_net", "l_r8/lan2", ""], ["take_back", "l_r8", ""]]:
		_heard(h.submit(SuggestZebCommand.new(one[0], one[1], one[2], true)), one[0])
		await wait(2.4)
		await settle()
		await snap("paper_" + str(one[0]))
	h.submit(HangUpZebCommand.new("take"))
	case.call("until", h, func() -> bool: return bool(h.get_state()["firm"]["zeb"]["rings"]))
	h.submit(AnswerZebCommand.new())
	sheet.show_call(call_now(), Zeb.file()["you"], Zeb.info("league"), _lines(), false, true)
	await wait(2.4)
	await settle()
	await snap("noticed")
	await click("l_air")
	await snap("at_l_air_live")
	await click("l_air")
	sheet._make_wish({"kind": "turn", "from": "l_air", "to": "l_box"})
	await wait(1.6)
	await snap("wish_turn")
	await press(sheet.scrap.rows[0])
	await wait(2.4)
	await settle()
	await snap("asks")
	if not (call_now()["asks"] as Dictionary).is_empty():
		_heard(h.submit(SuggestZebCommand.new("turn", "l_air", "l_box", true)), "turn")
		await wait(2.4)
		await settle()
	await snap("works")
	print("ZEB_PICTURES league works=%s" % call_now()["works"])
	quit(0)


func _slip_row(id: String) -> CallRow:
	for row: CallRow in sheet.slips.rows:
		if str(row.get_meta("slip")) == id:
			return row
	return null


## The flower shop: the paper is written line by line, he takes it down to the cellar, and tells how it went when he is up again.
func _letter(case: RefCounted) -> void:
	for spot: String in ["h_box", "h_card"]:
		await click(spot)
		await snap("at_" + spot)
		await click(spot)
	await _ask_these((case.get("WELL") as Dictionary)["letter"])
	await snap("asked")
	sheet.gave_paper.connect(_on_gave_paper)
	var lines: PackedStringArray = str((case.get("WAYS") as Dictionary)["letter"][0][0][1]).split(" ")
	for i: int in lines.size():
		await press(_slip_row(lines[i]))
		await wait(0.2)
		if i == 0:
			await snap("one_line")
	await snap("written")
	await wait(0.5)
	await press(_pad_row("That's the paper"))
	await wait(1.0)
	await snap("he_takes_it")
	await settle()
	await snap("goes_down")
	case.call("until", h, func() -> bool: return bool(h.get_state()["firm"]["zeb"]["rings"]))
	var told: Dictionary = h.submit(AnswerZebCommand.new())
	sheet.show_call(call_now(), Zeb.file()["you"], Zeb.info("letter"), Array(str(told["text"]).split("\n")), false)
	await wait(2.4)
	await snap("up_again")
	await settle()
	print("ZEB_PICTURES letter works=%s" % call_now()["works"])
	await _goes_home()
	quit(0)


func _on_gave_paper(ids: Array) -> void:
	var before: Dictionary = call_now()
	var reply: Dictionary = h.submit(WriteSlipsCommand.new(ids))
	if bool(reply["ok"]):
		reply = h.submit(HangUpZebCommand.new("take"))
	if not bool(reply["ok"]):
		sheet.refuse(str(reply["text"]))
		return
	sheet.last_words(h.get_state()["firm"]["zeb"]["drawings"].get("letter", before["drawing"]), str(Zeb.info("letter")["take"]), Array(str(reply["text"]).split("\n")))


## The sewing machine shop in November: the drawing from the summer beside today's, the printer, and the two things of four that he writes down.
func _alone(case: RefCounted) -> void:
	sheet.show_folder(true)
	await wait(0.6)
	await snap("folder")
	if sheet.is_folder_first():
		# On a narrow screen one lies on the other.
		sheet._take_up(false)
		await wait(0.6)
		await snap("folder_under")
	sheet.show_folder(false)
	await wait(0.6)
	await _ask_these((case.get("WELL") as Dictionary)["alone"])
	await snap("asked")
	for spot: String in ["a_box", "a_print", "a_temp"]:
		await click(spot)
		await snap("at_" + spot)
		await click(spot)
	var way: Array = (case.get("WAYS") as Dictionary)["alone"][0]
	await _tell(way[0])
	sheet.picked_notes.connect(func(picks: Array) -> void: _heard(h.submit(PickNotesCommand.new(picks)), "notes"))
	await snap("four_notes")
	for id: String in str(way[1][1]).split(" "):
		await press(_slip_row(id))
		await wait(0.3)
		await snap("note_" + id)
	await wait(0.5)
	await press(sheet.slips.confirm)
	await wait(1.0)
	await settle()
	print("ZEB_PICTURES alone works=%s" % call_now()["works"])
	await _goes_home()
	quit(0)


## Bergs Mack and the car wash: the switch instead of the router there, or a network for each house.
func _mack(case: RefCounted, apart: bool) -> void:
	await _ask_these((case.get("WELL") as Dictionary)["mack"])
	await snap("asked")
	for spot: String in ["mk_r", "mk_wash_r", "mk_till"]:
		await click(spot)
		await snap("at_" + spot)
		await click(spot)
	var way: Array = MACK_APART if apart else (case.get("WAYS") as Dictionary)["mack"][0] as Array
	for one: Array in way:
		await _tell(one)
	for spot: String in ["mk_wash_r" if apart else "mk_s8", "mk_till"]:
		await click(spot)
		await snap("built_" + spot)
		await click(spot)
	print("ZEB_PICTURES mack apart=%s works=%s" % [apart, call_now()["works"]])
	await _goes_home()
	quit(0)


func _two() -> void:
	await press(_pad_row("S8"))
	await wait(1.0)
	await settle()
	for ask: String in ["petrol_now", "bakery_now", "petrol_looks", "bakery_looks"]:
		_heard(h.submit(AskZebCommand.new("customer", ask, "")), "customer")
		await wait(0.5)
		await settle()
	await snap("road_asked")
	await press(sheet.go_rows[0])
	await wait(2.6)
	await snap("petrol_tells")
	await settle()
	await snap("petrol_done")
	await click("pump_box")
	await snap("petrol_clicked")
	await click("pump_box")
	await press(_pad_row("R5"))
	await wait(0.5)
	await snap("fetch_wish")
	await press(sheet.scrap.rows[1])
	await wait(0.5)
	await press(sheet.go_rows[0])
	await wait(1.0)
	await settle()
	await snap("bakery")
	for one: Dictionary in call_now()["can_ask"]:
		if str(one["about"]) != "customer" and not bool(one["asked"]) and str(one["what"]) != "reach":
			h.submit(AskZebCommand.new(one["about"], one["what"], one["to"]))
	_heard(h.submit(AskZebCommand.new("customer", "need", "")), "customer")
	await wait(2.0)
	await settle()
	await snap("bakery_asked")
	sheet._make_wish({"kind": "box", "from": "s8", "to": "bun_old"})
	await wait(1.2)
	await snap("box_wish")
	await press(sheet.scrap.rows[0])
	await wait(1.0)
	await settle()
	await snap("box_done")
	for pc: String in ["bun_shop", "bun_oven"]:
		sheet._make_wish({"kind": "address", "from": pc, "to": "bun_print"})
		await wait(1.0)
		if pc == "bun_shop":
			await snap("address_wish")
		await press(sheet.scrap.rows[0])
		await wait(1.0)
		await settle()
	await snap("works")
	print("ZEB_PICTURES two works=%s" % call_now()["works"])
	quit(0)


func call_now() -> Dictionary:
	return h.get_state()["firm"]["zeb"]["call"]


func _lines() -> Array:
	var out: Array = []
	for one: Dictionary in call_now()["said"]:
		if str(one["who"]) == "you":
			out.clear()
		else:
			out.append(one["text"])
	return out


func _heard(reply: Dictionary, kind: String) -> void:
	if not bool(reply["ok"]):
		sheet.refuse(str(reply["text"]))
		return
	var you: String = ""
	for one: Dictionary in call_now()["said"]:
		if str(one["who"]) == "you":
			you = one["text"]
	sheet.answer(call_now(), you, _lines(), kind)


func wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func settle() -> void:
	while sheet.is_waiting() or sheet.strip.has_more() or sheet.paper.is_busy():
		sheet._hurry_him()
		await process_frame
	await wait(0.25)


func snap(what: String) -> void:
	await process_frame
	await process_frame
	number += 1
	root.get_texture().get_image().save_png(folder.path_join("%02d_%s.png" % [number, what]))


func click(spot: String) -> void:
	await mouse(sheet.paper.get_global_transform() * ((sheet.paper.spot(spot)["rect"] as Rect2).position + (Vector2(26, 9) if not spot.contains("/") else Vector2(12, 12))))
	await wait(0.3)


func press(row: Control) -> void:
	await mouse(row.get_global_transform() * Vector2(60, 16))


func mouse(where: Vector2) -> void:
	var at: Vector2 = root.get_final_transform() * where
	var motion := InputEventMouseMotion.new()
	motion.position = at
	motion.global_position = at
	Input.parse_input_event(motion)
	await process_frame
	for down: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		event.position = at
		event.global_position = at
		Input.parse_input_event(event)
		await process_frame
	await process_frame
