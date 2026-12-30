class_name PatientWindow
extends Panel
## Patients: the program the reception writes in, from the same small firm as the one that copies. Its pages are windows of their own on a grey
## floor. Elin Norrby's page is the one that is open. A page that has been put back from a copy lies beside it, and nothing is written over.
## The words are in data/copies.json, and what stands on the two pages in data/care_talk.json. CareWindow puts it on the screen.

signal closed

const INK := Color("1b1a18")
const QUIET := Color("3b3933")
const PAPER := Color("fbfaf6")
const FLOOR := Color("8b897f")
const LINE := Color("a19c90")
const GREEN := Color("3f5b45")        ## this program's own colour
const FLOOR_TOP := 112.0
const PAGE := Vector2(570, 566)
const TITLE := 34.0

var _pc: Control
var _words: Dictionary = {}
var _care: Dictionary = {}
var _today: int = 0
var _floor: Control
var _back: Dictionary = {}            ## {"night", "old", "place"}: the page that was put back last
var _last_visit: int = 0


func setup(screen: PcScreen, room: Rect2) -> void:
	_pc = screen
	_words = CopyWork.facts()["patients"]
	add_theme_stylebox_override("panel", screen._raised(PcScreen.FRAME))
	position = room.position
	size = room.size
	visible = false
	var bar := ColorRect.new()
	bar.color = PcScreen.TITLE
	bar.position = Vector2(6, 6)
	bar.size = Vector2(size.x - 12.0, 38)
	add_child(bar)
	bar.add_child(screen._label(str(_words["title"]), screen._ui_bold, 22, Color.WHITE, Vector2(10, 5)))
	var shut: Button = screen._button(str(_words["close"]), Rect2(bar.size.x - 101.0, 3, 98, 32))
	shut.pressed.connect(func() -> void:
		_pc._on_any_click()
		close())
	bar.add_child(shut)
	var mark := Mark.new()
	mark.position = Vector2(20, 60)
	add_child(mark)
	add_child(screen._label(str(_words["make"]), screen._ui_bold, 22, GREEN, Vector2(76, 53)))
	add_child(screen._label(str(_words["maker"]), screen._ui_font, 16, QUIET, Vector2(76, 81)))
	_floor = Panel.new()
	_floor.add_theme_stylebox_override("panel", screen._sunken(FLOOR, PcScreen.FRAME_DARK))
	_floor.position = Vector2(10, FLOOR_TOP)
	_floor.size = Vector2(size.x - 20.0, size.y - FLOOR_TOP - 10.0)
	_floor.clip_contents = true
	add_child(_floor)


## `care` is firm.care from the state.
func show_state(care: Dictionary, today: int) -> void:
	_care = care
	_today = today
	_last_visit = CopyWork.last_visit(care)
	if visible:
		_fill()


## A page has come from a copy: `night` is the day it was copied, and `place` where from.
func put_back(night: int, old: bool, place: String) -> void:
	_back = {"night": night, "old": old, "place": place}
	if visible:
		_fill()


func open() -> void:
	visible = true
	move_to_front()
	var focused: Control = get_viewport().gui_get_focus_owner()
	if focused != null:
		focused.release_focus()
	_fill()


func close() -> void:
	visible = false
	closed.emit()


func _fill() -> void:
	for child: Node in _floor.get_children():
		_floor.remove_child(child)
		child.queue_free()
	if CareWindow.is_gone(_care):
		var none: Label = _pc._label(str(OutWork.read_file("res://data/night_words.json")["restore"]["no_page"]), _pc._ui_bold, 22, Color.WHITE, Vector2(24, 24))
		_floor.add_child(none)
		return
	# The page in use is where Birgitta left it. The other one opens lower and to the right, as a new window does.
	_page(Vector2(16, 18), is_old_page(_care, {}), {})
	if not _back.is_empty():
		_page(Vector2(_floor.size.x - PAGE.x - 14.0, minf(74.0, _floor.size.y - PAGE.y - 12.0)), is_old_page(_care, _back), _back)


## Whether Elin Norrby is eleven on this page. `back` is what was put back, or {} for the page in use: that one is from the disk in the drawer
## too when all the records are.
static func is_old_page(care: Dictionary, back: Dictionary) -> bool:
	var night: Dictionary = care.get("night", {})
	if back.is_empty():
		return CopyWork.is_from_old(night)
	return bool(back["old"]) or CopyWork.is_copy_of_old(night, int(back["night"]))


