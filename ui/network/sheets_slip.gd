class_name SheetsSlip
extends Slip
## The sheets that lie in the drawer: which there are, when each was last drawn on, and what can be done with the one that is marked.

signal open_wanted(id: String)
signal new_wanted
signal copy_wanted(id: String)
signal throw_wanted(id: String)
signal give_wanted(id: String)
signal take_wanted
signal picture_wanted

const WIDE := 560.0

var texts: Dictionary = {}
var marked: String = ""
var _now: String = ""                   ## the sheet that lies on the bench
var _all: Array = []
var _list: VBoxContainer
var _scroll: ScrollContainer
var _none: Label
var _answer: Label
var _does: Dictionary = {}              ## name -> Button
var _asks: HBoxContainer
var _asks_text: Label


func _init(its_words: Dictionary) -> void:
	super(str(its_words["sheets_title"]))
	texts = its_words
	name = "Sheets"
	visible = false
	custom_minimum_size.x = WIDE
	var first := HBoxContainer.new()
	first.add_theme_constant_override("separation", 8)
	body.add_child(first)
	_button(first, "New", "New sheet", "pen", func() -> void: new_wanted.emit())
	_button(first, "Take", "Open a file", "note", func() -> void: take_wanted.emit())
	_button(first, "Picture", "Picture of this one", "ring", func() -> void: picture_wanted.emit())
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.custom_minimum_size.y = 330.0
	body.add_child(_scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 0)
	_scroll.add_child(_list)
	_none = Slip.words(str(texts["sheets_none"]))
	body.add_child(_none)
	var second := HBoxContainer.new()
	second.name = "Does"
	second.add_theme_constant_override("separation", 8)
	body.add_child(second)
	_does["open"] = _button(second, "Open", "Open", "arrow", func() -> void: open_wanted.emit(marked))
	_does["copy"] = _button(second, "Copy", "Copy", "pages", func() -> void: copy_wanted.emit(marked))
	_does["give"] = _button(second, "Give", "Save to a file", "letter", func() -> void: give_wanted.emit(marked))
	_does["throw"] = _button(second, "Throw", "Throw away", "scissors", _ask_first)
	_asks = HBoxContainer.new()
	_asks.name = "Asks"
	_asks.add_theme_constant_override("separation", 8)
	body.add_child(_asks)
	_asks_text = Slip.words("")
	_asks.add_child(_asks_text)
	_button(_asks, "Yes", "Throw it away", "scissors", func() -> void:
		_asks.visible = false
		throw_wanted.emit(marked))
	_button(_asks, "No", "Keep it", "", func() -> void: _asks.visible = false)
	_answer = Slip.words("", "Small")
	body.add_child(_answer)


func _button(into: Control, called: String, text: String, icon: String, does: Callable) -> Button:
	var made: Button = Slip.button(text, icon)
	made.name = called
	made.pressed.connect(does)
	into.add_child(made)
	return made


## `all` is what LabFile.all() gives, and `now` the id of the sheet on the bench.
func show_all(all: Array, now: String) -> void:
	_all = all
	_now = now
	if not all.any(func(one: Dictionary) -> bool: return str(one["id"]) == marked):
		marked = now if all.any(func(one: Dictionary) -> bool: return str(one["id"]) == now) else str(all[0]["id"]) if not all.is_empty() else ""
	for old: Node in _list.get_children():
		_list.remove_child(old)
		old.queue_free()
	for one: Dictionary in all:
		var row := Row.new(one, str(one["id"]) == now, self)
		row.name = str(one["id"])
		_list.add_child(row)
	_none.visible = all.is_empty()
	_scroll.visible = not all.is_empty()
	_asks.visible = false
	mark(marked)


