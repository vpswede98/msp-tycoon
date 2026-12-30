extends "res://tests/screen_test.gd"
## Smoke test for the screens of the first customer that are PC or paper: the Server
## window and the task bar, the buttons under a mail, the advert, the firm's registration
## and the invoice. Every control is used with the mouse and the keys.
##
##   godot --path . --script res://tests/ui_smoke_pc.gd
##   godot --path . --script res://tests/ui_smoke_pc.gd -- shots=C:/some/folder
##
## Prints UI_SMOKE_PC_OK and exits 0, or lists what failed and exits 1. With shots= it
## also saves pictures at 1920x1080, 3440x1440 and 3840x2160.

const Screen := preload("res://ui/pc_screen/pc_screen.gd")
const Advert := preload("res://ui/sheets/advert_sheet.gd")
const FirmName := preload("res://ui/sheets/firm_name_sheet.gd")
const Invoice := preload("res://ui/sheets/invoice_sheet.gd")
const Shop := preload("res://ui/sheets/shop_sheet.gd")
const Stop := preload("res://ui/sheets/stop_sheet.gd")
const Month := preload("res://ui/sheets/month_sheet.gd")
const Isp := preload("res://ui/sheets/isp_sheet.gd")
const Calendar := preload("res://ui/sheets/calendar_sheet.gd")
const Paper := preload("res://ui/paper_theme.gd")

const LONG_NAME := "WWWWWWWWWWWWWWWWWWWW"

var _failures: PackedStringArray = PackedStringArray()
var _checks: int = 0
var _shots: String = ""
var _view: SubViewport
var _holder: Control
var _words: Dictionary = {}


func _initialize() -> void:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("shots="):
			_shots = argument.trim_prefix("shots=")
	_run.call_deferred()


func _run() -> void:
	_words = _json("server").get("words", {}) as Dictionary
	_view = SubViewport.new()
	_view.size = Vector2i(1920, 1080)
	_view.disable_3d = true
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(_view)
	var back := ColorRect.new()
	back.color = Color("3a3f44")
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	_view.add_child(back)
	_holder = Control.new()
	_holder.set_anchors_preset(Control.PRESET_FULL_RECT)
	_view.add_child(_holder)
	await _frames(2)
	_data_files()
	await _advert_sheet()
	await _shop_sheet()
	await _firm_name_sheet()
	await _invoice_sheet()
	await _invoice_copies()
	await _invoice_note()
	await _stop_sheet()
	await _month_sheet()
	await _extra_address()
	await _shop_parts()
	await _calendar_stop()
	await _calendar_rest()
	await _mail_actions()
	await _mail_unread()
	await _mail_in_use()
	await _mail_answer()
	await _mail_eva()
	await _mail_order()
	await _mail_opens_at_newest()
	await _mail_keeps_the_newest()
	await _mail_why_moves_nothing()
	await _server_remembered()
	await _server_customers()
	await _server_window()
	await _server_tag()
	await _server_copy()
	_view.queue_free()
	await _frames(3)
	print("%d checks, %d failed." % [_checks, _failures.size()])
	for failure: String in _failures:
		print("  FAILED: " + failure)
	if _failures.is_empty():
		print("UI_SMOKE_PC_OK")
	quit(0 if _failures.is_empty() else 1)


# ---------------------------------------------------------------------------
# Data

func _data_files() -> void:
	var names: Dictionary = _json("firm_names")
	var limits: Dictionary = _json("balance").get("firm_name", {}) as Dictionary
	var words: Dictionary = names["words"] as Dictionary
	_check(int(words["min"]) == int(limits.get("min", 2)) and int(words["max"]) == int(limits.get("max", 24)), "the form has as many boxes as a name may have characters")
	var longest: int = 0
	for one: Variant in names["first"] as Array:
		for other: Variant in names["second"] as Array:
			longest = maxi(longest, ("%s %s" % [one, other]).length())
	_check(longest <= 24, "every pair of words fits the form (longest %d)" % longest)
	for item: Variant in _json("shop")["items"] as Array:
		if str((item as Dictionary)["id"]) == "t140":
			_check(int((item as Dictionary)["price"]) == int((((_json("advert")["ads"] as Dictionary)["server"]) as Dictionary)["price"]), "the price in the ad is the price that is paid")


# ---------------------------------------------------------------------------
# Advert and price list

func _advert_sheet() -> void:
	var sheet: AdvertSheet = Advert.new()
	_holder.add_child(sheet)
	var bought: Array[int] = [0]
	sheet.buy_requested.connect(func() -> void: bought[0] += 1)
	var advert: Dictionary = _json("advert")
	var firm: Dictionary = _firm(16)
	sheet.show_advert(advert, firm)
	await _settle()
	_check(sheet.is_open and _label_with(sheet, "1\u00a0800\u00a0kr") != null and _label_with(sheet, "070-174 06 88") != null, "the ad has its price and its number")
	var call: PhoneCall = sheet.get("_call") as PhoneCall
	await _press(_button(sheet, "Call about the server"))
	await create_timer(0.8).timeout
	await _press(_button(sheet, "Hang up"))
	_check(bought[0] == 0 and not call.is_on(), "hanging up while it rings buys nothing")
	await create_timer(0.8).timeout
	call.pace = 0.02
	await _press(_button(sheet, "Call about the server"))
	await _until_answers(call)
	await _shot("advert_call")
	await _press(call.get("_choices").get_child(0) as Button)
	await _until_answers(call)
	_check((call.get("_choices") as Node).get_child_count() == 3 and bought[0] == 0, "a question is answered, buys nothing and is not offered again")
	await _shot("advert_call_answer")
	await _press((call.get("_choices") as Node).get_child(2) as Button)
	await create_timer(1.5).timeout
	_check(bought[0] == 0 and not call.is_on(), "not now ends the call and buys nothing")
	await _press(_button(sheet, "Call about the server"))
	await _until_answers(call)
	_inside(sheet, "advert call")
	await _press((call.get("_choices") as Node).get_child(1) as Button)
	_check(bought[0] == 1, "saying yes buys it, once")
	sheet.show_result({"ok": false, "text": "You have already bought the Bergfors G140."})
	await _settle()
	_check(_label_with(sheet, "already bought") != null, "a refusal is shown")
	_inside(sheet, "advert")
	await _shot("advert_open")
	firm["orders"] = [{"id": 3, "item": "t140", "state": "ordered", "arrive_day": 17}]
	sheet.show_advert(advert, firm)
	sheet.show_result({"ok": true, "text": ""})
	await _settle()
	_check(not _button(sheet, "Call about the server").visible and _label_with(sheet, "bought. comes Thursday 14 February") != null, "once bought: no button, and the day it comes")
	_check(_label_with(sheet, "already bought") == null, "the old refusal is gone")
	await _shot("advert_bought")
	((firm["orders"] as Array)[0] as Dictionary)["state"] = "placed"
	sheet.show_advert(advert, firm)
	await _settle()
	_check(_label_with(sheet, "came Thursday 14 February") != null, "after it came the page says when")
	await _close(sheet)


func _until_answers(call: PhoneCall) -> void:
	for i: int in 400:
		if call.first_choice() != null:
			break
		await process_frame
	await _settle()


func _shop_sheet() -> void:
	var sheet: ShopSheet = Shop.new()
	_holder.add_child(sheet)
	var shop: Dictionary = _json("shop")
	var firm: Dictionary = _firm(16)
	firm["orders"] = [{"id": 3, "item": "t140", "name": "Bergfors G140", "state": "placed", "arrive_day": 17}]
	firm["price_list"] = ["r5", "r5g", "s8"]
	sheet.show_list(shop, firm)
	await _settle()
	_check(_label_with(sheet, "Tallnet R5G") != null and _label_with(sheet, "Bergfors") == null, "the shop's list does not have the server from the advert")
	await _close(sheet)


# ---------------------------------------------------------------------------
# The firm's name

func _firm_name_sheet() -> void:
	var sheet: FirmNameSheet = FirmName.new()
	_holder.add_child(sheet)
	var chosen: Array[String] = []
	sheet.name_chosen.connect(func(name_text: String) -> void: chosen.append(name_text))
	sheet.show_form(_json("firm_names"), "")
	await _settle()
	var boxes: LineEdit = sheet.get("_boxes") as LineEdit
	_check(boxes.has_focus() and boxes.text == "" and _label_with(sheet, "0 of 24") != null, "the form opens with the cursor in empty boxes")
	await _shot("firm_name_empty")
	await _press(_button(sheet, "Write it in"))
	_check(chosen.is_empty() and _label_with(sheet, "at least 2 characters") != null, "an empty name is refused beside the boxes")
	await _type("7 8")
	await _press(_button(sheet, "Write it in"))
	_check(chosen.is_empty() and _label_with(sheet, "at least one letter") != null, "a name without a letter is refused")
	boxes.call("write", "")
	await _type("Åsas Nät & Kök")
	_check(boxes.text == "Åsas Nät & Kök" and _label_with(sheet, "14 of 24") != null, "å, ä, ö and & go in the boxes (got '%s')" % boxes.text)
	await _type("!")
	_check(boxes.text == "Åsas Nät & Kök" and _label_with(sheet, "! does not go in a box") != null, "a sign that is not allowed stays out and the form says so")
	await _type(" 12345678901")
	_check(boxes.text.length() == 24 and _label_with(sheet, "last box") != null, "typing stops at the last box and says so (got '%s')" % boxes.text)
	_check(boxes.caret_column == 24, "the cursor stays after the last character")
	await _click(boxes.global_position + Vector2(float(boxes.call("_step")) * 4.5, 20))
	_check(boxes.caret_column == 4, "a click puts the cursor at that box (got %d)" % boxes.caret_column)
	await _type("X")
	_check(boxes.text.begins_with("Åsas Nät") and boxes.caret_column == 4, "a key in the middle of a full name changes nothing")
	boxes.call("write", "")
	boxes.insert_text_at_caret("Anderssons allt i data och nätverk i Sandviken")
	boxes.text_changed.emit(boxes.text)
	await _frames(2)
	_check(boxes.text == "Anderssons allt i data o", "a pasted name is cut at the last box (got '%s')" % boxes.text)
	var last: String = boxes.text
	var twice: bool = false
	var seen: Dictionary = {}
	for i: int in 60:
		_button(sheet, "Suggest a name").pressed.emit()
		twice = twice or boxes.text == last
		last = boxes.text
		seen[last] = true
	_check(not twice and seen.size() > 30, "drawing never gives the same name twice in a row (%d different)" % seen.size())
	await _press(_button(sheet, "Suggest a name"))
	last = boxes.text
	await _press(_button(sheet, "Write it in"))
	_check(chosen == [last], "Write it in sends the name")
	await _key(KEY_ENTER)
	_check(chosen.size() == 2, "Enter does the same")
	sheet.show_result({"ok": false, "text": "The name is on an invoice that has been sent, so it stays Cheap IT."})
	await _frames(2)
	_check(_label_with(sheet, "stays Cheap IT") != null, "the host's refusal is shown")
	boxes.call("write", "Second-hand Data Service")
	sheet.call("_show_count")
	sheet.show_result({"ok": true})
	await _settle()
	_check(_label_with(sheet, "Written in: Second-hand Data Service") != null, "a name that was taken is confirmed")
	_inside(sheet, "firm name")
	await _shot("firm_name_full")
	await _close(sheet)


# ---------------------------------------------------------------------------
# Invoice

func _invoice_sheet() -> void:
	var sheet: InvoiceSheet = Invoice.new()
	_holder.add_child(sheet)
	var seen: Array = []
	sheet.send_requested.connect(func(id: String, _note: String) -> void: seen.append("send " + id))
	sheet.note_requested.connect(func(id: String) -> void: seen.append(id))
	var words: Dictionary = _json("invoice")
	var firm: Dictionary = _firm(24)
	sheet.show_invoice(words, firm)
	await _settle()
	_check(_label_with(sheet, "no name yet") != null, "without a name the sender's place says so")
	await _press(_button(sheet, "Post it"))
	sheet.show_result({"ok": false, "text": "An invoice needs a sender. Fill in the firm's name first."})
	await _settle()
	_check(seen == ["send micke"] and _label_with(sheet, "needs a sender") != null, "posting it asks, and a refusal is shown")
	firm["name"] = "Second-hand Data Service"
	sheet.show_invoice(words, firm)
	await _settle()
	_check(_label_with(sheet, "Second-hand Data Service") != null and _label_with(sheet, "2008-02-21") != null and _label_with(sheet, "199\u00a0kr") != null,
			"the invoice has the firm's name, the date and the sum")
	_check(_label_with(sheet, "needs a sender") == null, "the refusal goes when the name is there")
	await _press(_button(sheet, "Reality note"))
	_check(seen.back() == "invoice", "the reality note is asked for by its id")
	_inside(sheet, "invoice")
	await _shot("invoice_before")
	firm["invoices"] = [{"id": 1, "customer": "micke", "amount": 199, "sent_day": 24, "due_day": 25, "paid_day": -1}]
	firm["day"] = 24
	sheet.show_invoice(words, firm)
	await _settle()
	_check(not _button(sheet, "Post it").visible and _label_with(sheet, "KOPIA") != null and _label_with(sheet, "Posted ") != null,
			"after posting it is a copy and says when he pays")
	await _shot("invoice_sent")
	((firm["invoices"] as Array)[0] as Dictionary)["paid_day"] = 25
	firm["day"] = 30
	firm["date"] = {"year": 2008, "month": 2, "day": 27}
	sheet.show_invoice(words, firm)
	await _settle()
	var page: Object = sheet.get("_page") as Object
	var stamped: Array[int] = [0]
	sheet.stamp_requested.connect(func() -> void: stamped[0] += 1)
	_check(str(page.get("stamp")) == "" and _label_with(sheet, "The money came Friday 22 February") != null, "the first payment waits for the stamp")
	await _shot("invoice_to_stamp")
	await _press(_button(sheet, "Stamp it"))
	_check(stamped[0] == 1, "the stamp is asked for once")
	firm["seen"] = {"stamped_1": 30}
	sheet.show_invoice(words, firm)
	await _shot("invoice_stamp_down")
	await create_timer(0.5).timeout
	_check(not _button(sheet, "Stamp it").visible, "and then the button is gone")
	_check(str(page.get("stamp")) == "PAID" and str(page.get("stamp_date")) == "2008-02-22", "once paid it is stamped with the date (got %s)" % page.get("stamp_date"))
	_check(_label_with(sheet, "2008-02-21") != null, "the invoice keeps the date it was sent")
	await _shot("invoice_paid")
	await _close(sheet)


