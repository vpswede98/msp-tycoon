extends "res://tests/screen_test.gd"
## The three papers with dates and money on them, as they look in a real game: the wall
## calendar, the cash book and the ISP's leaflet. A game is played from day 0 through the
## host's own commands where it needs something on its way, and every step of a finished
## game can be looked at from a folder of saves.
##
##   godot --headless --path . --script res://tests/ui_smoke_papers.gd [-- <pictures> [<saves>]]
##
## Prints UI_PAPERS_OK and exits 0, or lists what failed and exits 1. Pictures are only
## taken with a window. Give "-" for no pictures.

const Paper := preload("res://ui/paper_theme.gd")
const Isp := preload("res://ui/sheets/isp_sheet.gd")
const Cash := preload("res://ui/sheets/cashbook_sheet.gd")
const Calendar := preload("res://ui/sheets/calendar_sheet.gd")
const SIZES: Array[Vector2i] = [Vector2i(1920, 1080), Vector2i(3440, 1440)]
## Narrower than any screen gives, so that a line must be broken.
const NARROW := 1000.0

var _checks: int = 0
var _failed: int = 0
var _folder: String = ""
var _saves: String = ""
var _view: SubViewport
var _holder: Control
var _isp: Dictionary


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.size() > 0 and args[0] != "-":
		_folder = args[0]
	if args.size() > 1:
		_saves = args[1]
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	_checks += 1
	if not ok:
		_failed += 1
		print("  FAIL: " + what)


func _settle() -> void:
	await create_timer(0.35).timeout
	await process_frame


func _run() -> void:
	_isp = JSON.parse_string(FileAccess.get_file_as_string("res://data/isp.json"))
	_view = SubViewport.new()
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(_view)
	var wall := ColorRect.new()
	wall.color = Color("8d8f8c")
	wall.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_view.add_child(wall)
	_holder = Control.new()
	_view.add_child(_holder)
	await _screen(SIZES[0])
	_words()
	await _calendar()
	await _cash_book()
	await _leaflet()
	if _saves != "":
		await _all_saves()
	print("UI_PAPERS_OK checks=%d" % _checks if _failed == 0 else "UI_PAPERS_FAILED %d of %d" % [_failed, _checks])
	quit(0 if _failed == 0 else 1)


## The canvas the project makes of a screen: 1920 wide and 1080 high at the least.
func _screen(wanted: Vector2i) -> void:
	var canvas: Vector2 = Vector2(wanted) / minf(float(wanted.x) / 1920.0, float(wanted.y) / 1080.0)
	_view.size = wanted
	_view.size_2d_override = Vector2i(canvas)
	_view.size_2d_override_stretch = true
	_holder.size = canvas
	for i: int in 3:
		await process_frame


func _shot(file: String) -> void:
	if _folder == "" or DisplayServer.get_name() == "headless":
		return
	for wanted: Vector2i in SIZES:
		await _screen(wanted)
		await RenderingServer.frame_post_draw
		_view.get_texture().get_image().save_png(_folder.path_join("%s_%dx%d.png" % [file, wanted.x, wanted.y]))
	await _screen(SIZES[0])


## A firm on a day, with nothing on its way.
func _firm(day: int) -> Dictionary:
	return {"day": day, "date": Calendar.date_of(day), "money": 498, "loan": 0, "book": [], "orders": [], "invoices": [], "stop": {}, "stops": [],
			"fibre": {"state": "installed", "plan": "villa", "next_plan": "", "plan_day": -1, "install_day": 14}, "customers": {}}


func _order(item: String, day: int) -> Dictionary:
	return {"id": 1, "item": item, "name": item, "state": "ordered", "arrive_day": day, "price": 100}


func _notes(firm: Dictionary, day: int) -> String:
	return "; ".join(Calendar.notes_of(firm).get(day, PackedStringArray()) as PackedStringArray)


