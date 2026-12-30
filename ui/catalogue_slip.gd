class_name CatalogueSlip
extends Control
## The catalogue in the player's hand, folded so that one lot is seen, at the foot of the view beside what is said. It comes up when something has been
## found, and what it was is written there with the pen. While a lot is being sold it stays: the lot, the bid that stands, the player's own highest
## price, and under them the two things that can be done.
##
## It only shows. Bidding tells it what the room has seen, which is not always all that the host knows already.

const Pen := preload("res://ui/pen.gd")
const Paper := preload("res://ui/paper_theme.gd")
const Mark := preload("res://ui/sheets/call/pencil_mark.gd")
const WIDE := 384.0
const EDGE := 26.0                ## from its left edge to the writing
const KEYS_AT := 20.0
const RISE := 0.42
const FALL := 0.30
const FOUND_SIZE := 24
const FOLD := 14.0

signal wrote(seconds: float)      ## the pen has begun
signal struck

var _lot: Dictionary = {}
var _found: String = ""
var _pen: Mark
var _pen_time: float = 0.0
var _pen_waits: float = 0.0
var _until: float = 0.0
var _bid: Dictionary = {}         ## {"text", "limit", "past", "hand", "let_go", "can_hand", "can_let_go", "out"}, or {} when nothing is sold
var _strike: Mark
var _strike_time: float = -1.0
var _up: float = 0.0              ## 0 is under the edge of the view, 1 is up
var _wanted: float = 0.0
var _speed: float = 0.0
var _nudge: float = 0.0
## A page lies in front of it, or it is dark: then it is down, and comes up again by itself.
var covered: bool = false
var _high: float = 200.0
var _hud: Hud


func _init(hud: Hud) -> void:
	_hud = hud
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	visible = false


static func _play() -> Dictionary:
	return Auction.words()["play"]


# ---------------------------------------------------------------------------

## Something has been found: `text` is written under the lot's name. `seconds` is how long it stays afterwards.
func show_found(lot: Dictionary, text: String, is_new: bool, seconds: float) -> void:
	_lot = lot
	_found = text
	_pen = Mark.new()
	var y: float = 74.0
	for row: String in Pen.broken(text, FOUND_SIZE, WIDE - EDGE * 2.0, "pen"):
		_pen.words(row, Vector2(EDGE, y), FOUND_SIZE, Pen.INK_BLUE)
		y += 27.0
	_high = y + 12.0
	_pen_time = 0.0 if is_new else INF
	_pen_waits = RISE * 0.8
	_until = _now() + seconds + (_pen.seconds() if is_new else 0.0)
	_come(1.0)
	queue_redraw()
	if is_new:
		await get_tree().create_timer(_pen_waits).timeout
		if _found == text:
			wrote.emit(_pen.seconds())


## What is being sold, and what can be done about it. {} puts it away.
func show_bid(lot: Dictionary, bid: Dictionary) -> void:
	if bid.is_empty():
		_bid = {}
		if _found == "":
			_come(0.0)
		return
	var other: bool = _lot.is_empty() or str(_lot["id"]) != str(lot["id"]) or _bid.is_empty()
	var was_past: bool = not other and bool(_bid.get("past", false))
	_lot = lot
	_bid = bid
	_found = ""
	_high = 236.0
	if other:
		_strike = null
		_strike_time = INF
	if bool(bid["past"]) and (other or not was_past):
		_strike = null                       # made when it is drawn, over the words as they are
		_strike_time = INF if other else 0.0
		if not other:
			struck.emit()
	_come(1.0)
	queue_redraw()


func is_up() -> bool:
	return _wanted > 0.0


func put_away() -> void:
	_bid = {}
	_found = ""
	_come(0.0)


## The paper jumps a little in the hand: another bid.
func nudge() -> void:
	_nudge = 1.0


func _come(to: float) -> void:
	_wanted = to
	if to > 0.0:
		visible = true


static func _now() -> float:
	return Time.get_ticks_msec() / 1000.0


## Up like a hand that lifts it: quick at first, a little too far, and then still.
func _process(delta: float) -> void:
	if not visible and _wanted == 0.0:
		return
	visible = true
	delta = minf(delta, 0.05)
	if _found != "" and _now() > _until:
		_found = ""
		if _bid.is_empty():
			_come(0.0)
	var to: float = 0.0 if covered else _wanted
	var pull: float = 120.0 if to > 0.0 else 70.0
	_speed += ((to - _up) * pull - _speed * (15.0 if to > 0.0 else 17.0)) * delta
	_up += _speed * delta
	_nudge = move_toward(_nudge, 0.0, delta * 4.0)
	if _pen != null and _pen_time < _pen.seconds():
		_pen_waits -= delta
		if _pen_waits <= 0.0:
			_pen_time += delta
	if _strike_time < 1.0:
		_strike_time += delta
	if _wanted == 0.0 and _up < 0.004 and absf(_speed) < 0.02:
		visible = false
	queue_redraw()


