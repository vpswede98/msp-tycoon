class_name MarchDrawing
extends SpringDrawing
## What stands on the papers of March: Zeb's form from the school, the letter from the alarm centre and its envelope, a bill and a leaflet that came with it, and the slip
## beside the paper on the wall. Each is made with what whoever sent it had: a school's copier, a firm's printer, a tyre shop's yellow paper.

const TRYGG := Color("5b2f38")         ## the alarm centre prints in one colour
const PALE := Color(0.16, 0.15, 0.14, 0.62)
const TYRE_BLACK := Color("1d1b18")
const FORM := Vector2(210, 297)
const SLIP := Vector2(148, 210)


static func of(its_what: String, millimetres: Vector2, its_words: Dictionary, its_paper: Color) -> MarchDrawing:
	var drawing := MarchDrawing.new()
	drawing.what = its_what
	drawing.words = its_words
	drawing.paper = its_paper
	drawing.size = millimetres * MM
	drawing.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return drawing


# ---------------------------------------------------------------------------
# The alarm centre

## A bell in a house: two strokes for the roof, and the bell under it.
func _bell(at: Vector2, scale_by: float, ink: Color) -> void:
	draw_set_transform(at * MM, 0.0, Vector2.ONE * MM * scale_by)
	draw_polyline(PackedVector2Array([Vector2(0, 5.2), Vector2(6, 0.4), Vector2(12, 5.2)]), ink, 1.1, true)
	draw_colored_polygon(PackedVector2Array([Vector2(3.0, 10.4), Vector2(3.7, 9.4), Vector2(4.0, 6.6), Vector2(5.0, 5.2), Vector2(6.0, 4.8), Vector2(7.0, 5.2), Vector2(8.0, 6.6), Vector2(8.3, 9.4), Vector2(9.0, 10.4)]), ink)
	draw_circle(Vector2(6.0, 11.5), 0.8, ink)
	draw_set_transform(Vector2.ZERO)


func _draw_alarm_front() -> void:
	_bell(Vector2(9, 8), 0.95, TRYGG)
	_print("Trygglarm", 23, 17.5, 6.6, TRYGG)
	_print("Box 714, 801 28 Gävle", 23, 23.5, 3.5, PALE)
	# Paid for by the thousand, so there is no stamp on it.
	draw_rect(Rect2(_mm(128, 8), _mm(25, 17)), PALE, false, 0.35 * MM)
	for i: int in 3:
		_print(["SVERIGE", "PORTO", "BETALT"][i], 128, 13.6 + 4.7 * float(i), 3.5, PALE, null, HORIZONTAL_ALIGNMENT_CENTER, 25)
	# The window, and the letter behind it.
	draw_rect(Rect2(_mm(70, 52), _mm(80, 34)), Color("f3f1ea"))
	draw_rect(Rect2(_mm(70, 52), _mm(80, 34)), Color(0.3, 0.28, 0.24, 0.45), false, 0.3 * MM)
	_print(str(words.get("to", "")), 75, 64, 5.0, TYPED_INK)
	_print("Gävle", 75, 71.5, 5.0, TYPED_INK)
	draw_colored_polygon(PackedVector2Array([_mm(96, 52), _mm(108, 52), _mm(92, 86), _mm(80, 86)]), Color(1, 1, 1, 0.20))


func _draw_alarm_back() -> void:
	_seams()


func _draw_alarm_letter() -> void:
	_crease()
	_bell(Vector2(13, 11), 0.85, TRYGG)
	_print("Trygglarm", 26, 20, 6.4, TRYGG)
	draw_rect(Rect2(_mm(13, 26.5), _mm(122, 0.5)), TRYGG)
	_print(str(words.get("date", "")), 13, 35, 4.2, PALE)
	var font: Font = Paper.ui_font()
	var y: float = 47.0
	draw_string(font, _mm(13, y), str(words["heading"]), HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(6.4 * MM), TYPED_INK)
	draw_string(font, _mm(13.15, y), str(words["heading"]), HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(6.4 * MM), TYPED_INK)
	y += 11.5
	for line: String in words["lines"]:
		y = _typed(line, 13, y, 122, 5.2, font, TYPED_INK, 7.5) + 4.0
	_print(str(words["name"]), 13, maxf(y + 5.0, 178.0), 5.2, TYPED_INK)
	for i: int in 3:
		_print(["Trygglarm", "Box 714, 801 28 Gävle", "Weekdays 8 to 17"][i], 13 + 42.0 * float(i), 203, 3.2, PALE)


