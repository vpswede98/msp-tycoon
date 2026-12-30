class_name CareWindow
extends Panel
## Copies on the reception computer: a small program from 2006 that copies the patient records to one or more places. A list of the places, and
## under it the one that is chosen, with what it costs, how much room it takes, the nights that lie there and what can be done with it.
##
## It asks through signals and shows what it is told. attach() puts it on a PC's screen, with Patients (PatientWindow) beside it and a button for
## each on the task bar. The words are in data/copies.json, and what each place is called in data/care_talk.json.

## to: "disk1", "disk2", "viktor", "k_treat" or a machine's id.
signal set_requested(to: String, keeps: int)
signal stop_requested(id: int)
signal now_requested(id: int)
## 0 is the disk from the drawer as it was.
signal back_requested(id: int)
## All the records, from this copy and as they were on this day: only on the night they are gone.
signal restore_requested(copy_id: int, night: int)
## The way the last copy or page took, to show in the room.
signal why_requested(result: Dictionary)

const PatientWindow := preload("res://ui/pc_screen/patient_window.gd")
const RESTORE := "restore"
const LOCKED_NOTE := "locked_files"
const INK := Color("1b1a18")
const QUIET := Color("3b3933")
const BAD := Color("8a1a0e")
const GOOD := Color("17481f")
const PAPER := Color("fbfaf6")
const HEAD := Color("d6d2c8")
const LINE := Color("a19c90")
const SELECTED := Color("2f5fa3")
const BRICK := Color("8c3b2a")        ## the maker's colour
const KINDS: PackedStringArray = ["viktor", "disk1", "disk2", "copy_treat", "copy_one", "copy_many"]
const ROW := 42.0
const HEAD_ROW := 30.0
const TABLE_TOP := 116.0
const COLUMNS: PackedFloat32Array = [0.03, 0.475, 0.565, 0.685]  ## where each begins, of the table's width
const BUTTONS := 268.0                ## the column of buttons on the right
const BUSY := 1.1                     ## seconds a copy or a page takes on the screen
const DOUBLE_CLICK := 450             ## ms: a second click this soon is the same one

var patients: PatientWindow

var _pc: PcScreen
var _words: Dictionary = {}
var _gone_words: Dictionary = {}      ## for the night the records are gone, from data/night_words.json
var _night: int = -1                  ## the day that is picked then, of the ones in the chosen place
var _what: Label
var _names: Dictionary = {}           ## kind -> {"name", "about"}
var _care: Dictionary = {}
var _today: int = 0
var _chosen: String = "viktor"
var _table: Table
var _group: Panel
var _group_name: Label
var _lines: RichTextLabel
var _strip: Nights
var _bar: Working
var _message: Label
var _buttons: Dictionary[String, Button] = {}
var _tasks: Dictionary[String, Button] = {}
var _asked: String = ""               ## what the host was asked last: "set", "now", "back", "stop"
var _asked_night: int = -1            ## and from which day, when it was all the records
var _way: Dictionary = {}             ## the trace that Why shows
var _put_back: bool = false           ## the page from the chosen place has just come
var _stopping: bool = false           ## it has asked whether to stop
var _turn: int = 0
var _pressed_at: int = -DOUBLE_CLICK


## Give a PC these two programs. Both are closed.
static func attach(screen: PcScreen) -> CareWindow:
	var window := CareWindow.new()
	window._setup(screen)
	return window


func _setup(screen: PcScreen) -> void:
	_pc = screen
	_words = CopyWork.facts()["window"]
	_gone_words = OutWork.read_file("res://data/night_words.json")["restore"]
	_names = Care.words()["copies"]
	var room := Rect2(PcScreen.EDGE, PcScreen.EDGE, screen.size.x - PcScreen.EDGE * 2.0, screen.size.y - PcScreen.TASKBAR - PcScreen.EDGE * 2.0)
	add_theme_stylebox_override("panel", screen._raised(PcScreen.FRAME))
	position = room.position
	size = room.size
	visible = false
	screen.add_child(self)
	_build()
	patients = PatientWindow.new()
	screen.add_child(patients)
	patients.setup(screen, room)
	patients.closed.connect(_paint_tasks)
	for key: String in ["copies", "patients"]:
		var task: Button = screen._button(str(_words["title"] if key == "copies" else CopyWork.facts()["patients"]["title"]), Rect2())
		task.pressed.connect(_on_task.bind(key))
		screen.hang_task(key, task, 170.0)
		_tasks[key] = task
	_paint_tasks()


