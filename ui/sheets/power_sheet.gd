class_name PowerSheet
extends "res://ui/sheets/sheet.gd"
## The power strip above the bench, seen by torch light, the night the mains are
## dead. Every lead has a strip of tape with a name on it, and its plug sits in its socket
## or lies above it. The strip's own lead goes down to the generator's panel. Beside that a
## folding rule is laid out: one piece of tape for each thing that is plugged in, as long as
## it draws, against the line for what the generator can give.
##
## The sheet only asks. A plug moves when the new state comes with update_strip(), and the
## answer comes with show_result(), in either order.

signal plug_requested(thing: String, on: bool)
signal note_requested(note_id: String)

const HIGH := 880.0
const DRAWING := Vector2(1180.0, 612.0)
const BOARD_HIGH := 366.0
## The plastic at each end of the strip, outside the sockets.
const END_LEFT := 50.0
const END_RIGHT := 22.0
const RULE_AT := Vector2(384.0, 440.0)
const SITUATIONS: PackedStringArray = ["no_lead", "stopped", "running", "tripped", "wall"]

var _words: Dictionary = {}
var _night: Dictionary = {}
var _things: Array = []
var _capacity: int = 0
var _note: Button
var _head: Label
var _next: Label
var _drawing: Control
var _strip: StripBack
var _panel: GeneratorPanel
var _leads: PlugLead
var _row: Control
var _plugs: Dictionary = {}      # thing -> PlugSpot, in the order of the strip
var _verdict_mark: Control
var _verdict: Label
var _rule: FoldingRule
var _about: Label
var _said: Label
var _asked_at: Dictionary = {}   # thing -> when it was last asked for
var _last_plug: String = ""


func _init() -> void:
	super()
	sheet_size = Vector2(1240, HIGH)
	_note = add_header_button("Reality note", "note")
	_note.pressed.connect(func() -> void: note_requested.emit("backup_power"))
	_head = make_heading("")
	content.add_child(_head)
	_next = make_text("")
	# Two lines, always, so the plugs never move under the mouse.
	_next.custom_minimum_size.y = 58.0
	content.add_child(_next)

	_drawing = Control.new()
	_drawing.custom_minimum_size = DRAWING
	_drawing.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_drawing.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(_drawing)
	_drawing.add_child(WorkTop.new())
	_strip = StripBack.new()
	_drawing.add_child(_strip)
	_panel = GeneratorPanel.new()
	_drawing.add_child(_panel)
	_leads = PlugLead.new()
	_drawing.add_child(_leads)
	_row = Control.new()
	_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_drawing.add_child(_row)

	_verdict_mark = Icon.new("tick", Paper.TICK_GREEN, 30.0)
	_verdict_mark.position = RULE_AT + Vector2(0.0, -45.0)
	_drawing.add_child(_verdict_mark)
	_verdict = Label.new()
	_verdict.theme_type_variation = "Heading"
	_verdict.add_theme_font_size_override("font_size", 25)
	_verdict.position = RULE_AT + Vector2(42.0, -47.0)
	_drawing.add_child(_verdict)
	_rule = FoldingRule.new()
	_rule.position = RULE_AT
	_drawing.add_child(_rule)
	_about = make_text("")
	_about.position = RULE_AT + Vector2(0.0, 118.0)
	_about.size = Vector2(FoldingRule.WIDE, 54.0)
	_drawing.add_child(_about)

	_said = make_text("", "Small")
	_said.custom_minimum_size.y = 26.0
	content.add_child(_said)


## Open the sheet. `words` is data/power.json. `night` is {"running", "tripped", "outlet",
## "plugs", "wall", "surged"}, and "missing", what the customers need that has no plug in, with "take_out", what
## has to come out first. Without "rolled" the generator is not here yet. `things` [{"id", "label", "watts", "in", "sockets"}, ...] in the order of the strip.
func show_strip(words: Dictionary, night: Dictionary, things: Array, capacity: int) -> void:
	_words = words
	set_title(_word("title"))
	if not is_open:
		_asked_at.clear()
		_last_plug = ""
		_say("", false)
	_take(night, things, capacity, is_open)
	if not is_open:
		_first_focus = _plugs.values()[0] as Control if not _plugs.is_empty() else null
		open_sheet()


## A new state while the sheet is open. The focus stays where the player has it.
func update_strip(night: Dictionary, things: Array, capacity: int) -> void:
	_take(night, things, capacity, is_open)


## The host's answer to the last plug: {"ok", "text"?, "tripped"?, "watts"?, "capacity"?}.
func show_result(reply: Dictionary) -> void:
	var text: String = str(reply.get("text", ""))
	if not bool(reply.get("ok", false)):
		_say(text if text != "" else _word("result_no"), true)
	elif bool(reply.get("tripped", false)):
		_say(text if text != "" else Paper.fill(_word("result_tripped"), {
			"watts": _watts(int(reply.get("watts", _sum()))), "capacity": _watts(int(reply.get("capacity", _capacity)))}), true)
	else:
		_say(text, false)
	refit()


# ---------------------------------------------------------------------------
# Showing the state

func _take(night: Dictionary, things: Array, capacity: int, moving: bool) -> void:
	_night = night.duplicate(true)
	_things = things.duplicate(true)
	_capacity = capacity
	var ids: Array = _things.map(func(thing: Dictionary) -> String: return str(thing.get("id", "")))
	if ids != _plugs.keys():
		_lay_out(ids)
		moving = false
	_show_generator(bool(_night.get("rolled", true)))
	var live: bool = _situation() == "running"
	for thing: Dictionary in _things:
		var spot: PlugSpot = _plugs[str(thing.get("id", ""))]
		spot.called = str(thing.get("label", ""))
		spot.watts = int(thing.get("watts", 0))
		spot.watts_text = _watts(spot.watts)
		spot.move_to(_is_in(thing), moving)
		spot.queue_redraw()
	_strip.live = live
	_strip.queue_redraw()
	_panel.state = "running" if bool(_night.get("running", false)) and not bool(_night.get("tripped", false)) \
			else "tripped" if bool(_night.get("tripped", false)) or _situation() == "wall" else "stopped"
	_panel.tag = str((_words.get("state_tag", {}) as Dictionary).get(_panel.state, ""))
	_panel.queue_redraw()
	_leads.outlet = int(_night.get("outlet", 0))
	_leads.queue_redraw()
	_write()