# ---------------------------------------------------------------------------
# What came with it

func _draw_bill() -> void:
	var font: Font = Paper.ui_font()
	var blue := Color("2d4f6b")
	draw_rect(Rect2(_mm(0, 0), _mm(148, 4)), blue)
	_print(str(words["from"]), 12, 19, 7.0, blue)
	_print(str(words["to"]), 12, 29, 4.4, TYPED_INK)
	_print(str(words["heading"]), 12, 48, 6.2, TYPED_INK)
	var y: float = 60.0
	for line: String in words["lines"]:
		y = _typed(line, 12, y, 124, 4.7, font, TYPED_INK, 7.0)
	y += 5.0
	for row: Array in words["rows"]:
		var under: float = _typed(str(row[0]), 12, y, 92, 4.5, font, TYPED_INK, 6.4)
		_print(str(row[1]), 104, y, 4.5, TYPED_INK, font, HORIZONTAL_ALIGNMENT_RIGHT, 32)
		y = under + 2.4
	if (words["rows"] as Array).size() > 1:
		draw_rect(Rect2(_mm(104, y - 4.4), _mm(32, 0.3)), TYPED_INK)
		_print(str(words["sum"]), 104, y + 2.6, 4.9, TYPED_INK, font, HORIZONTAL_ALIGNMENT_RIGHT, 32)
		y += 8.0
	_typed(str(words["foot"]), 12, maxf(y + 10.0, 150.0), 124, 4.7, font, PALE, 7.0)
	for i: int in 3:       # the slip nobody has to tear off
		draw_rect(Rect2(_mm(12, 176.0 + 9.0 * float(i)), _mm(124, 0.25)), Color(blue, 0.5))


func _draw_tyres() -> void:
	var ink: Color = TYRE_BLACK
	# A wheel that was drawn with a marker and copied, too large for the corner it stands in.
	var middle: Vector2 = _mm(118, 48)
	draw_circle(middle, 34.0 * MM, ink)
	draw_circle(middle, 21.0 * MM, paper)
	draw_arc(middle, 27.6 * MM, 0.0, TAU, 70, Color(paper, 0.9), 0.7 * MM, true)
	for i: int in 26:
		var out: Vector2 = Vector2.from_angle(TAU * float(i) / 26.0 + 0.04 * sin(float(i) * 2.7))
		draw_line(middle + out * 30.0 * MM, middle + out * 34.5 * MM, paper, 1.0 * MM)
	draw_circle(middle, 6.0 * MM, ink)
	for i: int in 5:
		var out: Vector2 = Vector2.from_angle(TAU * float(i) / 5.0 - 0.4)
		draw_line(middle + out * 5.0 * MM, middle + out * 21.5 * MM, ink, 3.4 * MM)
	var y: float = 24.0
	for word: String in str(words["heading"]).split(" "):
		Pen.write(self, _mm(9, y), word, roundi(17.0 * MM), ink, "pen", 1.0)
		y += 18.0
	y = 104.0
	for line: String in words["lines"]:
		y = _typed(line, 11, y, 126, 7.0, Paper.ui_font(), ink, 10.0) + 5.0
	draw_rect(Rect2(_mm(0, 176), _mm(148, 34)), ink)
	_print(str(words["name"]), 11, 190, 9.0, paper)
	_print(str(words["foot"]), 11, 200, 4.8, paper)


# ---------------------------------------------------------------------------
# The form from the school

