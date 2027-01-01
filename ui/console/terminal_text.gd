class_name TerminalText
extends Control
## The black part of the Terminal window: rows of letters that are all as wide, the line that is being typed, and a block for a cursor. It knows
## nothing of what is at the other end of the cable. TerminalWindow puts the lines in and hears what is typed.
##
## What the other end answers comes as fast as the cable carries it, a row at a time. Whoever types on does not have to wait for it.

## A key that means something. `event` is one that has been pressed or is held down.
signal pressed_key(event: InputEventKey)
signal clicked

const COLUMNS := 80
const FONT_SIZE := 24
const KEPT := 800                     ## rows it remembers
const PAD := Vector2(12, 8)
const PACE := 960.0                   ## letters a second: 9600 bits, as such a cable is set to
const BLINK := 0.5
const WHEEL_ROWS := 3
const BAR := 20.0

## What stands before the line that is typed, the line itself, and where in it the cursor is.
var prompt: String = ""
var typed: String = ""
var caret: int = 0
## A password is typed: nothing of it shows, and the cursor stays where it is.
var is_secret: bool = false

var _font: Font
var _cell := Vector2(14, 24)
var _rise: float = 19.0
var _rows: Array[String] = []         ## folded already
var _coming: Array[String] = []       ## what has not been written yet
var _come: float = 0.0                ## how many letters of the first of them have
var _wait: float = 0.0                ## seconds before anything more comes
var _up: int = 0                      ## how many rows the player has scrolled back
var _bar: VScrollBar
var _blink: float = 0.0
var _is_lit: bool = true


func setup(font: Font, bar_style: Callable) -> void:
	_font = font
	_cell = Vector2(font.get_string_size("0", HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x, ceilf(font.get_height(FONT_SIZE)) + 1.0)
	_rise = ceilf(font.get_ascent(FONT_SIZE))
	focus_mode = Control.FOCUS_ALL
	clip_contents = true
	_bar = VScrollBar.new()
	_bar.step = 1.0
	_bar.focus_mode = Control.FOCUS_NONE
	bar_style.call(_bar)
	_bar.value_changed.connect(_on_bar)
	add_child(_bar)
	resized.connect(_fit)
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)
	_fit()


## As wide as its rows, with the bar beside them.
func wanted_width() -> float:
	return PAD.x * 2.0 + _cell.x * COLUMNS + BAR


## Write these lines below what stands there. With `at_once` they are there now, as what the player types himself is.
func write(lines: Array[String], at_once: bool = false) -> void:
	for line: String in lines:
		_coming.append_array(fold(line))
	if at_once:
		finish()
	_look_down()


## Nothing more is written for this long. It has to start first.
func wait(seconds: float) -> void:
	_wait = seconds


func is_waiting() -> bool:
	return _wait > 0.0


## Whether something is still being written.
func is_writing() -> bool:
	return not _coming.is_empty() or _wait > 0.0


## All that was on its way is there.
func finish() -> void:
	_wait = 0.0
	_rows.append_array(_coming)
	_coming.clear()
	_come = 0.0
	if _rows.size() > KEPT:
		_rows = _rows.slice(_rows.size() - KEPT)
	_show()


func wipe() -> void:
	_rows.clear()
	_coming.clear()
	_come = 0.0
	_wait = 0.0
	_up = 0
	set_line("", "")


func set_line(before: String, line: String, at: int = -1, secret: bool = false) -> void:
	prompt = before
	typed = line
	caret = line.length() if at < 0 else clampi(at, 0, line.length())
	is_secret = secret
	_look_down()


## Everything on it from the top, as somebody would read it. The last one is the line that is being typed.
func as_read() -> Array[String]:
	var out: Array[String] = _rows.duplicate()
	if not is_writing():
		out.append_array(fold(_line()))
	return out


## The rows that can be seen now.
func in_sight() -> Array[String]:
	var all: Array[String] = _all()
	var from: int = _first(all.size())
	return all.slice(from, from + _room())


## A line in rows of COLUMNS letters. It is cut where the row is full, as in such a window.
static func fold(line: String) -> Array[String]:
	var out: Array[String] = []
	while line.length() > COLUMNS:
		out.append(line.left(COLUMNS))
		line = line.substr(COLUMNS)
	out.append(line)
	return out


func scroll(rows: int) -> void:
	_up = clampi(_up + rows, 0, maxi(_all().size() - _room(), 0))
	_show()


func _line() -> String:
	return prompt + ("" if is_secret else typed)