## Take both programs off the screen again.
func detach() -> void:
	for key: String in _tasks:
		_pc.drop_task(key)
	_tasks.clear()
	patients.queue_free()
	queue_free()


# ---------------------------------------------------------------------------
# What the game tells it

## `care` is firm.care from the state.
func show_state(care: Dictionary, today: int) -> void:
	if not _care.is_empty() and not _bar.is_running() and (today != _today or _gets_there(care) != _gets_there(_care)):
		# What was said last is about how things were.
		_forget()
	_care = care
	_today = today
	if not is_gone(care):
		_night = -1
	patients.show_state(care, today)
	_fill()


## The records are gone from this computer, and everything is about getting them back.
static func is_gone(care: Dictionary) -> bool:
	var night: Dictionary = care.get("night", {})
	return str(night.get("state", "")) != "" and str(night.get("records", "")) == NightGuest.LOST


## The reality note that goes with it. The one about locked files would tell what the night is about, so it waits until nothing gets any further.
static func note_of(care: Dictionary) -> String:
	return LOCKED_NOTE if str((care.get("night", {}) as Dictionary).get("state", "")) in [NightGuest.HELD, NightGuest.CLEAN, NightGuest.OVER, NightGuest.DAWN] else "copies"


## What there is to choose from in this place that night: [{"copy_id", "kind", "night"}], the oldest first. The disk from the drawer counts as Viktor's.
func _nights_of(kind: String) -> Array:
	if not is_gone(_care):
		return []
	var out: Array = (_care["night"].get("nights", []) as Array).filter(func(one: Dictionary) -> bool: return str(one["kind"]) == kind or (kind == "viktor" and str(one["kind"]) == "old"))
	out.sort_custom(func(one: Dictionary, other: Dictionary) -> bool: return int(one["night"]) < int(other["night"]))
	return out


func _picked_night() -> Dictionary:
	for one: Dictionary in _nights_of(_chosen):
		if int(one["night"]) == _night:
			return one
	return {}


func _gets_there(care: Dictionary) -> bool:
	return bool(care["copy_ways"][_chosen].get("ok", false))


func _forget() -> void:
	_way = {}
	_put_back = false
	_stopping = false
	_say("", INK)


## The host's answer to what was asked last.
func show_result(reply: Dictionary) -> void:
	_turn += 1
	var turn: int = _turn
	var asked: String = _asked
	_asked = ""
	_way = {}
	_put_back = false
	if bool(reply["ok"]) and asked in ["now", "back", RESTORE]:
		_say(str(_gone_words["busy"]) if asked == RESTORE else str(_words[asked + "_busy"]), QUIET)
		_bar.run(BUSY)
		_fill_buttons()
		await get_tree().create_timer(BUSY).timeout
		if turn != _turn or not is_inside_tree():
			return
	_bar.stop()
	if not bool(reply["ok"]):
		_say(str(reply["text"]), BAD)
		_way = reply.get("connect", {})
	elif asked == RESTORE:
		_say(str(_gone_words["done"]).format({"date": written_date(_asked_night, _today)}), GOOD)
	elif asked == "set":
		_say(str(_words["set_done"]), GOOD)
	elif asked == "stop":
		_say(str(_words["stop_done"]), GOOD)
	elif asked == "now" and int(reply["patients"]) > 0:
		_say(str(_names["now_done"]).format({"count": number(int(reply["patients"]))}), GOOD)
	elif asked == "back" and (int(reply["night"]) >= 0 or bool(reply["old"])):
		_say(str(_names["put_back_done"]).format({"night": date_of(int(reply["night"]), _today)}), GOOD)
		_put_back = true
		patients.put_back(int(reply["night"]), bool(reply["old"]), _name_of(_chosen))
	elif asked in ["now", "back"]:
		# The lines above say already why it does not get there.
		var known: bool = str(_care["copy_ways"][_chosen].get("text", "")) == str(reply["text"])
		_say(str(_words[asked + "_failed"]) if known else "%s %s" % [_words[asked + "_failed"], reply["text"]], BAD)
		_way = reply["connect"]
	_fill_buttons()


