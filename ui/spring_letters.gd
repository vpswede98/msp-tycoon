class_name SpringLetters
extends SpringDrawing
## What those who have read the note in the window wrote, each in their own manner, and what they answered when they sat here, in the player's hand under it.

const BALLPOINT := Color("2f4a86")
const LORRY_RED := Color("8c3a2c")
const HIGH := 8.6           ## millimetres, for what the player writes
const PITCH := 9.8


## `its_words` is {"lines", "name", "to", "date", "answers"}.
static func from(who: String, its_words: Dictionary, its_paper: Color) -> SpringLetters:
	var drawing := SpringLetters.new()
	drawing.what = "from_" + who
	drawing.words = its_words
	drawing.paper = its_paper
	drawing.size = A4 * MM
	drawing.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return drawing


## Under what they wrote, with a line between.
func _answers(y: float, x: float = 18.0) -> void:
	var answers: Array = words.get("answers", [])
	if answers.is_empty():
		return
	Pen.line(self, PackedVector2Array([_mm(x, y), _mm(x + 74, y - 1.2)]), Pen.INK_BLACK, 0.5 * MM, 41)
	y += 11.0
	for answer: String in answers:
		y = _by_hand("\"%s\"" % answer, x, y, 210.0 - 2.0 * x, HIGH, Pen.INK_BLACK, "player", PITCH, -0.5) + 3.0


## A mail that somebody has printed here, on a printer that needs a new cartridge.
func _draw_from_malin() -> void:
	var font: Font = Paper.ui_font()
	var y: float = 24.0
	for row: Array in [["From:", str(words["name"])], ["To:", str(words["to"])], ["Sent:", str(words["date"]) + " 01:12"], ["Subject:", "the note"]]:
		_print(row[0], 18, y, 7.5, Color(TYPED_INK, 0.62), font)
		_print(row[1], 54, y, 7.5, TYPED_INK, font)
		y += 9.6
	draw_rect(Rect2(_mm(18, y - 3.0), _mm(174, 0.7)), TYPED_INK)
	y += 11.0
	for line: String in words["lines"]:
		y = _typed(line, 18, y, 174, 7.9, font, TYPED_INK, 10.4) + 5.0
	for i: int in 9:            # where the ink does not come
		draw_rect(Rect2(_mm(0, 31.0 + 13.7 * float(i)), _mm(210, 0.45)), Color(paper, 0.8))
	_answers(y + 6.0)


## A typewriter, two sheets and a staple. He has counted the pages.
func _draw_from_kent_ove() -> void:
	draw_rect(Rect2(_mm(205.5, 0), _mm(4.5, 297)), paper.darkened(0.10))      # the second sheet, a little out of line
	draw_rect(Rect2(_mm(205.2, 0), _mm(0.4, 297)), Color(0.3, 0.25, 0.18, 0.4))
	draw_set_transform(_mm(9, 10), deg_to_rad(-38.0))
	draw_rect(Rect2(Vector2.ZERO, _mm(11, 0.9)), Color("8d8d88"))
	draw_set_transform(Vector2.ZERO)
	_crease()
	var font: Font = Paper.typewriter_font()
	_print(str(words["name"]), 20, 24, 7.6, TYPED_INK, font)
	_print("1 (2)", 20, 24, 7.6, TYPED_INK, font, HORIZONTAL_ALIGNMENT_RIGHT, 174)
	_print(str(words["date"]), 20, 34, 7.6, TYPED_INK, font)
	var y: float = 53.0
	for line: String in words["lines"]:
		y = _typed(line, 20, y, 174, 7.7, font, TYPED_INK, 9.6) + 5.0
	_answers(y + 4.0, 20.0)


## Squared paper from a school pad, torn out along its holes, and a ballpoint. Every line stands on the squares.
func _draw_from_dragan() -> void:
	var blue := Color(0.42, 0.55, 0.68, 0.34)
	for i: int in 42:
		draw_rect(Rect2(_mm(5.0 * float(i), 0), _mm(0.28, 297)), blue)
	for i: int in 59:
		draw_rect(Rect2(_mm(0, 5.0 * float(i) + 3.0), _mm(210, 0.28)), blue)
	for i: int in 34:
		draw_circle(_mm(5.5 + 6.05 * float(i), 1.2), 1.7 * MM, Color(0.10, 0.08, 0.06, 0.55))
	_crease()
	_by_hand(str(words["date"]), 112, 23.0, 90, 8.4, BALLPOINT, "dragan", 10.0)
	var y: float = 43.0
	for line: String in words["lines"]:
		y = _by_hand(line, 15, y, 184, 8.4, BALLPOINT, "dragan", 10.0) + 5.0
	y = _by_hand(str(words["name"]), 15, y + 5.0, 120, 11.0, BALLPOINT, "dragan", 10.0, -2.0)
	_answers(y + 3.0, 15.0)


## The paper is left from a firm that is no more. A ruler has been used on its name.
func _draw_from_marita() -> void:
	_print("NIO LASS ÅKERI AB", 20, 25, 12.0, LORRY_RED)
	_print("Hos oss kommer lasset fram", 20, 35, 7.5, LORRY_RED)
	for i: int in 3:            # nine lorries, three to a row
		for j: int in 3:
			var at := Vector2(152.0 + 13.0 * float(j), 15.0 + 7.4 * float(i))
			draw_rect(Rect2(at * MM, _mm(7.6, 3.6)), LORRY_RED)
			draw_rect(Rect2((at + Vector2(8.0, 0.9)) * MM, _mm(2.6, 2.7)), LORRY_RED)
			for x: float in [1.8, 5.8, 9.2]:
				draw_circle((at + Vector2(x, 4.1)) * MM, 0.75 * MM, LORRY_RED)
	draw_line(_mm(17, 21.4), _mm(146, 20.6), Pen.INK_BLACK, 0.9 * MM, true)
	draw_line(_mm(17, 32.6), _mm(138, 32.0), Pen.INK_BLACK, 0.7 * MM, true)
	_crease()
	var y: float = _by_hand(str(words["date"]), 20, 50, 150, 8.8, Pen.INK_BLACK, "marita", 12.0, 0.8)
	y += 4.0
	for line: String in words["lines"]:
		y = _by_hand(line, 20, y, 172, 9.0, Pen.INK_BLACK, "marita", 10.4, 0.7) + 4.0
	y = _by_hand(str(words["name"]), 20, y + 4.0, 120, 11.5, Pen.INK_BLACK, "marita", 11.0, 1.0)
	_answers(y + 3.0, 20.0)
