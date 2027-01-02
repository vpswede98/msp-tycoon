class_name PhoneDrawing
extends SpringDrawing
## The papers of the week with the phone: the letter about the street and its envelope, the two bills it came between, the paper with seven days on it, and the strip under
## the lamp in the window. The network's letter was printed for a whole street at once, and looks like it.

const NET_BLUE := Color("2f5a70")
const PALE := Color(0.16, 0.15, 0.14, 0.62)
const ROTA := Vector2(210, 297)
const STRIP := Vector2(300, 140)
const DAY_X := 18.0
const FIRST_X := 56.0                   ## where Jocke wrote the first name
const NEXT_X := 116.0                   ## and where there is room for another one
const ROW_FROM := 78.0
const ROW := 30.0


static func of(its_what: String, millimetres: Vector2, its_words: Dictionary, its_paper: Color) -> PhoneDrawing:
	var drawing := PhoneDrawing.new()
	drawing.what = its_what
	drawing.words = its_words
	drawing.paper = its_paper
	drawing.size = millimetres * MM
	drawing.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return drawing


# ---------------------------------------------------------------------------
# The post

## One line in, and three out of it.
func _net_mark(at: Vector2, scale_by: float) -> void:
	draw_set_transform(at * MM, 0.0, Vector2.ONE * MM * scale_by)
	draw_line(Vector2(0, 5), Vector2(5, 5), NET_BLUE, 1.0, true)
	for end: float in [0.6, 5.0, 9.4]:
		draw_polyline(PackedVector2Array([Vector2(5, 5), Vector2(7.5, end), Vector2(12, end)]), NET_BLUE, 1.0, true)
	draw_circle(Vector2(5, 5), 1.5, NET_BLUE)
	draw_set_transform(Vector2.ZERO)


## An envelope with a window, as everything comes that nobody has written by hand.
func _window(lines: Array) -> void:
	draw_rect(Rect2(_mm(70, 52), _mm(80, 34)), Color("f3f1ea"))
	draw_rect(Rect2(_mm(70, 52), _mm(80, 34)), Color(0.3, 0.28, 0.24, 0.45), false, 0.3 * MM)
	for i: int in lines.size():
		_print(str(lines[i]), 75, 64 + 7.5 * float(i), 5.0, TYPED_INK)
	draw_colored_polygon(PackedVector2Array([_mm(100, 52), _mm(110, 52), _mm(94, 86), _mm(84, 86)]), Color(1, 1, 1, 0.18))


func _paid_for() -> void:
	draw_rect(Rect2(_mm(128, 8), _mm(25, 17)), PALE, false, 0.35 * MM)
	for i: int in 3:
		_print(["SVERIGE", "PORTO", "BETALT"][i], 128, 13.6 + 4.7 * float(i), 3.5, PALE, null, HORIZONTAL_ALIGNMENT_CENTER, 25)


func _draw_street_front() -> void:
	_net_mark(Vector2(9, 8), 0.95)
	_print(str(words["from"]), 24, 15.5, 5.4, NET_BLUE)
	_paid_for()
	_window(words["to"] as Array)


func _draw_street_back() -> void:
	_seams()


func _draw_street_letter() -> void:
	_crease()
	_net_mark(Vector2(13, 11), 0.85)
	_print(str(words["from"]), 26, 18.0, 5.4, NET_BLUE)
	_print(str(words["date"]), 13, 42, 4.2, PALE)
	var y: float = 58.0
	for line: String in words["lines"]:
		y = _typed(line, 13, y, 122, 5.2, Paper.ui_font(), TYPED_INK, 7.5) + 4.5


func _draw_bill_front() -> void:
	var ink := Color(str(words["ink"]))
	draw_rect(Rect2(_mm(9, 8), _mm(2.2, 13)), ink)
	_print(str(words["from"]), 14, 14, 5.6, ink)
	_print(str(words["does"]), 14, 20.5, 3.8, PALE)
	_paid_for()
	_window(words["to"] as Array)


# ---------------------------------------------------------------------------
# Who has the phone

## "days" is [{"day", "name"}]. "struck" is the name that stood there first and doesn't hold any more, and "pencil" what would stand there instead.
func _draw_rota() -> void:
	var y: float = _by_hand(str(words["title"]), DAY_X, 32, 174, 15.0, Pen.INK_BLACK, "pen", 17.0, -0.5)
	_by_hand(str(words["head"]), DAY_X, y - 1.0, 174, 8.2, Pen.INK_BLACK, "pen", 10.0, -0.4)
	var struck: String = str(words.get("struck", ""))
	var pencil: String = str(words.get("pencil", ""))
	var days: Array = words["days"]
	for i: int in days.size():
		var at: float = ROW_FROM + ROW * float(i)
		Pen.line(self, PackedVector2Array([_mm(DAY_X - 3.0, at + 6.5), _mm(192.0, at + 5.6)]), Color(Pen.GRAPHITE, 0.55), 0.35 * MM, 40 + i)
		_by_hand(str(days[i]["day"]), DAY_X, at, 34, 12.0, Pen.INK_BLACK, "pen", 12.0)
		var whose_day: String = str(days[i]["name"])
		if struck == "":
			_name(whose_day, FIRST_X, at, Pen.INK_BLACK, "pen", i)
			if pencil != "":
				_name(pencil, NEXT_X, at, Color(Pen.GRAPHITE, 0.62), "player", i)
			continue
		_name(struck, FIRST_X, at, Color(Pen.INK_BLACK, 0.75), "pen", i)
		var wide: float = Pen.width_of(struck, roundi(12.0 * MM), "pen") / MM
		Pen.strike(self, Rect2(_mm(FIRST_X - 1.0, at - 7.5), _mm(wide + 3.0, 8.0)), Pen.INK_BLUE, 0.6 * MM, 60 + i)
		_name(whose_day if pencil == "" else pencil, NEXT_X, at, Pen.INK_BLUE if pencil == "" else Color(Pen.GRAPHITE, 0.62), "player", i)


## As large as there is room for, and never twice at quite the same height.
func _name(text: String, x: float, y: float, ink: Color, whose: String, row: int) -> void:
	var room: float = (NEXT_X if x == FIRST_X else 194.0) - x - 3.0
	var high: float = 12.0
	while high > 7.0 and Pen.width_of(text, roundi(high * MM), whose) > room * MM:
		high -= 0.5
	Pen.write(self, _mm(x + 1.3 * sin(float(row) * 2.4), y + 0.8 * sin(float(row) * 1.7)), text, roundi(high * MM), ink, whose, 1.6)


# ---------------------------------------------------------------------------
# Under the lamp in the window

func _draw_lamp_line() -> void:
	_by_hand(str(words["text"]), 14, 40, 276, 32.0, Pen.INK_BLACK, "pen", 40.0, -0.5)