func open(kind: String = "") -> void:
	if kind != "" and kind != _chosen:
		_chosen = kind
		_night = -1
		_forget()
	patients.visible = false
	visible = true
	move_to_front()
	var focused: Control = get_viewport().gui_get_focus_owner()
	if focused != null:
		focused.release_focus()
	_fill()
	_paint_tasks()


func close() -> void:
	visible = false
	_stopping = false
	_paint_tasks()


## "1 914"
static func number(value: int) -> String:
	@warning_ignore("integer_division")
	return str(value) if value < 1000 else "%d %03d" % [value / 1000, value % 1000]


## The same, and today is written as any other day.
static func written_date(day: int, today: int) -> String:
	return date_of(day, today) if day != today else str(GameDate.of(day)["text"])


## "today", "Monday 8 September", or with its year for a day long ago.
static func date_of(day: int, today: int) -> String:
	if day == today:
		return str(CopyWork.facts()["window"]["today"])
	var date: Dictionary = GameDate.of(day)
	return str(date["text"]) if int(date["year"]) == int(GameDate.of(today)["year"]) else "%s %d" % [GameDate.short_text(day), int(date["year"])]


# ---------------------------------------------------------------------------
# Building

func _build() -> void:
	var w: float = size.x
	var bar := ColorRect.new()
	bar.color = PcScreen.TITLE
	bar.position = Vector2(6, 6)
	bar.size = Vector2(w - 12.0, 38)
	add_child(bar)
	bar.add_child(_pc._label(str(_words["title"]), _pc._ui_bold, 22, Color.WHITE, Vector2(10, 5)))
	var shut: Button = _pc._button("Close", Rect2(bar.size.x - 101.0, 3, 98, 32))
	shut.pressed.connect(func() -> void:
		_pc._on_any_click()
		close())
	bar.add_child(shut)
	var note: Button = _pc._button("Reality note", Rect2(bar.size.x - 257.0, 3, 148, 32))
	note.add_theme_font_size_override("font_size", 18)
	note.pressed.connect(func() -> void: _pc._on_note(note_of(_care)))
	bar.add_child(note)

	var mark := Mark.new()
	mark.position = Vector2(20, 56)
	add_child(mark)
	add_child(_pc._label(str(_words["make"]), _pc._ui_bold, 22, BRICK, Vector2(76, 53)))
	add_child(_pc._label(str(_words["maker"]), _pc._ui_font, 16, QUIET, Vector2(76, 81)))
	_what = _pc._label("", _pc._ui_font, 18, INK, Vector2(w * 0.4, 56))
	_what.size = Vector2(w * 0.6 - 20.0, 50)
	_what.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	add_child(_what)
	_tell_what()

	_table = Table.new()
	_table.position = Vector2(14, TABLE_TOP)
	_table.size = Vector2(w - 28.0, HEAD_ROW + ROW * float(KINDS.size()) + 4.0)
	_table.font = _pc._ui_font
	_table.bold = _pc._ui_bold
	_table.heads = _words["cols"]
	_table.picked.connect(_on_row)
	add_child(_table)

	var top: float = TABLE_TOP + _table.size.y + 26.0
	_group = Panel.new()
	var edge := StyleBoxFlat.new()
	edge.draw_center = false
	edge.border_color = LINE
	edge.set_border_width_all(1)
	_group.add_theme_stylebox_override("panel", edge)
	_group.position = Vector2(14, top)
	_group.size = Vector2(w - 28.0, size.y - top - 14.0)
	add_child(_group)
	_group_name = _pc._label("", _pc._ui_bold, 20, INK, Vector2(16, -14))
	var behind := StyleBoxFlat.new()
	behind.bg_color = PcScreen.FRAME
	behind.content_margin_left = 6
	behind.content_margin_right = 6
	_group_name.add_theme_stylebox_override("normal", behind)
	_group.add_child(_group_name)
	var wide: float = _group.size.x - BUTTONS - 60.0
	_lines = RichTextLabel.new()
	_lines.position = Vector2(20, 24)
	_lines.size = Vector2(wide, _group.size.y - 220.0)
	_lines.scroll_active = false
	_lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lines.add_theme_font_override("normal_font", _pc._ui_font)
	_lines.add_theme_font_override("bold_font", _pc._ui_bold)
	_lines.add_theme_font_size_override("normal_font_size", 20)
	_lines.add_theme_font_size_override("bold_font_size", 20)
	_lines.add_theme_color_override("default_color", INK)
	_lines.add_theme_constant_override("line_separation", 5)
	_group.add_child(_lines)
	_strip = Nights.new()
	_strip.font = _pc._ui_font
	_strip.picked.connect(_on_night)
	_strip.position = Vector2(20, _group.size.y - 192.0)
	_strip.size = Vector2(wide, 84)
	_group.add_child(_strip)
	_bar = Working.new()
	_bar.position = Vector2(20, _group.size.y - 90.0)
	_bar.size = Vector2(320, 22)
	_group.add_child(_bar)
	_message = _pc._label("", _pc._ui_font, 20, INK, Vector2(20, _group.size.y - 64.0))
	_message.size = Vector2(wide, 54)
	_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_group.add_child(_message)
	for key: String in ["set", RESTORE, "now", "back", "open_page", "why", "stop", "stop_yes", "stop_no"]:
		var button: Button = _pc._button(str(_gone_words[key] if key == RESTORE else _words[key]), Rect2(_group.size.x - BUTTONS - 16.0, 0, BUTTONS, 44))
		button.add_theme_stylebox_override("disabled", _off_style())
		button.add_theme_color_override("font_disabled_color", Color("77736a"))
		button.pressed.connect(_on_button.bind(key))
		_group.add_child(button)
		_buttons[key] = button