func _room() -> int:
	return maxi(int((size.y - PAD.y * 2.0) / _cell.y), 1)


## What is there and what is coming, down to the letter it has come to, and then the line that is typed.
func _all() -> Array[String]:
	var out: Array[String] = _rows.duplicate()
	if not _coming.is_empty():
		out.append(_coming[0].left(int(_come)))
	elif _wait <= 0.0:
		out.append_array(fold(_line()))
		if _line().length() > 0 and _line().length() % COLUMNS == 0:
			out.append("")  # the cursor stands on the next row
	else:
		out.append("")
	return out


func _first(count: int) -> int:
	return maxi(count - _room() - _up, 0)


## Whoever types is shown what they type.
func _look_down() -> void:
	_up = 0
	_blink = 0.0
	_is_lit = true
	_show()


func _show() -> void:
	if _bar == null:
		return
	var count: int = _all().size()
	_up = clampi(_up, 0, maxi(count - _room(), 0))
	_bar.set_block_signals(true)
	_bar.max_value = maxi(count, _room())
	_bar.page = _room()
	_bar.value = _first(count)
	_bar.set_block_signals(false)
	_bar.queue_redraw()
	queue_redraw()


func _on_bar(value: float) -> void:
	_up = maxi(_all().size() - _room() - int(value), 0)
	queue_redraw()


func _fit() -> void:
	if _bar != null:
		_bar.position = Vector2(size.x - BAR, 0)
		_bar.size = Vector2(BAR, size.y)
	_show()


func _process(delta: float) -> void:
	var was_waiting: bool = _wait > 0.0
	if was_waiting:
		_wait -= delta  # the box starts whether anybody looks or not
	if not is_visible_in_tree():
		return
	if was_waiting:
		if _wait <= 0.0:
			_show()
	elif not _coming.is_empty():
		_come += delta * PACE
		while not _coming.is_empty() and _come >= _coming[0].length():
			_come -= _coming[0].length() + 1
			_rows.append(_coming.pop_front())
		_come = maxf(_come, 0.0)
		if _coming.is_empty():
			finish()
		_show()
	_blink += delta
	if _blink >= BLINK:
		_blink = 0.0
		_is_lit = not _is_lit
		queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), PcScreen.CONSOLE_BACK)
	if _font == null:
		return
	var all: Array[String] = _all()
	var first: int = _first(all.size())
	for i: int in mini(_room(), all.size() - first):
		draw_string(_font, PAD + Vector2(0, _cell.y * i + _rise), all[first + i], HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, PcScreen.CONSOLE_TEXT)
	var at: Vector2i = _cursor(all.size())
	var row: int = at.y - first
	if row < 0 or row >= _room():
		return
	var block := Rect2(PAD + Vector2(_cell.x * at.x, _cell.y * row + 1.0), _cell - Vector2(1, 2))
	if not has_focus():
		draw_rect(block.grow(-1.0), Color(PcScreen.CONSOLE_TEXT, 0.7), false, 1.0)
	elif _is_lit:
		draw_rect(block, Color(PcScreen.CONSOLE_TEXT, 0.85))
		var under: String = all[at.y].substr(at.x, 1)
		if under != "":
			draw_string(_font, PAD + Vector2(_cell.x * at.x, _cell.y * row + _rise), under, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, PcScreen.CONSOLE_BACK)


## The column and the row of the cursor.
func _cursor(count: int) -> Vector2i:
	if is_writing():
		return Vector2i(int(_come) if not _coming.is_empty() else 0, count - 1)
	var stands: int = prompt.length() + (0 if is_secret else caret)
	@warning_ignore("integer_division")
	return Vector2i(stands % COLUMNS, _rows.size() + stands / COLUMNS)


func _gui_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button != null and button.pressed:
		match button.button_index:
			MOUSE_BUTTON_WHEEL_UP:
				scroll(WHEEL_ROWS)
			MOUSE_BUTTON_WHEEL_DOWN:
				scroll(-WHEEL_ROWS)
			MOUSE_BUTTON_LEFT:
				grab_focus()
				clicked.emit()
		accept_event()
		return
	var key := event as InputEventKey
	if key == null or not key.pressed or key.keycode == KEY_ESCAPE:
		return
	# Tab and the arrows would go to another part of the screen.
	accept_event()
	match key.keycode:
		KEY_PAGEUP:
			scroll(_room() - 1)
		KEY_PAGEDOWN:
			scroll(1 - _room())
		_:
			pressed_key.emit(key)
