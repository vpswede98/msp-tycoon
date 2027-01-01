class_name Hud
extends Control
## What is on screen outside the sheets: a small dot, a paper tag that says what a click
## will do, one line for things that just happened, what the friend says, and a column
## at the left edge that never leaves: the card with the current step, and under it the
## sticky note with what this step needs typed in.

## A syllable of a spoken line was just written out. The room gives it a voice.
signal spoke

const LETTERS_PER_SECOND := 34.0
const LETTERS_PER_SYLLABLE := 3

const PAPER := Color("efe8d6")
const INK := Color("1b1a18")
const EDGE := Color("3a372f")
const DOT_RIM := Color(0.06, 0.055, 0.05, 0.95)
const FADED := Color("57534a")
const NOTE_YELLOW := Color("e9d877")
const NOTE_SHADE := Color("d6c45f")
const FAULT_RED := Color("d9412b")
## The left column's width at a 1080-high view.
const COLUMN := 324.0
const EDGE_GAP := 22.0
const SPEECH_SIZE := 25
## When the column is short of room.
const SPEECH_SMALL := 20

var _dot_usable: bool = false
var _dot_visible: bool = true
var _dot_open: bool = false
var _side: bool = false
var _tag: PanelContainer
var _tag_label: Label
var _prompt_low: bool = false
var _marks_there: Array[Rect2] = []   ## see set_marks()
var _tag_home: Vector2                ## where the prompt stands when nothing is in its way
var _prompt_down: float = 0.0
var _low_next: bool = false
var _tag_extra: Label
var _tag_tween: Tween
var _line: PanelContainer
var _line_label: Label
var _line_tween: Tween
var _saying: bool = false
## True while a black card or somebody on the phone has the player: what is kept is shown afterwards.
var kept_waits: bool = false
var _kept: String = ""           ## what has to be read, however much else happens. See keep()
var _kept_left: float = 0.0      ## seconds it still has to be there
var _said: float = 0.0
var _letters: int = 0
var _speech: PanelContainer
var _speech_name: Label
var _speech_label: Label
var _speech_tween: Tween
var _note: PanelContainer
var _note_label: Label
var _card: PanelContainer
var _card_task: Label
var _card_where: Label
var _card_foot: Label
var _card_tween: Tween
var _sticky: StickyNote
## What is shown can have other spaces in it than what was said. These are as they were given. See _no_break_kr()
var _step_task: String = ""
var _step_where: String = ""
var _spoken: String = ""
## A space inside an amount or before its "kr": 1 900 kr has two of them.
var _kr_space: RegEx = RegEx.create_from_string("(?<=\\d) (?=(?:\\d{3}[ \\x{00a0}])*kr\\b)")
var _font: SystemFont
var _bold: SystemFont
var _hand: FontVariation


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_font = SystemFont.new()
	_font.font_names = PackedStringArray(["Verdana", "Tahoma"])
	_font.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
	_bold = SystemFont.new()
	_bold.font_names = PackedStringArray(["Verdana", "Tahoma"])
	_bold.font_weight = 700
	_bold.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
	_hand = PaperTheme.hand_font()

	_tag = _paper(1.2)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 0)
	_tag.add_child(box)
	_tag_label = _text(_font, 26, INK)
	box.add_child(_tag_label)
	_tag_extra = _text(_font, 19, FADED)
	box.add_child(_tag_extra)
	add_child(_tag)
	_tag.visible = false

	_line = _paper(-0.8)
	_line_label = _text(_font, 23, INK)
	_line.add_child(_line_label)
	add_child(_line)
	_line.visible = false
	_line.visibility_changed.connect(func() -> void: _place.call_deferred())

	_speech = _paper(0.0)
	var said := VBoxContainer.new()
	said.add_theme_constant_override("separation", -2)
	_speech.add_child(said)
	_speech_name = _text(_hand, 26, FADED)
	said.add_child(_speech_name)
	_speech_label = _text(_font, SPEECH_SIZE, INK)
	_speech_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	said.add_child(_speech_label)
	add_child(_speech)
	_speech.visible = false

	_note = _paper(1.0)
	_note_label = _text(_hand, 28, INK)
	_note.add_child(_note_label)
	add_child(_note)
	_note.visible = false

	_card = _paper(0.0)
	var card_box := VBoxContainer.new()
	card_box.add_theme_constant_override("separation", 4)
	_card.add_child(card_box)
	var now: Label = _text(_hand, 24, FADED)
	now.text = "Now"
	card_box.add_child(now)
	_card_task = _text(_bold, 23, INK)
	_card_task.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	card_box.add_child(_card_task)
	_card_where = _text(_font, 19, INK)
	_card_where.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	card_box.add_child(_card_where)
	_card_foot = _text(_font, 16, FADED)
	_card_foot.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	card_box.add_child(_card_foot)
	add_child(_card)
	_card.visible = false

	_sticky = StickyNote.new()
	_sticky.hand = _hand
	add_child(_sticky)
	_sticky.visible = false

	get_viewport().size_changed.connect(_layout)
	_layout()


