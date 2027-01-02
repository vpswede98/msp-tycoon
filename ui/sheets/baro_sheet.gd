class_name BaroSheet
extends LooseSheet
## The page that looks after the two shops at Barometerboden, as somebody made it in 1999: what can be done with the shop, last month's orders by the hour, and where the
## names lead. It is on the computer under the packing table, and it opens on ours too. It decides nothing: what is pressed goes out as a signal.

signal work_requested(what: String, how: String)
signal name_requested(owner_id: String, ip: String, minutes: int)

const WIDE := 1000.0
const FRAME := Color("d6d2c8")
const FRAME_DARK := Color("6f6b62")
const FIELD := Color("fbfaf6")
const INK := Color("1b1a18")
const QUIET := Color("5b574f")
const TITLE := Color("2f5fa3")
const BAR := Color("7a5a34")
const AT_TABLE: PackedStringArray = ["out", "send", "shut", "last", "reopen", "empty", "off"]
const AT_OURS: PackedStringArray = ["in", "open", "close", "nightly", "wait"]
const TEXT := 20
const LATEST := 9                  ## so many orders have room on the page

var _w: Dictionary = {}
var _works: Dictionary = {}
var _people: Dictionary = {}
var _shop: Dictionary = {}
var _firm: Dictionary = {}
var _tab: String = ""
var _typed: Dictionary[String, String] = {}      ## owner -> what stands in its field while the page is open
var _kept: Dictionary[String, int] = {}          ## owner -> the minutes that are chosen
var _title_of_page: Label
var _tabs: HBoxContainer
var _status: Label
var _body: VBoxContainer
var _answer: Label
var _plain: SystemFont
var _bold: SystemFont


func _init() -> void:
	super()
	_w = (JSON.parse_string(FileAccess.get_file_as_string("res://data/shop_day_play.json")) as Dictionary)["page"]
	_works = ShopDay.words("works")
	_people = ShopDay.words("people")
	sheet_size = Vector2(WIDE + 16.0, 720)
	_plain = SystemFont.new()
	_plain.font_names = PackedStringArray(["Tahoma", "Verdana"])
	_bold = SystemFont.new()
	_bold.font_names = PackedStringArray(["Tahoma", "Verdana"])
	_bold.font_weight = 700
	var window := PanelContainer.new()
	window.custom_minimum_size = Vector2(WIDE, 680)
	window.add_theme_stylebox_override("panel", _box(FRAME, FRAME_DARK, 2, 6))
	content.add_child(window)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	window.add_child(column)
	var bar := PanelContainer.new()
	bar.add_theme_stylebox_override("panel", _box(TITLE, TITLE, 0, 8))
	_title_of_page = _label("", _bold, 22, Color.WHITE)
	bar.add_child(_title_of_page)
	column.add_child(bar)
	_tabs = HBoxContainer.new()
	_tabs.add_theme_constant_override("separation", 4)
	column.add_child(_tabs)
	_status = _label("", _plain, TEXT, INK)
	column.add_child(_status)
	var page := PanelContainer.new()
	page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_theme_stylebox_override("panel", _box(FIELD, FRAME_DARK, 2, 14))
	column.add_child(page)
	_body = VBoxContainer.new()
	_body.add_theme_constant_override("separation", 10)
	page.add_child(_body)
	_answer = _label("", _bold, TEXT, INK)
	_answer.custom_minimum_size.y = 56.0
	column.add_child(_answer)


## What Barometerboden is like now. `tab` is "shop", "ours", "orders" or "names", or "" to stay where it was.
func show_shop(shop: Dictionary, firm: Dictionary, tab: String = "") -> void:
	_shop = shop
	_firm = firm
	if tab != "":
		_tab = tab
	if not _tab_names().has(_tab):
		_tab = _tab_names()[0]
	if not is_open:
		_answer.text = ""
		_typed.clear()
		_kept.clear()
	_fill()
	if not is_open:
		open_sheet()


## What came of what was pressed: the host's words.
func show_answer(text: String) -> void:
	_answer.text = text
	refit()


