class_name PcFront
extends Control
## The screen of one computer on the sheet, held up in front of it: the same PcScreen that stands on the desks in the story, in its beige case.

signal shut

const PIXELS := Vector2(1280, 860)
const RIM := Vector4(34, 30, 34, 52)
const CASE := Color("b9b3a2")
const CASE_LIGHT := Color("d2cdbd")
const CASE_DARK := Color("88836f")

var screen: PcScreen
var device_id: String = ""
var _case: Control


func _init(id: String, prompt: String) -> void:
	device_id = id
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_case = Control.new()
	_case.size = PIXELS + Vector2(RIM.x + RIM.z, RIM.y + RIM.w)
	_case.mouse_filter = Control.MOUSE_FILTER_STOP
	_case.draw.connect(_draw_case)
	add_child(_case)
	var glass := Control.new()
	glass.position = Vector2(RIM.x, RIM.y)
	glass.size = PIXELS
	glass.clip_contents = true
	_case.add_child(glass)
	screen = PcScreen.new()
	screen.host_name = prompt
	screen.leave_text = "To the sheet"
	screen.size = PIXELS
	glass.add_child(screen)
	resized.connect(_lay)


func _ready() -> void:
	_lay()


func _lay() -> void:
	var room: Vector2 = size
	var share: float = minf(1.0, minf((room.x - 24.0) / _case.size.x, (room.y - 24.0) / _case.size.y))
	_case.scale = Vector2.ONE * share
	_case.position = ((room - _case.size * share) * 0.5).round()


func put_away() -> void:
	if visible:
		visible = false
		screen.leave()
		shut.emit()


func _input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		put_away()


func _draw_case() -> void:
	var whole := Rect2(Vector2.ZERO, _case.size)
	_case.draw_rect(Rect2(Vector2(8, 11), _case.size), Color(0.06, 0.05, 0.03, 0.5))
	_case.draw_rect(whole, CASE)
	_case.draw_rect(Rect2(0, 0, _case.size.x, 3), CASE_LIGHT)
	_case.draw_rect(Rect2(0, 0, 3, _case.size.y), CASE_LIGHT)
	_case.draw_rect(Rect2(0, _case.size.y - 4.0, _case.size.x, 4), CASE_DARK)
	_case.draw_rect(Rect2(_case.size.x - 4.0, 0, 4, _case.size.y), CASE_DARK)
	var glass := Rect2(Vector2(RIM.x, RIM.y), PIXELS)
	_case.draw_rect(glass.grow(5.0), CASE_DARK)
	_case.draw_rect(glass.grow(2.0), Color("17181a"))
	_case.draw_circle(Vector2(RIM.x + 16.0, _case.size.y - 23.0), 5.0, Color("4fe06a"))
	_case.draw_arc(Vector2(RIM.x + 16.0, _case.size.y - 23.0), 6.5, 0.0, TAU, 20, CASE_DARK, 1.5, true)