## An amount stays on one row: its spaces do not break. Everything else in the text is as it was, and it is as long as before.
func _no_break_kr(text: String) -> String:
	return _kr_space.sub(text, "\u00a0", true) if text.contains(" kr") or text.contains("\u00a0kr") else text


func _paper(tilt_degrees: float) -> PanelContainer:
	var style := StyleBoxFlat.new()
	style.bg_color = PAPER
	style.border_color = EDGE
	style.set_border_width_all(1)
	style.shadow_color = Color(0, 0, 0, 0.55)
	style.shadow_size = 0
	style.shadow_offset = Vector2(3, 3)
	style.content_margin_left = 14
	style.content_margin_right = 14
	style.content_margin_top = 7
	style.content_margin_bottom = 9
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", style)
	panel.rotation_degrees = tilt_degrees
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return panel


func _text(font: Font, base_size: int, colour: Color) -> Label:
	var label := Label.new()
	label.add_theme_font_override("font", font)
	label.add_theme_color_override("font_color", colour)
	label.set_meta("base", base_size)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


## One unit: 1.0 at a 1080-high view of normal shape. Everything is sized from it.
func unit() -> float:
	var view: Vector2 = get_viewport_rect().size
	return minf(view.y, view.x * 9.0 / 16.0) / 1080.0


## How much of the left edge the column takes, in pixels, with its gaps.
func column_room() -> float:
	return (COLUMN + EDGE_GAP * 2.0) * unit()


func _layout() -> void:
	var u: float = unit()
	for label: Label in [_tag_label, _tag_extra, _line_label, _note_label, _speech_name, _speech_label,
			_card_task, _card_where, _card_foot, _card.get_child(0).get_child(0) as Label]:
		label.add_theme_font_size_override("font_size", maxi(13, roundi(float(label.get_meta("base")) * u)))
	var inner: float = COLUMN * u - 30.0
	_card_task.custom_minimum_size.x = inner
	_card_where.custom_minimum_size.x = inner
	_card_foot.custom_minimum_size.x = inner
	_sticky.unit = u
	_sticky.refit()
	_place.call_deferred()
	queue_redraw()


