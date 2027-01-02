class_name Slip
extends PanelContainer
## A loose piece of paper beside the big sheet, small enough to leave the drawing in sight. Base for the lists and slips of network mode.

const Paper := preload("res://ui/paper_theme.gd")
const Icon := preload("res://ui/marker_icon.gd")

signal shut                            ## it has been put away

var body: VBoxContainer
var _head: HBoxContainer
var _title: Label
var _put_at: Vector2 = Vector2.INF           ## where it was wanted. INF is a slip that others lay out
var _room: Rect2 = Rect2()
var _is_centred: bool = false


func _init(title: String = "", closes: bool = true) -> void:
	theme = Paper.make()
	mouse_filter = Control.MOUSE_FILTER_STOP
	minimum_size_changed.connect(func() -> void: _fit.call_deferred())
	var paper: StyleBoxFlat = Paper.flat(Paper.PAPER, Paper.MARKER_BLACK, Vector4i(1, 1, 1, 1), 16.0, 12.0)
	paper.shadow_color = Color(0.06, 0.05, 0.03, 0.42)
	paper.shadow_size = 1
	paper.shadow_offset = Vector2(5, 6)
	add_theme_stylebox_override("panel", paper)
	body = VBoxContainer.new()
	body.add_theme_constant_override("separation", 8)
	add_child(body)
	if title == "" and not closes:
		return
	_head = HBoxContainer.new()
	body.add_child(_head)
	_title = Label.new()
	_title.text = title
	_title.theme_type_variation = "Heading"
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_head.add_child(_title)
	if closes:
		var close: Button = button("", "cross")
		close.name = "Close"
		close.tooltip_text = "Put it away (Esc)"
		close.pressed.connect(put_away)
		_head.add_child(close)


func set_title(text: String) -> void:
	_title.text = text


func put_away() -> void:
	if visible:
		visible = false
		shut.emit()


## A button with a drawn icon, with words beside it or not.
static func button(text: String, icon: String = "", side: float = 20.0) -> Button:
	var made := Button.new()
	made.text = text
	if icon == "":
		return made
	made.theme_type_variation = "IconButton"
	var mark: Control = Icon.new(icon, Paper.MARKER_BLACK, side)
	mark.name = "Mark"
	mark.set_anchors_preset(Control.PRESET_CENTER_LEFT)
	mark.position = Vector2(12, -side * 0.5 - 1.0)
	made.add_child(mark)
	if text == "":
		made.theme_type_variation = ""
		made.custom_minimum_size = Vector2(side + 20.0, side + 18.0)
		mark.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	return made


static func words(text: String, variation: String = "") -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if variation != "":
		label.theme_type_variation = variation
	return label


## Beside this point, and all of it inside `room`.
func lay_at(at: Vector2, room: Rect2) -> void:
	_put_at = at
	_room = room
	_is_centred = false
	_fit()


## The room has another size now.
func keep_in(room: Rect2) -> void:
	_room = room
	if _is_centred:
		_put_at = room.get_center()
	_fit()


func lay_in_middle(room: Rect2) -> void:
	_put_at = room.get_center()
	_room = room
	_is_centred = true
	_fit()


## As big as what is on it. How high the lines are is only known when they have got their width, so this is done again when that changes.
func _fit() -> void:
	if _put_at == Vector2.INF:
		return
	var wanted: Vector2 = get_combined_minimum_size()
	size = wanted
	var to: Vector2 = _put_at - wanted * 0.5 if _is_centred else _put_at
	if not _is_centred and to.x + wanted.x > _room.end.x:
		to.x = _put_at.x - wanted.x - 60.0
	position = to.clamp(_room.position, (_room.end - wanted).max(_room.position)).round()


func _unhandled_key_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel") and _title != null and _head.has_node("Close"):
		get_viewport().set_input_as_handled()
		put_away()
