class_name Sheet
extends Control
## A sheet of paper taped to the middle of the screen. Base for every paper panel.
##
## It dims nothing behind it. It drops in over 140 ms with a small settle and leaves
## faster. Esc or the Close control closes it. It never changes the mouse mode: listen
## to `opened` and `closed` and do that in the game.

const Paper := preload("res://ui/paper_theme.gd")
const Icon := preload("res://ui/marker_icon.gd")

signal opened
signal closed

const DROP_TIME := 0.14
const LEAVE_TIME := 0.07
## A second click this soon is the same click, not a new wish.
const DOUBLE_CLICK_MS := 450

## Design size of the paper at 1080p. It grows if the content needs more room.
var sheet_size: Vector2 = Vector2(760, 600)
## A degree or so, different for each kind of sheet.
var tilt_degrees: float = -0.7
var is_open: bool = false
var covered: bool = false          ## another sheet lies on top of it
var _focus_before: Control
## Subclasses add their controls here.
var content: VBoxContainer
## How much of the left edge belongs to the step card and to what is said, in the
## sheet's own units. A wide sheet moves to the right of it when the screen has the room.
var left_room: float = 0.0
## A sheet with tabs has pages of many sizes. When this is set, its upper left corner is where it would be for a
## sheet of this size, so that the tabs stay under the mouse.
var corner_of: Vector2 = Vector2.ZERO

var _paper: PaperBack
var _margin: MarginContainer
var _title: Label
var _header: HBoxContainer
var _header_buttons: HBoxContainer
var _close_button: Button
var _first_focus: Control
var _tween: Tween
var _clicked_at: int = -DOUBLE_CLICK_MS
## Where the paper has lain since it was opened: a height, and the top edge that went with it.
var _tops: Dictionary = {}
var _tops_room: Vector2 = Vector2.ZERO

## A paper that grows or shrinks no more than this keeps its top where it was. A sentence that comes or
## goes must not move the button that was just pressed.
const KEEPS_TOP := 90.0