# ---------------------------------------------------------------------------
# Drawing

## Beside the paper with what is said, and not out in the corner of a wide screen.
func paper_rect() -> Rect2:
	var u: float = _hud.unit()
	var view: Vector2 = get_viewport_rect().size
	var speech: float = minf(view.x * 0.56, 1080.0 * u) * 0.5 + 34.0 * u
	var x: float = minf(view.x * 0.5 + speech, view.x - (WIDE + 14.0) * u)
	return Rect2(x, view.y - _high * u, WIDE * u, (_high + 60.0) * u)


func _draw() -> void:
	if _lot.is_empty():
		return
	var u: float = _hud.unit()
	var at: Rect2 = paper_rect()
	var down: float = (1.0 - _up) * (_high + 30.0) * u - sin(_nudge * PI) * 7.0 * u
	draw_set_transform(at.position + Vector2(0, down), deg_to_rad(-0.8), Vector2.ONE)
	draw_rect(Rect2(Vector2(5, 5) * u, at.size), Color(0, 0, 0, 0.42))
	draw_rect(Rect2(Vector2(-3.0 * u, 3.0 * u), at.size), Color("cfc9b8"))
	draw_rect(Rect2(Vector2.ZERO, at.size), CataloguePage.PAGE)
	# Folded double: the edge at the top is round, and dark under it.
	for i: int in 5:
		draw_line(Vector2(0, float(i) * 1.6 * u), Vector2(at.size.x, float(i) * 1.6 * u), Color(0.2, 0.18, 0.14, 0.20 * (1.0 - float(i) / 5.0)), 1.6 * u)
	draw_rect(Rect2(Vector2.ZERO, at.size), Color(Paper.PENCIL, 0.8), false, 1.0)
	draw_string(CataloguePage.typed(), Vector2(EDGE, 39) * u, str(_lot["id"]), HORIZONTAL_ALIGNMENT_LEFT, -1, _px(20), CataloguePage.COPIED)
	draw_string(CataloguePage.typed(), Vector2(EDGE + 40.0, 39) * u, _fits(str(_lot["name"]), 20, WIDE - EDGE - 52.0), HORIZONTAL_ALIGNMENT_LEFT, -1, _px(20), CataloguePage.COPIED)
	_ring(Rect2(EDGE - 11.0, 16.0, 45.0, 34.0), u)
	if _found != "":
		_draw_found(u)
	elif not _bid.is_empty():
		_draw_bid(u)
	draw_set_transform(Vector2.ZERO)


func _px(letters: float) -> int:
	return maxi(12, roundi(letters * _hud.unit()))


## As much of the name as there is room for: up to a comma, or up to the last thing named. Never half a word.
func _fits(text: String, letters: int, wide: float) -> String:
	var out: String = text
	while CataloguePage.typed().get_string_size(out, HORIZONTAL_ALIGNMENT_LEFT, -1, letters).x > wide:
		var end: int = maxi(out.rfind(","), out.rfind(" and "))
		if end <= 0:
			break
		out = out.left(end)
	return out


func _ring(rect: Rect2, u: float) -> void:
	Pen.ring(self, Rect2(rect.position * u, rect.size * u), Color("3a3733"), 2.4 * u, 400 + int(_lot["id"]))


func _write(at: Vector2, text: String, letters: float, ink: Color) -> void:
	Pen.write(self, at * _hud.unit(), text, _px(letters), ink, "pen")


func _draw_found(u: float) -> void:
	# The marks are made in the measure of the design, so the larger screens get them drawn larger.
	var left: float = _pen_time
	for part: Dictionary in _pen.parts:
		if left <= 0.0:
			return
		var text: String = part["text"]
		var takes: float = Mark._time_of(part)
		var shown: int = text.length() if left >= takes else int(ceilf(left / takes * float(text.length())))
		Pen.write(self, (part["at"] as Vector2) * u, text.left(shown), _px(FOUND_SIZE), Pen.INK_BLUE, "pen")
		left -= takes


## The red word from the stickers, and beside it who has it.
func _draw_sold(u: float) -> void:
	var to: String = str(_bid["sold"])
	if to == "nobody":
		_write(Vector2(EDGE, 188), str(_play()["went"][to]), 28, CataloguePage.COPIED)
		return
	Pen.write(self, Vector2(EDGE + 4.0, 196) * u, str(Auction.words()["catalogue"]["sold"]), _px(46), Pen.RED_PEN, "pen")
	_write(Vector2(EDGE + 128.0, 190), str(_play()["sold_to"][to]), 24, Pen.RED_PEN if to == "you" else CataloguePage.COPIED)


