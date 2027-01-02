class_name MapSheet
extends "res://ui/sheets/loose_sheet.gd"
## Where to drive: the town as the player drew it on the back of an envelope, with a cross for each
## place they know. A place they have heard of later was put in with another pen. Under each name
## stands what one has to know before setting out: when it is open and how far it is.
##
## The sheet only asks. The words come from data/map.json, and what is open from the host.

signal go_requested(place: String)

const Dates := preload("res://ui/sheets/calendar_sheet.gd")
const WORDS_PATH := "res://data/map.json"

const SIZE := Vector2(1080, 676)
## Where each place is on the envelope: its cross, the left end of its name, and how wide the lines under it may be.
const PLACES: Dictionary = {
	"garage": {"cross": Vector2(182, 496), "text": Vector2(222, 492), "wide": 300.0, "pen": "black"},
	"clinic": {"cross": Vector2(672, 184), "text": Vector2(712, 180), "wide": 330.0, "pen": "black"},
	"office": {"cross": Vector2(584, 398), "text": Vector2(622, 394), "wide": 420.0, "pen": "blue"},
	"mill": {"cross": Vector2(806, 330), "text": Vector2(842, 326), "wide": 200.0, "pen": "blue"},
	"school": {"cross": Vector2(74, 330), "text": Vector2(112, 326), "wide": 190.0, "pen": "blue"},
	"auction": {"cross": Vector2(446, 98), "text": Vector2(482, 100), "wide": 440.0, "pen": "blue"},
	"barometerboden": {"cross": Vector2(330, 576), "text": Vector2(366, 572), "wide": 330.0, "pen": "blue"},
	"home": {"cross": Vector2(716, 462), "text": Vector2(752, 458), "wide": 290.0, "pen": "blue"},
	"sippbacken": {"cross": Vector2(716, 462), "text": Vector2(752, 458), "wide": 290.0, "pen": "blue"},   # the same house on the day it is wired: see HomeDay
	"track": {"cross": Vector2(98, 112), "text": Vector2(136, 110), "wide": 230.0, "pen": "blue"},
}
## The roads: from the garage up to the main street and on to Kvarnbacken, and the main street, only as far as anybody needed it.
const ROADS: Array[Array] = [
	[[Vector2(182, 470), Vector2(204, 424), Vector2(290, 384), Vector2(404, 350), Vector2(486, 300), Vector2(556, 252), Vector2(640, 212)], 7.0, 11],
	[[Vector2(420, 172), Vector2(478, 288)], 6.0, 23],
	[[Vector2(496, 312), Vector2(538, 396), Vector2(546, 474), Vector2(528, 560)], 6.0, 29],
]
const MILL_ROAD: Array = [[Vector2(578, 254), Vector2(650, 292), Vector2(724, 302), Vector2(778, 326)], 5.0, 37]
const SCHOOL_ROAD: Array = [[Vector2(203, 428), Vector2(150, 416), Vector2(100, 392), Vector2(80, 352)], 5.0, 43]
## Out of town along the railway, and off the paper: Gävle is not on it, only the way there.
const AUCTION_ROAD: Array = [[Vector2(420, 172), Vector2(412, 146), Vector2(424, 122), Vector2(446, 98)], 5.0, 47]
## A yard behind a side street, on the other side of the main street from ours.
const SHOP_ROAD: Array = [[Vector2(532, 530), Vector2(474, 524), Vector2(398, 526), Vector2(350, 556)], 4.0, 59]
## Off the end of the main street and along the lake.
const HOME_ROAD: Array = [[Vector2(536, 524), Vector2(590, 532), Vector2(652, 512), Vector2(694, 476)], 5.0, 53]
## Over the railway, and into the woods.
const TRACK_ROAD: Array = [[Vector2(404, 350), Vector2(372, 296), Vector2(318, 240), Vector2(232, 214), Vector2(146, 196), Vector2(106, 166), Vector2(99, 134)], 4.0, 59]
const RAILWAY: Array[Vector2] = [Vector2(26, 262), Vector2(196, 262), Vector2(318, 206), Vector2(378, 122), Vector2(396, 64)]
## Houses along the main street, as many as it took to see which side the shop is on.
const HOUSES: Array[Rect2] = [Rect2(400, 214, 18, 15), Rect2(490, 196, 20, 17), Rect2(577, 440, 19, 16), Rect2(580, 478, 16, 13), Rect2(478, 356, 18, 15)]
const HAND := "pen"
const NAME_SIZE := 31
const LINE_SIZE := 24
const LINE_STEP := 28.0
const PROBLEM_AT := Vector2(56, 634)
## The way out lies on the envelope, in its upper right corner: this far in from the edge, and this far down, under the tear.
const CLOSE_AT := Vector2(16, 50)

