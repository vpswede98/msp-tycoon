extends Panel
## The page of the heritage society, as it looks from a PC in the garage: a home page made by a
## nephew in 2008. It shows the backs of twelve photographs, in Ingegerd's hand. It covers the
## other windows until it is closed. The words are in data/heritage_page.json.

const Paper := preload("res://ui/paper_theme.gd")
const SHEET := Color("efe6d0")
const TABLE := Color("fbf6e9")
const MAROON := Color("6d1f1c")
const INK := Color("241d14")
const RULE := Color("a8946a")
const CARD := Color("e9dfc3")
const CARD_EDGE := Color("b7a67f")
const CARD_SIZE := Vector2(530, 172)
const WAIT := 0.9  ## seconds before it answers

var _serif: SystemFont
var _bold: SystemFont
var _body: ScrollContainer
var _column: VBoxContainer
var _turn: int = 0


func _init() -> void:
	_serif = SystemFont.new()
	_serif.font_names = PackedStringArray(["Times New Roman", "Georgia"])
	_bold = SystemFont.new()
	_bold.font_names = PackedStringArray(["Times New Roman", "Georgia"])
	_bold.font_weight = 700


## The screen adds the title bar and the address field in its own style.
func build(room: Rect2) -> void:
	position = room.position
	size = room.size
	var back := ColorRect.new()
	back.color = SHEET
	back.position = Vector2(6, 92)
	back.size = size - Vector2(12, 98)
	back.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(back)
	_body = ScrollContainer.new()
	_body.size = back.size
	_body.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	back.add_child(_body)
	_column = VBoxContainer.new()
	_column.custom_minimum_size.x = back.size.x - 24.0
	_column.add_theme_constant_override("separation", 12)
	_body.add_child(_column)


func scroll_bar() -> VScrollBar:
	return _body.get_v_scroll_bar()


## `page` is {"words": the file, "ip", "ok", "fixed": the two mistakes are put right, "count"}.
func show_page(page: Dictionary) -> void:
	_turn += 1
	var turn: int = _turn
	var words: Dictionary = page["words"]
	_clear()
	_line(str(words["waiting"]).format(page), _serif, 22, INK)
	await get_tree().create_timer(WAIT).timeout
	if turn != _turn or not is_inside_tree():
		return
	_clear()
	if not bool(page["ok"]):
		_line(str(words["dead_title"]), _bold, 34, INK)
		_line(str(words["dead"]).format(page), _serif, 24, INK)
		_line(str(page.get("why", "")), _serif, 24, INK)
		return
	_line(str(words["heading"]), _bold, 44, MAROON, HORIZONTAL_ALIGNMENT_CENTER)
	_line(str(words["under"]), _serif, 22, INK, HORIZONTAL_ALIGNMENT_CENTER)
	_rule()
	for text: Variant in words["intro"] as Array:
		_line(str(text), _serif, 24, INK)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	grid.add_theme_constant_override("h_separation", 22)
	grid.add_theme_constant_override("v_separation", 18)
	_column.add_child(grid)
	for raw: Variant in words["backs"] as Array:
		grid.add_child(_back_of(raw as Dictionary, bool(page["fixed"]), str(words["corrected"])))
	_rule()
	for text: Variant in words["foot"] as Array:
		_line(str(text), _serif, 20, INK, HORIZONTAL_ALIGNMENT_CENTER)
	_line(str(words["visitors"]).format(page), _bold, 20, MAROON, HORIZONTAL_ALIGNMENT_CENTER)
	_line(" ", _serif, 12, INK)


func _clear() -> void:
	for child: Node in _column.get_children():
		_column.remove_child(child)
		child.queue_free()
	_body.scroll_vertical = 0


func _line(text: String, font: Font, font_size: int, colour: Color, side: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> void:
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 48)
	margin.add_theme_constant_override("margin_right", 48)
	if _column.get_child_count() == 0:
		margin.add_theme_constant_override("margin_top", 18)
	margin.mouse_filter = Control.MOUSE_FILTER_PASS
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.horizontal_alignment = side
	label.add_theme_font_override("font", font)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", colour)
	margin.add_child(label)
	_column.add_child(margin)


func _rule() -> void:
	var rule := ColorRect.new()
	rule.color = RULE
	rule.custom_minimum_size = Vector2(900, 3)
	rule.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	rule.mouse_filter = Control.MOUSE_FILTER_PASS
	_column.add_child(rule)


func _back_of(back: Dictionary, fixed: bool, corrected: String) -> Control:
	var card := CardBack.new()
	card.custom_minimum_size = CARD_SIZE
	card.mouse_filter = Control.MOUSE_FILTER_PASS
	card.lean = float(str(back["number"]).to_int() % 5 - 2) * 0.9
	var right: bool = fixed and back.has("right")
	var stamp: Label = _on_card(card, "No. %s" % str(back["number"]), _bold, 19, MAROON, Rect2(18, 10, 200, 26))
	stamp.name = "Number"
	var note: String = str(back.get("right_year", back["year"])) if right else str(back["year"])
	var year: Label = _on_card(card, note + ("  (%s)" % corrected if right else ""), _bold, 19, MAROON, Rect2(CARD_SIZE.x - 258.0, 10, 240, 26))
	year.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var text: Label = _on_card(card, str(back["right"]) if right else str(back["text"]), Paper.hand_font(), 27, Color("131a36"), Rect2(20, 42, CARD_SIZE.x - 40.0, CARD_SIZE.y - 50.0))
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.add_theme_constant_override("line_spacing", -4)
	return card


func _on_card(card: Control, text: String, font: Font, font_size: int, colour: Color, place: Rect2) -> Label:
	var label := Label.new()
	label.text = text
	label.position = place.position
	label.add_theme_font_override("font", font)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", colour)
	card.add_child(label)
	label.set_deferred("size", place.size)
	return label


## The back of a mounted photograph, with the corners of the album it was taken out of.
class CardBack extends Control:
	var lean: float = 0.0

	func _draw() -> void:
		draw_rect(Rect2(Vector2(3, 4), size), Color(0, 0, 0, 0.16))
		draw_rect(Rect2(Vector2.ZERO, size), CARD)
		draw_rect(Rect2(Vector2.ONE, size - Vector2(2, 2)), CARD_EDGE, false, 2.0)
		for corner: Array in [[Vector2.ZERO, Vector2(1, 1)], [Vector2(size.x, 0), Vector2(-1, 1)], [size, Vector2(-1, -1)], [Vector2(0, size.y), Vector2(1, -1)]]:
			var at: Vector2 = corner[0]
			var way: Vector2 = corner[1]
			var wide: float = 15.0 + lean
			draw_colored_polygon(PackedVector2Array([at, at + Vector2(way.x * wide, 0), at + Vector2(0, way.y * (15.0 - lean))]), CARD_EDGE)