func mark(id: String) -> void:
	marked = id
	_asks.visible = false
	var one: Dictionary = marked_one()
	for row: Node in _list.get_children():
		row.queue_redraw()
	(body.get_node("Does") as Control).visible = not one.is_empty()
	for what: String in ["open", "copy", "give"]:
		(_does[what] as Button).disabled = one.is_empty() or not bool(one["whole"])
	if not one.is_empty() and not bool(one["whole"]):
		say(str(texts["sheets_broken"]))
	else:
		say("")


func marked_one() -> Dictionary:
	for one: Dictionary in _all:
		if str(one["id"]) == marked:
			return one
	return {}


func say(text: String) -> void:
	_answer.text = text
	_answer.visible = text != ""


func said() -> String:
	return _answer.text


func _ask_first() -> void:
	_asks_text.text = str(texts["throw_sure"]).format({"name": marked_one().get("name", "")})
	_asks.visible = true
	(_asks.get_node("No") as Button).grab_focus()


## "today 14:32", or the date.
static func said_when(date: String) -> String:
	if date.length() < 16:
		return ""
	var now: String = Time.get_datetime_string_from_system()
	return "today %s" % date.substr(11, 5) if date.left(10) == now.left(10) else "%s %s" % [date.left(10), date.substr(11, 5)]


class Row:
	extends Button

	var its: Dictionary
	var _of: SheetsSlip
	var _is_now: bool

	func _init(one: Dictionary, is_now: bool, of: SheetsSlip) -> void:
		its = one
		_of = of
		_is_now = is_now
		flat = true
		custom_minimum_size.y = 46.0
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		clip_text = true
		tooltip_text = str(one["name"])
		for state: String in ["normal", "hover", "pressed", "focus", "hover_pressed"]:
			add_theme_stylebox_override(state, StyleBoxEmpty.new())
		pressed.connect(func() -> void: _of.mark(str(its["id"])))
		mouse_entered.connect(queue_redraw)
		mouse_exited.connect(queue_redraw)
		focus_entered.connect(queue_redraw)
		focus_exited.connect(queue_redraw)
		gui_input.connect(func(event: InputEvent) -> void:
			var press := event as InputEventMouseButton
			if press != null and press.double_click and press.button_index == MOUSE_BUTTON_LEFT and bool(its["whole"]):
				_of.open_wanted.emit(str(its["id"])))

	func _draw() -> void:
		var is_marked: bool = _of.marked == str(its["id"])
		if is_marked or is_hovered():
			draw_rect(Rect2(Vector2.ZERO, size), Slip.Paper.PAPER_LIGHT)
		if is_marked:
			draw_rect(Rect2(0, 0, 4, size.y), Slip.Paper.MARKER_BLACK)
		if has_focus():
			draw_rect(Rect2(1, 1, size.x - 2, size.y - 2), Slip.Paper.MARKER_BLACK, false, 2.0)
		draw_line(Vector2(0, size.y - 0.5), Vector2(size.x, size.y - 0.5), Slip.Paper.PAPER_DARK, 1.0)
		var font: Font = Slip.Paper.hand_font()
		var room: float = size.x - 270.0
		draw_string(font, Vector2(14, 31), str(its["name"]), HORIZONTAL_ALIGNMENT_LEFT, room, 24, Slip.Paper.MARKER_BLACK, TextServer.JUSTIFICATION_NONE)
		var small: Font = Slip.Paper.ui_font()
		var things: int = int(its["things"])
		var beside: String = "can't be read" if not bool(its["whole"]) else "on the bench" if _is_now else SheetsSlip.said_when(str(its["changed"]))
		draw_string(small, Vector2(size.x - 250.0, 29), beside, HORIZONTAL_ALIGNMENT_LEFT, 146.0, 16, Slip.Paper.PENCIL)
		if bool(its["whole"]):
			draw_string(small, Vector2(size.x - 98.0, 29), "%d thing%s" % [things, "" if things == 1 else "s"], HORIZONTAL_ALIGNMENT_RIGHT, 90.0, 16, Slip.Paper.PENCIL)
