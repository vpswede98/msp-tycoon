class_name CallStrip
extends Control
## What Zeb says, on a strip of paper under the drawing, letter by letter as in every conversation. Several things said in a row are
## written under each other. When there is no more room, it waits until they have been read. What stands on a paper is in somebody's hand instead
## of in print: see `whose`.

signal spoke                      ## a syllable has been written
signal page_done                  ## everything on this page is there
signal all_said
signal put_down_wanted

const Pen := preload("res://ui/pen.gd")
const Paper := preload("res://ui/paper_theme.gd")
const LETTERS := 24
const ROW := 33.0
const HAND := 30                   ## somebody's handwriting
const HAND_ROW := 34.0
const HAND_CLOSER := -5            ## its lines are written closer together than the font has them
const OWN := 28                    ## the player's own words
const OWN_ROW := 31.0
const NARROW := 1000.0           ## then what the player said has a line of its own
const PER_SECOND := 48.0
const PER_SYLLABLE := 3
const GREY := Color("5a554a")
const BETWEEN := 0.32            ## a breath between two things he says

var pace: float = 1.0
var whose: String = ""            ## whose handwriting it is in, as in Pen.hand(), or "" for print. Set it before say()
var is_wide: bool = false         ## what fits on one page needs no button beside it, and may use all of the strip
var foot: String = ""             ## one line in grey print that stands last the whole time, whatever is said over it. Set it before say()
var words: Dictionary = {}
var _name: String = ""
var _place: String = ""
var _you: String = ""
var _doing: String = ""
var _pages: Array[Array] = []     ## each is a list of lines that fit together
var _page: int = 0
var _line: int = 0
var _written: float = 0.0
var _syllables: int = 0
var _breath: float = 0.0
var _writing: bool = false
var _wrong: bool = false
var _uses_all: bool = false       ## see is_wide
var _shown: RichTextLabel
var _foot: Label
var _text: String = ""            ## all of this page
var _speaker: String = ""         ## somebody else than Zeb, for one line
var _go_on: Button
var _down: Button


static var _firm: Font


## What he says now is heavier than what he said before it.
static func firm() -> Font:
	if _firm == null:
		var font := SystemFont.new()
		font.font_names = PackedStringArray(["Verdana", "Tahoma"])
		font.font_weight = 700
		_firm = font
	return _firm


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	_shown = RichTextLabel.new()
	_shown.scroll_active = false
	_shown.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_shown.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_shown)
	_foot = Label.new()
	_foot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_foot.add_theme_font_override("font", Paper.ui_font())
	_foot.add_theme_font_size_override("font_size", LETTERS)
	_foot.add_theme_color_override("font_color", GREY)
	add_child(_foot)
	fit(Vector2(1530, 188))


func fit(room: Vector2) -> void:
	if size == room and _shown.size.x > 0.0:
		return
	size = room
	_make_room()
	if _go_on != null:
		_place_buttons()
	queue_redraw()


## What he says stands under what he was asked, however long that was.
func _make_room() -> void:
	var narrow: bool = size.x <= NARROW
	_shown.position = Vector2(30, 70.0 + OWN_ROW * float(own_lines().size()) if narrow else (54.0 if own_lines().size() < 2 else 72.0))
	_shown.size = Vector2(size.x - (56.0 if narrow or _uses_all else 240.0), size.y - _shown.position.y - 4.0)
	_lay_foot()


## What the player said, on two lines where one is too short.
func own_lines() -> PackedStringArray:
	if _you == "":
		return PackedStringArray()
	return Pen.broken(_you, OWN, size.x - 54.0 if size.x <= NARROW else _own_end() - _own_from())


func _own_end() -> float:
	return (_down.position.x if _down != null else size.x) - 24.0


func _own_from() -> float:
	return 68.0 + Pen.width_of(_speaker if _speaker != "" else _name, 34, "pen") + 14.0 + (Pen.width_of(_place, 28) if _speaker == "" else 0.0)


## How many lines there is room for. On a narrow strip the last of them belongs to the button.
func _rows() -> int:
	return maxi(3, int((size.y - _shown.position.y - (12.0 if size.x > NARROW else 58.0)) / (ROW if whose == "" else HAND_ROW))) - (1 if foot != "" else 0)


## The sheet makes the buttons, because it knows how they look.
func add_buttons(go_on: Button, down: Button) -> void:
	_go_on = go_on
	_down = down
	add_child(go_on)
	add_child(down)
	go_on.pressed.connect(go_further)
	down.pressed.connect(put_down_wanted.emit)
	for button: Button in [go_on, down]:
		button.resized.connect(_place_buttons)
	_show_go_on()