var _words: Dictionary = {}
var _board: Board
var _spots: Dictionary[String, Button] = {}
var _lines: Dictionary = {}      # place -> the lines under its name
var _names: Dictionary = {}
var _here: String = ""
var _known: Array = []
var _problem: String = ""


func _init() -> void:
	super()
	sheet_size = SIZE + Vector2(16, 0)
	_board = Board.new(SIZE)
	_board.draw.connect(_draw_envelope)
	content.add_child(_board)
	# The nearest first, which is also the order the keyboard goes through them.
	for place: String in PLACES:
		var spot := Button.new()
		bare(spot)
		spot.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		spot.pressed.connect(_on_spot.bind(place))
		for change: Signal in [spot.mouse_entered, spot.mouse_exited, spot.focus_entered, spot.focus_exited]:
			change.connect(_board.queue_redraw)
		_board.add_child(spot)
		_spots[place] = spot
	# Above the envelope it hung in the air. The row it stood in is gone, so the envelope lies in the middle.
	_header.get_parent().remove_child(_header)
	_board.add_child(_header)
	_header.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_header.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_header.offset_left = -CLOSE_AT.x
	_header.offset_right = -CLOSE_AT.x
	_header.offset_top = CLOSE_AT.y


## Show the map as things are now and open the sheet. `state` is the host's state: it uses "place",
## and from firm.clinic "open_tonight" and "next_open". `wanted` is where the player is on the way to, and is
## underlined from the start.
func show_map(state: Dictionary, wanted: String = "") -> void:
	if _words.is_empty():
		_words = JSON.parse_string(FileAccess.get_file_as_string(WORDS_PATH)) as Dictionary
	var firm: Dictionary = state.get("firm", {}) as Dictionary
	var clinic: Dictionary = firm.get("clinic", {}) as Dictionary
	var at: Dictionary = state.get("place", {}) as Dictionary
	_here = str(at.get("at", "garage"))
	_known = (at.get("known", ["garage"]) as Array).duplicate()
	_problem = ""
	_first_focus = null
	for place: String in PLACES:
		var name_key: String = place
		if place == "office" and not str((firm.get("office", {}) as Dictionary).get("state", "none")) in ["none", "offered"]:
			name_key = "office_rented"
		_names[place] = _word(name_key)
		var lines := PackedStringArray()
		var shut: bool = place == "clinic" and not bool(clinic.get("open_tonight", true))
		if place == _here:
			lines.append(_word("here"))
		elif shut:
			var opens: String = str(Dates.date_of(int(clinic.get("next_open", 0)), firm)["text"])
			lines.append(Paper.fill(_word("closed"), {"date": opens}))
		else:
			if place in ["clinic", "auction"]:
				lines.append(_word("open" if place == "clinic" else "auction_when"))
			elif place == "barometerboden":
				lines.append(_word("barometerboden_when"))
			elif place == "home":
				lines.append(_word("home_when"))
			elif place == "track":
				lines.append(_word("track_when"))
			elif place == "sippbacken":
				lines.append(_word("sippbacken_when"))
			if ((firm.get("errands", {}) as Dictionary).get("no_time", []) as Array).has(place):
				lines.append(_word("no_time"))
		_write_under(place, lines)
		var spot: Button = _spots[place]
		spot.visible = _known.has(place)
		spot.disabled = place == _here or shut
		spot.focus_mode = Control.FOCUS_NONE if spot.disabled else Control.FOCUS_ALL
		spot.mouse_default_cursor_shape = Control.CURSOR_ARROW if spot.disabled else Control.CURSOR_POINTING_HAND
		if spot.visible and not spot.disabled and (_first_focus == null or place == wanted):
			_first_focus = spot
	_board.queue_redraw()
	refit()
	open_sheet()


## Something else under the name of a place than when it is open, such as who waits there tonight. With "" nothing stands there. It holds until the
## map is shown again.
func set_place_note(place: String, text: String) -> void:
	_write_under(place, PackedStringArray([text] if text != "" else []))
	_board.queue_redraw()


## The lines under a name, broken where the paper ends or where the next thing on it begins. What can be clicked is as large as what is written.
func _write_under(place: String, lines: PackedStringArray) -> void:
	var broken := PackedStringArray()
	for text_line: String in lines:
		broken.append_array(Pen.broken(text_line, LINE_SIZE, float(PLACES[place]["wide"]), HAND))
	_lines[place] = broken
	var area: Rect2 = _area(place)
	var spot: Button = _spots[place]
	spot.position = area.position
	spot.size = area.size


## The host said no: {"ok", "text"}. It is written at the bottom of the envelope.
func show_result(reply: Dictionary) -> void:
	_problem = "" if bool(reply.get("ok", false)) else str(reply.get("text", ""))
	_board.queue_redraw()


