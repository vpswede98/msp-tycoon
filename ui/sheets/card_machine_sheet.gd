class_name CardMachineSheet
extends "res://ui/sheets/loose_sheet.gd"
## The card machine on the clinic's desk, seen from above: a display with four lines and a keypad. Its menu
## can let the network give it an address, or take one that is typed in: address, mask, gateway, one after
## the other, as on the real ones. When the host says no, the machine prints why on its paper and stands
## at the line that was wrong, with everything that was typed still there.

signal address_requested(ip: String, mask: String, gateway: String)
signal auto_requested

const SIZE := Vector2(470, 868)
const BODY := Rect2(20, 196, 430, 664)
const GLASS := Rect2(48, 236, 374, 150)
const COLUMNS := 20
const MOST := 15
const DOUBLE_CLICK := 450
const FIELDS: PackedStringArray = ["ip", "mask", "gateway"]
const KEYS: Array = [["1", "2", "3"], ["4", "5", "6"], ["7", "8", "9"], [".", "0", "menu"], ["stop", "clear", "ok"]]
const KEY_COLOURS: Dictionary = {"stop": Color("b33a2c"), "clear": Color("d9a72e"), "ok": Color("3f7d4a")}

var _board: Board
var _slip: Label
var _keys: Dictionary[String, Button] = {}
var _words: Dictionary = {}
var _device: Dictionary = {}
var _contact: bool = false
var _page: String = "home"          # "home", "menu", "ip", "mask", "gateway" or "saved"
var _typed: Dictionary = {"ip": "", "mask": "", "gateway": ""}
var _blink: float = 0.0
var _paper_out: float = 0.0
var _asked_at: int = -DOUBLE_CLICK


func _init() -> void:
	super()
	sheet_size = SIZE + Vector2(16, 0)
	_board = Board.new(SIZE)
	_board.focus_mode = Control.FOCUS_ALL
	_board.focus_neighbor_top = NodePath(".")
	_board.draw.connect(_draw_machine)
	content.add_child(_board)
	_slip = make_text("", "Mono")
	_slip.add_theme_font_size_override("font_size", 16)
	_slip.add_theme_color_override("font_color", Color("33343a"))
	_slip.position = Vector2(84, 26)
	_slip.size = Vector2(302, 164)
	_board.add_child(_slip)
	for row: int in KEYS.size():
		for column: int in 3:
			var name_of: String = KEYS[row][column]
			var key := Button.new()
			bare(key)
			key.focus_mode = Control.FOCUS_NONE
			key.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			key.position = Vector2(60.0 + 120.0 * float(column), 446.0 + 78.0 * float(row))
			key.size = Vector2(110, 62)
			key.pressed.connect(press.bind(name_of))
			for change: Signal in [key.button_down, key.button_up, key.mouse_entered, key.mouse_exited]:
				change.connect(_board.queue_redraw)
			_board.add_child(key)
			_keys[name_of] = key
	_first_focus = _board


## Show the machine and open the sheet. `device` is the host's state of the card machine: "auto", "gateway"
## and its port with "ip" and "mask". `has_contact` is whether it reaches the card company now.
func show_machine(device: Dictionary, has_contact: bool) -> void:
	_words = page_words("card")
	var was: String = str(_device.get("name", ""))
	_device = device
	_contact = has_contact
	if not is_open:
		_page = "home"
		_print("")
		# What was typed and not saved is still there the next time.
		if was == "" or not bool(device.get("auto", true)):
			var port: Dictionary = _port()
			if not bool(device.get("auto", true)):
				_typed = {"ip": str(port.get("ip", "")), "mask": str(port.get("mask", "")), "gateway": str(device.get("gateway", ""))}
	_board.queue_redraw()
	refit()
	open_sheet()


## The host's answer: {"ok", "text", "field"}.
func show_result(reply: Dictionary) -> void:
	if bool(reply.get("ok", false)):
		_page = "saved"
		_print("")
	else:
		var field: String = str(reply.get("field", ""))
		if FIELDS.has(field):
			_page = field
		_print(str(reply.get("text", "")))
	_board.queue_redraw()


