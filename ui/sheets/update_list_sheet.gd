class_name UpdateListSheet
extends "res://ui/sheets/sheet.gd"
## The list on the wall in our office: every computer that is to have the October update, in the player's own hand, with a tick behind those that have it.
## From here the player goes to a place, writes a paper for somebody who goes there instead, or lets the computers do it by themselves some night.
##
## It asks through signals and shows what it is told. How a computer is doing is said as in data/care_talk_c2.json, under "update_list". The other words are in
## data/night_words.json.

## site: "mill", "school" or "garage"
signal go_requested(site: String)
## errand: "rest_mill" or "rest_school". ids: the lines on the paper, in their order.
signal send_requested(errand: String, ids: Array)
signal plan_requested(sites: Array, day: int, at: String)
## The player has written our own computers on the list too.
signal office_added

const WORDS := "res://data/night_words.json"
const OURS := "ours"
const SITES: PackedStringArray = ["mill", "school", "ours"]
const PAPER_SIZE := Vector2(520, 580)
const COLUMN := 550.0

var _words: Dictionary = {}
var _states: Dictionary = {}
var _rows: Array = []
var _goer: Dictionary = {}
var _slips: Array = []
var _plan: Dictionary = {}
var _sent: Dictionary = {}
var _today: int = 0
var _has_ours: bool = false
var _asked: String = ""               ## what the host was asked last: "plan", or an errand
var _asked_who: String = ""
var _paper_for: String = ""           ## the errand the paper on show is for, or ""

var _list_page: VBoxContainer
var _groups: Dictionary = {}          ## site -> {"rows", "go", "send", "plan", "add", "sent", "line", "box"}
var _busy: Label
var _said: Label
var _paper_page: HBoxContainer
var _pad: SlipPad
var _paper_how: Label
var _paper_left: Label
var _paper_problem: Label
var _give: Button
var _plan_page: VBoxContainer
var _boxes: Dictionary = {}           ## site -> CheckBox
var _hours: Dictionary = {}           ## "02:00" -> CheckBox
var _day: int = 0
var _day_label: Label
var _day_before: Button
var _day_after: Button
var _plan_old: Label
var _plan_problem: Label


func _init() -> void:
	super()
	sheet_size = Vector2(1180, 760)
	tilt_degrees = 0.5
	_words = OutWork.read_file(WORDS)["update_list"]
	_states = Care.words()["pages"]["update_list"]
	content.add_theme_constant_override("separation", 6)
	_build_list()
	_build_paper()
	_build_plan()


# ---------------------------------------------------------------------------
# What the game tells it

## `rows` is care.updates and `goer` is care.goer, both from the state. `slips` are the lines that can be written, {"id", "text", "if_not", "is_try", "picked"}, with
## "errand" when they belong to one of the two. Without any the sheet finds them itself. `plan` is care.plan. `sent` has the papers that somebody
## has with them and has not gone with yet: {errand: {"who", "lines", "day"}}.
func show_list(rows: Array, goer: Dictionary, slips: Array, plan: Dictionary, today: int, sent: Dictionary = {}) -> void:
	_rows = rows.duplicate(true)
	_goer = goer
	_slips = slips
	_plan = plan
	_today = today
	_sent = sent
	# Once something has been done about one of ours they are on the list for good.
	_has_ours = _has_ours or (plan.get("sites", []) as Array).has(OURS) or _of(OURS).any(func(row: Dictionary) -> bool: return str(row["state"]) != "not_checked" and str(row["device"]) != UpdatePlan.HIS)
	if not is_open:
		_paper_for = ""
		_say("", false)
		_turn_to(_list_page)
	elif _paper_for != "" and (_goer.is_empty() or _left(_site_of(_paper_for)) == 0):
		_turn_to(_list_page)
	_fill()
	refit()
	if not is_open:
		open_sheet()


## The host's answer to going, sending or planning: {"ok", "text"}, with "go_day" for a paper.
func show_result(reply: Dictionary) -> void:
	var text: String = str(reply.get("text", ""))
	if not bool(reply.get("ok", false)):
		_asked = ""
		if _paper_page.visible:
			_paper_problem.text = text
		elif _plan_page.visible:
			_plan_problem.text = text
		else:
			_say(text, true)
		refit()
		return
	if _asked == "plan":
		text = ""  # it stands under the name of the place, and behind every computer there
	elif _asked != "" and reply.has("go_day"):
		text = str(_words["sent"]).format({"who": _asked_who, "site": _words["places"][_site_of(_asked)], "date": _date(int(reply["go_day"]))})
	_asked = ""
	_turn_to(_list_page)
	_say(text, false)
	refit()


