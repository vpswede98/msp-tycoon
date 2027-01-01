class_name HelperNotes
extends Control
## What Jocke and Zeb say of the sheet, each on a yellow note of their own. They say something when they are asked. By themselves they only say when
## something has gone wrong that was not wrong before, once, and not at all when they have been told to be quiet.

signal shut                             ## one of them was put away by hand, and none is left

const WIDE := 262.0
const LEAST := 150.0

var _notes: Dictionary = {}             ## who -> Note


func _init() -> void:
	name = "Helpers"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for who: String in ["zeb", "jocke"]:
		var note := Note.new(who)
		note.name = who.capitalize()
		note.visible = false
		add_child(note)
		_notes[who] = note
		note.gone.connect(func() -> void:
			_lay()
			if not is_out():
				shut.emit())


## [{"who", "text"}], at most one from each.
func show_lines(lines: Array) -> void:
	for who: String in _notes:
		(_notes[who] as Note).visible = false
	for line: Dictionary in lines:
		var note: Note = _notes[str(line["who"])]
		if not note.visible:
			note.say(str(line["text"]))
	_lay()


## What this one said is not so any more.
func take_back(who: String) -> void:
	(_notes[who] as Note).visible = false
	_lay()


func put_away() -> void:
	show_lines([])


func is_out() -> bool:
	return _notes.values().any(func(note: Note) -> bool: return note.visible)


func said(who: String) -> String:
	var note: Note = _notes[who]
	return note.text() if note.visible else ""


## From the lower right corner, one beside the other, a little unevenly put down.
func _lay() -> void:
	var right: float = size.x
	for who: String in _notes:
		var note: Note = _notes[who]
		if not note.visible:
			continue
		note.fit(WIDE, LEAST)
		note.position = Vector2(right - note.size.x, size.y - note.size.y - (9.0 if who == "zeb" else 0.0)).round()
		right -= note.size.x + 13.0


func lay_in(area: Rect2) -> void:
	position = area.position
	size = area.size
	_lay()


class Note:
	extends Control

	signal gone

	const YELLOW := Color("e9d877")

	var _who: String
	var _text: Label
	var _from: Label
	var _close: Button

	func _init(who: String) -> void:
		_who = who
		mouse_filter = Control.MOUSE_FILTER_STOP
		theme = Slip.Paper.make()
		_text = Label.new()
		_text.theme_type_variation = "HandSmall"
		_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_text.add_theme_font_size_override("font_size", 23)
		_text.add_theme_color_override("font_color", Slip.Paper.MARKER_BLACK)
		add_child(_text)
		_from = Label.new()
		_from.theme_type_variation = "HandSmall"
		_from.text = "/Jocke" if who == "jocke" else "/zeb"
		add_child(_from)
		_close = Slip.button("", "cross", 14.0)
		_close.name = "Close"
		_close.flat = true
		_close.tooltip_text = "Put it away"
		_close.pressed.connect(func() -> void:
			visible = false
			gone.emit())
		add_child(_close)

	func text() -> String:
		return _text.text

	func say(what: String) -> void:
		_text.text = what
		visible = true
		pivot_offset = Vector2(60, 0)
		rotation = 0.05
		create_tween().tween_property(self, "rotation", 0.008 if _who == "zeb" else -0.006, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	func fit(wide: float, least: float) -> void:
		_text.position = Vector2(14, 30)
		_text.size = Vector2(wide - 28.0, 0)
		var lines: float = _text.get_theme_font("font").get_multiline_string_size(_text.text, HORIZONTAL_ALIGNMENT_LEFT, wide - 28.0, 23).y * 1.06 + 8.0
		_text.size = Vector2(wide - 28.0, lines)
		size = Vector2(wide, maxf(lines + 74.0, least))
		_from.reset_size()
		_from.position = Vector2(wide - _from.size.x - 16.0, size.y - _from.size.y - 8.0)
		_close.reset_size()
		_close.position = Vector2(wide - _close.size.x - 2.0, 2.0)
		queue_redraw()

	func _draw() -> void:
		draw_rect(Rect2(Vector2(5, 6), size), Color(0.06, 0.05, 0.03, 0.42))
		draw_rect(Rect2(Vector2.ZERO, size), YELLOW)
		# Where the glue is, and the corner that does not lie flat.
		draw_rect(Rect2(0, 0, size.x, 20), YELLOW.darkened(0.05))
		draw_colored_polygon(PackedVector2Array([Vector2(0, size.y - 17), Vector2(17, size.y), Vector2(0, size.y)]), Color(0.36, 0.33, 0.24))
		draw_colored_polygon(PackedVector2Array([Vector2(0, size.y - 17), Vector2(17, size.y), Vector2(14, size.y - 15)]), YELLOW.lightened(0.22))
