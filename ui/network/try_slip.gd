class_name TrySlip
extends Slip
## Trying the network: from whom, to whom and what is sent, and then what happened, one stop at a time. The message on the sheet follows the line that
## is marked here.

signal send_wanted(from: String, target: String, what: Dictionary)   ## what: {"kind": "ping"} or {"kind": "connect", "proto", "port"}
signal step_shown(number: int)         ## this stop is the one to look at, -1 for none
signal play_wanted
signal note_wanted

const WIDE := 440.0
const TALLEST := 220.0                 ## of what is always kept free for one stop
const PING := "ping"
const WEB := "web"
const OTHER := "other"

var from: String = ""
var _to: LineEdit
var _from: Label
var _what: Dictionary = {}             ## kind -> CheckBox
var _port: LineEdit
var _proto: Button
var _which: HBoxContainer            ## the port, on a line of its own: beside the three kinds it makes the paper wider
var _nobody: bool = false              ## there is nobody of that name
var _answer: Label
var _writes: PanelContainer            ## what a real computer writes itself
var _writes_text: Label
var _plain: Label
var _why: Button
var _told: bool = false                ## somebody has asked why
var _steps: VBoxContainer
var _scroll: ScrollContainer
var _check: Label
var _back: Button
var _next: Button
var _play: Button
var _controls: HBoxContainer
var _all: Array = []
var _at: int = -1
var _works: bool = false


func _init() -> void:
	super("Try it")
	name = "Try"
	visible = false
	custom_minimum_size.x = WIDE
	_from = Slip.words("")
	body.add_child(_from)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	body.add_child(row)
	var caption := Label.new()
	caption.text = "To"
	row.add_child(caption)
	_to = LineEdit.new()
	_to.name = "To"
	_to.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_to.placeholder_text = "address or name"
	_to.max_length = 80
	_to.text_submitted.connect(func(_text: String) -> void: _send())
	row.add_child(_to)
	var send: Button = Slip.button("Send", "letter")
	send.name = "Send"
	send.pressed.connect(_send)
	row.add_child(send)
	var kinds := HBoxContainer.new()
	kinds.add_theme_constant_override("separation", 12)
	body.add_child(kinds)
	var group := ButtonGroup.new()
	for kind: Array in [[PING, "Ping"], [WEB, "Web page"], [OTHER, "Port"]]:
		var box := CheckBox.new()
		box.name = str(kind[0]).capitalize()
		box.text = str(kind[1])
		box.button_group = group
		box.button_pressed = kind[0] == PING
		box.toggled.connect(func(_on: bool) -> void: _follow_kind())
		kinds.add_child(box)
		_what[kind[0]] = box
	_which = HBoxContainer.new()
	_which.add_theme_constant_override("separation", 8)
	body.add_child(_which)
	var number := Label.new()
	number.text = "Port number"
	_which.add_child(number)
	_port = LineEdit.new()
	_port.name = "Port"
	_port.custom_minimum_size.x = 76.0
	_port.max_length = 5
	_port.text = "22"
	_port.text_submitted.connect(func(_text: String) -> void: _send())
	_which.add_child(_port)
	_proto = Button.new()
	_proto.name = "Proto"
	_proto.text = "TCP"
	_proto.tooltip_text = "TCP or UDP"
	_proto.pressed.connect(func() -> void: _proto.text = "UDP" if _proto.text == "TCP" else "TCP")
	_which.add_child(_proto)
	body.add_child(HSeparator.new())
	_answer = Slip.words("", "Heading")
	body.add_child(_answer)
	_writes = PanelContainer.new()
	_writes.name = "Writes"
	_writes.add_theme_stylebox_override("panel", Slip.Paper.flat(Slip.Paper.PAPER_LIGHT, Slip.Paper.PAPER_DARK, Vector4i(1, 1, 1, 1), 10.0, 6.0))
	body.add_child(_writes)
	var written := VBoxContainer.new()
	written.add_theme_constant_override("separation", 2)
	_writes.add_child(written)
	written.add_child(Slip.words("A Windows computer writes", "Small"))
	_writes_text = Slip.words("")
	_writes_text.add_theme_font_override("font", Slip.Paper.mono_font())
	_writes_text.add_theme_font_size_override("font_size", 15)
	written.add_child(_writes_text)
	_plain = Slip.words("")
	_controls = HBoxContainer.new()
	_controls.add_theme_constant_override("separation", 8)
	body.add_child(_controls)
	_back = Slip.button("Back")
	_back.name = "StepBack"
	_back.pressed.connect(func() -> void: show_step(_at - 1))
	_controls.add_child(_back)
	_next = Slip.button("Next stop", "arrow")
	_next.name = "NextStop"
	_next.pressed.connect(func() -> void: show_step(_at + 1))
	_controls.add_child(_next)
	_play = Slip.button("Play it")
	_play.name = "PlayIt"
	_play.pressed.connect(func() -> void: play_wanted.emit())
	_controls.add_child(_play)
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(_scroll)
	_steps = VBoxContainer.new()
	_steps.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_steps.add_theme_constant_override("separation", 5)
	_scroll.add_child(_steps)
	_why = Slip.button("Why?")
	_why.name = "Why"
	_why.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_why.pressed.connect(tell_why)
	body.add_child(_why)
	body.add_child(_plain)
	_check = Slip.words("")
	body.add_child(_check)
	var note: Button = Slip.button("What this sheet can't tell you", "note")
	note.name = "Limits"
	note.pressed.connect(func() -> void: note_wanted.emit())
	body.add_child(note)
	_follow_kind()
	_clear()