## Open the paper for one of the two errands at once, for whoever clicked it on the hooks.
func write_paper(errand: String) -> void:
	if CareErrand.REST_LINES.has(errand) and not _goer.is_empty():
		_on_send(_site_of(errand))


# ---------------------------------------------------------------------------
# The list

func _build_list() -> void:
	_list_page = VBoxContainer.new()
	_list_page.add_theme_constant_override("separation", 4)
	content.add_child(_list_page)
	for site: String in SITES:
		var head := HBoxContainer.new()
		head.add_theme_constant_override("separation", 10)
		_list_page.add_child(head)
		var called: Label = make_text(str(_words["sites"][site]), "Hand")
		called.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		head.add_child(called)
		var its: Dictionary = {}
		for key: String in ["go", "send", "plan", "add"]:
			var button: Button = make_button(str(_words["add_ours" if key == "add" else key]), {"go": "arrow", "send": "", "plan": "", "add": ""}[key])
			button.pressed.connect(_on_group.bind(site, key))
			head.add_child(button)
			its[key] = button
		# What has been decided about a place stands right under its name, over the computers it is about.
		its["sent"] = _hand_line(_list_page)
		its["planned"] = _hand_line(_list_page)
		var rows := Rows.new()
		_list_page.add_child(rows)
		its["rows"] = rows
		_groups[site] = its
	_busy = _hand_line(_list_page)
	_said = make_text("")
	_list_page.add_child(_said)


func _hand_line(into: Container) -> Label:
	var label: Label = make_text("", "HandSmall")
	label.add_theme_color_override("font_color", Paper.MARKER_BLACK)
	label.visible = false
	into.add_child(label)
	return label


func _of(site: String) -> Array:
	return _rows.filter(func(row: Dictionary) -> bool: return str(row["site"]) == site)


## How many there do not have it yet.
func _left(site: String) -> int:
	return _of(site).filter(func(row: Dictionary) -> bool: return str(row["state"]) != "done" and str(row["device"]) != UpdatePlan.HIS).size()


func _called() -> String:
	return str(_goer.get("called", ""))


static func _errand_of(site: String) -> String:
	return "rest_" + site


static func _site_of(errand: String) -> String:
	return errand.trim_prefix("rest_")


static func _date(day: int) -> String:
	return str(GameDate.of(day)["text"])


func _fill() -> void:
	for site: String in SITES:
		var its: Dictionary = _groups[site]
		var rows: Array = _of(site)
		var is_ours: bool = site == OURS
		var is_on: bool = _left(site) > 0 and (not is_ours or _has_ours)
		var by_itself: bool = is_on and (_plan.get("sites", []) as Array).has(site)
		(its["rows"] as Rows).show_rows(rows.map(_as_written.bind(by_itself)))
		(its["add"] as Button).visible = is_ours and not _has_ours and not rows.is_empty()
		# The one at the office stands in the same room as the list.
		(its["go"] as Button).visible = is_on and (not is_ours or _left_in_garage())
		(its["plan"] as Button).visible = is_on
		(its["plan"] as Button).text = str(_words["plan_again" if by_itself else "plan"])
		var planned: Label = its["planned"]
		planned.visible = by_itself
		if by_itself:
			planned.text = str(_words["planned"]).format({"date": _date(int(_plan["day"])), "at": _plan["at"]})
		var going: Dictionary = _sent.get(_errand_of(site), {})
		var send: Button = its["send"]
		send.visible = is_on and not is_ours and not _goer.is_empty()
		send.text = str(_words["send_again" if not going.is_empty() else "send"]).format({"who": _called()})
		var said: Label = its["sent"]
		said.visible = not going.is_empty()
		if said.visible:
			said.text = str(_words["sent"]).format({"who": CareErrand.called(str(going["who"])), "site": _words["places"][site], "date": _date(int(going["day"]))})
	# When it is this very paper that takes his day, there is nobody left to send him to, and the line would only contradict the one above it.
	var could_go: bool = ["mill", "school"].any(func(site: String) -> bool: return (_groups[site]["send"] as Button).visible and not _sent.has(_errand_of(site)))
	_busy.visible = _goer.has("day") and str(_goer.get("why", "")) != "" and could_go
	if _busy.visible:
		_busy.text = str(_words["busy"]).format({"who": _called(), "date": _date(int(_goer["day"])), "why": _goer["why"]})
	if _paper_for != "":
		_fill_paper()