## A button that cannot be pressed lies flat.
static func _off_style() -> StyleBoxFlat:
	var out := StyleBoxFlat.new()
	out.bg_color = PcScreen.FRAME
	out.border_color = LINE
	out.set_border_width_all(1)
	return out


# ---------------------------------------------------------------------------
# Filling

func _tell_what() -> void:
	_what.text = str(_gone_words["gone"]) if is_gone(_care) else "%s\n%s" % [_words["what"], records_line(_care.get("night", {}))]


## What is copied from here. How large the records from 2006 are is not said.
static func records_line(night: Dictionary) -> String:
	var facts: Dictionary = CopyWork.facts()
	return str(facts["window"]["records_old" if CopyWork.is_from_old(night) else "records"]).format({"patients": number(CopyWork.patients(night)), "size": CopyWork.gb(float(facts["records"]["size"]))})


func _fill() -> void:
	if _care.is_empty() or not visible:
		return
	_tell_what()
	# With one day there is nothing to pick.
	var nights: Array = _nights_of(_chosen)
	if nights.size() == 1:
		_night = int(nights[0]["night"])
	var rows: Array = []
	for kind: String in KINDS:
		var way: Dictionary = _care["copy_ways"][kind]
		var used: bool = int(way["id"]) >= 0
		var last: String = _words["off"]
		var bad: bool = false
		if used:
			bad = str(way["missed"]) != "" or str(way["why_never"]) != ""
			last = date_of(int(way["last"]), _today) if int(way["last"]) >= 0 else str(_words["none"])
		elif kind == "viktor" and int(_care["old_page"]) >= 0 and not _old_is_gone():
			last = date_of(CopyWork.old_day(), _today)
		rows.append({"name": _name_of(kind), "at": way["at"], "keeps": _keeps(kind), "last": last, "used": used, "bad": bad})
	_table.show_rows(rows, KINDS.find(_chosen))
	_fill_group()
	_place_below()
	_fill_buttons()


func _name_of(kind: String) -> String:
	return str(_names[kind]["name"])


func _keeps(kind: String) -> String:
	var nights: int = int(_care["copy_ways"][kind]["keeps"])
	if nights == 1:
		return _words["keeps_one"]
	return str(_words["keeps_days" if kind.begins_with("disk") else "keeps"]).format({"n": nights})


func _old_is_gone() -> bool:
	return (_care["said"] as Array).has(CopyWork.GONE)


