class_name IspSheet
extends "res://ui/sheets/sheet.gd"
## The ISP's leaflet: the plans in a printed table, the small print, and at the bottom a
## slip to tear off. The player ticks one box and posts it. Once posted, the slip is gone
## and a line in pen says what was ordered and when they come. Once the fibre is in, the
## plan in use is marked and the bottom of the leaflet is about changing plan.
##
## The sheet only asks. The words on the leaflet come from the "words" part of
## data/isp.json.

signal order_requested(plan_id: String)
signal change_requested(plan_id: String)
## The first plan for another place that the firm rents. `site` is its id.
signal line_requested(plan_id: String, site: String)
## The player phones in a second address.
signal extra_requested
signal note_requested(note_id: String)

const Dates := preload("res://ui/sheets/calendar_sheet.gd")
const Loose := preload("res://ui/sheets/loose_sheet.gd")

const NOTE_ID := "getting_online"
const GARAGE := "garage"
## The place that can have a line of its own once it is rented.
const OTHER := "office"
const MARK_COLUMN := 78.0
## The leaflet as it is posted, and the wider one with the second address on it.
const NARROW := 880.0
const WIDE := 1060.0
## The sheet's margins, left and right together.
const MARGINS := 60.0
const PLAN_COLUMNS: PackedFloat32Array = [150.0, 190.0, 0.0, 130.0]
## Who has to have written before a second address is any use, and the words for it. The
## leaflet's own words win over these.
const EXTRA_AFTER := "gittan"
const EXTRA_WORDS: Dictionary = {
	"extra_name": "One more address", "extra_line": "A second fixed public address on the same line, for two things that need the same port. In use the same evening you phone.",
	"extra_only": "only with {plan}", "extra_order": "Phone it in", "extra_ordered": "ordered, ours from {date}",
	"extra_active": "ours: {ip}",
}
const PLAN_HEADS: PackedStringArray = ["Plan", "Speed", "Address", "Per month"]

var _isp: Dictionary = {}
var _firm: Dictionary = {}
var _words: Dictionary = {}
var _band_label: Label
var _intro: Label
var _table: VBoxContainer
var _extra: VBoxContainer
var _extra_problem: Label
var _asked_extra: bool = false
var _extra_site: String = GARAGE     # whose second address is being phoned in
var _extra_box: Button               # on the slip: one more address together with the plan
var _extra_note: Label               # what that is for
var _just_posted: bool = false
var _fees: Label
var _small_print: Label
var _pen_note: Label
var _tear: TearLine
var _slip: VBoxContainer
var _slip_heading: Label
var _slip_line: Label
var _boxes: HBoxContainer
var _waiting: Label
var _status: Label
var _post: Button
var _sent_other := false   ## the slip for the other address was posted while the leaflet was open
var _post_mark: Control
var _group: ButtonGroup
var _shown_state: String = ""
var _where: HBoxContainer            # for which address, while there are two to order for
var _where_group: ButtonGroup
var _where_fee: Label
var _line_note: Label                # what the other address has
var _site: String = ""               # the address that is ticked