func _left_in_garage() -> bool:
	return _of(OURS).any(func(row: Dictionary) -> bool: return str(row["state"]) != "done" and not str(row["device"]) in [OutWork.OFFICE_PC, UpdatePlan.HIS])


## One row as it stands on the paper: {"name", "state", "by", "done"}. `by_itself` when there is a plan for the place: then every computer that is left says so.
func _as_written(row: Dictionary, by_itself: bool = false) -> Dictionary:
	var state: String = str(row["state"])
	if by_itself and state != "done" and str(row["device"]) != UpdatePlan.HIS:
		return {"name": str(row["name"]), "state": str(_words["row_planned"]), "by": str(_words["row_when"]).format({"date": _short(int(_plan["day"])), "at": _plan["at"]}), "done": false}
	if state == "not_checked" and _has_ours:
		state = "none"
	var who: String = str(row.get("by", ""))
	var by: String = ""
	if int(row.get("day", -1)) >= 0 and state != "none":
		# Who it was is written down when it is done. Before that the day is enough.
		by = str(_words["by"]).format({"who": _by(who), "date": _short(int(row["day"]))}) if who != "" and state == "done" else _short(int(row["day"]))
	return {"name": str(row["name"]), "state": str(_states[state]), "by": by, "done": state == "done"}


func _by(who: String) -> String:
	match who:
		NetworkSim.PLAYER:
			return str(_words["me"])
		UpdatePlan.BY_ITSELF:
			return str(_words["by_itself"])
		UpdatePlan.JOCKE:
			return "Jocke"
	return CareErrand.called(who)


## "28 Oct"
static func _short(day: int) -> String:
	var date: Dictionary = GameDate.of(day)
	return "%d %s" % [int(date["day"]), str(date["month_name"]).left(3)]


func _on_group(site: String, key: String) -> void:
	if is_double_click():
		return
	_say("", false)
	match key:
		"go":
			go_requested.emit(NetworkSim.GARAGE if site == OURS else site)
		"send":
			_on_send(site)
		"plan":
			_on_plan(site)
		"add":
			_has_ours = true
			_fill()
			refit()
			(_groups[OURS]["plan"] as Button).grab_focus()
			office_added.emit()


func _say(text: String, is_problem: bool) -> void:
	_said.text = text
	_said.visible = text != ""
	_said.theme_type_variation = "Problem" if is_problem else ""


func _turn_to(page: Control) -> void:
	for one: Control in [_list_page, _paper_page, _plan_page]:
		one.visible = one == page
	if page != _paper_page:
		_paper_for = ""
	set_title(str(_words["title"]) if page == _list_page else str(_words["plan_title"]) if page == _plan_page
			else str(_words["paper_title"]).format({"who": _called(), "site": _words["places"][_site_of(_paper_for)]}))


## Esc and Close go one step back.
func _cancel() -> void:
	if _list_page.visible:
		super()
		return
	_turn_to(_list_page)
	refit()
	_close_button.grab_focus()


# ---------------------------------------------------------------------------
# The paper for somebody else

func _build_paper() -> void:
	_paper_page = HBoxContainer.new()
	_paper_page.add_theme_constant_override("separation", 34)
	_paper_page.visible = false
	content.add_child(_paper_page)
	var place := Control.new()
	place.custom_minimum_size = PAPER_SIZE
	_paper_page.add_child(place)
	_pad = SlipPad.new()
	_pad.fit(PAPER_SIZE)
	_pad.changed.connect(func(_all: Array) -> void: _follow_paper())
	place.add_child(_pad)
	var beside := VBoxContainer.new()
	beside.add_theme_constant_override("separation", 12)
	beside.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_paper_page.add_child(beside)
	_paper_how = make_text("")
	beside.add_child(_paper_how)
	_paper_left = make_text("")
	beside.add_child(_paper_left)
	_paper_problem = make_text("", "Problem")
	_paper_problem.custom_minimum_size.y = 58.0
	beside.add_child(_paper_problem)
	var ends := HBoxContainer.new()
	ends.add_theme_constant_override("separation", 12)
	beside.add_child(ends)
	_give = make_button("", "tick")
	_give.pressed.connect(_on_give)
	ends.add_child(_give)
	var back: Button = make_button(str(_words["back"]))
	back.pressed.connect(_cancel)
	ends.add_child(back)


