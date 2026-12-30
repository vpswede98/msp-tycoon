class_name CallPad
extends Control
## The small pad beside the drawing: what can be asked of the customer, what has to work, what Zeb has in his bag, and how the
## call can end.

signal asked(what: String)
## Something from his bag has been taken hold of, or let go of over the drawing at `where` on the screen.
signal bag_taken(item: String)
signal bag_dropped(item: String, where: Vector2)
signal ended(how: String)

const Pen := preload("res://ui/pen.gd")
const Paper := preload("res://ui/paper_theme.gd")
const LEFT := 22.0
const LETTERS := 27
const HOME_LETTERS := 33         ## the way home, when everything works
const ROW := 29.0
var wide: float:
	get:
		return size.x - LEFT - 14.0

var words: Dictionary = {}
var on_paper: bool = false       ## what is taken out of the bag is only drawn
var rows: Array[CallRow] = []
var _entries: Array[Dictionary] = []   ## headings, needs and boxes, drawn by hand
var _needs_before: Dictionary = {}
var _dragging: String = ""
var _call: Dictionary = {}
var _left: float = 0.0


func _init() -> void:
	size = Vector2(360, 860)
	mouse_filter = Control.MOUSE_FILTER_STOP


func fit(room: Vector2) -> void:
	if size == room:
		return
	size = room
	if not _call.is_empty():
		show_call(_call)


func show_call(call: Dictionary) -> void:
	_call = call
	var before: Dictionary = _needs_before.duplicate()
	_lay_out(call, [])
	# When there is no room left, the questions about a place he is finished with go first, and then those that have been answered.
	var hidden: Array[String] = []
	for what: String in _least_wanted(call):
		if _left >= 0.0:
			break
		hidden.append(what)
		_needs_before = before.duplicate()
		_lay_out(call, hidden)


func _least_wanted(call: Dictionary) -> Array[String]:
	var finished: Array[String] = []
	var answered: Array[String] = []
	# Only where he goes from one place to another is there one that he is finished with.
	var at: String = str(call.get("at", ""))
	for one: Dictionary in call["customer_asks"]:
		var what: String = str(one["what"])
		if at != "" and (call["drawing"]["things"] as Array).any(func(thing: Dictionary) -> bool: return what.begins_with(str(thing["room"]) + "_") and str(thing["room"]) != at):
			finished.append(what)
		elif _is_asked(call, what):
			answered.append(what)
	finished.append_array(answered)
	return finished


func _is_asked(call: Dictionary, what: String) -> bool:
	return (call["can_ask"] as Array).any(func(entry: Dictionary) -> bool: return str(entry["about"]) == "customer" and str(entry["what"]) == what and bool(entry["asked"]))


func _lay_out(call: Dictionary, hidden: Array[String]) -> void:
	for row: CallRow in rows:
		remove_child(row)
		row.queue_free()
	rows.clear()
	_entries.clear()
	var y: float = 48.0
	var shown_asks: Array = (call["customer_asks"] as Array).filter(func(one: Dictionary) -> bool: return not hidden.has(str(one["what"])))
	if not shown_asks.is_empty():
		y = _heading(str(words["ask_two" if str(call["customer"]).contains(" and ") else "ask"]).format({"who": str(call["customer"]).get_slice(" ", 0)}), y)
		for one: Dictionary in shown_asks:
			y = _row(str(one["text"]), y, _is_asked(call, str(one["what"])), func() -> void: asked.emit(str(one["what"])))
		y += 20.0
	if not (call["needs"] as Array).is_empty():
		y = _heading(str(words["all_work" if bool(call["works"]) else "needs"]), y)
		# As long as he has not begun, it is the old box that all of it works with. That is nothing to tick off.
		var is_before: bool = not bool(call["works"]) and not (call.get("slips", []) as Array).is_empty()
		for need: Dictionary in call["needs"]:
			var lines: PackedStringArray = Pen.broken(CallLayout.short_name(str(need["name"])), LETTERS, wide - 34.0)
			var id: String = str(need["id"])
			_entries.append({"kind": "need", "lines": lines, "y": y, "ok": bool(need["ok"]), "open": on_paper or is_before, "seed": hash(id), "new": _needs_before.has(id) and bool(_needs_before[id]) != bool(need["ok"])})
			_needs_before[id] = bool(need["ok"])
			y += ROW * float(lines.size()) + 2.0
		y += 22.0
	var ends: Array = (call["can_end"] as Array).duplicate()
	ends.reverse()
	if bool(call["works"]):
		# The job is done, so what is left to do stands under the ticks. Nothing at the foot is where "Leave it for today" was.
		for one: Dictionary in ends:
			var home: CallRow = CallRow.make(str(one["text"]), wide, true, false, HOME_LETTERS)
			_add(home, y - 8.0, func() -> void: ended.emit(str(one["how"])))
			y += home.custom_minimum_size.y + 38.0
		ends = []
	if not (call["bag"] as Array).is_empty() and (not bool(call["works"]) or (call["can_end"] as Array).size() > 0 and (call["bag"] as Array).any(func(box: Dictionary) -> bool: return not bool(box["used"]))):
		# When he can only take one of them, the one he has is ringed.
		var one_fits: bool = (call["bag"] as Array).any(func(box: Dictionary) -> bool: return not bool(box.get("carried", true)))
		y = _heading(str(words["one" if one_fits else "bag"]), y)
		# Fit two or three abreast when the pad is wide enough so boxes never spill onto the footer buttons.
		var cols: int = 3 if wide >= 600.0 else (2 if size.x > 560.0 else 1)
		if (call["bag"] as Array).size() == 1:
			cols = 1  # one box has nothing to share the row with
		var col_wide: float = minf(wide / float(cols), 320.0) if cols == 1 else wide / float(cols)
		var col: int = 0
		for box: Dictionary in call["bag"]:
			var under: float = _bag(box, y, col_wide * float(col), col_wide, cols >= 3)
			col += 1
			if col >= cols:
				col = 0
				y = under
		if col > 0:
			y += 68.0
	var foot: float = size.y - 22.0
	for one: Dictionary in ends:
		var row: CallRow = CallRow.make(str(one["text"]), wide, false, false, LETTERS)
		foot -= row.custom_minimum_size.y
		_add(row, foot, func() -> void: ended.emit(str(one["how"])))
	if not ends.is_empty():
		_entries.append({"kind": "rule", "y": foot - 8.0})
	_left = foot - 14.0 - y
	queue_redraw()