func _init() -> void:
	super()
	sheet_size = Vector2(880, 400)
	tilt_degrees = -0.6
	var note: Button = add_header_button("Reality note", "note")
	note.pressed.connect(func() -> void: note_requested.emit(NOTE_ID))

	var band := PanelContainer.new()
	# The green field of the cover, with the mark at the left end of it.
	var green: StyleBoxFlat = Paper.flat(PaperLooks.STADSNAT_GREEN, Paper.MARKER_BLACK, Vector4i(1, 1, 1, 1), 16.0, 4.0)
	green.content_margin_left = 190.0
	band.add_theme_stylebox_override("panel", green)
	band.custom_minimum_size.y = 46.0
	band.draw.connect(func() -> void: PaperLooks.stadsnat(band, Vector2(18, band.size.y * 0.5), 15.0, PaperLooks.GLOSS))
	content.add_child(band)
	_band_label = make_text("", "Heading")
	_band_label.add_theme_color_override("font_color", Paper.PAPER)
	_band_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	band.add_child(_band_label)
	_intro = make_text("")
	content.add_child(_intro)

	_table = VBoxContainer.new()
	_table.add_theme_constant_override("separation", 3)
	content.add_child(_table)
	_extra = VBoxContainer.new()
	_extra.add_theme_constant_override("separation", 3)
	content.add_child(_extra)
	_extra_problem = make_text("", "Problem")
	_extra_problem.visible = false
	content.add_child(_extra_problem)
	_fees = make_text("")
	content.add_child(_fees)
	_small_print = make_text("", "Small")
	_small_print.add_theme_font_size_override("font_size", 15)
	content.add_child(_small_print)
	_pen_note = make_text("", "Hand")
	_pen_note.add_theme_font_size_override("font_size", 26)
	content.add_child(_pen_note)

	_line_note = make_text("", "Hand")
	_line_note.add_theme_font_size_override("font_size", 26)
	content.add_child(_line_note)
	_tear = TearLine.new()
	_tear.paper = _paper
	_paper.resized.connect(_tear.queue_redraw)
	content.add_child(_tear)
	_slip = VBoxContainer.new()
	_slip.add_theme_constant_override("separation", 8)
	content.add_child(_slip)
	_slip_heading = make_heading("")
	_slip.add_child(_slip_heading)
	_slip_line = make_text("")
	_slip.add_child(_slip_line)
	_where = HBoxContainer.new()
	_where.add_theme_constant_override("separation", 26)
	_slip.add_child(_where)
	_boxes = HBoxContainer.new()
	_boxes.add_theme_constant_override("separation", 26)
	_slip.add_child(_boxes)
	_extra_box = SlipBox.new()
	_extra_box.name = "ExtraBox"
	_extra_box.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_extra_box.pressed.connect(func() -> void: _say("", false))
	_slip.add_child(_extra_box)
	_extra_note = make_text("", "Small")
	_slip.add_child(_extra_note)
	_where_fee = make_text("", "Small")
	_slip.add_child(_where_fee)
	_waiting = make_text("", "HandSmall")
	_waiting.add_theme_color_override("font_color", Paper.MARKER_BLACK)
	_waiting.add_theme_font_size_override("font_size", 26)
	_slip.add_child(_waiting)
	var last := HBoxContainer.new()
	last.add_theme_constant_override("separation", 14)
	_slip.add_child(last)
	_status = make_text("", "Small")
	_status.custom_minimum_size.y = 26.0
	_status.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	last.add_child(_status)
	_post = make_button("", "letter")
	_post_mark = _post.get_node("Mark") as Control
	_post.pressed.connect(_on_post)
	last.add_child(_post)


