class_name SickListWindow
extends Panel
## The list of patients on the reception computer that night: Patients, the program with everybody's page in it, open on its list. The names turn into something
## nobody can read, one row at a time from the top, until it has come to Hedlund, Tomas. There it stops.
##
## It is a picture of what has already happened. How long somebody looks at it changes nothing. Afterwards, when the records are back, it is the whole list.
## The names are in data/night_words.json, under "sick_list", and the short text that lies behind it is in data/care_talk_c2.json.

## Somebody has watched long enough to see what happens to the names: TELLS of them have turned. Said once. The list goes on to Hedlund, Tomas.
signal looked

const WORDS := "res://data/night_words.json"
const SLOT := "sick"
const GREEN := Color("3f5b45")
const PAPER := Color("fbfaf6")
const INK := Color("1b1a18")
const QUIET := Color("3b3933")
const LINE := Color("a19c90")
const WIDE := 730.0
const TOP := 140.0                    ## where the list begins, under the program's name and what is listed
const FOOT := 40.0
const ALREADY := 9                    ## rows that are gone when somebody first looks
const TELLS := 3                      ## rows that turn before their eyes until they have seen what it is
const TURNS := 0.25                   ## seconds from the first letter in a row to the last
const LETTERS := "¤§þðæ×÷¬¦±µ¶"
const NOTE_SIZE := Vector2(550, 196)
const TODAY := 1 << 30                ## the records as they were last, and not from a copy
const A_YEAR := 364                   ## days between two check-ups: the same day of the week

var rows: Array = []                  ## [name, born, last visit]
var _copied: int = TODAY              ## the day of the copy that the whole list has come back from
var last: int = 0                     ## the row it stops at
var _pc: PcScreen
var _words: Dictionary = {}
var _list: List
var _foot: Label
var _behind: Panel
var _task: Button
var _is_turned: bool = true
var _at: int = ALREADY                ## the row that turns next
var _waits: float = 0.0               ## seconds until it does
var _part: float = 0.0                ## how much of it has turned, 0 to 1
var _has_said: bool = false


static func attach(screen: PcScreen) -> SickListWindow:
	var window := SickListWindow.new()
	window._setup(screen)
	return window


func detach() -> void:
	_pc.drop_task(SLOT)
	_pc.show_task("patients", true)
	_behind.queue_free()
	queue_free()


## `is_turned` false is the whole list, that can be read and scrolled. With `seen` it has come to Hedlund, Tomas before, and nothing moves.
## `copied` is the day of the copy the whole list has come back from: nobody has been there after that. `care` is firm.care from the state.
func show_list(is_turned: bool, seen: bool, copied: int = TODAY, care: Dictionary = {}) -> void:
	var is_news: bool = is_turned != _is_turned or copied != _copied
	_is_turned = is_turned
	_copied = copied
	rows = rows_at(_words["rows"], copied, known_visits(_words, care))
	_foot.text = foot_at(str(_words["foot"]), rows.size(), copied)
	if is_news and is_turned:
		_at = ALREADY
		_part = 0.0
		_waits = wait_of(_at)
		_has_said = false
	if is_turned and seen:
		_at = last + 1
		_part = 0.0
		_has_said = true
	if is_news:
		_list.first = 0
	if not is_turned or _at > last:
		set_process(false)
	# The other button called Patients belongs to the same program.
	_pc.show_task("patients", false)
	_behind.visible = is_turned and visible
	_tell()
	if is_news and visible:
		_take_keys()


## It goes on only while somebody sits there.
func set_running(on: bool) -> void:
	set_process(on and _is_turned and _at <= last)


func open() -> void:
	visible = true
	_behind.visible = _is_turned
	_behind.move_to_front()
	move_to_front()
	_take_keys()
	_paint_task()


func close() -> void:
	visible = false
	_behind.visible = false
	_paint_task()


## The list as a copy from this day has it. Whoever has been there since then has the check-up before that instead, and `known` has those whose
## visits are written somewhere else as well: name -> days as they stand in the list, the latest first.
static func rows_at(all: Array, copied: int, known: Dictionary = {}) -> Array:
	return all.map(func(row: Array) -> Array:
		var day: int = day_of(str(row[2]))
		if day <= copied:
			return row
		for visit: String in known.get(row[0], []):
			if day_of(visit) <= copied:
				return [row[0], row[1], visit]
		while day > copied:
			day -= A_YEAR
		return [row[0], row[1], date_text(day)])