func _on_spot(place: String) -> void:
	if is_double_click():
		return
	_problem = ""
	_board.queue_redraw()
	go_requested.emit(place)


## Everything that belongs to a place, from its cross to the end of its last line.
func _area(place: String) -> Rect2:
	var info: Dictionary = PLACES[place]
	var text: Vector2 = info["text"]
	var cross: Vector2 = info["cross"]
	var wide: float = Pen.width_of(str(_names[place]), NAME_SIZE, HAND)
	for text_line: String in _lines[place] as PackedStringArray:
		wide = maxf(wide, Pen.width_of(text_line, LINE_SIZE, HAND))
	var top: float = text.y - 30.0
	return Rect2(cross.x - 28.0, top, text.x + wide + 10.0 - cross.x + 28.0, 44.0 + LINE_STEP * float((_lines[place] as PackedStringArray).size()))


func _word(key: String) -> String:
	return str((_words["words"] as Dictionary).get(key, ""))


# ---------------------------------------------------------------------------
# Drawing

func _draw_envelope() -> void:
	_draw_back()
	_draw_town()
	if _known.has("mill"):
		# The way out there, drawn in when somebody told us about it.
		_road(PackedVector2Array(MILL_ROAD[0] as Array), float(MILL_ROAD[1]), Pen.INK_BLUE, int(MILL_ROAD[2]))
	if _known.has("school"):
		_road(PackedVector2Array(SCHOOL_ROAD[0] as Array), float(SCHOOL_ROAD[1]), Pen.INK_BLUE, int(SCHOOL_ROAD[2]))
	if _known.has("auction"):
		_road(PackedVector2Array(AUCTION_ROAD[0] as Array), float(AUCTION_ROAD[1]), Pen.INK_BLUE, int(AUCTION_ROAD[2]))
	if _known.has("track"):
		_road(PackedVector2Array(TRACK_ROAD[0] as Array), float(TRACK_ROAD[1]), Pen.INK_BLUE, int(TRACK_ROAD[2]))
	if _known.has("barometerboden"):
		_road(PackedVector2Array(SHOP_ROAD[0] as Array), float(SHOP_ROAD[1]), Pen.INK_BLUE, int(SHOP_ROAD[2]))
	if _known.has("home") or _known.has("sippbacken"):
		_road(PackedVector2Array(HOME_ROAD[0] as Array), float(HOME_ROAD[1]), Pen.INK_BLUE, int(HOME_ROAD[2]))
	for place: String in PLACES:
		if _known.has(place):
			_draw_place(place)
	var y: float = PROBLEM_AT.y
	var rows: PackedStringArray = Pen.broken(_problem, 23, 640.0, HAND)
	for i: int in rows.size():
		Pen.write(_board, Vector2(PROBLEM_AT.x, y - 26.0 * float(rows.size() - 1 - i)), rows[i], 23, Pen.RED_PEN, HAND)


## An ordinary envelope, opened with a finger: the edge is torn and the grey pattern inside shows.
func _draw_back() -> void:
	var white := Color("ece7d9")
	var top: float = 34.0
	var edge: PackedVector2Array = Pen.torn(Vector2(0, top + 6.0), Vector2(SIZE.x, top - 3.0), 5.0, 1964)
	_board.draw_rect(Rect2(6, top + 10.0, SIZE.x, SIZE.y - top - 3.0), Paper.SHADOW)
	# The front side stands up a little behind the torn edge, and we see the inside of it.
	var inside: PackedVector2Array = Pen.torn(Vector2(3, 9), Vector2(SIZE.x - 3.0, 14), 3.0, 77)
	inside.append_array(PackedVector2Array([Vector2(SIZE.x - 3.0, top + 16.0), Vector2(3, top + 16.0)]))
	_board.draw_colored_polygon(inside, Color("b9bec3"))
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var x: float = 8.0
	while x < SIZE.x - 12.0:
		_board.draw_line(Vector2(x, 17), Vector2(x + 7.0, top + 8.0), Color("8e979f"), 1.5)
		x += 6.0
	inside.append(inside[0])
	_board.draw_polyline(inside, Paper.PENCIL, 1.0, true)
	var back: PackedVector2Array = edge.duplicate()
	back.append_array(PackedVector2Array([SIZE - Vector2(0, 5), SIZE - Vector2(5, 0), Vector2(4, SIZE.y), Vector2(0, SIZE.y - 6.0)]))
	_board.draw_colored_polygon(back, white)
	# The two side flaps under the big one, glued a little askew.
	var seam := Color("cbc3ae")
	_board.draw_polyline(PackedVector2Array([Vector2(2, SIZE.y - 4.0), Vector2(438, 372), Vector2(476, 355), Vector2(610, 353), Vector2(646, 369), Vector2(SIZE.x - 3.0, SIZE.y - 8.0)]), seam, 2.0, true)
	_board.draw_polyline(PackedVector2Array([Vector2(3, SIZE.y - 1.0), Vector2(439, 375), Vector2(477, 358), Vector2(609, 356), Vector2(645, 372), Vector2(SIZE.x - 4.0, SIZE.y - 5.0)]), Color("f8f5ea"), 1.5, true)
	_board.draw_line(Vector2(1, top + 30.0), Vector2(452, 366), seam, 1.5, true)
	_board.draw_line(Vector2(SIZE.x - 1.0, top + 26.0), Vector2(634, 364), seam, 1.5, true)
	back.append(back[0])
	_board.draw_polyline(back, Paper.PENCIL, 1.0, true)