## Show the leaflet for the firm as it is now and open the sheet. `isp` is the parsed
## data/isp.json, `firm` the host's "firm". Call it again when the firm has changed.
func show_offer(isp: Dictionary, firm: Dictionary) -> void:
	_isp = isp
	_firm = firm.duplicate(true)
	_words = isp.get("words", {}) as Dictionary
	var fibre: Dictionary = firm.get("fibre", {}) as Dictionary
	var state: String = str(fibre.get("state", "none"))
	var keep_choice: String = _chosen() if state == _shown_state else ""
	var values: Dictionary = _values(fibre)
	var next_plan: String = str(fibre.get("next_plan", "")) if state == "installed" else ""
	var had_focus: Control = _focused()
	var focused_plan: String = str(had_focus.get_meta("plan", "")) if had_focus != null else ""

	set_title(_word("title", values))
	_set_line(_band_label, _word("heading", values))
	(_band_label.get_parent() as Control).visible = _band_label.visible
	_set_line(_small_print, _word("small_print", values))
	_extra.visible = _has_extra_line(state) or _office_can_have_extra()
	# With a second address on it the leaflet needs the room, and what the connection cost was paid long ago.
	_set_line(_intro, "" if _extra.visible else _word("intro", values))
	_set_line(_fees, _word("fees_monthly" if _extra.visible and _word("fees_monthly", {}) != "" else "fees", values))
	sheet_size.x = WIDE if _extra.visible else NARROW
	_fill_table(str(fibre.get("plan", "")) if state != "none" else "", state, next_plan)
	_fill_extra(fibre)

	var pen: String = ""
	if state == "ordered":
		# When they come is only known once somebody has rung them, and not while the slip is in the hand.
		_just_posted = is_open and (_just_posted or _shown_state == "none")
		pen = _word("posted" if _just_posted else "ordered", values)
	elif state == "installed":
		pen = _word("installed", values)
	_set_line(_pen_note, pen)

	# The bottom of the leaflet: the slip, nothing where it was torn off, or changing plan.
	_tear.look = {"ordered": "torn", "installed": "rule"}.get(state, "cut")
	_slip.visible = state != "ordered"
	_slip_heading.text = _word("change_heading" if state == "installed" else "slip_heading", values)
	_slip_heading.visible = _slip_heading.text != ""
	# Once a change is ordered the page says so in pen, and what a change costs still stands above. Both do not fit.
	_set_line(_slip_line, "" if next_plan != "" else _word("change_line" if state == "installed" else "slip_line", values))
	_set_line(_waiting, _change_ordered(fibre, next_plan) if next_plan != "" else "")
	_post.text = _word("change_post", values, "Phone and change") if state == "installed" else _word("slip_post", values, "Post the slip")
	_post_mark.set("icon", "phone" if state == "installed" else "letter")
	var for_other: bool = _where.visible and _site == OTHER
	_fill_where(state)
	_sent_other = is_open and (_sent_other or (for_other and not _where.visible))
	if _sent_other:
		# The slip is torn off. What it costs to change plan in the garage is not put in its place under the pointer.
		_tear.look = "torn"
		_slip.visible = false
	elif state == "installed" and not _where.visible and str(((_firm.get("lines", {}) as Dictionary).get(OTHER, {}) as Dictionary).get("state", "none")) != "none":
		_slip_heading.text = _word("change_heading_garage", values)
	if _where.visible and _site != GARAGE:
		# The slip for the other address, or for whichever is going to be ticked.
		_slip_heading.text = _word("slip_heading", values)
		_slip_heading.visible = _slip_heading.text != ""
		_post.text = _word("slip_post", values, "Post the slip")
		_post_mark.set("icon", "letter")
	if _where.visible:
		# What changing costs stands where the fee for the other address does: only one of them is ever true.
		_set_line(_slip_line, "")
		if _site == GARAGE:
			_where_fee.text = _word("change_line", values)
	_fill_boxes(str(fibre.get("plan", "")) if state == "installed" and not (_where.visible and _site != GARAGE) else "", keep_choice)
	if state != _shown_state:
		_say("", false)
	_shown_state = state
	# The keyboard starts at Close: a frame round one of the plans would look like a choice.
	# After that it stays where the player put it, also when the boxes are printed again.
	_first_focus = had_focus if had_focus != null and not had_focus.is_queued_for_deletion() and had_focus.is_visible_in_tree() else null
	if had_focus != null and str(had_focus.name).begins_with("ExtraOrder"):
		_first_focus = _extra.find_child(str(had_focus.name), true, false) as Control
	if focused_plan != "":
		for box: Node in _boxes.get_children():
			if _slip.visible and str(box.get_meta("plan", "")) == focused_plan:
				_first_focus = box as Control
	refit()
	open_sheet()
	_settle()