## Elin Norrby's page tells of two visits, one before each of the copies that can be tried. The list says the same.
static func known_visits(words: Dictionary, care: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	for who: String in words["old_visit"]:
		out[who] = [str(words["old_visit"][who])]
	var hers: String = str(CopyWork.facts()["patients"]["name"])
	if not care.is_empty() and out.has(hers):
		(out[hers] as Array).push_front(date_text(CopyWork.last_visit(care)))
	return out


## "29 November 2006"
static func date_text(day: int) -> String:
	return "%s %d" % [GameDate.short_text(day), int(GameDate.of(day)["year"])]


## The game day of "29 November 2006". It is below 0 before the game begins.
static func day_of(text: String) -> int:
	var parts: PackedStringArray = text.split(" ")
	return GameDate.day_of(parts[2].to_int(), GameDate.MONTHS.find(parts[1]) + 1, parts[0].to_int())


## There were fewer patients in 2006.
static func foot_at(text: String, many: int, copied: int) -> String:
	var records: Dictionary = CopyWork.facts()["records"]
	return text.format({"n": many, "all": SchoolWork.kr(int(records["patients_old" if copied <= CopyWork.old_day() else "patients"]))})


## What is left of a text on this row: as long as it was, with its spaces and commas. The same text always gives the same.
static func turned(text: String, row: int) -> String:
	var out: String = ""
	var start: int = text.hash() % 9973 + row * 31
	for i: int in text.length():
		out += text[i] if text[i] in [" ", ","] else LETTERS[(start + i * i * 7 + i * 5) % LETTERS.length()]
	return out


## Seconds before this row turns: 0.7 to 1.3, and not the same for two that follow each other.
static func wait_of(row: int) -> float:
	return 0.7 + float((row * 37 + 11) % 61) / 100.0


# ---------------------------------------------------------------------------

## The whole list is scrolled with the arrows as well. Nobody types in the other one, and what is typed does not end up behind it.
func _take_keys() -> void:
	if not _is_turned:
		_list.grab_focus()
		return
	var focused: Control = get_viewport().gui_get_focus_owner()
	if focused != null:
		focused.release_focus()


func _setup(screen: PcScreen) -> void:
	_pc = screen
	_words = (JSON.parse_string(FileAccess.get_file_as_string(WORDS)) as Dictionary)["sick_list"]
	rows = _words["rows"]
	last = rows.find_custom(func(row: Array) -> bool: return str(row[0]) == str(_words["last"]))
	_waits = wait_of(_at)
	_build_behind()
	add_theme_stylebox_override("panel", screen._raised(PcScreen.FRAME))
	position = Vector2(PcScreen.EDGE, PcScreen.EDGE)
	size = Vector2(minf(WIDE, screen.size.x - PcScreen.EDGE * 2.0), screen.size.y - PcScreen.TASKBAR - PcScreen.EDGE * 2.0)
	screen.add_child(self)
	_title_bar(self, str(_words["title"]), str(_words["close"]))
	var mark := PatientWindow.Mark.new()
	mark.position = Vector2(20, 60)
	add_child(mark)
	add_child(screen._label(str(_words["make"]), screen._ui_bold, 22, GREEN, Vector2(76, 53)))
	add_child(screen._label(str(_words["maker"]), screen._ui_font, 16, QUIET, Vector2(76, 81)))
	add_child(screen._label(str(_words["head"]), screen._ui_bold, 20, INK, Vector2(20, 108)))
	_list = List.new()
	_list.font = screen._ui_font
	_list.bold = screen._ui_bold
	_list.heads = _words["columns"]
	_list.position = Vector2(12, TOP)
	_list.size = Vector2(size.x - 24.0, size.y - TOP - FOOT)
	add_child(_list)
	_foot = screen._label(foot_at(str(_words["foot"]), rows.size(), TODAY), screen._ui_font, 20, INK, Vector2(20, size.y - 35.0))
	add_child(_foot)
	_task = screen._button(str(_words["title"]), Rect2())
	_task.pressed.connect(func() -> void:
		if visible and screen.is_in_front(self):
			close()
		else:
			open())
	screen.hang_task(SLOT, _task, 150.0)
	_paint_task()
	set_process(false)
	_tell()


func _title_bar(on: Panel, title: String, shut: String) -> void:
	var bar := ColorRect.new()
	bar.color = PcScreen.TITLE if on == self else PcScreen.TITLE_IDLE
	bar.position = Vector2(6, 6)
	bar.size = Vector2(on.size.x - 12.0, 38)
	on.add_child(bar)
	bar.add_child(_pc._label(title, _pc._ui_bold, 22, Color.WHITE, Vector2(10, 5)))
	if shut != "":
		var button: Button = _pc._button(shut, Rect2(bar.size.x - 101.0, 3, 98, 32))
		button.pressed.connect(close)
		bar.add_child(button)


## A text file, as anybody writes one. It lies to the right, where it shows past the edge of the list.
func _build_behind() -> void:
	var page: Dictionary = Care.words()["pages"]["locked"]
	_behind = Panel.new()
	_behind.add_theme_stylebox_override("panel", _pc._raised(PcScreen.FRAME))
	_behind.size = Vector2(minf(NOTE_SIZE.x, _pc.size.x - PcScreen.EDGE * 2.0), NOTE_SIZE.y)
	_behind.position = Vector2(_pc.size.x - _behind.size.x - PcScreen.EDGE, 92)
	_pc.add_child(_behind)
	_title_bar(_behind, "", "")
	# What is under the list cannot be read, so everything stands past its edge.
	var from: float = maxf(16.0, PcScreen.EDGE + WIDE + 14.0 - _behind.position.x)
	_behind.add_child(_pc._label(str(_words["file"]).format({"title": page["title"]}), _pc._ui_bold, 20, Color.WHITE, Vector2(from, 12)))
	var paper := ColorRect.new()
	paper.color = PcScreen.FIELD
	paper.position = Vector2(6, 48)
	paper.size = _behind.size - Vector2(12, 54)
	_behind.add_child(paper)
	var text: Label = _pc._label("\n".join(PackedStringArray(page["lines"] as Array)), _pc._mono_font, 20, INK, Vector2(from, 60))
	text.size = Vector2(_behind.size.x - from - 16.0, _behind.size.y - 74.0)
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_behind.add_child(text)


func _paint_task() -> void:
	_task.add_theme_stylebox_override("normal", _pc._sunken(PcScreen.FRAME_LIGHT, PcScreen.FRAME_DARK) if visible else _pc._raised(PcScreen.FRAME))
	_task.add_theme_font_override("font", _pc._ui_bold if visible else _pc._ui_font)


func _process(delta: float) -> void:
	if _waits > 0.0:
		_waits -= delta
		return
	_part += delta / TURNS
	if _part >= 1.0:
		_part = 0.0
		_at += 1
		_waits = wait_of(_at)
	_tell()
	if _at > last:
		set_process(false)
	if not _has_said and _at >= mini(ALREADY + TELLS, last + 1):
		_has_said = true
		looked.emit()


func _tell() -> void:
	var shown: Array = []
	for i: int in rows.size():
		var row: Array = rows[i]
		if not _is_turned or i > _at or (i == _at and _part <= 0.0):
			shown.append(row)
		elif i < _at:
			shown.append(row.map(func(text: String) -> String: return turned(text, i)))
		else:
			shown.append(_half(row, i))
	_list.show_rows(shown, not _is_turned)


## The row that is turning, from the left: the name first, and then what stands after it.
func _half(row: Array, index: int) -> Array:
	var all: int = 0
	for text: String in row:
		all += text.length()
	var left: int = roundi(float(all) * _part)
	var out: Array = []
	for text: String in row:
		var many: int = clampi(left, 0, text.length())
		out.append(turned(text, index).left(many) + text.substr(many))
		left -= text.length()
	return out


## The rows, and the bar beside them when they can be scrolled.
class List:
	extends Control

	const ROW := 28.0
	const HEAD := 30.0
	const BAR := 20.0
	const COLUMNS: PackedFloat32Array = [0.02, 0.43, 0.71]
	var font: Font
	var bold: Font
	var heads: Array = []
	var first: int = 0                ## the row at the top
	var _rows: Array = []
	var _can_scroll: bool = false
	var _pulls: bool = false

	func show_rows(rows: Array, can_scroll: bool) -> void:
		_rows = rows
		_can_scroll = can_scroll
		focus_mode = Control.FOCUS_ALL if can_scroll else Control.FOCUS_NONE
		_go(first)
		queue_redraw()

	func room() -> int:
		return floori((size.y - HEAD - 4.0) / ROW)

	func _go(to: int) -> void:
		var there: int = clampi(to, 0, maxi(0, _rows.size() - room())) if _can_scroll else 0
		if there != first:
			first = there
			queue_redraw()

	func _gui_input(event: InputEvent) -> void:
		if not _can_scroll:
			return
		var click := event as InputEventMouseButton
		if click != null and click.button_index == MOUSE_BUTTON_LEFT:
			_pulls = click.pressed and click.position.x > size.x - BAR - 4.0
			if _pulls:
				_pull(click.position.y)
			accept_event()
			return
		if event is InputEventMouseMotion and _pulls:
			_pull((event as InputEventMouseMotion).position.y)
			return
		var by: int = 0
		if click != null and click.pressed:
			by = {MOUSE_BUTTON_WHEEL_UP: -3, MOUSE_BUTTON_WHEEL_DOWN: 3}.get(click.button_index, 0)
		elif event is InputEventKey and event.is_pressed():
			by = {KEY_UP: -1, KEY_DOWN: 1, KEY_PAGEUP: -room(), KEY_PAGEDOWN: room(), KEY_HOME: -_rows.size(), KEY_END: _rows.size()}.get((event as InputEventKey).keycode, 0)
		if by != 0:
			_go(first + by)
			accept_event()

	## The handle's middle is put where the mouse is.
	func _pull(y: float) -> void:
		var high: float = size.y - HEAD - 4.0
		var handle: float = _handle(high)
		_go(roundi((y - HEAD - 2.0 - handle * 0.5) / maxf(high - handle, 1.0) * float(_rows.size() - room())))

	func _handle(high: float) -> float:
		return maxf(36.0, high * float(room()) / float(maxi(_rows.size(), 1)))

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), PAPER)
		draw_rect(Rect2(0, 0, size.x, HEAD), PcScreen.FRAME)
		draw_line(Vector2(0, HEAD), Vector2(size.x, HEAD), LINE, 1.0)
		for i: int in heads.size():
			draw_string(bold, Vector2(COLUMNS[i] * size.x, 22), str(heads[i]), HORIZONTAL_ALIGNMENT_LEFT, -1, 20, INK)
		for i: int in mini(room(), _rows.size() - first):
			var y: float = HEAD + 2.0 + ROW * float(i)
			if (first + i) % 2 == 1:
				draw_rect(Rect2(2, y, size.x - 4.0, ROW), Color("eef1ee"))
			for part: int in 3:
				draw_string(font, Vector2(COLUMNS[part] * size.x, y + 21.0), str(_rows[first + i][part]), HORIZONTAL_ALIGNMENT_LEFT, -1, 20, INK)
		if _can_scroll and _rows.size() > room():
			var high: float = size.y - HEAD - 4.0
			var handle: float = _handle(high)
			draw_rect(Rect2(size.x - BAR - 2.0, HEAD + 2.0, BAR, high), PcScreen.SCROLL_TRACK)
			var at: float = (high - handle) * float(first) / float(_rows.size() - room())
			draw_rect(Rect2(size.x - BAR - 2.0, HEAD + 2.0 + at, BAR, handle), PcScreen.FRAME_LIGHT)
			draw_rect(Rect2(size.x - BAR - 2.0, HEAD + 2.0 + at, BAR, handle), PcScreen.FRAME_DARK, false, 1.0)
		draw_rect(Rect2(Vector2.ZERO, size), PcScreen.FRAME_DARK, false, 2.0)