## The button for this piece of work, for whoever looks for it. Null when it is not there.
func button_for(what: String, how: String = "") -> Button:
	return _body.find_child("Work_%s_%s" % [what, how], true, false) as Button


func tab_button(id: String) -> Button:
	return _tabs.get_node_or_null("Tab_" + id) as Button


func field_of(owner_id: String) -> LineEdit:
	return _body.find_child("Field_" + owner_id, true, false) as LineEdit


func keeps_button(owner_id: String, minutes: int) -> Button:
	return _body.find_child("Keep_%s_%d" % [owner_id, minutes], true, false) as Button


func save_button(owner_id: String) -> Button:
	return _body.find_child("Save_" + owner_id, true, false) as Button


# ---------------------------------------------------------------------------

func _is_table() -> bool:
	return str(_shop["end"]) == ShopDay.TABLE


func _tab_names() -> PackedStringArray:
	if not _is_table():
		return ["ours", "names", "orders"]
	return ["shop", "names", "orders"] if bool(_shop["old"]["here"]) else ["names", "orders"]


func _fill() -> void:
	_title_of_page.text = str(_w["title" if _is_table() else "title_ours"])
	for box: Node in [_tabs, _body]:
		for child: Node in box.get_children():
			box.remove_child(child)
			child.queue_free()
	for id: String in _tab_names():
		var button: Button = _button(str(_w["tabs"][id]), id == _tab)
		button.name = "Tab_" + id
		button.pressed.connect(func() -> void:
			_answer.text = ""
			_tab = id
			_fill())
		_tabs.add_child(button)
	_status.text = _state_of_it()
	match _tab:
		"names":
			_fill_names()
		"orders":
			_fill_orders()
		_:
			_fill_works()
	refit()


func _state_of_it() -> String:
	if _tab == "names":
		return str(_w["yours"]).format({"list": ", ".join(PackedStringArray(_shop["ours"] as Array))})
	var is_open_there: bool = bool(_shop["old"]["open"]) if _is_table() else bool(_shop["open"])
	return str(_w[("" if _is_table() else "ours_") + ("open" if is_open_there else "shut")]).format({"time": GameDate.time_text(int(_firm["clock"]))})


func _fill_works() -> void:
	for line: String in _how_far():
		_body.add_child(_label(line, _plain, TEXT, QUIET))
	for what: String in AT_TABLE if _is_table() else AT_OURS:
		for one: Dictionary in _shop["works"] as Array:
			if str(one["what"]) == what and str(one["by"]) == ShopWork.YOU and not (str(one["how"]) == "them" and not bool(one["ok"])):
				_body.add_child(_work_row(one))


func _how_far() -> PackedStringArray:
	var out: PackedStringArray = []
	if int(_shop["line_done"]) >= 0:
		out.append(str(_w["line"]).format({"time": _when(int(_shop["line_done"]))}))
	if int(_shop["copy"]) >= 0:
		out.append(str(_w["copied"]).format({"time": _when(int(_shop["copy"]))}))
	elif _is_table():
		out.append(str(_w["no_copy"]))
	if not (_shop["own"] as Dictionary).is_empty():
		out.append(str(_w["busy"]).format({"who": Staff.info(str(_shop["with"]))["called"], "time": _when(int(_shop["own"]["until"]))}))
	var disk: String = str(_shop["on_disk"]["at"])
	if disk != "" or not _is_table():
		out.append(str(_w["disk_" + (disk if disk != "" else "none")]))
	return out


func _work_row(one: Dictionary) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	var what: String = str(one["what"])
	var info: Dictionary = _works[what]
	var how: String = str((info.get("hows", {}) as Dictionary).get(str(one["how"]), ""))
	if str(one["how"]) == "them":
		how = how.format({"who": Staff.info(str(_shop["with"]))["called"]})
	var button: Button = _button(str(info["name"]) + (": " + how.left(1).to_lower() + how.substr(1) if how != "" else ""))
	button.name = "Work_%s_%s" % [what, one["how"]]
	button.custom_minimum_size.x = 560.0
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.disabled = not bool(one["ok"])
	button.pressed.connect(func() -> void:
		if not is_double_click():
			work_requested.emit(what, str(one["how"])))
	row.add_child(button)
	var cost: String = ShopPhone.time_words(int(one["minutes"])) if int(one["minutes"]) > 0 else str(_w["now"])
	cost = cost.left(1).to_upper() + cost.substr(1) + "."
	if info.has("note"):
		cost += " " + str(info["note"])
	var note: Label = _label(cost if bool(one["ok"]) else str(one["why"]), _plain, 18, QUIET)
	note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	note.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(note)
	return row