func _on_send(site: String) -> void:
	_paper_for = _errand_of(site)
	var words: Dictionary = {}
	for key: String in _words["paper"]:
		words[key] = str(_words["paper"][key]).format({"who": _called()})
	_pad.words = words
	_pad.show_slips(_lines_for(_paper_for), true)
	_paper_problem.text = ""
	_turn_to(_paper_page)
	_fill_paper()
	_follow_paper()
	refit()
	if not _pad.rows.is_empty():
		_pad.rows[0].grab_focus()


## The lines there are for this errand. Those on a paper that has been written before stand on it.
func _lines_for(errand: String) -> Array:
	var known: Array = CareErrand.REST_LINES[errand]
	var out: Array = _slips.filter(func(one: Dictionary) -> bool: return known.has(str(one["id"])) and str(one.get("errand", errand)) == errand).duplicate(true)
	if out.is_empty():
		out = lines_of(errand, _rows)
	var before: Array = (_sent.get(errand, {}) as Dictionary).get("lines", [])
	for one: Dictionary in out:
		one["picked"] = bool(one.get("picked", false)) or before.has(str(one["id"]))
	return out


## The same, worked out from the rules: [{"id", "text", "if_not", "is_try", "picked"}].
static func lines_of(errand: String, rows: Array) -> Array:
	var let_in: Dictionary = Care.c2("rest")["let_in"]
	var values: Dictionary = {"pcs": OutWork.read_file(WORDS)["update_list"]["pcs"], "port": int(let_in["port"]), "device": ""}
	for row: Dictionary in rows:
		if str(row["device"]) == str(let_in["device"]):
			values["device"] = str(row["name"])
	var words: Dictionary = Care.words()["staff"]["lines"]
	return (CareErrand.REST_LINES[errand] as Array).map(func(id: String) -> Dictionary:
		return {"id": id, "text": str(words[id]["text"]).format(values), "if_not": false, "is_try": id == "try_after", "picked": false})


func _fill_paper() -> void:
	var goes: String = ""
	if _goer.has("day"):
		goes = str(_words["busy"]).format({"who": _called(), "date": _date(int(_goer["day"])), "why": _goer.get("why", "")})
	elif str(_goer.get("kind", "")) == "zeb":
		goes = str(_words["goes"]).format({"who": _called(), "date": _date(GameDate.working_day_from(_today + 1))})
	else:
		goes = str(_words["goes_free"]).format({"who": _called()})
	_paper_how.text = "%s %s" % [str(_words["paper_how"]).format({"who": _called()}), goes]
	_paper_left.text = str(_words["left"]).format({"n": _left(_site_of(_paper_for))})
	_give.text = str(_words["give"]).format({"who": _called()})


## The button waits until there is something on the paper, and says so.
func _follow_paper() -> void:
	_give.disabled = _pad.ids().is_empty()
	_paper_problem.text = str(_words["nothing_on_it"]) if _give.disabled else ""


func _on_give() -> void:
	if is_double_click():
		return
	_asked = _paper_for
	_asked_who = _called()
	send_requested.emit(_paper_for, _pad.ids())


# ---------------------------------------------------------------------------
# By themselves

func _build_plan() -> void:
	_plan_page = VBoxContainer.new()
	_plan_page.add_theme_constant_override("separation", 12)
	_plan_page.visible = false
	content.add_child(_plan_page)
	_plan_page.add_child(make_text(str(_words["plan_how"])))
	_plan_page.add_child(make_heading(str(_words["plan_where"])))
	var places := HBoxContainer.new()
	places.add_theme_constant_override("separation", 34)
	_plan_page.add_child(places)
	for site: String in SITES:
		var box := CheckBox.new()
		box.text = str(_words["sites"][site])
		box.toggled.connect(func(_on: bool) -> void: _plan_problem.text = "")
		places.add_child(box)
		_boxes[site] = box
	_plan_page.add_child(make_heading(str(_words["plan_day"])))
	var days := HBoxContainer.new()
	days.add_theme_constant_override("separation", 14)
	_plan_page.add_child(days)
	_day_before = make_button(str(_words["day_before"]))
	_day_before.pressed.connect(_step_day.bind(-1))
	days.add_child(_day_before)
	_day_label = Label.new()
	_day_label.theme_type_variation = "Hand"
	_day_label.custom_minimum_size.x = 380.0
	_day_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	days.add_child(_day_label)
	_day_after = make_button(str(_words["day_after"]))
	_day_after.pressed.connect(_step_day.bind(1))
	days.add_child(_day_after)
	_plan_page.add_child(make_heading(str(_words["plan_hour"])))
	var hours := HBoxContainer.new()
	hours.add_theme_constant_override("separation", 34)
	_plan_page.add_child(hours)
	var group := ButtonGroup.new()
	for at: String in Care.c2("updates")["hours"]:
		var box := CheckBox.new()
		box.text = at
		box.button_group = group
		hours.add_child(box)
		_hours[at] = box
	_plan_old = _hand_line(_plan_page)
	_plan_problem = make_text("", "Problem")
	_plan_problem.custom_minimum_size.y = 28.0
	_plan_page.add_child(_plan_problem)
	var ends := HBoxContainer.new()
	ends.add_theme_constant_override("separation", 12)
	_plan_page.add_child(ends)
	var go: Button = make_button(str(_words["plan_it"]), "tick")
	go.pressed.connect(_on_plan_it)
	ends.add_child(go)
	var back: Button = make_button(str(_words["back"]))
	back.pressed.connect(_cancel)
	ends.add_child(back)


