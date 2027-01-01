class_name GearDrawing
extends RefCounted
## The equipment as somebody draws it with a pen on squared paper. What a thing does shows in how it is drawn: a switch is a row of holes, a router
## has a signpost on its lid with one board for each way, and one that is set by typing has a prompt on its front.
## Every drawing fits in SIZE, in millimetres of the paper.

const Pen := preload("res://ui/pen.gd")
const Paper := preload("res://ui/paper_theme.gd")

const SIZE := Vector2(40, 28)
const INK := Pen.INK_BLACK
const FILL := Color("f3efe2")
## The coloured pencils: one for what people sit at, one for what joins, one for what finds the way, one for what is outside.
const SAND := Color(0.72, 0.58, 0.34, 0.42)
const BLUE := Color(0.24, 0.40, 0.56, 0.36)
const RUST := Color(0.66, 0.34, 0.20, 0.38)
const GREY := Color(0.36, 0.38, 0.38, 0.34)

const KINDS: PackedStringArray = ["pc", "laptop", "server", "server_big", "switch_8", "switch", "switch_8_vlan", "switch_vlan", "switch_typed",
		"router", "router_nets", "router_plain", "router_switch", "internet", "box"]


## The model it was on the shelf -> its drawing. One that is not here is drawn by its kind.
const SHELF: Dictionary = {
	"pc": "pc", "laptop": "laptop", "g140": "server", "g240": "server_big", "s8": "switch_8", "s24": "switch", "s8v": "switch_8_vlan", "s24v": "switch_vlan",
	"k24": "switch_typed", "m24": "router_switch", "r5": "router", "r8": "router_nets", "r40": "router_plain", "internet": "internet",
}


## How many sockets each drawing shows, the one for the internet counted in. A computer is seen from the front, and has its own at the back.
const SOCKETS: Dictionary = {
	"pc": 0, "laptop": 0, "server": 1, "server_big": 2, "switch_8": 8, "switch_8_vlan": 8, "switch": 24, "switch_vlan": 24, "switch_typed": 24,
	"router": 5, "router_nets": 5, "router_plain": 4, "router_switch": 24, "internet": 1,
}


## Which drawing a device from the state has.
static func kind_of(device: Dictionary) -> String:
	if SHELF.has(str(device.get("shelf", ""))):
		return str(SHELF[str(device["shelf"])])
	match str(device.get("kind", "")):
		"pc", "card":
			return "laptop" if str(device.get("model", "")).contains("laptop") else "pc"
		"server":
			return "server"
		"switch":
			if not bool(device.get("managed", false)):
				return "switch"
			return "switch_typed" if device.has("console_to") else "switch_vlan"
		"router":
			return "router_plain"
		"nat_router":
			if bool(device.get("core", false)):
				return "router_switch"
			return "router_nets" if (device.get("ports", {}) as Dictionary).size() > 5 else "router"
		"fibrebox", "isp", "internet", "cloud":
			return "internet"
	return "box"


## How far down in SIZE a drawing goes, for what is written under it.
static func low_of(kind: String) -> float:
	return 23.0 if kind.begins_with("switch") else SIZE.y


## `area` is where SIZE lies, in pixels. The same `line_seed` always gives the same lines.
static func draw(on: CanvasItem, kind: String, area: Rect2, line_seed: int, ink: Color = INK) -> void:
	draw_with(Hand.new(on, area, line_seed, ink), kind)


static func draw_with(hand: Hand, kind: String) -> void:
	match kind:
		"pc":
			_pc(hand)
		"laptop":
			_laptop(hand)
		"server", "server_big":
			_server(hand, kind == "server_big")
		"switch_8", "switch_8_vlan":
			_small_switch(hand, kind == "switch_8_vlan")
		"switch", "switch_vlan", "switch_typed":
			_switch(hand, kind)
		"router", "router_nets", "router_plain":
			_router(hand, kind)
		"router_switch":
			_routing_switch(hand)
		"internet":
			_internet(hand)
		_:
			hand.solid([Vector2(6, 6), Vector2(34, 6), Vector2(34, 24), Vector2(6, 24)])


