class_name PlaythroughsSheet
extends "res://ui/sheets/sheet.gd"
## All the playthroughs. On the left the names, each on its strip of tape, the one played last on top. On the right what is known of the one that is
## chosen, and what can be done with it. The sheet decides nothing: it asks, and is shown the new list.

signal open_wanted(id: String)
## The one from when it was last opened, when nothing newer can be read.
signal opened_wanted(id: String)
signal rename_wanted(id: String, new_name: String)
signal copy_wanted(id: String, copy_name: String)
signal throw_away_wanted(id: String)

enum Ask { NOTHING, NAME, COPY, THROW_AWAY }

const ROW := Vector2(330, 62)

var _entries: Array[Dictionary] = []
var _chosen: String = ""
var _ask: Ask = Ask.NOTHING
var _words: Dictionary = {}
var _rows: Dictionary[String, Button] = {}
var _list: VBoxContainer
var _scroll: ScrollContainer
var _page: VBoxContainer
var _field: LineEdit
var _wrong: String = ""


func _init() -> void:
	super()
	_words = Playthroughs.words()
	sheet_size = Vector2(980, 660)
	set_title("My playthroughs")
	var halves := HBoxContainer.new()
	halves.add_theme_constant_override("separation", 24)
	halves.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(halves)
	_scroll = ScrollContainer.new()
	_scroll.custom_minimum_size = Vector2(ROW.x + 18.0, 470)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.follow_focus = true
	halves.add_child(_scroll)
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 8)
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(_list)
	halves.add_child(VSeparator.new())
	_page = VBoxContainer.new()
	_page.add_theme_constant_override("separation", 10)
	_page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	halves.add_child(_page)


## The list as it is now. The same one stays chosen, or `choose`, or the first.
func show_entries(entries: Array[Dictionary], choose: String = "") -> void:
	_entries = entries
	if choose != "":
		_chosen = choose
		_ask = Ask.NOTHING
	if _entry().is_empty():
		_chosen = str(entries[0]["id"]) if not entries.is_empty() else ""
		_ask = Ask.NOTHING
	_wrong = ""
	_fill_list()
	_fill_page(true)


## Something did not work. It stands where the question was.
func show_wrong(text: String) -> void:
	_wrong = text
	_fill_page(false)


func open_sheet() -> void:
	_ask = Ask.NOTHING
	_wrong = ""
	_fill_page(false)
	super()
	point_at_chosen()


func chosen() -> String:
	return _chosen


func _entry() -> Dictionary:
	for entry: Dictionary in _entries:
		if str(entry["id"]) == _chosen:
			return entry
	return {}


func _fill_list() -> void:
	# The rows stay while there are the same ones, so that whoever is walking down the list is not thrown out of it.
	var ids: Array = _entries.map(func(entry: Dictionary) -> String: return str(entry["id"]))
	if _rows.keys() != ids:
		for row: Button in _rows.values():
			_list.remove_child(row)
			row.queue_free()
		_rows.clear()
		for id: String in ids:
			var row := TapeRow.new()
			row.custom_minimum_size = ROW
			row.focus_entered.connect(_choose.bind(id))
			row.pressed.connect(_choose.bind(id))
			row.gui_input.connect(_on_row_input.bind(id))
			_list.add_child(row)
			_rows[id] = row
	for entry: Dictionary in _entries:
		(_rows[str(entry["id"])] as TapeRow).show_entry(entry, Playthroughs.played_text(entry, _words))
	_mark_rows()


func _mark_rows() -> void:
	for id: String in _rows:
		(_rows[id] as TapeRow).is_chosen = id == _chosen


func point_at_chosen() -> void:
	if is_open and _rows.has(_chosen) and _rows[_chosen].is_inside_tree():
		_rows[_chosen].grab_focus()


func _on_row_input(event: InputEvent, id: String) -> void:
	var button := event as InputEventMouseButton
	var is_enter: bool = event.is_action_pressed("ui_accept")
	if (button != null and button.double_click and button.button_index == MOUSE_BUTTON_LEFT) or is_enter:
		_choose(id)
		_rows[id].accept_event()
		if Playthroughs.can_open(_entry()):
			open_wanted.emit(id)


func _choose(id: String) -> void:
	if id == _chosen:
		return
	_chosen = id
	_ask = Ask.NOTHING
	_wrong = ""
	_mark_rows()
	_fill_page(false)