# ---------------------------------------------------------------------------
# The names

func _fill_names() -> void:
	for one: Dictionary in _shop["names"] as Array:
		var owner_id: String = str(one["owner"])
		_body.add_child(_label(str(one["name"]), _bold, 24, INK))
		var first := HBoxContainer.new()
		first.add_theme_constant_override("separation", 10)
		first.add_child(_label(str(_w["address"]), _plain, TEXT, INK, false))
		first.add_child(_field(owner_id, str(one["ip"])))
		_body.add_child(first)
		var second := HBoxContainer.new()
		second.add_theme_constant_override("separation", 6)
		second.add_child(_label(str(_w["keeps"]) + "  ", _plain, TEXT, INK, false))
		var chosen: int = _kept.get(owner_id, int(one["minutes"]))
		for raw: float in ShopDay.value("kept_for") as Array:
			var minutes: int = int(raw)
			var button: Button = _button(str(_w["times"][str(minutes)]), minutes == chosen)
			button.name = "Keep_%s_%d" % [owner_id, minutes]
			button.pressed.connect(func() -> void:
				_kept[owner_id] = minutes
				_fill())
			second.add_child(button)
		var save: Button = _button(str(_w["save"]))
		save.name = "Save_" + owner_id
		save.custom_minimum_size.x = 120.0
		save.pressed.connect(func() -> void:
			if not is_double_click():
				_save(owner_id))
		second.add_child(save)
		_body.add_child(second)
		var all_know: int = int(one["all_know"])
		var is_known: bool = all_know <= int(_firm["day"]) * NameMemory.DAY + int(_firm["clock"])
		_body.add_child(_label(str(_w["everybody_now"]) if is_known else str(_w["everybody"]).format({"time": _when(all_know)}), _plain, 18, QUIET))
		_body.add_child(HSeparator.new())
	_body.add_child(_label(str(_w["names_help"]), _plain, 18, QUIET))


func _field(owner_id: String, now: String) -> LineEdit:
	var field := LineEdit.new()
	field.name = "Field_" + owner_id
	field.text = _typed.get(owner_id, now)
	field.max_length = 15
	field.custom_minimum_size = Vector2(230, 40)
	field.add_theme_font_override("font", _plain)
	field.add_theme_font_size_override("font_size", TEXT)
	field.add_theme_color_override("font_color", INK)
	field.add_theme_color_override("caret_color", INK)
	for state: String in ["normal", "focus"]:
		field.add_theme_stylebox_override(state, _box(Color.WHITE, INK if state == "focus" else FRAME_DARK, 2, 6))
	field.text_changed.connect(func(text: String) -> void: _typed[owner_id] = text)
	field.text_submitted.connect(func(_text: String) -> void: _save(owner_id))
	return field


func _save(owner_id: String) -> void:
	for one: Dictionary in _shop["names"] as Array:
		if str(one["owner"]) == owner_id:
			name_requested.emit(owner_id, str(_typed.get(owner_id, str(one["ip"]))).strip_edges(), int(_kept.get(owner_id, int(one["minutes"]))))
			return


## A minute of the whole game as somebody says it today.
func _when(minute: int) -> String:
	@warning_ignore("integer_division")
	var day: int = minute / NameMemory.DAY
	var time: String = GameDate.time_text(minute % NameMemory.DAY)
	if day <= int(_firm["day"]):
		return time
	return str(_w["tomorrow" if day == int(_firm["day"]) + 1 else "later"]).format({"time": time, "date": GameDate.of(day)["text"]})


# ---------------------------------------------------------------------------
# The orders