## What is written on which day.
func _words() -> void:
	var firm: Dictionary = _firm(70)
	for pair: Array in [[["network"], "new switch + router"], [["mem2"], "memory in"], [["disk146"], "disks in"],
			[["mem2", "disk146"], "memory + disks in"], [["move"], "server on shelf"], [["move", "mem2"], "memory in, server on shelf"]]:
		firm["stop"] = {"what": pair[0], "when": "tonight", "told": true}
		_check(_notes(firm, 70) == pair[1] and _notes(firm, 71) == "", "a stop tonight is written on today, for what it is: %s (got '%s' and '%s')" % [pair[1], _notes(firm, 70), _notes(firm, 71)])
	firm["stop"] = {}
	firm["orders"] = [_order("s24v", 71), _order("r8", 71), _order("disk146", 72), _order("shelf", 73)]
	_check(_notes(firm, 71) == "switch + router come", "two boxes on one day are one note (got '%s')" % _notes(firm, 71))
	_check(_notes(firm, 72) == "disks come" and _notes(firm, 73) == "shelf comes", "one thing comes, two disks come")
	firm["orders"] = [_order("s24v", 71), _order("r8", 71), _order("shelf", 71)]
	_check(_notes(firm, 71) == "3 parcels come", "many things on one day are counted")
	firm["orders"] = []
	firm["customers"] = {"zeb": {"state": "none", "ask_day": 75, "wish_day": -1}, "micke": {"state": "paid", "ask_day": -1, "wish_day": 76}}
	firm["net"] = {"state": "none", "day": 74}
	firm["move"] = {"state": "none", "day": 77}
	firm["next"] = {"day": 74, "text": "Zeb may write again"}
	_check(range(71, 90).all(func(day: int) -> bool: return _notes(firm, day) == ""), "nobody writes down who might write")
	firm["invoices"] = [{"customer": "gittan", "due_day": 71, "paid_day": -1}, {"customer": "micke", "due_day": 71, "paid_day": -1}, {"customer": "zeb", "due_day": 80, "paid_day": 78}]
	_check(_notes(firm, 71) == "Gittan + Micke pay" and _notes(firm, 78) == "Zeb pays" and _notes(firm, 80) == "", "who pays stands on the day it was promised or paid")


## Every word inside its own square, clear of the number and of the other words.
func _check_page(sheet: Control, label: String) -> void:
	var page: Control = sheet.get("_page") as Control
	var hand: Font = Paper.hand_font()
	var bills: int = 0
	for day: int in range(1, int(page.get("last_day")) + 1):
		var cell: Rect2 = page.call("cell_of", day)
		var taken: Array[Rect2] = [Rect2(cell.position + Vector2(9, 8), Vector2(30, 20))]
		for line: Dictionary in page.call("lines_of", day) as Array[Dictionary]:
			var rect: Rect2 = line["rect"]
			_check(cell.grow(-2.0).encloses(rect), "%s: '%s' stays inside day %d (%s in %s)" % [label, line["text"], day, rect, cell])
			_check(is_equal_approx(rect.size.x, hand.get_string_size(str(line["text"]), HORIZONTAL_ALIGNMENT_LEFT, -1, int(line["size"])).x) and int(line["size"]) >= 17,
					"%s: '%s' is measured as it is drawn, and large enough" % [label, line["text"]])
			_check(not taken.any(func(other: Rect2) -> bool: return other.intersects(rect)), "%s: '%s' covers nothing on day %d" % [label, line["text"], day])
			taken.append(rect)
			bills += int(line["text"] == "month's")
			_check(day != 25 or cell.has_point(rect.position), "day 25")
	# The firm began on 28 January, so there is nothing to add up on the 25th of that month.
	var is_first: bool = label.contains("day 0")
	_check(bills == int(not is_first) and (page.call("lines_of", 25) as Array).is_empty() == is_first, "%s: the 25th is marked once, from February on" % label)
	_check_fits(sheet, label)