## Between the last thing and what stands at the foot.
func room_left() -> float:
	return _left


func _heading(text: String, y: float) -> float:
	_entries.append({"kind": "heading", "text": text, "y": y})
	return y + 17.0


func _row(text: String, y: float, done: bool, act: Callable) -> float:
	var row: CallRow = CallRow.make(text, wide, false, done, LETTERS)
	_add(row, y, act)
	return y + row.custom_minimum_size.y - 4.0


func _add(row: CallRow, y: float, act: Callable) -> void:
	row.position = Vector2(LEFT - 4.0, y)
	row.size = row.custom_minimum_size
	row.pressed.connect(act)
	add_child(row)
	rows.append(row)


func _bag(box: Dictionary, y: float, x: float, max_wide: float = 320.0, compact: bool = false) -> float:
	var item: String = str(box["item"])
	_entries.append({"kind": "bag", "item": item, "y": y, "x": x, "compact": compact, "room": minf(wide - x, max_wide), "says": _beside(box), "used": bool(box["used"]), "taken": bool(box.get("carried", true)) and (_call["bag"] as Array).any(func(one: Dictionary) -> bool: return not bool(one.get("carried", true)))})
	var row: CallRow = CallRow.make("%s, %s" % [str(box["name"]), str(words["drawn" if on_paper else "used"]) if bool(box["used"]) else Paper.kr(int(box["price"]))], minf(wide - x, max_wide) + (16.0 if compact else 0.0), false, false, 19 if compact else LETTERS)
	row.is_plain = true
	row.disabled = bool(box["used"])
	row.focus_mode = Control.FOCUS_NONE if row.disabled else Control.FOCUS_ALL
	row.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
	_add(row, y, func() -> void:
		_dragging = item
		bag_taken.emit(item))
	# The whole of it can be taken hold of, also the box that is drawn there.
	row.position.x += x
	row.size = Vector2(minf(wide - x, max_wide), 68)
	row.custom_minimum_size = row.size
	return y + 68.0


## What is written beside a box in his bag.
func _beside(box: Dictionary) -> Array:
	# Where he goes with a paper nobody puts the box anywhere for him.
	if not (_call.get("slips", []) as Array).is_empty():
		return [] if bool(box["used"]) else words.get("by_himself", []) as Array
	return _makes_networks(str(box["item"]))


## What is written beside a box that can keep things apart, where that is what the evening is about.
func _makes_networks(item: String) -> Array:
	return (words.get("makes_networks", {}) as Dictionary).get(item, []) if bool(_call.get("idea", false)) else []


## The largest letters, up to 20, with which these lines have room beside the box.
static func beside_letters(lines: Array, room: float) -> int:
	var letters: int = 20
	while letters > 15 and lines.any(func(line: String) -> bool: return Pen.width_of(line, letters) > room):
		letters -= 1
	return letters


## How far to the right the box from his bag goes, from the edge of the pad's text.
static func bag_box_end(ports: int, compact: bool) -> float:
	return (12.0 if compact else 27.0) + 8.0 + (18.0 if compact else 21.0) * float(ports) + (12.0 if ports == 5 else 0.0)