## The firm with everybody on it: all paid but the ones named in `states`.
func _full_firm(day: int, states: Dictionary = {}) -> Dictionary:
	var firm: Dictionary = _firm(day)
	firm["name"] = "Second-hand Data Service"
	firm["date"] = Calendar.date_of(day)
	firm["fibre"] = {"state": "installed", "plan": "foretag", "next_plan": "", "install_day": 14, "fixed": true, "price": 495, "extra": {"state": "active", "day": 40, "ip": "203.0.113.59"}}
	var people: Dictionary = _json("customers")["customers"] as Dictionary
	firm["customers"] = {}
	firm["invoices"] = []
	firm["stop"] = {}
	firm["stops"] = []
	firm["move"] = {"state": "none", "day": -1}
	firm["current"] = ""
	for id: String in people:
		var state: String = str(states.get(id, "paid"))
		var person: Dictionary = people[id] as Dictionary
		firm["customers"][id] = {"state": state, "price": person["price"], "memory": person["memory"], "disk": person["disk"], "doors": person["doors"], "trouble": {}}
		if state in ["asked", "reached", "invoiced"]:
			firm["current"] = id
		if state in ["invoiced", "paid"]:
			var number: int = (firm["invoices"] as Array).size() + 1
			(firm["invoices"] as Array).append({"id": number, "customer": id, "amount": int(person["price"]), "sent_day": 20 + number * 7, "due_day": 22 + number * 7,
					"paid_day": 22 + number * 7 if state == "paid" else -1})
	return firm


func _invoice_copies() -> void:
	var sheet: InvoiceSheet = Invoice.new()
	_holder.add_child(sheet)
	var asked: Array = []
	sheet.send_requested.connect(func(id: String, _note: String) -> void: asked.append(id))
	var words: Dictionary = _json("invoice")
	for id: String in _json("customers")["customers"] as Dictionary:
		var printed: Dictionary = (words["customers"] as Dictionary).get(id, {}) as Dictionary
		_check((printed.get("address", []) as Array).size() >= 3 and str(printed.get("line", "")) != "", "%s has an address and a line on the invoice" % id)
	sheet.show_invoice(words, _full_firm(30, {"micke": "paid", "gittan": "asked", "zeb": "none", "tomas": "none", "ingegerd": "none"}))
	await _settle()
	_check(_label_with(sheet, "KOPIA") != null and _label_with(sheet, "1 of") == null, "while Gittan is only asking there is Micke's copy and nothing to leaf to")
	var firm: Dictionary = _full_firm(55, {"ingegerd": "reached"})
	sheet.show_invoice(words, firm)
	await _settle()
	_check(_label_with(sheet, "Myrtorpets") != null and _label_with(sheet, "5 of 5") != null and _button(sheet, "Post it").visible, "it opens at the one there is to write")
	_inside(sheet, "Ingegerd's invoice")
	await _shot("invoice_ingegerd")
	await _press(_button(sheet, "Post it"))
	await _press(_button(sheet, "Post it"))
	_check(asked == ["ingegerd"], "a double click posts one, and says whose (got %s)" % [asked])
	for name_part: String in ["Hedlunds", "Zeb", "Gittans", "Micke"]:
		await _press(_button(sheet, "Older"))
		await _settle()
		_check(_label_with(sheet, name_part) != null and _label_with(sheet, "KOPIA") != null and not _button(sheet, "Post it").visible, "older: %s's copy" % name_part)
		_inside(sheet, name_part)
		if name_part == "Zeb":
			await _shot("invoice_zeb_copy")
	_check(_button(sheet, "Older").disabled and _button(sheet, "Newer").visible, "at the first there is no older one")
	sheet.show_invoice(words, firm)
	await _settle()
	_check(_label_with(sheet, "1 of 5") != null, "a refresh keeps the copy that is on show")
	firm = _full_firm(55, {"ingegerd": "invoiced"})
	await _press(_button(sheet, "Newer"))
	sheet.show_invoice(words, firm)
	await _settle()
	_check(_label_with(sheet, "2 of 5") != null and _label_with(sheet, "Gittans") != null, "and after a change too")
	await _close(sheet)


# ---------------------------------------------------------------------------
# The planned stop and the month's page

func _stop_sheet() -> void:
	var words: Dictionary = _json("stop")
	var sheet: StopSheet = Stop.new()
	_holder.add_child(sheet)
	var asked: Array = []
	sheet.stop_requested.connect(func(what: Array, when: String, told: bool, _by_hand: bool) -> void: asked.append([what, when, told]))
	sheet.cancel_requested.connect(func() -> void: asked.append("cancel"))
	sheet.note_requested.connect(func(id: String) -> void: asked.append(id))
	var firm: Dictionary = _full_firm(70, {"ingegerd": "asked"})
	var device: Dictionary = _server_device([])
	sheet.show_stop(words, firm, device, ["disk146", "mem2"])
	await _settle()
	_inside(sheet, "the stop note")
	await _shot("stop_open")
	_check(_label_with(sheet, "Off for 3 hours") != null and _label_with(sheet, "Both in one go") != null, "both at once take as long as the longest")
	_check(_label_with(sheet, "1\u00a0024 MB now, 2\u00a0048 MB afterwards") != null and _label_with(sheet, "73 GB now, 146 GB afterwards") != null, "each part says what it gives")
	_check(_label_with(sheet, "Micke, Gittan, Zeb and Tomas") != null and _label_with(sheet, "Per") == null, "the ones who are on it are named, and nobody else")
	await _press(_button(sheet, "Do it"))
	_check(asked.is_empty() and _label_with(sheet, "Now or tonight?") != null, "without a time it asks for one")
	await _gap()
	await _press(_button(sheet, "tonight, after 23:00"))
	_check(_label_with(sheet, "Now or tonight?") == null and _label_with(sheet, "until 02:00") != null and _button(sheet, "Stay until 23:00") != null, "tonight: until when, and the button says they stay")
	await _press(_button(sheet, "tell the customers first"))
	await _settle()
	await _shot("stop_tonight_told")
	await _press(_button(sheet, "Stay until 23:00"))
	await _press(_button(sheet, "Stay until 23:00"))
	_check(asked == [[["mem2", "disk146"], "tonight", true]], "it asks once, with everything (got %s)" % [asked])
	sheet.show_result({"ok": false, "text": "There is already a stop planned for tonight. Call that one off first."})
	sheet.show_stop(words, firm, device, ["mem2", "disk146"])
	_check(_label_with(sheet, "already a stop planned") != null and _button(sheet, "tonight, after 23:00").button_pressed, "a refusal is said, and the note keeps its ticks")
	await _press(_button(sheet, "change both disks, 146 GB"))
	_check(_label_with(sheet, "20 minutes, until 23:20") != null, "only the memory takes twenty minutes")
	await _press(_button(sheet, "put in the memory, 2 x 1 GB"))
	await _gap()
	await _press(_button(sheet, "Stay until 23:00"))
	_check(asked.size() == 1 and _label_with(sheet, "Nothing is ticked") != null, "with nothing ticked it says so")
	await _press(_button(sheet, "Reality note"))
	_check(asked.back() == "upgrade", "it has its note")

	# Planned.
	firm["stop"] = {"what": ["mem2", "disk146"], "when": "tonight", "told": true}
	sheet.show_stop(words, firm, device, [])
	await _settle()
	_inside(sheet, "the planned stop")
	await _shot("stop_planned")
	_check(_label_with(sheet, "They know") != null and not (sheet.get("_go") as Button).visible and not _button(sheet, "tonight, after 23:00").is_visible_in_tree(), "planned: it says who knows, and there is nothing left to choose")
	_check(not _button(sheet, "Not tonight").has_focus(), "Enter does not call it off by itself")
	await _gap()
	await _press(_button(sheet, "Not tonight"))
	await _press(_button(sheet, "Not tonight"))
	_check(asked.count("cancel") == 1, "Not tonight calls it off, once")
	firm["stop"] = {}
	sheet.show_stop(words, firm, device, ["mem2", "disk146"])
	sheet.show_result({"ok": true, "text": "Called off."})
	await _settle()
	_check(not _button(sheet, "now").button_pressed and not _button(sheet, "tonight, after 23:00").button_pressed and _label_with(sheet, "Called off.") != null, "called off: a clean note again")

	# The move, and a firm with nobody on the server.
	sheet.show_stop(words, _full_firm(90), device, ["move"])
	await _press(_button(sheet, "now"))
	await _settle()
	_inside(sheet, "the move")
	await _shot("stop_move")
	_check(_label_with(sheet, "Off for 30 minutes.") != null and _label_with(sheet, "Tomas and Per") != null, "the move takes half an hour, and Per is told for Ingegerd")
	await _gap()
	await _press(_button(sheet, "Do it"))
	_check(asked.back() == [["move"], "now", false], "the move is asked for by its name")
	sheet.show_stop(words, _firm(90).merged({"customers": {}}, true), device, ["mem2"])
	await _frames(2)
	_check(not _button(sheet, "tell the customers first").is_visible_in_tree(), "with nobody on it there is nobody to tell")
	sheet.show_stop(words, firm, device, [])
	await _frames(2)
	_check(_label_with(sheet, "Nothing is waiting") != null and not _button(sheet, "Do it").visible, "with nothing to do it says that")
	await _key(KEY_ESCAPE)
	await _settle()
	_check(not sheet.visible, "Esc puts it away")
	sheet.queue_free()


func _month_sheet() -> void:
	var words: Dictionary = _json("month")
	var sheet: MonthSheet = Month.new()
	_holder.add_child(sheet)
	var asked: Array = []
	sheet.go_on_requested.connect(func() -> void: asked.append("on"))
	var firm: Dictionary = _full_firm(88)
	var lines: Array = [{"text": "Micke, April", "amount": 199}, {"text": "Gittan Lindqvist, April", "amount": 349}, {"text": "Zeb, April", "amount": 149}, {"text": "Tomas Hedlund, April", "amount": 399},
		{"text": "Ingegerd Byström, first invoice, no. 5", "amount": 249}, {"text": "Gästrike Stadsnät, Företag for April", "amount": -495}, {"text": "Gästrike Stadsnät, second address for April", "amount": -60},
		{"text": "Electricity for the server, April", "amount": -180}]
	firm["months"] = [{"day": 88, "month": 4, "in": 1345, "out": 735, "lines": lines}]
	firm["stops"] = [{"day": 71}, {"day": 80}]
	firm["move"] = {"state": "done", "day": 80}
	firm["book"] = [{"day": 57, "text": "Lent by Jocke", "amount": 1500, "balance": 0}, {"day": 57, "text": "Paid back to Jocke", "amount": -500, "balance": 0}]
	firm["loan"] = 1000
	sheet.show_month(words, firm, false)
	await _settle()
	_inside(sheet, "an ordinary month")
	await _shot("month_plain")
	_check(_label_with(sheet, "April 2008") != null and _label_with(sheet, "610\u00a0kr") != null and _label_with(sheet, "Left after the bills") != null, "the month, and what is left of it")
	_check(_label_with(sheet, "Jocke") == null and _label_with(sheet, "by hand") == null, "only the money is on the page")
	_check(not _button(sheet, "Not yet").is_visible_in_tree(), "an ordinary month does not ask")
	await _key(KEY_ESCAPE)
	await _settle()
	_check(not sheet.visible and asked.is_empty(), "Esc closes it and asks for nothing")

	for i: int in 3:
		lines.append({"text": ["Datorhallen, Memory, 2 x 1 GB", "Datorhallen, Two disks, 146 GB", "Datorhallen, Wall shelf"][i], "amount": [-350, -900, -395][i]})
	sheet.show_month(words, firm, true)
	await _settle()
	_check(_label_with(sheet, "1\u00a0645\u00a0kr") != null, "what was bought once is told apart, by its sum")
	await _shot("month_closing_unmarked")
	for i: int in 3:
		(lines[8 + i] as Dictionary)["kind"] = ["once", "once", "jocke"][i]
	for i: int in 4:
		lines.append({"text": "Datorhallen, something with a very long name that goes on", "amount": -249, "kind": "once"})
	(firm["months"] as Array)[0]["in"] = 735
	(firm["months"] as Array)[0]["out"] = 1345
	sheet.show_month(words, firm, true)
	await _settle()
	_inside(sheet, "a full closing month")
	_check(_label_with(sheet, "Short") != null and _label_with(sheet, "Bought, only this once") != null, "a month that lost money says short")
	(firm["months"] as Array)[0]["in"] = 1345
	(firm["months"] as Array)[0]["out"] = 735
	firm["loan"] = 0
	(firm["book"] as Array)[1]["amount"] = -1500
	sheet.show_month(words, firm, true)
	await _settle()
	await _shot("month_closing")
	_check(_label_with(sheet, "Ready to move on?") != null and _button(sheet, "Yes, go home for the night").has_focus() and not _button(sheet, "Close").visible, "closing: it asks, and going on is first")
	await _press(_button(sheet, "Not yet"))
	await _settle()
	_check(asked.is_empty() and not sheet.is_open, "not yet only puts it away")
	sheet.show_month(words, firm, true)
	await _settle()
	await _key(KEY_ESCAPE)
	await _settle()
	_check(asked.is_empty() and not sheet.is_open, "and so does Esc")
	sheet.show_month(words, firm, true)
	await _settle()
	sheet.show_month(words, _firm(27).merged({"customers": {}}, true), true)
	await _settle()
	_check(_label_with(sheet, "Nothing in and nothing out") != null, "an empty month does not claim anything")
	var on: Button = _button(sheet, "Yes, go home for the night")
	await _press(on)
	await _press(on)
	_check(asked == ["on"] and not sheet.is_open, "yes asks for it once")
	sheet.queue_free()