func _check_fits(sheet: Control, label: String) -> void:
	var paper: Rect2 = (sheet.get("_paper") as Control).get_global_rect()
	_check(Rect2(Vector2.ZERO, _holder.size).encloses(paper), "%s: the paper is on the screen (%s of %s)" % [label, paper, _holder.size])
	for raw: Node in sheet.find_children("*", "Label", true, false):
		var text := raw as Label
		if text.is_visible_in_tree() and text.text != "" and not (sheet is CashbookSheet):
			_check(paper.encloses(text.get_global_rect()), "%s: '%s' is on the paper" % [label, text.text])


func _calendar() -> void:
	var sheet: CalendarSheet = Calendar.new()
	_holder.add_child(sheet)
	# As much as can fall on one day: pay day, a delivery, two payments, and a stop the same night.
	var firm: Dictionary = _firm(57)
	firm["orders"] = [_order("mem2", 57), _order("disk146", 57), _order("s24v", 60), _order("r8", 60), _order("shelf", 61)]
	firm["invoices"] = [{"customer": "ingegerd", "due_day": 60, "paid_day": -1}, {"customer": "gittan", "due_day": 65, "paid_day": -1}, {"customer": "tomas", "due_day": 49, "paid_day": 49}]
	firm["stop"] = {"what": ["mem2", "disk146"], "when": "tonight", "told": true}
	firm["rest"] = {"day": 60, "text": "Friday 28 March", "known": true}
	sheet.show_days(firm)
	await _settle()
	_check_page(sheet, "a full March")
	_check(_says(sheet, "Wednesday 2 April: Gittan pays"), "a day in the next month is written under the page")
	_check(_says(sheet, "Jocke, tonight after 23:00: the memory and the new disks go in."), "the stop in full")
	await _shot("calendar_march_full")
	# Three things on one day that is not pay day, and longer than there is room for.
	firm = _firm(64)
	firm["stop"] = {"what": ["move"], "when": "tonight", "told": true}
	firm["orders"] = [_order("s24v", 70), _order("r8", 70), _order("mem2", 70), _order("disk146", 70)]
	firm["invoices"] = [{"customer": "ingegerd", "due_day": 70, "paid_day": -1}, {"customer": "gittan", "due_day": 70, "paid_day": -1}]
	firm["rest"] = {"day": 88, "text": "Friday 25 April", "known": true}
	sheet.show_days(firm)
	await _settle()
	_check_page(sheet, "a full April")
	_check(_says(sheet, "Monday 7 April: Ingegerd + Gittan pay"), "what has no room on its day is written under the page")
	await _shot("calendar_april_full")
	# The night of the changed switch and router, the month before the bills.
	firm = _firm(44)
	firm["orders"] = [_order("s24v", 44), _order("r8", 44)]
	firm["stop"] = {"what": ["network"], "when": "tonight", "told": true}
	sheet.show_days(firm)
	await _settle()
	_check_page(sheet, "the network's night")
	_check(_says(sheet, "Jocke, tonight after 23:00: the new switch and router go in."), "a stop for the network says so")
	await _shot("calendar_network")
	# Seen from one month, home until the 25th of the next: the page and the button say the same.
	firm = _firm(58)
	firm["rest"] = {"day": 88, "text": "Friday 25 April", "known": true}
	sheet.show_days(firm)
	await _settle()
	_check(_says(sheet, "Friday 25 April: add up the month"), "the next page's 25th is written under this one when that is where home leads")
	firm["rest"]["known"] = false
	sheet.show_days(firm)
	_check(not _says(sheet, "Friday 25 April"), "but not when nobody has told the player that day")
	# A job that can be done tonight: tomorrow is the first button, and going further the second.
	firm = _firm(120)
	firm["rest"] = {"day": 149, "text": "Wednesday 25 June", "known": true, "idle": false, "waits": true, "soon": 121, "soon_text": "Wednesday 28 May"}
	firm["to_do"] = "connect the new room"
	sheet.show_days(firm)
	await _settle()
	_check_page(sheet, "a job waits")
	_check(_says(sheet, "There is still something to do tonight: connect the new room."), "the page says what waits")
	for entry: Array in [[1019, "today"], [1020, "tonight"]]:
		firm["clock"] = entry[0]
		firm["to_do"] = "Choose what to do today"
		sheet.show_days(firm)
		_check(_says(sheet, "There is still something to do %s: Choose what to do." % entry[1]), "and it is %s at minute %d" % [entry[1], entry[0]])
	# What waits in another place is a sentence of its own, and stands there once.
	firm.merge({"to_do": "There is still something to do in the garage: read the month's page.", "to_do_said": true}, true)
	sheet.show_days(firm)
	_check(_says(sheet, "There is still something to do in the garage: read the month's page.") and not _says(sheet, "tonight: There is"), "one lead-in is enough")
	firm["to_do_said"] = false
	firm["to_do"] = "connect the new room"
	sheet.show_days(firm)
	await _settle()
	var near: Button = sheet.get("_tomorrow") as Button
	var far: Button = sheet.get("_go_home") as Button
	_check(near.text == "Go home until tomorrow" and near.get_index() < far.get_index() and near.size.y > far.size.y, "tomorrow is the big one, and first")
	_check((near.get_node("Mark") as Control).visible and not (far.get_node("Mark") as Control).visible, "and has the tick")
	_check(far.is_visible_in_tree() and far.text == "Go home until Wednesday 25 June", "further is still possible: " + far.text)
	await _shot("calendar_job_waits")
	# Nothing to do tonight: the short way goes to the next evening with something in it.
	firm["rest"].merge({"idle": true, "waits": false, "passes": true, "why": "the month is added up", "soon": 126, "soon_text": "Monday 2 June"}, true)
	sheet.show_days(firm)
	await _settle()
	_check_page(sheet, "two ways home with a date")
	_check(near.is_visible_in_tree() and near.text == "Only until Monday 2 June" and far.get_index() < near.get_index(), "the short way says until when: " + near.text)
	await _shot("calendar_two_dates")
	firm["rest"]["soon_text"] = ""
	sheet.show_days(firm)
	_check(near.text == "Only until something happens before that", "and not the day when nobody has told it")
	firm["rest"]["soon"] = -1
	sheet.show_days(firm)
	_check(not near.is_visible_in_tree(), "one way home when nothing comes before that")
	firm["unread"] = true
	sheet.show_days(firm)
	_check(near.is_visible_in_tree() and near.text == "Only until tomorrow", "an unread mail is something for tomorrow")
	await _night(sheet)
	for day: int in range(0, 700, 28):
		sheet.show_days(_firm(day))
		await process_frame
		_check_page(sheet, "an empty page, day %d" % day)
	sheet.queue_free()


