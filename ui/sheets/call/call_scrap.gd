class_name CallScrap
extends Control
## A torn-off piece of paper laid beside what the player points at, with what can be said about it. It always lies right beside that, where
## it covers as little as it can, and what follows on a choice lies where the choice was. It goes as soon as something has been said.

signal said(row: Dictionary)

const Pen := preload("res://ui/pen.gd")
const Paper := preload("res://ui/paper_theme.gd")
const WIDE := 440.0
const HEAD := 29
const SMALL := 27
const OUTSIDE := 0.08            ## what a slip pays for each pixel that is not in the room it is about
const NEAR := 150.0              ## it only lies further than this from what was clicked when it would cover that: the hand is there already
const LEFT := 4000.0             ## it lies to the right of it or under it when it can, so that one knows where to look

var rows: Array[CallRow] = []
var _box: VBoxContainer
var _head: String = ""
var _heads := PackedStringArray()
var _small := PackedStringArray()
var _seed: int = 1
var _move: Tween
var _rest := Vector2.ZERO          ## where it lies when it has come down


func _init() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	_box = VBoxContainer.new()
	_box.add_theme_constant_override("separation", 1)
	_box.position = Vector2(14, 14)
	add_child(_box)


## `choices` is [{"text", "wish", "done", ...}], and the one that is pressed comes back as it was. `beside` is where one
## looks. What is in `about` is never covered, and what is in `keep_off` as little as can be, all in the measures of `room`, which is
## where it may lie. With `stays` it comes from a choice on the slip that lies there, and is laid in the same place.
func show_choices(head: String, small: String, choices: Array, beside: Rect2, about: Array, keep_off: Array, room: Rect2, home := Rect2(), stays := false) -> void:
	for row: CallRow in rows:
		_box.remove_child(row)
		row.queue_free()
	rows.clear()
	_head = head
	_seed = hash(head + small)
	for choice: Dictionary in choices:
		var row: CallRow = CallRow.make(str(choice["text"]), WIDE, bool(choice.get("wish", false)), bool(choice.get("done", false)))
		row.pressed.connect(func() -> void: said.emit(choice))
		_box.add_child(row)
		rows.append(row)
	# Long words lie better on a wide slip than on a high one, but it is the free room on the drawing that decides.
	var is_long: bool = Pen.broken(small, SMALL, WIDE - 40.0).size() > 3
	for broad: bool in [is_long, not is_long]:
		_cut(head, small, broad)
		if stays:
			_rest = _rest.min(room.end - size).max(room.position)
			if lies_on(about):
				_rest = best_place(size, Rect2(_rest, size), about, keep_off, room, home).round()
		else:
			_rest = best_place(size, beside, about, keep_off, room, home).round()
		position = _rest
		if stays or not lies_on(about):
			break
	visible = true
	queue_redraw()
	if is_inside_tree():
		if _move != null:
			_move.kill()
		position = _rest + Vector2(0, -9)
		_move = create_tween()
		_move.tween_property(self, "position", _rest, 0.11).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## A click beside it while it waits for an answer: it is knocked, so that one sees where it is.
func knock() -> void:
	if _move != null:
		_move.kill()
	position = _rest
	if not is_inside_tree():
		return
	_move = create_tween()
	for far: float in [9.0, -7.0, 4.0, 0.0]:
		_move.tween_property(self, "position", _rest + Vector2(far, 0), 0.05).set_trans(Tween.TRANS_SINE)


## Whether it covers any of these.
func lies_on(rects: Array) -> bool:
	return rects.any(func(one: Rect2) -> bool: return Rect2(_rest, size).intersects(one))


