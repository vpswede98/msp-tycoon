class_name TerminalWindow
extends Panel
## Terminal: what is typed here goes through the blue cable to the box at its other end, and what that box answers comes back. The program is on
## a computer for as long as the cable is in it, and has a button on the task bar.
##
## The conversation is a CliSession. It gives commands, this window asks for them with commands_wanted, and whoever carries them out answers
## with show_replies(). The words are in data/console_steps.json, under "window".

## Ask the host for these in this order, stop at the first it refuses, and give all the replies to show_replies().
signal commands_wanted(commands: Array)
signal note_requested(note_id: String)
## The window has been opened, closed or used in a way that the card may care about.
signal used

const NOTE := "command_line"
const SLOT := "terminal"
const TASK_WIDTH := 128.0
const LONGEST := 160                  ## letters in a line
const FOOT := 34.0
const HEAD := 50.0
const START := 2.9                    ## seconds a box needs before it answers again, as long as its lamps go

var _pc: PcScreen
var _words: Dictionary = {}
var _text: TerminalText
var _foot: Label
var _task: Button
var _session: CliSession
var _state: Dictionary = {}
var _pc_id: String = ""
var _box: String = ""                 ## the box at the other end, or ""
var _known: Array = []                ## when it started the last time, and whether it has power
var _asking: bool = false             ## the host is being asked now
var _ask: String = ""
var _history: PackedStringArray = PackedStringArray()
var _history_at: int = 0
var _is_wanted: bool = false
var _calls: float = 0.0
var _is_flashing: bool = false


## Give a PC the program. It is closed, and has a button on the task bar.
static func attach(screen: PcScreen) -> TerminalWindow:
	var window := TerminalWindow.new()
	window._setup(screen)
	return window


func detach() -> void:
	_pc.drop_task(SLOT)
	queue_free()


## A new state. `pc_id` is the computer this is on.
func set_state(state: Dictionary, pc_id: String) -> void:
	_state = state
	_pc_id = pc_id
	var now: String = box_at(state, pc_id)
	if _asking:
		_session.see(state)
		return
	if now != _box:
		_box = now
		_begin()
		return
	if _box == "":
		return
	if _how_it_is() != _known:
		# Its plug has been moved, or somebody has held its button in.
		_begin(true)
		return
	_session.see(state)
	_show_line(_text.typed, _text.caret)


## The box whose blue cable is in this computer, or "".
static func box_at(state: Dictionary, pc_id: String) -> String:
	for id: String in state["devices"]:
		if str((state["devices"][id] as Dictionary).get("console_to", "")) == pc_id and pc_id != "":
			return id
	return ""


## What came of commands_wanted, one reply for each command that was asked for, up to the first that was refused.
func show_replies(replies: Array[Dictionary], state: Dictionary, has_restarted: bool = false) -> void:
	_asking = false
	_state = state
	_known = _how_it_is()
	var lines: Array[String] = _session.answer(replies, state)
	if has_restarted:
		_text.wait(START)
	_text.write(lines)
	_ask = ""
	_show_line("")
	used.emit()


func open() -> void:
	visible = true
	move_to_front()
	_text.grab_focus()
	paint_task()
	used.emit()


## What stands in it is there the next time.
func close() -> void:
	visible = false
	if _text.has_focus():
		_text.release_focus()
	paint_task()
	used.emit()


## The computer has been without power.
func forget() -> void:
	close()
	_history.clear()
	_history_at = 0
	_text.wipe()
	_begin()


## Whether this is where the next step happens. Its button on the task bar then calls until the window is open.
func set_wanted(on: bool) -> void:
	if on != _is_wanted:
		_is_wanted = on
		_calls = 0.0
		_is_flashing = false
		paint_task()


## The box answers, and the window is there to see it.
func is_talking() -> bool:
	return visible and _box != "" and _session.is_alive()


func is_asking_for_password() -> bool:
	return _ask == "password"


func has_cable() -> bool:
	return _box != ""


func prompt() -> String:
	return _session.prompt()


## Whoever comes to it now is only let in with a password, if it has one: nobody has typed enable since the window was opened.
func is_at_the_door() -> bool:
	return is_talking() and (_ask == "password" or _session.prompt().ends_with(">"))


## Everything that stands in the window. See TerminalText.as_read().
func as_read() -> Array[String]:
	return _text.as_read()


func text() -> TerminalText:
	return _text