func _follow_kind() -> void:
	_which.visible = (_what[OTHER] as CheckBox).button_pressed


func _clear() -> void:
	_all = []
	_at = -1
	_told = false
	for old: Node in _steps.get_children():
		_steps.remove_child(old)
		old.queue_free()
	for part: Control in [_answer, _writes, _plain, _controls, _scroll, _why, _check]:
		part.visible = false


## Somebody and an address to try. `target` may be empty, and is then typed.
func set_up(device_id: String, called: String, target: String) -> void:
	from = device_id
	_from.text = "From %s" % called
	_to.text = target
	_to.caret_column = target.length()
	_clear()
	visible = true


func _send() -> void:
	var what: Dictionary = {"kind": "ping"}
	if (_what[WEB] as CheckBox).button_pressed:
		what = {"kind": "connect", "proto": "tcp", "port": 80}
	elif (_what[OTHER] as CheckBox).button_pressed:
		what = {"kind": "connect", "proto": _proto.text.to_lower(), "port": int(_port.text) if _port.text.is_valid_int() else 0}
	send_wanted.emit(from, _to.text.strip_edges(), what)


func send() -> void:
	_send()


## The host would not send it, or there is nobody to send it to.
func show_refused(text: String) -> void:
	_clear()
	_answer.text = "Not sent"
	_answer.visible = true
	_plain.text = text
	_plain.visible = true


## Something on the sheet has been changed, and what stands here is not what happens now.
func show_old(text: String) -> void:
	show_refused(text)
	_answer.text = "That was before"


## Asked for by hand: until then the paper only says where it stopped, and leaves the rest to whoever looks.
func tell_why() -> void:
	_told = true
	_why.visible = false
	_plain.visible = true
	_check.visible = _check.text != ""
	_follow.call_deferred()  # there is less room for the stops now, and the last one is what this is about


