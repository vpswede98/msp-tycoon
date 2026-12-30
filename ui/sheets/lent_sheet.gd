class_name LentSheet
extends "res://ui/sheets/sheet.gd"
## The router's own list of the addresses it has lent: who has each, when it was last heard from and how long it may keep
## it. An address can be taken back from somebody who is not there. At the school Agneta says whose a machine is.
## It is long, so it scrolls. The sheet shows and asks, and decides nothing.

signal take_back_requested(holder: String)
signal whose_requested(holder: String)

const Loose := preload("res://ui/sheets/loose_sheet.gd")
const COLUMNS: Dictionary[String, float] = {"ip": 170.0, "name": 250.0, "heard": 150.0, "left": 130.0}
const ROW := 40.0
const SHOWN := 12

var _count: Label
var _scroll: ScrollContainer
var _rows: VBoxContainer
var _answer: Label
var _words: Dictionary = {}
var _day_clock: int = 0


func _init() -> void:
	super()
	sheet_size = Vector2(1010, 420)
	tilt_degrees = 0.35
	_words = Loose.page_words("lent")
	set_title(str(_words["title"]))
	_count = make_text("", "Small")
	content.add_child(_count)
	var card := PanelContainer.new()
	card.theme_type_variation = "Field"
	content.add_child(card)
	var table := VBoxContainer.new()
	table.add_theme_constant_override("separation", 0)
	card.add_child(table)
	var heads := _line()
	table.add_child(heads)
	for key: String in COLUMNS:
		heads.add_child(_cell(str(_words["head_" + key]), COLUMNS[key], "Small"))
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	table.add_child(_scroll)
	_rows = VBoxContainer.new()
	_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rows.add_theme_constant_override("separation", 0)
	_scroll.add_child(_rows)
	_answer = make_text("")
	# Two lines from the start, so that nothing moves when somebody answers.
	_answer.custom_minimum_size.y = 56.0
	content.add_child(_answer)


## `device` is the router and `state` everything the host has said.
func show_list(device: Dictionary, state: Dictionary) -> void:
	var was_open: bool = is_open
	var at: int = _scroll.scroll_vertical
	_day_clock = int(state["firm"]["clock"])
	for row: Node in _rows.get_children():
		_rows.remove_child(row)
		row.queue_free()
	var dhcp: Dictionary = device.get("dhcp", {}) as Dictionary
	var leases: Array = (dhcp.get("leases", []) as Array).duplicate()
	leases.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a.get("silent", 0)) > int(b.get("silent", 0)) if int(a.get("silent", 0)) != int(b.get("silent", 0)) else Ip.parse(str(a["ip"])) < Ip.parse(str(b["ip"])))
	var room: int = Ip.parse(str(dhcp.get("last", ""))) - Ip.parse(str(dhcp.get("first", ""))) + 1
	_count.text = str(_words["count"]).format({"room": room, "lent": leases.size(), "free": maxi(0, room - leases.size())})
	var asks: bool = str(state["place"]["at"]) == SchoolDay.SITE
	for lease: Dictionary in leases:
		_rows.add_child(_row(lease, asks))
	_scroll.custom_minimum_size.y = ROW * float(clampi(leases.size(), 1, SHOWN))
	if not was_open:
		_say(str(_words["hint_agneta" if asks else "hint"]), false)
		at = 0
	refit()
	open_sheet()
	_back_to.call_deferred(at)


func show_result(reply: Dictionary) -> void:
	_say(str(reply.get("text", "")), not bool(reply.get("ok", false)))


## What Agneta said when she was asked whose it is.
func show_whose(reply: Dictionary) -> void:
	_say(str(_words["agneta"]).format({"text": reply["text"]}) if bool(reply["ok"]) else str(reply["text"]), not bool(reply["ok"]))


func _back_to(at: int) -> void:
	await get_tree().process_frame
	_scroll.scroll_vertical = at


func _say(text: String, wrong: bool) -> void:
	_answer.text = text
	_answer.theme_type_variation = "Problem" if wrong else ""


func _row(lease: Dictionary, asks: bool) -> Control:
	var row := _line()
	row.custom_minimum_size.y = ROW
	var holder: String = str(lease["device"])
	row.add_child(_cell(str(lease["ip"]), COLUMNS["ip"], ""))
	row.add_child(_cell(str(lease["name"]), COLUMNS["name"], ""))
	row.add_child(_cell(_heard(int(lease.get("silent", -1))), COLUMNS["heard"], "Small"))
	row.add_child(_cell(_left(int(lease.get("left", -1))), COLUMNS["left"], "Small"))
	if asks and SchoolDay.is_visitor(holder):
		row.add_child(_small_button(str(_words["whose"]), func() -> void: whose_requested.emit(holder)))
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(gap)
	row.add_child(_small_button(str(_words["take_back"]), func() -> void:
		if not is_double_click():
			take_back_requested.emit(holder)))
	return row


## When it last said something, in the words somebody would use.
func _heard(silent: int) -> String:
	if silent < 0:
		return ""
	if silent <= _day_clock:
		return str(_words["today"])
	@warning_ignore("integer_division")
	var days: int = (silent - _day_clock - 1) / GameDate.DAY_MINUTES + 1
	return str(_words["yesterday"]) if days == 1 else str(_words["days_ago"]).format({"n": days})


func _left(minutes: int) -> String:
	if minutes < 0:
		return ""
	for part: Array in [[GameDate.DAY_MINUTES, "days", "day"], [60, "hours", "hour"]]:
		if minutes >= int(part[0]):
			var n: int = roundi(float(minutes) / float(part[0]))
			return "%d %s" % [n, _words[part[2] if n == 1 else part[1]]]
	return "%d %s" % [minutes, _words["minutes"]]


func _line() -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	return row


func _cell(text: String, wide: float, variation: String) -> Label:
	var label := Label.new()
	label.text = text
	label.theme_type_variation = variation
	label.custom_minimum_size.x = wide
	label.clip_text = true
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.size_flags_vertical = Control.SIZE_FILL
	return label


func _small_button(text: String, on_press: Callable) -> Button:
	var button: Button = make_button(text)
	button.add_theme_font_size_override("font_size", Paper.SIZE_SMALL)
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	button.pressed.connect(on_press)
	return button