## The address stands on the slip only while there is one that has no line yet. In pen under the plans it says
## how it is going with the other one.
func _fill_where(state: String) -> void:
	for child: Node in _where.get_children():
		_where.remove_child(child)
		child.queue_free()
	var words: Dictionary = Loose.page_words("isp")
	var line: Dictionary = (_firm.get("lines", {}) as Dictionary).get(OTHER, {}) as Dictionary
	var line_state: String = str(line.get("state", "none"))
	var rented: bool = not str((_firm.get("office", {}) as Dictionary).get("state", "none")) in ["none", "offered"]
	_where.visible = rented and state == "installed" and line_state == "none"
	_set_line(_where_fee, "")
	var note: String = ""
	if rented and line_state in ["ordered", "active"]:
		note = Paper.fill(str(words["line_" + line_state]), {"place": words[OTHER], "plan": str(_values(line, str(line.get("plan", "")))["plan"]),
				"date": str(Dates.date_of(int(line.get("day", 0)), _firm)["text"])})
		var second: Dictionary = line.get("extra", {}) as Dictionary
		if str(second.get("state", "")) == "active":
			note += Paper.fill(str(words["line_extra"]), {"ip": str(second["ip"])})
	_set_line(_line_note, note)
	if not _where.visible:
		_site = ""
		return
	var caption := Label.new()
	caption.text = str(words["where"])
	caption.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_where.add_child(caption)
	_where_group = ButtonGroup.new()
	for site: String in [GARAGE, OTHER]:
		var box := SlipBox.new()
		box.text = str(words[site])
		box.set_meta("site", site)
		box.button_group = _where_group
		box.button_pressed = site == _site
		box.pressed.connect(_on_where.bind(site))
		_where.add_child(box)
	# The sentence that comes and goes has its room from the start, so that nothing under it moves.
	_where_fee.text = Paper.fill(str(words["fee"]), {"fee": Paper.kr(int(_isp.get("line_fee", 0)))}) if _site == OTHER else ""
	_where_fee.visible = true
	_where_fee.custom_minimum_size.y = 24.0


func _on_where(site: String) -> void:
	_say("", false)
	if site == _site:
		return
	_site = site
	show_offer(_isp, _firm)
	for box: Node in _where.get_children():
		if str(box.get_meta("site", "")) == site:
			(box as Control).grab_focus()


## The control of this sheet that has the keyboard, or null.
func _focused() -> Control:
	if not is_open or not is_inside_tree():
		return null
	var focused: Control = get_viewport().gui_get_focus_owner()
	return focused if focused != null and is_ancestor_of(focused) else null


## The change that has been phoned in: what, from when, and what the firm has until then.
func _change_ordered(fibre: Dictionary, next_plan: String) -> String:
	var today: int = int(_firm.get("day", 0))
	var starts: int = int(fibre.get("plan_day", today + 1))
	return "Ordered: %s from %s%s. Until then we have %s." % [_values(fibre, next_plan)["plan"],
			"tomorrow, " if starts == today + 1 else "", Dates.date_of(starts, _firm)["text"], _values(fibre)["plan"]]


## The host's answer to the slip or the phone call: {"ok", "code", "text", "field"}.
func show_result(reply: Dictionary) -> void:
	if _asked_extra:
		_asked_extra = false
		_say("", false)
		_set_line(_extra_problem, str(reply.get("text", "")) if not bool(reply.get("ok", false)) else "")
		refit()
		_settle()
		return
	_say(str(reply.get("text", "")), not bool(reply.get("ok", false)))
	refit()
	_settle()


## New lines only know how tall they are once they have their width. The paper is
## measured again when they do.
func _settle() -> void:
	if not is_inside_tree():
		return
	for i: int in 2:
		await get_tree().process_frame
		if not is_open:
			return
		_layout()