## The disk from the drawer is on the desk.
func _has_disk() -> bool:
	return int(_care["old_page"]) >= 0 or (_care["said"] as Array).has("birgitta/copy/disk")


## Why this place cannot be used yet, or "".
func _not_ready(kind: String) -> String:
	var way: Dictionary = _care["copy_ways"][kind]
	match kind:
		"viktor":
			return "" if _has_disk() else str(_words["drawer"])
		"disk1", "disk2":
			return "" if str(way["order"]) in ["arrived", "placed"] else str(_words["order_" + str(way["order"])])
		"copy_one", "copy_many":
			if str(way["to"]) == "":
				return str(_words["machine_none"]).format({"disk": way["disk"]})
	if float(way["needs"]) > float(way["room"]):
		return str(_words["room_small"]).format({"need": CopyWork.gb(float(way["needs"])), "room": CopyWork.gb(float(way["room"])), "disk": way["disk"]})
	return ""


func _fill_group() -> void:
	var way: Dictionary = _care["copy_ways"][_chosen]
	_group_name.text = _name_of(_chosen)
	_group_name.reset_size()
	_lines.clear()
	_line(str(_names[_chosen]["about"]).format({"at": way["at"], "disk": way["disk"]}))
	var used: bool = int(way["id"]) >= 0
	if is_gone(_care):
		_fill_gone(way)
		return
	if not used:
		var why: String = _not_ready(_chosen)
		if int(way["price"]) > 0:
			_line(str(_words["cost_buy"]).format({"price": number(int(way["price"]))}))
		elif int(way["month"]) > 0:
			_line(str(_words["cost_month"]).format(way))
		else:
			_line(str(_words["cost_nothing"]))
		if why != "":
			_line(why, QUIET)
		elif _chosen == "viktor" and int(_care["old_page"]) < 0:
			_line(str(_words["not_tried"]), QUIET)
		elif _chosen == "viktor" and not _old_is_gone():
			for text: Variant in Care.words()["pages"]["viktor_disk"]["lines"]:
				_line(str(text), BAD if str(text).begins_with("Last") else INK)
		else:
			if str(way["order"]) == "arrived":
				_line(str(_words["order_arrived"]))
			_line(str(_words["room_needs"]).format({"need": CopyWork.gb(float(way["needs"])), "room": CopyWork.gb(float(way["room"]))}))
		return
	if not bool(way["ok"]):
		_line(str(_words["no_way"]).format({"why": way["text"]}), BAD)
	elif int(way["port"]) > 0:
		_line(str(_words["goes"]).format(way))
	if str(way["why_never"]) != "" and bool(way["ok"]):
		_line(str(_words["next_never"]).format({"why": way["why_never"]}), BAD)
	elif int(way["next"]) >= 0:
		_line(str(_words["next"]).format({"day": date_of(int(way["next"]), _today), "at": way["at"]}))
	if str(way["missed"]) != "" and str(way["missed"]) != str(way["text"]):
		_line(str(_words["missed"]).format({"why": way["missed"]}), BAD)
	_line(str(_words["room"]).format({"used": CopyWork.gb(float(way["used"])), "room": CopyWork.gb(float(way["room"]))}))
	var one: Dictionary = _copy()
	if int(way["last"]) >= 0:
		if int(one["tried_back"]) >= 0:
			_line(str(_words["tried_today"]) if int(one["tried_back"]) == _today else str(_words["tried"]).format({"day": date_of(int(one["tried_back"]), _today)}))
		else:
			_line(str(_words["not_tried"]), QUIET)
	_strip.show_nights((one["nights"] as Array).filter(func(night: int) -> bool: return night <= int(way["last"])), int(way["keeps"]), str(_words["nights"]))


## The same place on the night the records are gone: which days lie there, and which one is picked. Whether they can be opened is found out by trying.
func _fill_gone(way: Dictionary) -> void:
	var nights: Array = _nights_of(_chosen)
	if nights.is_empty():
		_line(str(_gone_words["no_nights"]))
	else:
		if int(way["id"]) >= 0 and not bool(way.get("ok", true)):
			_line(str(_words["no_way"]).format({"why": way["text"]}), BAD)
		_line(str(_gone_words["pick"]) if _picked_night().is_empty() else str(_gone_words["picked"]).format({"date": written_date(_night, _today)}))
	_strip.show_nights(nights.map(func(one: Dictionary) -> int: return int(one["night"])), maxi(nights.size(), 1), str(_words["nights"]), true, _night)