## What the display says, line by line.
func lines() -> PackedStringArray:
	var out := PackedStringArray()
	match _page:
		"home":
			out = PackedStringArray([_word("company"), _word("ready" if _contact else "no_contact"), "", _word("menu")])
		"menu":
			var ip: String = str(_port().get("ip", ""))
			out = PackedStringArray([_word("now_auto" if bool(_device.get("auto", true)) else "now_typed"), ip if ip != "" else _word("none"), _word("one"), _word("two")])
		"saved":
			var now: String = str(_port().get("ip", ""))
			out = PackedStringArray([_word("saved"), now if now != "" else _word("none"), "", _word("menu")])
		_:
			var cursor: String = "_" if _blink < 0.5 and str(_typed[_page]).length() < MOST else ""
			out = PackedStringArray([_word(_page), str(_typed[_page]) + cursor, "", _word("save" if _page == "gateway" else "next")])
	return out


## A key is pressed, with the mouse or on the keyboard.
func press(key: String) -> void:
	match key:
		"menu":
			_page = "menu"
		"stop":
			# One step back, as far as the first line.
			_page = {"menu": "home", "saved": "home", "ip": "menu", "mask": "ip", "gateway": "mask"}.get(_page, "home")
		"clear":
			if FIELDS.has(_page):
				_typed[_page] = str(_typed[_page]).left(-1)
		"ok":
			_on_ok()
		_:
			if _page == "menu":
				if key == "1" and not is_double_click():
					_print("")
					auto_requested.emit()
				elif key == "2":
					_page = "ip"
			elif FIELDS.has(_page) and str(_typed[_page]).length() < MOST:
				_typed[_page] = str(_typed[_page]) + key
	_blink = 0.0
	_board.queue_redraw()


func _on_ok() -> void:
	# The second half of a double press does not go past what the host has just said.
	if Time.get_ticks_msec() - _asked_at < DOUBLE_CLICK:
		return
	if _page == "saved":
		_page = "home"
	elif _page == "gateway":
		if not is_double_click():
			_asked_at = Time.get_ticks_msec()
			_print("")
			address_requested.emit(str(_typed["ip"]), str(_typed["mask"]), str(_typed["gateway"]))
	elif FIELDS.has(_page):
		_page = FIELDS[FIELDS.find(_page) + 1]


func _port() -> Dictionary:
	var ports: Dictionary = _device.get("ports", {}) as Dictionary
	return ports.values()[0] as Dictionary if not ports.is_empty() else {}


## The numbers can be typed as well. Enter is the green key, unless the keyboard stands on Close.
func _input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if is_open and key != null and key.pressed and not _close_button.has_focus():
		var name_of: String = ""
		if key.unicode >= 48 and key.unicode <= 57:
			name_of = char(key.unicode)
		elif key.unicode == 46 or key.unicode == 44:
			name_of = "."
		elif key.keycode == KEY_BACKSPACE or key.keycode == KEY_DELETE:
			name_of = "clear"
		elif (key.keycode == KEY_ENTER or key.keycode == KEY_KP_ENTER) and not key.echo:
			name_of = "ok"
		elif key.unicode == 109 or key.unicode == 77:
			name_of = "menu"
		if name_of != "":
			get_viewport().set_input_as_handled()
			press(name_of)
			return
	super(event)


## The paper comes up a line at a time.
func _print(text: String) -> void:
	_slip.text = "%s\n%s" % [_word("slip"), text] if text != "" else ""
	_slip.visible = false
	_paper_out = 0.0
	if text == "":
		_board.queue_redraw()
		return
	var feed: Tween = create_tween()
	feed.tween_method(func(out: float) -> void:
		_paper_out = floorf(out * 9.0) / 9.0
		_board.queue_redraw(), 0.0, 1.0, 0.45)
	feed.tween_callback(func() -> void: _slip.visible = _slip.text != "")


func _word(key: String) -> String:
	return str(_words.get(key, ""))


func _process(delta: float) -> void:
	if is_open and FIELDS.has(_page):
		var before: bool = _blink < 0.5
		_blink = fmod(_blink + delta, 1.0)
		if before != (_blink < 0.5):
			_board.queue_redraw()


# ---------------------------------------------------------------------------
# Drawing