## How large they are is known when they have their letters.
func _place_buttons() -> void:
	_go_on.position = Vector2(size.x - 24.0 - _go_on.size.x, size.y - 16.0 - _go_on.size.y)
	_down.position = Vector2(size.x - 24.0 - _down.size.x, 14.0)
	queue_redraw()


func set_who(name: String, place: String) -> void:
	_name = name
	_place = place
	queue_redraw()


## What he does before he can answer. Nothing is known yet.
func show_doing(you: String, doing: String) -> void:
	_you = you
	_uses_all = false
	_make_room()
	_doing = doing
	_pages.clear()
	_writing = false
	_wrong = false
	_speaker = ""
	_put([doing], -1)
	_show_go_on()
	queue_redraw()


func say(you: String, lines: Array) -> void:
	_you = you
	_uses_all = false
	_make_room()
	_doing = ""
	_wrong = false
	_pages = _in_pages(lines)
	if is_wide and _pages.size() > 1:
		_uses_all = true
		_make_room()
		var on_one: Array[Array] = _in_pages(lines)
		_uses_all = on_one.size() == 1
		if _uses_all:
			_pages = on_one
		_make_room()
	_page = 0
	_speaker = ""
	_begin_page()
	queue_redraw()


## Somebody else says one thing, as Jocke when he is asked for help.
func say_as(who: String, you: String, line: String) -> void:
	say(you, [line])
	_speaker = who
	queue_redraw()


## The lines of this page. The one at `newest` is the one that counts.
func _put(lines: Array, newest: int, ink: Color = GREY) -> void:
	_text = "\n".join(PackedStringArray(lines))
	_foot.text = foot
	_shown.clear()
	_shown.add_theme_constant_override("line_separation", 0 if whose == "" else HAND_CLOSER)
	_shown.push_font_size(LETTERS if whose == "" else HAND)
	for i: int in lines.size():
		# Nobody's handwriting is heavier where it is new.
		_shown.push_font(Pen.hand(whose) if whose != "" else firm() if i == newest else Paper.ui_font())
		_shown.push_color(Pen.INK_BLACK if whose != "" else Paper.MARKER_BLACK if i == newest else ink)
		_shown.add_text(str(lines[i]) + ("\n" if i < lines.size() - 1 else ""))
		_shown.pop()
		_shown.pop()
	_shown.pop()
	_shown.visible_characters = -1
	_lay_foot()


## Something that could not be done: not in his voice, and in red as everywhere.
func show_wrong(text: String) -> void:
	_pages.clear()
	_writing = false
	_wrong = true
	_speaker = ""
	whose = ""
	_put([text], -1, Paper.FAULT_RED)
	_show_go_on()
	queue_redraw()


func _in_pages(lines: Array) -> Array[Array]:
	var out: Array[Array] = []
	var most: int = _rows()
	var rows: int = most
	for line: String in _in_pieces(lines, most):
		var needs: int = _rows_of(line)
		if rows + needs > most:
			out.append([])
			rows = 0
		out[-1].append(line)
		rows += needs
	return out


## What is too long for one page goes on over the next, from the beginning of a sentence if there is one.
func _in_pieces(lines: Array, most: int) -> Array[String]:
	var out: Array[String] = []
	for line: String in lines:
		var left: String = line
		while _rows_of(left) > most:
			var at_sentence: int = 0
			var at_word: int = 0
			var at: int = left.find(" ")
			while at > 0 and _rows_of(left.left(at)) <= most:
				at_word = at
				if left[at - 1] == ".":
					at_sentence = at
				at = left.find(" ", at + 1)
			var cut: int = at_sentence if at_sentence > 0 else at_word
			if cut == 0:
				break
			out.append(left.left(cut))
			left = left.substr(cut + 1)
		out.append(left)
	return out


func _rows_of(line: String) -> int:
	var font: Font = firm() if whose == "" else Pen.hand(whose)
	var letters: int = LETTERS if whose == "" else HAND
	return maxi(1, roundi(font.get_multiline_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, _shown.size.x - 6.0, letters, -1, TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND).y / font.get_height(letters)))


## It stands right under what is said.
func _lay_foot() -> void:
	if _foot.text != "":
		var rows: int = 0
		for line: String in _text.split("\n"):
			rows += _rows_of(line)
		_foot.position = Vector2(_shown.position.x, _shown.position.y + ROW * float(rows))


