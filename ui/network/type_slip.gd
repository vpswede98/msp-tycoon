class_name TypeSlip
extends Slip
## A black window to a router on the sheet, for whoever would rather type than fill in its pages. Both show the same settings. Each box has a window of its
## own here, so what was typed to one of them, and how far in one was, is still there after a look at another.
##
## The conversation is a CliLab. What it wants done is carried out by `carry_out`, and `state_now` gives the state after that.

const LONGEST := 160                   ## letters in a line
const HIGH := 520.0
const PASTED_MOST := 400               ## lines at once

signal note_wanted(id: String)
signal sounded(sound: String, db: float)

var device_id: String = ""
var carry_out: Callable                ## takes the commands of one line, and returns a reply for each up to the first that was refused
var state_now: Callable
var _words: Dictionary
var _place: Control
var _foot: Label
var _talks: Dictionary = {}            ## id -> {"session": CliLab, "text": TerminalText, "history": PackedStringArray, "at": int}
var _state: Dictionary = {}
var _is_asking: bool = false


func _init(its_words: Dictionary) -> void:
	super(" ")
	_words = its_words["type"]
	name = "Type"
	visible = false
	_place = Control.new()
	_place.name = "Window"
	body.add_child(_place)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	body.add_child(row)
	_foot = Slip.words(" ", "Small")
	_foot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(_foot)
	var how: Button = Slip.button(str(_words["how"]), "note")
	how.name = "How"
	how.focus_mode = Control.FOCUS_NONE  # the letters go on to the window
	how.pressed.connect(func() -> void: note_wanted.emit("typed_router"))
	row.add_child(how)


func show_device(id: String, state: Dictionary) -> void:
	device_id = id
	_state = state
	if not _talks.has(id):
		_begin(id)
	for other: String in _talks:
		(_talks[other]["text"] as TerminalText).visible = other == id
	visible = true
	follow(state)
	text().grab_focus.call_deferred()


## The sheet has changed while this lies here, by what was typed or by something else.
func follow(state: Dictionary) -> void:
	_state = state
	if not visible or _is_asking:
		return
	var its: Dictionary = state["devices"][device_id]
	set_title(str(_words["title"]).format({"name": its["name"]}))
	session().see(state)
	_foot.text = str(_words["foot" if session().is_alive() else "quiet"]).format({"name": its["name"]})
	_show_line(text().typed, text().caret)


## Another sheet lies there, with other boxes.
func forget() -> void:
	visible = false
	device_id = ""
	for id: String in _talks:
		(_talks[id]["text"] as TerminalText).queue_free()
	_talks.clear()


func text() -> TerminalText:
	return _talks[device_id]["text"]


func session() -> CliLab:
	return _talks[device_id]["session"]


## Type a whole line and press Enter, as a key at a time would do it.
func enter(line: String) -> void:
	text().write([text().prompt + line] as Array[String], true)
	var talk: Dictionary = _talks[device_id]
	var history: PackedStringArray = talk["history"]
	if line.strip_edges() != "" and (history.is_empty() or history[-1] != line):
		history.append(line)
	talk["history"] = history
	talk["at"] = history.size()
	_say(line)


func _begin(id: String) -> void:
	var its_text := TerminalText.new()
	its_text.name = "Text" + id
	its_text.setup(Paper.mono_font(), func(_bar: VScrollBar) -> void: pass)
	its_text.size = Vector2(its_text.wanted_width(), HIGH)
	_place.custom_minimum_size = its_text.size
	its_text.pressed_key.connect(_on_key)
	_place.add_child(its_text)
	var talk := CliLab.new()
	_talks[id] = {"session": talk, "text": its_text, "history": PackedStringArray(), "at": 0}
	its_text.write(talk.open(_state, id), true)
	its_text.set_line(talk.prompt(), "")


func _show_line(line: String, at: int = -1) -> void:
	var before: String = session().prompt()
	text().set_line(before, line if before != "" else "", at)


# ---------------------------------------------------------------------------
# Keys, as in TerminalWindow

func _on_key(key: InputEventKey) -> void:
	if not session().is_alive() or _is_asking:
		return
	text().finish()
	var line: String = text().typed
	var at: int = text().caret
	var letter: String = String.chr(key.unicode) if key.unicode >= 32 and key.unicode != 127 else ""
	if key.ctrl_pressed and not key.alt_pressed:
		_on_control(key.keycode)
		return
	match key.keycode:
		KEY_ENTER, KEY_KP_ENTER:
			if not key.echo:
				sounded.emit("key_enter", -8.0)
				enter(line)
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
			_look_back(-1 if key.keycode == KEY_UP else 1)
		KEY_TAB:
			var whole: String = session().complete(line.left(at), _state)
			_show_line(whole + line.substr(at), whole.length())
		_:
			if letter == "":
				return
			if letter == "?":
				text().write([text().prompt + line.left(at) + "?" + line.substr(at)] as Array[String], true)
				text().write(session().help(line.left(at), _state))
				_show_line(line, at)
			elif line.length() < LONGEST:
				_show_line(line.insert(at, letter), at + 1)
	sounded.emit("key", -8.0)


func _look_back(way: int) -> void:
	var talk: Dictionary = _talks[device_id]
	var history: PackedStringArray = talk["history"]
	if history.is_empty():
		return
	talk["at"] = clampi(int(talk["at"]) + way, 0, history.size())
	_show_line(history[talk["at"]] if int(talk["at"]) < history.size() else "")


## Ctrl and Z leaves the settings, Ctrl and C throws the line away, and Ctrl and V types what has been copied somewhere else.
func _on_control(code: Key) -> void:
	match code:
		KEY_Z:
			if session().prompt().contains("(config") or session().prompt().contains("(dhcp"):
				text().write([text().prompt + text().typed + "^Z"] as Array[String], true)
				_say("end")
		KEY_C:
			text().write([text().prompt + text().typed + "^C"] as Array[String], true)
			_show_line("")
		KEY_V:
			paste(DisplayServer.clipboard_get())


## Every line of it is entered as if it had been typed. What comes after the last line break waits for Enter.
func paste(what: String) -> void:
	var lines: PackedStringArray = what.replace("\r\n", "\n").replace("\r", "\n").replace("\t", " ").split("\n")
	if lines.size() > PASTED_MOST:
		lines = lines.slice(0, PASTED_MOST)
	var first: String = text().typed.insert(text().caret, lines[0]).left(LONGEST)
	if lines.size() == 1:
		_show_line(first, mini(text().caret + lines[0].length(), first.length()))
		return
	lines[0] = first
	for line: String in lines.slice(0, -1):
		enter(line.left(LONGEST))
	text().finish()
	_show_line(lines[-1].left(LONGEST))


func _say(line: String) -> void:
	var out: Dictionary = session().enter(line, _state)
	var lines: Array[String] = []
	lines.assign(out["lines"] as Array)
	text().write(lines)
	var commands: Array = out["commands"]
	if not commands.is_empty():
		_is_asking = true
		var replies: Array[Dictionary] = carry_out.call(commands)
		_is_asking = false
		_state = state_now.call()
		text().write(session().answer(replies, _state))
	_show_line("")
	if bool(out["close"]):
		put_away()
	else:
		follow(_state)
