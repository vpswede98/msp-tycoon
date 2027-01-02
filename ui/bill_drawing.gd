class_name BillDrawing
extends SpringDrawing
## The post in the carrier bag, and what the player writes about it: the front of each envelope, what lay in it, the three small notes the piles lie under, the pad
## from his jacket, the paper on the hook, and the notes he pays with. Whoever sent something has their own mark, colour and way of writing.

const E65 := Vector2(220, 110)
const CARD := Vector2(148, 105)
const PAD := Vector2(105, 148)
const NOTE := Vector2(190, 54)
const MONEY := Vector2(140, 72)
## Who has printed their name, in what ink, on what paper: [ink, the envelope, the letter].
const LOOKS: Dictionary = {
	"ours": [Color("34404e"), Color("e6e3d8"), Color("edeae0")],
	"lottery": [Color("a8321f"), Color("e8c23a"), Color("f0d670")],
	"hospital": [Color("2f5d7e"), Color("e9ebe8"), Color("eff0ec")],
	"tyres": [Color("2b2a28"), Color("dcdcd6"), Color("e9e8e1")],
	"rent": [Color("26304d"), Color("dfd3b4"), Color("ece5d2")],
	"tax": [Color("45423c"), Color("c5ab7d"), Color("e4dfd0")],
	"pipes": [Color("1f5d57"), Color("e3e6df"), Color("ecede5")],
	"van": [Color("5a4a78"), Color("dfdde4"), Color("ebe9ec")],
	"wedding": [Color("26304d"), Color("f1ead8"), Color("f4eedf")],
}
const HANDWRITTEN: PackedStringArray = ["rent", "wedding"]


## Whose look it has.
static func look_of(id: String) -> String:
	if id.begins_with("ours_") or id == "remind":
		return "ours"
	return "hospital" if id in ["hers", "office"] else id


static func envelope_mm(id: String) -> Vector2:
	return C6 if look_of(id) in ["rent", "wedding", "lottery"] else E65


static func letter_mm(id: String) -> Vector2:
	return CARD if id == "wedding" else A5


static func drawn(its_what: String, millimetres: Vector2, its_words: Dictionary, its_paper: Color) -> BillDrawing:
	var drawing := BillDrawing.new()
	drawing.what = its_what
	drawing.words = its_words
	drawing.paper = its_paper
	drawing.size = millimetres * MM
	drawing.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return drawing


func _look() -> String:
	return look_of(str(words.get("id", "ours")))


func _printed(key: String) -> String:
	return str(Bill.words()["bag"]["prints"][key])


func _ink() -> Color:
	return LOOKS[_look()][0]


# ---------------------------------------------------------------------------
# Whose it is

## Each has a mark of its own, about 12 millimetres high.
func _mark(at: Vector2, scale_by: float = 1.0) -> void:
	var ink: Color = _ink()
	draw_set_transform(at * MM, 0.0, Vector2.ONE * MM * scale_by)
	match _look():
		"hospital":
			draw_rect(Rect2(0, 0, 12, 12), ink)
			draw_rect(Rect2(2.6, 2.2, 2.0, 7.6), paper)
			draw_rect(Rect2(7.4, 2.2, 2.0, 7.6), paper)
			draw_rect(Rect2(2.6, 5.2, 6.8, 1.7), paper)
		"tyres":
			draw_arc(Vector2(6, 6), 4.6, 0.0, TAU, 40, ink, 2.6, true)
			for i: int in 14:
				var way := Vector2.from_angle(TAU * float(i) / 14.0)
				draw_line(Vector2(6, 6) + way * 5.7, Vector2(6, 6) + way * 6.6, ink, 1.1, true)
			draw_circle(Vector2(6, 6), 1.2, ink)
		"tax":
			for i: int in 3:
				draw_rect(Rect2(0, 1.0 + 4.0 * float(i), 12, 1.5), ink)
			draw_rect(Rect2(4.8, 0, 2.4, 12), ink)
		"pipes":
			draw_polyline(PackedVector2Array([Vector2(0, 3), Vector2(6, 3), Vector2(8.2, 4.0), Vector2(9, 6), Vector2(9, 12)]), ink, 3.2, true)
			draw_rect(Rect2(0, 0.6, 1.6, 4.8), ink)
			draw_rect(Rect2(6.6, 10.4, 4.8, 1.6), ink)
		"van":
			draw_colored_polygon(PackedVector2Array([Vector2(0, 9), Vector2(0, 2), Vector2(9, 2), Vector2(12.5, 5.4), Vector2(12.5, 9)]), ink)
			draw_colored_polygon(PackedVector2Array([Vector2(8.6, 3.2), Vector2(10.9, 5.4), Vector2(8.6, 5.4)]), paper)
			for x: float in [3.0, 9.6]:
				draw_circle(Vector2(x, 9.2), 1.9, ink)
				draw_circle(Vector2(x, 9.2), 0.8, paper)
		"lottery":
			for i: int in 8:
				var way := Vector2.from_angle(TAU * float(i) / 8.0 + 0.2)
				draw_line(Vector2(6, 6) + way * 2.4, Vector2(6, 6) + way * 6.6, ink, 1.5, true)
			draw_circle(Vector2(6, 6), 3.0, ink)
	draw_set_transform(Vector2.ZERO)


