extends Control
## The paper with how we do it, in the player's own hand. Each line is a sentence, and what is chosen for it is done to the sentence itself:
## a number that is the same everywhere is underlined twice, one that is looked up leaves a blank to fill in, and a line that is left out is
## struck through. Under each stands, in print, what will happen at the next home. A click on a line opens it: its three ways stand in the
## margin, with what each of them takes there, and a ring is drawn round the one that counts. Nothing is chosen before one of them is clicked.
##
## It is as large as the drawings (CallLayout.SIZE), so that both can lie in the same place. It changes nothing but itself, and says so with `chosen`.

signal chosen(line: String, how: String)
signal sounded(sound: String, volume_db: float)

const Pen := preload("res://ui/pen.gd")
const Paper := preload("res://ui/paper_theme.gd")
const SIZE := CallLayout.SIZE
const LEFT := 96.0
const TOP := 132.0
const PITCH := 119.0
const LETTERS := 36
const PRINT := 23
const MARGIN_AT := 1094.0        ## where the red line of the margin is
const PRICE := 22
const CHOICE := 29
const CHOICE_ROW := 35.0
const BLANK := 128.0             ## no blank is shorter than this
const STROKE := 0.26             ## seconds for the pen
const HOWS: PackedStringArray = ["same", "look", "leave"]

var pace: float = 1.0
var words: Dictionary = {}       ## data/standard.json, "sheet"
var stamp: String = ""           ## "Paper 1", in the corner
var locked: bool = false         ## it is only read now

var _lines: Array = []           ## from the state
var _choices: Dictionary = {}    ## line -> how, as it stands on the paper now
var _on: int = 0                 ## the line that is worked on
var _over: int = -1              ## the line under the mouse
var _hover: String = ""          ## one of the three, under the mouse or the arrow keys
var _since: Dictionary = {}      ## line -> how long ago the pen began on it


func _init() -> void:
	custom_minimum_size = SIZE
	size = SIZE
	focus_mode = Control.FOCUS_ALL
	mouse_filter = Control.MOUSE_FILTER_STOP
	for change: Signal in [focus_entered, focus_exited]:
		change.connect(queue_redraw)
	mouse_exited.connect(func() -> void:
		_hover = ""
		_over = -1
		queue_redraw())


func show_lines(lines: Array, choices: Dictionary) -> void:
	_lines = lines
	_choices = choices.duplicate()
	queue_redraw()


func choices() -> Dictionary:
	return _choices.duplicate()


## The lines nobody has decided yet.
func left() -> int:
	return _lines.filter(func(line: Dictionary) -> bool: return not _choices.has(str(line["id"]))).size()


func choose(line: String, how: String) -> void:
	if locked or str(_choices.get(line, "")) == how:
		return
	_choices[line] = how
	_since[line] = 0.0
	sounded.emit("pencil_line" if how != "look" else "pencil_write", -9.0)
	chosen.emit(line, how)
	queue_redraw()


func work_on(number: int) -> void:
	_on = clampi(number, 0, maxi(0, _lines.size() - 1))
	_hover = ""
	queue_redraw()


func _process(delta: float) -> void:
	for line: String in _since.keys():
		_since[line] = float(_since[line]) + delta * pace
		if float(_since[line]) > STROKE:
			_since.erase(line)
		queue_redraw()


# ---------------------------------------------------------------------------
# Mouse and keyboard

func row_rect(number: int) -> Rect2:
	return Rect2(40.0, TOP + PITCH * float(number) - 34.0, SIZE.x - 70.0, PITCH - 6.0)


func choice_rect(number: int, how: String) -> Rect2:
	var place: int = HOWS.find(how)
	return Rect2(MARGIN_AT + 14.0, TOP + PITCH * float(number) - 34.0 + CHOICE_ROW * float(place), SIZE.x - MARGIN_AT - 44.0, CHOICE_ROW)


func _line_at(at: Vector2) -> int:
	for i: int in _lines.size():
		if row_rect(i).has_point(at):
			return i
	return -1


func _choice_at(at: Vector2) -> String:
	if _on >= _lines.size():
		return ""
	for how: String in HOWS:
		if choice_rect(_on, how).has_point(at):
			return how
	return ""


