class_name BillSheet
extends "res://ui/sheets/loose_sheet.gd"
## The bill from the auction: a strip off the roll of an adding machine, with what was bought, the fee and the sum in violet figures, torn off by hand.
## Under it stands what can be done about it. It only asks.

signal pay_requested

const WIDE := 440.0
const LEFT := 34.0
const RIGHT := 406.0
const FIRST := 118.0
const ROW := 40.0
const FIGURES := 27
const VIOLET := Color("4a3a63")
const ROLL := Color("f3efe3")
const ROLL_SECONDS := 0.55        ## until all of it has come out of the machine

var _bill: Dictionary = {}
var _board: Board
var _pay: Button
var _out: float = 1.0             ## how much of it has been printed


func _init() -> void:
	super()
	sheet_size = Vector2(WIDE + 40.0, 520)
	tilt_degrees = 0.9
	_board = Board.new(Vector2(WIDE, 380))
	_board.draw.connect(_draw_roll)
	content.add_child(_board)
	_pay = make_button("", "tick")
	_pay.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_pay.custom_minimum_size = Vector2(250, 52)
	_pay.pressed.connect(func() -> void:
		if not is_double_click():
			pay_requested.emit())
	content.add_child(_pay)


## `bill` is firm.auction.bill from the host.
func show_bill(bill: Dictionary) -> void:
	_bill = bill
	_board.custom_minimum_size.y = _high()
	_pay.text = str(_words()["pay"]).format({"sum": PaperTheme.number(int(bill["sum"]))})
	_first_focus = _pay
	_out = 0.0
	open_sheet()


func _words() -> Dictionary:
	return Auction.words()["bill"]


func _high() -> float:
	return FIRST + ROW * float((_bill["lines"] as Array).size() + 3) + 62.0


func _process(delta: float) -> void:
	if is_open and _out < 1.0:
		_out = minf(1.0, _out + delta / ROLL_SECONDS)
		_board.queue_redraw()


## For a test: what stands on it.
func rows() -> Array[Array]:
	var out: Array[Array] = []
	for line: Dictionary in _bill["lines"]:
		out.append([str(_words()["lot"]).format(line), PaperTheme.number(int(line["kr"]))])
	out.append([str(_words()["price"]), PaperTheme.number(int(_bill["price"]))])
	out.append([str(_words()["fee"]).format(_bill), PaperTheme.number(int(_bill["fee"]))])
	out.append([str(_words()["sum"]), PaperTheme.number(int(_bill["sum"]))])
	return out


func pay_button() -> Button:
	return _pay


func _draw_roll() -> void:
	if _bill.is_empty():
		return
	var high: float = _high()
	# Torn against the edge of the machine at both ends, and still a little curled from the roll.
	var edge := PackedVector2Array()
	edge.append_array(Pen.torn(Vector2(4, 9), Vector2(WIDE - 5.0, 5), 5.0, 31))
	edge.append_array(Pen.torn(Vector2(WIDE - 3.0, high - 12.0), Vector2(3, high - 7.0), 6.0, 47))
	var shade := PackedVector2Array()
	for point: Vector2 in edge:
		shade.append(point + Vector2(6, 7))
	_board.draw_colored_polygon(shade, Color(0, 0, 0, 0.34))
	_board.draw_colored_polygon(edge, ROLL)
	for i: int in 9:
		var part: float = 1.0 - float(i) / 9.0
		_board.draw_rect(Rect2(4, high - 20.0 - float(i) * 5.0, WIDE - 9.0, 5), Color(0.25, 0.21, 0.15, 0.13 * part))
		_board.draw_rect(Rect2(4, 14.0 + float(i) * 4.0, WIDE - 9.0, 4), Color(0.25, 0.21, 0.15, 0.09 * part))
	var font: Font = CataloguePage.typed()
	var ink := Color(VIOLET, 0.92)
	_board.draw_string(font, Vector2(LEFT, 64), str(_words()["heading"]), HORIZONTAL_ALIGNMENT_LEFT, RIGHT - LEFT, 20, Color(VIOLET, 0.72))
	var all: Array[Array] = rows()
	var shown: int = ceili(_out * float(all.size()))
	var y: float = FIRST
	for i: int in shown:
		var last: bool = i == all.size() - 1
		if i == all.size() - 3 or last:
			_dashes(y - 27.0)
			y += 6.0
		# No two rows are struck quite as hard, nor quite as straight.
		var weak: float = 0.80 + 0.17 * absf(sin(float(i) * 2.4 + 0.6))
		var off: float = sin(float(i) * 5.1) * 0.9
		var size: int = FIGURES + 5 if last else FIGURES
		_board.draw_string(font, Vector2(LEFT, y + off), str(all[i][0]), HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(ink, weak))
		_board.draw_string(font, Vector2(LEFT, y - off), str(all[i][1]), HORIZONTAL_ALIGNMENT_RIGHT, RIGHT - LEFT, size, Color(ink, weak))
		if last:
			_board.draw_string(font, Vector2(LEFT + 0.8, y - off), str(all[i][1]), HORIZONTAL_ALIGNMENT_RIGHT, RIGHT - LEFT, size, Color(ink, weak * 0.7))
		y += ROW


func _dashes(y: float) -> void:
	var x: float = LEFT
	while x < RIGHT - 4.0:
		_board.draw_line(Vector2(x, y), Vector2(x + 8.0, y), Color(VIOLET, 0.6), 1.6)
		x += 13.0