func _draw_back() -> void:
	_seams()


## The front. Those with a window have the address on the letter inside, and the others have it by hand. The name of the sender is along the upper edge, so that it can be
## read when the next one lies over the rest.
func _draw_front() -> void:
	var look: String = _look()
	var ink: Color = _ink()
	var from: String = str(words["from"])
	match look:
		"wedding":
			_by_hand(_printed("couple"), 26, 62, 120, 13.0, ink, "malin", 14.0, -2.4)
			_two_rings(Vector2(134, 90), 1.0, Color("b08a3c"))
			return
		"lottery":
			_mark(Vector2(8, 5), 1.25)
			draw_rect(Rect2(_mm(0, 24), _mm(162, 4)), ink)
			_print(from.to_upper(), 28, 16.5, 9.6, ink)
			_print(_printed("win"), 20, 74, 34.0, Color("a7a9a6"))
			_print(_printed("win"), 19, 73, 34.0, ink)
			_print(_printed("whoever"), 20, 92, 5.6, ink)
			return
		"rent":
			_by_hand(from, 8, 13, 100, 7.6, ink, "pen", 9.0, -0.6)
			_by_hand(str(words.get("to", "")), 58, 66, 98, 12.0, ink, "pen", 14.0, -1.4)
			_by_hand(_printed("town"), 59, 81, 98, 11.0, ink, "pen", 14.0, -1.4)
			_stamp(Vector2(138, 8), Vector2(17, 21), Color("a9b7a0"), _anemone)
			return
	if look != "ours":
		_mark(Vector2(9, 5), 1.0)
	_print(from, 25 if look != "ours" else 10, 13.6, 7.4, ink)
	if look == "tyres":
		draw_rect(Rect2(_mm(136, 6), _mm(76, 12)), Color("a8321f"))
		_print(_printed("second"), 140, 15.2, 9.0, Color("f0ece0"))
	_window(Rect2(16, 46, 98, 40))
	# Paid for where it was posted, with a machine.
	var mark := Color(0.55, 0.16, 0.14, 0.72)
	draw_rect(Rect2(_mm(182, 24), _mm(27, 17)), mark, false, 0.5 * MM)
	_print(str(Bill.words()["bag"]["prints"]["paid"][0]), 185, 31.0, 4.6, mark)
	_print(str(Bill.words()["bag"]["prints"]["paid"][1]), 185, 37.4, 4.6, mark)


## Thin film with the address behind it, a little out of place.
func _window(rect: Rect2) -> void:
	draw_rect(Rect2(rect.position * MM, rect.size * MM), Color("f2f1ea"))
	draw_rect(Rect2(rect.position * MM, Vector2(rect.size.x, 1.2) * MM), Color(0, 0, 0, 0.18))
	draw_rect(Rect2(rect.position * MM, Vector2(0.8, rect.size.y) * MM), Color(0, 0, 0, 0.12))
	var font: Font = Paper.typewriter_font()
	var y: float = rect.position.y + 14.0
	for row: String in [str(words.get("to", "")), _printed("town")]:
		_print(row, rect.position.x + 7.0, y, 7.0, TYPED_INK, font)
		y += 10.0
	draw_colored_polygon(PackedVector2Array([_mm(rect.end.x - 30, rect.position.y), _mm(rect.end.x - 14, rect.position.y), _mm(rect.end.x - 38, rect.end.y), _mm(rect.end.x - 54, rect.end.y)]), Color(1, 1, 1, 0.34))


## As large as this, or smaller when there is not room for it in so many millimetres.
func _fits(text: String, high: float, room: float) -> float:
	var wide: float = Paper.ui_font().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 100).x * high / 100.0
	return high if wide <= room else high * room / wide


func _two_rings(at: Vector2, scale_by: float, ink: Color) -> void:
	draw_arc(at * MM, 7.0 * scale_by * MM, 0.0, TAU, 48, ink, 1.1 * MM, true)
	draw_arc((at + Vector2(8.0, -1.5) * scale_by) * MM, 6.4 * scale_by * MM, 0.0, TAU, 48, ink, 1.1 * MM, true)


# ---------------------------------------------------------------------------
# What lay in it

