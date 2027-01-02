class_name TableSlip
extends Slip
## Everybody to everybody: a table with who asks down the side and who is to answer along the top. Below it stands what stopped those that failed,
## with everybody that stopped at the same place together. A click on one of them sends it again, and then the sheet shows the way.

signal look_wanted(from: String, to: String)
signal again_wanted

const CELL := 26.0
const SIDE := 118.0
const SHOWN := 6                        ## pairs told under one fault before "and 14 more"

var texts: Dictionary = {}
var _name_of: Callable
var _hosts: Array = []
var _codes: Dictionary = {}             ## "from to" -> answer
var _total: Label
var _grid: Grid
var _grid_scroll: ScrollContainer
var _faults: VBoxContainer
var _fault_scroll: ScrollContainer


func _init(its_words: Dictionary, name_of: Callable) -> void:
	super(str(its_words["table_title"]))
	texts = its_words
	_name_of = name_of
	name = "Table"
	visible = false
	_total = Slip.words("")
	body.add_child(_total)
	_grid_scroll = ScrollContainer.new()
	_grid_scroll.name = "GridScroll"
	body.add_child(_grid_scroll)
	_grid = Grid.new(self)
	_grid_scroll.add_child(_grid)
	_fault_scroll = ScrollContainer.new()
	_fault_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(_fault_scroll)
	_faults = VBoxContainer.new()
	_faults.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_faults.add_theme_constant_override("separation", 6)
	_fault_scroll.add_child(_faults)
	var again: Button = Slip.button("Try them again", "redo")
	again.name = "Again"
	again.pressed.connect(func() -> void: again_wanted.emit())
	body.add_child(again)


func called(id: String) -> String:
	return str(_name_of.call(id))


## While they are being tried.
func show_going(share: float) -> void:
	_total.text = str(texts["table_going"]).format({"percent": roundi(share * 100.0)})
	_grid_scroll.visible = false
	_fault_scroll.visible = false
	visible = true


## `answers` is what LabCheck gives, for these `hosts`.
func show_answers(hosts: Array, answers: Array, room: Vector2) -> void:
	_hosts = hosts
	_codes = {}
	var wrong: Dictionary = {}
	var failed: int = 0
	for one: Dictionary in answers:
		_codes["%s %s" % [one["from"], one["to"]]] = one
		if str(one["code"]) != "OK":
			failed += 1
			(wrong.get_or_add([str(one["title"]), str(one["at"])], []) as Array).append(one)
	if hosts.size() < 2:
		_total.text = str(texts["table_few"])
	elif failed == 0:
		_total.text = str(texts["table_all"]).format({"count": answers.size()})
	else:
		_total.text = str(texts["table_some"]).format({"ok": answers.size() - failed, "count": answers.size()})
	_grid_scroll.visible = hosts.size() >= 2
	_fault_scroll.visible = failed > 0
	var wide: float = maxf(SIDE + CELL * hosts.size() + 14.0, 440.0)
	var high: float = Grid.TOP + CELL * hosts.size() + 14.0
	_grid.custom_minimum_size = Vector2(SIDE + CELL * hosts.size(), Grid.TOP + CELL * hosts.size())
	_grid.queue_redraw()
	custom_minimum_size.x = minf(wide + 40.0, room.x)
	_grid_scroll.custom_minimum_size = Vector2(0, minf(high, room.y * 0.5))
	_fault_scroll.custom_minimum_size.y = minf(60.0 + 84.0 * wrong.size(), room.y * 0.26)
	for old: Node in _faults.get_children():
		_faults.remove_child(old)
		old.queue_free()
	for fault: Array in wrong:
		_add_fault(fault, wrong[fault] as Array)
	visible = true


func _add_fault(fault: Array, pairs: Array) -> void:
	var line: Label = Slip.words("%s: %s" % [called(str(fault[1])), fault[0]] if str(fault[1]) != "" else str(fault[0]))
	_faults.add_child(line)
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation", 6)
	row.add_theme_constant_override("v_separation", 4)
	_faults.add_child(row)
	for one: Dictionary in pairs.slice(0, SHOWN):
		var button: Button = Slip.button("%s to %s" % [called(str(one["from"])), called(str(one["to"]))])
		button.add_theme_font_size_override("font_size", 16)
		button.tooltip_text = "Send it, and follow it on the sheet"
		button.pressed.connect(func() -> void: look_wanted.emit(str(one["from"]), str(one["to"])))
		row.add_child(button)
	if pairs.size() > SHOWN:
		var more := Label.new()
		more.text = "and %d more" % (pairs.size() - SHOWN)
		more.theme_type_variation = "Small"
		row.add_child(more)