func _draw_machine() -> void:
	if _paper_out > 0.0:
		var out: float = 190.0 * _paper_out
		var paper: PackedVector2Array = Pen.torn(Vector2(72, 204.0 - out), Vector2(398, 202.0 - out), 3.0, 14)
		paper.append_array(PackedVector2Array([Vector2(398, 210), Vector2(72, 210)]))
		_board.draw_colored_polygon(paper, Color("f8f7f2"))
		paper.append(paper[0])
		_board.draw_polyline(paper, Paper.PENCIL, 1.0, true)
	var shell := Color("3a3f45")
	_board.draw_style_box(_rounded(Paper.SHADOW, 30), Rect2(BODY.position + Vector2(8, 10), BODY.size))
	_board.draw_style_box(_rounded(Color("23262a"), 30), BODY)
	_board.draw_style_box(_rounded(shell, 27), Rect2(BODY.position + Vector2(3, 2), BODY.size - Vector2(6, 9)))
	# The slot the paper comes out of, with its row of teeth.
	_board.draw_rect(Rect2(62, 201, 346, 9), Color("15171a"))
	for i: int in 57:
		_board.draw_line(Vector2(65.0 + 6.0 * float(i), 210), Vector2(68.0 + 6.0 * float(i), 206), Color("8c9298"), 1.0)
	_board.draw_style_box(_rounded(Color("15171a"), 8), GLASS.grow(9.0))
	_board.draw_rect(GLASS, Color("a9b59a") if _contact or _page != "home" else Color("a3af95"))
	_board.draw_rect(Rect2(GLASS.position, Vector2(GLASS.size.x, 5)), Color(0, 0, 0, 0.16))
	var font: Font = Paper.mono_font()
	var ink := Color("20261d")
	var shown: PackedStringArray = lines()
	for i: int in shown.size():
		_board.draw_string(font, GLASS.position + Vector2(22, 36.0 + 32.0 * float(i)), shown[i].left(COLUMNS), HORIZONTAL_ALIGNMENT_LEFT, -1, 26, ink)
	_board.draw_string(Paper.ui_font(), Vector2(50, 426), _word("maker"), HORIZONTAL_ALIGNMENT_LEFT, -1, 25, Color("d7dbd6"))
	_board.draw_string(Paper.ui_font(), Vector2(388, 425), _word("model"), HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color("9ba19f"))
	for name_of: String in _keys:
		_draw_key(name_of, _keys[name_of])
	# The card goes in at the front, and the plastic is worn pale there.
	_board.draw_rect(Rect2(110, 845, 250, 6), Color("15171a"))
	_board.draw_line(Vector2(128, 842), Vector2(338, 842), Color("555b61"), 1.5)


func _draw_key(name_of: String, key: Button) -> void:
	var down: bool = key.button_pressed and key.is_hovered()
	var at := Rect2(key.position + (Vector2(0, 3) if down else Vector2.ZERO), key.size)
	var rubber: Color = KEY_COLOURS.get(name_of, Color("c9c8c0"))
	# The keys that are pressed all day have lost their shine.
	if name_of == "1" or name_of == "0":
		rubber = Color("bdbcb3")
	if key.is_hovered():
		rubber = rubber.lightened(0.18)
	if not down:
		_board.draw_style_box(_rounded(Color("1c1f22"), 12), Rect2(at.position + Vector2(0, 5), at.size))
	_board.draw_style_box(_rounded(rubber, 12), at)
	var font: Font = Paper.ui_font()
	var text: String = name_of if name_of.length() == 1 else _word("key_" + name_of)
	var letters: int = 28 if name_of.length() == 1 else 19
	var ink: Color = Color("fbf9f1") if name_of in ["stop", "ok"] else Paper.MARKER_BLACK
	var wide: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, letters).x
	_board.draw_string(font, at.get_center() + Vector2(-wide * 0.5, float(letters) * 0.36), text, HORIZONTAL_ALIGNMENT_LEFT, -1, letters, ink)


func _rounded(fill: Color, radius: int) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.set_corner_radius_all(radius)
	box.corner_detail = 10
	box.anti_aliasing = true
	return box