func _draw_letter() -> void:
	var look: String = _look()
	var ink: Color = _ink()
	var lines: Array = words["lines"]
	var date: String = str(words["date"])
	if look == "wedding":
		_two_rings(Vector2(118, 90), 1.0, Color("b08a3c"))
		var at: float = 22.0
		for line: String in lines:
			at = _by_hand(line, 12, at, 122, 8.4, ink, "malin", 9.6, -0.8) + 4.0
		return
	if look == "rent":
		_crease()
		_by_hand(date, 86, 20, 58, 8.0, ink, "pen", 9.0)
		var down: float = 44.0
		for line: String in lines:
			down = _by_hand(line, 14, down, 122, 9.6, ink, "pen", 11.6, -0.6) + 6.0
		return
	if look == "lottery":
		_mark(Vector2(12, 10), 1.8)
		_print(str(words["from"]).to_upper(), 40, 26, _fits(str(words["from"]).to_upper(), 9.0, 98), ink)
		var row: float = 54.0
		for line: String in lines:
			row = _typed(line, 14, row, 122, 7.4, Paper.ui_font(), Color("4a2a16"), 9.6) + 5.0
		draw_rect(Rect2(_mm(14, 150), _mm(120, 34)), Color("a9aba8"))
		for i: int in 26:
			draw_line(_mm(14.0 + 4.6 * float(i), 150), _mm(16.0 + 4.6 * float(i), 184), Color(1, 1, 1, 0.16), 0.9 * MM)
		_print(_printed("scratch"), 40, 170, 8.4, Color("6e706e"))
		return
	_crease()
	if look != "ours":
		_mark(Vector2(13, 12), 1.15)
	_print(str(words["from"]), 31 if look != "ours" else 13, 22.4, _fits(str(words["from"]), 8.4, 106), ink)
	draw_rect(Rect2(_mm(13, 30), _mm(122, 0.5)), ink)
	var font: Font = Paper.typewriter_font() if look in ["tax", "hospital"] else Paper.ui_font() as Font
	_print(date, 13, 42, 5.6, TYPED_INK, font, HORIZONTAL_ALIGNMENT_RIGHT, 122)
	var y: float = 58.0
	for i: int in lines.size():
		var first: bool = i == 0 and look in ["tyres", "ours", "pipes"]
		y = _typed(str(lines[i]), 13, y, 122, 7.6 if first else 6.6, font, Color("a8321f") if first and look == "tyres" else TYPED_INK, 9.4) + 5.0


# ---------------------------------------------------------------------------
# By hand

## What a pile is, on a strip torn off the edge of something.
func _draw_pile() -> void:
	_by_hand(str(words["text"]), 7, 36.0, 176, 27.0 if str(words["text"]).length() < 13 else 22.0, Pen.INK_BLACK, "pen", 27.0, -1.0)


## The page he has written his hours on, with a carpenter's pencil.
func _draw_pad() -> void:
	for i: int in 15:
		draw_rect(Rect2(_mm(0, 16.0 + 8.6 * float(i)), _mm(105, 0.25)), Color(0.42, 0.55, 0.66, 0.4))
	draw_rect(Rect2(0, 0, size.x, 7.0 * MM), Color("5b6f5c"))
	var y: float = 22.6
	for line: String in words.get("lines", []) as Array:
		y = _by_hand(line, 7, y, 92, 8.6, Pen.GRAPHITE, "dragan", 8.6, 0.4) + 8.6


## One of our own blanks, with nothing in it yet.
func _draw_blank() -> void:
	_print(str(words["title"]), 12, 24, 13.0, TYPED_INK)
	var y: float = 48.0
	for label: String in words["labels"] as Array:
		_print(label, 12, y, 4.8, Color(TYPED_INK, 0.75))
		draw_rect(Rect2(_mm(12, y + 9.5), _mm(124, 0.35)), Color(TYPED_INK, 0.6))
		y += 23.0


## Squared paper from the pad by the telephone, with a name and what is owed.
func _draw_hook() -> void:
	for i: int in 21:
		draw_rect(Rect2(_mm(5.0 * float(i) + 2.0, 0), _mm(0.25, 148)), Color(0.42, 0.55, 0.68, 0.30))
	for i: int in 30:
		draw_rect(Rect2(_mm(0, 5.0 * float(i) + 1.0), _mm(105, 0.25)), Color(0.42, 0.55, 0.68, 0.30))
	draw_circle(_mm(52, 6), 1.9 * MM, Color(0.10, 0.08, 0.06, 0.6))
	var y: float = _by_hand(str(words["heading"]), 8, 24, 92, 9.6, Pen.INK_BLACK, "pen", 10.6, -1.0) + 3.0
	for line: String in words["lines"] as Array:
		y = _by_hand(line, 8, y, 92, 7.4, Pen.INK_BLUE, "player", 8.6, -0.4) + 2.4


## A bank note as it is from a step away: its colour, its value and a pattern.
func _draw_money() -> void:
	var ink: Color = paper.darkened(0.45)
	for i: int in 11:
		draw_arc(_mm(96, 36), (6.0 + 3.6 * float(i)) * MM, 0.0, TAU, 48, Color(ink, 0.22), 0.5 * MM, true)
	draw_rect(Rect2(_mm(4, 4), _mm(132, 64)), Color(ink, 0.55), false, 0.6 * MM)
	_print(str(words["value"]), 9, 26, 19.0, ink)
	_print(str(words["value"]), 104, 63, 11.0, ink)