## Before Jocke's generator stands on the drive there is only the strip here: nothing to add up, and nobody has
## said what the watts are for.
func _show_generator(there: bool) -> void:
	for part: Control in [_note, _panel, _leads, _verdict_mark, _verdict, _rule]:
		part.visible = there
	_about.position = RULE_AT + Vector2(0.0, 118.0) if there else Vector2(2.0, BOARD_HIGH + 22.0)
	_drawing.custom_minimum_size.y = DRAWING.y if there else BOARD_HIGH + 78.0
	var high: float = HIGH if there else HIGH - (DRAWING.y - BOARD_HIGH - 78.0)
	if high != sheet_size.y:
		sheet_size.y = high
		_layout.call_deferred()  # what is hidden now has not left the paper yet


## The strip has the sockets of the one on the wall, and every plug sits in the one it has there.
## PC-1 has two, for itself and its screen, and they are pulled as one.
func _lay_out(ids: Array) -> void:
	var held: String = ""
	for id: String in _plugs:
		var old: PlugSpot = _plugs[id]
		if old.has_focus():
			held = id
		_row.remove_child(old)
		old.queue_free()
	_plugs.clear()
	var count: int = NightCall.new().socket_count()
	var pitch: float = floorf((DRAWING.x - 40.0 - END_LEFT - END_RIGHT) / float(count))
	var wide: float = pitch * float(count) + END_LEFT + END_RIGHT
	_strip.body = Rect2(roundf(maxf(34.0, (DRAWING.x - wide) * 0.5)), PlugSpot.STRIP_TOP, wide, PlugSpot.STRIP_HIGH)
	_leads.from = Vector2(_strip.body.position.x, _strip.body.get_center().y)
	_strip.sockets.clear()
	for i: int in count:
		_strip.sockets.append(Vector2(_strip.body.position.x + END_LEFT + pitch * (float(i) + 0.5), PlugSpot.STRIP_TOP + PlugSpot.STRIP_HIGH * 0.5 - 2.0))
	for i: int in ids.size():
		var sockets: Array = _things[i].get("sockets", [i]) as Array
		var spot := PlugSpot.new(ids[i], i, pitch, sockets.size())
		spot.position = Vector2(_strip.body.position.x + END_LEFT + pitch * float(sockets[0]), 0.0)
		spot.pressed.connect(_on_plug.bind(ids[i]))
		# One plug is marked at a time, whether it is the mouse or the keys that point at it.
		spot.mouse_entered.connect(func() -> void:
			if is_open:
				spot.grab_focus())
		spot.focus_exited.connect(_write_about)
		spot.focus_entered.connect(func() -> void:
			_last_plug = spot.id
			_close_button.focus_neighbor_bottom = _close_button.get_path_to(spot)
			_write_about())
		_row.add_child(spot)
		_plugs[ids[i]] = spot
	_join_up()
	if held != "" and not _plugs.is_empty() and is_open:
		((_plugs[held] if _plugs.has(held) else _plugs.values()[0]) as Control).grab_focus()


## Left and right go along the strip and round its ends, up goes to Close.
func _join_up() -> void:
	var row: Array = _plugs.values()
	for i: int in row.size():
		var spot: Control = row[i]
		spot.focus_neighbor_left = spot.get_path_to(row[(i - 1 + row.size()) % row.size()] as Control)
		spot.focus_neighbor_right = spot.get_path_to(row[(i + 1) % row.size()] as Control)
		spot.focus_neighbor_top = spot.get_path_to(_close_button)
		spot.focus_neighbor_bottom = NodePath(".")
	if not row.is_empty():
		_close_button.focus_neighbor_bottom = _close_button.get_path_to(row[0] as Control)


func _write() -> void:
	var sum: int = _sum()
	var over: int = sum - _capacity
	var values: Dictionary = {"sum": _watts(sum), "over": _watts(over), "left": _watts(-over),
			"capacity": _watts(_capacity), "outlet": int(_night.get("outlet", 0))}
	var now: Dictionary = _words.get(_situation(), {}) as Dictionary
	_head.text = str(now.get("head", ""))
	_next.text = _needed(values) if over <= 0 and _misses_a_plug() else \
			Paper.fill(str(now.get("over" if over > 0 else "empty" if now.has("empty") and _none_in() else "fits", "")), values)
	_verdict.text = Paper.fill(_word("sum_over" if over > 0 else "sum_full" if over == 0 else "sum_none" if _none_in() else "sum_fits"), values)
	_verdict_mark.set("icon", "cross" if over > 0 else "dash" if _none_in() else "tick")
	_verdict_mark.set("colour", Paper.FAULT_RED if over > 0 else Paper.MARKER_BLACK if _none_in() else Paper.TICK_GREEN)
	_rule.capacity = _capacity
	_rule.limit_text = Paper.fill(_word("limit"), values)
	_rule.pieces.clear()
	var all: int = 0
	for thing: Dictionary in _things:
		all += int(thing.get("watts", 0))
		if _is_in(thing):
			_rule.pieces.append({"id": str(thing.get("id", "")), "label": str(thing.get("label", "")), "watts": int(thing.get("watts", 0))})
	_rule.longest = maxi(all, roundi(float(_capacity) * 1.15))
	_write_about()


## Whether a plug that the customers need is the next thing to do, as it is on the step card then.
func _misses_a_plug() -> bool:
	return str(_night.get("missing", "")) != "" and _situation() in ["stopped", "running", "tripped"] and not _none_in()


func _needed(values: Dictionary) -> String:
	var lines: Dictionary = _words["needed"]
	values = values.merged({"missing": str(_night["missing"]), "out": str(_night.get("take_out", ""))})
	var line: String = Paper.fill(str(lines["fits" if str(values["out"]) == "" else "full"]), values)
	return line if _situation() == "running" else Paper.fill(str(lines["then"]), {"line": line})


## The line about the plug that is pointed at.
func _write_about() -> void:
	var spot: PlugSpot = null
	for id: String in _plugs:
		var one: PlugSpot = _plugs[id]
		if one.has_focus():
			spot = one
	_rule.pointed = spot.id if spot != null else ""
	_rule.queue_redraw()
	var lines: Dictionary = _words.get("about", {}) as Dictionary
	if spot == null:
		_about.text = str(lines.get("none", ""))
		return
	var sum: int = _sum()
	var before: bool = _situation() == "before"
	var key: String = "in" if sum <= _capacity or before else "in_over"
	var then: int = sum - spot.watts
	if not spot.is_in:
		then = sum + spot.watts
		key = "out_before" if before else "out_over" if then > _capacity else "out"
	_about.text = Paper.fill(str(lines.get(key, "")), {"watts": _watts(spot.watts), "sum": _watts(then),
			"over": _watts(then - _capacity), "label": spot.called})