## Woken by the power cut: the date is the one after midnight.
func _night(sheet: CalendarSheet) -> void:
	var host := GameHost.new()
	_check(host.load_save(JSON.parse_string(FileAccess.get_file_as_string("res://tests/saves/v4_month_done.json")) as Dictionary), "the evening before the night loads")
	host.submit(EndDayCommand.new())
	var firm: Dictionary = host.get_state()["firm"]
	_check(str(firm["night"]["state"]) == "on", "it is the night")
	sheet.show_days(firm)
	await _settle()
	var date: Dictionary = firm["night"]["date"]
	_check(_says(sheet, "It is the small hours of %s." % date["text"]) and not _says(sheet, "Today is"), "at night it says which night it is")
	_check(int(sheet.get("_page").get("today")) == int(date["day"]), "and the ring is round the new date")
	_check((sheet.get("_go_home") as Button).text == "Go home and sleep" and not (sheet.get("_tomorrow") as Button).visible, "there is one way home, to bed")
	_check_page(sheet, "the calendar at night")
	await _shot("calendar_night")


func _says(sheet: Node, part: String) -> bool:
	return sheet.find_children("*", "Label", true, false).any(func(node: Node) -> bool: return (node as Label).is_visible_in_tree() and (node as Label).text.contains(part))


