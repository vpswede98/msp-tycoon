class_name StartPage
extends Control
## The page on the start screen with all that can be chosen, in one column. It decides nothing and says what was chosen.

signal chosen(what: String)
## The one with the arrow at it, "" for none.
signal pointed(what: String)

const Paper := preload("res://ui/paper_theme.gd")
const WIDE := 520.0
const EDGE := 40.0            ## to the side of the screen, at least
const FROM_MIDDLE := 330.0    ## from the middle of the screen to the page, where there is room

var lines: Dictionary[String, StartLine] = {}
var _paper: Sheet.PaperBack
var _column: VBoxContainer
var _pad: MarginContainer


func _init() -> void:
	theme = Paper.make()
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_paper = Sheet.PaperBack.new()
	_paper.rotation_degrees = -0.5
	add_child(_paper)
	_pad = MarginContainer.new()
	for side: String in ["left", "right"]:
		_pad.add_theme_constant_override("margin_" + side, 26)
	_pad.add_theme_constant_override("margin_top", 40)
	_pad.add_theme_constant_override("margin_bottom", 30)
	_paper.add_child(_pad)
	_column = VBoxContainer.new()
	_column.add_theme_constant_override("separation", 12)
	_pad.add_child(_column)
	resized.connect(_lay_out)


## The lines know how high they are only once they are drawn, and Godot does not always say when that changes. The paper is never shorter than they are.
func _process(_delta: float) -> void:
	if not is_equal_approx(_pad.get_combined_minimum_size().y, _paper.size.y):
		_lay_out()


## [[what, the words, the small print]], from the top down.
func show_lines(entries: Array) -> void:
	var had: String = pointed_at()
	for line: StartLine in lines.values():
		_column.remove_child(line)
		line.queue_free()
	lines.clear()
	for entry: Array in entries:
		var what: String = str(entry[0])
		var line := StartLine.new(str(entry[1]), str(entry[2]))
		line.pressed.connect(func() -> void: chosen.emit(what))
		line.focus_entered.connect(func() -> void: pointed.emit(what))
		_column.add_child(line)
		lines[what] = line
	_lay_out()
	if is_visible_in_tree():
		point_at(had if lines.has(had) else "")


## "" for the first one.
func point_at(what: String) -> void:
	var line: StartLine = lines.get(what, lines.values()[0] if not lines.is_empty() else null) as StartLine
	if line != null and line.is_inside_tree():
		line.grab_focus()


func pointed_at() -> String:
	for what: String in lines:
		if lines[what].is_inside_tree() and lines[what].has_focus():
			return what
	return ""


func paper_rect() -> Rect2:
	return Rect2(_paper.position, _paper.size)


func _lay_out() -> void:
	var high: float = _pad.get_combined_minimum_size().y
	_paper.size = Vector2(WIDE, high)
	_pad.size = _paper.size
	_paper.pivot_offset = _paper.size * 0.5
	_paper.position = Vector2(minf(size.x * 0.5 + FROM_MIDDLE, size.x - WIDE - EDGE), maxf((size.y - high) * 0.5, 20.0)).round()
	_paper.queue_redraw()
