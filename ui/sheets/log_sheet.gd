class_name LogSheet
extends "res://ui/sheets/loose_sheet.gd"
## The router's log, printed on fan-fold paper: forty-one pages, and a red pen. The paper is pulled past, and a click on a line puts a
## ring round it. Beside it lies the player's own slip with the addresses they know. Under that are two boxes that hide lines, the list of what there
## is to look for, and what Jocke says about the last ring.
##
## The two boxes only change what is shown here. A line keeps its id, its ring and its place in the log, whatever is hidden.
## The sheet only asks. What a line says, and which ones have a ring, comes from the state.

signal mark_requested(line_id: String)
signal note_requested(id: String)
## Another page came up, for the sound of paper.
signal turned

const WORDS_PATH := "res://data/knocks.json"
const NOTE := "router_log"
const PER_PAGE := 13

const SIZE := Vector2(1500, 890)
const LEFT := 268.0
const PAPER_X := 292.0
const PAPER_WIDE := 1056.0
const FOLDS_X := 1380.0
const ROW := 42.0
const HEAD := 100.0
const FOOT := 20.0
const PAGE_HIGH := HEAD + ROW * PER_PAGE + FOOT
const HOLES := 36.0
const LETTERS := 21
const LETTERS_SMALL := 17
## Where each column begins, from the edge of the paper: when, from, to, port, rule, what came of it.
const COLUMNS: PackedFloat32Array = [56.0, 272.0, 450.0, 632.0, 772.0, 842.0]
const PRINT := Color("35343a")
const BAR := Color("dbe3cf")
const SHEET := Color("f3efe2")
const HOLE := Color("2a2724")
const PERFORATION := Color("b9b19c")
const RING_TIME := 0.32
const PULL_TIME := 0.22
const WEB_PORTS: Array[int] = [80, 8080]
const SLIP_MOST := 230.0         ## the slip with the addresses is never higher than this
const BETWEEN := 10.0            ## between the papers on the left
const FOLD_MOST := 24.0          ## with few pages the folds do not grow
const TAG := Vector2(50, 22)     ## the name of a day beside the folds
const TAG_X := 58.0
const TAG_STEP := 26.0           ## from one name to the next, at least

var _words: Dictionary = {}
var _results: Dictionary = {}
var _lines: Array = []          # the whole log
var _shown: Array = []          # the lines that are not hidden. The same as _lines as long as nothing is
var _marks: Array = []
var _people: Array = []
var _to_find: Array = []
var _found: Array = []
var _printed: Dictionary = {}
var _marking: String = ""      # the line that has been asked about
var _marked: String = ""       # the last line that was clicked, and when
var _marked_at: int = -DOUBLE_CLICK_MS
var _at: int = 0               # the line the pen is at
var _far: float = 0.0          # how much of the paper has been pulled past
var _pull: Tween
var _drawing: Dictionary = {}  # line id -> how much of its ring is drawn, 0 to 1

var _paper_view: Control
var _pen: Control
var _slip: Control
var _folds: Control
var _hides: PanelContainer
var _hide_known: CheckBox
var _hide_web: CheckBox
var _count: Label
var _list: FindList
var _said: PanelContainer
var _said_who: Label
var _said_text: Label
var _keys: Label


func _init() -> void:
	super()
	sheet_size = SIZE + Vector2(16, 0)
	set_meta("keeps_column", true)
	_words = OutWork.read_file(WORDS_PATH)["words"]
	_results = Care.words()["pages"]["log"]
	var note: Button = add_header_button("Reality note", "note")
	note.pressed.connect(func() -> void: note_requested.emit(NOTE))

	var board := Board.new(SIZE)
	content.add_child(board)
	_paper_view = Control.new()
	_paper_view.position = Vector2(PAPER_X, 0)
	_paper_view.size = Vector2(PAPER_WIDE, SIZE.y)
	_paper_view.clip_contents = true
	_paper_view.focus_mode = Control.FOCUS_ALL
	_paper_view.draw.connect(_draw_paper)
	_paper_view.gui_input.connect(_on_paper_input)
	board.add_child(_paper_view)
	_folds = Control.new()
	_folds.position = Vector2(FOLDS_X, 0)
	_folds.size = Vector2(SIZE.x - FOLDS_X, SIZE.y)
	_folds.draw.connect(_draw_folds)
	_folds.gui_input.connect(_on_folds_input)
	board.add_child(_folds)
	_slip = Control.new()
	_slip.draw.connect(_draw_slip)
	_slip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	board.add_child(_slip)
	_pen = Control.new()
	_pen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pen.size = SIZE
	_pen.draw.connect(_draw_pen)
	board.add_child(_pen)

	_hides = PanelContainer.new()
	_hides.custom_minimum_size.x = LEFT
	board.add_child(_hides)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 0)
	_hides.add_child(rows)
	var top := HBoxContainer.new()
	rows.add_child(top)
	var hide_head := Label.new()
	hide_head.text = str(_words["hide"])
	hide_head.add_theme_font_size_override("font_size", 17)
	hide_head.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(hide_head)
	_count = Label.new()
	_count.theme_type_variation = "Small"
	_count.add_theme_font_size_override("font_size", 15)
	top.add_child(_count)
	_hide_known = _hide_box("hide_known")
	rows.add_child(_hide_known)
	_hide_web = _hide_box("hide_web")
	rows.add_child(_hide_web)
	_list = FindList.new()
	_list.mouse_filter = Control.MOUSE_FILTER_IGNORE
	board.add_child(_list)

	_said = PanelContainer.new()
	_said.custom_minimum_size.x = LEFT
	_said.visible = false
	board.add_child(_said)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 4)
	_said.add_child(column)
	_said_who = Label.new()
	_said_who.theme_type_variation = "Small"
	column.add_child(_said_who)
	_said_text = make_text("")
	_said_text.add_theme_font_size_override("font_size", 19)
	column.add_child(_said_text)
	_keys = make_text(str(_words["keys"]), "Small")
	_keys.add_theme_color_override("font_color", Paper.PAPER)
	_keys.add_theme_color_override("font_outline_color", Color(0.06, 0.07, 0.08, 0.9))
	_keys.add_theme_constant_override("outline_size", 6)
	_keys.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_keys.position = Vector2(0, SIZE.y - 130.0)
	_keys.size = Vector2(LEFT, 126.0)
	board.add_child(_keys)
	_first_focus = _paper_view


