class_name ShelfSlip
extends Slip
## What there is to put on the sheet, as somebody has written it up: a small drawing of each, its name and what it
## can do in a few words. A click puts one out, and it can be drawn over to its place as well.

signal wanted(model: String)
signal pulled(model: String, at: Vector2)       ## held over the sheet, the mouse is at `at` on the screen
signal let_go(model: String, at: Vector2)       ## and put down there
signal looked_at(line: String)         ## what the one under the mouse is, "" for none

const WIDE := 304.0


func _init(shelf: Array) -> void:
	super("", false)
	body.add_theme_constant_override("separation", 0)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.follow_focus = true
	body.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 2)
	scroll.add_child(list)
	custom_minimum_size.x = WIDE
	for group: Dictionary in shelf:
		var head: Label = Slip.words(str(group["name"]), "Small")
		head.custom_minimum_size.y = 28.0
		head.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
		list.add_child(head)
		for model: Dictionary in group["models"]:
			var row := Row.new(model)
			row.name = str(model["id"])
			row.pressed.connect(func() -> void:
				if not row.was_pulled:
					wanted.emit(str(model["id"])))
			row.pulled.connect(func(at: Vector2) -> void: pulled.emit(str(model["id"]), at))
			row.let_go.connect(func(at: Vector2) -> void: let_go.emit(str(model["id"]), at))
			row.mouse_entered.connect(func() -> void: looked_at.emit("%s. %s" % [model["name"], model["line"]]))
			row.focus_entered.connect(func() -> void: looked_at.emit("%s. %s" % [model["name"], model["line"]]))
			row.mouse_exited.connect(func() -> void: looked_at.emit(""))
			row.focus_exited.connect(func() -> void: looked_at.emit(""))
			list.add_child(row)


## Taped up, by somebody who did not look for the middle.
func _draw() -> void:
	var tape := PackedVector2Array()
	for corner: Vector2 in [Vector2(-46, -13), Vector2(-20, -14), Vector2(44, -12), Vector2(47, -3), Vector2(43, 4), Vector2(46, 13), Vector2(-10, 12), Vector2(-45, 14), Vector2(-42, 3)]:
		tape.append(Vector2(96, 1) + corner.rotated(-0.045))
	draw_colored_polygon(tape, Slip.Paper.TAPE)
	tape.append(tape[0])
	draw_polyline(tape, Slip.Paper.PAPER_DARK, 1.0)


func row_of(model: String) -> Button:
	return find_child(model, true, false) as Button


## Which drawing a model on the shelf has.
static func kind_of(model: Dictionary) -> String:
	if GearDrawing.SHELF.has(str(model["id"])):
		return str(GearDrawing.SHELF[str(model["id"])])
	match str(model["box"]["kind"]):
		"switch":
			return "switch_typed" if str(model["id"]) == "k24" else "switch_vlan" if str(model["id"]).ends_with("v") else "switch"
		"nat_router":
			return "router_plain" if (model["box"]["ports"] as Array).size() < 5 else "router_nets" if str(model["id"]) == "r8" else "router"
		"fibrebox":
			return "internet"
	return str(model["box"]["kind"])


class Row:
	extends Button

	signal pulled(at: Vector2)
	signal let_go(at: Vector2)

	const STILL := 8.0

	var was_pulled: bool = false
	var _model: Dictionary
	var _from: Vector2 = Vector2.INF

	func _init(model: Dictionary) -> void:
		_model = model
		text = str(model["name"])
		alignment = HORIZONTAL_ALIGNMENT_LEFT
		custom_minimum_size.y = 50.0
		add_theme_font_size_override("font_size", 18)
		for style: String in ["normal", "hover", "pressed"]:
			var box: StyleBoxFlat = Slip.Paper.flat(Slip.Paper.PAPER_LIGHT if style == "hover" else Slip.Paper.PAPER_DARK, Slip.Paper.MARKER_BLACK, Vector4i.ZERO, 0.0, 2.0, style != "normal")
			box.content_margin_left = 70.0
			box.content_margin_bottom = 21.0  # what it can do stands there
			add_theme_stylebox_override(style, box)

	func _draw() -> void:
		var area := Rect2(4, 5, 57.1, 40)
		GearDrawing.draw(self, ShelfSlip.kind_of(_model), area, absi(hash(str(_model["id"]))) % 9000)
		draw_string(Slip.Paper.ui_font(), Vector2(70, 41), str(_model["can"]), HORIZONTAL_ALIGNMENT_LEFT, size.x - 72.0, 14, Slip.Paper.PENCIL)

	func _gui_input(event: InputEvent) -> void:
		var press := event as InputEventMouseButton
		if press != null and press.button_index == MOUSE_BUTTON_LEFT:
			if press.pressed:
				_from = press.position
				was_pulled = false
			else:
				if was_pulled:
					let_go.emit(get_global_transform() * press.position)
				_from = Vector2.INF
		var motion := event as InputEventMouseMotion
		if motion != null and _from != Vector2.INF and (was_pulled or motion.position.distance_to(_from) > STILL):
			was_pulled = true
			pulled.emit(get_global_transform() * motion.position)


class Picture:
	extends Control

	var _kind: String

	func _init(kind: String) -> void:
		_kind = kind
		size = GearDrawing.SIZE * 3.0
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		GearDrawing.draw(self, _kind, Rect2(Vector2.ZERO, size), 12)