func _extra_address() -> void:
	var sheet: IspSheet = Isp.new()
	_holder.add_child(sheet)
	var asked: Array = []
	sheet.extra_requested.connect(func() -> void: asked.append("extra"))
	sheet.change_requested.connect(func(id: String) -> void: asked.append(id))
	var isp: Dictionary = _json("isp")
	var firm: Dictionary = _full_firm(40, {"gittan": "none", "zeb": "none", "tomas": "none", "ingegerd": "none"})
	(firm["fibre"] as Dictionary)["extra"] = {"state": "none", "day": -1, "ip": ""}
	sheet.show_offer(isp, firm)
	await _settle()
	_check(_label_with(sheet, "One more address") != null and _button(sheet, "Phone it in") != null, "a second address can be had from the day the line is in")
	firm["customers"]["gittan"]["state"] = "asked"
	sheet.show_offer(isp, firm)
	await _settle()
	_inside(sheet, "the leaflet with a second address")
	await _shot("isp_extra")
	await _press(_button(sheet, "Phone it in"))
	await _press(_button(sheet, "Phone it in"))
	_check(asked == ["extra"] and _label_with(sheet, "60\u00a0kr") != null, "the second address is phoned in once")
	sheet.show_result({"ok": false, "text": "Nobody answers at Stadsnät after half past three."})
	_check((sheet.get("_extra_problem") as Label).visible, "a refusal is said beside it")
	await _settle()
	(firm["fibre"] as Dictionary)["extra"] = {"state": "ordered", "day": 41, "ip": ""}
	sheet.show_offer(isp, firm)
	await _settle()
	_check(_label_with(sheet, "ordered, ours from 9 Mar") != null and _button(sheet, "Phone it in") == null and not (sheet.get("_extra_problem") as Label).visible, "ordered: from when")
	(firm["fibre"] as Dictionary)["extra"] = {"state": "active", "day": 41, "ip": "203.0.113.59"}
	sheet.show_offer(isp, firm)
	await _settle()
	_check(_label_with(sheet, "ours: 203.0.113.59") != null, "active: which one it is")
	await _shot("isp_extra_active")
	(firm["fibre"] as Dictionary).merge({"plan": "bas", "fixed": false, "next_plan": "foretag", "extra": {"state": "none"}}, true)
	sheet.show_offer(isp, firm)
	await _settle()
	_inside(sheet, "the fullest leaflet")
	_check(_label_with(sheet, "only with Företag") != null and _button(sheet, "Phone it in") == null, "without a fixed plan it says which one it takes")
	await _shot("isp_extra_other_plan")
	await _close(sheet)


func _shop_parts() -> void:
	var sheet: ShopSheet = Shop.new()
	_holder.add_child(sheet)
	var asked: Array = []
	sheet.order_requested.connect(func(id: String) -> void: asked.append(id))
	var shop: Dictionary = _json("shop")
	var firm: Dictionary = _full_firm(70, {"ingegerd": "none"})
	firm["orders"] = [{"id": 1, "item": "r5", "name": "Tallnet R5", "price": 695, "state": "placed", "arrive_day": 15, "return_until": 29}]
	firm["price_list"] = ["r5", "r5g", "s8"]
	sheet.show_list(shop, firm)
	await _settle()
	_check(_label_with(sheet, "Memory") == null and _label_with(sheet, "Wall shelf") == null, "no parts and no shelf before there is a use for them")
	firm["customers"]["ingegerd"]["state"] = "asked"
	firm["price_list"] = ["r5", "r5g", "s8", "mem2", "disk146"]
	sheet.show_list(shop, firm)
	await _settle()
	_check(_label_with(sheet, "Memory, 2 x 1 GB") != null and _label_with(sheet, "Two disks") != null and _label_with(sheet, "Wall shelf") == null, "the parts when Ingegerd has written")
	_inside(sheet, "the list with parts")
	await _shot("shop_parts")
	(firm["orders"] as Array).append_array([{"id": 2, "item": "mem2", "name": "Memory, 2 x 1 GB", "price": 350, "state": "ordered", "arrive_day": 71, "return_until": 85}])
	sheet.show_list(shop, firm)
	await _settle()
	var order: Array[Node] = sheet.find_children("*", "Button", true, false).filter(func(node: Node) -> bool: return str(node.get_meta("item", "")) == "disk146")
	_check(order.size() == 1, "one part ordered does not stop the other")
	await _press(order[0] as Control)
	await _press(order[0] as Control)
	_check(asked == ["disk146"], "a double click orders one")
	firm["move"] = {"state": "note", "day": 76}
	(firm["orders"] as Array)[1]["state"] = "placed"
	firm["price_list"] = ["r5", "r5g", "s8", "mem2", "disk146", "shelf"]
	(firm["orders"] as Array).append_array([{"id": 3, "item": "disk146", "name": "Two disks, 146 GB", "price": 900, "state": "placed", "arrive_day": 71, "return_until": 85},
		{"id": 4, "item": "shelf", "name": "Wall shelf", "price": 395, "state": "arrived", "arrive_day": 71, "return_until": 85}])
	sheet.show_list(shop, firm)
	await _settle()
	_inside(sheet, "the longest list")
	var back: Array[Node] = sheet.find_children("*", "Button", true, false).filter(func(node: Node) -> bool: return node.get("text") == "Send it back")
	_check(back.size() == 1 and str(back[0].get_meta("item", "")) == "shelf", "what is screwed in does not go back, what is in its box does")
	await _shot("shop_shelf")
	await _close(sheet)


func _calendar_stop() -> void:
	var sheet: CalendarSheet = Calendar.new()
	_holder.add_child(sheet)
	var firm: Dictionary = _full_firm(71)
	firm["next"] = {"day": 72, "text": "there may be something in the post"}
	sheet.show_days(firm)
	await _settle()
	_check(_label_with(sheet, "Tonight") == null, "no stop, no line about it")
	firm["stop"] = {"what": ["mem2", "disk146"], "when": "tonight", "told": true}
	sheet.show_days(firm)
	await _settle()
	_check(_label_with(sheet, "Jocke, tonight after 23:00: the memory and the new disks go in.") != null, "a planned stop is in the calendar")
	_inside(sheet, "the calendar with a stop")
	await _shot("calendar_stop")
	await _close(sheet)


# ---------------------------------------------------------------------------
# Mail

