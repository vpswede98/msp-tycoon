class_name OfficeCopies
extends Panel
## Copies on the computer in our office, the same program from Falun as the clinic has: what is copied, where it goes, and how the last nights went. It is
## there from the evening the office reached the garage. It shows firm.roofs from the state, and there is nothing in it to change.

const SLOT := "copies"
const BRICK := Color("8c3b2a")        ## the maker's colour
const INK := Color("1b1a18")
const QUIET := Color("3b3933")
const BAD := Color("8a1a0e")
const PAPER := Color("fbfaf6")
const HEAD := Color("d6d2c8")
const LINE := Color("a19c90")
const SIZE := Vector2(760, 520)
const TABLE_TOP := 176.0
const HEAD_ROW := 32.0
const ROW := 34.0
const COLUMNS: PackedFloat32Array = [0.03, 0.46, 0.70]  ## where each begins, of the table's width

var _pc: PcScreen
var _words: Dictionary = {}
var _where: Label
var _foot: Label
var _table: Nights
var _task: Button


static func attach(screen: PcScreen) -> OfficeCopies:
	var window := OfficeCopies.new()
	window._setup(screen)
	return window


func _setup(screen: PcScreen) -> void:
	_pc = screen
	_words = Roofs.words()["copies"]
	add_theme_stylebox_override("panel", screen._raised(PcScreen.FRAME))
	size = Vector2(minf(SIZE.x, screen.size.x - PcScreen.EDGE * 2.0), minf(SIZE.y, screen.size.y - PcScreen.TASKBAR - PcScreen.EDGE * 2.0))
	position = Vector2(PcScreen.EDGE, PcScreen.EDGE)
	visible = false
	screen.add_child(self)
	var bar := ColorRect.new()
	bar.color = PcScreen.TITLE
	bar.position = Vector2(6, 6)
	bar.size = Vector2(size.x - 12.0, 38)
	add_child(bar)
	bar.add_child(screen._label(str(_words["title"]), screen._ui_bold, 22, Color.WHITE, Vector2(10, 5)))
	var shut: Button = screen._button(str(_words["close"]), Rect2(bar.size.x - 101.0, 3, 98, 32))
	shut.pressed.connect(close)
	bar.add_child(shut)
	var program: Dictionary = CopyWork.facts()["window"]
	add_child(screen._label(str(program["make"]), screen._ui_bold, 22, BRICK, Vector2(20, 53)))
	add_child(screen._label(str(program["maker"]), screen._ui_font, 16, QUIET, Vector2(20, 81)))
	add_child(screen._label(str(_words["what"]).format({"gb": Roofs.value("copy")["gb"]}), screen._ui_bold, 20, INK, Vector2(20, 110)))
	_where = screen._label("", screen._ui_font, 20, INK, Vector2(20, 138))
	add_child(_where)
	_table = Nights.new()
	_table.font = screen._ui_font
	_table.bold = screen._ui_bold
	_table.heads = _words["columns"]
	_table.position = Vector2(12, TABLE_TOP)
	_table.size = Vector2(size.x - 24.0, HEAD_ROW + ROW * float(Roofs.value("copy")["keeps"]))
	add_child(_table)
	_foot = screen._label("", screen._ui_font, 18, INK, Vector2(20, TABLE_TOP + _table.size.y + 8.0))
	_foot.size = Vector2(size.x - 40.0, 54)
	_foot.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_foot)
	_task = screen._button(str(_words["title"]), Rect2())
	_task.pressed.connect(func() -> void:
		if visible and screen.is_in_front(self):
			close()
		else:
			open())
	screen.hang_task(SLOT, _task, 150.0)
	_paint_task()


func open() -> void:
	visible = true
	move_to_front()
	_paint_task()


func close() -> void:
	visible = false
	_paint_task()


func _paint_task() -> void:
	_task.add_theme_stylebox_override("normal", _pc._sunken(PcScreen.FRAME_LIGHT, PcScreen.FRAME_DARK) if visible else _pc._raised(PcScreen.FRAME))
	_task.add_theme_font_override("font", _pc._ui_bold if visible else _pc._ui_font)


## `roofs` is firm.roofs from the state, and `server` what the server in the garage is called.
func show_state(roofs: Dictionary, server: String) -> void:
	_where.text = str(_words["where"]).format({"at": Roofs.value("copy")["at"], "server": server, "ip": roofs["server_ip"]})
	var rows: Array = (roofs["nights"] as Array).duplicate()
	rows.reverse()
	_table.show_rows(rows.map(row_of))
	_foot.text = foot_of(roofs)


## One night: [the morning after it, how long it took, how it went, and whether that is bad].
static func row_of(night: Dictionary) -> Array:
	var words: Dictionary = Roofs.words()["copies"]
	var state: String = str(night["state"])
	var took: String = "" if state == RoofWay.NIGHT_NONE else RoofWay.took(int(night["minutes"]))
	return [str(GameDate.of(int(night["day"]))["text"]), took, str(words[state]).format({"share": int(night["share"])}), state != RoofWay.NIGHT_DONE]


## What there is to say about it now. When it would not get there tonight, that comes first.
static func foot_of(roofs: Dictionary) -> String:
	var words: Dictionary = Roofs.words()["copies"]
	if not bool((roofs["copy"] as Dictionary)["ok"]):
		return str(words["broken"]).format({"why": roofs["copy"]["plain"]}).strip_edges()
	var nights: Array = roofs["nights"]
	if nights.is_empty():
		return str(words["first"]).format({"at": Roofs.value("copy")["at"]})
	return str(words["part_foot"]).format({"until": Roofs.value("copy")["until"]}) if str(nights[-1]["state"]) == RoofWay.NIGHT_PART else ""


## The nights, the last one first.
class Nights:
	extends Control

	var font: Font
	var bold: Font
	var heads: Array = []
	var _rows: Array = []

	func show_rows(rows: Array) -> void:
		_rows = rows
		queue_redraw()

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), PAPER)
		draw_rect(Rect2(0, 0, size.x, HEAD_ROW), HEAD)
		for i: int in heads.size():
			var x: float = COLUMNS[i] * size.x
			draw_string(font, Vector2(x, 23), str(heads[i]), HORIZONTAL_ALIGNMENT_LEFT, -1, 18, QUIET)
			if i > 0:
				draw_line(Vector2(x - 10.0, 4), Vector2(x - 10.0, HEAD_ROW - 4.0), LINE, 1.0)
		draw_line(Vector2(0, HEAD_ROW), Vector2(size.x, HEAD_ROW), LINE, 1.0)
		for i: int in _rows.size():
			var y: float = HEAD_ROW + ROW * float(i)
			if i > 0:
				draw_line(Vector2(12, y), Vector2(size.x - 12.0, y), Color(LINE, 0.4), 1.0)
			for column: int in 3:
				var is_bad: bool = column == 2 and bool(_rows[i][3])
				draw_string(bold if i == 0 or is_bad else font, Vector2(COLUMNS[column] * size.x, y + 24.0), str(_rows[i][column]), HORIZONTAL_ALIGNMENT_LEFT, -1, 19, BAD if is_bad else INK)
		draw_rect(Rect2(Vector2.ZERO, size), PcScreen.FRAME_DARK, false, 2.0)