func _ask_about(what: Ask) -> void:
	_ask = what
	_wrong = ""
	_fill_page(true)


func _back() -> void:
	_ask = Ask.NOTHING
	_wrong = ""
	_fill_page(false)
	point_at_chosen()


## `points`: the first thing on the page is pointed at, when there is a question on it.
func _fill_page(points: bool) -> void:
	var typed: String = _field.text if is_instance_valid(_field) and _wrong != "" else ""
	for part: Node in _page.get_children():
		_page.remove_child(part)
		part.queue_free()
	_field = null
	var entry: Dictionary = _entry()
	if entry.is_empty():
		_page.add_child(make_text("There is no playthrough here any more. Begin a new one from the start screen."))
		refit()
		return
	var name_line: Label = make_text(str(entry["name"]), "Hand")
	name_line.add_theme_font_size_override("font_size", 40)
	name_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_page.add_child(name_line)
	var trouble: String = Playthroughs.trouble_text(entry, _words)
	if str(entry["how"]) == "new":
		_page.add_child(make_text(Playthroughs.where_text(entry, _words)))
	elif bool(entry["is_known"]):
		_page.add_child(make_text(Playthroughs.where_text(entry, _words)))
		_page.add_child(HSeparator.new())
		var facts := GridContainer.new()
		facts.columns = 2
		facts.add_theme_constant_override("h_separation", 22)
		facts.add_theme_constant_override("v_separation", 8)
		_page.add_child(facts)
		_fact(facts, "Firm", str(entry["firm"]) if str(entry["firm"]) != "" else str(_words["no_firm"]))
		_fact(facts, "Date in the game", Playthroughs.date_text(entry))
		_fact(facts, "Money", Paper.kr(int(entry["money"])))
	elif not bool(entry["is_sure"]):
		_page.add_child(make_text("Reading it."))
	if trouble != "":
		_page.add_child(make_text(trouble, "Problem"))
	_page.add_child(HSeparator.new())
	var focus: Control = null
	match _ask:
		Ask.NAME, Ask.COPY:
			focus = _add_name_question(entry, typed)
		Ask.THROW_AWAY:
			focus = _add_throw_question(entry)
		_:
			_add_buttons(entry)
	if _wrong != "":
		var wrong: Label = make_text(_wrong, "Problem")
		_page.add_child(wrong)
		_page.move_child(wrong, _page.get_child_count() - 2)
	refit()
	if focus != null and (points or _wrong != "") and is_open:
		focus.grab_focus()
		if focus is LineEdit:
			(focus as LineEdit).select_all()


func _fact(facts: GridContainer, what: String, is_this: String) -> void:
	var name_of_it := Label.new()
	name_of_it.text = what
	name_of_it.theme_type_variation = "Small"
	facts.add_child(name_of_it)
	facts.add_child(make_text(is_this))


func _add_buttons(entry: Dictionary) -> void:
	var is_whole: bool = str(entry["how"]) == "good"
	if Playthroughs.can_open(entry):
		var open: Button = make_button("Open it", "arrow")
		open.pressed.connect(func() -> void:
			if not is_double_click():
				open_wanted.emit(_chosen))
		_page.add_child(open)
	if entry.has("opened_at"):
		var before: Button = make_button("Open that one", "arrow")
		before.pressed.connect(func() -> void:
			if not is_double_click():
				opened_wanted.emit(_chosen))
		_page.add_child(before)
	var more := HFlowContainer.new()
	more.add_theme_constant_override("h_separation", 12)
	more.add_theme_constant_override("v_separation", 10)
	_page.add_child(more)
	_add_ask(more, "Another name", "note", Ask.NAME)
	if is_whole:
		_add_ask(more, "Make a copy", "tick", Ask.COPY)
	_add_ask(more, "Throw it away", "cross", Ask.THROW_AWAY)


func _add_ask(to: Control, text: String, icon_name: String, what: Ask) -> void:
	var button: Button = make_button(text, icon_name)
	button.pressed.connect(_ask_about.bind(what))
	to.add_child(button)