func _fill_table(plan_in_use: String, state: String, next_plan: String) -> void:
	for child: Node in _table.get_children():
		_table.remove_child(child)
		child.queue_free()
	var heads := HBoxContainer.new()
	heads.add_theme_constant_override("separation", 12)
	_table.add_child(heads)
	heads.add_child(_cell("", MARK_COLUMN, "Small"))
	for index: int in PLAN_HEADS.size():
		heads.add_child(_cell(PLAN_HEADS[index], PLAN_COLUMNS[index], "Small", index == 3))
	var heavy := HSeparator.new()
	heavy.add_theme_stylebox_override("separator", _rule(Paper.MARKER_BLACK, 2))
	heavy.add_theme_constant_override("separation", 4)
	_table.add_child(heavy)

	var plan_words: Dictionary = _words.get("plans", {}) as Dictionary
	for entry: Variant in _isp.get("plans", []) as Array:
		var plan: Dictionary = entry as Dictionary
		var plan_id: String = str(plan.get("id", ""))
		var mine: bool = plan_id == plan_in_use
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		_table.add_child(row)
		# The plan that was ordered has a tick in pen in front of it, and a word under that.
		var slot := Control.new()
		slot.custom_minimum_size = Vector2(MARK_COLUMN, 28)
		row.add_child(slot)
		if mine:
			var tick: Control = Icon.new("tick", Paper.TICK_GREEN, 32.0)
			tick.position = Vector2(22, -5)
			slot.add_child(tick)
		row.add_child(_cell(str(plan.get("name", plan_id)), PLAN_COLUMNS[0], "Heading"))
		row.add_child(_cell("%d/%d Mbit/s" % [int(plan.get("down", 0)), int(plan.get("up", 0))], PLAN_COLUMNS[1], "Mono"))
		row.add_child(_cell(_word("address_fixed" if bool(plan.get("fixed", false)) else "address_changes", {}), PLAN_COLUMNS[2], ""))
		row.add_child(_cell(Paper.kr(int(plan.get("price", 0))), PLAN_COLUMNS[3], "Mono", true))
		var sentence: String = str(plan_words.get(plan_id, ""))
		var mine_word: String = _word("yours" if state == "installed" else "yours_ordered", {}) if mine else ""
		if plan_id == next_plan:
			mine_word = _word("yours_ordered", {})
		if sentence != "" or mine_word != "":
			var under := HBoxContainer.new()
			under.add_theme_constant_override("separation", 12)
			_table.add_child(under)
			var pen: Label = _cell(mine_word, MARK_COLUMN, "HandSmall")
			pen.add_theme_color_override("font_color", Paper.MARKER_BLACK)
			pen.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			pen.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
			under.add_child(pen)
			var words: Label = make_text(sentence, "Small")
			# Its real width from the start, so its height is right from the start.
			words.custom_minimum_size.x = sheet_size.x - MARGINS - MARK_COLUMN - 12.0
			under.add_child(words)
		var thin := HSeparator.new()
		thin.add_theme_stylebox_override("separator", _rule(Paper.PAPER_DARK, 1))
		thin.add_theme_constant_override("separation", 6)
		_table.add_child(thin)


## The second address: a line of its own under the plans, from the day somebody needs it.
func _fill_extra(fibre: Dictionary) -> void:
	for child: Node in _extra.get_children():
		_extra.remove_child(child)
		child.queue_free()
	var offer: Dictionary = _isp.get("extra", {}) as Dictionary
	if not _extra.visible:
		_set_line(_extra_problem, "")
		return
	if _has_extra_line(_state_of(fibre)):
		_add_extra(GARAGE, _extra_word("extra_name", {}), offer, fibre.get("extra", {}) as Dictionary, bool(fibre.get("fixed", false)))
	if _office_can_have_extra():
		_add_extra(OTHER, _word("extra_name_at", {"place": Loose.page_words("isp")[OTHER]}), offer, _office_line().get("extra", {}) as Dictionary, true)


func _state_of(fibre: Dictionary) -> String:
	return str(fibre.get("state", "none"))


## One line's second address, and the button to phone it in with while it has none.
func _add_extra(site: String, caption: String, offer: Dictionary, extra: Dictionary, fixed: bool) -> void:
	var have: String = str(extra.get("state", "none"))
	if have != "none" and site == _extra_site:
		_set_line(_extra_problem, "")
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	_extra.add_child(row)
	var slot := Control.new()
	slot.custom_minimum_size = Vector2(MARK_COLUMN, 28)
	row.add_child(slot)
	if have == "active":
		var tick: Control = Icon.new("tick", Paper.TICK_GREEN, 32.0)
		tick.position = Vector2(22, -5)
		slot.add_child(tick)
	row.add_child(_cell(caption, 0.0, "Heading"))
	row.add_child(_cell(Paper.kr(int(offer.get("price", 0))), PLAN_COLUMNS[3], "Mono", true))
	var under := HBoxContainer.new()
	under.add_theme_constant_override("separation", 12)
	_extra.add_child(under)
	var gap := Control.new()
	gap.custom_minimum_size.x = MARK_COLUMN
	under.add_child(gap)
	var words: Label = make_text(_extra_word("extra_line", {}) if site == GARAGE else _word("extra_line_at", {}), "Small")
	words.custom_minimum_size.x = sheet_size.x - MARGINS - MARK_COLUMN - 24.0 - 250.0
	under.add_child(words)

	var pen: String = ""
	match have:
		"ordered":
			pen = _extra_word("extra_ordered", {"date": Dates.date_of(int(extra.get("day", 0)), _firm)["short"]})
		"active":
			pen = _extra_word("extra_active", {"ip": str(extra.get("ip", ""))})
		_:
			if not fixed:
				pen = _extra_word("extra_only", {"plan": _fixed_plan()})
	if pen != "":
		var note: Label = make_text(pen, "HandSmall")
		note.add_theme_color_override("font_color", Paper.MARKER_BLACK)
		note.add_theme_font_size_override("font_size", 25)
		note.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		note.size_flags_horizontal = Control.SIZE_FILL
		note.custom_minimum_size.x = 250.0
		under.add_child(note)
	else:
		var order: Button = make_button(_extra_word("extra_order", {}), "phone")
		order.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		order.name = "ExtraOrder" if site == GARAGE else "ExtraOrderOffice"
		order.pressed.connect(func() -> void:
			if is_double_click():
				return
			_set_line(_extra_problem, "")
			_asked_extra = true
			_extra_site = site
			extra_requested.emit())
		var right := HBoxContainer.new()
		right.custom_minimum_size.x = 250.0
		right.alignment = BoxContainer.ALIGNMENT_END
		right.add_child(order)
		under.add_child(right)
	var thin := HSeparator.new()
	thin.add_theme_stylebox_override("separator", _rule(Paper.PAPER_DARK, 1))
	thin.add_theme_constant_override("separation", 6)
	_extra.add_child(thin)