func _situation() -> String:
	if not bool(_night.get("rolled", true)):
		return "before"
	if bool(_night.get("surged", false)) and bool(_night.get("wall", false)):
		return "wall"
	if int(_night.get("outlet", 0)) == 0:
		return "no_lead"
	if bool(_night.get("tripped", false)):
		return "tripped"
	return "running" if bool(_night.get("running", false)) else "stopped"


func _is_in(thing: Dictionary) -> bool:
	var plugs: Dictionary = _night.get("plugs", {}) as Dictionary
	return bool(plugs.get(str(thing.get("id", "")), thing.get("in", false)))


func _none_in() -> bool:
	return not _things.any(_is_in)


func _sum() -> int:
	var sum: int = 0
	for thing: Dictionary in _things:
		if _is_in(thing):
			sum += int(thing.get("watts", 0))
	return sum


# ---------------------------------------------------------------------------
# What the player does

func _on_plug(id: String) -> void:
	# Several plugs are pulled in a row, so only a second click on the same one is dropped.
	var now: int = Time.get_ticks_msec()
	if now - int(_asked_at.get(id, -DOUBLE_CLICK_MS)) < DOUBLE_CLICK_MS:
		return
	_asked_at[id] = now
	_say("", false)
	plug_requested.emit(id, not (_plugs[id] as PlugSpot).is_in)


func _say(text: String, problem: bool) -> void:
	_said.text = text
	_said.theme_type_variation = "Problem" if problem else "Small"


func _word(key: String) -> String:
	return str(_words.get(key, ""))


func _watts(amount: int) -> String:
	return Paper.fill(_word("watts"), {"n": Paper.number(amount)})


# ---------------------------------------------------------------------------
# Drawing

## A flat shape with a thin dark line round it.
static func shape(on: CanvasItem, points: PackedVector2Array, fill: Color, edge: Color = Paper.MARKER_BLACK, line: float = 1.5) -> void:
	on.draw_colored_polygon(points, fill)
	var round_it: PackedVector2Array = points.duplicate()
	round_it.append(points[0])
	on.draw_polyline(round_it, edge, line, true)


static func moved(points: PackedVector2Array, by: Vector2) -> PackedVector2Array:
	var out := PackedVector2Array()
	for point: Vector2 in points:
		out.append(point + by)
	return out


## A lead from `a` to `b`. It leaves each end the way it is pushed.
static func lead_path(a: Vector2, push_a: Vector2, b: Vector2, push_b: Vector2) -> PackedVector2Array:
	var path := PackedVector2Array()
	for i: int in 25:
		path.append(a.bezier_interpolate(a + push_a, b + push_b, b, float(i) / 24.0))
	return path


static func draw_lead(on: CanvasItem, path: PackedVector2Array, colour: Color, wide: float) -> void:
	on.draw_polyline(moved(path, Vector2(3.0, 4.0)), Paper.SHADOW, wide, true)
	on.draw_polyline(path, colour.darkened(0.45), wide, true)
	on.draw_polyline(path, colour, wide - 3.0, true)


## A strip of masking tape, torn at both ends and not put on level.
static func tape(area: Rect2, seed_number: int) -> PackedVector2Array:
	var hand := RandomNumberGenerator.new()
	hand.seed = 900 + seed_number
	var lean: float = hand.randf_range(-2.5, 2.5)
	var strip := PackedVector2Array()
	for i: int in 5:
		var far: float = float(i) / 4.0
		strip.append(Vector2(area.end.x + hand.randf_range(-3.0, 1.5), lerpf(area.position.y, area.end.y, far) + lean))
	for i: int in 5:
		var far: float = float(i) / 4.0
		strip.append(Vector2(area.position.x + hand.randf_range(-1.5, 3.0), lerpf(area.end.y, area.position.y, far) - lean))
	return strip


static func wide_of(font: Font, text: String, side: int) -> float:
	return font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, side).x


## A Schuko socket: 39 mm across the well, pins 19 mm apart, earth clips at top and bottom.
static func draw_socket(on: CanvasItem, at: Vector2, scale: float) -> void:
	on.draw_circle(at, 43.0 * scale, Color("a8a497"), true, -1.0, true)
	on.draw_circle(at, 39.0 * scale, Color("2d2f31"), true, -1.0, true)
	on.draw_arc(at, 39.0 * scale, 0.0, TAU, 40, Paper.MARKER_BLACK, 1.5, true)
	# The far wall of the well is the only part the torch does not reach.
	on.draw_arc(at, 34.5 * scale, PI * 1.08, PI * 1.92, 24, Color("191a1b"), 7.0 * scale, true)
	for side: float in [-1.0, 1.0]:
		on.draw_circle(at + Vector2(19.0 * side, 0.0) * scale, 5.6 * scale, Color("08090a"), true, -1.0, true)
		on.draw_arc(at + Vector2(19.0 * side, 0.0) * scale, 5.6 * scale, 0.2, PI - 0.2, 10, Color("55585a"), 1.2, true)
		on.draw_rect(Rect2(at + Vector2(-4.5, 34.5 * side - 5.0) * scale, Vector2(9.0, 10.0) * scale), Color("b9bcb8"), true)


## The worktop by torch light. The torch lies to the left, so the light ends in one curved
## edge at the far side.
class WorkTop:
	extends Control

	const LIT := Color("b98a56")
	const DIM := Color("a17648")
	const DARK := Color("8a643c")

	func _init() -> void:
		size = Vector2(DRAWING.x, BOARD_HIGH)
		clip_contents = true
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), DARK, true)
		_draw_light(Vector2(1010.0, 640.0), DIM)
		_draw_light(Vector2(955.0, 560.0), LIT)
		# Staves of the laminate, glued side by side, and the grain that runs along them.
		var hand := RandomNumberGenerator.new()
		hand.seed = 71
		var y: float = 27.0
		while y < size.y:
			draw_line(Vector2(0.0, y), Vector2(size.x, y), Color(0.24, 0.15, 0.07, 0.2), 1.0)
			y += hand.randf_range(66.0, 84.0)
		for i: int in 46:
			var from := Vector2(hand.randf_range(-200.0, size.x), hand.randf_range(4.0, size.y))
			var long: float = hand.randf_range(120.0, 520.0)
			var sag: float = hand.randf_range(-4.0, 4.0)
			draw_polyline(PowerSheet.lead_path(from, Vector2(long * 0.3, sag), from + Vector2(long, 0.0), Vector2(-long * 0.3, sag)), Color(0.22, 0.13, 0.05, hand.randf_range(0.06, 0.17)), 1.0, true)
		# A knife went through a cable here, more than once.
		draw_line(Vector2(508.0, 171.0), Vector2(571.0, 158.0), Color(0.93, 0.8, 0.6, 0.45), 1.5, true)
		draw_line(Vector2(521.0, 180.0), Vector2(560.0, 176.0), Color(0.93, 0.8, 0.6, 0.35), 1.5, true)
		draw_arc(Vector2(1010.0, 128.0), 49.0, PI * 0.72, PI * 2.36, 48, Color(0.2, 0.11, 0.04, 0.2), 4.0, true)
		draw_rect(Rect2(Vector2.ZERO, size).grow(-0.5), Paper.MARKER_BLACK, false, 1.0)

	func _draw_light(half: Vector2, colour: Color) -> void:
		var pool := PackedVector2Array()
		for i: int in 96:
			var turn: float = TAU * float(i) / 96.0
			pool.append(Vector2(150.0, 290.0) + Vector2(cos(turn) * half.x, sin(turn) * half.y))
		draw_colored_polygon(pool, colour)