## The nights come right under the lines, and what the program says last right under them.
func _place_below() -> void:
	var y: float = _lines.position.y + float(_lines.get_content_height()) + 14.0
	_strip.visible = not _nights_of(_chosen).is_empty() if is_gone(_care) else int(_care["copy_ways"][_chosen]["id"]) >= 0
	if _strip.visible:
		_strip.position.y = y
		y += _strip.size.y + 22.0
	_bar.position.y = y + 34.0
	_message.position.y = y


func _line(text: String, colour: Color = INK) -> void:
	_lines.push_color(colour)
	_lines.add_text(text.replace(" GB", "\u00a0GB") + "\n")
	_lines.pop()


func _copy() -> Dictionary:
	for one: Dictionary in _care["copies"]:
		if int(one["id"]) == int(_care["copy_ways"][_chosen]["id"]):
			return one
	return {}


## Only what can be done is there, and what cannot be done yet says why in the lines beside it.
func _fill_buttons() -> void:
	if _care.is_empty():
		return
	var way: Dictionary = _care["copy_ways"][_chosen]
	var used: bool = int(way["id"]) >= 0
	var busy: bool = _bar.is_running()
	var old: bool = _chosen == "viktor" and _has_disk() and not _old_is_gone()
	var shown: Dictionary = {
		"set": not used and not (_chosen == "viktor" and int(_care["old_page"]) < 0),
		"now": used, "back": old or (used and int(way["last"]) >= 0), "open_page": _put_back, "why": not _way.is_empty(), "stop": used,
	}
	if is_gone(_care):
		shown = {RESTORE: not _nights_of(_chosen).is_empty(), "why": not _way.is_empty(), "stop": used}
	if _stopping:
		shown = {"stop_yes": true, "stop_no": true}
	var y: float = 26.0
	for key: String in _buttons:
		var button: Button = _buttons[key]
		button.visible = bool(shown.get(key, false))
		button.disabled = busy or (key == "set" and _not_ready(_chosen) != "") or (key == RESTORE and _picked_night().is_empty())
		if button.visible:
			button.position.y = y
			y += 52.0


func _say(text: String, colour: Color) -> void:
	_message.text = text
	_message.add_theme_color_override("font_color", colour)


func _paint_tasks() -> void:
	for key: String in _tasks:
		var used: bool = visible if key == "copies" else patients.visible
		_tasks[key].add_theme_stylebox_override("normal", _pc._sunken(PcScreen.FRAME_LIGHT, PcScreen.FRAME_DARK) if used else _pc._raised(PcScreen.FRAME))
		_tasks[key].add_theme_font_override("font", _pc._ui_bold if used else _pc._ui_font)


# ---------------------------------------------------------------------------
# Clicks

func _on_task(key: String) -> void:
	_pc._on_any_click()
	if key == "copies":
		open()
	else:
		visible = false
		patients.open()
		_paint_tasks()


func _on_row(index: int) -> void:
	_pc._on_any_click()
	if _bar.is_running() or KINDS[index] == _chosen:
		return
	_chosen = KINDS[index]
	_night = -1
	_forget()
	_fill()


func _on_night(night: int) -> void:
	if _bar.is_running():
		return
	_pc._on_any_click()
	_night = night
	_forget()
	_fill()


