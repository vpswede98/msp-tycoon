class_name UpdateWindow
extends Panel
## The small yellow box about an update. It lies over the last lines of what somebody was reading, comes back every time they sit down, and
## goes away for good when the update is in and the computer has been restarted.
##
## It asks through signals and shows what it is told. The words are the page yellow_box in data/care_talk.json, or one of the same shape. On a computer with the order
## list it lies over the last order, and elsewhere in the lower right corner. While Mail is in use it lies just above Mail, whose buttons are there.
## The Server window has the whole screen and buttons in every corner: while that is in use the box waits in the task bar, and comes back after it.

signal install_requested
signal restart_requested
## The way the computer took to where updates come from, to show in the room.
signal why_requested(result: Dictionary)
## What moment() gives is another one now, so whoever tells the player what is next looks again.
signal moment_changed()

const FILL := Color("f3e3a0")
const HEAD := Color("d9bf5a")
const BAD := Color("8a1a0e")
const SIZE := Vector2(604, 172)       ## the height of the last two lines of the order list, and what is under them
const TEXT_TOP := 46.0
const FOOT := 46.0                     ## from the top of the buttons to the lower edge
const WORKING := 1.6                   ## seconds the installing takes on the screen
const DOUBLE_CLICK := 450              ## ms: a second click this soon is the same one
const SLOT := "updates"
const OVER_ORDERS := 624.0             ## over the length and everything after it in the last order

var _pc: PcScreen
var _at: Vector2 = Vector2.INF
var _words: Dictionary = {}
var _text: Label
var _go: Button
var _later: Button
var _why: Button
var _wide: float = SIZE.x           ## narrower than usual on a small screen
var _task: Button
var _bar: ColorRect
var _is_there: bool = false
var _is_out: bool = false              ## it has not been put away with Not now
var _asked_for: bool = false           ## brought out over the Server window with its own button
var _beside: String = ""               ## the window that was in use when it last looked
var _waits: bool = false               ## installed, and not restarted
var _way: Dictionary = {}
var _forbidden: String = ""            ## why it may never be installed here, once that has been said. There is no Install then
var _wrong: bool = false              ## the last Install was refused, and the box says why
var _was_moment: String = ""
var _run: Tween
var _pressed_at: int = -DOUBLE_CLICK


## Give a PC the box. It is not shown before show_state() says so. Without `at` it finds its own place.
static func attach(screen: PcScreen, words: Dictionary = Care.words()["pages"]["yellow_box"], at: Vector2 = Vector2.INF) -> UpdateWindow:
	var window := UpdateWindow.new()
	window._setup(screen, words, at)
	return window


func _setup(screen: PcScreen, words: Dictionary, at: Vector2) -> void:
	_pc = screen
	_words = words
	_at = at
	add_theme_stylebox_override("panel", screen._raised(FILL))
	# On the small screens of the school it is as narrow as it takes to leave the settings and their buttons free.
	_wide = SIZE.x if at.is_finite() else minf(SIZE.x, screen.size.x - PcScreen.SETTINGS_WIDTH - PcScreen.EDGE * 3.0)
	size = Vector2(_wide, SIZE.y)
	_find_place()
	visible = false
	var head := ColorRect.new()
	head.color = HEAD
	head.position = Vector2(6, 6)
	head.size = Vector2(_wide - 12.0, 34)
	add_child(head)
	head.add_child(screen._label(str(_words["title"]), screen._ui_bold, 21, PcScreen.INK, Vector2(10, 4)))
	_text = screen._label("", screen._ui_font, 21, PcScreen.INK, Vector2(20, TEXT_TOP))
	_text.size = Vector2(_wide - 40.0, 72)
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_text)
	_bar = ColorRect.new()
	_bar.color = Color("5b7f3a")
	_bar.position = Vector2(20, 88)
	_bar.size = Vector2(0, 14)
	_bar.visible = false
	add_child(_bar)
	var low: float = SIZE.y - FOOT
	_go = screen._button(str(_words["install"]), Rect2(_wide - 150.0, low, 132, 38))
	_go.pressed.connect(_on_go)
	add_child(_go)
	_later = screen._button(str(_words["later"]), Rect2(_wide - 294.0, low, 132, 38))
	_later.pressed.connect(func() -> void:
		_bring_out(false)
		_tell_moment())
	add_child(_later)
	_why = screen._button(str(_words["why"]), Rect2(18, low, 110, 38))
	_why.pressed.connect(func() -> void: why_requested.emit(_way))
	_why.visible = false
	add_child(_why)
	screen.add_child(self)
	screen.window_used.connect(_on_window_used)
	_task = screen._button(str(_words["title"]), Rect2())
	_task.pressed.connect(func() -> void:
		# Under another window it is brought forward. In front it is put away.
		_bring_out(not visible or not _pc.is_in_front(self), true)
		_tell_moment())
	_task.visible = false
	screen.hang_task(SLOT, _task, 150.0)


## The box on this computer's screen, or null when there is none.
static func on(screen: PcScreen) -> UpdateWindow:
	for child: Node in screen.get_children():
		if child is UpdateWindow and not child.is_queued_for_deletion():
			return child as UpdateWindow
	return null


