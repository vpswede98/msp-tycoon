class_name PictureWindow
extends Panel
## Corvane's picture program on the treatment room's computer: the last pictures as a strip of small ones, and one of them large. They are
## fetched from the X-ray computer, and the program knows at which address. A computer that nobody answers has no pictures.
## The words are in data/copies.json with the other two programs'.

signal address_requested(ip: String)

const FILM := Color("0b0c0d")
const LIGHTBOX := Color("2d3033")
const PICTURES := 4
const ONE_AFTER_ANOTHER := 1.4        ## seconds between two that get their black back
const CLEARS := 1.1

var _pc: Control
var _words: Dictionary = {}
var _large: ColorRect
var _small: Array[ColorRect] = []
var _frames: Array[Panel] = []
var _none: Label
var _from: Label
var _edit: LineEdit
var _use: Button
var _said: Label
var _task: Button
var _pale: Array[float] = [0.0, 0.0, 0.0, 0.0]
var _is_pale: bool = false
var waits: bool = false               ## Stellan has been in, and the pictures have not got their black back yet
var _knows: bool = false              ## the state has been shown once
var _at: int = 0
var _shown_ip: String = ""


static func attach(screen: PcScreen) -> PictureWindow:
	var window := PictureWindow.new()
	window._setup(screen)
	return window