## `stops` is [{"name", "what", "ok", "back": bool}] in the order the message came there. None of them is told until it has been there. `writes` is
## what a computer writes about it itself, or "".
func show_result(result: Dictionary, stops: Array, writes: String = "") -> void:
	_clear()
	_writes_text.text = writes
	_all = stops
	_works = str(result["code"]) == "OK"
	_nobody = str(result["code"]) == "NAME_NOT_FOUND"
	_answer.text = ""
	_plain.text = str(result["plain"]) if str(result["plain"]) != "" else str(result["text"])
	_check.text = str(result["check"])
	var way: String = ""
	for i: int in stops.size():
		var stop: Dictionary = stops[i]
		var now: String = "The way back" if bool(stop["back"]) else "The way there"
		if now != way:
			way = now
			var head: Label = Slip.words(way, "Small")
			head.set_meta("stop", i)
			head.visible = false
			_steps.add_child(head)
		var line := StopLine.new(stop)
		line.set_meta("stop", i)
		line.visible = false
		_steps.add_child(line)
	_controls.visible = not stops.is_empty()
	_scroll.visible = true
	_next.grab_focus.call_deferred()


## Go to this stop. Past the last one the whole answer stands there.
func show_step(number: int) -> void:
	_at = clampi(number, 0, _all.size() - 1)
	for line: Control in _steps.get_children():
		line.visible = int(line.get_meta("stop")) <= _at
		if line is StopLine:
			(line as StopLine).is_now = int(line.get_meta("stop")) == _at
	_back.disabled = _at <= 0
	_next.disabled = _at >= _all.size() - 1
	var is_last: bool = _at >= _all.size() - 1
	_answer.visible = true
	_answer.text = "Stop %d of %d" % [_at + 1, _all.size()] if not is_last else _how_it_went()
	_writes.visible = is_last and _writes_text.text != ""
	_why.visible = is_last and not _works and not _told
	_plain.visible = is_last and (_works or _told)
	_check.visible = is_last and not _works and _told and _check.text != ""
	_make_room.call_deferred()
	step_shown.emit(_at)
	_follow.call_deferred()


## The stop that is looked at is never cut off, whatever else is said on the paper. Longer ones than this are scrolled.
func _make_room() -> void:
	for line: Control in _steps.get_children():
		if line is StopLine and (line as StopLine).is_now:
			_scroll.custom_minimum_size.y = minf(line.get_combined_minimum_size().y, TALLEST)


func _how_it_went() -> String:
	var last: Dictionary = _all[-1]
	if _works:
		return "It works"
	if _nobody:
		return "Nobody has that name"
	if bool(last["ok"]):
		return "No answer comes back"
	return ("The answer stops at %s" if bool(last["back"]) else "It stops at %s") % last["name"]


func _follow() -> void:
	if not is_inside_tree():
		return
	# How high the words are is known when they have got their width, one frame later than what is seen.
	for frame: int in 2:
		await get_tree().process_frame
	_make_room()
	await get_tree().process_frame
	for line: Control in _steps.get_children():
		if line is StopLine and (line as StopLine).is_now and line.visible:
			_scroll.ensure_control_visible(line)


## What stands in the line for the address now.
func typed() -> String:
	return _to.text.strip_edges()


func at_step() -> int:
	return _at


func steps() -> int:
	return _all.size()


func answer() -> String:
	return _answer.text


func said() -> String:
	return _plain.text


func writes() -> String:
	return _writes_text.text


## One stop: who had it, and what they did with it. The one that is being looked at has a bar beside it, and the last of a failed try a cross.
class StopLine:
	extends HBoxContainer

	var is_now: bool = false:
		set(value):
			is_now = value
			queue_redraw()

	func _init(stop: Dictionary) -> void:
		add_theme_constant_override("separation", 8)
		var ok: bool = bool(stop["ok"])
		var gap := Control.new()
		gap.custom_minimum_size.x = 4.0
		add_child(gap)
		var mark: Control = Slip.Icon.new("tick" if ok else "cross", Slip.Paper.TICK_GREEN if ok else Slip.Paper.FAULT_RED, 18.0)
		mark.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		add_child(mark)
		var text: Label = Slip.words("%s: %s" % [stop["name"], stop["what"]])
		text.add_theme_font_size_override("font_size", 18)
		add_child(text)

	func _draw() -> void:
		if is_now:
			draw_rect(Rect2(Vector2.ZERO, size), Slip.Paper.PAPER_LIGHT)
			draw_rect(Rect2(0, 0, 4, size.y), Slip.Paper.MARKER_BLACK)