## The strip itself: old beige plastic with a lamp at the end where its lead goes in. It is lit when
## there is power.
class StripBack:
	extends Control

	const PLASTIC := Color("cbc6b6")
	const EDGE := Color("a9a493")

	var body := Rect2(40.0, 200.0, 900.0, 110.0)
	var sockets: Array[Vector2] = []
	var live: bool = false

	func _init() -> void:
		size = Vector2(DRAWING.x, BOARD_HIGH)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		draw_rect(Rect2(body.position + Vector2(5.0, 7.0), body.size), Paper.SHADOW, true)
		draw_rect(body, PLASTIC, true)
		draw_rect(Rect2(body.position.x, body.end.y - 9.0, body.size.x, 9.0), EDGE, true)
		draw_line(Vector2(body.position.x, body.position.y + 6.0), Vector2(body.end.x, body.position.y + 6.0), Color("dedacd"), 2.0)
		draw_rect(body, Paper.MARKER_BLACK, false, 1.5)
		for screw: Vector2 in [body.position + Vector2(12.0, 16.0), body.end - Vector2(11.0, 22.0)]:
			draw_circle(screw, 5.5, Color("6d6b63"), true, -1.0, true)
			draw_line(screw + Vector2(-3.5, 2.0), screw + Vector2(3.5, -2.0), Color("2d2c29"), 1.5, true)
		# Somebody dropped it once.
		draw_polyline(PackedVector2Array([Vector2(body.end.x, body.position.y + 24.0), Vector2(body.end.x - 7.0, body.position.y + 31.0),
				Vector2(body.end.x - 6.0, body.position.y + 40.0), Vector2(body.end.x - 15.0, body.position.y + 47.0)]), Color("5e5b50"), 1.5, true)
		var lamp: Vector2 = body.position + Vector2(24.0, 55.0)
		draw_circle(lamp, 7.5, Color("232425"), true, -1.0, true)
		draw_circle(lamp, 5.5, Color("ff8a4a") if live else Color("4a2f27"), true, -1.0, true)
		for socket: Vector2 in sockets:
			PowerSheet.draw_socket(self, socket, 1.0)


## The front of Jocke's generator: the meter, the breaker, the lamp and two outlets.
class GeneratorPanel:
	extends Control

	const AREA := Rect2(2.0, 440.0, 340.0, 170.0)
	const ZINC := Color("8b9092")
	const SCALE := 0.86
	const BLACK := Color("26282a")

	var state: String = "stopped"
	var tag: String = ""

	func _init() -> void:
		size = DRAWING
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	static func outlet_at(number: int) -> Vector2:
		return Vector2(62.0 if number == 1 else 160.0, 548.0)

	func _draw() -> void:
		var font: Font = Paper.ui_font()
		draw_rect(Rect2(AREA.position + Vector2(5.0, 6.0), AREA.size), Paper.SHADOW, true)
		draw_rect(AREA, BLACK, true)
		draw_rect(AREA.grow(-6.0), ZINC, true)
		for x: float in [AREA.position.x + 15.0, AREA.end.x - 15.0]:
			for y: float in [AREA.position.y + 15.0, AREA.end.y - 15.0]:
				draw_circle(Vector2(x, y), 4.0, Color("c0c3c1"), true, -1.0, true)
				draw_line(Vector2(x - 2.5, y - 1.5), Vector2(x + 2.5, y + 1.5), BLACK, 1.2, true)
		_draw_meter(Rect2(252.0, 452.0, 62.0, 52.0))
		_draw_breaker(Rect2(262.0, 516.0, 26.0, 44.0))
		var lamp := Vector2(310.0, 538.0)
		draw_circle(lamp, 9.0, Color("c0c3c1"), true, -1.0, true)
		draw_circle(lamp, 6.0, Paper.LINK_GREEN if state == "running" else Color("39403a"), true, -1.0, true)
		for number: int in [1, 2]:
			var at: Vector2 = outlet_at(number)
			draw_rect(Rect2(at - Vector2(43.0, 42.0), Vector2(86.0, 84.0)), BLACK, true)
			PowerSheet.draw_socket(self, at, SCALE)
			draw_string(font, at + Vector2(-41.0, -48.0), str(number), HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Paper.MARKER_BLACK)
		if tag == "":
			return
		var hand: Font = Paper.hand_font()
		var wide: float = PowerSheet.wide_of(hand, tag, 22)
		var strip := Rect2(roundf(334.0 - wide - 18.0), 567.0, wide + 18.0, 30.0)
		PowerSheet.shape(self, PowerSheet.tape(strip, 5), Paper.TAPE, Color("8d7f57"), 1.0)
		draw_string(hand, strip.position + Vector2(9.0, 22.0), tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Paper.MARKER_BLACK)

	func _draw_meter(area: Rect2) -> void:
		draw_rect(area.grow(3.0), BLACK, true)
		draw_rect(area, Paper.PAPER_LIGHT, true)
		var foot := Vector2(area.get_center().x, area.end.y - 5.0)
		for i: int in 7:
			var turn: float = deg_to_rad(-138.0 + 16.0 * float(i))
			draw_line(foot + Vector2(cos(turn), sin(turn)) * 32.0, foot + Vector2(cos(turn), sin(turn)) * 38.0, BLACK, 1.2, true)
		# At rest it lies to the left. Running it stands a little past the middle.
		var needle: float = deg_to_rad(-82.0 if state == "running" else -140.0)
		draw_line(foot, foot + Vector2(cos(needle), sin(needle)) * 35.0, Paper.FAULT_RED, 2.0, true)
		draw_string(Paper.ui_font(), Vector2(area.end.x - 13.0, area.end.y - 5.0), "V", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, BLACK)

	func _draw_breaker(area: Rect2) -> void:
		draw_rect(area, BLACK, true)
		draw_rect(area.grow(-1.0), Color("4b4e50"), false, 1.0)
		var down: bool = state == "tripped"
		draw_rect(Rect2(area.position + Vector2(6.0, 24.0 if down else 5.0), Vector2(14.0, 15.0)), Color("d8d3c0"), true)
		draw_string(Paper.ui_font(), area.position + Vector2(9.0, 17.0 if down else 38.0), "I" if down else "0", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("d8d3c0"))