func _place() -> void:
	_prompt_down = 0.0
	var view: Vector2 = get_viewport_rect().size
	var u: float = unit()
	var gap: float = EDGE_GAP * u
	# Low enough to leave what is pointed at, and a yellow tag on it, in sight.
	var high: float = 0.61 if not _prompt_low else 0.80 if _speech.visible else 0.90
	_tag.position = Vector2(view.x * 0.5 + view.y * 0.04, view.y * high)
	var beside: float = view.x - _tag.position.x - 28.0 - gap
	_cut_to(_tag_label, beside)
	_cut_to(_tag_extra, beside)
	_tag.reset_size()

	_fold_card(false)
	_card.position = Vector2(gap, gap).round()

	# Walking: he speaks across the bottom. At a screen or a sheet the bottom belongs to
	# what the player is working on, so he speaks in the column instead.
	_fit_speech(SPEECH_SIZE)
	_sticky.modulate.a = 1.0
	if _side and _speech.visible:
		_make_room()
	if _side:
		_speech.position = Vector2(gap, view.y - _speech_foot() - _speech.size.y).round()
	else:
		_speech.position = Vector2((view.x - _speech.size.x) * 0.5, view.y - 38.0 * u - _speech.size.y).round()

	# In the middle of the view, and clear of the column when that is in use.
	var room: float = minf(view.x - (column_room() if _side else gap) * 2.0 - 28.0, 1180.0 * u)
	_note.reset_size()
	if _side and _note.visible:
		# Both are at the top: it stays clear of the note as well.
		room = minf(room, view.x - (_note.size.x + gap * 2.8) * 2.0 - 28.0)
	_cut_to(_line_label, room)
	_line.reset_size()
	var line_y: float = 12.0 * u
	if not _side:
		line_y = (_speech.position.y if _speech.visible else view.y * 0.93) - _line.size.y - 16.0 * u
	_line.position = Vector2((view.x - _line.size.x) * 0.5, line_y).round()
	# What a click does never lies under it. This is for the prompt at the foot of the view.
	if _line.visible and _tag.visible and _line.get_rect().grow(6.0 * u).intersects(_tag.get_rect()):
		_tag.position.y = _line.position.y - _tag.size.y - 22.0 * u
	# And while a paper is held up it stands right above whoever is speaking.
	if _prompt_low and _speech.visible and not _side:
		_tag.position.y = minf(_tag.position.y, _speech.position.y - _tag.size.y - 14.0 * u)
	_tag_home = _tag.position
	_clear_of_marks()

	_note.reset_size()
	_note.position = Vector2(view.x - _note.size.x - gap * 1.4, gap * 1.6).round()


## A paper is as wide as its line, until the line is too long for its place: then it goes on in a new row.
func _cut_to(label: Label, room: float) -> void:
	var px: int = label.get_theme_font_size("font_size")
	var font: Font = label.get_theme_font("font")
	var long: bool = font.get_multiline_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > room
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if long else TextServer.AUTOWRAP_OFF
	label.custom_minimum_size = _wrapped(label, room, px) if long else Vector2.ZERO


## The room a label needs for its text at this width. It only finds that out itself a frame later.
func _wrapped(label: Label, width: float, px: int) -> Vector2:
	var font: Font = label.get_theme_font("font")
	var text: Vector2 = font.get_multiline_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, width, px, -1,
			TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND)
	# A label puts its own spacing between lines, which the font's measure leaves out.
	var rows: float = maxf(1.0, roundf(text.y / font.get_height(px)))
	return Vector2(ceilf(minf(text.x + 2.0, width)), ceilf(text.y + float(label.get_theme_constant("line_spacing")) * (rows - 1.0)) + 4.0)


## The paper is cut for the whole line at once, at the width it has here. A wrapped label
## only learns its height a frame later, and by then the paper was too short.
func _fit_speech(base_size: int) -> void:
	var u: float = unit()
	var width: float = (COLUMN * u - 30.0) if _side else minf(get_viewport_rect().size.x * 0.56, 1080.0 * u)
	var px: int = maxi(13, roundi(float(base_size) * u))
	_speech_label.add_theme_font_size_override("font_size", px)
	_speech_label.custom_minimum_size = Vector2(width, _wrapped(_speech_label, width, px).y)
	_speech.reset_size()
	_speech.size = _speech.get_combined_minimum_size()


## In the column the task, the numbers and what is said share one edge. What is said now
## goes first: it is written smaller, then the task folds to its heading, and last the
## numbers are put away. All of it is back when the line has been said.
func _make_room() -> void:
	if _speech_fits():
		return
	_fit_speech(SPEECH_SMALL)
	if _speech_fits():
		return
	_fold_card(true)
	if _speech_fits():
		return
	_sticky.modulate.a = 0.0