func _hide_box(word: String) -> CheckBox:
	var box := CheckBox.new()
	box.text = str(_words[word])
	box.add_theme_font_size_override("font_size", 15)
	box.toggled.connect(func(_on: bool) -> void: _on_hidden())
	return box


## Show the paper and open the sheet, or show what has changed on it. `state` is the host's state.
func show_log(state: Dictionary) -> void:
	var log: Dictionary = state["firm"]["care"]["log"]
	if not is_open:
		_hide_known.set_pressed_no_signal(false)
		_hide_web.set_pressed_no_signal(false)
	_lines = log["lines"]
	_marks = (log["marks"] as Array).duplicate()
	_people = log["people"]
	_printed = log["printed"]
	_to_find = log["to_find"]
	_found = log["found"]
	_sift()
	_far = clampf(_far, 0.0, _longest())
	_lay_left()
	_redraw()
	if not is_open:
		_say("", "")
		open_sheet()


## What the host answered to mark_requested.
func show_result(reply: Dictionary) -> void:
	var id: String = _marking
	_marking = ""
	if not bool(reply.get("ok", false)):
		_say("", str(reply.get("text", "")))
		return
	_found = reply.get("found", _found)
	if not bool(reply.get("on", false)):
		_marks.erase(id)
		_drawing.erase(id)
		_say("", "")
		_redraw()
		return
	if not _marks.has(id):
		_marks.append(id)
	var says := PackedStringArray(reply.get("text", []) as Array)
	if str(reply.get("then", "")) != "":
		says.append(str(reply["then"]))
	_say(str(_words["jocke"]), "\n\n".join(says))
	_draw_ring(id)


## What can be read now, for tests: the lines that are on the screen, as they are printed.
func text_on_it() -> String:
	var out := PackedStringArray()
	for number: int in _shown.size():
		if _is_seen(number):
			out.append("  ".join(_cells(_shown[number])))
	return "\n".join(out)


func said() -> String:
	return _said_text.text if _said.visible else ""


## Hide lines or show them again, as the two boxes on the left do.
func hide_lines(known: bool, web: bool) -> void:
	_hide_known.set_pressed_no_signal(known)
	_hide_web.set_pressed_no_signal(web)
	_on_hidden()


## The lines that are shown now, as they are in the log.
func shown() -> Array:
	return _shown


## The lines that are left when those from `people` or those to a web page are hidden. With nothing hidden it is the log itself.
static func sift(lines: Array, people: Array, known: bool, web: bool) -> Array:
	if not known and not web:
		return lines
	var addresses: Array = people.map(func(one: Dictionary) -> String: return str(one["ip"]))
	return lines.filter(func(line: Dictionary) -> bool:
		return not (known and addresses.has(str(line["from"]))) and not (web and WEB_PORTS.has(int(line["port"]))))