func _setup(screen: PcScreen) -> void:
	_pc = screen
	_words = OutWork.read_file("res://data/copies.json")["pictures"]
	add_theme_stylebox_override("panel", screen._raised(PcScreen.FRAME))
	position = Vector2(PcScreen.EDGE, PcScreen.EDGE)
	size = Vector2(screen.size.x - PcScreen.EDGE * 2.0, screen.size.y - PcScreen.TASKBAR - PcScreen.EDGE * 2.0)
	visible = false
	var bar := ColorRect.new()
	bar.color = PcScreen.TITLE
	bar.position = Vector2(6, 6)
	bar.size = Vector2(size.x - 12.0, 38)
	add_child(bar)
	bar.add_child(screen._label(str(_words["title"]), screen._ui_bold, 22, Color.WHITE, Vector2(10, 5)))
	var shut: Button = screen._button(str(_words["close"]), Rect2(bar.size.x - 101.0, 3, 98, 32))
	shut.pressed.connect(close)
	bar.add_child(shut)
	var box := Panel.new()
	box.add_theme_stylebox_override("panel", screen._sunken(LIGHTBOX, PcScreen.FRAME_DARK))
	box.position = Vector2(12, 54)
	box.size = Vector2(size.x - 24.0, size.y - 54.0 - 62.0)
	add_child(box)
	var strip: float = 190.0
	for i: int in PICTURES:
		var frame := Panel.new()
		var high: float = (box.size.y - 14.0) / float(PICTURES)
		frame.position = Vector2(10, 10 + high * float(i))
		frame.size = Vector2(strip, high - 8.0)
		box.add_child(frame)
		_frames.append(frame)
		var one: ColorRect = _film(frame, Rect2(5, 5, strip - 10.0, high - 18.0), i)
		one.mouse_filter = Control.MOUSE_FILTER_IGNORE
		frame.gui_input.connect(_on_frame.bind(i))
		_small.append(one)
	var room := Rect2(strip + 26.0, 10, box.size.x - strip - 36.0, box.size.y - 20.0)
	_large = _film(box, room, 0)
	_none = screen._label(str(_words["none"]), screen._ui_font, 24, Color("c9c6bb"), room.position + Vector2(24, 24))
	box.add_child(_none)
	var low: float = size.y - 52.0
	_from = screen._label("", screen._ui_font, 21, PcScreen.INK, Vector2(18, low + 6.0))
	add_child(_from)
	_edit = LineEdit.new()
	_edit.add_theme_font_override("font", screen._mono_font)
	_edit.add_theme_font_size_override("font_size", 22)
	_edit.add_theme_color_override("font_color", PcScreen.INK)
	_edit.add_theme_color_override("caret_color", PcScreen.INK)
	_edit.add_theme_stylebox_override("normal", screen._sunken(Color.WHITE, PcScreen.FRAME_DARK))
	_edit.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	_edit.position = Vector2(230, low)
	_edit.size = Vector2(230, 38)
	_edit.text_submitted.connect(func(_text: String) -> void: _on_use())
	add_child(_edit)
	_use = screen._button(str(_words["use"]), Rect2(472, low, 110, 38))
	_use.pressed.connect(_on_use)
	add_child(_use)
	_said = screen._label("", screen._ui_font, 20, PcScreen.INK, Vector2(600, low + 7.0))
	add_child(_said)
	screen.add_child(self)
	var at: float = 176.0 + screen._ui_font.get_string_size(screen.host_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x + 24.0
	_task = screen._button(str(_words["task"]), Rect2(at, 5, 170, 36))
	_task.pressed.connect(func() -> void:
		if visible and screen.is_in_front(self):
			close()
		else:
			open())
	screen._task_bar.add_child(_task)
	# What else is asked for on this computer comes up in front of it.
	for other: Button in screen._tasks.values():
		other.pressed.connect(close)


func _film(into: Control, rect: Rect2, number: int) -> ColorRect:
	var film := ColorRect.new()
	film.position = rect.position
	film.size = rect.size
	film.color = FILM
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://ui/pc_screen/bitewing.gdshader")
	paint.set_shader_parameter("number", float(number))
	paint.set_shader_parameter("aspect", rect.size.x / rect.size.y)
	film.material = paint
	into.add_child(film)
	return film


func detach() -> void:
	_task.queue_free()
	queue_free()


func open() -> void:
	visible = true
	move_to_front()
	var focused: Control = get_viewport().gui_get_focus_owner()
	if focused != null:
		focused.release_focus()


func close() -> void:
	visible = false


## `gets` is whether the X-ray computer answers, `is_pale` whether Stellan has not been in yet, and with `may_set` the address can be typed.
func show_state(gets: bool, is_pale: bool, ip: String, may_set: bool) -> void:
	_from.text = str(_words["from"]) if may_set else str(_words["from_ip"]).format({"ip": ip})
	_edit.visible = may_set
	_use.visible = may_set
	if ip != _shown_ip:
		_shown_ip = ip
		_edit.text = ip
	_none.visible = not gets
	_large.visible = gets
	for one: ColorRect in _small:
		one.visible = gets
	if _knows and _is_pale and not is_pale:
		waits = true
	elif not _knows:
		_pale.fill(1.0 if is_pale else 0.0)
	_knows = true
	_is_pale = is_pale
	_paint()


func show_result(reply: Dictionary) -> void:
	_said.text = str(_words["set_done"]) if bool(reply["ok"]) else str(reply["text"])


## Stellan opens them one at a time, and each gets its black back. Whoever shows the window says when somebody is there to see it.
func clear_up() -> void:
	waits = false
	var turn: Tween = create_tween()
	turn.tween_interval(0.8)
	for i: int in PICTURES:
		turn.tween_callback(_pick.bind(i))
		turn.tween_method(func(much: float) -> void:
			_pale[i] = much
			_paint(), 1.0, 0.0, CLEARS).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		turn.tween_interval(ONE_AFTER_ANOTHER - CLEARS)
	turn.tween_callback(_pick.bind(0))


func _pick(number: int) -> void:
	_at = number
	_paint()


func _paint() -> void:
	(_large.material as ShaderMaterial).set_shader_parameter("number", float(_at))
	(_large.material as ShaderMaterial).set_shader_parameter("pale", _pale[_at])
	for i: int in PICTURES:
		(_small[i].material as ShaderMaterial).set_shader_parameter("pale", _pale[i])
		var edge := StyleBoxFlat.new()
		edge.bg_color = Color.TRANSPARENT
		edge.border_color = Color("e7d98a") if i == _at else Color("4a4d50")
		edge.set_border_width_all(3)
		_frames[i].add_theme_stylebox_override("panel", edge)


func _on_frame(event: InputEvent, number: int) -> void:
	var click := event as InputEventMouseButton
	if click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT and _large.visible:
		_pc._on_any_click()
		_pick(number)


func _on_use() -> void:
	address_requested.emit(_edit.text.strip_edges())
