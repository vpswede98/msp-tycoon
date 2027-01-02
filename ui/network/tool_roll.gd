class_name ToolRoll
extends VBoxContainer
## What lies along the lower edge of the bench: a roll of canvas with a pocket for each tool, and the pad that Jocke's and Zeb's notes are torn from. Things that
## are used together share a pocket: the hand and the cable, the pen and the ring, and the two ways to try the network. A strip of tape over them says
## what the tool in the hand does.

const Paper := preload("res://ui/paper_theme.gd")
const Icon := preload("res://ui/marker_icon.gd")

const POCKETS: Array = [["hand", "cable"], ["words", "ring"], ["ping"]]
const CANVAS := Color("c6b98f")
const SEAM := Color("77693f")
const PAD := Color("e9d877")                 ## the same as the notes have
const TAPE_WIDE := 920.0

signal taken(id: String)
signal everybody_wanted
signal asked
signal quieted(on: bool)

var tools: Dictionary = {}                   ## id -> Tool
var line: Label                              ## what the strip of tape says
var quiet: CheckBox
var _tape: PanelContainer


func _init(words: Dictionary) -> void:
	theme = Paper.make()
	mouse_filter = Control.MOUSE_FILTER_IGNORE  # beside the pad the sheet is still in reach
	add_theme_constant_override("separation", 6)
	_tape = PanelContainer.new()
	_tape.name = "Tape"
	_tape.add_theme_stylebox_override("panel", Paper.flat(Paper.TAPE, Paper.TAPE, Vector4i(0, 0, 0, 0), 14.0, 4.0))
	add_child(_tape)
	line = Label.new()
	line.theme_type_variation = "Small"
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	line.max_lines_visible = 3
	_tape.add_child(line)
	var row := HBoxContainer.new()
	row.name = "Tools"
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 26)
	add_child(row)
	row.add_child(_roll(words))
	row.add_child(_pad(words))


## No wider than there is room for.
func fit_in(room: float) -> void:
	_tape.custom_minimum_size.x = minf(TAPE_WIDE, room)
	reset_size()


func _roll(words: Dictionary) -> Control:
	var roll := Roll.new()
	roll.name = "Roll"
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	roll.add_child(row)
	var group := ButtonGroup.new()
	for pocket: Array in POCKETS:
		if row.get_child_count() > 0:
			row.add_child(Seam.new())
		for tool: Dictionary in words["tools"]:
			if not pocket.has(tool["id"]):
				continue
			var one := Tool.new(str(tool["name"]), str(tool["icon"]), str(tool["key"]))
			one.name = str(tool["name"])
			one.toggle_mode = true
			one.button_group = group
			one.pressed.connect(func() -> void: taken.emit(str(tool["id"])))
			row.add_child(one)
			tools[str(tool["id"])] = one
	var everybody := Tool.new("Try everybody", "table", "E")
	everybody.name = "Everybody"
	everybody.pressed.connect(func() -> void: everybody_wanted.emit())
	row.add_child(everybody)
	return roll


func _pad(words: Dictionary) -> Control:
	var pad := Pad.new()
	pad.name = "Pad"
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 0)
	pad.add_child(column)
	var ask := Button.new()
	ask.name = "Ask"
	ask.text = str(words["ask"])
	ask.tooltip_text = "Jocke and Zeb (H)"
	ask.add_theme_font_override("font", Paper.hand_font())
	ask.add_theme_font_size_override("font_size", 27)
	# On the pad it is a line in handwriting with a stroke under it. The stroke gets heavier under the pointer.
	ask.add_theme_stylebox_override("normal", Paper.flat(PAD, Paper.MARKER_BLACK, Vector4i(0, 0, 0, 2), 6.0, 2.0))
	ask.add_theme_stylebox_override("hover", Paper.flat(PAD.lightened(0.3), Paper.MARKER_BLACK, Vector4i(0, 0, 0, 3), 6.0, 2.0))
	ask.add_theme_stylebox_override("pressed", Paper.flat(PAD.darkened(0.08), Paper.MARKER_BLACK, Vector4i(0, 0, 0, 3), 6.0, 2.0))
	ask.pressed.connect(func() -> void: asked.emit())
	column.add_child(ask)
	quiet = CheckBox.new()
	quiet.name = "Quiet"
	quiet.text = str(words["quiet"])
	quiet.tooltip_text = str(words["quiet_line"])
	quiet.add_theme_font_size_override("font_size", Paper.SIZE_SMALL)
	quiet.toggled.connect(func(on: bool) -> void: quieted.emit(on))
	column.add_child(quiet)
	return pad