## Whoever has a fixed address can have one more. Without one it is only told of once somebody needs it.
func _has_extra_line(state: String) -> bool:
	var customer: Dictionary = (_firm.get("customers", {}) as Dictionary).get(EXTRA_AFTER, {}) as Dictionary
	return _isp.has("extra") and state == "installed" and (bool((_firm.get("fibre", {}) as Dictionary).get("fixed", false)) or str(customer.get("state", "none")) != "none")


func _office_line() -> Dictionary:
	return (_firm.get("lines", {}) as Dictionary).get(OTHER, {}) as Dictionary


func _office_can_have_extra() -> bool:
	return _isp.has("extra") and _is_fixed(str(_office_line().get("plan", "")))


func _is_fixed(plan_id: String) -> bool:
	return (_isp.get("plans", []) as Array).any(func(plan: Dictionary) -> bool: return str(plan["id"]) == plan_id and bool(plan.get("fixed", false)))


## The host is told with the plan whether the box for one more address is ticked.
func wants_extra() -> bool:
	return _slip.visible and _extra_box.visible and not _extra_box.disabled and _extra_box.button_pressed


## Whose line the phone call about one more address is for.
func extra_site() -> String:
	return _extra_site


## The box for one more address. It can only be ticked with a plan that has a fixed one, and it says so. It is not
## there when no such plan is on the slip, or the garage has its second address already.
func _show_extra_box() -> void:
	var sold: bool = _boxes.get_children().any(func(box: Node) -> bool: return _is_fixed(str(box.get_meta("plan", ""))))
	var for_garage: bool = not (_where.visible and _site == OTHER)
	var has_one: bool = for_garage and str(((_firm.get("fibre", {}) as Dictionary).get("extra", {}) as Dictionary).get("state", "none")) != "none"
	# While two addresses stand on the slip it keeps its room, so that nothing moves when the other one is ticked.
	_extra_box.visible = _isp.has("extra") and (_where.visible or (sold and not has_one))
	var may: bool = _is_fixed(_chosen())
	_extra_box.disabled = not may
	if not may:
		_extra_box.button_pressed = false
	_extra_box.text = _word("slip_extra" if may else "slip_extra_only", {"extra_price": Paper.kr(int((_isp.get("extra", {}) as Dictionary).get("price", 0))), "plan": _fixed_plan()})
	_extra_box.queue_redraw()
	# Where the price of a second address stands in the table, it says there what it is for.
	_set_line(_extra_note, _word("slip_extra_note", {}) if _extra_box.visible and not _extra.visible else "")


## The first plan on the leaflet that has an address that stays.
func _fixed_plan() -> String:
	for entry: Variant in _isp.get("plans", []) as Array:
		if bool((entry as Dictionary).get("fixed", false)):
			return str((entry as Dictionary).get("name", ""))
	return ""