## How it is with the box now, as GuideUpdates calls it, or "" when nothing is left to do about an update here.
func moment() -> String:
	if not _is_there:
		return ""
	if _run != null and _run.is_running():
		return GuideUpdates.BUSY
	if not visible or not _pc.is_in_front(self):
		return GuideUpdates.AWAY
	return GuideUpdates.STUCK if not _way.is_empty() else GuideUpdates.REFUSED if _wrong else GuideUpdates.OPEN


func _tell_moment() -> void:
	if moment() != _was_moment:
		_was_moment = moment()
		moment_changed.emit()


func detach() -> void:
	if _run != null:
		_run.kill()
	_pc.drop_task(SLOT)
	queue_free()


## The order list can come to the screen after the box has.
func _find_place() -> void:
	if _at.is_finite():
		position = Vector2(_at.x, _at.y - (size.y - SIZE.y))
		return
	var right: float = _pc.size.x - _wide - PcScreen.EDGE
	if _pc._orders == null and _pc.is_mail_in_use():
		position = Vector2(right, maxf(PcScreen.MAIL_TOP - size.y - 4.0, 0.0))
		return
	position = Vector2(OVER_ORDERS if _pc._orders != null and OVER_ORDERS + _wide <= _pc.size.x else right, _pc.size.y - PcScreen.TASKBAR - size.y - 4.0)


## Out on the screen, or put away. `asked` is when the player has pressed its button in the task bar: then it comes out over whatever is there.
func _bring_out(out: bool, asked: bool = false) -> void:
	_is_out = out
	_asked_for = out and asked
	_show_or_wait()
	move_to_front()


func _show_or_wait() -> void:
	visible = _is_out and (_asked_for or not _pc.is_server_in_use())


## Another window is in use. When the box moves or comes back it is in front.
func _on_window_used() -> void:
	var was: Vector2 = position
	var was_visible: bool = visible
	if _pc.window_in_use() != _beside:
		_beside = _pc.window_in_use()
		_asked_for = false
	_find_place()
	_show_or_wait()
	if visible and (position != was or not was_visible):
		move_to_front()
	_tell_moment()


## `there`: something is left to do about it. `waits`: it is installed and wants a restart.
func show_state(there: bool, waits: bool) -> void:
	if there != _is_there or waits != _waits:
		_way = {}
		_wrong = false
		_forbidden = ""
		_bring_out(there)
	_is_there = there
	_waits = waits
	_find_place()
	_pc.show_task(SLOT, there)
	_fill()
	_tell_moment()


## Somebody sits down, and there it is again.
func come_back() -> void:
	if _is_there:
		_bring_out(true)
		_tell_moment()


func _fill() -> void:
	if _run != null and _run.is_running():
		return
	_bar.visible = false
	_go.text = str(_words["restart" if _waits else "install"])
	_go.disabled = false
	_later.disabled = false
	_go.visible = _forbidden == ""
	_later.position.x = _wide - (294.0 if _go.visible else 150.0)
	_why.visible = not _way.is_empty()
	if _forbidden != "":
		_write(_forbidden, BAD)
	elif _way.is_empty():
		_write(str((_words["restart_lines" if _waits else "lines"] as Array)[0]), PcScreen.INK)


func _write(text: String, colour: Color) -> void:
	_text.text = text
	_text.add_theme_color_override("font_color", colour)
	_fit()


## As tall as its words need, with the buttons under them. It grows upwards: the lower edge stays where it is.
func _fit() -> void:
	var font: Font = _pc._ui_font
	var words_size: Vector2 = font.get_multiline_string_size(_text.text, HORIZONTAL_ALIGNMENT_LEFT, _text.size.x, 21)
	var between: float = float(_text.get_theme_constant("line_spacing")) * maxf(roundf(words_size.y / font.get_height(21)) - 1.0, 0.0)
	var high: float = ceilf(words_size.y + between)
	size.y = maxf(SIZE.y, TEXT_TOP + high + 10.0 + FOOT)
	_text.size.y = size.y - TEXT_TOP - FOOT - 6.0
	for button: Button in [_go, _later, _why]:
		button.position.y = size.y - FOOT
	_find_place()


## The host's answer to Install. When it could not be fetched the way there comes along.
func show_result(reply: Dictionary) -> void:
	_wrong = not bool(reply.get("ok", false))
	if not _wrong:
		_way = {}
		_fill()
		_tell_moment()
		return
	_way = reply.get("connect", {}) as Dictionary
	if str(reply.get("code", "")) == "NOT_ALLOWED":
		_forbidden = str(reply.get("text", ""))
	_fill()
	_write(str(reply.get("text", "")), BAD)
	_tell_moment()


func _on_go() -> void:
	if Time.get_ticks_msec() - _pressed_at < DOUBLE_CLICK or (_run != null and _run.is_running()):
		return
	_pressed_at = Time.get_ticks_msec()
	if _waits:
		restart_requested.emit()
		return
	_way = {}
	_why.visible = false
	_go.disabled = true
	_later.disabled = true
	_write(str(_words["working"]), PcScreen.INK)
	_bar.visible = true
	_bar.size.x = 0.0
	_run = create_tween()
	# As such bars do: quickly to nearly there, and then the rest.
	_run.tween_property(_bar, "size:x", (_wide - 40.0) * 0.82, WORKING * 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_run.tween_interval(WORKING * 0.35)
	_run.tween_property(_bar, "size:x", _wide - 40.0, WORKING * 0.2)
	_run.finished.connect(func() -> void: install_requested.emit())
	_tell_moment()