# ---------------------------------------------------------------------------
# Building

func _setup(screen: PcScreen) -> void:
	_pc = screen
	_words = GuideConsole.file()["window"]
	_session = CliSession.new()
	add_theme_stylebox_override("panel", screen._raised(PcScreen.FRAME))
	_text = TerminalText.new()
	_text.setup(screen._mono_font, screen._style_scroll_bar)
	var room: Vector2 = screen.size - Vector2(PcScreen.EDGE * 2.0, PcScreen.TASKBAR + PcScreen.EDGE * 2.0)
	size = Vector2(minf(_text.wanted_width() + 12.0, room.x), room.y)
	# Not over the whole desktop: what is behind it is still there.
	position = Vector2(screen.size.x - PcScreen.EDGE - size.x, PcScreen.EDGE)
	visible = false
	screen.add_child(self)
	var bar := ColorRect.new()
	bar.color = PcScreen.TITLE
	bar.position = Vector2(6, 6)
	bar.size = Vector2(size.x - 12.0, 38)
	add_child(bar)
	bar.add_child(screen._label(str(_words["title"]), screen._ui_bold, 22, Color.WHITE, Vector2(10, 5)))
	var shut: Button = screen._button(str(_words["close"]), Rect2(bar.size.x - 101.0, 3, 98, 32))
	shut.pressed.connect(close)
	bar.add_child(shut)
	var note: Button = screen._button(str(_words["note"]), Rect2(bar.size.x - 257.0, 3, 148, 32))
	note.add_theme_font_size_override("font_size", 18)
	note.pressed.connect(func() -> void: note_requested.emit(NOTE))
	bar.add_child(note)
	_text.position = Vector2(6, HEAD)
	_text.size = Vector2(size.x - 12.0, size.y - HEAD - FOOT)
	_text.pressed_key.connect(_on_key)
	_text.clicked.connect(_on_click)
	add_child(_text)
	_foot = screen._label("", screen._ui_font, 18, PcScreen.INK, Vector2(14, size.y - FOOT + 5.0))
	add_child(_foot)
	_task = screen._button(str(_words["title"]), Rect2())
	_task.pressed.connect(_on_task)
	screen.hang_task(SLOT, _task, TASK_WIDTH)
	paint_task()


# ---------------------------------------------------------------------------
# The box at the other end

func _how_it_is() -> Array:
	var box: Dictionary = (_state.get("devices", {}) as Dictionary).get(_box, {}) as Dictionary
	return [box.get("started", {}), bool(box.get("powered", false))]


## Another box, or the same one from the beginning. What was said before stays above it. `starts`: it has only just got its power, or been emptied.
func _begin(starts: bool = false) -> void:
	_ask = ""
	_history_at = _history.size()
	if _text.prompt != "":
		# The line that was begun stays where it is, and there is a blank one under it.
		_text.write([_text.prompt + ("" if _text.is_secret else _text.typed), ""] as Array[String], true)
	_known = _how_it_is()
	if _state.has("lab") and not (_session is CliLab):
		_session = CliLab.new()  # on a sheet it knows more: an address of its own
	if _box != "":
		_text.write(_session.open(_state, _box), true)
		if starts and bool(_known[1]):
			_text.wait(START)  # last: what is written at once ends the waiting
	_show_line("")


## The line that waits, and what stands at the foot of the window.
func _show_line(line: String, at: int = -1) -> void:
	var before: String = _session.prompt() if _box != "" else ""
	var secret: bool = _ask == "password"
	if before == "":
		line = ""  # it is the other end that writes back what is typed, and there is nobody
	_text.set_line(before, line, at, secret)
	_foot.text = str(_words["nothing" if _box == "" else "quiet" if before == "" else _about_the_password() if secret else "joined"]).format({"password": CliSession.old_password()})


## Which password it is that it wants. While nobody has got in to it yet, the card says what there is to say of that.
func _about_the_password() -> String:
	var kept: String = str(((_state["devices"] as Dictionary)[_box] as Dictionary).get("secret", ""))
	return "secret" if kept == "" else "secret_old" if Console.is_old_secret(kept) else "secret_own"


# ---------------------------------------------------------------------------
# Keys

