extends "res://tests/case.gd"
## What a page says is wrong is about what was typed then. When the player types something else, the
## cross, the red numbers and the sentence go, and nothing on the page moves while it happens.

const Router5 := preload("res://ui/sheets/router5_sheet.gd")
const Router := preload("res://ui/sheets/router_sheet.gd")
const Switch := preload("res://ui/sheets/switch_sheet.gd")


func _is_red(edit: LineEdit) -> bool:
	return edit.has_theme_color_override("font_color")


func _change(edit: LineEdit, text: String) -> void:
	edit.text = text
	edit.text_changed.emit(text)


func test_every_page_of_the_new_router() -> void:
	var sheet: Sheet = Router5.new() as Sheet
	sheet.call("set_features", {"dhcp": true, "outside": true, "second": true, "nets": true})
	for page: Array in [["lan", "_lan", "ip"], ["internet", "_wan", "gateway"], ["dhcp", "_dhcp", "last"], ["second", "_second", "ip"],
			["rule", "_rule", "to_ip"], ["net", "_net", "ip"], ["net", "_net", "mask"]]:
		sheet.set("_asked", page[0])
		sheet.call("show_result", {"ok": false, "field": page[2], "text": "That overlaps another network."})
		var form: Dictionary = sheet.get(page[1])
		var entry: Dictionary = form[page[2]]
		var sentence := sheet.get(str(page[1]) + "_problem") as Label
		var called: String = "%s, %s" % [page[0], page[2]]
		check((entry["mark"] as Control).visible and _is_red(entry["edit"]) and sentence.visible and sentence.modulate.a == 1.0, called + ": it is shown first")
		_change(entry["edit"], "192.168.10.1")
		check(not (entry["mark"] as Control).visible, called + ": the cross goes")
		check(not _is_red(entry["edit"]), called + ": the number is not red any more")
		check(sentence.modulate.a == 0.0, called + ": the sentence goes")
		check(sentence.visible, called + ": and keeps its room")
		equal((sheet.get("_status") as Label).text, "", called + ": the line at the bottom goes too")
		sheet.set("_asked", page[0])
		sheet.call("show_result", {"ok": false, "field": page[2], "text": "Still wrong."})
		check(sentence.modulate.a == 1.0 and sentence.text == "Still wrong.", called + ": the next answer is seen")
	sheet.free()


func test_another_name_does_not_mend_an_address() -> void:
	var sheet: Sheet = Router5.new() as Sheet
	sheet.call("set_features", {"nets": true})
	sheet.set("_asked", "net")
	sheet.call("show_result", {"ok": false, "field": "ip", "text": "That overlaps another network."})
	var form: Dictionary = sheet.get("_net")
	_change((form["name"] as Dictionary)["edit"], "Servers")
	check(((form["ip"] as Dictionary)["mark"] as Control).visible, "the cross stays at the address")
	sheet.free()


func test_the_switch() -> void:
	var sheet: Sheet = Switch.new() as Sheet
	sheet.call("_mark", "number", "There is already a VLAN 10.")
	var number := sheet.get("_number") as LineEdit
	var sentence := sheet.get("_problem") as Label
	check(_is_red(number) and sentence.modulate.a == 1.0, "it is shown first")
	check(sentence.get_index() > (sheet.get("_add") as Control).get_parent().get_index(), "under the button, which stays where it is")
	_change(number, "20")
	check(not _is_red(number) and not (sheet.get("_number_mark") as Control).visible, "the red goes")
	check(sentence.modulate.a == 0.0 and sentence.visible, "the sentence goes and keeps its room")
	sheet.free()


func test_the_old_router() -> void:
	var sheet: Sheet = Router.new() as Sheet
	sheet.call("open_router", device(host(), "router"))
	sheet.call("show_problem", "eth0", "ip", "That is not an address.")
	var edit: LineEdit = ((sheet.get("_rows") as Dictionary)["eth0"] as Dictionary)["ip"]
	check(_is_red(edit), "it is shown first")
	_change(edit, "192.168.1.1")
	check(not _is_red(edit) and (sheet.get("_problems") as Dictionary).is_empty(), "the red goes")
	sheet.free()


## Button and mouse meet only when the paper does not jump as a sentence comes and goes.
func test_a_paper_that_grows_a_little_keeps_its_top() -> void:
	var sheet: Sheet = Sheet.new()
	sheet.size = Vector2(1920, 1080)
	sheet.sheet_size = Vector2(800, 500)
	sheet.open_sheet()
	var paper := sheet.get("_paper") as Control
	var top: float = paper.position.y
	sheet.sheet_size.y = 560
	sheet.refit()
	equal(paper.position.y, top, "with one sentence more")
	sheet.sheet_size.y = 900
	sheet.refit()
	check(paper.position.y < top, "a taller page is moved up")
	sheet.sheet_size.y = 500
	sheet.refit()
	equal(paper.position.y, top, "and back again")
	sheet.free()