## Let go of the mouse over the drawing, and it has been put there.
func _input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if _dragging != "" and click != null and not click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
		var item: String = _dragging
		_dragging = ""
		if not get_global_rect().has_point(click.position):
			bag_dropped.emit(item, click.position)


func _draw() -> void:
	# A small block with a glued edge at the top, a little crooked, with the pages before torn off.
	var outline := PackedVector2Array([Vector2(3, 8), Vector2(size.x - 6.0, 4), Vector2(size.x - 2.0, size.y - 10.0), Vector2(7, size.y - 5.0)])
	for i: int in 3:
		var under: PackedVector2Array = outline.duplicate()
		for p: int in under.size():
			under[p] += Vector2(7.0 - 2.0 * float(i), 9.0 - 3.0 * float(i))
		draw_colored_polygon(under, Paper.SHADOW if i == 0 else Color("d9d3c2"))
		if i > 0:
			draw_polyline(under, Color("a39d8d"), 1.0, true)
	draw_colored_polygon(outline, Color("f7f3e7"))
	outline.append(outline[0])
	draw_polyline(outline, Color("8b8577"), 1.0, true)
	draw_colored_polygon(PackedVector2Array([Vector2(3, 7), Vector2(size.x - 6.0, 3), Vector2(size.x - 6.0, 21), Vector2(3, 25)]), Color("7d3b30"))
	draw_line(Vector2(3, 25), Vector2(size.x - 6.0, 21), Color("5d2a22"), 1.2, true)
	for entry: Dictionary in _entries:
		var y: float = entry["y"]
		match str(entry["kind"]):
			"heading":
				Pen.write(self, Vector2(LEFT, y + 6.0), str(entry["text"]), 31, Pen.INK_BLACK, "pen")
				Pen.line(self, PackedVector2Array([Vector2(LEFT - 3.0, y + 14.0), Vector2(LEFT + 6.0 + Pen.width_of(str(entry["text"]), 31, "pen"), y + 12.0)]), Pen.INK_BLACK, 1.8, int(y))
			"need":
				var ok: bool = entry["ok"]
				if bool(entry["open"]):
					# Nothing is done yet, so nothing works and nothing is wrong.
					Pen.box(self, Rect2(LEFT + 1.0, y + 7.0, 15, 15), Pen.INK_BLACK, 1.6, int(entry["seed"]))
				elif ok:
					Pen.tick(self, Vector2(LEFT - 2.0, y + 3.0), 21.0, Paper.TICK_GREEN, 2.8)
				else:
					Pen.cross(self, Vector2(LEFT + 8.0, y + 15.0), 7.5, Pen.RED_PEN, 2.6, int(entry["seed"]))
				for i: int in (entry["lines"] as PackedStringArray).size():
					Pen.write(self, Vector2(LEFT + 30.0, y + 23.0 + ROW * float(i)), entry["lines"][i], LETTERS, Pen.INK_BLACK)
			"bag":
				var ink: Color = Color("a39d8d") if bool(entry["used"]) else Pen.INK_BLACK
				var ports: int = 8 if str(entry["item"]) == "s8" else 5
				var compact: bool = bool(entry.get("compact", false))
				var step: float = 18.0 if compact else 21.0
				var box := Rect2(LEFT + (12.0 if compact else 27.0) + float(entry["x"]), y + 36.0, 8.0 + step * float(ports) + (12.0 if ports == 5 else 0.0), 26)
				Pen.box(self, box, ink, 2.0, hash(entry["item"]))
				if bool(entry["taken"]) and not bool(entry["used"]):
					Pen.box(self, box.grow(7.0), CallLayout.COLOURED, 2.6, 31)
					Pen.tick(self, Vector2(box.end.x + 14.0, box.position.y - 2.0), 22.0, CallLayout.COLOURED, 3.0)
				for i: int in ports:
					Pen.box(self, Rect2(box.position.x + 6.0 + step * float(i) + (12.0 if ports == 5 and i > 0 else 0.0), box.end.y - 21.0, step - 6.0, 15), ink, 1.4, i + 7)
				var says: Array = entry["says"]
				if not says.is_empty():
					var letters: int = beside_letters(says, float(entry["room"]) - bag_box_end(ports, compact) - 10.0)
					for i: int in says.size():
						Pen.write(self, Vector2(box.end.x + 10.0, y + 48.0 + 17.0 * float(i)), str(says[i]), letters, ink)
			"rule":
				Pen.line(self, PackedVector2Array([Vector2(LEFT - 6.0, y), Vector2(size.x - 24.0, y - 2.0)]), Color("8b8577"), 1.4, 77)