func _on_key(key: InputEventKey) -> void:
	if _box == "" or not _session.is_alive() or _asking or _text.is_waiting():
		return
	if _text.is_writing():
		_text.finish()
	var line: String = _text.typed
	var at: int = _text.caret
	var letter: String = String.chr(key.unicode) if key.unicode >= 32 and key.unicode != 127 else ""
	if key.ctrl_pressed and not key.alt_pressed:
		_on_control(key.keycode)
		return
	match key.keycode:
		KEY_ENTER, KEY_KP_ENTER:
			if not key.echo:
				_on_enter()
			return
		KEY_BACKSPACE:
			if at > 0:
				_show_line(line.erase(at - 1), at - 1)
		KEY_DELETE:
			if at < line.length():
				_show_line(line.erase(at), at)
		KEY_LEFT:
			_show_line(line, maxi(at - 1, 0))
			return
		KEY_RIGHT:
			_show_line(line, mini(at + 1, line.length()))
			return
		KEY_HOME:
			_show_line(line, 0)
			return
		KEY_END:
			_show_line(line)
			return
		KEY_UP, KEY_DOWN:
			if _ask == "" and not _history.is_empty():
				_history_at = clampi(_history_at + (-1 if key.keycode == KEY_UP else 1), 0, _history.size())
				_show_line(_history[_history_at] if _history_at < _history.size() else "")
		KEY_TAB:
			if _ask == "":
				var whole: String = _session.complete(line.left(at), _state)
				_show_line(whole + line.substr(at), whole.length())
		_:
			if letter == "":
				return
			if letter == "?" and _ask == "":
				_on_question(line, at)
			elif line.length() < LONGEST:
				_show_line(line.insert(at, letter), at + 1)
	_pc.key_typed.emit(false)


## Ctrl and Z leaves the settings, as the switch itself says. Ctrl and C throws the line away, and says no to a question.
func _on_control(code: Key) -> void:
	if code == KEY_Z and _session.prompt().contains("(config"):
		_text.write([_text.prompt + _text.typed + "^Z"] as Array[String], true)
		_say("end")
	elif code == KEY_C:
		_text.write([_text.prompt + ("" if _text.is_secret else _text.typed) + "^C"] as Array[String], true)
		if _ask != "":
			_say("no" if _ask == "reload" else "")
		else:
			_show_line("")


func _on_question(line: String, at: int) -> void:
	_text.write([_text.prompt + line.left(at) + "?" + line.substr(at)] as Array[String], true)
	_text.write(_session.help(line.left(at), _state))
	_show_line(line, at)


func _on_enter() -> void:
	_pc.key_typed.emit(true)
	var line: String = _text.typed
	_text.write([_text.prompt + ("" if _text.is_secret else line)] as Array[String], true)
	if _ask == "" and line.strip_edges() != "" and (_history.is_empty() or _history[-1] != line):
		_history.append(line)
	_history_at = _history.size()
	_say(line)


func _say(line: String) -> void:
	var out: Dictionary = _session.enter(line, _state)
	_ask = str(out["ask"])
	var lines: Array[String] = []
	lines.assign(out["lines"] as Array)
	_text.write(lines)
	_show_line("")
	var commands: Array = out["commands"] as Array
	if not commands.is_empty():
		_asking = true
		commands_wanted.emit(commands)
	if bool(out["close"]):
		close()
	used.emit()


# ---------------------------------------------------------------------------
# Its button on the task bar

func _on_click() -> void:
	_pc.mouse_clicked.emit()
	move_to_front()


func _on_task() -> void:
	if visible and _pc.is_in_front(self):
		close()
	else:
		open()


## Its button on the task bar: sunken and heavier while it is the window in use, as with the others.
func paint_task() -> void:
	var used: bool = visible and _pc.is_in_front(self)
	_task.add_theme_stylebox_override("normal", _pc._sunken(PcScreen.TITLE_CALL if _is_flashing else PcScreen.FRAME_LIGHT, PcScreen.FRAME_DARK) if used or _is_flashing else _pc._raised(PcScreen.FRAME))
	_task.add_theme_font_override("font", _pc._ui_bold if used else _pc._ui_font)


## Two flashes and a rest, like the title bars of the other windows.
func _process(delta: float) -> void:
	var calls: bool = _is_wanted and not visible
	if not calls and not _is_flashing:
		return
	_calls = fmod(_calls + delta, PcScreen.CALL_CYCLE) if calls else 0.0
	var lit: bool = calls and (_calls < 0.38 or (_calls > 0.62 and _calls < 1.0))
	if lit != _is_flashing:
		_is_flashing = lit
		paint_task()