func _gui_input(event: InputEvent) -> void:
	var motion := event as InputEventMouseMotion
	if motion != null:
		var over: int = -1 if locked else _line_at(motion.position)
		var now: String = "" if locked else _choice_at(motion.position)
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if now != "" or over >= 0 and over != _on else Control.CURSOR_ARROW
		if now != _hover or over != _over:
			_hover = now
			_over = over
			queue_redraw()
		return
	var click := event as InputEventMouseButton
	if click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		grab_focus()
		var row: int = _line_at(click.position)
		if row < 0 or locked:
			return
		var how: String = _choice_at(click.position)
		if how != "":
			choose(_id(), how)
		elif row != _on:
			work_on(row)
			sounded.emit("paper", -17.0)
		return
	if locked:
		return
	if event.is_action_pressed("ui_down", true) and _on < _lines.size() - 1:
		accept_event()
		work_on(_on + 1)
	elif event.is_action_pressed("ui_up", true) and _on > 0:
		accept_event()
		work_on(_on - 1)
	elif event.is_action_pressed("ui_right", true):
		accept_event()
		_point(1)
	elif event.is_action_pressed("ui_left", true):
		accept_event()
		_point(-1)
	elif event.is_action_pressed("ui_accept") and _hover != "":
		accept_event()
		choose(_id(), _hover)


func _id() -> String:
	return str(_lines[_on]["id"]) if _on < _lines.size() else ""


## The next of the three is pointed at, for whoever uses the arrow keys. Enter chooses it.
func _point(way: int) -> void:
	var now: int = HOWS.find(_hover if _hover != "" else str(_choices.get(_id(), "")))
	_hover = HOWS[(0 if way > 0 else 2) if now < 0 else posmod(now + way, 3)]
	queue_redraw()


## What one of the three takes at the place: "½ hour", or nothing.
func price_of(how: String) -> String:
	return str(words.get("price", "")) if how == "look" else str(words.get("price_none", ""))


# ---------------------------------------------------------------------------
# Drawing it

func _draw() -> void:
	_draw_sheet()
	Pen.write(self, Vector2(LEFT - 34.0, 62), str(words.get("heading", "")), 44, Pen.INK_BLUE, "pen")
	Pen.line(self, PackedVector2Array([Vector2(LEFT - 38.0, 76), Vector2(LEFT - 20.0 + Pen.width_of(str(words.get("heading", "")), 44, "pen"), 73)]), Pen.INK_BLUE, 2.6, 5)
	if stamp != "":
		var wide: float = Pen.width_of(stamp, 32, "pen")
		Pen.write(self, Vector2(SIZE.x - 54.0 - wide, 60), stamp, 32, Pen.INK_BLUE, "pen")
		Pen.box(self, Rect2(SIZE.x - 70.0 - wide, 28, wide + 32.0, 46), Pen.INK_BLUE, 2.2, 8)
	for i: int in _lines.size():
		_draw_line(i)


## Ruled, with a margin, torn from a pad.
func _draw_sheet() -> void:
	var top: PackedVector2Array = Pen.torn(Vector2(0, 5), Vector2(SIZE.x, 8), 2.6, 23)
	var outline: PackedVector2Array = top.duplicate()
	outline.append_array(PackedVector2Array([Vector2(SIZE.x - 1.0, SIZE.y - 5.0), Vector2(SIZE.x * 0.46, SIZE.y - 2.0), Vector2(1, SIZE.y - 6.0)]))
	var shade: PackedVector2Array = outline.duplicate()
	for i: int in shade.size():
		shade[i] += Vector2(5, 6)
	draw_colored_polygon(shade, Paper.SHADOW)
	draw_colored_polygon(outline, Color("f3efe3"))
	draw_polyline(top, Paper.PAPER_LIGHT, 3.0)
	var ruled := Color("a9bac4", 0.5)
	for i: int in _lines.size() + 1:
		var y: float = TOP + PITCH * float(i) + 10.0
		if i < _lines.size():
			draw_line(Vector2(6, y), Vector2(SIZE.x - 6.0, y), ruled, 1.2)
	draw_line(Vector2(MARGIN_AT, 14), Vector2(MARGIN_AT - 2.0, SIZE.y - 10.0), Color("b9665a", 0.55), 1.6)
	outline.append(outline[0])
	draw_polyline(outline, Paper.PENCIL, 1.0, true)


