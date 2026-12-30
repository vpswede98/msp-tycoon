class_name CataloguePage
extends Control
## One page of the catalogue from Gävle: typed on the trustee's machine, copied, folded and stapled. Jocke has ringed five numbers in it, and what the
## player finds out is written under them with a pen. The same page is drawn on the sheet, and in small on the paper that lies on the bench.
##
## It only draws. `its` is firm.auction from the host's state.

enum Leaf { FRONT, LOTS }

const Pen := preload("res://ui/pen.gd")
const Paper := preload("res://ui/paper_theme.gd")
const SIZE := Vector2(590, 806)
const LEFT := 50.0
const WIDE := 494.0
const COPIED := Color("35332f")            ## what a copier makes of black
const PAGE := Color("ece8dc")
const TYPED := 18
const LIST := 16
const HAND := 23
const HAND_STEP := 25.0
const HAND_IN := 48.0
const FIRST_AT := 118.0

var side: Leaf = Leaf.FRONT
var its: Dictionary = {}

static var _typing: FontVariation


func _init(which: Leaf = Leaf.FRONT) -> void:
	side = which
	custom_minimum_size = SIZE
	size = SIZE
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func show_page(auction: Dictionary) -> void:
	its = auction
	queue_redraw()


## The trustee's typewriter, a little lighter than the one the letters are written on.
static func typed() -> Font:
	if _typing == null:
		_typing = FontVariation.new()
		_typing.base_font = Paper.typewriter_font()
		_typing.variation_embolden = 0.12
	return _typing


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, SIZE), PAGE)
	_draw_the_copy()
	if its.is_empty():
		return
	if side == Leaf.FRONT:
		_draw_front()
	else:
		_draw_lots()


## What a tired copier adds: a grey edge toward the fold, specks, and a line where the glass is scratched.
func _draw_the_copy() -> void:
	var toward_fold: float = SIZE.x if side == Leaf.FRONT else 0.0
	for i: int in 14:
		var far: float = float(i) * 2.6
		draw_line(Vector2(absf(toward_fold - far), 0), Vector2(absf(toward_fold - far), SIZE.y), Color(0.20, 0.19, 0.17, 0.12 * (1.0 - float(i) / 14.0)), 2.6)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1978 + int(side) * 31
	for i: int in 46:
		draw_circle(Vector2(rng.randf_range(6, SIZE.x - 6), rng.randf_range(6, SIZE.y - 6)), rng.randf_range(0.4, 1.2), Color(COPIED, rng.randf_range(0.15, 0.5)))
	draw_line(Vector2(SIZE.x - 36.0, 0), Vector2(SIZE.x - 37.5, SIZE.y), Color(COPIED, 0.10), 1.0, true)


func _type(at: Vector2, text: String, letters: int = TYPED, ink: Color = COPIED) -> void:
	draw_string(typed(), at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, letters, ink)


static func rows_of(text: String, letters: int, wide: float) -> PackedStringArray:
	var out := PackedStringArray()
	var row: String = ""
	for word: String in text.split(" ", false):
		var longer: String = word if row == "" else row + " " + word
		if typed().get_string_size(longer, HORIZONTAL_ALIGNMENT_LEFT, -1, letters).x > wide and row != "":
			out.append(row)
			row = word
		else:
			row = longer
	if row != "":
		out.append(row)
	return out


func _draw_front() -> void:
	var words: Dictionary = Auction.catalogue_page(str(its["date"]))
	var y: float = 78.0
	_type(Vector2(LEFT, y), str(words["heading"]), 27)
	draw_line(Vector2(LEFT, y + 12.0), Vector2(LEFT + 400.0, y + 12.0), COPIED, 1.4)
	y += 46.0
	for key: String in ["when", "where", "fee", "pay"]:
		for row: String in rows_of(str(words[key]).format({"fee": int(its["fee"])}), TYPED, WIDE):
			_type(Vector2(LEFT, y), row)
			y += 23.0
		y += 9.0
	y += 14.0
	_type(Vector2(LEFT, y), str(words["sold_before"]), TYPED + 1)
	y += 30.0
	# As many rows as were sold at nine, down to just above the number of the page.
	var before: Array = words["before"]
	var step: float = minf(21.2, (SIZE.y - 46.0 - y) / float(maxi(before.size() - 1, 1)))
	for lot: Dictionary in before:
		_type(Vector2(LEFT + (10.0 if str(lot["id"]).length() == 1 else 0.0), y), str(lot["id"]), LIST)
		_type(Vector2(LEFT + 40.0, y), str(lot["name"]), LIST)
		y += step
	_type(Vector2(SIZE.x * 0.5 - 18.0, SIZE.y - 24.0), "- 2 -", LIST)