## The outdoor lead from the strip down to the generator, or lying on the ground beside it.
class PlugLead:
	extends Control

	const ORANGE := Color("b8642c")

	var from := Vector2(40.0, 255.0)
	var outlet: int = 0

	func _init() -> void:
		size = DRAWING
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var bend := Vector2(17.0, 352.0)
		if outlet == 0:
			var lying := Vector2(120.0, 398.0)
			_draw_run(bend, PowerSheet.lead_path(bend, Vector2(-2.0, 40.0), lying, Vector2(-52.0, 4.0)))
			PlugSpot.draw_loose(self, lying, deg_to_rad(-84.0), PlugSpot.BLACK_PLUG)
			draw_set_transform(Vector2.ZERO)
			return
		var at: Vector2 = GeneratorPanel.outlet_at(outlet)
		PlugSpot.draw_seated(self, at, GeneratorPanel.SCALE, PlugSpot.BLACK_PLUG)
		draw_set_transform(Vector2.ZERO)
		_draw_run(bend, PowerSheet.lead_path(bend, Vector2(-2.0, 50.0), at, Vector2(-4.0, -120.0)))
		PlugSpot.draw_collar(self, at)

	func _draw_run(bend: Vector2, rest: PackedVector2Array) -> void:
		var path: PackedVector2Array = PowerSheet.lead_path(from + Vector2(3.0, 0.0), Vector2(-minf(40.0, from.x * 0.5), 0.0), bend, Vector2(2.0, -60.0))
		path.append_array(rest.slice(1))
		PowerSheet.draw_lead(self, path, ORANGE, 11.0)
		draw_rect(Rect2(from.x - 12.0, from.y - 10.0, 13.0, 20.0), StripBack.EDGE, true)
		draw_rect(Rect2(from.x - 12.0, from.y - 10.0, 13.0, 20.0), Paper.MARKER_BLACK, false, 1.5)