func _draw_bid(u: float) -> void:
	draw_string(CataloguePage.typed(), Vector2(EDGE, 82) * u, str(_bid["text"]), HORIZONTAL_ALIGNMENT_LEFT, -1, _px(24), CataloguePage.COPIED)
	var mine: String = str(_bid["limit"])
	_write(Vector2(EDGE, 118), mine, 26, Pen.INK_BLUE)
	if bool(_bid["past"]):
		_draw_strike(mine, u)
	draw_line(Vector2(EDGE, 136) * u, Vector2(WIDE - EDGE, 135) * u, Color(CataloguePage.COPIED, 0.45), maxf(1.0, u))
	if str(_bid.get("sold", "")) != "":
		_draw_sold(u)
		return
	if bool(_bid["can_hand"]):
		var x: float = _key(Vector2(KEYS_AT, 150), str(_play()["key_hand"]), u)
		x = _mouse(Vector2(x + 8.0, 151), u)
		# A bid of four figures takes more room, and is written a little smaller.
		var text: String = str(_bid["hand"])
		var room: float = WIDE - 14.0 - (x + 9.0)
		_write(Vector2(x + 9.0, 173), text, minf(24.0, 24.0 * room / Pen.width_of(text, 24, "pen")), Pen.INK_BLACK)
	if bool(_bid["can_let_go"]):
		var x: float = _key(Vector2(KEYS_AT, 190), str(_play()["key_let_go"]), u)
		_write(Vector2(x + 9.0, 213), str(_bid["let_go"]), 24, Pen.INK_BLACK)
	elif bool(_bid.get("out", false)):
		_write(Vector2(EDGE, 178), str(_play()["out"]), 25, Pen.GRAPHITE)


func _draw_strike(mine: String, u: float) -> void:
	if _strike == null:
		_strike = Mark.new()
		var price: String = mine.get_slice(": ", 1)
		var from: float = EDGE + Pen.width_of(mine.trim_suffix(price), 26, "pen")
		_strike.stroke(PackedVector2Array([Vector2(from - 7.0, 112), Vector2(from + Pen.width_of(price, 26, "pen") + 9.0, 106)]), 3.0, 91, Pen.INK_BLUE)
	var points: PackedVector2Array = _strike.parts[0]["points"]
	# Slower than any other line in the catalogue.
	var share: float = clampf(_strike_time / 0.38, 0.0, 1.0)
	var some := PackedVector2Array()
	for point: Vector2 in Mark._cut(points, share):
		some.append(point * u)
	if some.size() > 1:
		draw_polyline(some, Pen.INK_BLUE, 3.0 * u, true)


## A key of the keyboard, drawn with the pen. Returns where it ends.
func _key(at: Vector2, called: String, u: float) -> float:
	var wide: float = maxf(32.0, Pen.width_of(called, 20, "pen") + 16.0)
	Pen.box(self, Rect2(at * u, Vector2(wide, 30.0) * u), Pen.INK_BLACK, 1.7 * u, 500 + called.length())
	_write(at + Vector2((wide - Pen.width_of(called, 20, "pen")) * 0.5, 22.0), called, 20, Pen.INK_BLACK)
	return at.x + wide


## A mouse, drawn with the same pen, with its left button filled in. Returns where it ends.
func _mouse(at: Vector2, u: float) -> float:
	var ink: Color = Pen.INK_BLACK
	var round_it := PackedVector2Array()
	for i: int in 25:
		var turn: float = TAU * float(i) / 24.0 - 0.2
		# Longer than wide, and flatter at the sides than an egg.
		round_it.append((at + Vector2(9.5 + signf(cos(turn)) * pow(absf(cos(turn)), 0.8) * 9.2, 14.0 + sin(turn) * 13.6)) * u)
	draw_polyline(round_it, ink, 1.7 * u, true)
	draw_line((at + Vector2(0.6, 12.4)) * u, (at + Vector2(18.6, 11.8)) * u, ink, 1.5 * u, true)
	draw_line((at + Vector2(9.7, 0.6)) * u, (at + Vector2(9.4, 12.0)) * u, ink, 1.5 * u, true)
	for i: int in 4:
		var x: float = 2.4 + 2.0 * float(i)
		draw_line((at + Vector2(x, 10.6)) * u, (at + Vector2(minf(x + 2.6, 8.8), 3.2 + absf(float(i) - 2.4) * 1.2)) * u, ink, 1.7 * u, true)
	return at.x + 19.0


## For a test: what stands on it now.
func shown() -> Dictionary:
	return {"lot": str(_lot.get("id", "")), "found": _found, "bid": _bid.duplicate()} if is_up() else {}