## The slip as large as what is written on it.
func _cut(head: String, small: String, broad: bool) -> void:
	var line_wide: float = WIDE * 1.4 if broad else WIDE - 40.0
	_heads = Pen.broken(head, HEAD, line_wide) if head != "" else PackedStringArray()
	_small = Pen.broken(small, SMALL, line_wide) if small != "" else PackedStringArray()
	var wide: float = 210.0
	for line: String in _heads:
		wide = maxf(wide, Pen.width_of(line, HEAD, "pen") + 34.0)
	for line: String in _small:
		wide = maxf(wide, Pen.width_of(line, SMALL) + 34.0)
	for row: CallRow in rows:
		wide = maxf(wide, row.custom_minimum_size.x + 26.0)
	var top: float = _text_height()
	_box.position = Vector2(12, top)
	var high: float = top + 13.0
	for row: CallRow in rows:
		high += row.custom_minimum_size.y + 1.0
	size = Vector2(wide, high)
	_box.size = Vector2(wide - 20.0, high - top - 10.0)


func _text_height() -> float:
	return 10.0 + (34.0 + 31.0 * float(_heads.size() - 1) if _head != "" else 0.0) + 29.0 * float(_small.size()) + (4.0 if not _small.is_empty() else 0.0)


## A place right beside `beside` where nothing of `about` is covered if there is one, and as little as can be of the rest. It rather lies in
## `home`, the room that is spoken of.
static func best_place(its_size: Vector2, beside: Rect2, about: Array, keep_off: Array, room: Rect2, home := Rect2()) -> Vector2:
	var best: Vector2 = room.position
	var least: float = INF
	var last: Vector2 = (room.end - its_size).max(room.position)
	var y: float = room.position.y
	while y <= last.y:
		var x: float = room.position.x
		while x <= last.x:
			var its := Rect2(Vector2(x, y), its_size)
			var gap := Vector2(maxf(maxf(beside.position.x - its.end.x, its.position.x - beside.end.x), 0.0), maxf(maxf(beside.position.y - its.end.y, its.position.y - beside.end.y), 0.0))
			var cost: float = gap.length() * 12.0 + maxf(gap.length() - NEAR, 0.0) * 20000.0
			if its.end.x <= beside.position.x or its.end.y <= beside.position.y:
				cost += LEFT
			if home.size != Vector2.ZERO:
				cost += (its_size.x * its_size.y - its.intersection(home).get_area()) * OUTSIDE
			for one: Rect2 in about:
				if cost >= least:
					break
				var over: float = its.intersection(one).get_area()
				if over > 0.0:
					cost += 1000000.0 + over * 100.0
			for other: Rect2 in keep_off:
				if cost >= least:
					break
				cost += its.intersection(other).get_area()
			if cost < least:
				least = cost
				best = its.position
			x += 22.0
		y += 22.0
	return best


func put_away() -> void:
	visible = false


func first() -> CallRow:
	return rows[0] if not rows.is_empty() else null


func _draw() -> void:
	var edge: PackedVector2Array = Pen.torn(Vector2(0, size.y - 2.0), Vector2(size.x, size.y - 4.0), 2.6, _seed)
	var outline := PackedVector2Array([Vector2(1, 1), Vector2(size.x - 1.0, 0)])
	var back: PackedVector2Array = edge.duplicate()
	back.reverse()
	outline.append_array(back)
	var shade: PackedVector2Array = outline.duplicate()
	for i: int in shade.size():
		shade[i] += Vector2(4, 5)
	draw_colored_polygon(shade, Color(0.06, 0.07, 0.08, 0.38))
	draw_colored_polygon(outline, Color("faf7ee"))
	outline.append(outline[0])
	draw_polyline(outline, Color("8b8577"), 1.0, true)
	var y: float = 33.0
	if _head != "":
		for i: int in _heads.size():
			Pen.write(self, Vector2(16, y + 31.0 * float(i)), _heads[i], HEAD, Pen.INK_BLACK, "pen")
		y += 31.0 * float(_heads.size() - 1)
		Pen.line(self, PackedVector2Array([Vector2(14, y + 7.0), Vector2(20.0 + Pen.width_of(_heads[-1], HEAD, "pen"), y + 5.0)]), Pen.INK_BLACK, 1.6, 2)
		y += 33.0
	for line: String in _small:
		Pen.write(self, Vector2(17, y), line, SMALL, Color("45423b"))
		y += 29.0