func _on_button(key: String) -> void:
	# The buttons change places. The second half of a double click is not meant for the one that is there now.
	if Time.get_ticks_msec() - _pressed_at < DOUBLE_CLICK or _bar.is_running():
		return
	_pressed_at = Time.get_ticks_msec()
	_pc._on_any_click()
	var way: Dictionary = _care["copy_ways"][_chosen]
	match key:
		"why":
			why_requested.emit(_way)
			return
		"open_page":
			_on_task("patients")
			return
		"stop":
			_stopping = true
			_say(str(_words["stop_ask"]), INK)
			_fill_buttons()
			return
		"stop_no":
			_stopping = false
			_say("", INK)
			_fill_buttons()
			return
	_stopping = false
	_asked = key.get_slice("_", 0)
	match key:
		"set":
			set_requested.emit(str(way["to"]), int(way["keeps"]))
		RESTORE:
			_asked_night = _night
			restore_requested.emit(int(_picked_night()["copy_id"]), _night)
		"now":
			now_requested.emit(int(way["id"]))
		"back":
			back_requested.emit(int(way["id"]) if int(way["last"] if int(way["id"]) >= 0 else -1) >= 0 else CopyWork.OLD)
		"stop_yes":
			stop_requested.emit(int(way["id"]))


# ---------------------------------------------------------------------------
# Its own small things

## The maker's mark: a sheet, and the same sheet once more, not quite straight behind it.
class Mark:
	extends Control

	func _init() -> void:
		size = Vector2(46, 42)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		draw_set_transform(Vector2(17, 2), 0.09)
		_sheet(Color("c9a08f"))
		draw_set_transform(Vector2(3, 6))
		_sheet(PAPER)
		for y: float in [9.0, 15.0, 21.0]:
			draw_line(Vector2(5, y), Vector2(19.0 if y < 20.0 else 13.0, y), BRICK, 2.0)

	func _sheet(fill: Color) -> void:
		draw_rect(Rect2(0, 0, 24, 32), fill)
		draw_rect(Rect2(0, 0, 24, 32), BRICK, false, 2.0)


## The places, one on each row.
class Table:
	extends Control

	signal picked(index: int)

	var font: Font
	var bold: Font
	var heads: Array = []
	var _rows: Array = []
	var _at: int = 0

	func show_rows(rows: Array, at: int) -> void:
		_rows = rows
		_at = at
		queue_redraw()

	func _gui_input(event: InputEvent) -> void:
		var click := event as InputEventMouseButton
		if click == null or not click.pressed or click.button_index != MOUSE_BUTTON_LEFT:
			return
		var row: int = floori((click.position.y - HEAD_ROW) / ROW)
		if row >= 0 and row < _rows.size():
			picked.emit(row)

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), PAPER)
		draw_rect(Rect2(0, 0, size.x, HEAD_ROW), HEAD)
		for i: int in heads.size():
			var x: float = COLUMNS[i] * size.x
			draw_string(font, Vector2(x, 22), str(heads[i]), HORIZONTAL_ALIGNMENT_LEFT, -1, 18, QUIET)
			if i > 0:
				draw_line(Vector2(x - 10.0, 4), Vector2(x - 10.0, HEAD_ROW - 4.0), LINE, 1.0)
		draw_line(Vector2(0, HEAD_ROW), Vector2(size.x, HEAD_ROW), LINE, 1.0)
		for i: int in _rows.size():
			var row: Dictionary = _rows[i]
			var y: float = HEAD_ROW + ROW * float(i)
			var ink: Color = Color.WHITE if i == _at else INK if bool(row["used"]) else QUIET
			if i == _at:
				draw_rect(Rect2(2, y + 1.0, size.x - 4.0, ROW - 1.0), SELECTED)
			elif i > 0:
				draw_line(Vector2(12, y), Vector2(size.x - 12.0, y), Color(LINE, 0.4), 1.0)
			var face: Font = bold if bool(row["used"]) else font
			if bool(row["used"]):
				_tick(Vector2(12, y + ROW * 0.5), ink, bool(row["bad"]))
			for part: Array in [[0, row["name"]], [1, row["at"]], [2, row["keeps"]], [3, row["last"]]]:
				var colour: Color = BAD if part[0] == 3 and bool(row["bad"]) and i != _at else ink
				draw_string(face, Vector2(COLUMNS[part[0]] * size.x, y + 28.0), str(part[1]), HORIZONTAL_ALIGNMENT_LEFT, -1, 20, colour)
		draw_rect(Rect2(Vector2.ZERO, size), PcScreen.FRAME_DARK, false, 2.0)

	## In use: a tick. In use, and something is wrong: a cross.
	func _tick(at: Vector2, ink: Color, bad: bool) -> void:
		if bad:
			draw_line(at + Vector2(0, -6), at + Vector2(12, 6), ink, 3.0)
			draw_line(at + Vector2(0, 6), at + Vector2(12, -6), ink, 3.0)
		else:
			draw_polyline(PackedVector2Array([at + Vector2(0, 0), at + Vector2(5, 6), at + Vector2(14, -7)]), ink, 3.0)