func _speech_fits() -> bool:
	var u: float = unit()
	var taken: float = _card.position.y + _card.size.y if _card.visible else 0.0
	if _sticky.visible:
		taken = _sticky.position.y + _sticky.size.y
	return taken + 14.0 * u <= get_viewport_rect().size.y - _speech_foot() - _speech.size.y


## Clear of the bottom edge, so it is plain that the paper ends there and nothing more is
## written under it.
func _speech_foot() -> float:
	return maxf(EDGE_GAP * unit() * 1.6, 34.0 * unit())


## Folded, the card only shows what the task is called.
func _fold_card(folded: bool) -> void:
	var u: float = unit()
	_card_where.visible = _card_where.text != "" and not folded
	_card_foot.visible = _card_foot.text != "" and not folded
	_card.reset_size()
	var under: float = EDGE_GAP * u + _card.size.y if _card.visible else EDGE_GAP * u
	_sticky.position = Vector2(EDGE_GAP * u + 6.0 * u, under + 26.0 * u).round()


func _draw() -> void:
	if not _dot_visible:
		return
	var centre: Vector2 = get_viewport_rect().size * 0.5
	var radius: float = maxf(2.2, get_viewport_rect().size.y * 0.0030)
	if _dot_open:
		# Wide and empty: the light beside the socket is what the player has come to look at.
		for part: int in 4:
			var from: float = TAU * (float(part) + 0.13) / 4.0
			var to: float = TAU * (float(part) + 0.87) / 4.0
			draw_arc(centre, radius * 8.0, from, to, 14, Color(0, 0, 0, 0.45), maxf(2.5, radius * 1.1), true)
			draw_arc(centre, radius * 8.0, from, to, 14, PAPER, maxf(1.5, radius * 0.55), true)
		return
	# Pale with a dark rim: one of the two is seen against whatever is behind, pale wallpaper as well as a dark night.
	var rim: float = maxf(2.2, radius * 0.75)
	if _dot_usable:
		# A ring as well as the tag, so "usable" is a shape and not only a word.
		var ring: float = maxf(1.5, radius * 0.6)
		draw_arc(centre, radius * 3.4, 0.0, TAU, 32, DOT_RIM, ring + rim * 1.4, true)
		draw_arc(centre, radius * 3.4, 0.0, TAU, 32, PAPER, ring, true)
	draw_circle(centre, radius + rim, DOT_RIM, true, -1.0, true)
	draw_circle(centre, radius, PAPER, true, -1.0, true)


## What a click would do. An empty text hides the tag. `extra` is a second, smaller line.
func set_prompt(text: String, usable: bool, extra: String = "") -> void:
	var low: bool = _low_next
	_low_next = false
	text = _no_break_kr(text)
	extra = _no_break_kr(extra)
	if low == _prompt_low and _tag_label.text == text and _tag_extra.text == extra and _dot_usable == usable and _tag.visible == (text != ""):
		return
	_prompt_low = low
	_tag_label.text = text
	_tag_extra.text = extra
	_tag_extra.visible = extra != ""
	_tag.visible = text != ""
	_dot_usable = usable and text != ""
	_place.call_deferred()
	queue_redraw()


## The yellow tags in the room, as they are on the screen now. What a click does is written beside them and never over them.
func set_marks(there: Array[Rect2]) -> void:
	_marks_there = there
	_clear_of_marks()


## Under the yellow tags, as far as is needed. It goes back when there is plenty of room, so that it does not follow a tag that breathes.
func _clear_of_marks() -> void:
	if not _tag.visible:
		return
	var room: float = 16.0 * unit()
	if _prompt_down != 0.0 and not _is_over_a_mark(0.0, room):
		_prompt_down = 0.0
	if _is_over_a_mark(_prompt_down, 2.0):
		var down: float = 0.0
		for turn: int in _marks_there.size() + 1:
			for mark: Rect2 in _marks_there:
				if mark.grow(room * 0.5).intersects(Rect2(_tag_home + Vector2(0, down), _tag.size)):
					down = mark.end.y + room - _tag_home.y
		if _tag_home.y + down + _tag.size.y > get_viewport_rect().size.y - EDGE_GAP * unit():
			# No room under it: over the highest one.
			for mark: Rect2 in _marks_there:
				down = minf(down, mark.position.y - room - _tag.size.y - _tag_home.y)
		_prompt_down = down
	_tag.position = _tag_home + Vector2(0, _prompt_down)