func _fill_orders() -> void:
	_body.add_child(_label(str(_w["chart"]), _bold, TEXT, INK))
	var chart := Control.new()
	chart.custom_minimum_size = Vector2(WIDE - 60.0, 190)
	chart.draw.connect(_draw_hours.bind(chart))
	_body.add_child(chart)
	_body.add_child(_label(str(_w["today"]), _bold, TEXT, INK))
	var come: Array = _shop["orders"]
	if come.is_empty():
		_body.add_child(_label(str(_w["none"]), _plain, TEXT, QUIET))
		return
	var grid := GridContainer.new()
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 26)
	grid.add_theme_constant_override("v_separation", 3)
	_body.add_child(grid)
	for one: Dictionary in come.slice(maxi(0, come.size() - LATEST)):
		var info: Dictionary = ShopClock.order_info(str(one["id"]))
		var who: String = str(_people[one["id"]])
		for text: String in [_order_time(int(one["at"])), who.left(1).to_upper() + who.substr(1), str(_w["what"][info["shop"]]), SchoolWork.kr(int(info["kr"])) + " kr",
				str(_w["where"]["both" if bool(one["twice"]) else str(one["where"])])]:
			grid.add_child(_label(text, _plain, 18, INK, false))


func _order_time(minute: int) -> String:
	@warning_ignore("integer_division")
	var day: int = minute / NameMemory.DAY
	var time: String = GameDate.time_text(minute % NameMemory.DAY)
	return time if day == int(_firm["day"]) else "%s %s" % [str(GameDate.of(day)["text"]).get_slice(" ", 0), time]


## A bar for each hour, with how many they were over it: the busy hours are seen from across the room.
func _draw_hours(chart: Control) -> void:
	var hours: Array = _shop["by_hour"]
	var most: float = float(hours.max())
	var step: float = chart.size.x / float(hours.size())
	var floor_at: float = chart.size.y - 26.0
	for hour: int in hours.size():
		var high: float = (floor_at - 24.0) * float(hours[hour]) / most
		var x: float = step * float(hour)
		if high > 0.0:
			chart.draw_rect(Rect2(x + 3.0, floor_at - high, step - 6.0, high), BAR)
		chart.draw_string(_plain, Vector2(x, floor_at - high - 5.0), str(int(hours[hour])), HORIZONTAL_ALIGNMENT_CENTER, step, 14, INK)
		chart.draw_string(_plain, Vector2(x, chart.size.y - 6.0), "%02d" % hour, HORIZONTAL_ALIGNMENT_CENTER, step, 15, QUIET)
	chart.draw_line(Vector2(0, floor_at), Vector2(chart.size.x, floor_at), FRAME_DARK, 2.0)


# ---------------------------------------------------------------------------

static func _box(fill: Color, edge: Color, wide: int, inside: float) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = edge
	box.set_border_width_all(wide)
	box.set_content_margin_all(inside)
	return box


func _label(text: String, font: Font, font_size: int, ink: Color, wraps: bool = true) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_override("font", font)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", ink)
	if wraps:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label


## A grey button that stands up from the page. The one that is chosen is pressed in, and has bold letters.
func _button(text: String, chosen: bool = false) -> Button:
	var button := Button.new()
	button.text = text
	button.add_theme_font_override("font", _bold if chosen else _plain)
	button.add_theme_font_size_override("font_size", TEXT)
	for state: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		button.add_theme_color_override(state, INK)
	button.add_theme_color_override("font_disabled_color", Color("8b867c"))
	button.add_theme_stylebox_override("normal", _box(FIELD if chosen else FRAME, INK if chosen else FRAME_DARK, 2, 8))
	button.add_theme_stylebox_override("hover", _box(FRAME.lightened(0.35), FRAME_DARK, 2, 8))
	button.add_theme_stylebox_override("pressed", _box(FRAME.darkened(0.12), INK, 2, 8))
	button.add_theme_stylebox_override("disabled", _box(FRAME, FRAME.darkened(0.15), 2, 8))
	button.add_theme_stylebox_override("focus", _box(Color.TRANSPARENT, INK, 2, 8))
	return button