static func _pc(hand: Hand) -> void:
	# The screen, on its foot, and the case beside it.
	hand.solid([Vector2(2, 3), Vector2(25, 2.4), Vector2(25.4, 19), Vector2(2.4, 19.4)])
	hand.shade(Rect2(4.6, 5.2, 18.2, 11.4), SAND)
	hand.stroke([Vector2(4.6, 5.4), Vector2(22.6, 5), Vector2(22.8, 16.4), Vector2(4.8, 16.8), Vector2(4.6, 5.4)], 0.6)
	hand.stroke([Vector2(11, 19.4), Vector2(10.2, 23)])
	hand.stroke([Vector2(16.4, 19.2), Vector2(17.2, 23)])
	hand.stroke([Vector2(6.4, 23.4), Vector2(21, 23)])
	hand.solid([Vector2(28.6, 4), Vector2(38, 3.6), Vector2(38.2, 24.4), Vector2(28.8, 24.6)])
	hand.stroke([Vector2(30.6, 7.6), Vector2(36.2, 7.4)], 0.7)
	hand.stroke([Vector2(30.6, 10), Vector2(36.2, 9.9)], 0.7)
	hand.dot(Vector2(33.4, 20.4), 0.9)


static func _laptop(hand: Hand) -> void:
	hand.solid([Vector2(8, 4), Vector2(32, 3.6), Vector2(32.4, 18.6), Vector2(7.8, 19)])
	hand.shade(Rect2(10.2, 6, 19.8, 10.6), SAND)
	hand.stroke([Vector2(10, 6.2), Vector2(30, 5.8), Vector2(30.2, 16.6), Vector2(10.2, 17), Vector2(10, 6.2)], 0.6)
	hand.solid([Vector2(7.6, 19), Vector2(32.6, 18.6), Vector2(37.6, 24.6), Vector2(2.6, 25)])
	hand.stroke([Vector2(8.6, 21.2), Vector2(31.6, 20.9)], 0.6)
	hand.stroke([Vector2(16, 23.4), Vector2(24.4, 23.3)], 0.6)


## The big one is wider, with two rows of disks and two network ports at its foot.
static func _server(hand: Hand, is_big: bool) -> void:
	var left: float = 6.0 if is_big else 11.0
	hand.solid([Vector2(left, 1.6), Vector2(27, 1.4), Vector2(27.2, 26), Vector2(left + 0.2, 26.2)])
	hand.solid([Vector2(27, 1.4), Vector2(31.6, 3.4), Vector2(31.8, 24), Vector2(27.2, 26)])
	hand.shade(Rect2(27.6, 4, 3.6, 19.4), GREY)
	for column: int in 2 if is_big else 1:
		var x: float = left + 2.0 + float(column) * 9.0
		var wide: float = 7.6 if is_big else 11.6
		for bay: int in 4:
			var y: float = 4.4 + float(bay) * 3.5
			hand.stroke([Vector2(x, y), Vector2(x + wide, y - 0.2), Vector2(x + wide + 0.1, y + 2.2), Vector2(x + 0.1, y + 2.4), Vector2(x, y)], 0.6)
			hand.dot(Vector2(x + wide - 1.6, y + 1.1), 0.5)
	for hole: int in SOCKETS["server_big" if is_big else "server"]:
		var at := Vector2((8.4 if is_big else 13.4) + float(hole) * 4.6, 20.4)
		hand.stroke([at, at + Vector2(3, 0), at + Vector2(3, 2.8), at + Vector2(0, 2.8), at], 0.55)
	hand.dot(Vector2(24, 21.4), 0.9)