func _mail_unread() -> void:
	var pc: Array = _make_pc()
	var view: SubViewport = pc[0]
	var screen: PcScreen = pc[1]
	await _frames(3)
	var seen: Array = []
	screen.mail_opened.connect(func(id: String) -> void: seen.append(id))
	screen.mail_action.connect(func(_mail: String, action: String) -> void: seen.append(action))
	screen.set_features({"dns": true, "mail": true})
	var mails: Array = []
	for i: int in 12:
		mails.append({"id": "m%d" % i, "from": ["Micke Sandin", "Gittan Lindqvist", "Tomas Hedlund"][i % 3], "subject": ["we got big", "Homepage for the shop", "Backup, price and date"][i % 3],
				"date": "Tue 5 Feb 2008 22:41", "lines": ["Hello.", "I have not touched anything."], "unread": i >= 10})
	(mails[11] as Dictionary)["reply"] = ["Soon."]
	(mails[10] as Dictionary)["actions"] = [{"id": "try", "text": "Ask Tomas to try"}, {"id": "why", "text": "Why?"}, {"id": "point:1", "text": "His name to 203.0.113.58"}, {"id": "point:2", "text": "His name to 203.0.113.59"}]
	screen.set_mail(mails)
	await _frames(3)
	var rows: Control = screen.get("_mail_rows") as Control
	var bold: Font = screen.get("_ui_bold") as Font
	var is_bold: Callable = func(index: int) -> bool: return (rows.get_child(index).get_child(1) as Label).get_theme_font("font") == bold
	_check(int(screen.get("_mail_at")) == 11 and is_bold.call(10) and is_bold.call(11) and not is_bold.call(9) and seen.is_empty(), "twelve mails: the newest unread one is on show, unread ones are bold, and none counts as opened yet")
	var list: ScrollContainer = screen.get("_mail_scroll") as ScrollContainer
	_check(rows.size.y > list.size.y and list.get_global_rect().grow(1).encloses((rows.get_child(11) as Control).get_global_rect()), "the list scrolls to it")
	_check(_label_with(screen, "Mail, 2 unread") != null, "the window says how many are unread")
	for index: int in rows.get_child_count():
		_row_fits(rows.get_child(index) as Control)
	await _pc_shot(view, "mail_unread")
	_check((rows.get_child(10) as Control).has_node("Unread") and not (rows.get_child(9) as Control).has_node("Unread"), "and an unread one has a closed envelope")
	await _click((screen.get("_mail_body") as Control).get_global_rect().get_center(), view)
	await _frames(3)
	_check(seen.is_empty() and not _button(screen, "Reply").visible and (screen.get("_mail_body") as RichTextLabel).text.contains("Click it in the list"), "a new mail is not opened by itself: the pane says how")
	await _press(rows.get_child(11) as Control, view)
	await _frames(3)
	await _press(_button(screen, "Reply"), view)
	_check(seen == ["m11"] and not is_bold.call(11) and not (rows.get_child(11) as Control).has_node("Unread"), "a click on it opens it, once")
	(mails[11] as Dictionary)["unread"] = false
	screen.set_mail(mails)
	await _frames(2)
	_check(_button(screen, "Send") != null and _button(screen, "Send").visible, "marking it as read does not take away the answer being written")
	await _press(_button(screen, "Cancel"), view)
	await _frames(3)
	list.scroll_vertical = 1000
	await _frames(2)
	await _press(rows.get_child(10) as Control, view)
	await _frames(3)
	await _press(rows.get_child(10) as Control, view)
	_check(seen == ["m11", "m10"], "a click opens the next, and a second click does not open it again")
	await create_timer(0.6).timeout  # or the next press counts as the second of a double click
	await _frames(3)
	var pane: Control = screen.get("_mail_pane") as Control
	var body: Control = screen.get("_mail_body") as Control
	var taken: Array[Rect2] = []
	for action: Variant in (mails[10] as Dictionary)["actions"] as Array:
		var button: Button = _button(screen, str((action as Dictionary)["text"]))
		var rect: Rect2 = button.get_rect()
		var wide: float = button.get_theme_font("font").get_string_size(button.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
		_check(Rect2(Vector2.ZERO, pane.size).encloses(rect) and rect.position.y >= body.get_rect().end.y and wide + 8.0 <= rect.size.x and not taken.any(func(other: Rect2) -> bool: return other.intersects(rect)),
				"'%s' has its own room under the mail" % button.text)
		taken.append(rect)
		await _press(button, view)
	_check(seen.slice(2) == ["try", "why", "point:1", "point:2"] and body.size.y >= 100.0, "all four work, and the mail can still be read (%d high): %s" % [body.size.y, seen])
	await _pc_shot(view, "mail_four_actions")
	view.queue_free()


## Mail is tall while it is in use and a strip under the other two when it is not.
func _mail_in_use() -> void:
	var pc: Array = _make_pc()
	var view: SubViewport = pc[0]
	var screen: PcScreen = pc[1]
	await _frames(3)
	var seen: Array = []
	screen.mail_action.connect(func(_mail: String, action: String) -> void: seen.append(action))
	screen.why_requested.connect(func() -> void: seen.append("trace"))
	screen.set_config("192.168.1.10", "255.255.255.0", "192.168.1.1", true, "198.51.100.53")
	screen.set_features({"dns": true, "mail": true})
	var letters: Dictionary = _json("letters")
	var mails: Array = []
	for pair: Array in [["micke", "trouble"], ["micke", "minded"], ["micke", "more"], ["gittan", "ask"], ["zeb", "ask"], ["zeb", "trouble"], ["ingegerd", "letter"], ["ingegerd", "ask"], ["tomas", "ask"]]:
		var letter: Dictionary = (letters[pair[0]] as Dictionary)[pair[1]] as Dictionary
		mails.append({"id": "m%d" % mails.size(), "from": str((letters[pair[0]] as Dictionary).get("from", pair[0])), "subject": str(letter.get("subject", "")),
				"date": "Sat 23 Feb 18:12", "lines": letter["lines"]})
	(mails[8] as Dictionary)["actions"] = [{"id": "try", "text": "Ask Tomas to try"}, {"id": "why", "text": "Why?"}, {"id": "point:1", "text": "His name to 203.0.113.58"}, {"id": "point:2", "text": "His name to 203.0.113.59"}]
	(mails[2] as Dictionary)["reply"] = letters["tomas"]["ask"]["lines"]
	(mails[2] as Dictionary)["actions"] = [{"id": "try", "text": "Ask Micke to try"}]
	screen.set_mail(mails)
	await _frames(3)
	var windows: Dictionary = screen.get("_windows") as Dictionary
	var mail: Control = windows["mail"] as Control
	var body: RichTextLabel = screen.get("_mail_body") as RichTextLabel
	var rows: Control = screen.get("_mail_rows") as Control
	var list: Control = screen.get("_mail_list") as Control
	var input: LineEdit = screen.get("_input") as LineEdit
	var fields: Dictionary = screen.get("_fields") as Dictionary
	var output: Control = screen.get("_output") as Control
	var strip: Rect2 = mail.get_rect()
	_check(not strip.intersects((windows["console"] as Control).get_rect()) and not strip.intersects((windows["settings"] as Control).get_rect()), "while it is not in use Mail covers nothing")

	# A double click on a row of the strip: the list moves after the first half of it.
	var row_at: Vector2 = (rows.get_child(7) as Control).get_global_rect().get_center()
	await _click(row_at, view)
	await _click(row_at, view)
	_check(int(screen.get("_mail_at")) == 7 and mail.size.y > strip.size.y + 200.0 and mail.get_rect().end == strip.end, "a double click opens the mail it began on, and the window has grown upwards")
	await _gap()
	await _press(rows.get_child(8) as Control, view)
	await _frames(3)
	var line_height: float = body.get_line_offset(1) - body.get_line_offset(0)
	_check(body.size.y >= line_height * 12.0, "twelve lines can be read above four buttons (%.1f lines)" % (body.size.y / line_height))
	_check(rows.size.y <= (screen.get("_mail_scroll") as Control).size.y, "nine mails are in the list without scrolling")
	_check((screen.get("_mail_actions") as Array).size() == 4 and Rect2(Vector2.ZERO, (screen.get("_mail_pane") as Control).size).encloses(((screen.get("_mail_actions") as Array)[3] as Control).get_rect()), "the buttons are inside the pane")
	await _pc_shot(view, "mail_long")
	for index: int in mails.size():
		await _press(rows.get_child(index) as Control, view)
		await _frames(2)
		if _shots != "":
			print("  mail %d: %.1f lines, room for %.1f" % [index, body.get_content_height() / line_height, body.size.y / line_height])

	# An answer.
	await _press(rows.get_child(2) as Control, view)
	await _press(_button(screen, "Reply"), view)
	await _frames(2)
	_check(_button(screen, "Send").visible and body.size.y >= line_height * 12.0, "an answer has the same room")
	await _pc_shot(view, "mail_answer")

	# What is above it can be clicked where it is, and comes back whole.
	for key: String in ["settings", "console"]:
		_check((screen.get("_bars") as Dictionary)[key].get_global_rect().end.y < mail.position.y, "the title of %s stays in sight" % key)
	for key: String in fields:
		_check((fields[key] as Control).get_global_rect().end.y <= mail.position.y, "the field %s is not covered" % key)
		await _press(fields[key] as Control, view)
		_check((fields[key] as Control).has_focus() and mail.get_rect() == strip and str(screen.get("_active")) == "settings", "a click on %s goes to it, and Mail is a strip again" % key)
		if key == "ip":
			await _pc_shot(view, "mail_then_settings")
		await _click(body.get_global_rect().get_center(), view)
		_check(mail.position.y < strip.position.y and not (fields[key] as Control).has_focus(), "and a click on the letter makes it tall")
	_check(_button(screen, "Send").visible, "the answer is still open after all that")
	_check(output.get_global_rect().get_center().y < mail.position.y, "the middle of the prompt is not covered")
	await _click(output.get_global_rect().get_center(), view)
	await _type("ping 192.168.1.1", view)
	_check(input.has_focus() and input.text == "ping 192.168.1.1" and mail.get_rect() == strip, "a click in the prompt and one can type")
	await _pc_shot(view, "mail_then_console")

	# An answer to a ping does not take the player out of a letter.
	await _key(KEY_ENTER, view)
	await _click(mail.get_global_rect().position + Vector2(300, 20), view)
	screen.show_ping({"code": "NO_LINK", "target": "192.168.1.1", "title": "No link"})
	await create_timer(1.1).timeout
	_check(str(screen.get("_active")) == "mail" and mail.position.y < strip.position.y and not input.has_focus() and input.editable, "an answer in the prompt does not close the letter")
	await _click(output.get_global_rect().get_center(), view)
	_check(input.has_focus(), "and the prompt can be used again")
	await _press(_button(screen, "Why? Show the trace"), view)
	_check(seen == ["trace"], "with its button in reach")

	# Attention, both ways.
	screen.set_attention("mail")
	screen.focus_wanted()
	_check(mail.position.y < strip.position.y, "sitting down to a new mail opens it tall")
	screen.set_attention("settings", "dns")
	await create_timer(0.2).timeout
	_check(screen.is_processing() and mail.position.y < strip.position.y, "a wanted window calls from above the letter")
	await _pc_shot(view, "mail_settings_call")
	screen.focus_wanted()
	_check((fields["dns"] as Control).has_focus() and mail.get_rect() == strip, "and gets its room when it is used")

	# With the task bar.
	screen.set_features({"dns": true, "mail": true, "server": true})
	await _frames(2)
	var tasks: Dictionary = screen.get("_tasks") as Dictionary
	for key: String in ["mail", "server", "mail", "console", "mail", "settings", "mail"]:
		await _press(tasks[key] as Control, view)
		await _frames(2)
		_check(str(screen.get("_active")) == key and (mail.position.y < strip.position.y) == (key == "mail") and mail.visible == (key != "server"), "the task bar goes to %s and Mail has the right height" % key)
		if key == "server":
			await _pc_shot(view, "mail_then_server")
	await _press(tasks["server"] as Control, view)
	await _press(screen.get("_minimise") as Control, view)
	_check(str(screen.get("_active")) == "mail" and mail.position.y < strip.position.y, "putting Server away goes back to the letter")
	await _pc_shot(view, "mail_back_again")
	screen.set_features({"dns": true})
	await _frames(2)
	_check(not windows.has("mail") and (windows["console"] as Control).visible, "and Mail can still be taken away while it is in use")
	view.queue_free()


# ---------------------------------------------------------------------------
# Whose machine

func _server_customers() -> void:
	var pc: Array = _make_pc()
	var view: SubViewport = pc[0]
	var screen: PcScreen = pc[1]
	await _frames(3)
	var seen: Array = []
	screen.machine_create_requested.connect(func(spec: Dictionary) -> void: seen.append(spec))
	screen.machine_change_requested.connect(func(_id: String, spec: Dictionary) -> void: seen.append(spec))
	screen.set_features({"dns": true, "mail": true, "server": true})
	var everybody: Array = [{"id": "micke", "name": "Micke"}, {"id": "gittan", "name": "Gittan"}, {"id": "zeb", "name": "Zeb"}, {"id": "tomas", "name": "Tomas"}, {"id": "ingegerd", "name": "Ingegerd"}]
	var many: Array = []
	var sizes: Array = [[256, 10], [128, 10], [256, 5], [128, 40]]
	for i: int in 4:
		many.append(_machine(i + 1, [LONG_NAME, "garn", "zebs", "hedlund"][i], sizes[i][0], sizes[i][1], i != 2))
		(many[i] as Dictionary)["customer"] = (everybody[i] as Dictionary)["id"]
	var device: Dictionary = _server_device(many)
	screen.show_server(device)
	var server: Control = screen.get("_server") as Control
	(server.get("_address") as LineEdit).text = "192.168.1.5"
	await _press((screen.get("_tasks") as Dictionary)["server"] as Control, view)
	screen.show_server_connect({"code": "OK"})
	await create_timer(0.6).timeout
	_check(_label_with(server, "Gittan") == null and _label_with(server, "For") == null, "with nobody on the list nothing is said about whose it is")
	screen.set_customers(everybody)
	await _frames(3)
	_check(_label_with(server, "For") != null and _label_with((server.get("_rows") as Control).get_child(1), "Gittan") != null, "the list says whose each machine is")
	await _pc_shot(view, "server_whose")

	# Change: from somebody to somebody else, never to nobody.
	await _press((server.get("_rows") as Control).get_child(2) as Control, view)
	await _press(_button(server, "Change"), view)
	var picker: Button = server.get("_for") as Button
	_check(picker.text == "Zeb", "the form opens on whose it is")
	await _press(picker, view)
	_check(bool(picker.call("is_down")) and (picker.get("_rows") as Array).size() == 5, "a machine that is somebody's cannot go back to nobody")
	await _key(KEY_ESCAPE, view)
	_check(not bool(picker.call("is_down")) and picker.text == "Zeb", "Esc shuts the list and changes nothing")
	await _press(picker, view)
	await _click(server.get_global_rect().position + Vector2(200, 400), view)
	_check(not bool(picker.call("is_down")), "a click beside it shuts it too")
	await _press(picker, view)
	await _pc_shot(view, "server_change_for")
	await _press((picker.get("_rows") as Array)[4] as Control, view)
	await _press(_button(server, "Save"), view)
	_check(str((seen.back() as Dictionary)["customer"]) == "ingegerd", "Save says whose it is now")
	screen.show_server_result({"ok": true})

	# New, with the names arriving while the form is open.
	screen.set_customers([])
	device = _server_device(many.slice(0, 2))
	screen.show_server(device)
	await _press(_button(server, "New machine"), view)
	await _type("spelet", view)
	(server.get("_sliders") as Dictionary)["memory"].value = 256
	screen.set_customers(everybody)
	await _frames(3)
	picker = server.get("_for") as Button
	_check((server.get("_edits") as Dictionary)["name"].text == "spelet" and int((server.get("_sliders") as Dictionary)["memory"].value) == 256 and picker.text == "nobody yet", "what was typed stays when somebody writes")
	_side_fits(server, "the new form with For")
	await _press(picker, view)
	_check((picker.get("_rows") as Array).size() == 6, "nobody yet, and the five")
	await _pc_shot(view, "server_new_for")
	await _press((picker.get("_rows") as Array)[3] as Control, view)
	screen.show_server(device)
	await _press(_button(server, "Make it"), view)
	_check(str((seen.back() as Dictionary)["customer"]) == "zeb" and str((seen.back() as Dictionary)["name"]) == "spelet", "Make it says who it is for, also after the server has changed behind the form")
	screen.show_server_result({"ok": false, "field": "ip", "text": "192.168.1.5 is not free. The Bergfors G140 already has that address on this network, so pick another one, for example 192.168.1.30."})
	await _frames(3)
	_side_fits(server, "the new form with For and a refusal")

	# Eight machines on a server with both parts in.
	many.clear()
	for i: int in 8:
		many.append(_machine(i + 1, "maskin %d" % (i + 1), 128 if i != 0 else 512, 15, true))
		(many[i] as Dictionary)["customer"] = (everybody[i] as Dictionary)["id"] if i < 5 else ""
	device = _server_device(many)
	device["memory"] = {"total": 2048, "own": 192, "used": 1600, "free": 448}
	device["disk"] = {"total": 146, "own": 8, "used": 128, "free": 18}
	await _press(_button(server, "Cancel"), view)
	screen.show_server(device)
	await _frames(3)
	await _press((server.get("_rows") as Control).get_child(7) as Control, view)
	_check(_label_with(server.get("_side") as Control, "nobody yet") != null, "a machine without an owner says so")
	await _pc_shot(view, "server_eight_whose")
	view.queue_free()


func _gap() -> void:
	await create_timer(0.5).timeout


## One line the player can write on, and what becomes of it.
func _invoice_note() -> void:
	var sheet: InvoiceSheet = Invoice.new()
	_holder.add_child(sheet)
	var asked: Array = []
	sheet.send_requested.connect(func(id: String, note: String) -> void: asked.append([id, note]))
	var words: Dictionary = _json("invoice")
	var firm: Dictionary = _full_firm(48, {"tomas": "reached", "ingegerd": "none"})
	sheet.show_invoice(words, firm)
	await _settle()
	var line: LineEdit = sheet.get("_note") as LineEdit
	_check(line.is_visible_in_tree() and line.text == "" and _label_with(sheet, "Note on the invoice") != null and _button(sheet, "Post it").has_focus(), "the invoice has an empty line for a note, and nobody has to write on it")
	await _press(line)
	await _type("backup, 40 GB, the binder in the green cupboard")
	_check(line.text == "backup, 40 GB, the binder in the green cu" .left(40) and line.text.length() == 40, "a note stops at forty characters (got '%s')" % line.text)
	line.text = ""
	line.text_changed.emit("")
	await _type("  copy ")
	sheet.show_invoice(words, firm)
	await _settle()
	_check(line.text == "  copy " and line.has_focus(), "a refresh keeps the note and the cursor")
	await _key(KEY_ENTER)
	await _key(KEY_ENTER)
	_check(asked.is_empty() and _button(sheet, "Post it").has_focus(), "Enter ends the writing and posts nothing, twice as well")
	await _press(_button(sheet, "Older"))
	await _settle()
	_check(not line.is_visible_in_tree() and _label_with(sheet, "Note") == null, "a copy without a note says nothing about one")
	await _press(_button(sheet, "Newer"))
	await _settle()
	_check(line.text == "  copy ", "leafing to an old one and back keeps the note")
	await _press(line)
	await _key(KEY_ESCAPE)
	await _settle()
	_check(not sheet.visible and asked.is_empty(), "Esc puts it away unsent, also from the line")
	sheet.show_invoice(words, firm)
	await _settle()
	_check(line.text == "  copy ", "and the note is still on it")
	_inside(sheet, "the invoice with a note")
	await _shot("invoice_note")
	await _gap()
	await _press(_button(sheet, "Post it"))
	await _press(_button(sheet, "Post it"))
	_check(asked == [["tomas", "copy"]], "posting it sends the note, once (got %s)" % [asked])
	firm = _full_firm(48, {"tomas": "invoiced", "ingegerd": "none"})
	((firm["invoices"] as Array)[-1] as Dictionary)["note"] = "W".repeat(40)
	sheet.show_invoice(words, firm)
	await _settle()
	_inside(sheet, "a copy with the widest note")
	((firm["invoices"] as Array)[-1] as Dictionary)["note"] = "copy, the binder in the green cupboard 4"
	sheet.show_invoice(words, firm)
	await _settle()
	_check((sheet.get("_note_printed") as Label).get_line_count() == 1, "forty ordinary characters stand on one line of the copy")
	((firm["invoices"] as Array)[-1] as Dictionary)["note"] = "copy"
	sheet.show_invoice(words, firm)
	await _settle()
	_check(_label_with(sheet, "Note: copy") != null and not line.is_visible_in_tree(), "the copy has the note and nothing to write on")
	await _shot("invoice_note_copy")
	await _close(sheet)


func _calendar_rest() -> void:
	var sheet: CalendarSheet = Calendar.new()
	_holder.add_child(sheet)
	var asked: Array = []
	sheet.end_day_requested.connect(func(day: int) -> void: asked.append(day))
	var firm: Dictionary = _full_firm(71)
	firm["next"] = {"day": 80, "text": "Ingegerd pays"}
	firm["rest"] = {"day": 80, "text": "Thu 17 April", "soon": 72, "soon_text": "Wed 9 April"}
	sheet.show_days(firm)
	await _settle()
	_inside(sheet, "the calendar with two ways home")
	await _shot("calendar_rest")
	await _press(_button(sheet, "Only until tomorrow"))
	await _press(_button(sheet, "Go home until Thu 17 April"))
	_check(asked == [72], "one click, one way home (got %s)" % [asked])
	await _gap()
	await _key(KEY_ENTER)
	_check(asked == [72, -1], "Enter is the main one, and that is minus one (got %s)" % [asked])
	await _key(KEY_ESCAPE)
	await _settle()
	_check(not sheet.visible and asked.size() == 2, "Esc stays another while")
	sheet.queue_free()


func _row_marked(screen: PcScreen) -> int:
	var rows: Control = screen.get("_mail_rows") as Control
	var marked: int = -1
	for index: int in rows.get_child_count():
		if (rows.get_child(index).get_child(0) as Label).text.begins_with("> "):
			if marked >= 0:
				return -2
			marked = index
	return marked


## An answer that is sent with one button: its words, what is left of it, and what comes back.
## How many lines of the letter show at once.
func _lines_of(body: RichTextLabel) -> float:
	return body.size.y / maxf(body.get_line_offset(1) - body.get_line_offset(0), 1.0)


## Eva's letter about the computer that nobody may touch, with the answer to it below: both are read at once.
func _mail_eva() -> void:
	var pc: Array = _make_pc()
	var view: SubViewport = pc[0]
	var screen: PcScreen = pc[1]
	await _frames(3)
	screen.set_features({"dns": true, "mail": true})
	var letter: Dictionary = _json("care_talk")["c1"]["mails"]["eva_alone"]
	var words: String = "\n\n".join(PackedStringArray(letter["reply"] as Array)).format({"price": "1 900 kr", "date": "Monday 6 October", "firm": "Garage IT"})
	screen.set_mail([{"id": "eva_alone", "from": letter["from"], "subject": letter["subject"], "date": "Fri 3 Oct 12:35", "lines": letter["lines"], "unread": true,
			"actions": [{"id": "yes", "text": letter["button"], "words": words}]}])
	await _frames(4)
	await _press((screen.get("_mail_rows") as Control).get_child(0) as Control, view)
	await _frames(3)
	var body: RichTextLabel = screen.get("_mail_body") as RichTextLabel
	await _click(body.get_global_rect().get_center(), view)
	await _frames(3)
	var send: Button = _button(screen, str(letter["button"]))
	var quote: Control = (screen.get("_mail_quotes") as Dictionary)[send] as Control
	var text: RichTextLabel = quote.get_node("Words") as RichTextLabel
	_check(_lines_of(body) >= 5.0, "five lines of Eva's letter show above the answer (%.1f)" % _lines_of(body))
	_check(text.get_content_height() <= int(text.size.y) + 2, "and the whole answer (%d in %d)" % [text.get_content_height(), text.size.y])
	_check(quote.position.y >= body.get_rect().end.y and quote.get_rect().end.y <= send.position.y, "nothing lies over anything else")
	await _pc_shot(view, "mail_eva")
	view.queue_free()
	await _frames(2)


func _mail_answer() -> void:
	var pc: Array = _make_pc()
	var view: SubViewport = pc[0]
	var screen: PcScreen = pc[1]
	await _frames(3)
	screen.set_features({"dns": true, "mail": true})
	var words: String = "Hello Gittan. Thank you for writing. Yes, we can do that. It costs 349 kr a month, and the address will be gittansgarn.example with nothing after it.\n\nI'll set it up and write to you when you can look."
	var letters: Dictionary = _json("letters")["gittan"] as Dictionary
	var mails: Array = [{"id": "old", "from": "Micke Sandin", "subject": "we got big", "date": "Fri 15 Feb 22:41", "lines": ["tja"], "unread": false},
		{"id": "gittan", "from": "Gittan Lindqvist", "subject": "Homepage for the shop", "date": "Mon 3 Mar 18:12", "lines": letters["ask"]["lines"], "unread": true,
			"actions": [{"id": "answer", "text": "Send this answer", "words": words}]}]
	var seen: Array = []
	var after: Array = mails.duplicate(true)
	(after[1] as Dictionary)["actions"] = [{"id": "try", "text": "Ask Gittan to look"}]
	(after[1] as Dictionary)["sent"] = {"text": words, "time": "16:16"}
	(after[1] as Dictionary)["unread"] = false
	after.append({"id": "gittan_answered", "from": "Gittan Lindqvist", "subject": "Re: Homepage for the shop", "date": "Tue 4 Mar 16:16", "lines": letters["answered"]["lines"], "unread": true})
	screen.mail_action.connect(func(mail: String, action: String) -> void:
		seen.append([mail, action])
		screen.set_mail(after))
	screen.set_mail(mails)
	await _frames(4)
	await _press((screen.get("_mail_rows") as Control).get_child(1) as Control, view)
	await _frames(3)
	screen.focus_console()
	await _frames(3)
	var body: RichTextLabel = screen.get("_mail_body") as RichTextLabel
	var pane: Control = screen.get("_mail_pane") as Control
	var send: Button = _button(screen, "Send this answer")
	var quote: Control = (screen.get("_mail_quotes") as Dictionary)[send] as Control
	var text: RichTextLabel = quote.get_node("Words") as RichTextLabel
	for low: bool in [true, false]:
		if not low:
			await _click(body.get_global_rect().get_center(), view)
			await _frames(3)
			send = _button(screen, "Send this answer")
			quote = (screen.get("_mail_quotes") as Dictionary)[send] as Control
			text = quote.get_node("Words") as RichTextLabel
			_check(text.get_content_height() <= int(text.size.y) + 2 and quote.size.y > 80.0, "the whole answer can be read without scrolling (%d in %d)" % [text.get_content_height(), text.size.y])
			_check(_lines_of(body) >= 5.0, "and the letter has room for five lines above it (%.1f)" % _lines_of(body))
		_check(text.text == words and quote.get_rect().end.y <= send.position.y and quote.position.y >= body.get_rect().end.y and Rect2(Vector2.ZERO, pane.size).encloses(quote.get_rect())
				and Rect2(Vector2.ZERO, pane.size).encloses(send.get_rect()), "the answer's words stand between the letter and the button, low window %s" % low)
		await _pc_shot(view, "mail_words_low" if low else "mail_words")
	send = _button(screen, "Send this answer")
	var at: Vector2 = send.get_global_rect().get_center()
	await _click(at, view)
	await _click(at, view)
	await _click(at, view)
	await _frames(3)
	_check(seen == [["gittan", "answer"]], "clicking it again and again sends one answer and does not press what comes in its place (got %s)" % [seen])
	_check(_row_marked(screen) == 1 and str((screen.get("_mail_subject") as Label).text) == "Homepage for the shop", "the mail that was answered is still the one on show and the one marked")
	_check(body.get_parsed_text().contains("You answered, 16:16") and body.get_parsed_text().contains("349 kr a month"), "what was sent stands under the letter")
	_check((screen.get("_mail_quotes") as Dictionary).is_empty() and _button(screen, "Ask Gittan to look") != null, "the block is gone, and she can be asked")
	var bar: VScrollBar = body.get_v_scroll_bar()
	_check(not bar.visible or bar.value + bar.page >= bar.max_value - 1.0, "and it is in view (%s + %s of %s)" % [bar.value, bar.page, bar.max_value])
	_check(((screen.get("_mail_rows") as Control).get_child(2) as Control).has_node("Unread") and _label_with(screen, "Mail, 1 unread") != null, "her answer waits as unread")
	await _pc_shot(view, "mail_sent")
	await _gap()
	await _press(_button(screen, "Ask Gittan to look"), view)
	_check(seen.back() == ["gittan", "try"], "after a moment the new button works")
	await _press((screen.get("_mail_rows") as Control).get_child(2) as Control, view)
	_check(_row_marked(screen) == 2 and body.text.contains("fair price") and not body.get_parsed_text().contains("You answered"), "her answer opens with a click, without mine under it")
	# A text that is far too long scrolls in its block.
	(mails[1] as Dictionary)["actions"] = [{"id": "answer", "text": "Send this answer", "words": words + words + words + words}, {"id": "why", "text": "Why?"}]
	screen.set_mail(mails)
	await _frames(3)
	await _press((screen.get("_mail_rows") as Control).get_child(1) as Control, view)
	await _frames(3)
	quote = (screen.get("_mail_quotes") as Dictionary).values()[0] as Control
	_check(body.size.y >= (body.get_line_offset(1) - body.get_line_offset(0)) * 4.0 and quote.position.y >= body.get_rect().end.y and quote.get_rect().end.y <= _button(screen, "Send this answer").position.y
			and _button(screen, "Send this answer").get_rect().end.y <= _button(screen, "Why?").position.y, "a very long answer leaves the letter its room")
	view.queue_free()


## New mail, and the row that is marked.
func _mail_order() -> void:
	var pc: Array = _make_pc()
	var view: SubViewport = pc[0]
	var screen: PcScreen = pc[1]
	await _frames(3)
	var clock: Label = screen.get("_clock_label") as Label
	_check(clock.text == "16:10", "the clock says 16:10 until it is told")
	for pair: Array in [[976, "16:16"], [1439, "23:59"], [1440, "00:00"], [125, "02:05"], [970, "16:10"]]:
		screen.set_clock(int(pair[0]))
		_check(clock.text == str(pair[1]), "%d minutes is %s (got %s)" % [pair[0], pair[1], clock.text])
	screen.set_features({"dns": true, "mail": true})
	var opened: Array = []
	screen.mail_opened.connect(func(id: String) -> void: opened.append(id))
	var mails: Array = []
	for i: int in 22:
		mails.append({"id": "m%d" % i, "from": "Tomas Hedlund", "subject": "Backup, price and date", "date": "Wed 28 May 18:%02d" % (10 + i), "lines": letters_of(i), "unread": false})
	screen.set_mail(mails.slice(0, 21))
	await _frames(3)
	var rows: Control = screen.get("_mail_rows") as Control
	var list: ScrollContainer = screen.get("_mail_scroll") as ScrollContainer
	var body: RichTextLabel = screen.get("_mail_body") as RichTextLabel
	list.scroll_vertical = 0
	await _frames(2)
	await _press(rows.get_child(2) as Control, view)
	await _gap()
	body.get_v_scroll_bar().value = 60.0
	(mails[21] as Dictionary)["unread"] = true
	screen.set_mail(mails)
	await _frames(4)
	_check(_row_marked(screen) == 2 and body.get_v_scroll_bar().value == 60.0, "a mail that comes does not take the one that is being read, nor the place in it")
	_check((rows.get_child(21) as Control).has_node("Unread") and list.get_global_rect().grow(1).encloses((rows.get_child(21) as Control).get_global_rect()), "it stands last, unread, and in view")
	_check(opened.is_empty(), "and it does not count as opened")
	await _pc_shot(view, "mail_new")
	# Something else changes: the list stays where it is.
	(mails[0] as Dictionary)["actions"] = [{"id": "try", "text": "Ask"}]
	var scrolled: int = list.scroll_vertical
	screen.set_mail(mails)
	await _frames(4)
	_check(list.scroll_vertical == scrolled and scrolled > 0, "the list stays where it was scrolled to (%d, %d)" % [scrolled, list.scroll_vertical])
	# One that lands in the middle and one that goes: the mark follows the mail, not the row.
	var other: Array = mails.duplicate(true)
	other.insert(1, {"id": "late", "from": "Zeb", "subject": "server", "date": "Wed 28 May 18:10", "lines": ["hi"], "unread": true})
	screen.set_mail(other)
	await _frames(3)
	_check(_row_marked(screen) == 3 and str(((screen.get("_mails") as Array)[3] as Dictionary)["id"]) == "m2", "a mail above it moves the mark along with the mail")
	other.remove_at(0)
	other.remove_at(0)
	screen.set_mail(other)
	await _frames(3)
	_check(_row_marked(screen) == 1 and body.text == "\n\n".join(PackedStringArray(letters_of(2))), "and so does one that is gone")
	# Closing a sheet while reading changes nothing. Coming back another evening opens the new one.
	screen.set_attention("mail")
	screen.focus_wanted()
	_check(_row_marked(screen) == 1, "reading goes on where it was")
	screen.leave()
	screen.focus_wanted()
	await _frames(4)
	_check(_row_marked(screen) == other.size() - 1 and opened.is_empty(), "whoever sits down to a new mail finds the list at that one, and opens it with a click (got %s)" % [opened])
	_check(list.get_global_rect().grow(1).encloses((rows.get_child(other.size() - 1) as Control).get_global_rect()), "with its row in view")
	# The same when the step is about something else: an old mail that was left open gives way to the new one.
	screen.set("_mail_at", 1)
	screen.set("_mail_picked", true)
	screen.leave()
	screen.set_attention("")
	screen.focus_wanted()
	await _frames(4)
	_check(_row_marked(screen) == other.size() - 1, "whatever the step is about, the new mail is the one on show")
	screen.set_attention("mail")
	# The one on show is gone: another is, and exactly one row is marked.
	screen.set_mail(other.slice(0, 3))
	await _frames(3)
	_check(_row_marked(screen) == 2, "when the open mail goes the nearest one is on show")
	# An answer being written is not lost to a new mail, and not sent by one either.
	(other[2] as Dictionary)["reply"] = ["Yes."]
	screen.set_mail(other.slice(0, 3))
	await _press(_button(screen, "Reply"), view)
	screen.set_mail(other)
	screen.leave()
	screen.focus_wanted()
	await _frames(3)
	_check(_button(screen, "Send").visible and _row_marked(screen) == 2, "an answer being written stays, whatever comes")
	await _press(_button(screen, "Cancel"), view)
	_check(_button(screen, "Reply").visible and _row_marked(screen) == 2, "and Cancel goes back to its letter")
	view.queue_free()


## Nothing in a row of the mail list is cut off, and nothing lies over anything else.
func _row_fits(row: Control) -> void:
	for place: int in 3:
		var cell: Label = row.get_child(place) as Label
		var wide: float = cell.get_theme_font("font").get_string_size(cell.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
		_check(wide <= cell.size.x and Rect2(Vector2.ZERO, row.size).encloses(cell.get_rect()), "'%s' can be read whole in the list (%d in %s)" % [cell.text, wide, cell.get_rect()])
		for other: int in place:
			_check(not cell.get_rect().intersects((row.get_child(other) as Label).get_rect()), "'%s' has its own room (%s, %s)" % [cell.text, cell.get_rect(), (row.get_child(other) as Label).get_rect()])


## A loaded game: the inbox comes all at once, with Micke's first mails in front, which are
## never unread.
func _mail_opens_at_newest() -> void:
	var letters: Dictionary = _json("letters")
	for unread: Array in [[], [8], [5, 8]]:
		var pc: Array = _make_pc()
		var view: SubViewport = pc[0]
		var screen: PcScreen = pc[1]
		await _frames(3)
		var mails: Array = [{"id": "first", "from": "Micke Sandin", "subject": "any news?", "date": "Tue 5 Feb 22:41", "lines": ["tja"]}]
		for pair: Array in [["micke", "trouble"], ["gittan", "ask"], ["gittan", "answered"], ["gittan", "trouble"], ["zeb", "net_done"], ["tomas", "answered"], ["tomas", "minded_again"], ["ingegerd", "answered"], ["ingegerd", "works"], ["tomas", "works"], ["zeb", "net"]]:
			var letter: Dictionary = (letters[pair[0]] as Dictionary)[pair[1]] as Dictionary
			mails.append({"id": "m%d" % mails.size(), "from": str((letters[pair[0]] as Dictionary)["from"]), "subject": str(letter["subject"]), "date": "Wed 26 March 22:41".replace("March", "Mar"),
					"lines": letter["lines"], "unread": unread.has(mails.size())})
		var wanted: int = mails.size() - 1 if unread.is_empty() else int(unread.back())
		screen.set_features({"dns": true, "mail": true, "server": true})
		screen.set_mail(mails)
		screen.set_attention("")
		await _frames(3)
		screen.focus_wanted()
		await _frames(4)
		var rows: Control = screen.get("_mail_rows") as Control
		var list: Control = screen.get("_mail_scroll") as Control
		var in_view: Callable = func(index: int) -> bool: return list.get_global_rect().grow(1).encloses((rows.get_child(index) as Control).get_global_rect())
		_check(_row_marked(screen) == wanted and in_view.call(wanted), "with %s unread the inbox opens at %d, in view (got %d)" % [unread, wanted, _row_marked(screen)])
		await _press((screen.get("_tasks") as Dictionary)["mail"] as Control, view)
		await _frames(4)
		_check(_row_marked(screen) == wanted and in_view.call(wanted), "and when Mail is used, in the tall window (got %d)" % _row_marked(screen))
		for row: Node in rows.get_children():
			_row_fits(row as Control)
		if unread.size() == 1:
			await _pc_shot(view, "mail_opens_newest")
		# What the player picks stays until something new has come while nobody sat here.
		await _press(rows.get_child(wanted - 1) as Control, view)
		screen.leave()
		var more: Array = mails.duplicate(true)
		more.append({"id": "new", "from": "Zeb", "subject": "server", "date": "Thu 27 Mar 16:12", "lines": ["hi"], "unread": true})
		screen.set_mail(more)
		screen.focus_wanted()
		await _frames(4)
		_check(_row_marked(screen) == more.size() - 1, "the new mail goes before the one the player had picked (got %d)" % _row_marked(screen))
		view.queue_free()
	# Nobody has picked one: what has come since is on show.
	var pc: Array = _make_pc()
	var screen: PcScreen = pc[1]
	await _frames(3)
	screen.set_features({"dns": true, "mail": true})
	var one: Dictionary = {"id": "a", "from": "Zeb", "subject": "server", "date": "Thu 27 Mar 16:12", "lines": ["hi"], "unread": false}
	screen.set_mail([one])
	screen.set_mail([one, one.merged({"id": "b", "unread": true}, true)])
	await _frames(3)
	_check(_row_marked(screen) == 1, "a new mail is on show when nobody has picked another")
	(pc[0] as Node).queue_free()


## Mail goes from tall to low and back while other windows are used. The open mail and the newest one can both be clicked afterwards, also when the
## newest has been read and lies below an old one that has not.
func _mail_keeps_the_newest() -> void:
	for open_at: int in [10, 7, 2]:
		for is_new: bool in [false, true]:
			var pc: Array = _make_pc()
			var view: SubViewport = pc[0]
			var screen: PcScreen = pc[1]
			await _frames(3)
			screen.set_features({"dns": true, "mail": true})
			var mails: Array = []
			for i: int in 12:
				mails.append({"id": "m%d" % i, "from": "Zeb" if i < 11 else "Tomas Hedlund", "subject": "server" if i < 11 else "Backup, price and date", "date": "Wed 12 Mar 16:55",
						"lines": ["Hello."], "unread": i == open_at or (is_new and i == 11)})
			screen.set_mail(mails)
			await _frames(3)
			var rows: Control = screen.get("_mail_rows") as Control
			var list: Control = screen.get("_mail_scroll") as Control
			var in_view: Callable = func(index: int) -> bool: return list.get_global_rect().grow(1).encloses((rows.get_child(index) as Control).get_global_rect())
			var label: String = "mail %d of 12 open, the newest %s" % [open_at + 1, "not read" if is_new else "read"]
			if is_new:
				screen._mail_at = open_at
				screen._fill_mail()
			for turn: int in 2:
				await _click((screen.get("_mail_body") as Control).get_global_rect().get_center(), view)
				await _frames(4)
				_check(in_view.call(open_at) and (in_view.call(11) or 12 - open_at > int(list.size.y / PcScreen.MAIL_ROW.y)), "%s: both are in sight in the tall list" % label)
				if turn == 0 and open_at == 10 and not is_new:
					await _pc_shot(view, "mail_keeps_newest")
				await _press((screen.get("_fields") as Dictionary)["ip"] as Control, view)
				await _frames(4)
				var is_room: bool = 12 - open_at <= int(list.size.y / PcScreen.MAIL_ROW.y)
				_check(in_view.call(11 if is_new else open_at) and (not is_room or (in_view.call(11) and in_view.call(open_at))), "%s: and in the low one, with %s" % [label, "room for both" if is_room else "room for one of them"])
			var picked: int = open_at if in_view.call(open_at) else 11
			await _press(rows.get_child(picked) as Control, view)
			await _frames(4)
			_check(_row_marked(screen) == picked and in_view.call(picked), "%s: the one that is clicked opens and stays in sight" % label)
			view.queue_free()


## "Why?" comes after a try that failed. The button that was pressed is still under the mouse.
func _mail_why_moves_nothing() -> void:
	var pc: Array = _make_pc()
	var view: SubViewport = pc[0]
	var screen: PcScreen = pc[1]
	await _frames(3)
	screen.set_features({"dns": true, "mail": true})
	var points: Array = [{"id": "point:1", "text": "Point tomasrorsandviken.example to 203.0.113.58"}, {"id": "point:2", "text": "Point tomasrorsandviken.example to 203.0.113.59"}]
	for count: int in 3:
		for reply: bool in [false, true]:
			var mail: Dictionary = {"id": "t%d%s" % [count, reply], "from": "Tomas Hedlund", "subject": "Backup, price and date", "date": "Wed 26 Mar 18:12", "lines": letters_of(1), "unread": false,
					"actions": [{"id": "try", "text": "Ask Tomas to try"}] + points.slice(0, count)}
			if reply:
				mail["reply"] = ["Yes."]
			screen.set_mail([mail])
			await _click((screen.get("_mail_body") as Control).get_global_rect().get_center(), view)
			await _frames(3)
			var before: Dictionary = {}
			for button: Button in screen.get("_mail_actions") as Array:
				before[button.text] = button.get_rect()
			var letter: Vector2 = (screen.get("_mail_body") as Control).size
			var after: Dictionary = mail.duplicate(true)
			(after["actions"] as Array).insert(1, {"id": "why", "text": "Why?"})
			screen.set_mail([after])
			await _frames(3)
			var why: Button = _button(screen, "Why?")
			for text: String in before:
				_check(_button(screen, text).get_rect() == before[text], "'%s' stays where it is when Why? comes (%d more, reply %s)" % [text, count, reply])
				_check(not why.get_rect().intersects(before[text] as Rect2), "and Why? is not over it")
			# And when the name has been pointed, the other address keeps the place it has.
			if count == 2:
				var one: Dictionary = mail.duplicate(true)
				(one["actions"] as Array).remove_at(1)
				(one["actions"][1] as Dictionary)["place"] = 1
				one["tried"] = "17:02  Tomas could not get in: Nothing answers at 192.168.1.33"
				screen.set_mail([one])
				await _frames(3)
				_check(_button(screen, str(points[1]["text"])).get_rect() == before[points[1]["text"]], "the second address stays in its place without the first")
				var said: Label = _label_with(screen, str(one["tried"])) as Label
				_check(said != null and said.is_visible_in_tree() and said.position.y >= (screen.get("_mail_body") as Control).get_rect().end.y, "what came of the try stands over the buttons")
				await _pc_shot(view, "mail_tried")
				screen.set_mail([after])
				await _frames(3)
				why = _button(screen, "Why?")
			_check((screen.get("_mail_body") as Control).size == letter and Rect2(Vector2.ZERO, (screen.get("_mail_pane") as Control).size).encloses(why.get_rect()), "the letter keeps its height, and Why? is inside")
			if count == 2 and not reply:
				await _pc_shot(view, "mail_why_after")
				screen.set_mail([mail])
				await _frames(3)
				await _pc_shot(view, "mail_why_before")
	view.queue_free()


## The address in the Server window of a game that has just been loaded.
func _server_remembered() -> void:
	var forum: Dictionary = _machine(1, "forum", 256, 10, true)
	var tagged: Dictionary = forum.merged({"ip": "192.168.20.30", "gateway": "192.168.20.1", "vlan": 20}, true)
	for case: Array in [
		["no machine: he has never been connected", "192.168.1.5", [], ""],
		["a machine beside it", "192.168.1.5", [forum], "192.168.1.5"],
		["moved, and the machine is still where it was", "192.168.10.5", [forum], "192.168.1.5"],
		["moved, and one machine has been moved along", "192.168.10.5", [forum, forum.merged({"ip": "192.168.10.31"}, true)], "192.168.10.5"],
		["a machine on a VLAN of its own says nothing about a move", "192.168.10.5", [tagged], "192.168.10.5"],
		["moved to a number a machine has on the old network", "192.168.10.30", [forum], ""],
		["the server's address has been taken away", "", [forum], ""],
	]:
		var pc: Array = _make_pc()
		var view: SubViewport = pc[0]
		var screen: PcScreen = pc[1]
		await _frames(2)
		# Told in the shape the host tells it.
		var device: Dictionary = GameHost.new(1).get_state()["devices"]["server"]
		device["power"] = true
		device["machines"] = case[2]
		device["ports"]["eth0"]["ip"] = case[1]
		device["ports"]["eth0"]["mask"] = "255.255.255.0" if case[1] != "" else ""
		screen.set_features({"dns": true, "mail": true, "server": true})
		screen.show_server(device)
		await _frames(2)
		var server: Control = screen.get("_server") as Control
		var address: LineEdit = server.get("_address") as LineEdit
		_check(address.text == str(case[3]), "%s: '%s' (got '%s')" % [case[0], case[3], address.text])
		_check(not str((server.get("_outside_text") as Label).text).contains("Type the server's address") == (case[3] != ""), "%s: the page says to type it only when it is empty" % case[0])
		if case[1] == "192.168.1.5" and case[3] != "":
			var asked: Array = []
			screen.server_connect_requested.connect(func(ip: String) -> void: asked.append(ip))
			await _press((screen.get("_tasks") as Dictionary)["server"] as Control, view)
			await _pc_shot(view, "server_remembered")
			await _press(_button(server, "Connect"), view)
			_check(asked == ["192.168.1.5"], "Connect goes there at once (got %s)" % [asked])
			screen.show_server_connect({"code": "NO_LINK", "title": "No link", "text": ""})
			await create_timer(0.6).timeout
			address.text = ""
			address.text_changed.emit("")
			screen.show_server(device)
			_check(address.text == "", "a field the player has emptied stays empty")
		view.queue_free()


func letters_of(number: int) -> Array:
	return ["Mail %d." % number, "Hello.", "It is about the backup. ".repeat(12), "What does it cost. ".repeat(12), "When does it start. ".repeat(12), "The binder is full. ".repeat(12), "Tomas"]


## Copy: a new machine with another one's settings.
func _server_copy() -> void:
	var pc: Array = _make_pc()
	var view: SubViewport = pc[0]
	var screen: PcScreen = pc[1]
	await _frames(3)
	screen.set_features({"dns": true, "mail": true, "server": true, "vlan": true})
	var seen: Array = []
	screen.machine_create_requested.connect(func(spec: Dictionary) -> void: seen.append(spec))
	for asked: Signal in [screen.machine_power_requested, screen.machine_change_requested]:
		asked.connect(func(_id: String, _what: Variant) -> void: seen.append("touched"))
	screen.machine_delete_requested.connect(func(_id: String) -> void: seen.append("touched"))
	screen.set_customers([{"id": "micke", "name": "Micke"}, {"id": "zeb", "name": "Zeb"}])
	var forum: Dictionary = _machine(1, "forum", 256, 10, true)
	forum.merge({"customer": "micke", "system": "tjader", "vlan": 20}, true)
	var device: Dictionary = _server_device([forum, _machine(2, "test", 64, 2, false)])
	screen.show_server(device)
	var server: Control = screen.get("_server") as Control
	(server.get("_address") as LineEdit).text = "192.168.1.5"
	await _press((screen.get("_tasks") as Dictionary)["server"] as Control, view)
	screen.show_server_connect({"code": "OK"})
	await create_timer(0.6).timeout
	# The server moves to another address, told in the shape the host tells it.
	var real: Dictionary = GameHost.new(1).get_state()["devices"]["server"]
	real["power"] = true
	real["ports"]["eth0"]["ip"] = "192.168.1.5"
	screen.show_server(real)
	_check(bool(server.get("connected")), "the page stays while the server is where it was")
	real["ports"]["eth0"]["ip"] = "192.168.10.5"
	screen.show_server(real)
	_check(not bool(server.get("connected")) and _label_with(server, "Nothing answers at 192.168.1.5 any more.") != null, "the page is gone when the server has moved, and does not know where to")
	screen.show_server(device)
	screen.show_server_connect({"code": "OK"})
	await create_timer(0.6).timeout
	var copy: Button = _button(server, "Copy")
	_check(copy.is_visible_in_tree() and (server.get("_tools") as Control).get_rect().end.x <= (server.get("_list") as Control).get_rect().end.x, "Copy is there for the chosen machine, inside the list's width")
	await _pc_shot(view, "server_copy_button")
	var at: Vector2 = copy.get_global_rect().get_center()
	await _click(at, view)
	await _click(at, view)
	await _frames(3)
	var edits: Dictionary = server.get("_edits") as Dictionary
	var sliders: Dictionary = server.get("_sliders") as Dictionary
	_check(_label_with(server, "New machine, set up like forum") != null and seen.is_empty(), "it opens the form and touches nothing, also with a double click")
	_check(int(sliders["memory"].value) == 256 and int(sliders["disk"].value) == 10 and str(server.get("_system")) == "tjader" and edits["mask"].text == "255.255.255.0"
			and edits["gateway"].text == "192.168.1.1" and edits["vlan"].text == "20", "system, memory, disk, mask, gateway and tag are filled in")
	_check(edits["name"].text == "" and edits["name"].has_focus() and edits["ip"].text == "" and (server.get("_for") as Button).text == "nobody yet", "name, address and whose are empty, and the cursor is in the name")
	_check(_label_with(server, "so this one stops there") == null, "with room for it nothing is said about sizes")
	_side_fits(server, "the copy's form")
	await _pc_shot(view, "server_copy_form")
	await _press(_button(server, "Make it"), view)
	_check(seen.is_empty() and _label_with(server, "Give the machine a name") != null, "without a name it is not made")
	await _type("forum2", view)
	await _press(_button(server, "Make it"), view)
	_check(seen == [{"name": "forum2", "system": "tjader", "memory": 256, "disk": 10, "ip": "", "mask": "255.255.255.0", "gateway": "192.168.1.1", "customer": "", "vlan": 20}], "Make it asks for a new one (got %s)" % [seen])
	seen.clear()
	screen.show_server_result({"ok": false, "field": "ip", "text": "The address is missing."})
	await _frames(2)
	_check(edits["ip"].has_focus() and edits["name"].text == "forum2", "a refusal keeps the form")
	await _press(_button(server, "New machine"), view)
	_check(_label_with(server, "set up like") == null and edits["mask"].text == "" and int(sliders["memory"].value) == 64 and str(server.get("_system")) == "barkbat", "New machine is an empty form again")
	await _type("ab", view)
	await _press(_button(server, "New machine"), view)
	_check(edits["name"].text == "ab", "and pressed once more it keeps what was typed")
	await _press(_button(server, "Cancel"), view)
	_check(seen.is_empty() and str(server.get("_chosen")) == "vm1" and copy.is_visible_in_tree(), "Cancel goes back to the machine")

	# Less room than the one it is like.
	var big: Dictionary = _machine(3, LONG_NAME, 512, 40, true)
	device = _server_device([forum, big])
	screen.show_server(device)
	await _frames(2)
	await _press((server.get("_rows") as Control).get_child(1) as Control, view)
	await _press(copy, view)
	await _frames(3)
	_check(_label_with(server, "has 512 MB. Only 64 MB is free") != null and _label_with(server, "has 40 GB. Only 15 GB is free") != null and int(sliders["memory"].value) == 64 and int(sliders["disk"].value) == 15,
			"with less room both sizes say so and stop at what is free")
	_side_fits(server, "the copy with too little room")
	await _pc_shot(view, "server_copy_less")
	screen.set_features({"dns": true, "mail": true, "server": true})
	await _frames(2)
	_check(_label_with(server, "has 512 MB. Only 64 MB is free") != null, "and still do when the form gets or loses a field")
	sliders["disk"].value = 8.0
	_check(_label_with(server, "has 40 GB") == null and _label_with(server, "has 512 MB") != null, "a size the player has chosen is not complained about")
	screen.show_server(_server_device([forum]))
	await _frames(2)
	_check(int(sliders["memory"].value) == 512 and int(sliders["disk"].value) == 8 and _label_with(server, "has 512 MB") == null, "when room comes free it gets the size it was to have, and the player's own stays")
	await _press(_button(server, "Cancel"), view)

	# No room at all.
	(forum as Dictionary).merge({"memory": 832, "disk": 65}, true)
	screen.show_server(_server_device([forum]))
	await _frames(2)
	await _press(copy, view)
	await _frames(3)
	_check(_label_with(server, "Needs 128 MB and only 0 MB is free") != null and not _button(server, "Make it").is_visible_in_tree(), "with nothing free there is nothing to make, and it says why")
	_side_fits(server, "the copy with no room")
	_check(not seen.has("touched"), "the original was never touched")
	view.queue_free()


# ---------------------------------------------------------------------------
# Mail buttons

func _mail_actions() -> void:
	var pc: Array = _make_pc()
	var view: SubViewport = pc[0]
	var screen: PcScreen = pc[1]
	await _frames(3)
	var seen: Array = []
	screen.mail_action.connect(func(mail: String, action: String) -> void: seen.append([mail, action]))
	screen.mail_reply_sent.connect(func(mail: String) -> void: seen.append([mail, "sent"]))
	screen.set_features({"dns": true, "mail": true})
	var mails: Array = []
	for i: int in 10:
		mails.append({"id": "m%d" % i, "from": "Micke Sandin", "subject": "mail number %d" % i, "date": "Tue 5 Feb 2008 22:41", "lines": ["tja", "/micke"]})
	(mails[9] as Dictionary).merge({"reply": ["Soon."], "actions": [{"id": "try", "text": "Ask Micke to try"}, {"id": "why", "text": "Why?"}]})
	(mails[8] as Dictionary)["actions"] = [{"id": "try", "text": "Ask Micke to try"}, {"id": "point", "text": "Send him the new address"}, {"id": "why", "text": "Why? Show how far he came before it stopped"}]
	screen.set_mail(mails.slice(0, 9))
	await _frames(2)
	screen.set_mail(mails)
	await _frames(3)
	var rows: Control = screen.get("_mail_rows") as Control
	var list: Control = screen.get("_mail_list") as Control
	_check(list.get_global_rect().grow(1).encloses((rows.get_child(9) as Control).get_global_rect()), "the new mail is scrolled into the list")
	_check(list.get_global_rect().encloses((screen.get("_mail_scroll") as ScrollContainer).get_v_scroll_bar().get_global_rect()), "the scroll bar is inside the list")
	await _press(rows.get_child(9) as Control, view)
	await _gap()
	_check(_button(screen, "Reply").visible and _button(screen, "Ask Micke to try").position.x > _button(screen, "Reply").get_rect().end.x, "the buttons stand after Reply")
	await _press(_button(screen, "Ask Micke to try"), view)
	await _press(_button(screen, "Why?"), view)
	_check(seen == [["m9", "try"], ["m9", "why"]], "each button gives the mail's id and its own")
	await _press(_button(screen, "Reply"), view)
	_check(_button(screen, "Ask Micke to try") == null and _button(screen, "Send") != null, "while an answer is written only Send and Cancel are there")
	await _press(_button(screen, "Cancel"), view)
	_check(_button(screen, "Ask Micke to try") != null, "Cancel brings them back")
	await _press(_button(screen, "Reply"), view)
	await _press(_button(screen, "Send"), view)
	_check(seen.back() == ["m9", "why"], "the second half of a double click on Reply sends nothing")
	await create_timer(0.5).timeout
	await _press(_button(screen, "Send"), view)
	_check(seen.back() == ["m9", "sent"], "Send still works")
	await _press(rows.get_child(8) as Control, view)
	await _frames(2)
	var pane: Control = screen.get("_mail_pane") as Control
	var body: Control = screen.get("_mail_body") as Control
	for text: String in ["Ask Micke to try", "Send him the new address", "Why? Show how far he came before it stopped"]:
		var rect: Rect2 = _button(screen, text).get_rect()
		_check(Rect2(Vector2.ZERO, pane.size).encloses(rect) and rect.position.y >= body.get_rect().end.y, "'%s' is inside the pane and below the text" % text)
	await _pc_shot(view, "mail_actions")
	await _press(rows.get_child(7) as Control, view)
	_check(_button(screen, "Ask Micke to try") == null, "a mail without buttons has none")
	view.queue_free()


# ---------------------------------------------------------------------------
# Server

func _server_window() -> void:
	var pc: Array = _make_pc()
	var view: SubViewport = pc[0]
	var screen: PcScreen = pc[1]
	await _frames(3)
	var seen: Array = []
	screen.server_connect_requested.connect(func(ip: String) -> void: seen.append(["connect", ip]))
	screen.machine_create_requested.connect(func(spec: Dictionary) -> void: seen.append(["create", spec]))
	screen.machine_change_requested.connect(func(id: String, spec: Dictionary) -> void: seen.append(["change", id, spec]))
	screen.machine_power_requested.connect(func(id: String, on: bool) -> void: seen.append(["power", id, on]))
	screen.machine_delete_requested.connect(func(id: String) -> void: seen.append(["delete", id]))
	screen.why_requested.connect(func() -> void: seen.append(["why"]))
	screen.note_requested.connect(func(id: String) -> void: seen.append(["note", id]))
	screen.set_config("192.168.1.10", "255.255.255.0", "192.168.1.1", true, "198.51.100.53")
	screen.set_features({"dns": true, "mail": true})
	screen.set_mail([{"id": "a", "from": "Micke Sandin", "subject": "any news?", "date": "Tue 5 Feb 2008 22:41", "lines": ["tja", "any news?", "/micke"]}])
	await _frames(2)
	var windows: Dictionary = screen.get("_windows") as Dictionary
	var before: Dictionary = {}
	for key: String in windows:
		before[key] = (windows[key] as Control).get_rect()
	_check((screen.get("_tasks") as Dictionary).is_empty(), "without a server the task bar has no window buttons")
	screen.set_features({"dns": true, "mail": true, "server": true})
	await _frames(2)
	var tasks: Dictionary = screen.get("_tasks") as Dictionary
	for key: String in before:
		_check((windows[key] as Control).get_rect() == before[key] and (windows[key] as Control).visible, "%s keeps its place when the server comes" % key)
	_check(tasks.size() == 4 and not (windows["server"] as Control).visible, "four task buttons, and Server waits behind its own")
	await _pc_shot(view, "taskbar")

	# Attention while the window is covered.
	screen.set_attention("server")
	await create_timer(0.2).timeout
	_check((tasks["server"] as Button).has_meta("lit") and bool((tasks["server"] as Button).get_meta("lit")), "the task button calls when its window is wanted")
	await _press(tasks["server"] as Control, view)
	var server: Control = screen.get("_server") as Control
	var address: LineEdit = server.get("_address") as LineEdit
	_check((windows["server"] as Control).visible and not (windows["console"] as Control).visible and address.has_focus() and not screen.is_processing(),
			"Server comes forward with the cursor in the address")
	await _pc_shot(view, "server_start")

	# Connecting.
	await _press(_button(server, "Connect"), view)
	_check(seen.is_empty() and _label_with(server, "address field is empty") != null, "Connect with no address says what is missing")
	await _type("192.168.x1.5", view)
	_check(address.text == "192.168.1.5", "the address takes digits and dots only")
	await _press(_button(server, "Connect"), view)
	await _press(_button(server, "Connect"), view)
	_check(seen == [["connect", "192.168.1.5"]], "Connect asks once until the answer has come")
	screen.show_server_connect({"connect": {"code": "HOST_UNREACHABLE", "title": "Nothing answers at 192.168.1.5", "text": "PC-1 asked the network who has that address, and nobody did."}})
	await create_timer(0.6).timeout
	_check(_label_with(server, "No page from 192.168.1.5") != null and _label_with(server, "nobody did") != null, "a failed connection says why")
	await _pc_shot(view, "server_no_page")
	await _press(_button(server, "Why? Show the trace"), view)
	_check(seen.back() == ["why"], "and offers the trace")
	var device: Dictionary = _server_device([])
	screen.show_server(device)
	_check(not (server.get("_page") as Control).visible, "nothing of the server shows before it is connected")
	address.grab_focus()
	await _key(KEY_ENTER, view)
	screen.show_server_connect({"code": "OK", "port": 443})
	await create_timer(0.6).timeout
	_check((server.get("_page") as Control).visible and _label_with(server, "no machines here yet") != null and _label_with(server, "Connected to 192.168.1.5") != null, "connected: the page, still empty")
	_check(not _button(server, "Change").is_visible_in_tree() and not _button(server, "Delete").is_visible_in_tree(), "with no machine there is nothing to change or delete")
	await _pc_shot(view, "server_empty")

	# A new machine.
	await _press(_button(server, "New machine"), view)
	var edits: Dictionary = server.get("_edits") as Dictionary
	var sliders: Dictionary = server.get("_sliders") as Dictionary
	_check((edits["name"] as LineEdit).has_focus(), "the form opens with the cursor in the name")
	seen.clear()
	await _press(_button(server, "Make it"), view)
	_check(seen.is_empty() and _label_with(server, "Give the machine a name") != null, "no name: said beside the name")
	await _type("Vrångbo forum åäö och mer", view)
	_check((edits["name"] as LineEdit).text == "Vrångbo forum åäö oc", "the name stops at its longest (got '%s')" % (edits["name"] as LineEdit).text)
	var memory: HSlider = sliders["memory"]
	var disk: HSlider = sliders["disk"]
	_check(memory.min_value == 64.0 and memory.max_value == 832.0 and memory.step == 64.0 and disk.min_value == 2.0 and disk.max_value == 65.0, "sizes go from the least to what is free")
	memory.value = 5000.0
	_check(memory.value == 832.0, "memory stops at what is free")
	memory.value = 64.0
	for i: int in 3:
		await _press((server.get("_slider_steps") as Dictionary)["memory"][1] as Control, view)
	await _click(disk.get_global_rect().position + Vector2(disk.size.x * 0.13, disk.size.y * 0.5), view)
	_check(memory.value == 256.0 and disk.value > 5.0 and disk.value < 16.0, "plus and the slider set the sizes (%d MB, %d GB)" % [memory.value, disk.value])
	disk.value = 10.0
	var systems: Array = _json("server")["systems"] as Array
	var rows: Dictionary = server.get("_system_rows") as Dictionary
	await _press(rows[(systems[2] as Dictionary)["id"]] as Control, view)
	_check(memory.value == 512.0 and memory.min_value == 512.0 and disk.min_value == 20.0, "a big system raises the least")
	await _pc_shot(view, "server_form_big_system")
	await _press(rows[(systems[0] as Dictionary)["id"]] as Control, view)
	memory.value = 256.0
	disk.value = 10.0
	(edits["ip"] as LineEdit).grab_focus()
	await _type("192.168.1.5", view)
	(edits["mask"] as LineEdit).grab_focus()
	await _type("255.255.255.0", view)
	(edits["gateway"] as LineEdit).grab_focus()
	await _type("192.168.1.1", view)
	await _press(_button(server, "Make it"), view)
	var spec: Dictionary = {"name": "Vrångbo forum åäö oc", "memory": 256, "disk": 10, "system": (systems[0] as Dictionary)["id"], "ip": "192.168.1.5", "mask": "255.255.255.0", "gateway": "192.168.1.1"}
	_check(seen.back() == ["create", spec], "Make it carries the whole form (got %s)" % [seen.back()])
	screen.show_server_result({"ok": false, "field": "ip", "text": "192.168.1.5 is not free. The Bergfors G140 already has that address on this network, so pick another one, for example 192.168.1.30."})
	await _frames(3)
	_check((server.get("_captions") as Dictionary)["ip"].text.begins_with("X") and _label_with(server, "is not free") != null and (edits["ip"] as LineEdit).has_focus(), "a refused address is marked at its field")
	_check((edits["name"] as LineEdit).text == spec["name"] and (edits["mask"] as LineEdit).text == "255.255.255.0", "and the rest of the form is as it was")
	_side_fits(server, "the form with a refusal")
	await _pc_shot(view, "server_form_refused")
	seen.clear()
	await _press(_button(server, "Cancel"), view)
	_check((server.get("_edits") as Dictionary).is_empty() and seen.is_empty(), "Cancel closes the form and asks for nothing")

	# One machine, made and started.
	await _press(_button(server, "New machine"), view)
	await _type("forum", view)
	await _key(KEY_ENTER, view)
	_check(str((seen.back() as Array)[0]) == "create", "Enter in the form makes the machine too")
	screen.show_server_result({"ok": true, "machine_id": "vm1"})
	device = _server_device([_machine(1, "forum", 256, 10, false)])
	screen.show_server(device)
	await _frames(2)
	_check(_label_with(server, "off until you start it") != null and (server.get("_rows") as Control).get_child_count() == 1, "the new machine is in the list and off")
	await _press(_button(server, "Start"), view)
	_check(seen.back() == ["power", "vm1", true], "Start asks for it")
	((device["machines"] as Array)[0] as Dictionary)["on"] = true
	screen.show_server_result({"ok": true})
	screen.show_server(device)
	await _frames(2)
	_check(_button(server, "Stop").is_visible_in_tree() and _label_with(server, "running") != null, "it runs, and the button says Stop")
	seen.clear()
	await _press(_button(server, "Stop"), view)
	_check(seen.is_empty(), "the second half of a double click on Start does not press Stop")
	await _press(_button(server, "Delete"), view)
	_check(seen.is_empty() and _label_with(server, "Stop it first") != null, "a running machine is not deleted, and the window says why")
	await _press(_button(server, "Change"), view)
	_check(not (server.get("_sliders") as Dictionary)["memory"].editable and _label_with(server, "Stop it to change them") != null, "a running machine keeps its sizes")
	await _gap()
	(server.get("_edits") as Dictionary)["ip"].text = "192.168.1.31"
	await _press(_button(server, "Stop"), view)
	((device["machines"] as Array)[0] as Dictionary)["on"] = false
	screen.show_server(device)
	screen.show_server_result({"ok": true})
	await _frames(2)
	sliders = server.get("_sliders") as Dictionary
	_check(sliders.has("memory") and (sliders["memory"] as HSlider).editable and (server.get("_edits") as Dictionary)["ip"].text == "192.168.1.31", "stopped from the open form, the sizes come free and what was typed stays")
	_check((sliders["disk"] as HSlider).min_value == 10.0, "the disk cannot shrink")
	(sliders["memory"] as HSlider).value = 320.0
	await _press(_button(server, "Save"), view)
	_check(seen.back() == ["change", "vm1", {"memory": 320, "disk": 10, "ip": "192.168.1.31", "mask": "255.255.255.0", "gateway": "192.168.1.1"}], "Save carries the change (got %s)" % [seen.back()])
	await _pc_shot(view, "server_change")
	screen.show_server_result({"ok": true})
	await _press(_button(server, "Delete"), view)
	_check(_label_with(server, "Delete forum?") != null and str((seen.back() as Array)[0]) == "change", "Delete asks first")
	await _pc_shot(view, "server_delete")
	await _press(_button(server, "Keep it"), view)
	_check(_label_with(server, "Delete forum?") == null and str((seen.back() as Array)[0]) == "change", "Keep it keeps it")
	await _press(_button(server, "Delete"), view)
	await _press(_button(server, "Delete it"), view)
	_check(seen.back() == ["delete", "vm1"], "Delete it asks for it")

	# Eight machines, long names, nearly full.
	var many: Array = []
	var names: PackedStringArray = [LONG_NAME, "Vrångbo forum", "gästbok", "ö", "Åsas läxhjälp", "backup", "test 2", "kaffelistan"]
	for i: int in 8:
		many.append(_machine(i + 1, names[i], 64 if i > 1 else 128, 12 if i == 0 else 6, i % 3 != 1))
	((many[2] as Dictionary))["web"] = true
	device = _server_device(many)
	screen.show_server(device)
	await _frames(3)
	var list: ScrollContainer = server.get("_list_scroll") as ScrollContainer
	_check((server.get("_rows") as Control).get_child_count() == 8 and (server.get("_rows") as Control).size.y <= list.size.y, "eight machines are in the list without scrolling")
	await _press((server.get("_rows") as Control).get_child(2) as Control, view)
	_check(_label_with(server, "It has a web page.") != null, "a click on a machine shows it")
	await _press(_button(server, "New machine"), view)
	await _frames(2)
	await _pc_shot(view, "server_eight")
	await _press((server.get("_system_rows") as Dictionary)[(systems[2] as Dictionary)["id"]] as Control, view)
	await _frames(2)
	_check(_label_with(server, "Needs 512 MB and only 192 MB is free") != null and not _button(server, "Make it").is_visible_in_tree(), "a system that does not fit says so beside the size")
	_side_fits(server, "the form with no room")
	await _pc_shot(view, "server_no_room")
	await _press((server.get("_system_rows") as Dictionary)[(systems[0] as Dictionary)["id"]] as Control, view)
	_check(_label_with(server, "is free. Pick a smaller") == null and _button(server, "Make it").is_visible_in_tree(), "and a smaller one fits again")

	# Notes, the task bar and the way out.
	await _press(server.find_child("SpaceNote", true, false) as Control, view)
	_check(seen.back() == ["note", "server_space"], "the note about the space")
	await _press((screen.get("_note_buttons") as Dictionary)["server"] as Control, view)
	_check(seen.back() == ["note", "vps"], "the note about the machines")
	await _press(tasks["mail"] as Control, view)
	_check((windows["mail"] as Control).visible and not (windows["server"] as Control).visible, "the task bar goes to Mail")
	await _press(tasks["settings"] as Control, view)
	_check((windows["settings"] as Control).visible, "and to Network settings")
	await _press(tasks["server"] as Control, view)
	_check((server.get("_side_mode") as String) == "new", "Server is as it was left")
	await _press(screen.get("_minimise") as Control, view)
	_check(not (windows["server"] as Control).visible and (windows["settings"] as Control).visible, "the button in its corner puts it away")
	await _press(tasks["console"] as Control, view)
	var console: LineEdit = screen.get("_input") as LineEdit
	console.text_submitted.emit("ping 192.168.1.5")
	await _press(tasks["server"] as Control, view)
	screen.show_ping({"code": "NO_LINK", "target": "192.168.1.5", "title": "No link"})
	await create_timer(1.0).timeout
	_check((windows["server"] as Control).visible, "an answer in the covered prompt does not pull it forward")
	await _press(tasks["server"] as Control, view)
	_check((windows["server"] as Control).visible, "Server is there after a click on it, also when it was open already")
	await _press(screen.get("_minimise") as Control, view)
	_check(console.has_focus(), "its own corner button goes back to the prompt")
	await _press(tasks["server"] as Control, view)

	# The page goes when the server does.
	screen.show_server_result({"ok": false, "code": "SERVER_UNREACHABLE", "text": "x", "connect": {"code": "NO_LINK", "title": "No cable in PC-1's network port", "text": "Plug it in."}})
	await _frames(2)
	_check(_label_with(server, "No cable in PC-1") != null and not (server.get("_page") as Control).visible, "when the server cannot be reached the page is gone and says why")
	await _press(_button(server, "Connect"), view)
	screen.show_server_connect({"code": "OK"})
	await create_timer(0.6).timeout
	device["power"] = false
	screen.show_server(device)
	_check(_label_with(server, "has been switched off") != null, "a server that is switched off takes its page with it")
	screen.set_features({"dns": true, "mail": true})
	await _frames(2)
	_check(windows.size() == 3 and (screen.get("_tasks") as Dictionary).is_empty() and (windows["console"] as Control).visible, "turned off, the window and the task buttons are gone")
	view.queue_free()


## A machine's VLAN tag: only there when the network has VLANs.
func _server_tag() -> void:
	var pc: Array = _make_pc()
	var view: SubViewport = pc[0]
	var screen: PcScreen = pc[1]
	await _frames(3)
	screen.set_features({"dns": true, "mail": true, "server": true})
	((screen.get("_tasks") as Dictionary)["server"] as Button).pressed.emit()
	await _frames(2)
	var server: Control = screen.get("_server") as Control
	var seen: Array = []
	server.connect("create_requested", func(spec: Dictionary) -> void: seen.append(spec))
	server.connect("change_requested", func(_id: String, spec: Dictionary) -> void: seen.append(spec))
	var machine: Dictionary = _machine(1, "forum", 256, 10, false)
	var device: Dictionary = _server_device([machine])
	(server.get("_address") as LineEdit).text = "192.168.1.5"
	server.call("show_server", device)
	await server.call("show_connect", {"code": "OK"})
	server.call("set_customers", [{"id": "micke", "name": "Micke"}, {"id": "zeb", "name": "Zeb"}])
	await _frames(3)
	_check(_label_with(server, "VLAN") == null, "tag: nothing about it before the network has VLANs")
	await _press(_button(server, "New machine"), view)
	var edits: Dictionary = server.get("_edits") as Dictionary
	(edits["name"] as LineEdit).text = "zeb2"
	server.call("set_features", {"vlan": true})
	await _frames(3)
	_check(edits.has("vlan") and (edits["name"] as LineEdit).text == "zeb2", "tag: the field comes into an open form, and nothing typed is lost")
	_side_fits(server, "tag: the new form")
	(edits["vlan"] as LineEdit).grab_focus()
	await _type("3x0", view)
	_check((edits["vlan"] as LineEdit).text == "30", "tag: it takes digits (%s)" % (edits["vlan"] as LineEdit).text)
	await _pc_shot(view, "server_tag_new")
	server.call("_on_send")
	_check(seen.size() == 1 and int(seen[0]["vlan"]) == 30, "tag: it goes with the rest (%s)" % [seen])
	server.call("show_result", {"ok": false, "field": "vlan", "text": "A tag is a number from 1 to 4094."})
	await _frames(2)
	_check(_label_with(server, "X  VLAN tag") != null and _label_with(server, "from 1 to 4094") != null, "tag: refused at its own field")
	(edits["vlan"] as LineEdit).clear()
	server.call("_on_send")
	_check(int(seen[1]["vlan"]) == 0, "tag: empty is no tag")
	server.call("_on_back")
	await _frames(2)
	_check(_label_with(server, "VLAN tag") != null and _label_with(server, "none") != null, "tag: a machine without one says so")
	machine["vlan"] = 20.0
	server.call("show_server", _server_device([machine]))
	await _press(_button(server, "Change"), view)
	_check((edits["vlan"] as LineEdit).text == "20", "tag: Change has the one it has")
	_side_fits(server, "tag: the change")
	await _pc_shot(view, "server_tag_change")
	server.call("set_features", {"vlan": false})
	await _frames(2)
	server.call("_on_send")
	_check(not edits.has("vlan") and not (seen[2] as Dictionary).has("vlan"), "tag: switched off, it is not asked for")
	view.queue_free()


## Everything on the right-hand side ends above the panel's edge.
func _side_fits(server: Control, what: String) -> void:
	var box: Control = server.get("_side_box") as Control
	var side: Control = server.get("_side") as Control
	_check(box.get_combined_minimum_size().y + box.position.y <= side.size.y and box.get_combined_minimum_size().x <= side.size.x - 30.0,
			"%s fits (%s in %s)" % [what, box.get_combined_minimum_size(), side.size])


func _server_device(machines: Array) -> Dictionary:
	var memory: int = 192
	var disk: int = 8
	for machine: Variant in machines:
		memory += int((machine as Dictionary)["memory"])
		disk += int((machine as Dictionary)["disk"])
	return {"name": "Bergfors G140", "power": true, "level": true, "ip": "192.168.1.5", "mask": "255.255.255.0", "gateway": "192.168.1.1", "dns": "",
		"memory": {"total": 1024, "own": 192, "used": memory, "free": 1024 - memory},
		"disk": {"total": 73, "own": 8, "used": disk, "free": 73 - disk}, "machines": machines}


func _machine(number: int, name_text: String, memory: int, disk: int, on: bool) -> Dictionary:
	return {"id": "vm%d" % number, "name": name_text, "memory": memory, "disk": disk, "system": "barkbat", "on": on,
		"ip": "192.168.1.%d" % (29 + number), "mask": "255.255.255.0", "gateway": "192.168.1.1", "web": false}


func _make_pc() -> Array:
	var view := SubViewport.new()
	view.size = Vector2i(1280, 1024)
	view.disable_3d = true
	view.gui_embed_subwindows = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var screen: PcScreen = Screen.new()
	screen.size = Vector2(1280, 1024)
	view.add_child(screen)
	return [view, screen]


# ---------------------------------------------------------------------------
# Tools

func _firm(day: int) -> Dictionary:
	return {"day": day, "money": 5905, "loan": 0, "name": "", "orders": [], "invoices": [], "customers": {"micke": {"state": "reached", "price": 199}}}


func _json(file: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string("res://data/%s.json" % file)) as Dictionary


func _check(ok: bool, what: String) -> void:
	_checks += 1
	if not ok:
		_failures.append(what)


func _frames(count: int) -> void:
	for i: int in count:
		await process_frame


func _settle() -> void:
	await create_timer(0.3).timeout
	await process_frame


func _close(sheet: Control) -> void:
	sheet.call("close_sheet")
	await create_timer(0.15).timeout
	_check(not sheet.visible, "the sheet closes")
	sheet.queue_free()
	await process_frame


## The sheet's paper is as big as what is on it, and fits the screen.
func _inside(sheet: Control, what: String) -> void:
	var paper: Control = sheet.get_child(0) as Control
	var margin: Control = paper.get_child(0) as Control
	_check(margin.get_combined_minimum_size().y <= paper.size.y + 1.0 and Rect2(Vector2.ZERO, sheet.size).encloses(paper.get_rect()), "%s: everything is on the paper" % what)


func _press(control: Control, view: SubViewport = null) -> void:
	if control == null:
		_check(false, "a control that should be there is missing")
		return
	await _click(control.get_global_rect().get_center(), view)


func _click(at: Vector2, view: SubViewport = null) -> void:
	var where: SubViewport = view if view != null else _view
	for down: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		event.position = at
		event.global_position = at
		where.push_input(event, true)
		await process_frame


func _type(text: String, view: SubViewport = null) -> void:
	for i: int in text.length():
		for down: bool in [true, false]:
			var event := InputEventKey.new()
			event.unicode = text.unicode_at(i)
			event.pressed = down
			(view if view != null else _view).push_input(event, true)
	await _frames(2)


func _key(code: Key, view: SubViewport = null) -> void:
	for down: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.pressed = down
		(view if view != null else _view).push_input(event, true)
	await _frames(2)


func _button(node: Node, text: String) -> Button:
	for child: Node in node.get_children():
		var button := child as Button
		if button != null and button.text == text:
			return button
		var deeper: Button = _button(child, text)
		if deeper != null:
			return deeper
	return null


func _label_with(node: Node, text: String) -> Label:
	for child: Node in node.get_children():
		var label := child as Label
		if label != null and label.is_visible_in_tree() and label.text.contains(text):
			return label
		var deeper: Label = _label_with(child, text)
		if deeper != null:
			return deeper
	return null


func _save(texture: ViewportTexture, file: String) -> void:
	texture.get_image().save_png(_shots.path_join(file + ".png"))


func _shot(file: String) -> void:
	if _shots == "":
		return
	for seen: Vector2i in [Vector2i(1920, 1080), Vector2i(3440, 1440), Vector2i(3840, 2160)]:
		var high: int = seen.y
		_view.size = seen
		_view.size_2d_override = Vector2i(roundi(1080.0 * float(seen.x) / float(seen.y)), 1080)
		_view.size_2d_override_stretch = true
		await _frames(4)
		await RenderingServer.frame_post_draw
		_save(_view.get_texture(), "%s_%d" % [file, high])
	_view.size = Vector2i(1920, 1080)
	_view.size_2d_override = Vector2i(1920, 1080)
	await _frames(2)


## The monitor as big as it is when the player sits at it.
func _pc_shot(view: SubViewport, file: String) -> void:
	if _shots == "":
		return
	var picture := TextureRect.new()
	picture.texture = view.get_texture()
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	picture.size = Vector2(1161, 929)
	picture.position = Vector2(380, 75)
	_holder.add_child(picture)
	await _shot(file)
	picture.queue_free()
	await process_frame