func _add_name_question(entry: Dictionary, typed: String) -> Control:
	var is_copy: bool = _ask == Ask.COPY
	_page.add_child(make_text("What should the copy be called?" if is_copy else "What should it be called instead?"))
	_field = LineEdit.new()
	_field.max_length = Playthroughs.LONGEST_NAME
	_field.text = typed if _wrong != "" else Playthroughs.copy_name(str(entry["name"])) if is_copy else str(entry["name"])
	_field.text_submitted.connect(func(_text: String) -> void: _send_name())
	_page.add_child(_field)
	_answers("Make the copy" if is_copy else "Use this name", "tick", _send_name, "Back")
	return _field


func _send_name() -> void:
	if is_double_click():
		return
	if _ask == Ask.COPY:
		copy_wanted.emit(_chosen, _field.text)
	else:
		rename_wanted.emit(_chosen, _field.text)


func _add_throw_question(entry: Dictionary) -> Control:
	_page.add_child(make_text("Throw away \"%s\"? It goes from this list. The file is moved to the folder thrown_away, beside your other saves, and the game never deletes it from there."
			% str(entry["name"])))
	return _answers("Throw it away", "cross", func() -> void:
		if not is_double_click():
			throw_away_wanted.emit(_chosen), "Keep it")


## What is asked for, and the way back. Returns the way back.
func _answers(yes_text: String, icon_name: String, yes: Callable, no_text: String) -> Button:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	_page.add_child(row)
	var yes_button: Button = make_button(yes_text, icon_name)
	yes_button.pressed.connect(yes)
	row.add_child(yes_button)
	var no_button: Button = make_button(no_text, "arrow")
	no_button.pressed.connect(_back)
	row.add_child(no_button)
	return no_button


## Esc backs out of the question first.
func _cancel() -> void:
	if _ask != Ask.NOTHING:
		_back()
	else:
		close_sheet()


## A name on a strip of masking tape, as on the back of a binder.
class TapeRow:
	extends Button

	const Colours := preload("res://ui/paper_theme.gd")
	const LETTERS := 27

	var is_chosen: bool = false:
		set(value):
			is_chosen = value
			queue_redraw()
	var _name: Label
	var _played: Label
	var _shape := PackedVector2Array()

	func _init() -> void:
		flat = true
		for state: String in ["normal", "hover", "pressed", "disabled", "focus"]:
			add_theme_stylebox_override(state, StyleBoxEmpty.new())
		_name = Label.new()
		_name.add_theme_font_override("font", Colours.hand_font())
		_name.add_theme_font_size_override("font_size", LETTERS)
		_name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		_name.position = Vector2(34, 1)
		_played = Label.new()
		_played.theme_type_variation = "Small"
		_played.add_theme_font_size_override("font_size", 16)
		_played.position = Vector2(34, 36)
		for label: Label in [_name, _played]:
			label.mouse_filter = Control.MOUSE_FILTER_IGNORE
			add_child(label)
		resized.connect(func() -> void:
			_name.size.x = size.x - 46.0
			_played.size.x = size.x - 46.0)
		focus_entered.connect(queue_redraw)
		focus_exited.connect(queue_redraw)

	func show_entry(entry: Dictionary, played: String) -> void:
		_name.text = str(entry["name"])
		_played.text = played
		# Torn off the roll, each in its own way.
		var luck := RandomNumberGenerator.new()
		luck.seed = hash(str(entry["id"]))
		_shape.clear()
		for i: int in 5:
			_shape.append(Vector2(22.0 + luck.randf_range(-3.0, 3.0), float(i) / 4.0))
		for i: int in 5:
			_shape.append(Vector2(-4.0 + luck.randf_range(-5.0, 1.0), 1.0 - float(i) / 4.0))
		queue_redraw()

	func _draw() -> void:
		if _shape.is_empty():
			return
		var tape := PackedVector2Array()
		for i: int in _shape.size():
			tape.append(Vector2(_shape[i].x if i < 5 else size.x + _shape[i].x, 2.0 + _shape[i].y * (size.y - 5.0)))
		draw_colored_polygon(tape, Colours.TAPE if is_chosen else Colours.PAPER_SHADE)
		tape.append(tape[0])
		draw_polyline(tape, Colours.PENCIL, 2.0 if has_focus() else 1.0, true)
		if is_chosen:
			draw_polyline(PackedVector2Array([Vector2(3, size.y * 0.32), Vector2(14, size.y * 0.49), Vector2(4, size.y * 0.68)]), Colours.MARKER_BLACK, 3.0, true)