## The small one that lies on a shelf: one row of sockets one can count.
static func _small_switch(hand: Hand, is_split: bool) -> void:
	hand.solid([Vector2(7.6, 10), Vector2(33, 9.6), Vector2(35.4, 13), Vector2(5, 13.4)])
	hand.shade(Rect2(8, 10.3, 24.6, 2.3), BLUE)
	hand.solid([Vector2(5, 13.4), Vector2(35.4, 13), Vector2(35.2, 21), Vector2(5.2, 21.4)])
	for hole: int in SOCKETS["switch_8"]:
		var at := Vector2(7.2 + float(hole) * 3.3, 15 if is_split else 15.8)
		hand.stroke([at, at + Vector2(2.4, 0), at + Vector2(2.4, 2.5), at + Vector2(0, 2.5), at], 0.55)
	if is_split:
		# Two groups of sockets, kept apart by a label each.
		hand.mark(Rect2(7.2, 18.5, 12.2, 1.6), BLUE)
		hand.mark(Rect2(20.4, 18.5, 12.2, 1.6), RUST)


static func _switch(hand: Hand, kind: String) -> void:
	# A flat box, seen a little from above.
	hand.solid([Vector2(4.6, 8.4), Vector2(35.8, 8), Vector2(38.4, 12), Vector2(1.8, 12.4)])
	hand.shade(Rect2(5, 8.8, 30, 2.8), BLUE)
	hand.solid([Vector2(1.8, 12.4), Vector2(38.4, 12), Vector2(38.2, 21.6), Vector2(2, 22)])
	var across: int = SOCKETS[kind] / 2
	for row: int in 2:
		for hole: int in across:
			var at := Vector2(3.6 + float(hole) * 2.3, 14 + float(row) * 3.6)
			hand.stroke([at, at + Vector2(1.7, 0), at + Vector2(1.7, 2.2), at + Vector2(0, 2.2), at], 0.45)
	if kind == "switch":
		hand.dot(Vector2(35, 15.2), 0.6)
		hand.dot(Vector2(35, 18.8), 0.6)
	elif kind == "switch_vlan":
		# Two groups of sockets, kept apart by a label each.
		hand.mark(Rect2(32, 14, 5, 2.6), BLUE)
		hand.mark(Rect2(32, 17.8, 5, 2.6), RUST)
	else:
		hand.stroke([Vector2(31.8, 14), Vector2(37.2, 13.8), Vector2(37.2, 20.2), Vector2(31.8, 20.4), Vector2(31.8, 14)], 0.6)
		hand.stroke([Vector2(32.8, 15.6), Vector2(34.2, 17), Vector2(32.8, 18.4)], 0.7)
		hand.stroke([Vector2(34.8, 18.6), Vector2(36.4, 18.5)], 0.7)


## The signpost has as many boards as there are ways to choose between: one on the small box that only knows the way out, three on the one with several
## networks, and one each way on the long one that hangs in a rack and joins routers.
static func _router(hand: Hand, kind: String) -> void:
	match kind:
		"router":
			hand.solid([Vector2(10.4, 15.4), Vector2(30, 15), Vector2(32.6, 18), Vector2(7.6, 18.4)])
			hand.shade(Rect2(10.8, 15.7, 18.8, 2.1), RUST)
			hand.solid([Vector2(7.6, 18.4), Vector2(32.6, 18), Vector2(32.4, 26), Vector2(7.8, 26.4)])
			_holes(hand, Vector2(10, 21), 1, 3.0)
			_holes(hand, Vector2(16.2, 21), SOCKETS[kind] - 1, 3.0)
			_post(hand, 19.8)
			hand.board(Vector2(20, 3.4), Vector2(33.6, 2.8), 4.4)
		"router_nets":
			hand.solid([Vector2(5.4, 15), Vector2(34.8, 14.6), Vector2(37.6, 18), Vector2(2.6, 18.4)])
			hand.shade(Rect2(5.8, 15.3, 29, 2.4), RUST)
			hand.solid([Vector2(2.6, 18.4), Vector2(37.6, 18), Vector2(37.4, 26), Vector2(2.8, 26.4)])
			_holes(hand, Vector2(5.8, 21), 1, 3.2)
			_holes(hand, Vector2(14.6, 21), SOCKETS[kind] - 1, 3.2, 5.4)
			_post(hand, 19.8)
			hand.board(Vector2(20, 1.6), Vector2(32.6, 1), 3.6)
			hand.board(Vector2(19.6, 5.6), Vector2(7, 5.2), 3.6)
			hand.board(Vector2(20, 9.6), Vector2(30.4, 10), 3.4)
		_:
			hand.solid([Vector2(5.4, 17), Vector2(34.6, 16.8), Vector2(36, 19.2), Vector2(4, 19.4)])
			hand.shade(Rect2(5.8, 17.2, 28.8, 1.7), RUST)
			hand.solid([Vector2(0.8, 19.4), Vector2(39.2, 19), Vector2(39, 26.4), Vector2(1, 26.8)])
			hand.stroke([Vector2(4, 19.4), Vector2(4.1, 26.7)], 0.7)
			hand.stroke([Vector2(36, 19.1), Vector2(36, 26.4)], 0.7)
			hand.dot(Vector2(2.4, 23), 0.6)
			hand.dot(Vector2(37.6, 22.8), 0.6)
			_holes(hand, Vector2(7.4, 21.2), SOCKETS[kind], 3.6, 7.0)
			_post(hand, 19.8)
			hand.board(Vector2(20, 1.6), Vector2(33.4, 1.2), 4.0)
			hand.board(Vector2(19.6, 6.4), Vector2(6.2, 6), 4.0)
			hand.board(Vector2(20, 11), Vector2(33.4, 11.2), 4.0)
			hand.board(Vector2(19.6, 11.8), Vector2(6.2, 11.6), 4.0)


