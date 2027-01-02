class_name SpringDrawing
extends Control
## What stands on the papers of January: the two letters and their envelopes, the note for the window, and what those who read it wrote. Each is drawn in the hand or
## with the machine of whoever made it. Measures are in millimetres of the real paper, and a picture has MM pixels for each.

const Pen := preload("res://ui/pen.gd")
const Paper := preload("res://ui/paper_theme.gd")
const MM := 6.0
const A4 := Vector2(210, 297)
const A5 := Vector2(148, 210)
const C5 := Vector2(229, 162)
const C6 := Vector2(162, 114)
const TYPED_INK := Color("2a2826")
const FOUNTAIN := Color("26304d")
const HOMES_GREEN := Color("3f5f4c")
const SHOP_BROWN := Color("7b4a24")

var what: String = ""
var words: Dictionary = {}
var paper := Color("ebe6d8")
var _mirrored: bool = false


static func make(its_what: String, millimetres: Vector2, its_words: Dictionary, its_paper: Color) -> SpringDrawing:
	var drawing := SpringDrawing.new()
	drawing.what = its_what
	drawing.words = its_words
	drawing.paper = its_paper
	drawing.size = millimetres * MM
	drawing.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return drawing


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), paper)
	_grain()
	call("_draw_" + what)


# ---------------------------------------------------------------------------
# For all of them

func _mm(x: float, y: float) -> Vector2:
	return Vector2(x, y) * MM


func _wide() -> float:
	return size.x / MM


func _tall() -> float:
	return size.y / MM


## Paper is never quite one colour.
func _grain() -> void:
	var luck := RandomNumberGenerator.new()
	luck.seed = hash(what)
	for i: int in 90:
		var at := Vector2(luck.randf() * size.x, luck.randf() * size.y)
		draw_circle(at, luck.randf_range(1.0, 2.4), Color(0.35, 0.29, 0.2, luck.randf_range(0.03, 0.10)))


func _print(text: String, x: float, y: float, high: float, ink: Color, font: Font = null, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT, wide: float = -1.0) -> void:
	draw_string(font if font != null else Paper.ui_font() as Font, _mm(x, y), text, align, wide * MM if wide > 0.0 else -1.0, roundi(high * MM), ink)


