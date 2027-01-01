class_name TalkSheet
extends "res://ui/sheets/sheet.gd"
## A conversation, on the telephone or with somebody who stands in front of the player. What they say is
## written out on a strip of paper at the bottom of the picture, a sentence at a time, and under it stands
## what the player can say. What has been said keeps its line, ticked off, and what can still be said keeps its own. A new
## line shows when the question has been asked, and one that was never said and cannot be any more goes away.
##
## The sheet only shows and asks. Show the next answer with show_talk() again while it is open.

signal line_chosen(id: String)
## A syllable of `who` has just been written out. The game gives it a voice.
signal spoke(who: String)
## The player wants to see the way what was just tried went.
signal why_requested

const Loose := preload("res://ui/sheets/loose_sheet.gd")
const Pen := preload("res://ui/pen.gd")
const WIDTH := 1160.0
const SAID_WIDTH := 1100.0
const SAID_SIZE := 23
const ROW := 42.0
const LETTERS_PER_SECOND := 42.0
const LETTERS_PER_SYLLABLE := 3
const FOOT := 30.0
const GROWS := 0.20               ## seconds the paper takes to make room for what can be answered

## How fast it is written. Tests make it quicker.
var pace: float = 1.0

var _who: String = ""
var _name: Label
var _you: Label
var _said: Label
var _rows: VBoxContainer
var _go_on: Button
var _why: Button
var _leave: Button
var _texts: PackedStringArray = PackedStringArray()
var _at: int = 0
var _written: float = 0.0
var _syllables: int = 0
var _writing: bool = false
var _choices: Array = []          # what can be said now: [{"id", "text"}]
var _list: Array = []             # every line there has been a choice of: {"id", "text", "done", "said": the player has said it, "new": waits for the question}
var _waits: bool = false          # a line was said, and the answer has not come
var _phone: bool = false
var _foot: HBoxContainer
var _growth: Tween
var _shown: bool = false          # the new lines have their room, and are there to be said


func _init() -> void:
	super()
	sheet_size = Vector2(WIDTH, 0)
	_paper.taped = false
	_header.visible = false
	(_header.get_parent().get_child(1) as Control).visible = false
	_margin.add_theme_constant_override("margin_top", 16)
	_margin.add_theme_constant_override("margin_bottom", 18)
	content.add_theme_constant_override("separation", 6)

	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 18)
	content.add_child(top)
	_name = Label.new()
	_name.theme_type_variation = "Hand"
	top.add_child(_name)
	_you = Label.new()
	_you.theme_type_variation = "HandSmall"
	_you.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_you.size_flags_vertical = Control.SIZE_SHRINK_END
	_you.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_you.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	top.add_child(_you)
	_said = make_text("")
	_said.add_theme_font_size_override("font_size", SAID_SIZE)
	_said.custom_minimum_size.x = SAID_WIDTH
	_said.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	content.add_child(_said)

	# At the bottom of the paper, wherever the top of it is.
	_foot = HBoxContainer.new()
	var foot: HBoxContainer = _foot
	foot.add_theme_constant_override("separation", 14)
	foot.size_flags_vertical = Control.SIZE_EXPAND | Control.SIZE_SHRINK_END
	content.add_child(foot)
	_rows = VBoxContainer.new()
	_rows.add_theme_constant_override("separation", 0)
	_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(_rows)
	_why = make_button("", "")
	_why.size_flags_vertical = Control.SIZE_SHRINK_END
	_why.pressed.connect(why_requested.emit)
	foot.add_child(_why)
	_go_on = make_button("", "arrow")
	_go_on.size_flags_vertical = Control.SIZE_SHRINK_END
	_go_on.pressed.connect(_on_go_on)
	foot.add_child(_go_on)
	_leave = make_button("", "close")
	_leave.size_flags_vertical = Control.SIZE_SHRINK_END
	_leave.pressed.connect(_cancel)
	foot.add_child(_leave)