## The rows of sockets of a big switch, and the signpost of a router on its lid.
static func _routing_switch(hand: Hand) -> void:
	hand.solid([Vector2(4.6, 13.4), Vector2(35.8, 13), Vector2(38.4, 16.6), Vector2(1.8, 17)])
	hand.shade(Rect2(5, 13.8, 30, 2.4), BLUE)
	hand.solid([Vector2(1.8, 17), Vector2(38.4, 16.6), Vector2(38.2, 26.2), Vector2(2, 26.6)])
	var across: int = SOCKETS["router_switch"] / 2
	for row: int in 2:
		for hole: int in across:
			var at := Vector2(3.6 + float(hole) * 2.3, 18.6 + float(row) * 3.6)
			hand.stroke([at, at + Vector2(1.7, 0), at + Vector2(1.7, 2.2), at + Vector2(0, 2.2), at], 0.45)
	hand.mark(Rect2(32, 18.6, 5, 2.6), BLUE)
	hand.mark(Rect2(32, 22.4, 5, 2.6), RUST)
	hand.stroke([Vector2(19.6, 15), Vector2(19.9, 0.8)], 1.1)
	hand.board(Vector2(20, 1.8), Vector2(33, 1.4), 4.0)
	hand.board(Vector2(19.6, 6.6), Vector2(6.8, 6.2), 4.0)


static func _post(hand: Hand, x: float) -> void:
	hand.stroke([Vector2(x - 0.2, 16.6), Vector2(x + 0.1, 0.8)], 1.1)


static func _holes(hand: Hand, first: Vector2, count: int, side: float, apart: float = 0.0) -> void:
	for hole: int in count:
		var at: Vector2 = first + Vector2(float(hole) * (apart if apart > 0.0 else side + 0.8), 0)
		hand.stroke([at, at + Vector2(side, 0), at + Vector2(side, side * 0.92), at + Vector2(0, side * 0.92), at], 0.55)


static func _internet(hand: Hand) -> void:
	# The world outside, and the socket it comes in through.
	hand.cloud()
	hand.solid([Vector2(15.6, 17.6), Vector2(24.8, 17.4), Vector2(25, 26.4), Vector2(15.8, 26.6)])
	hand.stroke([Vector2(18, 20), Vector2(22.6, 19.9), Vector2(22.6, 24.2), Vector2(18, 24.3), Vector2(18, 20)], 0.6)
	hand.stroke([Vector2(19.4, 20.4), Vector2(19.4, 22)], 0.5)
	hand.stroke([Vector2(21.2, 20.4), Vector2(21.2, 22)], 0.5)