## One socket with everything that belongs to it: the lead with its tape, the plug in the
## socket or lying above it, and the watts in pencil on the worktop. All of it is one button.
class PlugSpot:
	extends Button

	const STRIP_TOP := 200.0
	const STRIP_HIGH := 110.0
	const TAG_TOP := 12.0
	const TAG_HIGH := 56.0
	const LOOSE_TOP := 84.0
	const BLACK_PLUG := 0
	const GREY_PLUG := 1
	const ADAPTER := 2
	const ANGLED_PLUG := 3
	## No two transformers came from the same maker: width, height, and what is on the back.
	const ADAPTER_SIZES: Array[Vector2] = [Vector2(1.0, 1.0), Vector2(0.84, 1.08), Vector2(1.06, 0.8)]
	const ADAPTER_SHADES: PackedColorArray = [Color("222426"), Color("4a4843"), Color("2d3033")]
	const INK := Color("222426")
	## The plug of each thing as it is in the room (tools/godot/build_garage.gd).
	const AS_ON_THE_WALL: Dictionary = {"pc1": ANGLED_PLUG, "server": GREY_PLUG, "router5": ADAPTER, "fibre": ADAPTER, "switch8": ADAPTER,
			"router": BLACK_PLUG, "switch": ANGLED_PLUG, "radiator": GREY_PLUG, "pc2": BLACK_PLUG}

	var id: String
	var place: int
	var ways: int = 1  ## how many plugs it has, side by side
	var called: String = ""
	var watts: int = 0
	var watts_text: String = ""
	var is_in: bool = false
	## 0 lies beside, 1 is all the way in.
	var seat: float = 0.0:
		set(value):
			seat = value
			queue_redraw()
	var _tween: Tween

	func _init(thing: String, number: int, pitch: float, plugs: int = 1) -> void:
		ways = plugs
		id = thing
		place = number
		name = "Plug_" + thing
		size = Vector2(pitch * float(plugs), BOARD_HIGH - 6.0)
		for state: String in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
			add_theme_stylebox_override(state, StyleBoxEmpty.new())
		for change: Signal in [focus_entered, focus_exited, button_down, button_up]:
			change.connect(queue_redraw)

	func move_to(plugged: bool, moving: bool) -> void:
		var target: float = 1.0 if plugged else 0.0
		if plugged == is_in and (seat == target or (_tween != null and _tween.is_running())):
			return
		is_in = plugged
		if _tween != null:
			_tween.kill()
		if not moving or not is_inside_tree():
			seat = target
			return
		_tween = create_tween()
		_tween.tween_property(self, "seat", target, 0.17 if plugged else 0.13).set_trans(Tween.TRANS_QUAD) \
				.set_ease(Tween.EASE_IN if plugged else Tween.EASE_OUT)

	## Small boxes have a transformer on the plug, a heater has a big pale one.
	func kind() -> int:
		if AS_ON_THE_WALL.has(id):
			return AS_ON_THE_WALL[id]
		if watts < 40:
			return ADAPTER
		return GREY_PLUG if watts >= 700 else BLACK_PLUG if place % 3 == 1 else ANGLED_PLUG

	func _draw() -> void:
		var middle: float = roundf(size.x * 0.5)
		var hang: float = middle
		for way: int in ways:
			var hung: float = _draw_way(size.x / float(ways) * (float(way) + 0.5), way)
			hang = hung if ways == 1 else middle
		var hand := RandomNumberGenerator.new()
		hand.seed = 57 + place * 7
		_draw_tag(hang)
		var pencil: Font = Paper.hand_font()
		var wide: float = PowerSheet.wide_of(pencil, watts_text, 27)
		var line := Vector2(roundf(middle - wide * 0.5) + hand.randf_range(-3.0, 3.0), 345.0 + hand.randf_range(-3.0, 3.0))
		# Gone over twice with a flat carpenter's pencil.
		draw_string_outline(pencil, line, watts_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 27, 1, Paper.MARKER_BLACK)
		draw_string(pencil, line, watts_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 27, Paper.MARKER_BLACK)
		if has_focus():
			for way: int in ways:
				_draw_chalk(Vector2(size.x / float(ways) * (float(way) + 0.5), STRIP_TOP + STRIP_HIGH * 0.5 - 2.0))

	## One plug with its lead. Returns where the lead comes down.
	func _draw_way(middle: float, way: int) -> float:
		var hand := RandomNumberGenerator.new()
		hand.seed = 31 + place * 7 + way * 101
		var socket := Vector2(roundf(middle), STRIP_TOP + STRIP_HIGH * 0.5 - 2.0)
		var reach: float = 13.0 if ways == 1 else 6.0
		var hang: float = middle + hand.randf_range(-reach, reach)
		var colour: Color = [Color("34373a"), Color("a7a69e"), Color("3b3a38"), Color("2f3234")][kind()]
		var tag_end := Vector2(hang, TAG_TOP + TAG_HIGH * 0.5)
		# It comes from somewhere behind the bench.
		PowerSheet.draw_lead(self, PowerSheet.lead_path(Vector2(hang + hand.randf_range(-15.0, 15.0), 0.0), Vector2(0.0, 12.0), tag_end, Vector2(0.0, -14.0)), colour, 9.0)
		draw_set_transform(Vector2.ZERO)
		if seat > 0.62:
			var rise: float = (1.0 - seat) / 0.38
			draw_seated(self, socket - Vector2(0.0, 10.0 * rise), 1.0 + 0.12 * rise, kind(), place)
			draw_set_transform(Vector2.ZERO)
			var end: Vector2 = socket - Vector2(0.0, 46.0 * ADAPTER_SIZES[place % 3].y if kind() == ADAPTER else 40.0 if kind() == ANGLED_PLUG else 0.0)
			PowerSheet.draw_lead(self, PowerSheet.lead_path(tag_end, Vector2(hand.randf_range(-44.0, 44.0), 74.0), end, Vector2(hand.randf_range(-40.0, 40.0), -60.0)), colour, 9.0)
			if kind() in [BLACK_PLUG, GREY_PLUG]:
				draw_collar(self, socket)
		else:
			var down: float = seat / 0.62
			var at := Vector2(middle + hand.randf_range(-7.0, 7.0) * (1.0 - down), LOOSE_TOP + hand.randf_range(-3.0, 5.0) + 34.0 * down)
			PowerSheet.draw_lead(self, PowerSheet.lead_path(tag_end, Vector2(0.0, 34.0), at + Vector2(0.0, 30.0 if kind() == ANGLED_PLUG else 4.0), Vector2(hand.randf_range(-16.0, 16.0), -20.0)), colour, 9.0)
			draw_loose(self, at, deg_to_rad(hand.randf_range(-11.0, 11.0)) * (1.0 - down), kind(), place)
			draw_set_transform(Vector2.ZERO)
		return hang

	## The plug that is pointed at has a ring of chalk round its socket, not quite closed.
	func _draw_chalk(socket: Vector2) -> void:
		var ring := PackedVector2Array()
		for i: int in 49:
			var part: float = float(i) / 48.0
			var turn: float = -2.2 + float(place) * 0.5 + TAU * 1.07 * part
			ring.append(socket + Vector2(cos(turn) * (52.0 + 3.0 * part), sin(turn + 0.04) * (55.0 + 3.0 * part)))
		draw_polyline(ring, Paper.MARKER_BLACK, 8.0 if is_pressed() else 7.0, true)
		draw_polyline(ring, Paper.PAPER_LIGHT, 5.5 if is_pressed() else 4.0, true)

	func _draw_tag(hang: float) -> void:
		var font: Font = Paper.hand_font()
		var most: float = size.x - 24.0
		var side: int = 25
		var rows: PackedStringArray = _rows(font, side, most)
		while rows.is_empty() and side > 18:
			side -= 1
			rows = _rows(font, side, most)
		if rows.is_empty():
			rows = _cut(font, side, most)
		var wide: float = 44.0
		for row: String in rows:
			wide = maxf(wide, PowerSheet.wide_of(font, row, side))
		wide += 14.0
		var high: float = 32.0 if rows.size() == 1 else TAG_HIGH
		var area := Rect2(roundf(clampf(hang - wide * 0.5, 4.0, size.x - wide - 4.0)), TAG_TOP + (TAG_HIGH - high) * (0.25 + 0.25 * float(place * 2 % 5) * 0.75), wide, high)
		var strip: PackedVector2Array = PowerSheet.tape(area, place)
		draw_colored_polygon(PowerSheet.moved(strip, Vector2(2.0, 3.0)), Paper.SHADOW)
		PowerSheet.shape(self, strip, Paper.PAPER_LIGHT if has_focus() else Color("e2d3a8"), Color("8d7f57"), 1.0)
		for i: int in rows.size():
			var x: float = area.get_center().x - PowerSheet.wide_of(font, rows[i], side) * 0.5
			draw_string(font, Vector2(roundf(x), area.position.y + 23.0 + 24.0 * float(i)), rows[i], HORIZONTAL_ALIGNMENT_LEFT, -1, side, Paper.MARKER_BLACK)

	## The name on one row or two, or nothing when it does not fit.
	func _rows(font: Font, side: int, most: float) -> PackedStringArray:
		if PowerSheet.wide_of(font, called, side) <= most:
			return PackedStringArray([called])
		var parts: PackedStringArray = called.split(" ", false)
		var best := PackedStringArray()
		var least: float = most
		for i: int in range(1, parts.size()):
			var rows := PackedStringArray([" ".join(parts.slice(0, i)), " ".join(parts.slice(i))])
			var wide: float = maxf(PowerSheet.wide_of(font, rows[0], side), PowerSheet.wide_of(font, rows[1], side))
			if wide <= least:
				least = wide
				best = rows
		return best

	## Two rows as full as they get, the last one with dots. The whole name is in the line below.
	func _cut(font: Font, side: int, most: float) -> PackedStringArray:
		var rows := PackedStringArray([""])
		for letter: String in called:
			if PowerSheet.wide_of(font, rows[-1] + letter, side) > most - (14.0 if rows.size() == 2 else 0.0):
				if rows.size() == 2:
					rows[1] = rows[1].strip_edges() + "..."
					return rows
				var gap: int = rows[0].rfind(" ")
				if gap > 3 and letter != " ":
					rows.append(rows[0].substr(gap + 1))
					rows[0] = rows[0].left(gap)
				else:
					rows.append("")
			rows[-1] += letter
		return rows

	## A plug on its side, seen with its pins toward the player. `at` is where the lead goes in.
	static func draw_loose(on: CanvasItem, at: Vector2, turn: float, sort: int, look: int = 0) -> void:
		var body: PackedVector2Array
		if sort == ADAPTER:
			body = PackedVector2Array([Vector2(-27, 8), Vector2(27, 8), Vector2(31, 14), Vector2(31, 58), Vector2(20, 70), Vector2(-20, 70), Vector2(-31, 58), Vector2(-31, 14)])
		elif sort == ANGLED_PLUG:
			# Its lead goes in from the side, so it is low.
			body = PackedVector2Array([Vector2(-13, 28), Vector2(13, 28), Vector2(16, 36), Vector2(31, 38), Vector2(37, 46), Vector2(37, 68), Vector2(-37, 68), Vector2(-37, 46), Vector2(-31, 38), Vector2(-16, 36)])
		else:
			body = PackedVector2Array([Vector2(-8, 0), Vector2(8, 0), Vector2(11, 16), Vector2(24, 24), Vector2(33, 38), Vector2(37, 48), Vector2(37, 68), Vector2(-37, 68), Vector2(-37, 48), Vector2(-33, 38), Vector2(-24, 24), Vector2(-11, 16)])
		var fill: Color = Color("c4c1b5") if sort == GREY_PLUG else ADAPTER_SHADES[look % 3] if sort == ADAPTER else INK
		var light: Color = Color("e0ddd2") if sort == GREY_PLUG else Color("4a4e51")
		var pin: float = 4.0 if sort == ADAPTER else 5.0
		on.draw_set_transform(at + Vector2(5.0, 6.0), turn)
		on.draw_colored_polygon(body, Paper.SHADOW)
		on.draw_set_transform(at, turn)
		for side: float in [-1.0, 1.0]:
			var x: float = 19.0 * side
			on.draw_rect(Rect2(x - pin + 4.0, 68.0, pin * 2.0, 38.0), Paper.SHADOW, true)
			var brass := PackedVector2Array([Vector2(x - pin, 66), Vector2(x + pin, 66), Vector2(x + pin, 101), Vector2(x + pin - 3.0, 105), Vector2(x - pin + 3.0, 105), Vector2(x - pin, 101)])
			PowerSheet.shape(on, brass, Color("c9ccc6"), Paper.MARKER_BLACK, 1.2)
			on.draw_line(Vector2(x - pin + 2.5, 70), Vector2(x - pin + 2.5, 99), Color("f0f1ec"), 1.5)
			if sort == ADAPTER:
				# Half of a thin pin is sleeved in plastic.
				on.draw_rect(Rect2(x - pin, 68.0, pin * 2.0, 17.0), INK, true)
		PowerSheet.shape(on, body, fill)
		if sort == ADAPTER:
			for i: int in 3:
				on.draw_line(Vector2(-20 + look % 3 * 5, 26 + i * 8), Vector2(20 - look % 3 * 5, 26 + i * 8), light, 2.0)
			on.draw_line(Vector2(-29, 15), Vector2(-29, 57), light, 1.5)
			return
		on.draw_line(Vector2(-37, 57), Vector2(37, 57), light, 1.5)
		if sort == ANGLED_PLUG:
			on.draw_rect(Rect2(-9, 33, 18, 16), light, false, 1.5)
			on.draw_rect(Rect2(-5, 58, 10, 10), Color("b9bcb8"), true)
			return
		for i: int in 4:
			on.draw_line(Vector2(-12 + i * 8, 33), Vector2(-13.5 + i * 9, 50), light, 2.0, true)
		# The earth contact in the side of the plug.
		on.draw_rect(Rect2(-5, 58, 10, 10), Color("b9bcb8"), true)

	## The same plug in the socket, seen from behind.
	static func draw_seated(on: CanvasItem, at: Vector2, scale: float, sort: int, look: int = 0) -> void:
		var fill: Color = Color("c4c1b5") if sort == GREY_PLUG else ADAPTER_SHADES[look % 3] if sort == ADAPTER else INK
		var light: Color = Color("e0ddd2") if sort == GREY_PLUG else Color("4a4e51")
		on.draw_set_transform(at, 0.0, Vector2(scale, scale))
		if sort == ADAPTER:
			on.draw_set_transform(at, 0.0, ADAPTER_SIZES[look % 3] * scale)
			var box := PackedVector2Array([Vector2(-31, -46), Vector2(31, -46), Vector2(34, -42), Vector2(34, 40), Vector2(31, 44), Vector2(-31, 44), Vector2(-34, 40), Vector2(-34, -42)])
			on.draw_colored_polygon(PowerSheet.moved(box, Vector2(7.0, 9.0)), Paper.SHADOW)
			PowerSheet.shape(on, box, fill)
			on.draw_polyline(PackedVector2Array([Vector2(-30, 40), Vector2(-30, -42), Vector2(30, -42)]), light, 1.5, true)
			_draw_back(on, look % 3, light)
			return
		if sort == ANGLED_PLUG:
			on.draw_circle(Vector2(6.0, 8.0), 37.0, Paper.SHADOW, true, -1.0, true)
			on.draw_circle(Vector2.ZERO, 37.0, fill, true, -1.0, true)
			on.draw_arc(Vector2.ZERO, 37.0, 0.0, TAU, 40, Paper.MARKER_BLACK, 1.5, true)
			var arm := PackedVector2Array([Vector2(-11, -48), Vector2(11, -48), Vector2(16, -38), Vector2(18, 10), Vector2(12, 18), Vector2(-12, 18), Vector2(-18, 10), Vector2(-16, -38)])
			on.draw_colored_polygon(PowerSheet.moved(arm, Vector2(4.0, 5.0)), Color("0d0e0f"))
			PowerSheet.shape(on, arm, Color("2c2f32"))
			on.draw_line(Vector2(-13, -34), Vector2(-15, 8), light, 1.5, true)
			for i: int in 3:
				on.draw_line(Vector2(-8, -8 + i * 6), Vector2(8, -8 + i * 6), light, 2.0)
			return
		on.draw_circle(Vector2(6.0, 8.0), 37.0, Paper.SHADOW, true, -1.0, true)
		on.draw_circle(Vector2.ZERO, 37.0, fill, true, -1.0, true)
		on.draw_arc(Vector2.ZERO, 37.0, 0.0, TAU, 40, Paper.MARKER_BLACK, 1.5, true)
		on.draw_arc(Vector2.ZERO, 26.0, 0.0, TAU, 36, light, 1.5, true)
		for i: int in 14:
			var turn: float = TAU * (float(i) + 0.5) / 14.0
			var way := Vector2(cos(turn), sin(turn))
			on.draw_line(way * 29.0, way * 34.0, light, 2.0, true)

	## A label with small print, a scratched one with a corner gone, or only the maker's ribs.
	static func _draw_back(on: CanvasItem, look: int, light: Color) -> void:
		if look == 2:
			for i: int in 5:
				on.draw_line(Vector2(-24, 6 + i * 7), Vector2(24, 6 + i * 7), light, 2.0)
			on.draw_circle(Vector2(0, -20), 4.0, Color("151617"), true, -1.0, true)
			return
		var label := PackedVector2Array([Vector2(-22, -24), Vector2(22, -24), Vector2(22, 16), Vector2(-22, 16)])
		if look == 1:
			label = PackedVector2Array([Vector2(-23, -4), Vector2(23, -4), Vector2(23, 21), Vector2(14, 30), Vector2(5, 28), Vector2(-3, 34), Vector2(-23, 34)])
		on.draw_colored_polygon(label, Color("b9b7ac") if look == 0 else Color("cfc9a9"))
		var top: float = -16.0 if look == 0 else 4.0
		on.draw_rect(Rect2(-18, top - 3.0, 13, 7), INK, true)
		for i: int in 3 + look % 2 - look:
			on.draw_line(Vector2(-18, top + 10.0 + i * 7), Vector2([15, 6, 11][i], top + 10.0 + i * 7), INK, 1.5)

	## Where the lead goes into the back of a plug that is in.
	static func draw_collar(on: CanvasItem, at: Vector2) -> void:
		on.draw_circle(at, 10.0, Color("17181a"), true, -1.0, true)
		on.draw_arc(at, 10.0, 0.0, TAU, 20, Color("6a6e70"), 1.5, true)


