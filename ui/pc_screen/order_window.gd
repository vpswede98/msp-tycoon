class_name OrderWindow
extends Control
## The sawmill's order list, as it stands on the office computer and in the saw house. The list is kept on the one
## in the office. The other shows it as long as it gets an answer from there, and says so when it does not.
## The words and the orders are in data/mill_orders.json. PcScreen gives it its window and its size.

const DATA_PATH := "res://data/mill_orders.json"
const ROW := 30.0
const HEAD := Color("d6d2c8")
const PAPER := Color("fbfaf6")
const STRIPE := Color("eef1ee")
const LINE := Color("a19c90")
const INK := Color("1b1a18")
const PALE := Color("8a867b")
const RED := Color("b3301e")
const TEXT := 20

var _words: Dictionary = {}
var _font: Font
var _bold: Font
var _keeper: bool = false        ## this is the computer that has the list
var _contact: bool = true
var _day: int = 0
var _known: bool = false         ## it has been told how things are


func _init() -> void:
	_words = JSON.parse_string(FileAccess.get_file_as_string(DATA_PATH)) as Dictionary
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	resized.connect(queue_redraw)


func setup(font: Font, bold: Font) -> void:
	_font = font
	_bold = bold
	queue_redraw()


## `keeper` is true on the computer that has the list. `contact`: the other one gets an answer from it now.
## Some orders are sawn every day, and as many come in.
func show_list(keeper: bool, contact: bool, day: int) -> void:
	if _known and keeper == _keeper and contact == _contact and day == _day:
		return
	_known = true
	_keeper = keeper
	_contact = contact
	_day = day
	queue_redraw()


## Whether the orders can be read here now.
func has_list() -> bool:
	return _keeper or _contact


func _draw() -> void:
	if _font == null:
		return
	draw_rect(Rect2(Vector2.ZERO, size), PAPER)
	draw_rect(Rect2(0, 0, size.x, ROW), HEAD)
	draw_line(Vector2(0, ROW), Vector2(size.x, ROW), LINE, 1.0)
	var columns: Array = _words["columns"]
	for column: Dictionary in columns:
		_write(_bold, Vector2(_x(column), 22.0), str(column["name"]), INK)
	var foot: float = size.y - ROW
	if has_list():
		var y: float = ROW
		var number: int = 0
		for order: Array in _orders_of(_day):
			if number % 2 == 1:
				draw_rect(Rect2(0, y, size.x, ROW), STRIPE)
			for i: int in columns.size():
				_write(_font, Vector2(_x(columns[i]), y + 22.0), str(order[i]), INK)
			y += ROW
			number += 1
	else:
		_write(_bold, Vector2(16, ROW + 40.0), str(_words["no_contact"]), RED)
		_write(_font, Vector2(16, ROW + 70.0), str(_words["tries_again"]), INK)
	draw_rect(Rect2(0, foot, size.x, ROW), HEAD)
	draw_line(Vector2(0, foot), Vector2(size.x, foot), LINE, 1.0)
	_write(_font, Vector2(12, foot + 22.0), str(_words["kept_here" if _keeper else ("kept_there" if _contact else "waiting")]), INK if has_list() else RED)


func _orders_of(day: int) -> Array:
	var out: Array = []
	var pool: Array = _words["orders"]
	var first: int = day * int(_words["new_each_day"])
	for i: int in (_words["wanted"] as Array).size():
		out.append([str(int(_words["first_number"]) + first + i)] + (pool[(first + i) % pool.size()] as Array) + [_words["wanted"][i]])
	return out


func _x(column: Dictionary) -> float:
	return 12.0 + float(column["at"]) * (size.x - 24.0)


func _write(font: Font, at: Vector2, text: String, colour: Color) -> void:
	draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, TEXT, colour)
