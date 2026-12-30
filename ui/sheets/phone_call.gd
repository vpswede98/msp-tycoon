class_name PhoneCall
extends VBoxContainer
## A telephone call on a sheet: it rings at the other end, somebody answers, and what the
## player can say is written under what they said last. Hanging up is always possible.
##
## It decides nothing. What is said comes from the words it is given:
## {"who", "opening", "hello", "hello_again", "after", "say": [{"id", "you", "answer", "ends"}]}.
## Something that has been asked is not offered again.

const Paper := preload("res://ui/paper_theme.gd")

signal sounded(sound: String, volume_db: float)
## The player has said this. Emitted before the answer is written, so that what comes of it
## can be in `values` when it is.
signal said(id: String)
signal ended

const LETTER := 0.026
const BREATH := 0.17
const SYLLABLE := 0.085
## How long it is quiet between two rings. A real exchange waits five seconds.
const BETWEEN_RINGS := 2.6

## What can be filled in between braces.
var values: Dictionary = {}
## How long every wait is, compared with an ordinary call. Tests make it short.
var pace: float = 1.0

var _words: Dictionary = {}
var _who: Label
var _you: Label
var _line: Label
var _choices: VBoxContainer
var _asked: Dictionary = {}
var _call: int = 0        # goes up with every call and every hang-up, so an old one stops
var _busy: bool = false   # somebody is ringing, or talking
var _hurry: bool = false  # the player has read ahead


func _init() -> void:
	add_theme_constant_override("separation", 4)
	visible = false
	_you = _label("Small")
	_who = _label("Hand")
	_who.add_theme_font_size_override("font_size", 26)
	_line = _label("")
	var gap := Control.new()
	gap.custom_minimum_size.y = 8.0
	add_child(gap)
	_choices = VBoxContainer.new()
	_choices.add_theme_constant_override("separation", 0)
	add_child(_choices)


func is_on() -> bool:
	return visible


func start(words: Dictionary) -> void:
	if visible:
		return
	_words = words
	_call += 1
	var this: int = _call
	visible = true
	_busy = true
	_clear_choices()
	_who.text = ""
	_you.text = _text("ringing")
	_say_at_once("")
	for ring: int in 2:
		sounded.emit("phone_tone", -6.0)
		await _wait(1.0 + BETWEEN_RINGS)
		if this != _call:
			return
	sounded.emit("phone_pick_up", -10.0)
	await _wait(0.8)
	if this != _call:
		return
	_who.text = _text("who")
	_you.text = ""
	var again: bool = _asked.has("rung")
	await _speak(_text("hello_again" if again else "hello"), this)
	if this != _call:
		return
	_asked["rung"] = true  # they know who it was once they have been spoken to
	if not again:
		await _wait(1.3)
		if this != _call:
			return
		_you.text = _quote(_text("opening"))
		await _speak(_text("after"), this)
	if this == _call:
		_offer()


## Ends the call from this end, or does nothing when there is none.
func hang_up() -> void:
	if not visible:
		return
	_call += 1
	_busy = false
	visible = false
	_clear_choices()
	sounded.emit("phone_hang_up", -6.0)
	ended.emit()


## The first thing there is to say, for the keyboard, or null.
func first_choice() -> Button:
	return _choices.get_child(0) as Button if _choices.get_child_count() > 0 else null


func _choose(option: Dictionary) -> void:
	if _busy or not visible:
		return
	_busy = true
	var this: int = _call
	_asked[str(option["id"])] = true
	_clear_choices()
	_you.text = _quote(Paper.fill(str(option["you"]), values))
	said.emit(str(option["id"]))
	await _wait(0.5)
	if this != _call:
		return
	await _speak(Paper.fill(str(option["answer"]), values), this)
	if this != _call:
		return
	if not bool(option.get("ends", false)):
		_offer()
		return
	_asked.erase(str(option["id"]))
	await _wait(3.6)
	if this == _call:
		hang_up()


func _offer() -> void:
	_busy = false
	for raw: Variant in _words.get("say", []) as Array:
		var option: Dictionary = raw as Dictionary
		if _asked.has(str(option["id"])):
			continue
		var button := Button.new()
		button.text = _quote(Paper.fill(str(option["you"]), values))
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		button.add_theme_font_override("font", Paper.hand_font())
		button.add_theme_font_size_override("font_size", 26)
		# Something to say, not a machine's button: only a line under it when it is chosen.
		for state: String in ["normal", "pressed", "disabled"]:
			button.add_theme_stylebox_override(state, _under(Color(0, 0, 0, 0)))
		for state: String in ["hover", "focus"]:
			button.add_theme_stylebox_override(state, _under(Paper.MARKER_BLACK))
		button.pressed.connect(_choose.bind(option))
		_choices.add_child(button)
	if first_choice() != null and is_visible_in_tree():
		first_choice().grab_focus()


## Written letter by letter, with a syllable of the voice now and then, by the clock.
func _speak(text: String, this: int) -> void:
	_line.text = text
	_line.visible_characters = 0
	_hurry = false
	var began: int = Time.get_ticks_msec()
	var due: float = 0.0
	var spoken: float = -SYLLABLE
	for at: int in text.length():
		due += (LETTER if not text[at] in [".", "?", ","] else BREATH) * pace
		while not _hurry and float(Time.get_ticks_msec() - began) / 1000.0 < due:
			await get_tree().process_frame
			if this != _call:
				return
		if _hurry:
			break
		_line.visible_characters = at + 1
		if due - spoken >= SYLLABLE and text[at] != " ":
			sounded.emit("voice_birgit", -5.0)
			spoken = due
	_line.visible_characters = -1
	await _wait(0.35)


func _say_at_once(text: String) -> void:
	_line.text = text
	_line.visible_characters = -1


## A click while the line is being written shows the rest of it.
func _input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if visible and _busy and button != null and button.pressed and button.button_index == MOUSE_BUTTON_LEFT:
		_hurry = true


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds * pace).timeout


func _text(key: String) -> String:
	return Paper.fill(str(_words.get(key, "")), values)


static func _quote(text: String) -> String:
	return "\u201c%s\u201d" % text


func _clear_choices() -> void:
	for child: Node in _choices.get_children():
		_choices.remove_child(child)
		child.queue_free()


func _label(variation: String) -> Label:
	var label := Label.new()
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.custom_minimum_size.x = 200.0
	label.theme_type_variation = variation
	add_child(label)
	return label


static func _under(ink: Color) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0, 0, 0, 0)
	box.border_color = ink
	box.border_width_bottom = 2
	box.content_margin_left = 2.0
	box.content_margin_right = 2.0
	box.content_margin_top = 1.0
	box.content_margin_bottom = 1.0
	return box