## What is plugged in, laid end to end along a folding rule with a mark for every 100 W.
class FoldingRule:
	extends Control

	const WIDE := 792.0
	const TOP := 28.0
	const HIGH := 42.0
	const WOOD := Color("d9b877")

	var pieces: Array[Dictionary] = []
	var capacity: int = 1
	var longest: int = 1
	var limit_text: String = ""
	var pointed: String = ""

	func _init() -> void:
		size = Vector2(WIDE, 112.0)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _x(watts: int) -> float:
		return roundf(float(watts) * (WIDE - 6.0) / float(maxi(longest, 1)))

	func _draw() -> void:
		var font: Font = Paper.ui_font()
		var hand: Font = Paper.hand_font()
		_draw_rule(font)
		var sum: int = 0
		for i: int in pieces.size():
			var piece: Dictionary = pieces[i]
			var from: float = _x(sum)
			sum += int(piece["watts"])
			var area := Rect2(from, TOP, maxf(_x(sum) - from, 1.0), HIGH)
			draw_rect(area, Paper.PAPER_LIGHT if piece["id"] == pointed else Paper.TAPE, true)
			draw_rect(area, Paper.MARKER_BLACK, false, 1.0)
		var limit: float = _x(capacity)
		if sum > capacity:
			_draw_over(Rect2(limit, TOP, _x(sum) - limit, HIGH))
		sum = 0
		for piece: Dictionary in pieces:
			var from: float = _x(sum)
			sum += int(piece["watts"])
			_draw_name(hand, str(piece["label"]), from, _x(sum), limit)
		# The line for what the generator gives goes through all of it.
		draw_line(Vector2(limit, TOP - 8.0), Vector2(limit, TOP + HIGH + 14.0), Paper.MARKER_BLACK, 4.0)
		var wide: float = PowerSheet.wide_of(font, limit_text, 17)
		draw_string(font, Vector2(roundf(clampf(limit - wide * 0.5, 0.0, WIDE - wide)), TOP - 13.0), limit_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Paper.MARKER_BLACK)

	## A name goes on its piece when there is room, on the side of the line where there is most.
	func _draw_name(hand: Font, text: String, from: float, to: float, limit: float) -> void:
		if from < limit and to > limit:
			if limit - from > to - limit:
				to = limit
			else:
				from = limit
		var side: int = 22
		while side > 17 and PowerSheet.wide_of(hand, text, side) > to - from - 10.0:
			side -= 1
		var wide: float = PowerSheet.wide_of(hand, text, side)
		if wide > to - from - 10.0:
			# "PC-1 and its screen" is still known by its first word.
			if text.contains(" "):
				_draw_name(hand, text.get_slice(" ", 0), from, to, limit)
			return
		var x: float = roundf((from + to - wide) * 0.5)
		if from >= limit:
			draw_rect(Rect2(x - 6.0, TOP + 8.0, wide + 12.0, HIGH - 16.0), Paper.PAPER_LIGHT, true)
		draw_string(hand, Vector2(x, TOP + 28.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, side, Paper.MARKER_BLACK)

	func _draw_rule(font: Font) -> void:
		var wood := Rect2(0.0, TOP + HIGH, WIDE, 32.0)
		draw_rect(Rect2(wood.position + Vector2(3.0, 4.0), wood.size), Paper.SHADOW, true)
		draw_rect(wood, WOOD, true)
		draw_rect(wood, Paper.MARKER_BLACK, false, 1.0)
		var step: int = 100
		while longest > step * 24:
			step *= 2
		var every: int = 2 if longest / step <= 14 else 5
		var i: int = 0
		while i * step <= longest:
			var x: float = _x(i * step)
			var named: bool = i % every == 0
			draw_line(Vector2(x, wood.position.y), Vector2(x, wood.position.y + (13.0 if named else 8.0)), Paper.MARKER_BLACK, 1.5)
			var text: String = Paper.number(i * step)
			var wide: float = PowerSheet.wide_of(font, text, 14)
			if named and x - wide * 0.5 < WIDE - wide:
				draw_string(font, Vector2(roundf(maxf(x - wide * 0.5, 4.0)), wood.end.y - 5.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Paper.MARKER_BLACK)
			i += 1

	## Crossed out with a red pen, from the line and on.
	func _draw_over(area: Rect2) -> void:
		var x: float = area.position.x - area.size.y
		while x < area.end.x:
			var a := Vector2(x, area.end.y)
			var b := Vector2(x + area.size.y, area.position.y)
			if a.x < area.position.x:
				a = Vector2(area.position.x, area.end.y - (area.position.x - x))
			if b.x > area.end.x:
				b = Vector2(area.end.x, area.position.y + (b.x - area.end.x))
			draw_line(a, b, Paper.FAULT_RED, 2.5, true)
			x += 13.0
		draw_rect(area, Paper.FAULT_RED, false, 3.0)