func _check_book(sheet: CashbookSheet, firm: Dictionary, label: String) -> void:
	var hand: Font = Paper.hand_font()
	var read: PackedStringArray = PackedStringArray()
	for row: Node in (sheet.get("_ledger") as Node).get_children():
		for index: int in row.get_child_count():
			var cell := row.get_child(index).get_child(0) as Label
			_check(hand.get_string_size(cell.text, HORIZONTAL_ALIGNMENT_LEFT, -1, Paper.SIZE_HAND_SMALL).x <= cell.size.x, "%s: '%s' has the room it needs (%s)" % [label, cell.text, cell.size.x])
			_check(cell.text_overrun_behavior == TextServer.OVERRUN_NO_TRIMMING and not cell.text.contains("..."), "%s: nothing ends in dots" % label)
			if index == 1:
				read.append(cell.text.strip_edges())
	var whole: PackedStringArray = PackedStringArray()
	for line: Variant in firm["book"] as Array:
		whole.append(str((line as Dictionary)["text"]))
	_check(" ".join(read) == " ".join(whole), "%s: every word of every line is there" % label)
	_check_fits(sheet, label)


func _cash_book() -> void:
	var sheet: CashbookSheet = Cash.new()
	_holder.add_child(sheet)
	var firm: Dictionary = _firm(240)
	firm["book"] = [{"day": 0, "text": "In the account at the start", "amount": 8000, "balance": 8000}]
	for text: String in ["Gästrike Stadsnät, change of plan to Företag", "Gästrike Stadsnät, Företag for September", "Gästrike Stadsnät, second address for September",
			"Electricity for the server, September", "Gittan Lindqvist, first invoice, no. 2"]:
		(firm["book"] as Array).append({"day": 240, "text": text, "amount": -12495, "balance": 112495})
	sheet.show_book(firm)
	await _settle()
	_check_book(sheet, firm, "cash book")
	_check((sheet.get("_ledger") as Node).get_child_count() == 6, "with no loan every line has room for itself")
	firm["loan"] = 1500
	sheet.show_book(firm)
	await _settle()
	_check_book(sheet, firm, "cash book with a loan")
	_holder.size.x = NARROW
	await _settle()
	_check_book(sheet, firm, "cash book with a loan on a narrow screen")
	_check((sheet.get("_ledger") as Node).get_child_count() > 6, "a long line goes on under itself there")
	await _screen(SIZES[0])
	await _settle()
	_check_book(sheet, firm, "and back on the wide one")
	await _shot("cashbook_loan")
	sheet.queue_free()


