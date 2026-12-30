class_name SlipPad
extends Control
## A sheet of paper with what somebody is to do, line by line, in the player's hand. What is on it stands at the top with its number, and what could be
## written on it stands under that. A click on one of those writes it last, and a click on a line on the paper rubs it out.
##
## A slip is {"id", "text", "if_not": it belongs to the last try before it, "is_try", "picked": it is on the paper}. The sheet knows nothing of what they do. It shows
## what it is given, and says what came of a click.

## All the slips after a click: those on the paper first, in their order, and then the others as they stood.
signal changed(slips: Array)
## With exact_picks: that many are ticked, and the player says that it is those. Their ids, in the order they stand on the paper.
signal confirmed(ids: Array)

const Pen := preload("res://ui/pen.gd")
const Paper := preload("res://ui/paper_theme.gd")
const LEFT := 20.0
const LETTERS := 27
const HEAD := 31
const SMALL := 23
const UNDER := 34.0              ## how far in a line stands that belongs to the one above it
const BETWEEN := 4.0

## "head", "empty", "more" and "off". Whoever uses it for something else puts their own here before show_slips().
var words: Dictionary = {}
## 0: a paper with lines in an order. Otherwise a list where this many things are ticked, no more and no fewer. Set before show_slips().
var exact_picks: int = 0
var confirm: CallRow             ## only on such a list
var _is_full: bool = false       ## one more was clicked when all of them were ticked
var rows: Array[CallRow] = []    ## what is on the paper first, and then the rest
var _slips: Array = []
var _order: Array = []           ## the ids as they were given first, so that a line that is rubbed out goes back to where it was
var _can_add: bool = true
var _written: Array[Dictionary] = []   ## what is not a row: {"kind", "text", "at"}


func _init() -> void:
	size = Vector2(432, 764)
	mouse_filter = Control.MOUSE_FILTER_STOP


func fit(room: Vector2) -> void:
	size = room
	_lay_out()


## With `can_add` false it can only be read, and what is not on the paper is left out.
func show_slips(slips: Array, can_add: bool) -> void:
	if slips.size() != _order.size() or slips.any(func(one: Dictionary) -> bool: return not _order.has(str(one["id"]))):
		_order = slips.map(func(one: Dictionary) -> String: return str(one["id"]))
	_slips = slips.duplicate(true)
	for one: Dictionary in _slips:
		one["picked"] = bool(one.get("picked", false))
	_can_add = can_add
	_is_full = false
	_lay_out()


## The ids on the paper, in their order.
func ids() -> Array:
	return _on_it().map(func(one: Dictionary) -> String: return str(one["id"]))


func _on_it() -> Array:
	return _slips.filter(func(one: Dictionary) -> bool: return bool(one["picked"]))


func _left_out() -> Array:
	var out: Array = _slips.filter(func(one: Dictionary) -> bool: return not bool(one["picked"]))
	out.sort_custom(func(one: Dictionary, other: Dictionary) -> bool: return _order.find(str(one["id"])) < _order.find(str(other["id"])))
	return out


func _click(id: String) -> void:
	if not _can_add:
		return
	if exact_picks > 0:
		_tick(id)
		return
	var had_keys: bool = rows.any(func(row: CallRow) -> bool: return row.has_focus())
	var on_it: Array = _on_it()
	var rest: Array = _left_out()
	for one: Dictionary in _slips:
		if str(one["id"]) != id:
			continue
		var was_on: bool = bool(one["picked"])
		one["picked"] = not was_on
		if was_on:
			on_it.erase(one)
			rest.append(one)
		else:
			rest.erase(one)
			on_it.append(one)
	_slips = on_it + rest
	_slips = _on_it() + _left_out()
	_lay_out()
	if had_keys and not rows.is_empty():
		for row: CallRow in rows:
			if str(row.get_meta("slip")) == id:
				row.grab_focus()
	changed.emit(_slips.duplicate(true))