func _extra_word(key: String, values: Dictionary) -> String:
	return _word(key, values, str(EXTRA_WORDS[key]))


func _fill_boxes(plan_in_use: String, keep_choice: String) -> void:
	for child: Node in _boxes.get_children():
		_boxes.remove_child(child)
		child.queue_free()
	_group = ButtonGroup.new()
	_group.allow_unpress = true
	for entry: Variant in _isp.get("plans", []) as Array:
		var plan: Dictionary = entry as Dictionary
		var plan_id: String = str(plan.get("id", ""))
		# The plan the firm already has is not one to change to.
		if plan_id == plan_in_use:
			continue
		var box := SlipBox.new()
		box.text = "%s, %s" % [str(plan.get("name", plan_id)), Paper.kr(int(plan.get("price", 0)))]
		box.set_meta("plan", plan_id)
		box.button_group = _group
		box.button_pressed = plan_id == keep_choice
		box.pressed.connect(func() -> void:
			_say("", false)
			_show_extra_box())
		_boxes.add_child(box)
	_show_extra_box()


## The plan whose box is ticked, "" for none.
func _chosen() -> String:
	if _group == null:
		return ""
	var pressed: BaseButton = _group.get_pressed_button()
	return str(pressed.get_meta("plan", "")) if pressed != null else ""


func _on_post() -> void:
	var plan_id: String = _chosen()
	if plan_id == "":
		_say(_word("slip_none", {}, "No box is ticked."), true)
		refit()
		return
	if _where.visible and _site == "":
		_say(str(Loose.page_words("isp")["none"]), true)
		refit()
		return
	_say("", false)
	_asked_extra = false
	if _where.visible and _site == OTHER:
		if not is_double_click():
			line_requested.emit(plan_id, OTHER)
		return
	if _shown_state == "installed":
		change_requested.emit(plan_id)
	else:
		order_requested.emit(plan_id)


func _say(text: String, problem: bool) -> void:
	_status.text = text
	_status.theme_type_variation = "Problem" if problem else "Small"


## What the words on the leaflet may point at: {connection_fee}, {change_fee}, {plan},
## {price}, {date}, {day}.
func _values(fibre: Dictionary, plan_id: String = "") -> Dictionary:
	var wanted: String = plan_id if plan_id != "" else str(fibre.get("plan", ""))
	var plan_name: String = wanted
	var price: int = int(fibre.get("price", 0))
	for entry: Variant in _isp.get("plans", []) as Array:
		if str((entry as Dictionary).get("id", "")) == wanted:
			plan_name = str((entry as Dictionary).get("name", wanted))
			price = int((entry as Dictionary).get("price", price))
	var install: Dictionary = Dates.date_of(int(fibre.get("install_day", 0)), _firm)
	return {
		"connection_fee": Paper.kr(int(_isp.get("connection_fee", 0))),
		"change_fee": Paper.kr(int(_isp.get("plan_change_fee", _isp.get("change_fee", 0)))),
		"plan": plan_name, "price": Paper.kr(price),
		"date": str(install["text"]), "day": str(install["short"]),
	}


func _word(key: String, values: Dictionary, fallback: String = "") -> String:
	return Paper.fill(str(_words.get(key, fallback)), values)


func _set_line(label: Label, text: String) -> void:
	label.text = text
	label.visible = text != ""


func _cell(text: String, width: float, variation: String, right: bool = false) -> Label:
	var label := Label.new()
	label.text = text
	if variation != "":
		label.theme_type_variation = variation
	if width > 0.0:
		label.custom_minimum_size.x = width
	else:
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		label.clip_text = true
		label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	if right:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	label.size_flags_vertical = Control.SIZE_SHRINK_END
	return label


func _rule(colour: Color, thickness: int) -> StyleBoxLine:
	var rule := StyleBoxLine.new()
	rule.color = colour
	rule.thickness = thickness
	return rule