## Words from a typewriter or a printer, broken as they are written. Gives where the next line goes, in millimetres.
func _typed(text: String, x: float, y: float, wide: float, high: float, font: Font, ink: Color, pitch: float) -> float:
	var px: int = roundi(high * MM)
	var row: String = ""
	var luck := RandomNumberGenerator.new()
	luck.seed = hash(text)
	for word: String in text.split(" ") + PackedStringArray([""]):
		var longer: String = word if row == "" else row + " " + word
		var is_end: bool = word == ""
		if is_end or font.get_string_size(longer, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > wide * MM:
			# A ribbon that has been used gives some lines less ink than others.
			draw_string(font, _mm(x, y), row, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color(ink, luck.randf_range(0.84, 1.0)))
			y += pitch
			row = word
		else:
			row = longer
	return y


## Words by hand. No line is quite level, and none begins exactly under the last.
func _by_hand(text: String, x: float, y: float, wide: float, high: float, ink: Color, whose: String, pitch: float, slope: float = 0.0) -> float:
	var px: int = roundi(high * MM)
	var luck := RandomNumberGenerator.new()
	luck.seed = hash(text) + 3
	for row: String in Pen.broken(text, px, wide * MM, whose):
		var at: Vector2 = _mm(x + luck.randf_range(-0.7, 0.9), y + luck.randf_range(-0.3, 0.3))
		_turn_to(Transform2D(deg_to_rad(slope + luck.randf_range(-0.25, 0.25)), at))
		Pen.write(self, Vector2.ZERO, row, px, ink, whose, 1.6)
		_turn_to(Transform2D.IDENTITY)
		y += pitch
	return y


func _turn_to(there: Transform2D) -> void:
	draw_set_transform_matrix(Transform2D(Vector2(-1, 0), Vector2(0, 1), Vector2(size.x, 0)) * there if _mirrored else there)


## A stamp, with its teeth, and the ring of the post office across it.
func _stamp(at: Vector2, its_size: Vector2, ground: Color, picture: Callable) -> void:
	var rect := Rect2(at * MM, its_size * MM)
	draw_rect(rect.grow(0.4 * MM), Color(0, 0, 0, 0.18))
	draw_rect(rect, Color("f2efe4"))
	var tooth: float = 1.45 * MM
	var along: float = tooth * 0.5
	while along < rect.size.x:
		draw_circle(rect.position + Vector2(along, 0), tooth * 0.27, paper)
		draw_circle(rect.position + Vector2(along, rect.size.y), tooth * 0.27, paper)
		along += tooth
	along = tooth * 0.5
	while along < rect.size.y:
		draw_circle(rect.position + Vector2(0, along), tooth * 0.27, paper)
		draw_circle(rect.position + Vector2(rect.size.x, along), tooth * 0.27, paper)
		along += tooth
	var inner: Rect2 = rect.grow(-1.6 * MM)
	draw_rect(inner, ground)
	picture.call(inner)


func _postmark(at: Vector2, day: String, lean: float) -> void:
	var ink := Color(0.10, 0.10, 0.12, 0.66)
	draw_set_transform(at * MM, lean)
	draw_arc(Vector2.ZERO, 11.0 * MM, 0.0, TAU, 60, ink, 0.45 * MM, true)
	draw_arc(Vector2.ZERO, 6.9 * MM, 0.0, TAU, 60, ink, 0.3 * MM, true)
	var font: Font = Paper.ui_font()
	draw_string(font, Vector2(-9.0, 1.1) * MM, day, HORIZONTAL_ALIGNMENT_CENTER, 18.0 * MM, roundi(3.0 * MM), ink)
	draw_string(font, Vector2(-9.0, -7.6) * MM, "GÄVLE", HORIZONTAL_ALIGNMENT_CENTER, 18.0 * MM, roundi(2.5 * MM), ink)
	for i: int in 5:
		var y: float = (-6.0 + 3.0 * float(i)) * MM
		var wave := PackedVector2Array()
		for s: int in 24:
			wave.append(Vector2(12.0 * MM + float(s) * 1.5 * MM, y + sin(float(s) * 0.9) * 0.6 * MM))
		draw_polyline(wave, ink, 0.4 * MM, true)
	draw_set_transform(Vector2.ZERO)


## The back of an envelope: the sides are folded in, and the bottom is folded up over them and glued. The flap itself is a part of its own.
func _seams(tip_wide: float = 34.0) -> void:
	var tip: float = _tall() * 0.50
	var left: float = _wide() * 0.5 - tip_wide * 0.5
	var right: float = _wide() * 0.5 + tip_wide * 0.5
	var bottom := PackedVector2Array([_mm(1.5, _tall()), _mm(left - 5.0, tip + 5.0), _mm(left, tip + 1.1), _mm(left + 6.0, tip), _mm(right - 6.0, tip), _mm(right, tip + 1.1), _mm(right + 5.0, tip + 5.0), _mm(_wide() - 1.5, _tall())])
	# What lies under it is seen as a shade, a little wider than the edge, and the edge itself is cut paper: light.
	for soft: int in 5:
		draw_polyline(_moved(bottom, Vector2(0, -(0.35 + 0.42 * float(soft)) * MM)), Color(0.25, 0.20, 0.13, 0.085 - 0.014 * float(soft)), (0.7 + 0.5 * float(soft)) * MM, true)
	draw_colored_polygon(bottom, paper.lightened(0.045))
	draw_polyline(bottom, Color(1, 1, 1, 0.45), 0.34 * MM, true)
	# The glue under it has pulled the paper: some lines along the edge that are hardly there.
	var luck := RandomNumberGenerator.new()
	luck.seed = hash(what) + 9
	for i: int in 9:
		var along: float = luck.randf_range(0.12, 0.88)
		for side: float in [0.0, 1.0]:
			var low := _mm(1.5 + side * (_wide() - 3.0), _tall())
			var high := _mm(left - 5.0 if side == 0.0 else right + 5.0, tip + 5.0)
			var at: Vector2 = low.lerp(high, along) + Vector2(0, luck.randf_range(3.0, 7.5) * MM)
			var way: Vector2 = (high - low).normalized().rotated(luck.randf_range(-0.10, 0.10)) * luck.randf_range(3.0, 9.0) * MM
			draw_line(at, at + way, Color(0.25, 0.20, 0.13, 0.055), 0.5 * MM, true)
			draw_line(at + Vector2(0, 0.5 * MM), at + way + Vector2(0, 0.5 * MM), Color(1, 1, 1, 0.14), 0.4 * MM, true)
	_worn_edges()


static func _moved(line: PackedVector2Array, by: Vector2) -> PackedVector2Array:
	return Transform2D(0.0, by) * line


## The post has had it: the corners are rubbed, and the folds along the sides are a little darker.
func _worn_edges() -> void:
	for i: int in 4:
		draw_rect(Rect2(Vector2.ZERO, size).grow(-0.35 * MM * float(i)), Color(0.27, 0.22, 0.15, 0.075 - 0.016 * float(i)), false, 0.7 * MM)
	for corner: Vector2 in [Vector2.ZERO, Vector2(size.x, 0), Vector2(0, size.y), size]:
		draw_circle(corner, 2.6 * MM, Color(1, 1, 1, 0.16))


## The fold a letter has had in its envelope: a valley with a shade on the one side, light on the other, and a breath of grey where it was handled.
func _crease() -> void:
	var y: float = size.y * 0.5
	for soft: int in 6:
		var part: float = float(soft) / 6.0
		draw_rect(Rect2(0, y - (0.5 + 5.0 * part) * MM, size.x, (0.5 + 5.0 * part) * MM), Color(0.32, 0.27, 0.20, 0.022))
		draw_rect(Rect2(0, y, size.x, (0.5 + 3.5 * part) * MM), Color(1, 1, 1, 0.045))
	draw_rect(Rect2(0, y - 0.45 * MM, size.x, 0.5 * MM), Color(0.32, 0.27, 0.20, 0.24))
	draw_rect(Rect2(0, y + 0.05 * MM, size.x, 0.45 * MM), Color(1, 1, 1, 0.42))


# ---------------------------------------------------------------------------
# Sippbacken

## Three houses on a slope, in the green of their doors.
func _houses(at: Vector2, scale_by: float, ink: Color) -> void:
	draw_set_transform(at * MM, 0.0, Vector2.ONE * MM * scale_by)
	var hill := PackedVector2Array()
	for i: int in 25:
		var x: float = float(i) * 1.25
		hill.append(Vector2(x, 9.6 - 2.6 * sin(x / 30.0 * PI) - x * 0.06))
	draw_polyline(hill, ink, 0.55, true)
	for house: Array in [[Vector2(3.2, 7.9), 5.4, 3.0], [Vector2(11.6, 6.4), 6.6, 3.8], [Vector2(21.2, 6.0), 5.0, 3.0]]:
		var foot: Vector2 = house[0]
		var wide: float = house[1]
		var high: float = house[2]
		draw_colored_polygon(PackedVector2Array([foot, foot + Vector2(0, -high), foot + Vector2(wide * 0.5, -high - 2.0), foot + Vector2(wide, -high), foot + Vector2(wide, 0)]), ink)
		draw_rect(Rect2(foot + Vector2(wide * 0.36, -high * 0.62), Vector2(wide * 0.28, high * 0.62)), paper)
	draw_set_transform(Vector2.ZERO)


func _draw_homes_front() -> void:
	_houses(Vector2(11, 10), 1.0, HOMES_GREEN)
	_print("Sippbacken", 46, 14.6, 6.6, HOMES_GREEN)
	_print("Kråkvilan, Lindvreten", 46, 22.0, 6.6, HOMES_GREEN)
	# A label from the typewriter in the office, put on a little askew.
	draw_set_transform(_mm(88, 74), deg_to_rad(-1.3))
	draw_rect(Rect2(_mm(0.5, 0.6), _mm(104, 42)), Color(0, 0, 0, 0.16))
	draw_rect(Rect2(Vector2.ZERO, _mm(104, 42)), Color("f3f0e6"))
	var font: Font = Paper.typewriter_font()
	var y: float = 13.0
	for line: String in [str(words.get("to", "")), "Storgatan"]:
		draw_string(font, _mm(8, y), line, HORIZONTAL_ALIGNMENT_LEFT, 92.0 * MM, roundi(7.2 * MM), TYPED_INK)
		y += 11.0
	draw_set_transform(Vector2.ZERO)
	_stamp(Vector2(198, 9), Vector2(21, 26), Color("9fb3b8"), _anemone)
	_postmark(Vector2(186, 27), str(words.get("posted", "")), -0.12)


## A blue spring flower, the way a stamp has it.
func _anemone(on: Rect2) -> void:
	var middle: Vector2 = on.position + Vector2(on.size.x * 0.5, on.size.y * 0.40)
	draw_line(middle, middle + Vector2(-1.2, 12.0) * MM, Color("4c6146"), 0.7 * MM, true)
	for i: int in 6:
		var way := Vector2.from_angle(TAU * float(i) / 6.0 + 0.2)
		draw_colored_polygon(PackedVector2Array([middle, middle + way.rotated(-0.36) * 3.4 * MM, middle + way * 5.4 * MM, middle + way.rotated(0.36) * 3.4 * MM]), Color("5a6bb0"))
	draw_circle(middle, 1.5 * MM, Color("e9e4c4"))
	draw_string(Paper.ui_font(), on.position + Vector2(0.8, 3.4) * MM, "BREV", HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(2.6 * MM), Color("2b3440"))


func _draw_homes_back() -> void:
	_seams()


func _draw_homes_letter() -> void:
	_houses(Vector2(20, 12), 1.05, HOMES_GREEN)
	_print("Sippbacken, Kråkvilan, Lindvreten", 57, 19.0, 7.4, HOMES_GREEN)
	_print("Äldreboenden", 57, 27.2, 7.4, HOMES_GREEN)
	draw_rect(Rect2(_mm(20, 31), _mm(170, 0.35)), HOMES_GREEN)
	_crease()
	var font: Font = Paper.typewriter_font()
	var lines: Array = words["lines"]
	_print(str(words.get("date", "")), 20, 43, 7.2, TYPED_INK, font, HORIZONTAL_ALIGNMENT_RIGHT, 170)
	var y: float = 56.0
	for i: int in lines.size():
		if i == lines.size() - 1:
			# Her name by hand, and then in type, as on everything that leaves the office.
			_by_hand(str(lines[i]), 22, y + 10.0, 120, 13.0, FOUNTAIN, "birgitta", 12.0, -2.0)
			y += 20.0
		y = _typed(str(lines[i]), 20, y, 172, 7.7, font, TYPED_INK, 9.3) + 4.6


# ---------------------------------------------------------------------------
# Barometerboden

## A round barometer with its hand on Vackert.
func _barometer(middle: Vector2, radius: float, ink: Color) -> void:
	draw_arc(middle * MM, radius * MM, 0.0, TAU, 48, ink, radius * 0.13 * MM, true)
	draw_arc(middle * MM, radius * 0.70 * MM, PI * 0.80, PI * 2.20, 32, ink, radius * 0.05 * MM, true)
	for i: int in 9:
		var way := Vector2.from_angle(PI * 0.80 + PI * 1.40 * float(i) / 8.0)
		draw_line((middle + way * radius * 0.70) * MM, (middle + way * radius * 0.84) * MM, ink, radius * 0.06 * MM, true)
	var hand := Vector2.from_angle(PI * 1.86)
	draw_line((middle - hand * radius * 0.26) * MM, (middle + hand * radius * 0.64) * MM, ink, radius * 0.09 * MM, true)
	draw_circle(middle * MM, radius * 0.11 * MM, ink)
	draw_arc((middle + Vector2(0, -radius * 1.20)) * MM, radius * 0.17 * MM, 0.0, TAU, 20, ink, radius * 0.07 * MM, true)


func _draw_shop_front() -> void:
	# An envelope from somebody else, turned: what was printed on it is under a strip of paper.
	draw_set_transform(_mm(9, 8), deg_to_rad(0.8))
	draw_rect(Rect2(_mm(0.4, 0.5), _mm(56, 15)), Color(0, 0, 0, 0.16))
	draw_rect(Rect2(Vector2.ZERO, _mm(56, 15)), Color("efe9d6"))
	draw_set_transform(Vector2.ZERO)
	_barometer(Vector2(17, 16.6), 4.4, SHOP_BROWN)
	_print("Barometerboden", 24, 15.2, 4.2, SHOP_BROWN)
	_print("Ur och väderinstrument per post", 24, 19.4, 2.3, SHOP_BROWN)
	var y: float = _by_hand(str(words.get("to", "")), 50, 66, 104, 11.5, FOUNTAIN, "pen", 13.0, -1.6)
	_by_hand("Storgatan", 51, y, 100, 11.0, FOUNTAIN, "pen", 13.0, -1.6)
	_stamp(Vector2(121, 8), Vector2(18, 22), Color("d9b48a"), _clock_face)
	_stamp(Vector2(140.5, 8.6), Vector2(18, 22), Color("d9b48a"), _clock_face)
	_postmark(Vector2(120, 27), str(words.get("posted", "")), 0.10)


func _clock_face(on: Rect2) -> void:
	var middle: Vector2 = on.get_center()
	draw_circle(middle, 5.6 * MM, Color("f4ead2"))
	draw_arc(middle, 5.6 * MM, 0.0, TAU, 40, Color("5b3a20"), 0.6 * MM, true)
	for i: int in 12:
		var way := Vector2.from_angle(TAU * float(i) / 12.0)
		draw_line(middle + way * 4.3 * MM, middle + way * 5.1 * MM, Color("5b3a20"), 0.4 * MM, true)
	draw_line(middle, middle + Vector2(1.2, -2.5) * MM, Color("2d2119"), 0.7 * MM, true)
	draw_line(middle, middle + Vector2(-3.6, -1.3) * MM, Color("2d2119"), 0.45 * MM, true)


func _draw_shop_back() -> void:
	_seams()


func _draw_shop_letter() -> void:
	# The print on the other side shines through a little.
	for i: int in 7:
		draw_rect(Rect2(_mm(12, 58.0 + 17.0 * float(i)), _mm(124, 0.3)), Color(0.48, 0.32, 0.18, 0.07))
	_crease()
	var lines: Array = words["lines"]
	var y: float = 15.0
	for i: int in lines.size():
		y = _by_hand(str(lines[i]), 11.0 if i > 0 else 9.5, y, 127, 6.7, FOUNTAIN, "pen", 7.35, -0.7) + 2.6


## The order form, as it is printed.
func _draw_shop_form() -> void:
	_barometer(Vector2(20, 21), 7.0, SHOP_BROWN)
	_print("Barometerboden", 32, 20, 7.4, SHOP_BROWN)
	_print("Beställning per post", 32, 27, 4.2, SHOP_BROWN)
	_crease()
	var y: float = 46.0
	for word: String in ["Namn", "Adress", "Postnummer och ort", "Telefon"]:
		_print(word, 12, y, 3.0, SHOP_BROWN)
		draw_rect(Rect2(_mm(12, y + 8.0), _mm(124, 0.3)), SHOP_BROWN)
		y += 14.0
	y += 4.0
	for x: float in [12.0, 34.0, 100.0, 118.0, 136.0]:
		draw_rect(Rect2(_mm(x, y), _mm(0.3, 72)), SHOP_BROWN)
	for i: int in 9:
		draw_rect(Rect2(_mm(12, y + 9.0 * float(i)), _mm(124.3, 0.3)), SHOP_BROWN)
	for head: Array in [["Nummer", 13.5], ["Vara", 36.0], ["Antal", 101.5], ["Kronor", 119.5]]:
		_print(head[0], head[1], y + 6.0, 3.0, SHOP_BROWN)


# ---------------------------------------------------------------------------
# Ours

## The note for the window: written with a marker pen, so that it can be read from the pavement.
func _draw_note() -> void:
	var y: float = _by_hand(str(words["text"]).get_slice(":", 0), 12, 30, 124, 19.0, Pen.INK_BLACK, "pen", 20.0, -1.0)
	draw_line(_mm(12, 35), _mm(62, 33.6), Pen.INK_BLACK, 0.9 * MM, true)
	y += 6.0
	var rest: String = str(words["text"]).get_slice(":", 1).strip_edges()
	_by_hand(rest.left(1).to_upper() + rest.substr(1), 12, y, 126, 9.4, Pen.INK_BLACK, "pen", 11.4, -0.6)


## The other side of it. A marker goes through the paper, so it is seen from the back too, the wrong way round.
func _draw_note_through() -> void:
	draw_set_transform_matrix(Transform2D(Vector2(-1, 0), Vector2(0, 1), Vector2(size.x, 0)))
	_mirrored = true
	_draw_note()
	_mirrored = false
	draw_set_transform_matrix(Transform2D.IDENTITY)
	draw_rect(Rect2(Vector2.ZERO, size), Color(paper, 0.66))


# ---------------------------------------------------------------------------
# Ours: the envelope for Sippbacken, what is put in it, and the pad as it lies there

## Addressed with the player's pen, and the firm's name up in the corner, as somebody does who has no stamp for it.
func _draw_our_front() -> void:
	Pen.write(self, _mm(12, 17), str(words.get("from", "")), roundi(7.5 * MM), Pen.INK_BLUE)
	var y: float = 92.0
	for row: String in ["Inger Stavling", "Sippbacken"]:
		Pen.write(self, _mm(96, y), row, roundi(14.0 * MM), Pen.INK_BLUE, "pen")
		y += 19.0


func _draw_our_back() -> void:
	_seams()


## Our paper, printed.
func _draw_offer() -> void:
	var font: Font = Paper.ui_font()
	_print(str(words["from"]), 20, 26, 8.0, TYPED_INK)
	_print(str(words["date"]), 20, 37, 5.5, TYPED_INK)
	var y: float = _typed(str(words["head"]), 20, 58, 168, 7.0, font, TYPED_INK, 11.0) + 6.0
	for text: String in words["lines"] as Array:
		draw_rect(Rect2(_mm(20, y - 2.2), Vector2(3.0, 0.7) * MM), TYPED_INK)
		y = _typed(text, 27, y, 160, 6.0, font, TYPED_INK, 9.0) + 3.0
	y = 246.0
	for figure: Array in words["figures"] as Array:
		_print(str(figure[0]), 20, y, 7.0, TYPED_INK)
		_print(str(figure[1]), 110, y, 7.0, TYPED_INK, null, HORIZONTAL_ALIGNMENT_RIGHT, 78.0)
		draw_line(_mm(110, y + 2.4), _mm(188, y + 2.4), Color(TYPED_INK, 0.5), 0.35 * MM)
		y += 16.0


## The pad from Sippbacken with the price on it, as it is seen by whoever goes past.
func _draw_price_page() -> void:
	var line := Color(0.42, 0.55, 0.66, 0.30)
	for i: int in 26:
		draw_rect(Rect2((3.5 + 5.0 * float(i)) * MM, 0, 0.25 * MM, size.y), line)
	for i: int in 40:
		draw_rect(Rect2(0, (3.0 + 5.0 * float(i)) * MM, size.x, 0.25 * MM), line)
	for i: int in 18:
		draw_circle(Vector2(8.2 + float(i) * 6.506, 4.2) * MM, 1.7 * MM, Color(0.16, 0.15, 0.13, 0.75))
	var y: float = 26.0
	for row: Array in words.get("rows", []) as Array:
		Pen.write(self, _mm(13, y), str(row[0]), roundi(8.0 * MM), Pen.INK_BLUE, "pen")
		if int(row[1]) >= 0:
			Pen.write(self, _mm(30, y + 13.0), "%s %s" % [Paper.number(int(row[1])), str(row[2])], roundi(9.0 * MM), Pen.INK_BLUE, "pen")
		y += 36.0