func _on_plan(site: String) -> void:
	var before: Array = _plan.get("sites", [])
	for one: String in SITES:
		var box: CheckBox = _boxes[one]
		box.visible = _left(one) > 0 and (one != OURS or _has_ours)
		box.set_pressed_no_signal(box.visible and (one == site or before.has(one)))
	_day = clampi(int(_plan.get("day", _today + 1)), _today + 1, _last_day())
	var hour: String = str(_plan.get("at", _hours.keys()[0]))
	for at: String in _hours:
		(_hours[at] as CheckBox).set_pressed_no_signal(at == hour)
	_plan_old.visible = not _plan.is_empty()
	if _plan_old.visible:
		_plan_old.text = str(_words["plan_old"]).format({"date": _date(int(_plan["day"]))})
	_plan_problem.text = ""
	_turn_to(_plan_page)
	_step_day(0)
	refit()
	(_boxes[site] as CheckBox).grab_focus()


func _last_day() -> int:
	return _today + int(Care.c2("updates")["days_ahead"])


func _step_day(by: int) -> void:
	_day = clampi(_day + by, _today + 1, _last_day())
	_day_label.text = _date(_day)
	_plan_problem.text = ""
	# At either end the button keeps its room.
	for one: Array in [[_day_before, _day <= _today + 1], [_day_after, _day >= _last_day()]]:
		var button: Button = one[0]
		button.disabled = one[1]
		button.modulate.a = 0.0 if button.disabled else 1.0
		button.focus_mode = Control.FOCUS_NONE if button.disabled else Control.FOCUS_ALL


func _on_plan_it() -> void:
	if is_double_click():
		return
	var at: String = ""
	for hour: String in _hours:
		if (_hours[hour] as CheckBox).button_pressed:
			at = hour
	_asked = "plan"
	plan_requested.emit(Array(SITES).filter(func(site: String) -> bool: return (_boxes[site] as CheckBox).visible and (_boxes[site] as CheckBox).button_pressed), _day, at)


## The computers in one place, written by hand in two columns, with a tick before those that are done.
class Rows:
	extends Control

	const ROW := 30.0
	const LETTERS := 23
	const STATE := 206.0
	const Written := preload("res://ui/pen.gd")
	var _rows: Array = []

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func show_rows(rows: Array) -> void:
		_rows = rows
		custom_minimum_size = Vector2(COLUMN * 2.0, ROW * float(_high()))
		queue_redraw()

	func _high() -> int:
		return ceili(float(_rows.size()) * 0.5)

	func _draw() -> void:
		for i: int in _rows.size():
			var row: Dictionary = _rows[i]
			@warning_ignore("integer_division")
			var at := Vector2(COLUMN * float(i / _high()), ROW * float(i % _high()))
			draw_line(at + Vector2(30, ROW - 2.0), at + Vector2(COLUMN - 24.0, ROW - 3.0), Color(0.42, 0.53, 0.62, 0.35), 1.0, true)
			if bool(row["done"]):
				Written.tick(self, at + Vector2(4, 4), 21.0, Written.INK_BLUE, 2.6)
			Written.write(self, at + Vector2(34, 22), str(row["name"]), LETTERS, Written.INK_BLACK)
			Written.write(self, at + Vector2(STATE, 22), str(row["state"]), LETTERS, Written.INK_BLACK)
			var by: String = str(row["by"])
			Written.write(self, at + Vector2(COLUMN - 28.0 - Written.width_of(by, 21), 22), by, 21, Written.GRAPHITE)
