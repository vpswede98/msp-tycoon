class_name HomePadDrawing
extends Control
## A page of the pad from Sippbacken, as it is written: squared paper, the player's pen, and what has been seen, measured or heard, in the order it came. Or, on
## the last page, the paper with the four things that Inger Stavling handed over, put in under the wire. Measures are in millimetres of the real paper.

const Pen := preload("res://ui/pen.gd")
const Paper := preload("res://ui/paper_theme.gd")
const MM := 6.0
const PAGE := Vector2(127, 198.5)
const SQUARE := 5.0
const TEXT := 7.0                  ## how high the writing is
const PITCH := 10.0                ## two squares
const FIRST := 22.0                ## the first line
const LEFT := 13.0
const WIDE := 107.0
const LINES := 17
const LOWEST := 160.0              ## of her paper: the thumbs lie below that
const ROW := 7.6 / 6.0             ## of the height of the typing
const BETWEEN := 4.0 / 6.0
const GAP := 0.0
const LETTERS_A_SECOND := 34.0
const ALL := 100000.0             ## more letters than a page holds. INF is no whole number, and floori() makes it a negative one
const PAPER := Color("eeebdf")
const TYPED := Color("2a2826")
const INK := Color("16254d")   ## darker than on the desk: this pad is held up in full daylight

## {"rows": [{"text", "first": it begins a note}], "head"} or {"demands": [texts], "head"}
var page: Dictionary = {}
## So many letters of the page are there. Below 0 all of them.
var written: float = -1.0


func _init() -> void:
	size = PAGE * MM
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## The notes on as many pages as they need. `notes` are texts, `head` is what stands on the first page.
static func pages_of(notes: Array, head: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = [{"head": head, "rows": []}]
	for i: int in notes.size():
		var rows: PackedStringArray = Pen.broken(str(notes[i]), roundi(TEXT * MM), (WIDE - 5.0) * MM)
		if (out[-1]["rows"] as Array).size() + rows.size() > LINES:
			out.append({"head": "", "rows": []})
		for r: int in rows.size():
			(out[-1]["rows"] as Array).append({"text": rows[r], "first": r == 0})
	return out


static func letters_on(its_page: Dictionary) -> int:
	return (its_page.get("rows", []) as Array).reduce(func(sum: int, row: Dictionary) -> int: return sum + str(row["text"]).length(), 0)


## Where the point of the pen is now, in millimetres from the upper left corner of the page.
func pen_at() -> Vector2:
	var left: float = written if written >= 0.0 else ALL
	var y: float = FIRST
	var at := Vector2(LEFT, y)
	for row: Dictionary in page.get("rows", []) as Array:
		var text: String = str(row["text"])
		var some: int = clampi(floori(left), 0, text.length())
		at = Vector2(_from(row) + Pen.width_of(text.left(some), roundi(TEXT * MM)) / MM, y)
		left -= text.length()
		if left <= 0.0:
			break
		y += PITCH
	return at


func _from(row: Dictionary) -> float:
	return LEFT + (0.0 if bool(row["first"]) else 5.0)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), PAPER)
	var line := Color(0.42, 0.55, 0.66, 0.30)
	var x: float = 3.5
	while x < PAGE.x:
		draw_rect(Rect2(x * MM, 0, 0.25 * MM, size.y), line)
		x += SQUARE
	var y: float = 3.0
	while y < PAGE.y:
		draw_rect(Rect2(0, y * MM, size.x, 0.25 * MM), line)
		y += SQUARE
	# Where the wire goes through.
	for i: int in 18:
		draw_circle(Vector2(8.2 + float(i) * 6.506, 4.2) * MM, 1.7 * MM, Color(0.16, 0.15, 0.13, 0.75))
	if page.has("demands"):
		_draw_her_paper()
		return
	if str(page.get("head", "")) != "":
		Pen.write(self, Vector2(LEFT, 14.0) * MM, str(page["head"]), roundi(6.4 * MM), INK)
		Pen.line(self, PackedVector2Array([Vector2(LEFT, 15.6) * MM, Vector2(LEFT + Pen.width_of(str(page["head"]), roundi(6.4 * MM)) / MM + 2.0, 15.2) * MM]), INK, 0.35 * MM, 5)
	var left: float = written if written >= 0.0 else ALL
	y = FIRST
	for row: Dictionary in page.get("rows", []) as Array:
		var text: String = str(row["text"])
		var some: String = text.left(clampi(floori(left), 0, text.length()))
		if some != "":
			if bool(row["first"]):
				draw_rect(Rect2((LEFT - 4.5) * MM, (y - 2.6) * MM, 2.6 * MM, 0.55 * MM), INK)
			Pen.write(self, Vector2(_from(row), y) * MM, some, roundi(TEXT * MM), INK)
		left -= text.length()
		if left <= 0.0:
			break
		y += PITCH


## Typed in her office, a little smaller than the pad, and cut from a larger sheet.
func _draw_her_paper() -> void:
	draw_set_transform(Vector2(5, 9) * MM, deg_to_rad(0.8))
	draw_rect(Rect2(Vector2(0.8, 1.0) * MM, Vector2(116, 178) * MM), Color(0, 0, 0, 0.18))
	draw_rect(Rect2(Vector2.ZERO, Vector2(116, 178) * MM), Color("f4f1e7"))
	var font: Font = Paper.typewriter_font()
	var y: float = 14.0
	for row: String in _broken(str(page["head"]), font, roundi(6.4 * MM), 100.0 * MM):
		draw_string(font, Vector2(8, y) * MM, row, HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(6.4 * MM), TYPED)
		y += 8.0
	draw_rect(Rect2(Vector2(8, y - 4.5) * MM, Vector2(99, 0.35) * MM), TYPED)
	y += 5.0
	# Four things stand there in the size of the machine. A longer paper is typed smaller, so that all of it is there.
	var size_of: float = 6.0
	while size_of > 4.0 and y + _high(page["demands"] as Array, font, size_of) > LOWEST:
		size_of -= 0.2
	var number: int = 0
	for text: String in page["demands"] as Array:
		number += 1
		draw_string(font, Vector2(8, y) * MM, "%d." % number, HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(size_of * MM), TYPED)
		for row: String in _broken(text, font, roundi(size_of * MM), 91.0 * MM):
			draw_string(font, Vector2(17, y) * MM, row, HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(size_of * MM), TYPED)
			y += ROW * size_of
		y += BETWEEN * size_of
	draw_set_transform(Vector2.ZERO)


## How much of the paper these take, in millimetres.
static func _high(texts: Array, font: Font, size_of: float) -> float:
	return texts.reduce(func(sum: float, text: String) -> float: return sum + _broken(text, font, roundi(size_of * MM), 91.0 * MM).size() * ROW * size_of + BETWEEN * size_of, 0.0)


static func _broken(text: String, font: Font, px: int, wide: float) -> PackedStringArray:
	var out := PackedStringArray()
	var row: String = ""
	for word: String in text.split(" ", false):
		var longer: String = word if row == "" else row + " " + word
		if row != "" and font.get_string_size(longer, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > wide:
			out.append(row)
			row = word
		else:
			row = longer
	return out + PackedStringArray([row])