func _draw_line(number: int) -> void:
	var line: Dictionary = _lines[number]
	var id: String = line["id"]
	var how: String = str(_choices.get(id, ""))
	var is_on: bool = number == _on and not locked
	var y: float = TOP + PITCH * float(number)
	if is_on:
		draw_rect(row_rect(number), Color("fffdf4", 0.75), true)
		if has_focus():
			Pen.line(self, PackedVector2Array([Vector2(48, y - 24.0), Vector2(47, y + 62.0)]), Pen.INK_BLUE, 3.0, number)
	elif number == _over:
		draw_rect(row_rect(number), Color("fffdf4", 0.42), true)
	var ink: Color = Pen.INK_BLUE if how != "leave" else Color(Pen.INK_BLUE, 0.62)
	Pen.write(self, Vector2(LEFT - 38.0, y), "%d." % (number + 1), LETTERS, ink, "pen")
	var x: float = LEFT + 6.0
	var from: float = x
	var part: float = 1.0 if not _since.has(id) else clampf(float(_since[id]) / STROKE, 0.0, 1.0)
	var seed_of: int = hash(id)
	Pen.write(self, Vector2(x, y), str(line["before"]), LETTERS, ink, "pen")
	x += Pen.width_of(str(line["before"]), LETTERS, "pen")
	var value: String = line["value"]
	var wide: float = Pen.width_of(value, LETTERS, "pen")
	if how == "look":
		wide = maxf(BLANK, minf(wide, 230.0))
		Pen.line(self, PackedVector2Array([Vector2(x, y + 6.0), Vector2(x + wide * part, y + 5.0)]), Pen.INK_BLUE, 2.8, seed_of)
	else:
		Pen.write(self, Vector2(x, y), value, LETTERS, ink, "pen")
		if how == "same":
			Pen.line(self, PackedVector2Array([Vector2(x - 3.0, y + 9.0), Vector2(x + (wide + 5.0) * minf(1.0, part * 2.0), y + 7.0)]), Pen.INK_BLUE, 2.6, seed_of)
			if part > 0.5:
				Pen.line(self, PackedVector2Array([Vector2(x + 1.0, y + 15.0), Vector2(x + (wide + 2.0) * (part * 2.0 - 1.0), y + 13.0)]), Pen.INK_BLUE, 2.2, seed_of + 1)
	x += wide
	Pen.write(self, Vector2(x, y), str(line["after"]), LETTERS, ink, "pen")
	x += Pen.width_of(str(line["after"]), LETTERS, "pen")
	if how == "leave":
		Pen.line(self, PackedVector2Array([Vector2(from - 8.0, y - 9.0), Vector2(from - 8.0 + (x - from + 18.0) * part, y - 13.0)]), Pen.INK_BLUE, 3.4, seed_of + 2)
	# What it means there. The one under the mouse is read before it is chosen.
	var shown: String = _hover if is_on and _hover != "" else how
	var text: String = str(line[shown]) if shown != "" else str(words.get("undecided", ""))
	var print_ink: Color = Paper.MARKER_BLACK if shown != "" else Color("7d776a")
	var row: float = y + 42.0
	for piece: String in _in_print(text, MARGIN_AT - LEFT - 16.0):
		draw_string(Paper.ui_font(), Vector2(LEFT + 6.0, row), piece, HORIZONTAL_ALIGNMENT_LEFT, -1, PRINT, print_ink)
		row += 28.0
	# What somebody who does it by hand has to know as well.
	if str(line.get("fact", "")) != "":
		Pen.write(self, Vector2(LEFT + 6.0, row + 1.0), str(line["fact"]), 25, Color("5a554a"))
	if is_on:
		for one: String in HOWS:
			_draw_choice(number, one, how)
	elif how != "":
		Pen.write(self, Vector2(MARGIN_AT + 27.0, y + 6.0), str(words.get(how, "")), CHOICE, Color(Pen.INK_BLUE, 0.72))
		if how == "look":
			_draw_price(y + 5.0, how, 0.72)


func _draw_choice(number: int, one: String, how: String) -> void:
	var rect: Rect2 = choice_rect(number, one)
	var text: String = str(words.get(one, ""))
	var wide: float = Pen.width_of(text, CHOICE)
	Pen.write(self, Vector2(MARGIN_AT + 27.0, rect.position.y + 26.0), text, CHOICE, Pen.INK_BLUE if one == how or one == _hover else Color("56524a"))
	if one == how:
		Pen.ring(self, Rect2(MARGIN_AT + 12.0, rect.position.y - 1.0, wide + 30.0, CHOICE_ROW + 1.0), Pen.INK_BLUE, 2.4, hash(one))
	elif one == _hover:
		Pen.line(self, PackedVector2Array([Vector2(MARGIN_AT + 26.0, rect.position.y + 32.0), Vector2(MARGIN_AT + 29.0 + wide, rect.position.y + 31.0)]), Pen.INK_BLUE, 1.8, 3)
	_draw_price(rect.position.y + 25.0, one, 1.0)


func _draw_price(y: float, how: String, strong: float) -> void:
	var text: String = price_of(how)
	var wide: float = Paper.ui_font().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, PRICE).x
	draw_string(Paper.ui_font(), Vector2(SIZE.x - 38.0 - wide, y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, PRICE, Color(Paper.MARKER_BLACK if how == "look" else Color("7d776a"), strong))


static func _in_print(text: String, wide: float) -> PackedStringArray:
	var out := PackedStringArray()
	var line: String = ""
	for word: String in text.split(" ", false):
		var longer: String = word if line == "" else line + " " + word
		if line != "" and Paper.ui_font().get_string_size(longer, HORIZONTAL_ALIGNMENT_LEFT, -1, PRINT).x > wide:
			out.append(line)
			line = word
		else:
			line = longer
	if line != "":
		out.append(line)
	return out