func said() -> String:
	return _total.text


func answer_of(from: String, to: String) -> Dictionary:
	return _codes.get("%s %s" % [from, to], {}) as Dictionary


class Grid:
	extends Control
	## The table itself. A tick for an answer, a cross for none, and a line where somebody meets themselves.

	const TOP := 104.0

	var _of: TableSlip
	var _at: Vector2i = Vector2i(-1, -1)   ## who asks, who is to answer

	func _init(of: TableSlip) -> void:
		_of = of
		name = "Grid"
		mouse_exited.connect(func() -> void:
			_at = Vector2i(-1, -1)
			queue_redraw())

	func cell_middle(from: int, to: int) -> Vector2:
		return Vector2(SIDE + (float(to) + 0.5) * CELL, TOP + (float(from) + 0.5) * CELL)

	func _cell(at: Vector2) -> Vector2i:
		var cell := Vector2i(floori((at.y - TOP) / CELL), floori((at.x - SIDE) / CELL))
		return cell if at.x >= SIDE and at.y >= TOP and cell.x < _of._hosts.size() and cell.y < _of._hosts.size() else Vector2i(-1, -1)

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseMotion:
			var cell: Vector2i = _cell((event as InputEventMouseMotion).position)
			if cell != _at:
				_at = cell
				var one: Dictionary = _one(cell)
				tooltip_text = "" if one.is_empty() else "%s to %s: %s" % [_of.called(str(one["from"])), _of.called(str(one["to"])), "an answer" if str(one["code"]) == "OK" else str(one["title"])]
				queue_redraw()
		var press := event as InputEventMouseButton
		if press != null and press.pressed and press.button_index == MOUSE_BUTTON_LEFT:
			var one: Dictionary = _one(_cell(press.position))
			if not one.is_empty():
				accept_event()
				_of.look_wanted.emit(str(one["from"]), str(one["to"]))

	func _one(cell: Vector2i) -> Dictionary:
		return {} if cell.x < 0 or cell.x == cell.y else _of.answer_of(str(_of._hosts[cell.x]), str(_of._hosts[cell.y]))

	func _draw() -> void:
		var font: Font = Slip.Paper.ui_font()
		var ink: Color = Slip.Paper.MARKER_BLACK
		var count: int = _of._hosts.size()
		var wide: float = SIDE + CELL * count
		for i: int in count:
			var called: String = _of.called(str(_of._hosts[i]))
			if _at.x == i:
				draw_rect(Rect2(0, TOP + CELL * i, wide, CELL), Slip.Paper.PAPER_LIGHT)
			if _at.y == i:
				draw_rect(Rect2(SIDE + CELL * i, 0, CELL, TOP + CELL * count), Slip.Paper.PAPER_LIGHT)
			draw_string(font, Vector2(2, TOP + CELL * i + 18.0), called, HORIZONTAL_ALIGNMENT_LEFT, SIDE - 8.0, 16, ink)
			draw_set_transform(Vector2(SIDE + CELL * i + 18.0, TOP - 6.0), -PI * 0.5)
			draw_string(font, Vector2.ZERO, called, HORIZONTAL_ALIGNMENT_LEFT, TOP - 10.0, 16, ink)
			draw_set_transform(Vector2.ZERO)
		for i: int in count + 1:
			draw_line(Vector2(SIDE + CELL * i, TOP), Vector2(SIDE + CELL * i, TOP + CELL * count), Slip.Paper.PAPER_DARK, 1.0)
			draw_line(Vector2(SIDE, TOP + CELL * i), Vector2(wide, TOP + CELL * i), Slip.Paper.PAPER_DARK, 1.0)
		for from: int in count:
			for to: int in count:
				var m: Vector2 = cell_middle(from, to)
				if from == to:
					draw_line(m + Vector2(-5, 0), m + Vector2(5, 0), Slip.Paper.PAPER_DARK, 2.0)
				elif str(_of.answer_of(str(_of._hosts[from]), str(_of._hosts[to])).get("code", "")) == "OK":
					draw_polyline(PackedVector2Array([m + Vector2(-6, 0), m + Vector2(-2, 5), m + Vector2(7, -6)]), Slip.Paper.TICK_GREEN, 2.4, true)
				else:
					draw_line(m + Vector2(-5, -5), m + Vector2(6, 5), Slip.Paper.FAULT_RED, 2.4, true)
					draw_line(m + Vector2(5, -6), m + Vector2(-5, 6), Slip.Paper.FAULT_RED, 2.4, true)
