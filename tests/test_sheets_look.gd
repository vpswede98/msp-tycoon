extends "res://tests/case_firm.gd"
## What two sheets look like: nothing in the cash book's month is cut off or written smaller than the rest, and a list that falls down is made of the same paper as its sheet.

const MonthSheet := preload("res://ui/sheets/month_sheet.gd")
const PaperTheme := preload("res://ui/paper_theme.gd")


func test_no_line_of_the_month_is_cut_off() -> void:
	var texts: Array = ["Gästrike Stadsnät, Företag at Storgatan 18 for February", "Zeb's server in February. It is part of his pay, so he doesn't pay his 149 kr",
			"Datorhallen, router, switch and wireless box for Sippbacken", "Electricity for the server, February"]
	var sheet := MonthSheet.new()
	sheet._words = JSON.parse_string(FileAccess.get_file_as_string("res://data/month.json"))
	sheet._fill_ledger({"in": 0, "out": 400, "lines": texts.map(func(text: String) -> Dictionary: return {"text": text, "amount": -100})})
	var room: float = MonthSheet.PAGE_WIDTH - MonthSheet.MARGINS - MonthSheet.COLUMNS[0] - MonthSheet.COLUMNS[2] - MonthSheet.COLUMNS[3]
	var all := PackedStringArray()
	for row: Node in sheet._ledger.get_children():
		var cell := row.get_child(1).get_child(0) as Label
		check(not cell.has_theme_font_size_override("font_size"), "one size of writing: " + cell.text)
		check(PaperTheme.hand_font().get_string_size(cell.text, HORIZONTAL_ALIGNMENT_LEFT, -1, PaperTheme.SIZE_HAND_SMALL).x <= room, "there is room for it: " + cell.text)
		all.append(cell.text.strip_edges())
	for text: String in texts:
		check(" ".join(all).contains(text), "all of it is there: " + text)
	sheet.free()


func test_a_list_is_made_of_paper() -> void:
	var look: Theme = PaperTheme.make()
	for what: Array in [["panel", "PopupMenu"], ["hover", "PopupMenu"], ["normal", "OptionButton"]]:
		check(look.has_stylebox(what[0], what[1]), "%s of a %s" % what)
	check(look.has_icon("arrow", "OptionButton") and look.get_color("font_color", "PopupMenu") == PaperTheme.MARKER_BLACK, "with ink on it")