## A printed box on the slip. A click puts a tick in it in pen, and takes it out of the
## others.
class SlipBox:
	extends Button

	const BoxPaper := preload("res://ui/paper_theme.gd")
	const BoxIcon := preload("res://ui/marker_icon.gd")

	func _init() -> void:
		toggle_mode = true
		alignment = HORIZONTAL_ALIGNMENT_LEFT
		var room: StyleBoxFlat = BoxPaper.flat(BoxPaper.PAPER, BoxPaper.PAPER, Vector4i(0, 0, 0, 0), 14.0, 8.0, false)
		room.content_margin_left = 44.0
		var lit: StyleBoxFlat = room.duplicate() as StyleBoxFlat
		lit.draw_center = true
		lit.bg_color = BoxPaper.PAPER_LIGHT
		for state: String in ["normal", "pressed", "disabled"]:
			add_theme_stylebox_override(state, room)
		for state: String in ["hover", "hover_pressed"]:
			add_theme_stylebox_override(state, lit)
		# Where the keyboard is: a line under the words, as on the other tick boxes in the game.
		# A frame looked like the plan had been chosen.
		add_theme_stylebox_override("focus", BoxPaper.flat(BoxPaper.PAPER, BoxPaper.PENCIL, Vector4i(0, 0, 0, 2), 0.0, 0.0, false))
		toggled.connect(func(_on: bool) -> void: queue_redraw())

	func _draw() -> void:
		var top: float = size.y * 0.5 - 13.0
		draw_rect(Rect2(8.0, top, 26.0, 26.0), BoxPaper.PAPER if disabled else BoxPaper.PAPER_LIGHT, true)
		draw_rect(Rect2(8.5, top + 0.5, 25.0, 25.0), BoxPaper.PENCIL if disabled else BoxPaper.MARKER_BLACK, false, 1.0 if disabled else 2.0)
		if not button_pressed:
			return
		for stroke: PackedVector2Array in BoxIcon.strokes_for("tick"):
			var line := PackedVector2Array()
			for point: Vector2 in stroke:
				line.append(Vector2(4.0, top - 12.0) + point * 40.0)
			draw_polyline(line, BoxPaper.TICK_GREEN, 3.5, true)


## The line across the leaflet above its last part. While the slip is there: dashes and
## a pair of scissors. Once it has been torn off: the leaflet ends
## in a ragged edge. Above "change plan": a printed rule.
class TearLine:
	extends Control

	const LinePaper := preload("res://ui/paper_theme.gd")
	const LineIcon := preload("res://ui/marker_icon.gd")

	## "cut", "torn" or "rule".
	var look: String = "cut":
		set(value):
			look = value
			custom_minimum_size.y = 34.0 if look == "torn" else 26.0
			if paper != null and look != "torn":
				paper.torn = PackedVector2Array()
			queue_redraw()
	## The sheet of paper this line lies on. It ends at the torn edge.
	var paper: PaperBack

	func _init() -> void:
		custom_minimum_size = Vector2(200, 26)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var y: float = size.y * 0.5
		if look == "rule":
			draw_line(Vector2(0, y), Vector2(size.x, y), LinePaper.MARKER_BLACK, 2.0)
			return
		if look == "torn":
			_tear_off(y)
			return
		var at: float = 38.0
		while at < size.x:
			draw_line(Vector2(at, y), Vector2(minf(at + 12.0, size.x), y), LinePaper.MARKER_BLACK, 1.5)
			at += 20.0
		for stroke: PackedVector2Array in LineIcon.strokes_for("scissors"):
			var line := PackedVector2Array()
			for point: Vector2 in stroke:
				line.append(Vector2(2.0, y - 13.0) + point * 26.0)
			draw_polyline(line, LinePaper.MARKER_BLACK, 2.0, true)

	func _tear_off(y: float) -> void:
		if paper == null or not paper.is_inside_tree():
			return
		var height: float = (paper.get_global_transform().affine_inverse() * (get_global_transform() * Vector2(0, y))).y
		var edge := PackedVector2Array()
		var rip := RandomNumberGenerator.new()
		rip.seed = 2008
		var x: float = 0.0
		while x < paper.size.x:
			edge.append(Vector2(x, height + rip.randf_range(-5.0, 5.0)))
			x += rip.randf_range(7.0, 24.0)
		edge.append(Vector2(paper.size.x, height + 2.0))
		paper.torn = edge