## Show what somebody says and what can be said to it. `talk` is {"who": the name, "lines": [..], "choices":
## [{"id", "text"}], "you": what the player said just now, or "", "phone": true on the telephone, "early": true while
## hanging up would cut somebody off}. With no
## choices there is only leaving. With "why" there is a way to look at, and a button for it. Asked again for the same person, it goes on where it was.
func show_talk(talk: Dictionary) -> void:
	var who: String = str(talk.get("who", ""))
	var words: Dictionary = Loose.page_words("talk")
	if not is_open or who != _who:
		_list.clear()
	_who = who
	_phone = bool(talk.get("phone", false))
	_name.text = who
	_said.remove_theme_color_override("font_color")
	_texts = PackedStringArray()
	for text: Variant in talk.get("lines", []) as Array:
		_texts.append(str(text))
	_choices = (talk.get("choices", []) as Array).duplicate(true)
	_waits = false
	_go_on.text = str(words["go_on"])
	_show_why(talk)
	_leave.text = str(words["hang_up_early" if _phone and bool(talk.get("early", false)) else "hang_up" if _phone else "leave"])
	if str(talk.get("leave", "")) != "":
		_leave.text = str(talk["leave"])
	_keep_list()
	_show_you(str(talk.get("you", "")))
	_reserve()
	_fill_rows()
	_at = 0
	_begin()
	_first_focus = _go_on if not _go_on.disabled else first_choice()
	if _first_focus == null:
		_first_focus = _leave
	sheet_size.y = _paper.size.y if is_open else 0.0   # no smaller at once than it was
	refit()
	open_sheet()
	(func() -> void: _grow_to(not _writing and not has_more())).call_deferred()


## The host did not take the line: {"ok", "text"}. It can be said again, or something else can.
func show_result(reply: Dictionary) -> void:
	if bool(reply.get("ok", false)):
		return
	_waits = false
	_show_why(reply)
	for entry: Dictionary in _list:
		if entry.has("now"):
			entry.erase("now")
			entry["done"] = false
			entry["said"] = false
	# It stands where the other one's words stood, so nothing under it moves.
	_said.text = str(reply.get("text", ""))
	_said.visible_characters = -1
	_said.add_theme_color_override("font_color", Paper.FAULT_RED)
	_fill_rows()
	if first_choice() != null and is_inside_tree():
		first_choice().grab_focus()


func is_writing() -> bool:
	return _writing or (_growth != null and _growth.is_running() and _shown)


## There is another sentence after this one.
func has_more() -> bool:
	return _at < _texts.size() - 1


## There is something to look at when `from` says so, or has a connection in it that was tried.
func _show_why(from: Dictionary) -> void:
	_why.text = str(Loose.page_words("talk")["why"])
	_why.visible = bool(from.get("why", false)) or from.has("connect")


## The first thing there is to say, for the keyboard, or null while somebody talks.
func first_choice() -> Button:
	for row: Node in _rows.get_children():
		if row is Button and (row as Button).visible and not (row as Button).disabled:
			return row as Button
	return null


## Lines keep the row they got. Only what the player has said is ticked off. What ends the call stays under all the others.
func _keep_list() -> void:
	var open: Dictionary = {}
	var last: Dictionary = {}
	for choice: Dictionary in _choices:
		open[str(choice["id"])] = str(choice["text"])
		if bool(choice.get("last", false)):
			last[str(choice["id"])] = true
	for entry: Dictionary in _list:
		entry.erase("now")
		entry.erase("new")
		entry["done"] = not open.has(entry["id"])
		if open.has(entry["id"]):
			entry["text"] = open[entry["id"]]
			entry["last"] = last.has(entry["id"])
			open.erase(entry["id"])
	_list = _list.filter(func(entry: Dictionary) -> bool: return not bool(entry["done"]) or bool(entry["said"]))
	for choice: Dictionary in _choices:
		if open.has(str(choice["id"])):
			_list.append({"id": str(choice["id"]), "text": str(choice["text"]), "done": false, "said": false, "new": true, "last": last.has(str(choice["id"]))})
	var is_last: Callable = func(entry: Dictionary) -> bool: return bool(entry.get("last", false)) and not bool(entry["said"])
	_list = _list.filter(func(entry: Dictionary) -> bool: return not is_last.call(entry)) + _list.filter(is_last)