## Draws in millimetres of one drawing, with the same pen all the way through.
class Hand:
	extends RefCounted

	var _on: CanvasItem
	var _area: Rect2
	var _scale: float
	var _seed: int
	var _ink: Color
	var _count: int = 0

	func _init(on: CanvasItem, area: Rect2, line_seed: int, ink: Color) -> void:
		_on = on
		_area = area
		_scale = area.size.x / GearDrawing.SIZE.x
		_seed = line_seed
		_ink = ink

	func _width(share: float) -> float:
		return clampf(_scale * 0.62, 1.1, 4.0) * share

	func _points(points: Array) -> PackedVector2Array:
		var out := PackedVector2Array()
		for point: Vector2 in points:
			out.append(_area.position + point * _scale)
		return out

	func stroke(points: Array, share: float = 1.0) -> void:
		_count += 1
		Pen.line(_on, _points(points), _ink, _width(share), _seed + _count * 17, clampf(_scale * 0.22, 0.35, 1.1))

	## A closed shape that hides what lies under it.
	func solid(points: Array) -> void:
		_on.draw_colored_polygon(_points(points), GearDrawing.FILL)
		stroke(points + [points[0]])

	func dot(at: Vector2, radius: float) -> void:
		_on.draw_circle(_area.position + at * _scale, maxf(radius * _scale, 1.0), _ink, true, -1.0, true)

	func mark(area: Rect2, colour: Color) -> void:
		shade(area, colour)
		stroke([area.position, area.position + Vector2(area.size.x, 0), area.end, area.position + Vector2(0, area.size.y), area.position], 0.5)

	## Coloured pencil: slanting strokes that do not all reach the edge.
	func shade(area: Rect2, colour: Color) -> void:
		var rng := RandomNumberGenerator.new()
		rng.seed = _seed + 5
		var x: float = area.position.x - area.size.y * 0.5
		while x < area.end.x:
			var from := Vector2(x, area.end.y - rng.randf_range(0.0, 0.5))
			var to := Vector2(x + area.size.y * 0.55, area.position.y + rng.randf_range(0.0, 0.7))
			for pair: int in 1:
				from.x = clampf(from.x, area.position.x, area.end.x)
				to.x = clampf(to.x, area.position.x, area.end.x)
			_on.draw_line(_area.position + from * _scale, _area.position + to * _scale, colour, maxf(_scale * 0.7, 1.0), true)
			x += rng.randf_range(1.0, 1.35)

	## A board on the signpost, from the post to its point.
	func board(from: Vector2, to: Vector2, high: float) -> void:
		var way: float = signf(to.x - from.x)
		solid([from, Vector2(to.x - way * 2.4, to.y), Vector2(to.x, to.y + high * 0.5), Vector2(to.x - way * 2.4, to.y + high), from + Vector2(0, high)])

	func cloud() -> void:
		var points := PackedVector2Array()
		# Five uneven bumps over a flat bottom.
		for bump: Array in [[Vector2(9, 13.4), 5.6, 1.55, 4.35], [Vector2(14.6, 7.8), 5.4, 2.75, 4.95], [Vector2(23, 6.2), 5.6, 3.55, 5.75], [Vector2(30.6, 10), 4.9, 4.35, 6.6], [Vector2(32.4, 14.6), 4.2, 5.6, 7.75]]:
			for i: int in 9:
				var angle: float = lerpf(float(bump[2]), float(bump[3]), float(i) / 8.0)
				points.append(_area.position + ((bump[0] as Vector2) + Vector2(cos(angle), sin(angle)) * float(bump[1])) * _scale)
		_on.draw_colored_polygon(Geometry2D.convex_hull(points), GearDrawing.FILL)
		shade(Rect2(8, 12.4, 25, 4.6), GearDrawing.GREY)
		points.append(points[0])
		_on.draw_polyline(points, _ink, _width(1.0), true)