func _is_over_a_mark(down: float, room: float) -> bool:
	var there := Rect2(_tag_home + Vector2(0, down), _tag.size)
	return _marks_there.any(func(mark: Rect2) -> bool: return mark.grow(room).intersects(there))


## The next prompt stands at the foot of the view, clear of what is being read in the middle of it.
func low_prompt() -> void:
	_low_next = true


## The tag shakes its head: the click did nothing, and the tag says why.
func nudge_prompt() -> void:
	if not _tag.visible:
		return
	if _tag_tween != null:
		_tag_tween.kill()
	_tag.rotation_degrees = 1.2
	_tag_tween = create_tween()
	for angle: float in [-1.4, 3.2, -0.2, 1.2]:
		_tag_tween.tween_property(_tag, "rotation_degrees", angle, 0.07).set_trans(Tween.TRANS_SINE)


## Something small is in the middle of the view: go round it instead of over it.
func open_dot(open: bool) -> void:
	if open != _dot_open:
		_dot_open = open
		queue_redraw()


## The task card in the corner, for whatever must not lie under it.
func card_rect() -> Rect2:
	return _card.get_global_rect() if _card.is_visible_in_tree() else Rect2()


func set_dot(shown: bool) -> void:
	if shown == _dot_visible:
		return
	_dot_visible = shown
	if not shown:
		_tag.visible = false
	queue_redraw()


## True while the player is at a screen or a sheet: what is said moves into the column,
## and passing lines move to the top, so the middle and the bottom stay free.
func set_side(side: bool) -> void:
	if _side == side:
		return
	_side = side
	_place.call_deferred()


## One line about something that just happened. It leaves by itself.
func say(text: String, seconds: float = 3.5) -> void:
	_line_label.text = _no_break_kr(text)
	_line.visible = true
	_line.modulate.a = 1.0
	_place.call_deferred()
	if _line_tween != null:
		_line_tween.kill()
	_line_tween = create_tween()
	_line_tween.tween_interval(seconds)
	_line_tween.tween_property(_line, "modulate:a", 0.0, 0.25)
	_line_tween.tween_callback(_line.hide)


## Something the player has to know, such as that the game is not saved. It stays for as long as it takes to read. The time only goes while it
## can be seen, and when a passing line takes its place, or a sheet, it comes back afterwards. An empty text takes it away.
func keep(text: String) -> void:
	if shows_kept():
		clear_say()
	_kept = text
	_kept_left = reading_time(text)
	if not _line.visible:
		_show_kept()


## True while it can be read. Nobody begins to talk then.
func shows_kept() -> bool:
	return _kept != "" and _line.visible and _line_label.text == _no_break_kr(_kept)


func _show_kept() -> void:
	if _kept == "" or kept_waits:
		return
	if _line_tween != null:
		_line_tween.kill()
	_line_label.text = _no_break_kr(_kept)
	_line.visible = true
	_line.modulate.a = 1.0
	# Somebody who has read half of it begins again.
	_kept_left = maxf(_kept_left, reading_time(_kept) * 0.6)
	_place.call_deferred()


func _look_after_kept(delta: float) -> void:
	if _kept == "":
		return
	if not shows_kept():
		if not _line.visible:
			_show_kept()
	elif kept_waits:
		_line.hide()
	elif _line.is_visible_in_tree():
		_kept_left -= delta
		if _kept_left <= 0.0:
			var text: String = _kept
			_kept = ""
			say(text, 0.0)


## Take the line away before its time is up.
func clear_say() -> void:
	if _line_tween != null:
		_line_tween.kill()
	_line.hide()


## The keys, for the first minute. An empty text takes the note away.
func set_note(text: String) -> void:
	_note_label.text = text
	_note.visible = text != ""
	_place.call_deferred()


