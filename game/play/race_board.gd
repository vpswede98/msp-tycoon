class_name RaceBoard
extends SubViewport
## What the projector in the horse box throws on the sheet: the page Micke has made for himself in a spreadsheet, with the clock in the largest letters it
## would give him. It is filled in by hand on Fridays and by the timing box today.

const SIZE := Vector2i(1024, 896)
const PAPER := Color("f4f5f1")
const LINES := Color("b9bdb8")
const HEADS := Color("d8dcd6")
const INK := Color("16181a")
const RED := Color("a3261b")
const GREEN := Color("1f6b34")
const ROW := 58.0
const LEFT := 44.0
const COLUMNS: Array[float] = [44.0, 170.0, 300.0, 660.0, 1024.0]

var heat: int = 1
var clock: String = "0:00.0"
var note: String = ""
var date: String = ""                 ## "Saturday 18 April", for the name he has given the page
var rows: Array[Dictionary] = []      ## {"car", "driver", "time"} in the order they came in
var winners: Array[Dictionary] = []   ## {"heat", "winner", "time"}
var _words: Dictionary
var _page: Control
var _drawn: String = ""


func _init() -> void:
	size = SIZE
	disable_3d = true
	render_target_update_mode = SubViewport.UPDATE_ONCE
	_words = RaceDay.words()["play"]["board"]
	_page = Control.new()
	_page.size = Vector2(SIZE)
	_page.draw.connect(_draw_page)
	add_child(_page)


## Draws it again when something on it has changed.
func refresh() -> void:
	var now: String = str([heat, clock, note, rows, winners])
	if now == _drawn:
		return
	_drawn = now
	_page.queue_redraw()
	render_target_update_mode = SubViewport.UPDATE_ONCE


func _text(font: Font, at: Vector2, text: String, high: int, colour: Color = INK, wide: float = -1.0, side: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> void:
	_page.draw_string(font, at, text, side, wide, high, colour)


func _draw_page() -> void:
	var font: Font = PaperTheme.ui_font()
	var wide: float = SIZE.x
	_page.draw_rect(Rect2(Vector2.ZERO, SIZE), PAPER)
	# The edge of the page with its letters and numbers, as those programs have.
	_page.draw_rect(Rect2(0, 0, wide, 34), HEADS)
	_page.draw_rect(Rect2(0, 0, LEFT, SIZE.y), HEADS)
	for i: int in 4:
		_text(font, Vector2(COLUMNS[i], 25), "ABCD"[i], 20, Color("4d5450"), COLUMNS[i + 1] - COLUMNS[i], HORIZONTAL_ALIGNMENT_CENTER)
	var y: float = 34.0
	var number: int = 1
	for high: float in [ROW, 210.0, ROW, ROW, ROW, ROW, ROW, ROW, ROW, ROW, ROW, ROW, ROW]:
		_page.draw_line(Vector2(0, y), Vector2(wide, y), LINES, 1.5)
		_text(font, Vector2(0, y + minf(high, ROW) * 0.66), str(number), 20, Color("4d5450"), LEFT, HORIZONTAL_ALIGNMENT_CENTER)
		y += high
		number += 1
	for i: int in 4:
		_page.draw_line(Vector2(COLUMNS[i], 34.0 if i == 0 else 34.0 + ROW + 210.0), Vector2(COLUMNS[i], SIZE.y), LINES, 1.5)
	var called: String = str(_words["final"]) if heat == 4 else "%s %d" % [_words["heat"], heat]
	_text(font, Vector2(LEFT + 14, 34 + 43), called, 40)
	_text(font, Vector2(LEFT, 34 + 43), str(_words["title"]).format({"date": "_".join(date.to_lower().split(" ").slice(1))}), 26, Color("6a706b"), wide - LEFT - 16, HORIZONTAL_ALIGNMENT_RIGHT)
	if note != "":
		_text(font, Vector2(LEFT, 34 + ROW + 126), note, 52, RED, wide - LEFT, HORIZONTAL_ALIGNMENT_CENTER)
	else:
		_text(font, Vector2(LEFT, 34 + ROW + 176), clock, 196, INK, wide - LEFT, HORIZONTAL_ALIGNMENT_CENTER)
	y = 34.0 + ROW + 210.0
	_row(font, y, [_words["place"], _words["car"], _words["driver"], _words["time"]], Color("6a706b"))
	for i: int in rows.size():
		y += ROW
		_row(font, y, [str(i + 1), rows[i]["car"], rows[i]["driver"], rows[i]["time"]], INK)
	y = 34.0 + ROW + 210.0 + ROW * 6.0
	_row(font, y, [_words["winners"], "", "", ""], Color("6a706b"))
	for i: int in mini(winners.size(), 4):
		y += ROW
		_row(font, y, [winners[i]["heat"], "", winners[i]["winner"], winners[i]["time"]], GREEN)


func _row(font: Font, y: float, texts: Array, colour: Color) -> void:
	for i: int in texts.size():
		_text(font, Vector2(COLUMNS[i] + 14, y + 41), str(texts[i]), 34, colour)