## It has been copied so many times that the lines have gone grey, and it lay a little askew on the glass.
func _draw_form() -> void:
	var grey := Color(0.20, 0.19, 0.19, 0.86)
	var font: Font = Paper.ui_font()
	draw_set_transform(Vector2(3.0, -2.0) * MM, deg_to_rad(0.35))
	_print("Gymnasieskola", 18, 20, 4.4, grey)
	_print(str(words["heading"]), 18, 36, 10.0, grey)
	_print(str(words["school"]), 18, 44.5, 4.7, grey)
	var y: float = 60.0
	for row: String in [words["pupil"], words["weeks"], words["hours"]]:
		_print(row, 18, y, 5.8, TYPED_INK, font)
		draw_rect(Rect2(_mm(18, y + 2.4), _mm(172, 0.5)), Color(grey, 0.45))
		y += 11.5
	y += 5.0
	_print(str(words["who"]), 18, y, 5.8, grey, font)
	draw_rect(Rect2(_mm(18, y + 18.5), _mm(172, 0.6)), grey)
	var name_at: float = y + 15.5
	# Three weeks, a box for each.
	y += 34.0
	for i: int in 3:
		var top: float = y + 46.0 * float(i)
		draw_rect(Rect2(_mm(18, top), _mm(172, 43)), grey, false, 0.55 * MM)
		_print(str(words["week_line"]).format({"n": 10 + i}), 21, top + 7.0, 5.0, grey, font)
		_print(str(words["signed"]), 122, top + 39.5, 3.6, grey, font)
		draw_rect(Rect2(_mm(122, top + 34.5), _mm(64, 0.5)), Color(grey, 0.7))
	draw_set_transform(Vector2.ZERO)
	var week: float = y - 1.0
	if str(words.get("name", "")) != "":
		_sign(str(words["name"]), Vector2(24, name_at), 11.0)
	var at: float = week + 14.0
	for line: String in words.get("rows", []) as Array:
		at = _by_hand(line, 23, at, 164, 6.0, Pen.INK_BLUE, "pen", 5.6, -0.3)
	for i: int in (words.get("last_weeks", []) as Array).size():
		at = week + 46.0 * float(i + 1) + 14.0
		for line: String in words["last_weeks"][i] as Array:
			at = _by_hand(line, 23, at, 164, 6.0, Pen.INK_BLUE, "pen", 5.6, -0.3)
	for i: int in int(words.get("weeks_signed", 0)):
		_sign(str(words.get("name", "")), Vector2(132 + 1.5 * float(i % 2), week + 33.0 + 46.0 * float(i)), 9.0)


## The player's own name is nobody else's to know, so it is a signature: a capital, and a line that gives up half way.
func _sign(who: String, at: Vector2, high: float) -> void:
	if who != "player":
		_by_hand(who, at.x, at.y, 90, high, Pen.INK_BLUE, str(words.get("hand", "pen")), high, -2.0)
		return
	var points := PackedVector2Array()
	for p: Vector2 in [Vector2(0, -0.1), Vector2(0.35, -1.25), Vector2(0.62, -0.1), Vector2(0.15, -0.55), Vector2(0.9, -0.62), Vector2(1.15, -0.1), Vector2(1.45, -0.55), Vector2(1.6, -0.05), Vector2(2.0, -0.5), Vector2(2.15, -0.05), Vector2(2.6, -0.32), Vector2(3.1, -0.12), Vector2(4.3, -0.38)]:
		points.append((at + p * high) * MM)
	draw_polyline(Pen.curve(points, 23, 1.6), Pen.INK_BLUE, 0.75 * MM, true)


# ---------------------------------------------------------------------------
# Beside the paper on the wall

## A leaf from the squared pad: which paper, which day, and one line why. The last one stands at the top.
func _draw_changes() -> void:
	var line := Color(0.42, 0.55, 0.66, 0.26)
	for i: int in 30:
		draw_rect(Rect2((3.5 + 5.0 * float(i)) * MM, 0, 0.25 * MM, size.y), line)
	for i: int in 42:
		draw_rect(Rect2(0, (3.0 + 5.0 * float(i)) * MM, size.x, 0.25 * MM), line)
	var y: float = _by_hand(str(words["heading"]), 11, 21, 128, 10.0, Pen.INK_BLUE, "player", 12.0, -0.6)
	Pen.line(self, PackedVector2Array([_mm(11, y - 7.5), _mm(104, y - 8.6)]), Pen.INK_BLUE, 0.6 * MM, 5)
	y += 5.0
	for row: Dictionary in words["rows"]:
		if y > 186.0:
			break
		y = _by_hand(str(row["head"]), 11, y, 128, 7.4, Pen.INK_BLUE, "player", 9.4)
		y = _by_hand(str(row["text"]), 18, y, 120, 8.4, Pen.INK_BLACK, str(row["hand"]), 10.0, -0.4) + 5.0