## The step the player is on. It stays until the game sets another. An empty task hides
## the card.
func set_step(task: String, where: String, foot: String) -> void:
	var changed: bool = task != _step_task
	_step_task = task
	_step_where = where
	_card_task.text = _no_break_kr(task)
	_card_where.text = _no_break_kr(where)
	_card_where.visible = where != ""
	_card_foot.text = _no_break_kr(foot)
	_card_foot.visible = foot != ""
	_card.visible = task != ""
	_place.call_deferred()
	if changed and _card.visible and is_inside_tree():
		# A new card is put down, it does not fade in.
		if _card_tween != null:
			_card_tween.kill()
		_card.pivot_offset = Vector2(COLUMN * unit() * 0.5, 0)
		_card.scale = Vector2(1.06, 1.06)
		_card.rotation_degrees = -2.2
		_card_tween = create_tween().set_parallel(true)
		_card_tween.tween_property(_card, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_card_tween.tween_property(_card, "rotation_degrees", -0.6, 0.26).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func step_text() -> String:
	return (_step_task + "\n" + _step_where) if _card.visible else ""


## What has to be typed in for this step, as blocks of lines from FriendLines.note(). With no
## blocks the note is not there.
## `compare` comes from Guide.compare(), or is empty.
func set_facts(blocks: PackedStringArray, compare: Dictionary) -> void:
	_sticky.blocks = blocks
	_sticky.compare = compare
	_sticky.visible = not blocks.is_empty() or not compare.is_empty()
	_sticky.refit()
	_place.call_deferred()


func facts_text() -> String:
	return _sticky.as_text() if _sticky.visible else ""


## Something a person in the room says. It stays for `seconds`, or until the next line.
## Take the spoken line away at once, for when the scene changes under it.
func clear_speech() -> void:
	if _speech_tween != null:
		_speech_tween.kill()
	_speech.visible = false
	_spoken = ""
	_speech_label.text = ""
	_place.call_deferred()


## How long a line stays: long enough to read it twice, whoever says it.
static func reading_time(text: String) -> float:
	return 4.0 + float(text.length()) * 0.075


func speak(who: String, text: String, seconds: float) -> void:
	_speech_name.text = who
	_spoken = text
	_speech_label.text = _no_break_kr(text)
	# The line is written out as it is said. The box already has its full size.
	_speech_label.visible_characters = 0
	_said = 0.0
	_saying = true
	_speech.visible = true
	_speech.modulate.a = 0.0
	_place.call_deferred()
	if _speech_tween != null:
		_speech_tween.kill()
	_speech_tween = create_tween()
	# Wrapped text only knows its height a frame or two after it has its width, so the
	# box is put in place again while it fades in. A long line then never hangs off the edge.
	_speech_tween.tween_callback(_place)
	_speech_tween.tween_property(_speech, "modulate:a", 1.0, 0.12)
	_speech_tween.tween_callback(_place)
	_speech_tween.tween_interval(seconds)
	_speech_tween.tween_property(_speech, "modulate:a", 0.0, 0.3)
	_speech_tween.tween_callback(_speech.hide)
	_speech_tween.tween_callback(_place)


## Somebody goes on: `more` is written out after what already stands there, in the same box. For numbers that are read out one after the other.
func speak_on(who: String, already: String, more: String, seconds: float) -> void:
	var there: bool = _speech.visible and _spoken == already and already != ""
	speak(who, more if already == "" else already + " " + more, seconds)
	if already == "":
		return
	_said = float(already.length())
	_speech_label.visible_characters = already.length()
	if there:
		_speech.modulate.a = 1.0
		_speech_tween.custom_step(0.12)


## Writes a spoken line out letter by letter and says when a syllable falls.
func _process(delta: float) -> void:
	_look_after_kept(delta)
	if not _saying:
		return
	var text: String = _speech_label.text
	var before: int = int(_said)
	var last: String = text[before - 1] if before > 0 and before <= text.length() else ""
	# A breath after a full stop or a comma, the way a person talks.
	var pace: float = LETTERS_PER_SECOND * (0.22 if last in ".?:" else (0.5 if last == "," else 1.0))
	_said = minf(_said + delta * pace, float(text.length()))
	var now: int = int(_said)
	_speech_label.visible_characters = now
	for index: int in range(before, now):
		var letter: String = text[index]
		if (letter >= "a" and letter <= "z") or (letter >= "A" and letter <= "Z") or (letter >= "0" and letter <= "9"):
			_letters += 1
			if _letters % LETTERS_PER_SYLLABLE == 0:
				spoke.emit()
	if now >= text.length():
		_saying = false
		_speech_label.visible_characters = -1


## The rest of the line at once.
func finish_line() -> void:
	_saying = false
	_speech_label.visible_characters = -1


## True while a line is still being written out.
func is_writing() -> bool:
	return _saying and _speech.visible


## What is on the screen of the three papers: "jocke" when he has said his line and it still
## stands there, "step" and "note". null for one that is not there to be looked at.
func paper(which: String) -> Control:
	var found: Control = {"jocke": _speech, "step": _card, "note": _sticky}[which]
	if not visible or not found.visible or found.modulate.a < 0.99 or (which == "jocke" and _saying):
		return null
	return found


## What he said stays while the player reads something else.
func hold_speech(held: bool) -> void:
	if _speech_tween == null or not _speech_tween.is_valid():
		return
	if held:
		_speech_tween.pause()
	else:
		_speech_tween.play()


func spoken_text() -> String:
	return _spoken if _speech.visible else ""


## A yellow sticky note with handwriting. Finished lines get a pen stroke through them.
## Two addresses that should match are written under each other with a ring round the
## number that differs.
class StickyNote:
	extends Control

	var hand: Font
	var unit: float = 1.0
	var blocks := PackedStringArray()
	var compare: Dictionary = {}

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		rotation_degrees = -1.4

	## What does not fit on a line goes on below, further in: it is still the same line.
	const FURTHER_IN := "    "

	func _size_px() -> int:
		return roundi(27.0 * unit)

	func _row() -> float:
		return 33.0 * unit

	func refit() -> void:
		var rows: float = 0.0
		for block: String in blocks:
			rows += float(_rows_of(block).size()) + 0.35
		if not compare.is_empty():
			rows += 3.6
		custom_minimum_size = Vector2(Hud.COLUMN * unit - 12.0 * unit, (rows * 33.0 + 44.0) * unit)
		size = custom_minimum_size
		queue_redraw()

	## The lines of a block as they are written: one too long for the note goes on below.
	func _rows_of(block: String) -> PackedStringArray:
		var out := PackedStringArray()
		var room: float = Hud.COLUMN * unit - 44.0 * unit
		for line: String in block.split("\n"):
			var row: String = ""
			for word: String in line.split(" "):
				var longer: String = word if row == "" else row + " " + word
				if row.strip_edges() != "" and hand != null and hand.get_string_size(longer, HORIZONTAL_ALIGNMENT_LEFT, -1, _size_px()).x > room:
					out.append(row)
					longer = FURTHER_IN + word
				row = longer
			out.append(row)
		return out

	func as_text() -> String:
		var parts: PackedStringArray = blocks.duplicate()
		if not compare.is_empty():
			parts.append("%s %s / %s %s" % [compare["a_label"], compare["a"], compare["b_label"], compare["b"]])
		return "\n".join(parts)

	func _draw() -> void:
		if hand == null:
			return
		var sheet := Rect2(Vector2.ZERO, size)
		draw_rect(Rect2(Vector2(4, 5) * unit, size), Color(0, 0, 0, 0.45), true)
		draw_rect(sheet, Hud.NOTE_YELLOW, true)
		draw_rect(Rect2(Vector2.ZERO, Vector2(size.x, 20.0 * unit)), Hud.NOTE_SHADE, true)  # the glued strip
		var px: int = _size_px()
		var x: float = 16.0 * unit
		# Handwriting gets smaller when a line would run off the note.
		var widest: float = 1.0
		for block: String in blocks:
			for part: String in _rows_of(block):
				widest = maxf(widest, hand.get_string_size(part, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x)
		px = mini(px, int(float(px) * (size.x - x * 2.0) / widest))
		var y: float = 30.0 * unit + hand.get_ascent(px)
		for block: String in blocks:
			for part: String in _rows_of(block):
				draw_string(hand, Vector2(x, y), part, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Hud.INK)
				y += _row()
			y += _row() * 0.35
		if compare.is_empty():
			return
		# Two rows, number under number, and a ring round the pair that differs.
		y += _row() * 0.25
		var label_width: float = 0.0
		var long: float = 1.0
		for key: String in ["a", "b"]:
			# The values stand under each other, so the wider name decides for both rows.
			for label: String in ["a_label", "b_label"]:
				long = maxf(long, hand.get_string_size(str(compare[label]), HORIZONTAL_ALIGNMENT_LEFT, -1, px).x + hand.get_string_size(str(compare[key]), HORIZONTAL_ALIGNMENT_LEFT, -1, px).x)
		px = mini(px, int(float(px) * (size.x - x * 2.0 - 32.0 * unit) / long))
		for key: String in ["a_label", "b_label"]:
			label_width = maxf(label_width, hand.get_string_size(str(compare[key]), HORIZONTAL_ALIGNMENT_LEFT, -1, px).x)
		var start: float = x + label_width + 14.0 * unit
		# Room for the ring's line on both sides of the number it goes round.
		var air: float = 9.0 * unit
		var ring_from: float = INF
		var ring_to: float = 0.0
		var top: float = y
		for key: String in ["a", "b"]:
			draw_string(hand, Vector2(x, y), str(compare[key + "_label"]), HORIZONTAL_ALIGNMENT_LEFT, -1, px, Hud.INK)
			var at: float = start
			var parts: PackedStringArray = str(compare[key]).split(".")
			for i: int in parts.size():
				var ringed: bool = i == int(compare["octet"])
				at += air if ringed else 0.0
				draw_string(hand, Vector2(at, y), parts[i], HORIZONTAL_ALIGNMENT_LEFT, -1, px, Hud.INK)
				var width: float = hand.get_string_size(parts[i], HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
				if ringed:
					# As wide as the wider of the two, so the ring cuts through nothing.
					for other: String in ["a", "b"]:
						width = maxf(width, hand.get_string_size(str(compare[other]).get_slice(".", i), HORIZONTAL_ALIGNMENT_LEFT, -1, px).x)
					ring_from = minf(ring_from, at)
					ring_to = maxf(ring_to, at + width)
				at += width + (air if ringed else 0.0)
				if i < parts.size() - 1:
					draw_string(hand, Vector2(at, y), ".", HORIZONTAL_ALIGNMENT_LEFT, -1, px, Hud.INK)
					at += hand.get_string_size(".", HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
			y += _row()
		var centre := Vector2((ring_from + ring_to) * 0.5, top + _row() * 0.5 - hand.get_ascent(px) * 0.32)
		var reach := Vector2((ring_to - ring_from) * 0.5 + 6.0 * unit, _row() * 1.06)
		var ring := PackedVector2Array()
		for i: int in 40:
			# A loop drawn round the numbers with a pen: flat at the sides, and it does not quite close.
			var angle: float = -1.9 + float(i) / 39.0 * (TAU + 0.3)
			var out := Vector2(signf(cos(angle)) * pow(absf(cos(angle)), 0.45), signf(sin(angle)) * pow(absf(sin(angle)), 0.45))
			ring.append(centre + out * reach * (1.0 + 0.02 * sin(angle * 3.0) + 0.02 * float(i) / 39.0))
		draw_polyline(ring, Hud.FAULT_RED, 2.4 * unit, true)
		var verdict: String = "not the same mask" if str(compare["what"]) == "mask" else "not the same network"
		draw_string(hand, Vector2(x, y + _row() * 0.45), verdict, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Hud.FAULT_RED)