func _init() -> void:
	theme = Paper.make()
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_paper = PaperBack.new()
	add_child(_paper)
	_margin = MarginContainer.new()
	_margin.add_theme_constant_override("margin_left", 30)
	_margin.add_theme_constant_override("margin_right", 30)
	_margin.add_theme_constant_override("margin_top", 34)
	_margin.add_theme_constant_override("margin_bottom", 26)
	_paper.add_child(_margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	_margin.add_child(column)

	_header = HBoxContainer.new()
	_header.add_theme_constant_override("separation", 10)
	column.add_child(_header)
	_title = Label.new()
	_title.theme_type_variation = "Title"
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_header.add_child(_title)
	_header_buttons = HBoxContainer.new()
	_header_buttons.add_theme_constant_override("separation", 10)
	_header.add_child(_header_buttons)
	_close_button = make_button("Close", "close")
	_close_button.pressed.connect(_cancel)
	_header.add_child(_close_button)
	column.add_child(HSeparator.new())

	content = VBoxContainer.new()
	content.add_theme_constant_override("separation", 10)
	content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(content)


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	resized.connect(_layout)
	_layout()


## Show the sheet. Emits `opened`.
func open_sheet() -> void:
	var was_open: bool = is_open
	is_open = true
	visible = true
	if not was_open:
		_tops.clear()
	_layout()
	if is_inside_tree():
		_stop_tween()
		if not was_open:
			_drop_in()
		if _first_focus != null and _first_focus.is_inside_tree():
			_first_focus.grab_focus()
		else:
			_close_button.grab_focus()
	if not was_open:
		opened.emit()


## Wrapped text only knows its height once it has its width, a frame or two later. The
## paper is measured again before it is shown, so it never arrives too tall and shrinks.
func _drop_in() -> void:
	_paper.modulate.a = 0.0
	for i: int in 2:
		await get_tree().process_frame
		if not is_open:
			_paper.modulate.a = 1.0
			return
		_layout()
	_paper.modulate.a = 1.0
	var rest: Vector2 = _paper.position
	_paper.position = rest + Vector2(0, -36)
	_tween = create_tween()
	_tween.tween_property(_paper, "position", rest, DROP_TIME).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_tween.tween_callback(_layout)


## Put the sheet away. Emits `closed` when it has gone.
func close_sheet() -> void:
	if not is_open:
		return
	is_open = false
	if not is_inside_tree():
		_finish_close()
		return
	var focused: Control = get_viewport().gui_get_focus_owner()
	if focused != null and is_ancestor_of(focused):
		focused.release_focus()
	_stop_tween()
	_tween = create_tween()
	_tween.tween_property(_paper, "position", _paper.position + Vector2(0, 26), LEAVE_TIME).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_tween.tween_callback(_finish_close)


## Lay it under another sheet for a while. It is still open, with everything typed in it.
func cover() -> void:
	covered = true
	_focus_before = get_viewport().gui_get_focus_owner()
	if _focus_before != null and not is_ancestor_of(_focus_before):
		_focus_before = null
	_stop_tween()
	visible = false


func uncover() -> void:
	covered = false
	visible = true
	_paper.modulate.a = 1.0
	_layout()
	if is_instance_valid(_focus_before) and _focus_before.is_visible_in_tree():
		_focus_before.grab_focus()


func set_title(text: String) -> void:
	_title.text = text


## A button with one of the marker icons at its left edge. Empty icon name for none.
func make_button(text: String, icon_name: String = "") -> Button:
	var button := Button.new()
	button.text = text
	if icon_name != "":
		button.theme_type_variation = "IconButton"
		var mark: Control = Icon.new(icon_name, Paper.MARKER_BLACK, 22.0)
		mark.name = "Mark"
		mark.set_anchors_preset(Control.PRESET_CENTER_LEFT)
		mark.position = Vector2(12, -12)
		button.add_child(mark)
	return button


## Add a button to the top row, left of Close. Used for the reality note.
func add_header_button(text: String, icon_name: String) -> Button:
	var button: Button = make_button(text, icon_name)
	_header_buttons.add_child(button)
	return button


func make_heading(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.theme_type_variation = "Heading"
	return label


## A paragraph that wraps to the sheet's width.
func make_text(text: String, variation: String = "") -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.custom_minimum_size.x = 200.0
	if variation != "":
		label.theme_type_variation = variation
	return label


## Call after changing the content, so the paper is big enough for it.
func refit() -> void:
	_layout()
	if is_inside_tree():
		_layout.call_deferred()


## True when this click came so soon after the last one that it is the same one.
func is_double_click() -> bool:
	var now: int = Time.get_ticks_msec()
	if now - _clicked_at < DOUBLE_CLICK_MS:
		return true
	_clicked_at = now
	return false


## What Esc and the Close control do. Sheets with a question open override this.
func _cancel() -> void:
	close_sheet()


func _input(event: InputEvent) -> void:
	if is_open and not covered and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_cancel()


func _finish_close() -> void:
	visible = false
	covered = false
	_layout()
	closed.emit()


func _stop_tween() -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = null
	_layout()


func _layout() -> void:
	if _paper == null:
		return
	var room: Vector2 = size if size.x > 0.0 else sheet_size + Vector2(80, 80)
	var wanted: Vector2 = sheet_size
	var needed: Vector2 = _margin.get_combined_minimum_size()
	wanted.x = maxf(wanted.x, needed.x)
	wanted.y = maxf(wanted.y, needed.y)
	wanted.x = minf(wanted.x, maxf(room.x - 40.0, 200.0))
	wanted.y = minf(wanted.y, maxf(room.y - 50.0, 200.0))
	if _tween != null and _tween.is_valid() and _tween.is_running():
		return
	_paper.size = wanted
	_paper.position = ((room - wanted) / 2.0 + Vector2(0, 6)).round()
	if is_open:
		_paper.position.y = _held_top(_paper.position.y, wanted.y, room)
	if corner_of != Vector2.ZERO:
		var top: float = maxf((room.y - corner_of.y) / 2.0, 20.0)
		_paper.position = Vector2((room.x - minf(corner_of.x, room.x - 40.0)) / 2.0, minf(top, maxf(room.y - wanted.y - 16.0, 20.0))).round()
	_paper.position.x = clampf(left_room, _paper.position.x, maxf(room.x - wanted.x - 20.0, _paper.position.x))
	_paper.pivot_offset = wanted / 2.0
	# The sheet lies straight. Tilted text went soft and its boxes no longer met the
	# paper's edge. Only the tape is crooked.
	_paper.rotation = 0.0
	_paper.position = _paper.position.round()
	_margin.position = Vector2.ZERO
	_margin.size = wanted
	_paper.queue_redraw()


## Text only finds its height a frame or two late, so the paper can be far too tall for a moment. That is
## why every place is remembered, and not only the last one.
func _held_top(middle: float, height: float, room: Vector2) -> float:
	if room != _tops_room:
		_tops.clear()
		_tops_room = room
	for other: float in _tops:
		if absf(other - height) <= KEEPS_TOP:
			return clampf(float(_tops[other]), minf(20.0, middle), maxf(room.y - height - 16.0, minf(20.0, middle)))
	_tops[height] = middle
	return middle


## The paper itself: a hard short shadow, the sheet, a 1-pixel edge, a strip of tape.
class PaperBack:
	extends Control

	const PaperColours := preload("res://ui/paper_theme.gd")

	## Without tape it was not put up anywhere. It lies there.
	var taped: bool = true
	## Where the bottom has been torn off, from the left side to the right. Empty: it is whole.
	var torn: PackedVector2Array = PackedVector2Array():
		set(value):
			if value != torn:
				torn = value
				queue_redraw()

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP

	func _draw() -> void:
		var sheet := Rect2(Vector2.ZERO, size)
		if torn.size() < 2:
			draw_rect(Rect2(Vector2(5, 6), size), PaperColours.SHADOW, true)
			draw_rect(sheet, PaperColours.PAPER, true)
			draw_rect(sheet.grow(-0.5), PaperColours.MARKER_BLACK, false, 1.0)
		else:
			var left: PackedVector2Array = torn.duplicate()
			left.append_array([Vector2(size.x, 0), Vector2.ZERO])
			draw_set_transform(Vector2(5, 6))
			draw_colored_polygon(left, PaperColours.SHADOW)
			draw_set_transform(Vector2.ZERO)
			draw_colored_polygon(left, PaperColours.PAPER)
			draw_polyline([torn[0], Vector2.ZERO, Vector2(size.x, 0), torn[-1]], PaperColours.MARKER_BLACK, 1.0)
			# The fibres show pale along the tear.
			var fibres := PackedVector2Array()
			for point: Vector2 in torn:
				fibres.append(point - Vector2(0, 1.5))
			draw_polyline(fibres, PaperColours.PAPER_LIGHT, 3.0)
			draw_polyline(torn, PaperColours.PENCIL, 1.0, true)
		if not taped:
			return
		# Tape, torn by hand at both ends and not put on straight.
		var middle := Vector2(size.x * 0.5 + 14.0, 2.0)
		var half := Vector2(62.0, 15.0)
		var lean: float = deg_to_rad(-3.2)
		var outline: Array[Vector2] = [
			Vector2(-half.x, -half.y), Vector2(half.x - 3.0, -half.y), Vector2(half.x + 2.0, -half.y * 0.4),
			Vector2(half.x - 2.0, half.y * 0.2), Vector2(half.x + 1.0, half.y), Vector2(-half.x + 2.0, half.y),
			Vector2(-half.x - 2.0, half.y * 0.3), Vector2(-half.x + 3.0, -half.y * 0.3),
		]
		var tape := PackedVector2Array()
		for corner: Vector2 in outline:
			tape.append(middle + corner.rotated(lean))
		draw_colored_polygon(tape, PaperColours.TAPE)
		tape.append(tape[0])
		draw_polyline(tape, PaperColours.PAPER_DARK, 1.0)