func _begin_page() -> void:
	_line = 0
	_written = 0.0
	_syllables = 0
	_breath = 0.0
	_writing = _page < _pages.size()
	_put(_pages[_page] if _writing else [], 0)
	_shown.visible_characters = 0
	_show_go_on()
	if not _writing:
		all_said.emit()


func is_writing() -> bool:
	return _writing


## Something is still to be read, or to be written out.
func has_more() -> bool:
	return _writing or _page < _pages.size() - 1


func has_next_page() -> bool:
	return _page < _pages.size() - 1


## The first press shows the rest of what he says, the next one what comes after it.
func go_further() -> void:
	if _writing:
		_end_page()
	elif has_next_page():
		_page += 1
		_begin_page()


func _end_page() -> void:
	_writing = false
	_put(_pages[_page], _pages[_page].size() - 1)
	_show_go_on()
	page_done.emit()
	if not has_next_page():
		all_said.emit()


func _show_go_on() -> void:
	if _go_on != null:
		_go_on.visible = has_more()


func _process(delta: float) -> void:
	if not _writing or not is_visible_in_tree():
		return
	if _breath > 0.0:
		_breath -= delta * pace
		return
	_written += delta * PER_SECOND * pace
	var text: String = _text
	var at: int = mini(int(_written), text.length())
	var before: int = _shown.visible_characters
	var stop: int = text.find("\n", maxi(before, 0))
	if stop >= 0 and at > stop:
		at = stop + 1
		_written = float(at)
		_breath = BETWEEN
		_line += 1
		_put(_pages[_page], _line)
	_shown.visible_characters = at
	if at >= text.length():
		_end_page()
		return
	@warning_ignore("integer_division")
	var due: int = at / PER_SYLLABLE
	if due > _syllables:
		_syllables = due
		if text[at] != " ":
			spoke.emit()


func _gui_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT and has_more():
		accept_event()
		go_further()


func shown_text() -> String:
	return _text


## The line that stands last the whole time, or "".
func foot_text() -> String:
	return _foot.text


func _draw() -> void:
	var top: PackedVector2Array = Pen.torn(Vector2(0, 4), Vector2(size.x, 7), 2.4, 41)
	var outline: PackedVector2Array = top.duplicate()
	outline.append_array(PackedVector2Array([Vector2(size.x - 1.0, size.y - 5.0), Vector2(size.x * 0.4, size.y - 3.0), Vector2(2, size.y - 6.0)]))
	var shade: PackedVector2Array = outline.duplicate()
	for i: int in shade.size():
		shade[i] += Vector2(5, 6)
	draw_colored_polygon(shade, Paper.SHADOW)
	draw_colored_polygon(outline, Paper.PAPER)
	draw_polyline(top, Paper.PAPER_LIGHT, 3.0)
	outline.append(outline[0])
	draw_polyline(outline, Paper.PENCIL, 1.0, true)
	var who: String = _speaker if _speaker != "" else _name
	Pen.write(self, Vector2(28, 43), who, 34, Pen.INK_BLACK, "pen")
	var x: float = 28.0 + Pen.width_of(who, 34, "pen") + 14.0
	if _speaker == "":
		# A long name of a place is written smaller where there is little room, and on two lines when that is not enough.
		var letters: int = 28
		var room: float = (_down.position.x if _down != null else size.x) - 12.0 - x
		while letters > 24 and Pen.width_of(_place, letters) > room:
			letters -= 1
		var place: PackedStringArray = Pen.broken(_place, letters, room) if room > 0.0 else PackedStringArray([_place])
		for i: int in place.size():
			Pen.write(self, Vector2(x, 43.0 if place.size() == 1 else 32.0 + 25.0 * float(i)), place[i], letters, Color("45413a"))
	if _you != "":
		var narrow: bool = size.x <= NARROW
		var lines: PackedStringArray = own_lines()
		if narrow:
			for i: int in lines.size():
				Pen.write(self, Vector2(30.0, 84.0 + OWN_ROW * float(i)), lines[i], OWN, Pen.INK_BLUE)
		else:
			# Two lines are written a little closer, the first one clear of the torn edge.
			for i: int in lines.size():
				Pen.write(self, Vector2(_own_end() - Pen.width_of(lines[i], OWN), 43.0 if lines.size() == 1 else 37.0 + 27.0 * float(i)), lines[i], OWN, Pen.INK_BLUE)