## The list of what there is to look for: [{"text", "done"}]. The one nobody knows and what they got is one thing, and it is done when both are.
static func to_look_for(to_find: Array, found: Array, words: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var strange: Array = to_find.filter(func(one: String) -> bool: return one in [Knocks.STRANGER, Knocks.GOT])
	if not strange.is_empty():
		var is_done: bool = strange.all(func(one: String) -> bool: return found.has(one))
		var half: bool = not is_done and found.has(Knocks.STRANGER)
		out.append({"text": str(words["find_got" if half else "find_stranger"]), "done": is_done})
	for one: String in [Knocks.TRIES, Knocks.KNOWN]:
		if to_find.has(one):
			out.append({"text": str(words["find_" + one]), "done": found.has(one)})
	return out


## Whether none of what is left to find can be seen, because its lines are hidden. As long as one of them is there, there is something to do here.
static func is_rest_hidden(to_find: Array, found: Array, lines: Array, shown_lines: Array) -> bool:
	if shown_lines.size() == lines.size():
		return false
	var left: Array = to_find.filter(func(one: String) -> bool: return not found.has(one))
	return not left.is_empty() and not shown_lines.any(func(line: Dictionary) -> bool: return left.has(str(line["who"])))


## Pull the paper so that this line is in the middle, and put the pen there.
func go_to(number: int) -> void:
	_at = clampi(number, 0, maxi(_shown.size() - 1, 0))
	_pull_to(_top_of(_at) - SIZE.y * 0.5 + ROW)


## The middle of a line on the screen, for the mouse of a test.
func place_of(number: int) -> Vector2:
	return _paper_view.get_global_transform() * Vector2(PAPER_WIDE * 0.5, _top_of(number) - _far + ROW * 0.5)


## His slip goes away, for when he says something out loud instead.
func hush() -> void:
	_say("", "")


func _say(who: String, text: String) -> void:
	_said.visible = text != ""
	_said_who.text = who
	_said_who.visible = who != ""
	_said_text.text = text
	_lay_left()


# ---------------------------------------------------------------------------
# What lies on the left

func _on_hidden() -> void:
	if _pull != null:
		_pull.kill()
	_sift()
	_far = clampf(_top_of(_at) - SIZE.y * 0.5 + ROW, 0.0, _longest())
	_lay_left()
	turned.emit()
	_redraw()
	if is_inside_tree():
		_paper_view.grab_focus()


## The pen stays at its line, or goes to the next one when that is hidden.
func _sift() -> void:
	var id: String = str(_shown[_at]["id"]) if _at < _shown.size() else ""
	_shown = sift(_lines, _people, _hide_known.button_pressed, _hide_web.button_pressed)
	var left: Dictionary = {}
	for line: Dictionary in _shown:
		left[line["id"]] = true
	var before: int = 0
	for line: Dictionary in _lines:
		if str(line["id"]) == id:
			_at = before
			break
		before += 1 if left.has(line["id"]) else 0
	_at = clampi(_at, 0, maxi(_shown.size() - 1, 0))


## One under the other, and what Jocke says in the letters that there is room for.
func _lay_left() -> void:
	_slip.size = Vector2(LEFT, 70.0 + _slip_row() * float(_people.size()))
	_count.text = PaperTheme.fill(str(_words["showing"]), {"shown": _shown.size(), "all": _lines.size()})
	_hides.position.y = _slip.size.y + BETWEEN
	_hides.reset_size()
	var rows: Array[Dictionary] = to_look_for(_to_find, _found, _words)
	_list.visible = not rows.is_empty()
	_list.position.y = _hides.position.y + _hides.get_combined_minimum_size().y + BETWEEN
	_list.lay(rows, _words, is_rest_hidden(_to_find, _found, _lines, _shown))
	_said.position.y = _list.position.y + (_list.size.y + BETWEEN if _list.visible else 0.0)
	# Round the words: the edge of the paper, and whose words they are.
	var room: float = SIZE.y - _said.position.y - 50.0
	var high: float = 0.0
	for letters: int in range(19, 13, -1):
		var font: Font = Paper.ui_font()
		high = font.get_multiline_string_size(_said_text.text, HORIZONTAL_ALIGNMENT_LEFT, LEFT - 26.0, letters, -1, TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND).y
		high += 3.0 * high / font.get_height(letters)
		_said_text.add_theme_font_size_override("font_size", letters)
		if high <= room:
			break
	_said.reset_size()
	# The keys come back as soon as there is room for them again.
	_keys.visible = not _said.visible or _said.position.y + 50.0 + high < _keys.position.y


func _slip_row() -> float:
	return clampf((SLIP_MOST - 70.0) / float(maxi(_people.size(), 1)), 20.0, 30.0)


func _redraw() -> void:
	for part: Control in [_paper_view, _folds, _slip, _pen]:
		part.queue_redraw()


# ---------------------------------------------------------------------------
# The paper and where it is

func _pages() -> int:
	return maxi(1, ceili(float(_shown.size()) / float(PER_PAGE)))


@warning_ignore("integer_division")
func _top_of(number: int) -> float:
	return float(number / PER_PAGE) * PAGE_HIGH + HEAD + float(number % PER_PAGE) * ROW


func _longest() -> float:
	return maxf(0.0, float(_pages()) * PAGE_HIGH - SIZE.y + 30.0)


func _is_seen(number: int) -> bool:
	var y: float = _top_of(number) - _far
	return y >= -ROW * 0.3 and y + ROW <= SIZE.y + ROW * 0.3


## The line at this height on the screen, or -1 between them.
func _line_at(y: float) -> int:
	var down: float = y + _far
	var page: int = floori(down / PAGE_HIGH)
	var row: int = floori((down - float(page) * PAGE_HIGH - HEAD) / ROW)
	var number: int = page * PER_PAGE + row
	return number if row >= 0 and row < PER_PAGE and number >= 0 and number < _shown.size() else -1


func _page_now() -> int:
	return clampi(floori((_far + SIZE.y * 0.4) / PAGE_HIGH), 0, _pages() - 1)


func _pull_to(far: float) -> void:
	far = clampf(far, 0.0, _longest())
	if _pull != null:
		_pull.kill()
	if not is_inside_tree() or absf(far - _far) < 1.0:
		_set_far(far)
		return
	_pull = create_tween()
	_pull.tween_method(_set_far, _far, far, PULL_TIME).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _set_far(far: float) -> void:
	var before: int = _page_now()
	_far = far
	if _page_now() != before:
		turned.emit()
	_redraw()


# ---------------------------------------------------------------------------
# Hands

func _on_paper_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		_point_at((event as InputEventMouseMotion).position.y)
	elif event is InputEventMouseButton and event.is_pressed():
		var button: InputEventMouseButton = event as InputEventMouseButton
		match button.button_index:
			MOUSE_BUTTON_WHEEL_DOWN, MOUSE_BUTTON_WHEEL_UP:
				var way: float = 1.0 if button.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1.0
				_set_far(clampf(_far + way * ROW * 3.0, 0.0, _longest()))
				_point_at(button.position.y)
				_paper_view.accept_event()
			MOUSE_BUTTON_LEFT:
				_paper_view.grab_focus()
				var number: int = _line_at(button.position.y)
				if number >= 0:
					_at = number
					_ask(number)
				_paper_view.accept_event()
	elif event is InputEventKey and event.is_pressed():
		_on_key(event as InputEventKey)


func _point_at(y: float) -> void:
	var number: int = _line_at(y)
	if number >= 0 and number != _at:
		_at = number
		_redraw()


func _on_key(key: InputEventKey) -> void:
	var to: int = _at
	match key.keycode:
		KEY_DOWN:
			to += 1
		KEY_UP:
			to -= 1
		KEY_PAGEDOWN:
			to += PER_PAGE
		KEY_PAGEUP:
			to -= PER_PAGE
		KEY_HOME:
			to = 0
		KEY_END:
			to = _shown.size() - 1
		KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
			if not key.echo and not _shown.is_empty():
				if not _is_seen(_at):
					go_to(_at)
				_ask(_at)
			_paper_view.accept_event()
			return
		_:
			return
	_paper_view.accept_event()
	to = clampi(to, 0, maxi(_shown.size() - 1, 0))
	# After the wheel the pen lies where the paper is, not where it was.
	if not _is_seen(_at) and key.keycode in [KEY_DOWN, KEY_UP]:
		to = clampi(_page_now() * PER_PAGE, 0, maxi(_shown.size() - 1, 0))
	_at = to
	if key.keycode in [KEY_PAGEDOWN, KEY_PAGEUP, KEY_HOME, KEY_END]:
		@warning_ignore("integer_division")
		_pull_to(float(_at / PER_PAGE) * PAGE_HIGH - 12.0)
	else:
		var top: float = _top_of(_at)
		if top - ROW < _far:
			_pull_to(top - ROW * 2.0)
		elif top + ROW * 2.0 > _far + SIZE.y:
			_pull_to(top + ROW * 3.0 - SIZE.y)
	_redraw()


func _ask(number: int) -> void:
	var id: String = str(_shown[number]["id"])
	# The second click of a double click does not take the ring away again.
	if id == _marked and Time.get_ticks_msec() - _marked_at < DOUBLE_CLICK_MS:
		return
	_marked = id
	_marked_at = Time.get_ticks_msec()
	_marking = id
	mark_requested.emit(id)
	_redraw()


func _draw_ring(id: String) -> void:
	if not is_inside_tree():
		return
	_drawing[id] = 0.0
	var pull: Tween = create_tween()
	pull.tween_method(func(part: float) -> void:
		if _drawing.has(id):
			_drawing[id] = part
		_redraw(), 0.0, 1.0, RING_TIME).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	pull.tween_callback(func() -> void: _drawing.erase(id))


func _on_folds_input(event: InputEvent) -> void:
	var held: bool = event is InputEventMouseMotion and ((event as InputEventMouseMotion).button_mask & MOUSE_BUTTON_MASK_LEFT) != 0
	if event is InputEventMouseButton and event.is_pressed():
		var button: InputEventMouseButton = event as InputEventMouseButton
		if button.button_index in [MOUSE_BUTTON_WHEEL_DOWN, MOUSE_BUTTON_WHEEL_UP]:
			_pull_to(float(_page_now() + (1 if button.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1)) * PAGE_HIGH - 12.0)
			return
		held = button.button_index == MOUSE_BUTTON_LEFT
	if held:
		# A day's name leads to its first line.
		var at: Vector2 = (event as InputEventMouse).position
		for tag: Dictionary in day_tags(_shown, _fold_high(), _fold_top(), SIZE.y - _fold_top()):
			if event is InputEventMouseButton and Rect2(Vector2(TAG_X, tag["y"]), TAG).has_point(at):
				go_to(int(tag["number"]))
				_paper_view.grab_focus()
				return
		var page: int = clampi(floori(((event as InputEventMouse).position.y - _fold_top()) / _fold_high()), 0, _pages() - 1)
		_at = clampi(page * PER_PAGE, 0, maxi(_shown.size() - 1, 0))
		_pull_to(float(page) * PAGE_HIGH - 12.0)
		_paper_view.grab_focus()


# ---------------------------------------------------------------------------
# Drawing

func _cells(line: Dictionary) -> PackedStringArray:
	var date: Dictionary = GameDate.of(int(line["day"]))
	@warning_ignore("integer_division")
	return PackedStringArray(["%s %d %02d:%02d:%02d" % [str(date["weekday_name"]).left(3), date["day"], int(line["at"]) / 60, int(line["at"]) % 60, line["sec"]],
			str(line["from"]), str(line["to"]), "%s %d" % [str(line["proto"]).to_upper(), line["port"]], str(line["rule"]) if int(line["rule"]) > 0 else "-", str(_results[line["result"]])])


func _print(at: Vector2, text: String, letters: int = LETTERS, ink: Color = PRINT) -> void:
	_paper_view.draw_string(Paper.mono_font(), at.round(), text, HORIZONTAL_ALIGNMENT_LEFT, -1, letters, ink)


func _draw_paper() -> void:
	var first: int = maxi(0, floori(_far / PAGE_HIGH))
	for page: int in range(first, mini(_pages(), first + 3)):
		_draw_page(page, float(page) * PAGE_HIGH - _far)
	for number: int in _shown.size():
		if _marks.has(_shown[number]["id"]):
			var y: float = _top_of(number) - _far
			if y > -ROW * 2.0 and y < SIZE.y + ROW:
				_draw_loop(Rect2(42, y + 0.5, 958, ROW - 2.0), hash(_shown[number]["id"]), float(_drawing.get(_shown[number]["id"], 1.0)))
	var under: float = float(_pages()) * PAGE_HIGH - _far
	if under < SIZE.y:
		_paper_view.draw_rect(Rect2(3, under, PAPER_WIDE - 3.0, 6), Paper.SHADOW)
		_paper_view.draw_line(Vector2(0, under), Vector2(PAPER_WIDE, under), Paper.MARKER_BLACK, 1.0)
	_draw_bends()


## Where the paper goes on over the edge it bends away from the light.
func _draw_bends() -> void:
	for step: int in 9:
		var dark := Color(0.12, 0.12, 0.15, 0.036)
		var deep: float = 3.0 * float(step + 1)
		if _far > 1.0:
			_paper_view.draw_rect(Rect2(0, 0, PAPER_WIDE, deep), dark)
		if _far < _longest() - 1.0:
			_paper_view.draw_rect(Rect2(0, SIZE.y - deep, PAPER_WIDE, deep), dark)


## What has happened to it on the way here: his mug on the third page, and a corner that was bent on the way.
func _draw_wear(page: int, y: float) -> void:
	if page == 2:
		var mug := Vector2(748, y + 402.0)
		_paper_view.draw_arc(mug, 58.0, 2.4, 7.4, 48, Color(0.42, 0.27, 0.12, 0.20), 4.5, true)
		_paper_view.draw_arc(mug, 55.0, 3.0, 5.2, 30, Color(0.42, 0.27, 0.12, 0.13), 2.5, true)
	elif page == 16:
		var crease: PackedVector2Array = Pen.shaky(PackedVector2Array([Vector2(PAPER_WIDE - 1.0, y + 210.0), Vector2(PAPER_WIDE - 150.0, y + 330.0), Vector2(PAPER_WIDE - 190.0, y + 470.0)]), 5, 2.0)
		_paper_view.draw_polyline(crease, Color(0.2, 0.2, 0.22, 0.28), 1.5, true)
		_paper_view.draw_set_transform(Vector2(1.5, 1.5))
		_paper_view.draw_polyline(crease, Color(1, 1, 1, 0.7), 1.5, true)
		_paper_view.draw_set_transform(Vector2.ZERO)


func _draw_page(page: int, y: float) -> void:
	var high: float = PAGE_HIGH
	_paper_view.draw_rect(Rect2(0, y, PAPER_WIDE, high), SHEET)
	# One fold goes towards you and the next away, so every other page lies a little in the shade.
	if page % 2 == 1:
		_paper_view.draw_rect(Rect2(0, y, PAPER_WIDE, high), Color(0.16, 0.17, 0.2, 0.045))
	for step: int in 7:
		_paper_view.draw_rect(Rect2(0, y + float(step) * 3.0, PAPER_WIDE, 3.0), Color(0.12, 0.12, 0.16, 0.05 * (1.0 - float(step) / 7.0)))
	for row: int in PER_PAGE:
		if row % 2 == 0:
			_paper_view.draw_rect(Rect2(HOLES + 6.0, y + HEAD + ROW * float(row), PAPER_WIDE - HOLES * 2.0 - 12.0, ROW), BAR)
	_draw_wear(page, y)
	# The strips with the holes, and the small cuts they are torn off along.
	for side: float in [HOLES * 0.5 - 1.0, PAPER_WIDE - HOLES * 0.5 + 1.0]:
		var hole: float = 18.0
		while hole < high:
			_paper_view.draw_circle(Vector2(side, y + hole), 6.0, HOLE, true, -1.0, true)
			_paper_view.draw_arc(Vector2(side, y + hole), 6.4, PI * 0.1, PI * 0.9, 10, Color("fffdf4"), 1.0, true)
			hole += high / 18.0
	for x: float in [HOLES, PAPER_WIDE - HOLES]:
		_paper_view.draw_dashed_line(Vector2(x, y), Vector2(x, y + high), PERFORATION, 1.0, 5.0)
	_paper_view.draw_dashed_line(Vector2(0, y), Vector2(PAPER_WIDE, y), PERFORATION.darkened(0.25), 1.5, 7.0)
	_paper_view.draw_line(Vector2(0.5, y), Vector2(0.5, y + high), Paper.MARKER_BLACK, 1.0)
	_paper_view.draw_line(Vector2(PAPER_WIDE - 0.5, y), Vector2(PAPER_WIDE - 0.5, y + high), Paper.MARKER_BLACK, 1.0)

	_print(Vector2(COLUMNS[0], y + 36.0), str(_results["title"]))
	var count: String = PaperTheme.fill(str(_words["page"]), {"page": page + 1, "pages": _pages()})
	_print(Vector2(COLUMNS[5], y + 36.0), count, LETTERS_SMALL)
	_print(Vector2(COLUMNS[0], y + 60.0), PaperTheme.fill(str(_words["printed"]), {"date": GameDate.of(int(_printed["day"]))["text"], "time": GameDate.time_text(int(_printed["at"]))}), LETTERS_SMALL)
	for column: int in COLUMNS.size():
		_print(Vector2(COLUMNS[column], y + 90.0), str(_words[["head_time", "head_from", "head_to", "head_port", "head_rule", "head_result"][column]]), LETTERS_SMALL)
	for row: int in PER_PAGE:
		var number: int = page * PER_PAGE + row
		var base: float = y + HEAD + ROW * float(row) + 28.0
		if number >= _shown.size():
			if number == _shown.size():
				_print(Vector2(COLUMNS[0], base), str(_words["end"]))
			break
		var cells: PackedStringArray = _cells(_shown[number])
		for column: int in cells.size():
			# The ribbon is worn, and some letters come out paler than others.
			_print(Vector2(COLUMNS[column], base), cells[column], LETTERS, PRINT.lightened(0.10 * float(absi(hash(number * 7 + column)) % 3) / 2.0))


## A ring round something long and low, drawn in one go by a hand that is in a hurry. It ends a little past where it began.
func _draw_loop(rect: Rect2, line_seed: int, part: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = line_seed
	var half := Vector2(rect.size.x * 0.5 + rng.randf_range(-4.0, 6.0), rect.size.y * 0.5 + rng.randf_range(0.0, 2.5))
	var middle: Vector2 = rect.get_center() + Vector2(rng.randf_range(-2.0, 2.0), rng.randf_range(-1.0, 1.0))
	var lean: float = rng.randf_range(-3.0, 3.0)
	var fat: float = rng.randf_range(0.22, 0.34)
	var start: float = rng.randf_range(-2.2, -1.75)
	var sag: float = rng.randf_range(-1.8, 1.8)
	var points := PackedVector2Array()
	for i: int in 73:
		var done: float = float(i) / 72.0
		var angle: float = start + (TAU + 0.34) * done
		var along: float = signf(cos(angle)) * pow(absf(cos(angle)), fat)
		var up: float = signf(sin(angle)) * pow(absf(sin(angle)), 0.62)
		# The second time round the hand is a little higher.
		var past: float = maxf(0.0, done - 0.93) / 0.07
		points.append(middle + Vector2(along * half.x, up * half.y + lean * along + sag * (1.0 - along * along) - past * 5.0))
	var drawn: PackedVector2Array = Pen.curve(points, line_seed, 0.45)
	drawn = drawn.slice(0, maxi(2, ceili(float(drawn.size()) * part)))
	_paper_view.draw_polyline(drawn, Pen.RED_PEN, 2.6, true)


## The pen lies beside the line it is at, with the point towards it.
func _draw_pen() -> void:
	if _shown.is_empty():
		return
	var y: float = _top_of(_at) - _far + ROW * 0.5
	if y < 0.0 or y > SIZE.y:
		return
	var tip := Vector2(PAPER_X + 1004.0, y)
	_pen.draw_set_transform(tip, deg_to_rad(54.0))
	_pen.draw_colored_polygon(PackedVector2Array([Vector2(6, 4), Vector2(20, 1), Vector2(142, 1), Vector2(142, 13), Vector2(20, 13)]), Color(0.1, 0.1, 0.12, 0.22))
	_pen.draw_colored_polygon(PackedVector2Array([Vector2(0, 0), Vector2(16, -5), Vector2(16, 5)]), Color("b7b3a8"))
	_pen.draw_rect(Rect2(16, -6, 88, 12), Color("e9e4d4"))
	_pen.draw_rect(Rect2(16, 1, 88, 5), Color("cfc8b4"))
	_pen.draw_rect(Rect2(100, -7, 40, 14), Pen.RED_PEN)
	_pen.draw_rect(Rect2(100, 2, 40, 5), Pen.RED_PEN.darkened(0.25))
	_pen.draw_rect(Rect2(74, -9, 52, 3), Pen.RED_PEN.darkened(0.15))
	_pen.draw_polyline(PackedVector2Array([Vector2(0, 0), Vector2(16, -6), Vector2(100, -6), Vector2(100, -7), Vector2(140, -7), Vector2(140, 7), Vector2(100, 7), Vector2(100, 6), Vector2(16, 6), Vector2(0, 0)]),
			Color("2b2723"), 1.0, true)
	_pen.draw_set_transform(Vector2.ZERO)


func _draw_slip() -> void:
	var size_now: Vector2 = _slip.size
	var bottom: PackedVector2Array = Pen.torn(Vector2(0, size_now.y - 8.0), Vector2(LEFT, size_now.y - 4.0), 3.0, 41)
	var outline: PackedVector2Array = bottom.duplicate()
	outline.append_array([Vector2(LEFT, 0), Vector2.ZERO])
	_slip.draw_set_transform(Vector2(5, 6))
	_slip.draw_colored_polygon(outline, Paper.SHADOW)
	_slip.draw_set_transform(Vector2.ZERO)
	_slip.draw_colored_polygon(outline, Paper.PAPER_LIGHT)
	outline.append(outline[0])
	_slip.draw_polyline(outline, Paper.PENCIL, 1.0, true)
	Pen.write(_slip, Vector2(16, 34), str(_words["slip"]), 25, Pen.INK_BLUE, "pen")
	Pen.line(_slip, PackedVector2Array([Vector2(15, 42), Vector2(16.0 + Pen.width_of(str(_words["slip"]), 25, "pen"), 40)]), Pen.INK_BLUE, 1.6, 9)
	for i: int in _people.size():
		var y: float = 72.0 + _slip_row() * float(i)
		var letters: int = 21 if _slip_row() > 26.0 else 19
		Pen.write(_slip, Vector2(13, y), str(_people[i]["name"]), letters, Pen.INK_BLUE, "pen")
		var ip: String = str(_people[i]["ip"])
		Pen.write(_slip, Vector2(LEFT - 14.0 - Pen.width_of(ip, letters, "pen"), y), ip, letters, Pen.INK_BLUE, "pen", 0.5)


func _fold_high() -> float:
	return minf((SIZE.y - 40.0) / float(_pages()), FOLD_MOST)


func _fold_top() -> float:
	return 20.0


## Where the name of each day goes beside the folds: {"day", "number" of its first line, "fold" where that line is, "y"}. With few
## lines left several days begin on the same page, and then the names move down until each can be read.
static func day_tags(lines: Array, fold_high: float, top: float, bottom: float) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for number: int in lines.size():
		var day: int = int(lines[number]["day"])
		if out.is_empty() or int(out[-1]["day"]) != day:
			var fold: float = top + fold_high * float(number) / float(PER_PAGE)
			var y: float = fold - 4.0
			if not out.is_empty():
				y = maxf(y, float(out[-1]["y"]) + TAG_STEP)
			out.append({"day": day, "number": number, "fold": fold, "y": y})
	var lowest: float = bottom - TAG.y
	for i: int in range(out.size() - 1, -1, -1):
		out[i]["y"] = minf(float(out[i]["y"]), lowest)
		lowest = float(out[i]["y"]) - TAG_STEP
	return out


## The whole paper from the side, folded as it lies: where one is, and where there are rings.
func _draw_folds() -> void:
	var high: float = _fold_high()
	var now: int = _page_now()
	var rings: Dictionary = {}
	for number: int in _shown.size():
		if _marks.has(_shown[number]["id"]):
			@warning_ignore("integer_division")
			rings[number / PER_PAGE] = int(rings.get(number / PER_PAGE, 0)) + 1
	for page: int in _pages():
		var y: float = _fold_top() + high * float(page)
		var from := Vector2(8 if page % 2 == 0 else 46, y)
		var to := Vector2(46 if page % 2 == 0 else 8, y + high)
		_folds.draw_line(from + Vector2(2, 3), to + Vector2(2, 3), Color(0.06, 0.07, 0.08, 0.5), 4.0, true)
		# Every other one is seen from behind, and is darker.
		_folds.draw_line(from, to, Color("fffaea") if page == now else Color("dfd8c4") if page % 2 == 0 else Color("a9a28f"), 8.0 if page == now else 5.0, true)
		if page == now:
			_folds.draw_line(from, to, Paper.MARKER_BLACK, 1.5, true)
		if rings.has(page):
			Pen.ring(_folds, Rect2(16, y + high * 0.5 - 9.0, 24, 18), Pen.RED_PEN, 2.6, page + 3)
	for one: Dictionary in day_tags(_shown, high, _fold_top(), SIZE.y - _fold_top()):
		var tag := Rect2(Vector2(TAG_X, one["y"]), TAG)
		if absf(float(one["y"]) + 4.0 - float(one["fold"])) > 2.0:
			# It had to move, so a line shows where the day begins.
			_folds.draw_line(Vector2(48, one["fold"]), Vector2(TAG_X, tag.get_center().y), Paper.MARKER_BLACK, 1.0, true)
		_folds.draw_rect(tag, Paper.PAPER)
		_folds.draw_rect(tag, Paper.MARKER_BLACK, false, 1.0)
		_folds.draw_string(Paper.ui_font(), tag.position + Vector2(8, 17), str(GameDate.of(int(one["day"]))["weekday_name"]).left(3), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Paper.MARKER_BLACK)


## What there is to look for, on a piece of its own. A thing gets its tick when it has its ring.
class FindList:
	extends Control

	const HEAD_LETTERS := 23
	const ROW_LETTERS := 19
	const ROW_HIGH := 21.0

	var _head: String = ""
	var _rows: Array[Dictionary] = []   # {"lines", "done", "y"}
	var _hidden: PackedStringArray = []  # under the list, when the rest of it is among the hidden lines
	var _hidden_y: float = 0.0

	func lay(rows: Array[Dictionary], words: Dictionary, rest_hidden: bool = false) -> void:
		var done: int = rows.filter(func(one: Dictionary) -> bool: return bool(one["done"])).size()
		_head = PaperTheme.fill(str(words["find_head"]), {"found": done, "all": rows.size()})
		_rows.clear()
		var y: float = 56.0
		# When all of it is found the list has done its work, and says so.
		for one: Dictionary in rows if done < rows.size() else [{"text": words["find_done"], "done": true}]:
			var lines: PackedStringArray = Pen.broken(str(one["text"]), ROW_LETTERS, LEFT - 56.0)
			_rows.append({"lines": lines, "done": one["done"], "y": y})
			y += ROW_HIGH * float(lines.size()) + 5.0
		_hidden = Pen.broken(str(words["find_hidden"]), ROW_LETTERS, LEFT - 32.0) if rest_hidden else PackedStringArray()
		_hidden_y = y + 4.0
		if rest_hidden:
			y = _hidden_y + ROW_HIGH * float(_hidden.size()) + 5.0
		size = Vector2(LEFT, y - 8.0)
		queue_redraw()

	func text() -> String:
		var out := PackedStringArray([_head])
		for one: Dictionary in _rows:
			out.append(("[x] " if bool(one["done"]) else "[ ] ") + " ".join(one["lines"] as PackedStringArray))
		if not _hidden.is_empty():
			out.append(" ".join(_hidden))
		return "\n".join(out)

	func _draw() -> void:
		var paper := Rect2(Vector2.ZERO, size)
		draw_rect(Rect2(Vector2(5, 6), size), PaperTheme.SHADOW)
		draw_rect(paper, PaperTheme.PAPER_LIGHT)
		draw_rect(paper, PaperTheme.PENCIL, false, 1.0)
		Pen.write(self, Vector2(16, 28), _head, HEAD_LETTERS, Pen.INK_BLACK, "pen")
		for one: Dictionary in _rows:
			var y: float = one["y"]
			Pen.box(self, Rect2(16, y - 13.0, 14, 14), Pen.INK_BLACK, 1.6, int(y))
			if bool(one["done"]):
				Pen.tick(self, Vector2(15, y - 17.0), 20.0, PaperTheme.TICK_GREEN, 2.8)
			for i: int in (one["lines"] as PackedStringArray).size():
				Pen.write(self, Vector2(40, y + ROW_HIGH * float(i)), one["lines"][i], ROW_LETTERS, Pen.INK_BLACK)
		for i: int in _hidden.size():
			Pen.write(self, Vector2(16, _hidden_y + ROW_HIGH * float(i)), _hidden[i], ROW_LETTERS, Pen.INK_BLUE)