## The nights that lie in the chosen place, each as a leaf off a calendar, and the places for those to come.
class Nights:
	extends Control

	signal picked(night: int)

	var font: Font
	var _can_pick: bool = false
	var _at: int = -1
	var _nights: Array = []
	var _keeps: int = 1
	var _head: String = ""

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	## With `can_pick` a leaf can be clicked, and `at` is the one that is picked.
	func show_nights(nights: Array, keeps: int, head: String, can_pick: bool = false, at: int = -1) -> void:
		_nights = nights
		_keeps = keeps
		_head = head
		_can_pick = can_pick
		_at = at
		mouse_filter = Control.MOUSE_FILTER_STOP if can_pick else Control.MOUSE_FILTER_IGNORE
		queue_redraw()

	func _step() -> float:
		return minf(54.0, floorf(size.x / float(_keeps)))

	func leaf_of(night: int) -> Rect2:
		return Rect2(Vector2(_step() * float(_nights.find(night)), 26.0), Vector2(_step() - 5.0, 40.0))

	func _gui_input(event: InputEvent) -> void:
		var click := event as InputEventMouseButton
		if not _can_pick or click == null or not click.pressed or click.button_index != MOUSE_BUTTON_LEFT:
			return
		for night: int in _nights:
			if leaf_of(night).has_point(click.position):
				picked.emit(night)
				return

	func _draw() -> void:
		draw_string(font, Vector2(0, 16), "%s: %d" % [_head, _nights.size()], HORIZONTAL_ALIGNMENT_LEFT, -1, 18, QUIET)
		var step: float = _step()
		var leaf := Vector2(step - 5.0, 40.0)
		var month: String = ""
		for i: int in _keeps:
			var box := Rect2(Vector2(step * float(i), 26.0), leaf)
			if i >= _nights.size():
				draw_rect(box, Color(LINE, 0.75), false, 1.0)
				continue
			var date: Dictionary = GameDate.of(int(_nights[i]))
			draw_rect(box, PAPER)
			draw_rect(Rect2(box.position, Vector2(leaf.x, 8)), BRICK)
			draw_rect(box, QUIET, false, 1.0)
			if _can_pick and int(_nights[i]) == _at:
				draw_rect(box.grow(2.0), SELECTED, false, 4.0)
			var small: int = 18 if step > 40.0 else 14
			draw_string(font, box.position + Vector2(0, 30.0), str(date["day"]), HORIZONTAL_ALIGNMENT_CENTER, leaf.x, small, INK)
			if str(date["month_name"]) != month:
				month = str(date["month_name"])
				draw_string(font, box.position + Vector2(0, 57.0), month.left(3), HORIZONTAL_ALIGNMENT_LEFT, -1, 15, QUIET)


## A bar that fills block by block, not evenly: the first files are many and small.
class Working:
	extends Control

	const BLOCK := 14.0
	var _part: float = -1.0
	var _filling: Tween

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		visible = false

	func is_running() -> bool:
		return visible

	func run(seconds: float) -> void:
		visible = true
		if _filling != null:
			_filling.kill()
		_filling = create_tween()
		var from: float = 0.0
		for step: Array in [[0.18, 0.4], [0.24, 0.15], [0.82, 0.3], [1.0, 0.1]]:
			_filling.tween_method(_fill_to, from, float(step[0]), seconds * float(step[1]))
			from = float(step[0])

	func stop() -> void:
		visible = false
		if _filling != null:
			_filling.kill()

	func _fill_to(part: float) -> void:
		_part = part
		queue_redraw()

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), PAPER)
		draw_rect(Rect2(Vector2.ZERO, size), QUIET, false, 1.0)
		var x: float = 3.0
		while x + BLOCK < 3.0 + (size.x - 6.0) * _part:
			draw_rect(Rect2(x, 3, BLOCK - 3.0, size.y - 6.0), SELECTED)
			x += BLOCK