## On a list everything stays where it stands. One too many is not ticked, and the list says why.
func _tick(id: String) -> void:
	var had_keys: bool = rows.any(func(row: CallRow) -> bool: return row.has_focus())
	var is_new: bool = false
	for one: Dictionary in _slips:
		if str(one["id"]) != id:
			continue
		_is_full = not bool(one["picked"]) and _on_it().size() >= exact_picks
		if not _is_full:
			one["picked"] = not bool(one["picked"])
			is_new = true
	_lay_out()
	if had_keys:
		for row: CallRow in rows:
			if str(row.get_meta("slip")) == id:
				row.grab_focus()
	if is_new:
		changed.emit(_slips.duplicate(true))


func _confirm() -> void:
	if exact_picks > 0 and _on_it().size() == exact_picks:
		confirmed.emit(ids())


## What is on the paper, as it is read: one that belongs to a try stands right under the last try before it.
func _as_read() -> Array:
	var out: Array = []
	var last_try: int = -1
	for one: Dictionary in _on_it():
		var its: Dictionary = {"slip": one, "under": false}
		if bool(one.get("if_not", false)) and last_try >= 0:
			its["under"] = true
			out.insert(last_try + 1, its)
			continue
		out.append(its)
		if bool(one.get("is_try", false)):
			last_try = out.size() - 1
	return out


func _lay_out() -> void:
	for row: CallRow in rows:
		remove_child(row)
		row.queue_free()
	rows.clear()
	if confirm != null:
		remove_child(confirm)
		confirm.queue_free()
		confirm = null
	_written.clear()
	if exact_picks > 0:
		_lay_out_list()
		return
	var y: float = 46.0
	_written.append({"kind": "head", "text": str(words.get("head", "")), "at": Vector2(LEFT, y)})
	y += 24.0
	var number: int = 0
	for one: Dictionary in _as_read():
		var row: CallRow
		if bool(one["under"]):
			row = _row(one["slip"], LEFT + UNDER, y)
			_written.append({"kind": "under", "text": "", "at": Vector2(LEFT + UNDER, y)})
		else:
			number += 1
			row = _row(one["slip"], LEFT, y)
			_written.append({"kind": "number", "text": "%d." % number, "at": Vector2(LEFT + 3.0, y + 26.0)})
		row.is_plain = true
		y += row.size.y + BETWEEN
	if number == 0:
		y = _small(str(words.get("empty", "")), y)
	elif _can_add:
		y = _small(str(words.get("off", "")), y + 6.0)
	if _can_add and not _left_out().is_empty():
		y += 20.0
		_written.append({"kind": "rule", "text": "", "at": Vector2(LEFT, y)})
		y = _small(str(words.get("more", "")), y + 12.0) + 6.0
		for one: Dictionary in _left_out():
			y += _row(one, LEFT, y).size.y + BETWEEN
	queue_redraw()


## A question with a box before each answer, and under them how many are left to tick. The paper is as long as that needs.
func _lay_out_list() -> void:
	var y: float = 46.0
	var heads: PackedStringArray = Pen.broken(str(words.get("head", "")), HEAD, size.x - LEFT * 2.0 - 6.0, "pen")
	for i: int in heads.size():
		_written.append({"kind": "head" if i == heads.size() - 1 else "head_over", "text": heads[i], "at": Vector2(LEFT, y)})
		y += 34.0
	y -= 8.0
	for one: Dictionary in _slips:
		var row: CallRow = _row(one, LEFT, y)
		row.is_plain = true
		_written.append({"kind": "ticked" if bool(one["picked"]) else "open", "text": "", "at": Vector2(LEFT + 4.0, y + 8.0)})
		y += row.size.y + BETWEEN + 6.0
	var count: int = _on_it().size()
	var left: String = str(words.get("full" if _is_full else ("enough" if count == exact_picks else ("none" if count == 0 else "one_more")), ""))
	y = _small(left, y + 4.0, "small_red" if _is_full else "small")
	confirm = CallRow.make(str(words.get("confirm", "")), size.x - LEFT - 6.0, true, false, LETTERS)
	confirm.disabled = count != exact_picks or not _can_add
	confirm.focus_mode = Control.FOCUS_NONE if confirm.disabled else Control.FOCUS_ALL
	confirm.position = Vector2(LEFT - 2.0, y + 6.0)
	confirm.size = confirm.custom_minimum_size
	confirm.pressed.connect(_confirm)
	add_child(confirm)
	size.y = confirm.position.y + confirm.size.y + 20.0
	queue_redraw()