## What the player said just now. It stands ticked off in the list already, and then it is not written twice.
func _show_you(you: String) -> void:
	var is_ticked: bool = _list.any(func(entry: Dictionary) -> bool: return bool(entry["done"]) and bool(entry["said"]) and str(entry["text"]) == you)
	_you.text = "" if you == "" or is_ticked else Paper.fill(str(Loose.page_words("talk")["quoted"]), {"text": you})
	# As many lines as it takes, and the room stays while they talk, so that nothing under it moves.
	var font: Font = _you.get_theme_font("font")
	var letters: int = _you.get_theme_font_size("font_size")
	var wide: float = SAID_WIDTH - _name.get_combined_minimum_size().x - 18.0
	var needed: float = 0.0
	if _you.text != "":
		var high: float = font.get_multiline_string_size(_you.text, HORIZONTAL_ALIGNMENT_LEFT, wide, letters, -1, TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND).y
		var rows: float = roundf(high / font.get_height(letters))
		needed = rows * (font.get_height(letters) + float(_you.get_theme_constant("line_spacing")))
	_you.custom_minimum_size = Vector2(0.0, maxf(needed, _you.custom_minimum_size.y if is_open else 0.0))


## Room for the longest of these sentences, so that the paper does not change between them.
func _reserve() -> void:
	var font: Font = _said.get_theme_font("font")
	var rows: int = 1
	for text: String in _texts:
		var high: float = font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, SAID_WIDTH, SAID_SIZE, -1,
				TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND).y
		rows = maxi(rows, roundi(high / font.get_height(SAID_SIZE)))
	var needed: float = float(rows) * (font.get_height(SAID_SIZE) + float(_said.get_theme_constant("line_spacing")))
	_said.custom_minimum_size.y = needed


## The paper is as high as what is on it. It gets its height over a moment, upwards, and what is at the bottom of it stays where it is. `for_answers`: the lines that are
## new get their room first and are seen when they have it.
func _grow_to(for_answers: bool) -> void:
	if _growth != null:
		_growth.kill()
	_growth = null
	var high: float = _margin.get_combined_minimum_size().y
	if for_answers:
		var rows: float = 0.0
		for row: Node in _rows.get_children():
			rows += (row as SayRow).custom_minimum_size.y
		high += maxf(0.0, rows - _foot.get_combined_minimum_size().y)
	_shown = for_answers
	if not is_inside_tree() or not is_open or absf(high - _paper.size.y) < 1.0:
		_set_high(high)
		_all_there()
		return
	_growth = create_tween()
	_growth.tween_method(_set_high, _paper.size.y, high, GROWS / maxf(pace, 1.0)).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_growth.tween_callback(_all_there)


func _set_high(high: float) -> void:
	sheet_size.y = high
	_layout()


func _all_there() -> void:
	_growth = null
	if not _shown:
		sheet_size.y = 0.0
		_layout()
		return
	_show_rows()
	sheet_size.y = 0.0
	refit()
	_focus_on_answer()


func _fill_rows() -> void:
	for child: Node in _rows.get_children():
		_rows.remove_child(child)
		child.queue_free()
	var words: Dictionary = Loose.page_words("talk")
	for entry: Dictionary in _list:
		var row := SayRow.new()
		row.text = Paper.fill(str(words["quoted"]), {"text": entry["text"]})
		row.done = bool(entry["done"])
		row.set_meta("id", entry["id"])
		row.set_meta("new", entry.has("new"))
		row.pressed.connect(_choose.bind(str(entry["id"])))
		_rows.add_child(row)
	_show_rows()


## While somebody talks the lines are there in grey, and cannot be said yet. A new one is not there at all: it would answer what has not been asked. The
## paper makes room for it when it is its turn.
func _show_rows() -> void:
	var may: bool = not _writing and _at >= _texts.size() - 1 and not _waits
	for row: Node in _rows.get_children():
		(row as SayRow).set_waiting(not may)
		(row as SayRow).visible = not bool(row.get_meta("new")) or _waits or (may and _shown)
	_go_on.visible = true
	_go_on.disabled = _at >= _texts.size() - 1 and not _writing
	_go_on.modulate.a = 0.0 if _go_on.disabled else 1.0
	_go_on.focus_mode = Control.FOCUS_NONE if _go_on.disabled else Control.FOCUS_ALL


func _choose(id: String) -> void:
	if _waits or is_double_click():
		return
	_waits = true
	for entry: Dictionary in _list:
		if str(entry["id"]) == id:
			entry["done"] = true
			entry["said"] = true
			entry["now"] = true
	_fill_rows()
	line_chosen.emit(id)


func _begin() -> void:
	_said.text = _texts[_at] if _at < _texts.size() else ""
	_written = 0.0
	_syllables = 0
	_shown = false
	_writing = _said.text != ""
	_said.visible_characters = 0 if _writing else -1
	_show_rows()