## The canvas, with a hem sewn round it.
class Roll:
	extends PanelContainer

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		var cloth: StyleBoxFlat = Paper.flat(CANVAS, SEAM, Vector4i(1, 1, 1, 1), 14.0, 9.0)
		cloth.shadow_color = Color(0.06, 0.05, 0.03, 0.42)
		cloth.shadow_size = 1
		cloth.shadow_offset = Vector2(5, 6)
		add_theme_stylebox_override("panel", cloth)

	func _draw() -> void:
		for y: int in range(3, int(size.y), 4):
			draw_line(Vector2(1, y), Vector2(size.x - 1, y), Color(SEAM, 0.10), 1.0)
		var hem := Rect2(Vector2.ZERO, size).grow(-5.0)
		for side: Array in [[hem.position, Vector2(hem.end.x, hem.position.y)], [Vector2(hem.position.x, hem.end.y), hem.end], [hem.position, Vector2(hem.position.x, hem.end.y)],
				[Vector2(hem.end.x, hem.position.y), hem.end]]:
			draw_dashed_line(side[0], side[1], SEAM, 1.5, 6.0)


## Where one pocket ends and the next begins.
class Seam:
	extends Control

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size.x = 15.0

	func _draw() -> void:
		for x: float in [5.0, 9.0]:
			draw_dashed_line(Vector2(x, 0), Vector2(x, size.y), SEAM, 1.5, 6.0)


## One tool: drawn large, with its name under it and its key in the corner. The one in the hand has been taken up out of its pocket.
class Tool:
	extends Button

	const SIDE := 32.0
	const TOP := 6.0
	const LIFT := 3.0

	var _mark: Control

	func _init(called: String, icon_name: String, key: String) -> void:
		text = called
		tooltip_text = "%s (%s)" % [called, key]
		custom_minimum_size = Vector2(80, 0)
		add_theme_font_size_override("font_size", Paper.SIZE_SMALL)
		var bare := StyleBoxEmpty.new()
		var under: StyleBoxFlat = Paper.flat(Color(Paper.PAPER_LIGHT, 0.45), Color(SEAM, 0.0), Vector4i(0, 0, 0, 0))
		var held: StyleBoxFlat = Paper.flat(Paper.PAPER_LIGHT, Paper.MARKER_BLACK, Vector4i(3, 3, 3, 3))
		held.expand_margin_top = LIFT
		held.shadow_color = Color(0.06, 0.05, 0.03, 0.5)
		held.shadow_size = 1
		held.shadow_offset = Vector2(3, 5)
		for box: StyleBox in [bare, under, held]:
			box.content_margin_left = 10.0
			box.content_margin_right = 10.0
			box.content_margin_top = TOP + SIDE + 4.0
			box.content_margin_bottom = 5.0
		add_theme_stylebox_override("normal", bare)
		add_theme_stylebox_override("hover", under)
		add_theme_stylebox_override("pressed", held)
		add_theme_stylebox_override("hover_pressed", held)
		_mark = Icon.new(icon_name, Paper.MARKER_BLACK, SIDE)
		_mark.name = "Mark"
		_mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_mark)
		var letter := Label.new()
		letter.text = key
		letter.theme_type_variation = "Small"
		letter.add_theme_font_size_override("font_size", 14)
		letter.mouse_filter = Control.MOUSE_FILTER_IGNORE
		letter.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
		letter.position = Vector2(-17, 2)
		letter.grow_horizontal = Control.GROW_DIRECTION_BEGIN
		add_child(letter)
		draw.connect(_lay_mark)
		resized.connect(_lay_mark)

	func _lay_mark() -> void:
		_mark.position = Vector2((size.x - SIDE) * 0.5, TOP - (LIFT if toggle_mode and button_pressed else 0.0)).round()


## The block of yellow notes. The next sheet never lies quite straight under the first.
class Pad:
	extends PanelContainer

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_STOP
		size_flags_vertical = Control.SIZE_SHRINK_END
		var room := StyleBoxEmpty.new()
		room.content_margin_left = 14.0
		room.content_margin_right = 14.0
		room.content_margin_top = 6.0
		room.content_margin_bottom = 4.0
		add_theme_stylebox_override("panel", room)

	func _draw() -> void:
		draw_rect(Rect2(Vector2(5, 6), size), Color(0.06, 0.05, 0.03, 0.42))
		for turned: Array in [[0.022, 0.16], [-0.012, 0.09]]:
			draw_set_transform(size * 0.5, turned[0])
			draw_rect(Rect2(-size * 0.5, size), PAD.darkened(turned[1]))
		draw_set_transform(Vector2.ZERO)
		draw_rect(Rect2(Vector2.ZERO, size), PAD)
		draw_rect(Rect2(Vector2.ZERO, size), Color(PAD.darkened(0.45), 0.6), false, 1.0)