func _page(at: Vector2, is_old: bool, back: Dictionary) -> void:
	var page := Panel.new()
	page.add_theme_stylebox_override("panel", _pc._raised(PcScreen.FRAME))
	page.position = at
	page.size = PAGE
	_floor.add_child(page)
	var bar := ColorRect.new()
	bar.color = PcScreen.TITLE if not back.is_empty() or _back.is_empty() else PcScreen.TITLE_IDLE
	bar.position = Vector2(5, 5)
	bar.size = Vector2(PAGE.x - 10.0, TITLE)
	page.add_child(bar)
	var which: String = str(_words["in_use"]) if back.is_empty() else str(_words["from_copy"]).format({"night": CareWindow.date_of(int(back["night"]), _today)})
	bar.add_child(_pc._label("%s  (%s)" % [_words["name"], which], _pc._ui_bold, 20, Color.WHITE, Vector2(10, 4)))
	var sheet := Panel.new()
	sheet.add_theme_stylebox_override("panel", _pc._sunken(PAPER, PcScreen.FRAME_DARK))
	sheet.position = Vector2(8, TITLE + 10.0)
	sheet.size = Vector2(PAGE.x - 16.0, PAGE.y - TITLE - 62.0)
	page.add_child(sheet)
	var words: Dictionary = Care.words()["pages"]["patient"]
	sheet.add_child(_pc._label(str(words["title"]), _pc._ui_bold, 28, INK, Vector2(18, 12)))
	var rows: Array = [[_words["born"], _words["born_on"]]]
	var notes: PackedStringArray = PackedStringArray()
	for raw: Variant in words["lines_old" if is_old else "lines_new"]:
		var text: String = str(raw).format({"last_visit": GameDate.of(_last_visit)["text"]})
		if text.contains(": "):
			rows.append([text.get_slice(": ", 0), text.get_slice(": ", 1)])
		else:
			notes.append(text)
	var y: float = 58.0
	for row: Array in rows:
		sheet.add_child(_pc._label(str(row[0]), _pc._ui_font, 20, QUIET, Vector2(18, y)))
		sheet.add_child(_pc._label(str(row[1]), _pc._ui_bold, 20, INK, Vector2(140, y)))
		y += 32.0
	sheet.add_child(_pc._label(str(_words["teeth"]), _pc._ui_font, 20, QUIET, Vector2(18, y + 12.0)))
	var teeth := Teeth.new()
	teeth.font = _pc._ui_font
	teeth.facts = _words["old" if is_old else "new"]
	teeth.names = [_words["milk"], _words["brace"]]
	teeth.position = Vector2(18, y + 44.0)
	teeth.size = Vector2(sheet.size.x - 36.0, 148)
	sheet.add_child(teeth)
	y += 200.0
	sheet.add_child(_pc._label(str(_words["notes"]), _pc._ui_font, 20, QUIET, Vector2(18, y)))
	var note: Label = _pc._label(" ".join(notes), _pc._ui_bold, 20, INK, Vector2(140, y))
	note.size = Vector2(sheet.size.x - 160.0, 60)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sheet.add_child(note)
	var foot: Label = _pc._label(str(_words["foot_in_use"]) if back.is_empty() else str(_words["foot_copy"]).format(back), _pc._ui_font, 17, INK, Vector2(14, PAGE.y - 48.0))
	foot.size = Vector2(PAGE.x - 28.0, 44)
	foot.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	foot.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	page.add_child(foot)


## The maker's mark: a card from a card index, with its tab.
class Mark:
	extends Control

	func _init() -> void:
		size = Vector2(46, 38)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		draw_colored_polygon(PackedVector2Array([Vector2(8, 0), Vector2(22, 0), Vector2(26, 7), Vector2(44, 7), Vector2(44, 12), Vector2(8, 12)]), Color("a9b8a6"))
		draw_rect(Rect2(2, 8, 38, 28), PAPER)
		draw_rect(Rect2(2, 8, 38, 28), GREEN, false, 2.0)
		draw_rect(Rect2(2, 8, 38, 7), GREEN)
		for y: float in [21.0, 27.0]:
			draw_line(Vector2(8, y), Vector2(33.0 if y < 25.0 else 24.0, y), GREEN, 2.0)


## Every tooth by its number, the way dentists write them: the upper row above the lower, the patient's right on the left.
class Teeth:
	extends Control

	const TALL := 40.0
	var font: Font
	var facts: Dictionary = {}
	var names: Array = []

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var step: float = floorf((size.x - 8.0) / 16.0)
		var ends: Array = facts["brace"]
		for row: int in 2:
			var teeth: Array = facts["upper" if row == 0 else "lower"]
			var y: float = float(row) * (TALL + 8.0) + (6.0 if row == 0 else 6.0)
			for i: int in teeth.size():
				var number: String = str(teeth[i])
				if number == "":
					continue
				var is_milk: bool = number.to_int() >= 50
				var box := Rect2(step * float(i) + (8.0 if i > 7 else 0.0) + 1.0, y, step - 2.0, TALL)
				if is_milk:
					box = box.grow_individual(-3, -5 if row == 0 else 0, -3, 0 if row == 0 else -5)
				draw_rect(box, Color("d9cfae") if is_milk else Color.WHITE)
				draw_rect(box, LINE if is_milk else QUIET, false, 1.0 if is_milk else 2.0)
				draw_string(font, Vector2(box.position.x, y + 27.0), number, HORIZONTAL_ALIGNMENT_CENTER, box.size.x, 16, INK)
			if row == 0 and not ends.is_empty():
				var from: float = (float(teeth.find(ends[0])) + 0.5) * step
				var to: float = (float(teeth.find(ends[1])) + 0.5) * step + 8.0
				draw_line(Vector2(from, y + 7.0), Vector2(to, y + 7.0), GREEN, 2.0)
				for i: int in range(teeth.find(ends[0]), teeth.find(ends[1]) + 1):
					draw_rect(Rect2((float(i) + 0.5) * step + (8.0 if i > 7 else 0.0) - 4.0, y + 3.0, 8, 8), GREEN)
		var middle: float = step * 8.0 + 4.0
		draw_line(Vector2(middle, 0), Vector2(middle, TALL * 2.0 + 20.0), LINE, 1.0)
		var foot: float = TALL * 2.0 + 36.0
		if not ends.is_empty():
			draw_line(Vector2(0, foot), Vector2(28, foot), GREEN, 2.0)
			draw_rect(Rect2(10, foot - 4.0, 8, 8), GREEN)
			draw_string(font, Vector2(38, foot + 6.0), str(names[1]), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, QUIET)
		elif (facts["upper"] as Array).any(func(number: String) -> bool: return number.to_int() >= 50):
			draw_rect(Rect2(4, foot - 10.0, 18, 20), Color("d9cfae"))
			draw_rect(Rect2(4, foot - 10.0, 18, 20), LINE, false, 1.0)
			draw_string(font, Vector2(38, foot + 6.0), str(names[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, QUIET)