func _process(delta: float) -> void:
	if not is_open or not _writing:
		return
	_written += delta * LETTERS_PER_SECOND * pace
	if int(_written) >= _said.text.length():
		_end_writing()
		return
	_said.visible_characters = int(_written)
	@warning_ignore("integer_division")
	var due: int = int(_written) / LETTERS_PER_SYLLABLE
	if due > _syllables:
		_syllables = due
		if _said.text[int(_written)] != " ":
			spoke.emit(_who)


func _end_writing() -> void:
	_writing = false
	_said.visible_characters = -1
	_show_rows()
	if _at >= _texts.size() - 1:
		_grow_to(true)


## The last word has been said. The keyboard goes to what can be answered.
func _focus_on_answer() -> void:
	if not is_inside_tree() or not is_open or covered:
		return
	var next: Control = first_choice() if first_choice() != null else _leave
	next.grab_focus()


## The first press shows the rest of the sentence, the next one the sentence after it.
func _on_go_on() -> void:
	if _writing:
		_end_writing()
	elif _at < _texts.size() - 1:
		_at += 1
		_begin()


## A click on the words does the same as the button.
func _input(event: InputEvent) -> void:
	super(event)
	var click := event as InputEventMouseButton
	if not is_open or click == null or not click.pressed or click.button_index != MOUSE_BUTTON_LEFT:
		return
	if _said.get_global_rect().has_point(click.position) and (_writing or _at < _texts.size() - 1):
		get_viewport().set_input_as_handled()
		_on_go_on()


## It lies at the bottom of the picture, so that whoever talks can be seen.
func _layout() -> void:
	super()
	if _paper == null or size.y <= 0.0 or (_tween != null and _tween.is_valid() and _tween.is_running()):
		return
	_paper.position.y = roundf(size.y - _paper.size.y - FOOT)


## One thing to say. It is handwriting, not a machine's button: a line under it is all that shows where the
## mouse or the keyboard is. A long one goes on under itself, so that the buttons beside it stay on the screen.
class SayRow:
	extends Button

	const RowPen := preload("res://ui/pen.gd")
	const RowPaper := preload("res://ui/paper_theme.gd")
	const LETTERS := 27
	const WIDEST := 900.0
	const LINE := 32.0

	var lines: PackedStringArray = PackedStringArray()
	var done: bool = false
	var _waiting: bool = false

	func _init() -> void:
		clip_text = true  # what the button would write itself is not seen, and takes no room
		custom_minimum_size.y = ROW
		size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		for state: String in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
			add_theme_stylebox_override(state, StyleBoxEmpty.new())
		for ink: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color", "font_disabled_color"]:
			add_theme_color_override(ink, Color(0, 0, 0, 0))
		for change: Signal in [mouse_entered, mouse_exited, focus_entered, focus_exited]:
			change.connect(queue_redraw)

	func _ready() -> void:
		var wide: float = 0.0
		for word: String in text.split(" "):
			var longer: String = word if lines.is_empty() else lines[-1] + " " + word
			if lines.is_empty() or RowPen.width_of(longer, LETTERS) > WIDEST:
				lines.append(word)
			else:
				lines[-1] = longer
			wide = maxf(wide, RowPen.width_of(lines[-1], LETTERS))
		custom_minimum_size = Vector2(wide + 48.0, ROW + LINE * float(lines.size() - 1))

	func set_waiting(waiting: bool) -> void:
		_waiting = waiting
		disabled = done or waiting
		focus_mode = Control.FOCUS_NONE if disabled else Control.FOCUS_ALL
		mouse_default_cursor_shape = Control.CURSOR_ARROW if disabled else Control.CURSOR_POINTING_HAND
		queue_redraw()

	func _draw() -> void:
		var ink: Color = RowPaper.MARKER_BLACK
		if done or _waiting:
			ink = Color("8c8574")
		if done:
			RowPen.tick(self, Vector2(3, 8), 20.0, ink, 2.4)
		else:
			RowPen.line(self, PackedVector2Array([Vector2(6, 22), Vector2(20, 21)]), ink, 2.4, 5)
		for i: int in lines.size():
			var down: float = LINE * float(i)
			RowPen.write(self, Vector2(34, 30 + down), lines[i], LETTERS, ink)
			if not disabled and (has_focus() or is_hovered()):
				RowPen.line(self, PackedVector2Array([Vector2(34, 36 + down), Vector2(40.0 + RowPen.width_of(lines[i], LETTERS), 35 + down)]), ink, 2.4, 9 + i)