func _leaflet() -> void:
	var sheet: IspSheet = Isp.new()
	_holder.add_child(sheet)
	var host := GameHost.new()
	sheet.show_offer(_isp, host.get_state()["firm"])
	await _settle()
	var focus: Callable = func() -> Control: return _view.gui_get_focus_owner()
	_check(focus.call() == sheet.get("_close_button"), "the leaflet opens with no plan pointed at")
	await _shot("leaflet_new")
	var box: Callable = func(plan: String) -> Button:
		for node: Node in (sheet.get("_boxes") as Node).get_children():
			if str(node.get_meta("plan")) == plan:
				return node as Button
		return null
	var frame := (box.call("bas") as Button).get_theme_stylebox("focus") as StyleBoxFlat
	_check(frame.border_width_top == 0 and frame.border_width_left == 0 and frame.border_width_right == 0 and frame.border_width_bottom > 0, "the keyboard is a line under a plan, not a frame round it")
	(box.call("foretag") as Button).grab_focus()
	(box.call("foretag") as Button).button_pressed = true
	await _shot("leaflet_ticked")
	sheet.show_offer(_isp, host.get_state()["firm"])
	await process_frame
	_check(focus.call() == box.call("foretag") and (box.call("foretag") as Button).button_pressed, "printed again, the keyboard and the tick are still at Företag")
	_check(host.submit(OrderFibreCommand.new("villa"))["ok"], "ordered")
	sheet.show_offer(_isp, host.get_state()["firm"])
	await _settle()
	_check(_says(sheet, "Posted") and not _says(sheet, "11 February"), "just posted, and nobody has rung about the date yet")
	sheet.close_sheet()
	await _settle()
	sheet.show_offer(_isp, host.get_state()["firm"])
	sheet.open_sheet()
	await _settle()
	_check(_says(sheet, "Installer comes Monday 11 February"), "opened again, the date stands there")
	_check_fits(sheet, "leaflet, posted")
	while str(host.get_state()["firm"]["fibre"]["state"]) == "ordered":
		host.submit(EndDayCommand.new(int(host.get_state()["firm"]["day"]) + 1))
	sheet.show_offer(_isp, host.get_state()["firm"])
	await _settle()
	(box.call("foretag") as Button).grab_focus()
	(box.call("foretag") as Button).button_pressed = true
	_check(host.submit(ChangePlanCommand.new("foretag"))["ok"], "changed")
	sheet.show_offer(_isp, host.get_state()["firm"])
	await _settle()
	_check(_says(sheet, "Ordered: Företag from tomorrow, Tuesday 12 February. Until then we have Villa."), "a change says it is ordered and from which date")
	_check(focus.call() == box.call("foretag"), "and the keyboard stays")
	_check_fits(sheet, "leaflet, changed")
	await _shot("leaflet_changed")
	_check(Calendar.notes_of(host.get_state()["firm"]).get(15, PackedStringArray()) == PackedStringArray(["Företag starts"]), "the calendar has it on the same day")
	sheet.queue_free()


## Every step of a finished game, one save each.
func _all_saves() -> void:
	var calendar: CalendarSheet = Calendar.new()
	var cash: CashbookSheet = Cash.new()
	var leaflet: IspSheet = Isp.new()
	for sheet: Control in [calendar, cash, leaflet]:
		_holder.add_child(sheet)
	for file: String in DirAccess.get_files_at(_saves):
		if not file.ends_with(".json"):
			continue
		var host := GameHost.new()
		if not host.load_save(JSON.parse_string(FileAccess.get_file_as_string(_saves.path_join(file))) as Dictionary):
			_check(false, "%s loads" % file)
			continue
		var state: Dictionary = host.get_state()
		var firm: Dictionary = state["firm"]
		var shoot: bool = file.get_basename() in ["026_gittan_invoice", "043_net_order", "055_full_order", "058_ingegerd_invoice", "065_late_read", "088_chapter_end"]
		for sheet: Sheet in [calendar, cash, leaflet]:
			for other: Sheet in [calendar, cash, leaflet]:
				if other != sheet:
					other.visible = false
			match sheet:
				calendar:
					calendar.show_days(firm)
				cash:
					cash.show_book(firm)
				leaflet:
					leaflet.show_offer(_isp, firm)
			for i: int in 4:
				await process_frame
			if shoot:
				await _settle()
				await _shot("%s_%s" % [["calendar", "cashbook", "leaflet"][[calendar, cash, leaflet].find(sheet)], file.get_basename()])
		calendar.visible = true
		_check_page(calendar, file)
		_check_book(cash, firm, file)
		# The page never has work on a day before the one going home leads to.
		var rest: Dictionary = firm["rest"]
		var notes: Dictionary = Calendar.notes_of(firm)
		if bool(rest["idle"]):
			for day: int in notes:
				_check(day <= int(firm["day"]) or day >= int(rest["day"]) or Array(notes[day] as PackedStringArray).all(func(note: String) -> bool: return note.contains("pay")),
						"%s: nothing to do before %s, but day %d says %s" % [file, rest["text"], day, notes[day]])
	for sheet: Control in [calendar, cash, leaflet]:
		sheet.queue_free()