func _draw_town() -> void:
	var black: Color = Pen.INK_BLACK
	for road: Array in ROADS:
		_road(PackedVector2Array(road[0] as Array), float(road[1]), black, int(road[2]))
	_board.draw_set_transform(Vector2(494, 446), deg_to_rad(80.0))
	Pen.write(_board, Vector2.ZERO, str((_words["names"] as Dictionary)["road"]), 23, black, HAND)
	_board.draw_set_transform(Vector2.ZERO)
	# The railway, with its sleepers.
	var rail: PackedVector2Array = Pen.curve(PackedVector2Array(RAILWAY), 41)
	_board.draw_polyline(rail, black, 1.6, true)
	for i: int in range(2, rail.size() - 1, 2):
		var across: Vector2 = (rail[i + 1] - rail[i - 1]).orthogonal().normalized() * 7.0
		_board.draw_line(rail[i] + across, rail[i] - across * 0.9, black, 1.6, true)
	# The lake.
	var shore := PackedVector2Array([Vector2(742, 650), Vector2(768, 596), Vector2(816, 566), Vector2(872, 572), Vector2(930, 544), Vector2(1008, 550), Vector2(1058, 528)])
	_board.draw_polyline(Pen.curve(shore, 51, 1.6), black, 2.0, true)
	for house: Rect2 in HOUSES:
		Pen.box(_board, house, black, 1.5, int(house.position.x))
	Pen.write(_board, Vector2(868, 630), str((_words["names"] as Dictionary)["lake"]), 25, black, HAND)
	for wave: Vector2 in [Vector2(832, 606), Vector2(1000, 592), Vector2(812, 646), Vector2(990, 654)]:
		Pen.line(_board, PackedVector2Array([wave, wave + Vector2(9, -5), wave + Vector2(18, 0), wave + Vector2(27, -5), wave + Vector2(36, -1)]), black, 1.4, int(wave.x))


## Two lines that keep about the same distance.
func _road(points: PackedVector2Array, half: float, ink: Color, line_seed: int) -> void:
	for side: float in [-1.0, 1.0]:
		var edge := PackedVector2Array()
		for i: int in points.size():
			var before: Vector2 = points[maxi(i - 1, 0)]
			var after: Vector2 = points[mini(i + 1, points.size() - 1)]
			edge.append(points[i] + (after - before).orthogonal().normalized() * half * side)
		_board.draw_polyline(Pen.curve(edge, line_seed + int(side), 1.3), ink, 1.9, true)


func _draw_place(place: String) -> void:
	var info: Dictionary = PLACES[place]
	var ink: Color = Pen.INK_BLUE if str(info["pen"]) == "blue" else Pen.INK_BLACK
	var cross: Vector2 = info["cross"]
	var text: Vector2 = info["text"]
	var spot: Button = _spots[place]
	Pen.cross(_board, cross, 11.0, ink, 3.6, 60 + int(cross.x))
	Pen.write(_board, text, str(_names[place]), NAME_SIZE, ink, HAND)
	var y: float = text.y + LINE_STEP + 2.0
	for text_line: String in _lines[place] as PackedStringArray:
		Pen.write(_board, Vector2(text.x + 2.0, y), text_line, LINE_SIZE, ink, HAND)
		y += LINE_STEP
	if place == _here:
		# A ring round where we are, drawn many times over while thinking.
		for turn: int in 2:
			Pen.ring(_board, Rect2(cross - Vector2(23, 21), Vector2(46, 42)).grow(float(turn) * 2.0), ink, 2.0, 90 + turn)
	elif not spot.disabled and (spot.has_focus() or spot.is_hovered()):
		var under: float = text.y + 8.0
		Pen.line(_board, PackedVector2Array([Vector2(text.x - 2.0, under), Vector2(text.x + Pen.width_of(str(_names[place]), NAME_SIZE, HAND) + 6.0, under - 2.0)]), ink, 3.0, 71)