func _row(slip: Dictionary, x: float, y: float) -> CallRow:
	var row: CallRow = CallRow.make(str(slip["text"]), size.x - x - 6.0, false, false, LETTERS)
	row.position = Vector2(x, y)
	row.size = row.custom_minimum_size
	row.set_meta("slip", str(slip["id"]))
	if _can_add:
		row.pressed.connect(_click.bind(str(slip["id"])))
	else:
		row.focus_mode = Control.FOCUS_NONE
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(row)
	rows.append(row)
	return row


func _small(text: String, y: float, kind: String = "small") -> float:
	for line: String in Pen.broken(text, SMALL, size.x - LEFT - 24.0):
		y += 25.0
		_written.append({"kind": kind, "text": line, "at": Vector2(LEFT + 3.0, y)})
	return y + 6.0


func _draw() -> void:
	# A page torn out of a squared notebook: the holes are at the top, and it lies a little crooked.
	var page := PackedVector2Array([Vector2(2, 5), Vector2(size.x - 5.0, 1), Vector2(size.x - 1.0, size.y - 6.0), Vector2(5, size.y - 2.0)])
	var shade: PackedVector2Array = page.duplicate()
	for i: int in shade.size():
		shade[i] += Vector2(5, 6)
	draw_colored_polygon(shade, Color(0.06, 0.07, 0.08, 0.34))
	draw_colored_polygon(page, Color("f4f1e6"))
	var squares := Color(0.42, 0.53, 0.62, 0.15)
	var at: float = 24.0
	while at < size.y - 8.0:
		draw_line(Vector2(5, at), Vector2(size.x - 6.0, at - 3.0), squares, 1.0, true)
		at += 20.0
	at = 20.0
	while at < size.x - 8.0:
		draw_line(Vector2(at, 5), Vector2(at + 3.0, size.y - 6.0), squares, 1.0, true)
		at += 20.0
	page.append(page[0])
	draw_polyline(page, Color("8b8577"), 1.0, true)
	at = 16.0
	while at < size.x - 14.0:
		draw_circle(Vector2(at, 12.0 - 4.0 * at / size.x), 3.4, Color(0.23, 0.21, 0.18, 0.72))
		at += 21.0
	for one: Dictionary in _written:
		var where: Vector2 = one["at"]
		match str(one["kind"]):
			"head":
				Pen.write(self, where, str(one["text"]), HEAD, Pen.INK_BLACK, "pen")
				Pen.line(self, PackedVector2Array([where + Vector2(-2, 8), where + Vector2(6.0 + Pen.width_of(str(one["text"]), HEAD, "pen"), 6)]), Pen.INK_BLACK, 1.8, 3)
			"head_over":
				Pen.write(self, where, str(one["text"]), HEAD, Pen.INK_BLACK, "pen")
			"open", "ticked":
				Pen.box(self, Rect2(where, Vector2(17, 17)), Pen.INK_BLACK, 1.8, int(where.y))
				if str(one["kind"]) == "ticked":
					Pen.tick(self, where + Vector2(-1, -5), 24.0, Paper.TICK_GREEN, 3.0)
			"small_red":
				Pen.write(self, where, str(one["text"]), SMALL, Pen.RED_PEN)
			"number":
				Pen.write(self, where, str(one["text"]), LETTERS, Pen.INK_BLACK)
			"under":
				Pen.line(self, PackedVector2Array([where + Vector2(4, 0), where + Vector2(5, 17), where + Vector2(21, 17)]), Pen.INK_BLACK, 2.0, 11)
			"small":
				Pen.write(self, where, str(one["text"]), SMALL, Color("5c574c"))
			"rule":
				Pen.line(self, PackedVector2Array([where, Vector2(size.x - 24.0, where.y - 2.0)]), Color("8b8577"), 1.4, 21)