func _draw_lots() -> void:
	_type(Vector2(LEFT, FIRST_AT - 40.0), str(Auction.words()["play"]["eleven"]), TYPED + 1)
	var y: float = FIRST_AT
	for lot: Dictionary in its["lots"] as Array:
		y = _draw_lot(lot, y)
	_type(Vector2(SIZE.x * 0.5 - 18.0, SIZE.y - 24.0), "- 3 -", LIST)


func _draw_lot(lot: Dictionary, y: float) -> float:
	var id: String = str(lot["id"])
	_type(Vector2(LEFT, y), id, TYPED + 1)
	var line: float = y
	for row: String in rows_of(str(lot["name"]), TYPED + 1, WIDE - HAND_IN):
		_type(Vector2(LEFT + HAND_IN, line), row, TYPED + 1)
		line += 23.0
	# Jocke's marks, each in one go with the felt pen from his shirt.
	Pen.ring(self, Rect2(LEFT - 11.0, y - 23.0, 44.0, 34.0), Color("3a3733"), 2.6, 400 + int(id))
	line += 4.0
	for text: String in lines_for(lot, its):
		for row: String in Pen.broken(text, HAND, WIDE - HAND_IN, "pen"):
			Pen.write(self, Vector2(LEFT + HAND_IN, line), row, HAND, Pen.INK_BLUE, "pen")
			line += HAND_STEP
	return maxf(line + 24.0, y + 74.0)


## The same print seen from the other side of the paper, on `on` with its page at `at`: turned round, and very thin.
static func draw_through(on: CanvasItem, at: Vector2, auction: Dictionary) -> void:
	var ink := Color(COPIED, 0.075)
	on.draw_set_transform(at + Vector2(SIZE.x, 0), 0.0, Vector2(-1, 1))
	on.draw_string(typed(), Vector2(LEFT, FIRST_AT - 40.0), str(Auction.words()["play"]["eleven"]), HORIZONTAL_ALIGNMENT_LEFT, -1, TYPED + 1, ink)
	var y: float = FIRST_AT
	for lot: Dictionary in auction["lots"] as Array:
		on.draw_string(typed(), Vector2(LEFT, y), str(lot["id"]), HORIZONTAL_ALIGNMENT_LEFT, -1, TYPED + 1, ink)
		var line: float = y
		for row: String in rows_of(str(lot["name"]), TYPED + 1, WIDE - HAND_IN):
			on.draw_string(typed(), Vector2(LEFT + HAND_IN, line), row, HORIZONTAL_ALIGNMENT_LEFT, -1, TYPED + 1, ink)
			line += 23.0
		line += 4.0
		for text: String in lines_for(lot, auction):
			line += HAND_STEP * float(Pen.broken(text, HAND, WIDE - HAND_IN, "pen").size())
		y = maxf(line + 24.0, y + 74.0)
	on.draw_set_transform(Vector2.ZERO)


## Everything that is written by hand under a lot.
static func lines_for(lot: Dictionary, auction: Dictionary) -> PackedStringArray:
	var out := PackedStringArray()
	for found: Dictionary in lot["found"] as Array:
		out.append(str(found["text"]))
	if str(lot["id"]) == Auction.SWITCH_LOT and str(auction.get("password_text", "")) != "":
		out.append(str(Auction.words()["catalogue"]["password"]).format({"password": auction["password_text"]}))
	return out
