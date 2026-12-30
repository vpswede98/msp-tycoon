class_name CallLayout
extends RefCounted
## Where everything stands on the drawing of a customer Zeb rings from, and which strokes make it. It is given the drawing
## from the state (ZebCall.drawing()) and turns it into pencil marks, each with a key. The same thing has the same key and
## the same strokes every time, so that only what is new has to be drawn, and only what is gone is rubbed out.
##
## Where the things stand comes with the drawing itself. How the cables run between them is worked out in SketchLines. A cable that has
## been drawn keeps its way for as long as it is there.

const Pen := preload("res://ui/pen.gd")
const Lines := preload("res://ui/sheets/sketch_lines.gd")

const SIZE := Vector2(1530, 868)
const TEXT := 28
const HOP := 11.0                 ## how high and how far to each side a cable goes over another one
const AROUND := 45.0              ## how much of a cable on each side says whether it goes straight there
const SMALL := 27                ## nothing on it is written smaller than the numbers on the yellow note
const ROW := 30.0
const HOLE := 34.0               ## a socket on a box
const PITCH := 40.0
const PLUG := 26.0               ## the one socket of a computer
const GRAPHITE := Color("33312d")
const FAINT := Color("77726a")
const WALL_INK := Color("6b675f")
const COLOURED := Color("2f5a96")
const BALLPOINT := Color("2c7a45")  ## Zeb's own pen
const FAR_OUT := 9               ## where a word stands close to a socket, its cable begins this many steps out
const ONE_CABLE: PackedStringArray = ["pc", "card", "printer", "camera", "box"]

var things: Dictionary = {}      ## id -> its entry on the drawing
var holes: Dictionary = {}       ## end id -> Rect2
var bodies: Dictionary = {}      ## thing id -> Rect2, only the thing itself
var labels: Dictionary = {}      ## thing id -> Rect2, what is written beside it
var rooms: Dictionary = {}       ## room id -> Rect2
var words: Dictionary = {}       ## from data/zeb_sheet.json
## Nothing of it is there yet. What is still to come is drawn with a broken line, and a hole without a cable says nothing.
var on_paper: bool = false
## Zeb's ticks on what was on the paper he took with him.
var ticks: bool = true
## The room Zeb is in, when the rooms are two places with a paper each. And what the customers have said about a place where he has not been:
## {room: [lines]}. Both come from the call.
var zeb_at: String = ""
var notes: Dictionary = {}
## Who looks in which room, when one of the two houses has somebody else than Zeb in it: {room: who}. Only while he is on the phone.
var eyes: Dictionary = {}

var _drawing: Dictionary = {}
var signed: String = ""         ## the date, when everything works
var _plan: Dictionary = {}       ## every thing there can be at this place, with where it stands
var _ways: Dictionary = {}       ## the key of a cable -> its points
var _stood: Dictionary = {}      ## thing id -> where it stood when the cables were drawn
var _lends: Dictionary = {}      ## router id -> Rect2, where it is written what it lends out
var _lent_as: Dictionary = {}    ## and what for: the box it stands by, and the words
var _lines: Lines
var _last: Array[PencilMark] = []


## `plan` is the "things" of the place in data/zeb_calls.json. They keep their room on the paper before anybody has seen them.
func setup(plan: Dictionary) -> void:
	if plan != _plan:
		_plan = plan
		_ways.clear()
		_stood.clear()
		_lends.clear()
		_lent_as.clear()


## What is written about a thing on the paper now: its name, its address, what it lends out and what it reaches.
func written_about(id: String) -> Array[Rect2]:
	var out: Array[Rect2] = []
	for mark: PencilMark in _last:
		if mark.key.begins_with("thing:%s:" % id) or mark.key.begins_with("address:%s:" % id) or mark.key.begins_with("tried:%s>" % id) or mark.key.begins_with("lends:%s:" % id):
			out.append_array(mark.written())
	return out


## The marks, in the order the hand draws them.
func marks(drawing: Dictionary) -> Array[PencilMark]:
	_last = _all_marks(drawing)
	return _last


func _all_marks(from: Dictionary) -> Array[PencilMark]:
	var drawing: Dictionary = _with_yard(from)
	_drawing = drawing
	things.clear()
	holes.clear()
	bodies.clear()
	labels.clear()
	for thing: Dictionary in drawing["things"]:
		things[str(thing["id"])] = thing
		_place(thing)
	_measure_rooms()
	_place_lends()
	var out: Array[PencilMark] = []
	var mended: Array[PencilMark] = []
	if not (drawing["rooms"] as Array).any(func(room: Dictionary) -> bool: return room.has("sheet")):
		out.append(_title(str(drawing["title"]), 0.0))
	for room: Dictionary in drawing["rooms"]:
		out.append(_room(room))
		if room.has("sheet"):
			out.append_array(_headed(room))
			if _is_mended(str(room["id"])):
				mended.append(_mended(room))
		if signed != "" and room.has("sheet"):
			mended.append(_signed(sheet_of(str(room["id"])), str(room["title"])))
		if room.has("stone"):
			out.append(_stone(str(room["id"]), rect_of(room["stone"])))
	for id: String in things:
		if is_loose(id):
			out.append(_waits(id))
	for id: String in things:
		out.append(_body(id))
		var printed: PencilMark = _printed(id)
		if printed != null:
			out.append(printed)
	_route()
	for line: Dictionary in drawing["lines"]:
		var mark: PencilMark = _line(line)
		if mark != null:
			out.append(mark)
			if _is_yard(line):
				out.append(_yard_name(line))
	for line: Dictionary in drawing["lines"]:
		if bool(line.get("alone", false)) or ticks and not on_paper and bool(line.get("planned", false)):
			var tick: PencilMark = _tick(line)
			if tick != null:
				out.append(tick)
	for id: String in things:
		out.append_array(_holes_of(id))
		out.append_array(_beside(id))
		# A drawing from before this was kept does not have the word.
		if bool((things[id] as Dictionary).get("gone", false)):
			out.append(_gone(id))
	out.append_array(mended)
	if signed != "" and not (drawing["rooms"] as Array).is_empty() and mended.is_empty():
		out.append(_signed(Rect2(Vector2.ZERO, SIZE)))
	return out


# ---------------------------------------------------------------------------
# Where

static func rect_of(from: Variant) -> Rect2:
	var numbers: Array = from as Array
	return Rect2(float(numbers[0]), float(numbers[1]), float(numbers[2]), float(numbers[3]))


static func body_of(at: Dictionary, look: String, ends: int) -> Rect2:
	var box: Rect2 = rect_of(at["box"])
	match look:
		"switch":
			box.size = Vector2(maxf(box.size.x, float(ends) * PITCH + 16.0), 62.0)
		"router":
			box.size = Vector2(maxf(box.size.x, 330.0), 100.0)
		"wall":
			box.size = Vector2(float(ends) * 54.0 + 14.0, 58.0)
	return box


func _place(thing: Dictionary) -> void:
	var id: String = thing["id"]
	var ends: Array = thing["ends"]
	var look: String = thing["look"]
	var box: Rect2 = body_of(thing["at"], look, ends.size())
	bodies[id] = box
	labels[id] = _label_rect(thing, box)
	if is_loose(id):
		return
	match look:
		"switch":
			for i: int in ends.size():
				holes[str(ends[i]["id"])] = Rect2(box.position.x + 11.0 + PITCH * float(i), box.end.y - HOLE - 5.0, HOLE, HOLE)
		"router":
			# The one port that is not like the others stands by itself.
			holes[str(ends[0]["id"])] = Rect2(box.position.x + 14.0, box.end.y - HOLE - 7.0, HOLE, HOLE)
			for i: int in range(1, ends.size()):
				holes[str(ends[i]["id"])] = Rect2(box.end.x - 9.0 - PITCH * float(ends.size() - i) + PITCH - HOLE, box.end.y - HOLE - 7.0, HOLE, HOLE)
		"wall":
			for i: int in ends.size():
				holes[str(ends[i]["id"])] = Rect2(box.position.x + 14.0 + 54.0 * float(i), box.position.y + 9.0, 40.0, 40.0)
		"phone":
			pass  # it has none
		_:
			holes[str(ends[0]["id"])] = Rect2(box.position.x - PLUG - 5.0, box.get_center().y - PLUG * 0.5 + 4.0, PLUG, PLUG)


## It stands in no room yet, so nothing can be put in it.
func is_loose(id: String) -> bool:
	return things.has(id) and str(things[id]["room"]) == ""


## Where the plan has a thing that is not on the paper yet: {} for one that can stand in several places.
func _planned_at(id: String) -> Dictionary:
	if things.has(id):
		return things[id]["at"]
	return _plan[id].get("at", {})


## The name, on as many lines as it needs, and what is written under it. Over a box there is one line for it all.
func _label_rect(thing: Dictionary, box: Rect2) -> Rect2:
	var at: Array = (thing["at"] as Dictionary)["label"]
	if _is_over(thing):
		var all: float = Pen.width_of(written_name(thing), TEXT, "pen")
		if str(thing["look"]) == "router":
			all += 16.0 + Pen.width_of("192.168.1.1", TEXT, "pen")
		return Rect2(float(at[0]), float(at[1]) - 24.0, all, 30.0)
	var lines: PackedStringArray = _name_lines(thing)
	# "wide" in the plan keeps the line under the name free for a number that is typed in.
	var typed: float = float((thing["at"] as Dictionary).get("wide", 0.0))
	var under: int = 1 if typed > 0.0 else 0
	if _is_left(thing):
		return Rect2(float(at[0]), float(at[1]) - 23.0, box.position.x - 14.0 - float(at[0]), ROW * float(lines.size() + under) + 4.0)
	var wide: float = maxf(typed, 215.0 if str(thing["look"]) in ["pc", "printer"] else 0.0)
	for line: String in lines:
		wide = maxf(wide, Pen.width_of(line, TEXT, "pen"))
	# Room for its address, for three lines of what it reaches, and for what is suggested about it.
	return Rect2(maxf(float(at[0]), box.end.x + 13.0), float(at[1]) - 23.0, wide, ROW * float(lines.size() + int({"pc": 5, "card": 2, "printer": 2}.get(str(thing["look"]), under))) + 4.0)


## Its name as it is written on the paper. On a sheet of its own the heading says which house it is, so that is left out there.
func written_name(thing: Dictionary) -> String:
	var name: String = str(thing["name"])
	for room: Dictionary in _drawing["rooms"]:
		if room.has("sheet") and str(room["id"]) == str(thing.get("room", "")):
			return name.trim_suffix(" at " + str(room["name"])).trim_suffix(" in " + str(room["name"]))
	return name


## Its name is written over it when that is where the plan has it. Otherwise beside it.
static func _is_over(thing: Dictionary) -> bool:
	var at: Dictionary = thing["at"]
	return float((at["label"] as Array)[1]) < float((at["box"] as Array)[1])


## Or on its left side, when it stands against a wall.
static func _is_left(thing: Dictionary) -> bool:
	var at: Dictionary = thing["at"]
	return not _is_over(thing) and float((at["label"] as Array)[0]) < float((at["box"] as Array)[0])


## A name beside a thing is broken before it comes to the next thing, or to the edge of the paper.
func _name_lines(thing: Dictionary) -> PackedStringArray:
	var at: Array = (thing["at"] as Dictionary)["label"]
	if _is_left(thing):
		return Pen.broken(written_name(thing), TEXT, float((thing["at"]["box"] as Array)[0]) - 14.0 - float(at[0]))
	var x: float = maxf(float(at[0]), body_of(thing["at"], str(thing["look"]), _ends_of(str(thing["look"]))).end.x + 13.0)
	var end: float = SIZE.x - 30.0
	# Nor does it go through the wall of its room.
	for room: Dictionary in _drawing["rooms"]:
		if room.has("box") and rect_of(room["box"]).has_point(rect_of(thing["at"]["box"]).get_center()):
			end = minf(end, rect_of(room["box"]).end.x - 8.0)
	for id: String in _plan:
		if _planned_at(id).is_empty():
			continue
		var other: Rect2 = rect_of(_planned_at(id)["box"])
		if other.position.x > x and other.position.y < float(at[1]) + 60.0 and other.end.y > float(at[1]) - 28.0:
			end = minf(end, other.position.x - (54.0 if ONE_CABLE.has(str(_plan[id]["look"])) else 16.0))
	return Pen.broken(written_name(thing), TEXT, end - x)


## A room is as large as everything that can be in it, also what nobody has seen.
func _measure_rooms() -> void:
	rooms.clear()
	for room: Dictionary in _drawing["rooms"]:
		if room.has("box"):
			rooms[str(room["id"])] = rect_of(room["box"])
			continue
		var all := Rect2()
		for id: String in _plan:
			if str(_plan[id]["room"]) != str(room["id"]) or not _plan[id].has("at"):
				continue
			var thing: Dictionary = {"at": _plan[id]["at"], "look": _plan[id]["look"], "name": _plan[id]["name"], "room": _plan[id]["room"]}
			var box: Rect2 = body_of(thing["at"], thing["look"], _ends_of(str(thing["look"])))
			var its: Rect2 = box.merge(_label_rect(thing, box)).grow_individual(46.0, 52.0, 30.0, 34.0)
			all = its if all.size == Vector2.ZERO else all.merge(its)
		rooms[str(room["id"])] = all.intersection(Rect2(24, 74, SIZE.x - 50.0, SIZE.y - 104.0))


static func _ends_of(look: String) -> int:
	return {"switch": 8, "router": 5, "wall": 2}.get(look, 1)


## Where a cable can leave an end: [{"at", "out"}].
func ends_for(end: String) -> Array:
	if bodies.has(end):
		return sides_of(bodies[end])
	if not holes.has(end):
		return []
	var hole: Rect2 = holes[end]
	var id: String = thing_with(end)
	var box: Rect2 = bodies[id]
	var middle: float = hole.get_center().x
	if ONE_CABLE.has(str(things[id]["look"])):
		return [{"at": Vector2(middle, hole.end.y), "out": Vector2.DOWN}, {"at": Vector2(hole.position.x, hole.get_center().y), "out": Vector2.LEFT}, {"at": Vector2(middle, hole.position.y), "out": Vector2.UP}]
	var under: Dictionary = {"at": Vector2(middle, box.end.y), "out": Vector2.DOWN}
	return [under] if _hangs(id) else [under, {"at": Vector2(middle, box.position.y), "out": Vector2.UP}]


## Its cables hang down from the holes, and none goes in over what is printed on it. The usual ones have a way of their own, in the plan of the place.
func _hangs(id: String) -> bool:
	return (_plan.get(id, {}) as Dictionary).has("hangs")


## The way the plan has for a cable between these two, or no points. "by" is where it turns, from the machine to the hole.
func _hung_way(a: String, b: String) -> PackedVector2Array:
	for pair: Array in [[a, b], [b, a]]:
		var its: Dictionary = ((_plan.get(thing_with(str(pair[1])), {}) as Dictionary).get("hangs", {}) as Dictionary).get(pair[1], {})
		if its.is_empty() or str(its["from"]) != str(pair[0]):
			continue
		var by: Array = (its["by"] as Array).map(func(at: Array) -> Vector2: return Vector2(float(at[0]), float(at[1])))
		var from: Array = ends_for(str(pair[0]))
		if from.is_empty():
			return PackedVector2Array()
		from.sort_custom(func(one: Dictionary, other: Dictionary) -> bool: return (one["at"] as Vector2).distance_to(by[0]) < (other["at"] as Vector2).distance_to(by[0]))
		var way := PackedVector2Array([from[0]["at"]])
		way.append_array(PackedVector2Array(by))
		way.append(ends_for(str(pair[1]))[0]["at"])
		return _lines._rounded(way)
	return PackedVector2Array()


## A box as a whole, when it is not said which of its holes.
static func sides_of(box: Rect2) -> Array:
	var middle: Vector2 = box.get_center()
	return [{"at": Vector2(middle.x, box.position.y), "out": Vector2.UP}, {"at": Vector2(middle.x, box.end.y), "out": Vector2.DOWN},
			{"at": Vector2(box.position.x, middle.y), "out": Vector2.LEFT}, {"at": Vector2(box.end.x, middle.y), "out": Vector2.RIGHT}]


func thing_with(end: String) -> String:
	for id: String in things:
		if (things[id]["ends"] as Array).any(func(one: Dictionary) -> bool: return str(one["id"]) == end):
			return id
	return ""


func end_named(end: String) -> Dictionary:
	for one: Dictionary in (things.get(thing_with(end), {}) as Dictionary).get("ends", []):
		if str(one["id"]) == end:
			return one
	return {}


# ---------------------------------------------------------------------------
# The cables' ways

static func key_of(line: Dictionary) -> String:
	var pair: Array = [str(line["a"]), str(line["b"])]
	pair.sort()
	return "|".join(PackedStringArray(pair))


func _route() -> void:
	var wanted: Array = (_drawing["lines"] as Array).filter(func(line: Dictionary) -> bool: return str(line["known"]) == "told")
	var keys: Array = wanted.map(func(line: Dictionary) -> String: return key_of(line))
	for key: String in _ways.keys():
		if not keys.has(key):
			_ways.erase(key)
	_lines = _paper_with_things()
	# Something has been put where a cable went. That cable is drawn anew, round it.
	for id: String in bodies:
		if not is_loose(id) and _stood.get(id, Rect2()) != bodies[id]:
			for key: String in _ways.keys():
				if _is_hit(_ways[key], (bodies[id] as Rect2).grow(3.0)) or _is_hit(_ways[key], (labels[id] as Rect2)):
					_ways.erase(key)
	_stood = bodies.duplicate()
	for id: String in _lends:
		# It has been written where a cable went, because there was no other room.
		for key: String in _ways.keys():
			if _is_hit(_ways[key], _lends[id]):
				_ways.erase(key)
	for key: String in _ways:
		_lines._mark(_ways[key] as PackedVector2Array)
	for line: Dictionary in wanted:
		var hung: PackedVector2Array = _hung_way(str(line["a"]), str(line["b"])) if not _ways.has(key_of(line)) else PackedVector2Array()
		if not hung.is_empty():
			_ways[key_of(line)] = hung
			_lines._mark(hung)
	var fresh: Array = wanted.filter(func(line: Dictionary) -> bool: return not _ways.has(key_of(line)))
	# The short ones first: they have the least choice.
	fresh.sort_custom(func(one: Dictionary, other: Dictionary) -> bool: return _span(one) < _span(other))
	for line: Dictionary in fresh:
		_ways[key_of(line)] = way_between(str(line["a"]), str(line["b"]))


static func _is_hit(way: PackedVector2Array, rect: Rect2) -> bool:
	# Its own ends lie on the edge of what it is put in.
	for i: int in range(1, way.size() - 2):
		var steps: int = maxi(1, ceili(way[i].distance_to(way[i + 1]) / 5.0))
		for s: int in steps + 1:
			if rect.has_point(way[i].lerp(way[i + 1], float(s) / float(steps))):
				return true
	return false


## A paper where nothing goes through a thing or a word.
func _paper_with_things() -> Lines:
	var paper := Lines.new(SIZE)
	paper.keep_clear(Rect2(0, 0, SIZE.x, 66))
	for id: String in _plan:
		var at: Dictionary = _planned_at(id)
		if at.is_empty():
			continue
		var look: String = _plan[id]["look"]
		# What is in his bag has no place yet. When it gets one, the cables there are drawn anew.
		if not bodies.has(id) and _plan[id].has("box"):
			continue
		var box: Rect2 = bodies.get(id, body_of(at, look, _ends_of(look)))
		# Two boxes can have the same place in mind. When one of them has it, the other never comes.
		if not bodies.has(id) and bodies.values().any(func(other: Rect2) -> bool: return other.intersects(box)):
			continue
		paper.keep_clear(box.grow_individual(PLUG + 5.0 if ONE_CABLE.has(look) else 0.0, 0, 0, 12.0 if look == "pc" else 0.0))
		paper.keep_clear(_label_rect({"at": at, "look": look, "name": _plan[id]["name"], "room": _plan[id]["room"]}, box))
		if look in ["router", "switch"] and not _hangs(id):
			paper.keep_clear(aside_of(box))
	for id: String in _lends:
		paper.keep_clear(_lends[id])
	for line: Dictionary in _drawing["lines"]:
		if str(line["known"]) == "wall" and holes.has(str(line["a"])) and holes.has(str(line["b"])):
			paper._mark(_hidden_way(line))
			if _is_yard(line):
				paper.keep_clear(_yard_name_at(line))
	for room: Dictionary in _drawing["rooms"]:
		if room.has("stone"):
			# Nobody draws a cable through half a metre of concrete, unless it is what somebody has asked for.
			var stone: Rect2 = rect_of(room["stone"])
			for i: int in 5:
				var x: float = stone.position.x + stone.size.x * (0.1 + 0.2 * float(i))
				paper.beside_wall(Vector2(x, stone.position.y), Vector2(x, stone.end.y))
	for id: String in rooms:
		var walls: Rect2 = rooms[id]
		paper.keep_clear(Rect2(walls.position.x + 10.0, walls.position.y + 2.0, Pen.width_of(_room_name(id), SMALL, "pen") + 8.0, 30.0))
		var corners: Array[Vector2] = [walls.position, Vector2(walls.end.x, walls.position.y), walls.end, Vector2(walls.position.x, walls.end.y)]
		for i: int in 4:
			paper.beside_wall(corners[i], corners[(i + 1) % 4])
	return paper


func _room_name(id: String) -> String:
	for room: Dictionary in _drawing["rooms"]:
		if str(room["id"]) == id:
			return str(room["name"])
	return ""


## Beside a box with holes there is room for one short word about it.
static func aside_of(box: Rect2) -> Rect2:
	# A switch is low, and has its name there.
	return Rect2(box.end.x + 12.0, box.position.y + (32.0 if box.size.y < 80.0 else 2.0), 160.0, 46.0)


# ---------------------------------------------------------------------------
# What a router lends out

## "Lends .100–.250" once he has read it, and "" before that. Only the last number counts on a drawing of one network.
func lends_text(thing: Dictionary) -> String:
	var lends: Dictionary = thing.get("lends", {})
	if not bool(lends.get("known", false)):
		return ""
	var range_text: String = str(lends.get("text", "")).strip_edges()
	if range_text.to_lower().begins_with("lends "):
		range_text = range_text.substr(6)
	if range_text == "":
		return _word("lends_none")
	range_text = range_text.replace(" to ", "–")
	var address := RegEx.create_from_string("\\d+\\.\\d+\\.\\d+(\\.\\d+)")
	return _word("lends").format({"range": address.sub(range_text, "$1", true)})


## Where it is written, or an empty rectangle.
func lends_at(id: String) -> Rect2:
	return _lends.get(id, Rect2())


## It keeps its place for as long as the box does and nothing else has been drawn there.
func _place_lends() -> void:
	var before: Dictionary = _lends.duplicate()
	var was: Dictionary = _lent_as.duplicate()
	_lends.clear()
	_lent_as.clear()
	for id: String in things:
		var text: String = lends_text(things[id])
		if text == "" or is_loose(id) or bool((things[id] as Dictionary).get("gone", false)):
			continue
		var room: Vector2 = Vector2(Pen.width_of(text, SMALL, "pen") + 8.0, 30.0)
		var now: Array = [bodies[id], text]
		if was.get(id, []) == now and not _taken().any(func(one: Rect2) -> bool: return one.intersects(before[id])):
			_lends[id] = before[id]
		else:
			_lends[id] = free_beside(id, room)
		_lent_as[id] = now


## Room for a few more words close to a box: over its name first, where nothing else is drawn. A cable is only written over
## when there is no other place, and is then drawn anew round it.
func free_beside(id: String, room: Vector2) -> Rect2:
	var box: Rect2 = bodies[id]
	var label: Rect2 = labels[id]
	var top: float = minf(box.position.y, label.position.y)
	var its_room: Rect2 = (rooms.get(str(things[id]["room"]), Rect2(Vector2.ZERO, SIZE)) as Rect2).grow(-4.0)
	var places: Array[Vector2] = []
	for up: float in [room.y + 1.0, room.y * 2.0 + 3.0]:
		for x: float in [box.end.x - room.x, box.position.x, box.get_center().x - room.x * 0.5]:
			places.append(Vector2(x, top - up))
	places.append_array([Vector2(label.end.x + 14.0, label.position.y), Vector2(box.end.x + 12.0, box.end.y - room.y), Vector2(box.position.x - room.x - 14.0, box.get_center().y - room.y * 0.5),
			Vector2(box.end.x - room.x, box.end.y + 46.0), Vector2(box.position.x, box.end.y + 46.0)])
	var taken: Array[Rect2] = _taken()
	var best := Rect2(places[0], room)
	var least: float = INF
	for at: Vector2 in places:
		var its := Rect2(at, room)
		var cost: float = 0.0 if its_room.encloses(its) else 4000.0 + (its.get_area() - its.intersection(its_room).get_area()) * 10.0
		for one: Rect2 in taken:
			cost += its.intersection(one).get_area() * 10.0
		for key: String in _ways:
			if _is_hit(_ways[key], its):
				cost += 900.0
		if cost < least:
			least = cost
			best = its
	return best


## What is drawn or written already, and what has its place on the paper before anybody has seen it.
func _taken() -> Array[Rect2]:
	var out: Array[Rect2] = []
	for id: String in bodies:
		var look: String = things[id]["look"]
		out.append((bodies[id] as Rect2).grow_individual(PLUG + 5.0 if ONE_CABLE.has(look) else 3.0, 24.0 if look == "printer" else 3.0, 3.0, 12.0))
		out.append(labels[id])
		if look in ["router", "switch"]:
			out.append(aside_of(bodies[id]))
		if bool((things[id] as Dictionary).get("air", false)):
			out.append(Rect2((bodies[id] as Rect2).end.x - 60.0, (bodies[id] as Rect2).position.y - 50.0, 62.0, 50.0))
	for id: String in _plan:
		if bodies.has(id) or _plan[id].has("box") or _planned_at(id).is_empty():
			continue
		var its: Rect2 = body_of(_planned_at(id), str(_plan[id]["look"]), _ends_of(str(_plan[id]["look"])))
		if bodies.values().any(func(other: Rect2) -> bool: return other.intersects(its)):
			continue
		out.append(its)
		out.append(_label_rect({"at": _planned_at(id), "look": _plan[id]["look"], "name": _plan[id]["name"], "room": _plan[id]["room"]}, its))
	for id: String in rooms:
		var walls: Rect2 = rooms[id]
		out.append(Rect2(walls.position.x + 8.0, walls.position.y + 2.0, Pen.width_of(_room_name(id), SMALL, "pen") + 14.0, 31.0))
	for room: Dictionary in _drawing["rooms"]:
		if room.has("stone"):
			out.append(rect_of(room["stone"]))
	for line: Dictionary in _drawing["lines"]:
		if str(line["known"]) == "wall" and holes.has(str(line["a"])) and holes.has(str(line["b"])):
			var way: PackedVector2Array = _hidden_way(line)
			for i: int in way.size() - 1:
				out.append(Rect2(way[i], Vector2.ZERO).expand(way[i + 1]).grow(3.0))
			if _is_yard(line):
				out.append(_yard_name_at(line))
	for id: String in _lends:
		out.append(_lends[id])
	return out


## The way of a cable that is only suggested, from any of these ends to any of those. It goes round everything that is written, as the
## real one will. What is on the paper keeps its way.
func wish_way(from: Array, to: Array) -> PackedVector2Array:
	var way: PackedVector2Array = _lines.join(from, to, false)
	if way.size() < 2:
		way = _lines.join(from, to, false, FAR_OUT)
	return way if way.size() >= 2 else PackedVector2Array([from[0]["at"], to[0]["at"]])


func _span(line: Dictionary) -> float:
	return (holes.get(str(line["a"]), Rect2()) as Rect2).get_center().distance_to((holes.get(str(line["b"]), Rect2()) as Rect2).get_center())


## The points of a cable from one end to the other. When there is no way round, it goes straight.
func way_between(a: String, b: String) -> PackedVector2Array:
	var from: Array = ends_for(a)
	var to: Array = ends_for(b)
	if from.is_empty() or to.is_empty():
		return PackedVector2Array()
	var way: PackedVector2Array = _lines.join(from, to)
	if way.size() < 2:
		way = _lines.join(from, to, true, FAR_OUT)
	return way if way.size() >= 2 else PackedVector2Array([from[0]["at"], to[0]["at"]])


## The way a drawn cable takes, or no points.
func way_of(a: String, b: String) -> PackedVector2Array:
	return _ways.get(key_of({"a": a, "b": b}), PackedVector2Array())


# ---------------------------------------------------------------------------
# The marks

func _title(text: String, x: float) -> PencilMark:
	var mark := PencilMark.new("title:" + text)
	var wide: float = Pen.width_of(text, 38, "pen")
	mark.words(text, Vector2(x + 34.0, 50), 38)
	mark.stroke(PackedVector2Array([Vector2(x + 30.0, 62), Vector2(x + 48.0 + wide, 59)]), 2.6, 3)
	return mark


## When everything works the drawing is finished. The date is written on it with the pen, and a line under it.
func _signed(sheet: Rect2, title: String = "") -> PencilMark:
	var mark := PencilMark.new("signed:%d" % int(sheet.position.x))
	var text: String = _word("signed").format({"date": signed})
	var small: bool = sheet.size.x < SIZE.x
	var tall: int = SMALL if small else 34
	var wide: float = Pen.width_of(text, tall, "pen")
	if small and wide > sheet.size.x - 34.0 - Pen.width_of(title, 38, "pen") - 52.0:
		# Beside the name on a narrow sheet there is no room for the weekday.
		text = _word("signed").format({"date": signed.get_slice(" ", 1) + " " + signed.get_slice(" ", 2)})
		wide = Pen.width_of(text, tall, "pen")
	var x: float = sheet.end.x - wide - 24.0 if small else 34.0 + Pen.width_of(str(_drawing["title"]), 38, "pen") + 74.0
	mark.words(text, Vector2(x, 50), tall, BALLPOINT)
	mark.stroke(PackedVector2Array([Vector2(x - 4.0, 63), Vector2(x + wide * 0.55, 60), Vector2(x + wide + 12.0, 61)]), 2.6, 12, BALLPOINT)
	return mark


## What is written on the papers without belonging to a thing.
func words_beside() -> Array:
	var out: Array = []
	for mark: PencilMark in _last:
		if mark.key.get_slice(":", 0) in ["note", "here", "alone", "signed"]:
			out.append_array(mark.written())
	return out


func _is_mended(room_id: String) -> bool:
	return (_drawing["lines"] as Array).any(func(line: Dictionary) -> bool: return bool(line.get("alone", false)) and str(things[thing_with(str(line["a"]))]["room"]) == room_id)


## Written last of all, when the cables he has moved have got their ticks.
func _mended(room: Dictionary) -> PencilMark:
	var box: Rect2 = rooms[str(room["id"])]
	var mark := PencilMark.new("alone:" + str(room["id"]))
	mark.words(_word("alone"), Vector2(box.end.x - Pen.width_of(_word("alone"), SMALL, "pen") - 14.0, box.position.y + 28.0), SMALL, BALLPOINT)
	return mark


## The box he has taken away, crossed out from corner to corner.
func _gone(id: String) -> PencilMark:
	var mark := PencilMark.new("gone:" + id)
	for way: PackedVector2Array in cross_over(bodies[id]):
		mark.stroke(way, 3.4, hash(mark.key) + int(way[0].x), GRAPHITE)
	return mark


## The two strokes that take a box away.
static func cross_over(box: Rect2) -> Array[PackedVector2Array]:
	return [PackedVector2Array([box.position + Vector2(-9, -6), box.end + Vector2(10, 8)]), PackedVector2Array([Vector2(box.end.x + 8.0, box.position.y - 8.0), Vector2(box.position.x - 10.0, box.end.y + 7.0)])]


## The paper this room is drawn on, when it has one of its own. Otherwise all of it.
func sheet_of(room_id: String) -> Rect2:
	for room: Dictionary in _drawing["rooms"]:
		if str(room["id"]) == room_id and room.has("sheet"):
			return rect_of(room["sheet"])
	return Rect2(Vector2.ZERO, SIZE)


## What stands over a paper of its own: whose it is, whether Zeb is there, and that he has mended it himself. Before he has been there it
## holds what the customer has said.
func _headed(room: Dictionary) -> Array[PencilMark]:
	var id: String = room["id"]
	var sheet: Rect2 = rect_of(room["sheet"])
	var out: Array[PencilMark] = [_title(str(room["title"]), sheet.position.x)]
	var box: Rect2 = rooms[id]
	if signed == "" and eyes.has(id) and str(eyes[id]) != ZebSame.ZEB:
		# Somebody else is in this house, and Zeb has him on another phone.
		var other := PencilMark.new("here:" + id)
		var called: String = _word("eyes_" + str(eyes[id]))
		other.words(called, Vector2(sheet.end.x - Pen.width_of(called, TEXT, "pen") - 26.0, 50), TEXT, BALLPOINT)
		out.append(other)
	if zeb_at == id and signed == "":
		var here := PencilMark.new("here:" + id)
		var wide: float = Pen.width_of(_word("here"), TEXT, "pen")
		here.words(_word("here"), Vector2(sheet.end.x - wide - 26.0, 50), TEXT, BALLPOINT)
		here.stroke(PackedVector2Array([Vector2(sheet.end.x - wide - 40.0, 34), Vector2(sheet.end.x - wide - 46.0, 60), Vector2(sheet.end.x - wide - 40.0, 76)]), 2.4, 4, BALLPOINT)
		here.stroke(PackedVector2Array([Vector2(sheet.end.x - wide - 52.0, 67), Vector2(sheet.end.x - wide - 40.0, 77), Vector2(sheet.end.x - wide - 32.0, 65)]), 2.4, 5, BALLPOINT)
		out.append(here)
	if things.values().any(func(thing: Dictionary) -> bool: return str(thing["room"]) == id):
		return out
	var y: float = box.position.y + 80.0
	for said: String in notes.get(id, []):
		var note := PencilMark.new("note:%s:%s" % [id, said])
		for line: String in Pen.broken(said, SMALL, box.size.x - 60.0, "pen"):
			note.words(line, Vector2(box.position.x + 28.0, y), SMALL, GRAPHITE)
			y += ROW + 2.0
		y += 20.0
		out.append(note)
	return out


func _room(room: Dictionary) -> PencilMark:
	var id: String = room["id"]
	var box: Rect2 = rooms[id]
	var mark := PencilMark.new("room:" + id)
	var line_seed: int = hash(id)
	var gap: float = box.size.x * 0.62
	mark.stroke(PackedVector2Array([Vector2(box.position.x + gap + 84.0, box.end.y), box.end]), 2.0, line_seed, WALL_INK)
	mark.stroke(PackedVector2Array([box.end, Vector2(box.end.x, box.position.y)]), 2.0, line_seed + 1, WALL_INK)
	mark.stroke(PackedVector2Array([Vector2(box.end.x, box.position.y), box.position]), 2.0, line_seed + 2, WALL_INK)
	mark.stroke(PackedVector2Array([box.position, Vector2(box.position.x, box.end.y)]), 2.0, line_seed + 3, WALL_INK)
	mark.stroke(PackedVector2Array([Vector2(box.position.x, box.end.y), Vector2(box.position.x + gap, box.end.y)]), 2.0, line_seed + 4, WALL_INK)
	mark.words(str(room["name"]), box.position + Vector2(13, 27), SMALL, WALL_INK)
	return mark


func _body(id: String) -> PencilMark:
	var thing: Dictionary = things[id]
	var box: Rect2 = bodies[id]
	# The fibre box and the sockets are there before anything else is.
	var to_come: bool = on_paper and not str(thing["look"]) in ["box", "wall"] and not bool(thing.get("there", false))
	# What Zeb has thought of himself he has drawn himself.
	var ink: Color = BALLPOINT if bool(thing.get("his", false)) else GRAPHITE
	var mark := PencilMark.new("thing:%s:%s%s" % [id, thing["room"], ":to_come" if to_come else ""])
	var its: int = hash(id)
	sketch(mark, str(thing["look"]), box, its, ink, to_come)
	if str(thing["look"]) == "phone" or bool(thing.get("air", false)):
		_waves(mark, box, str(thing["look"]) == "phone", ink)
	if _is_over(thing):
		mark.words(written_name(thing), Vector2((labels[id] as Rect2).position.x, (labels[id] as Rect2).position.y + 24.0), TEXT, ink)
	else:
		var lines: PackedStringArray = _name_lines(thing)
		for i: int in lines.size():
			mark.words(lines[i], (labels[id] as Rect2).position + Vector2(0, 23.0 + ROW * float(i)), TEXT, ink)
	return mark


## What goes through the air, as one draws it: three bows, from an antenna or towards a phone.
static func _waves(mark: PencilMark, box: Rect2, is_phone: bool, ink: Color) -> void:
	var from: Vector2 = box.position + (Vector2(box.size.x * 0.5, 0) if is_phone else Vector2(box.size.x - 26.0, -20))
	if not is_phone:
		mark.stroke(PackedVector2Array([box.position + Vector2(box.size.x - 30.0, 0), from]), 2.4, 41, ink)
	for i: int in 3:
		var bow := PackedVector2Array()
		for step: int in 7:
			bow.append(from + Vector2.UP.rotated(-0.7 + 1.4 * float(step) / 6.0) * (9.0 + 7.0 * float(i)))
		mark.stroke(bow, 1.8, 50 + i, ink)


## The thing itself, without holes and words.
static func sketch(mark: PencilMark, look: String, box: Rect2, its: int, ink: Color = GRAPHITE, dashed: bool = false) -> void:
	var a: Vector2 = box.position
	mark.box(box, 3.0, its, ink, dashed)
	match look:
		"box":
			for i: int in 3:
				mark.ring(a + Vector2(24.0 + 19.0 * float(i), 25.0 + float(i % 2)), Vector2(4, 4), 2.0, its + 40 + i, ink)
		"router":
			var x: float = box.size.x - 9.0 - PITCH * 4.0 - 5.0
			mark.stroke(PackedVector2Array([a + Vector2(x, box.size.y - 3.0), a + Vector2(x + 1.0, 6)]), 1.8, its + 7, ink)
		"wall":
			mark.box(box.grow(5.0), 1.5, its + 50, ink)
		"pc":
			mark.box(box.grow(-7.0), 1.5, its + 5, ink)
			var middle: float = box.get_center().x
			mark.stroke(PackedVector2Array([Vector2(middle - 5.0, box.end.y), Vector2(middle - 6.0, box.end.y + 9.0)]), 1.8, its + 6, ink)
			mark.stroke(PackedVector2Array([Vector2(middle + 5.0, box.end.y), Vector2(middle + 6.0, box.end.y + 9.0)]), 1.8, its + 7, ink)
			mark.stroke(PackedVector2Array([Vector2(middle - 21.0, box.end.y + 10.0), Vector2(middle + 22.0, box.end.y + 9.0)]), 2.2, its + 8, ink)
		"card":
			mark.box(Rect2(a + Vector2(8, 8), Vector2(box.size.x - 16.0, 17)), 1.8, its + 5, ink)
			for i: int in 9:
				@warning_ignore("integer_division")
				mark.ring(a + Vector2(14.0 + 13.0 * float(i % 3), 38.0 + 11.0 * float(i / 3)), Vector2(1.9, 1.9), 2.0, its + 60 + i, ink)
		"printer":
			# A sheet stands up out of it, and one lies in front.
			mark.stroke(PackedVector2Array([a + Vector2(16, 0), a + Vector2(20, -20), a + Vector2(box.size.x - 14.0, -21), a + Vector2(box.size.x - 17.0, 0)]), 1.8, its + 5, ink)
			mark.stroke(PackedVector2Array([a + Vector2(9, box.size.y * 0.55), a + Vector2(box.size.x - 9.0, box.size.y * 0.53)]), 1.8, its + 6, ink)
			mark.stroke(PackedVector2Array([a + Vector2(18, box.size.y * 0.55), a + Vector2(13, box.size.y - 7.0), a + Vector2(box.size.x - 13.0, box.size.y - 8.0), a + Vector2(box.size.x - 19.0, box.size.y * 0.54)]), 1.5, its + 7, ink)
		"phone":
			mark.box(Rect2(a + Vector2(7, 9), Vector2(box.size.x - 14.0, 20)), 1.8, its + 5, ink)
			for i: int in 9:
				@warning_ignore("integer_division")
				mark.ring(a + Vector2(11.0 + 9.0 * float(i % 3), 38.0 + 8.0 * float(i / 3)), Vector2(1.6, 1.6), 1.8, its + 60 + i, ink)
		"camera":
			mark.ring(box.get_center() + Vector2(-4, 0), Vector2(11, 11), 2.0, its + 5, ink)
			mark.ring(box.get_center() + Vector2(-4, 0), Vector2(4, 4), 1.6, its + 6, ink)
			mark.stroke(PackedVector2Array([Vector2(box.end.x - 14.0, a.y), Vector2(box.end.x - 6.0, a.y - 14.0), Vector2(box.end.x + 10.0, a.y - 13.0)]), 2.0, its + 7, ink)


## What is printed by the holes, once it can be read.
func _printed(id: String) -> PencilMark:
	var thing: Dictionary = things[id]
	if str(thing["look"]) != "router" or is_loose(id) or number_of(str((thing["ends"] as Array)[1]["name"])) == "":
		return null
	var box: Rect2 = bodies[id]
	var mark := PencilMark.new("printed:" + id)
	mark.words(_word("internet"), box.position + Vector2(9, 28), SMALL)
	mark.words(_word("lan"), Vector2((holes[str(thing["ends"][1]["id"])] as Rect2).position.x + 1.0, box.position.y + 28.0), SMALL)
	return mark


## The number on a socket, or "" for one that has a name and no number.
static func number_of(name: String) -> String:
	# "LAN 2", "port 4" and "the socket marked 1 in the vault". A name such as "tallnet r3" is not a number.
	for word: String in name.split(" "):
		if word.is_valid_int():
			return word
	return ""


## Every hole: light until somebody has looked at it, and then as it is.
func _holes_of(id: String) -> Array[PencilMark]:
	var out: Array[PencilMark] = []
	var thing: Dictionary = things[id]
	var alone: bool = ONE_CABLE.has(str(thing["look"]))
	if is_loose(id):
		return out
	for end: Dictionary in thing["ends"]:
		var end_id: String = end["id"]
		var rect: Rect2 = holes[end_id]
		var known: bool = bool(end["known"])
		var its: int = hash(end_id)
		var number: String = "" if alone else number_of(str(end["name"]))
		var frame := PencilMark.new("hole:%s:%s" % [end_id, known])
		var ink: Color = GRAPHITE if known else FAINT
		frame.box(rect, 2.4 if known else 1.8, its, ink)
		if number != "":
			frame.words(number, rect.get_center() + Vector2(-Pen.width_of(number, SMALL, "pen") * 0.5, 10.0), SMALL, ink)
		elif not known and not alone:
			frame.words("?", rect.get_center() + Vector2(-6.0, 10.0), SMALL, ink)
		out.append(frame)
		if known and str(end["to"]) == "" and not on_paper:
			out.append(_empty(end_id, rect, alone))
		if not known and alone:
			var ask := PencilMark.new("ask:" + end_id)
			ask.stroke(PackedVector2Array([Vector2(rect.get_center().x, rect.end.y), Vector2(rect.get_center().x - 1.0, rect.end.y + 13.0)]), 1.8, its + 3)
			ask.words("?", Vector2(rect.get_center().x - 6.0, rect.end.y + 38.0), 29)
			out.append(ask)
		if str(end["lamp"]) != "":
			out.append(_lamp(end_id, str(end["lamp"]) == "on", rect, alone))
	return out


## Nothing goes in here: the short stroke one draws for "nothing", under it.
func _empty(end_id: String, rect: Rect2, alone: bool) -> PencilMark:
	var mark := PencilMark.new("empty:" + end_id)
	var its: int = hash(end_id) + 9
	var x: float = rect.get_center().x
	var y: float = rect.end.y + (6.0 if alone else 12.0)
	mark.stroke(PackedVector2Array([Vector2(x, y - 5.0), Vector2(x + 0.5, y + 5.0)]), 1.8, its)
	mark.stroke(PackedVector2Array([Vector2(x - 8.0, y + 6.0), Vector2(x + 8.0, y + 5.0)]), 2.2, its + 1)
	return mark


## Lit: small rays round it. Dark: only the ring, with a stroke through it.
func _lamp(end_id: String, lit: bool, rect: Rect2, alone: bool) -> PencilMark:
	var mark := PencilMark.new("lamp:%s:%s" % [end_id, lit])
	var middle: Vector2 = Vector2(rect.get_center().x, rect.position.y - (9.0 if alone else 11.0))
	var its: int = hash(end_id) + 21
	mark.ring(middle, Vector2(3.6, 3.6), 1.7, its)
	if lit:
		for i: int in 4:
			var way: Vector2 = Vector2.UP.rotated(-0.9 + 0.6 * float(i))
			mark.stroke(PackedVector2Array([middle + way * 6.0, middle + way * 10.5]), 1.5, its + i)
	else:
		mark.stroke(PackedVector2Array([middle + Vector2(-5, 4), middle + Vector2(5, -4)]), 1.5, its)
	return mark


func _line(line: Dictionary) -> PencilMark:
	var a: String = line["a"]
	var b: String = line["b"]
	if str(line["known"]) == "wall":
		# Inside the wall nobody sees which way it goes: a light, broken line.
		if not holes.has(a) or not holes.has(b):
			return null
		var hidden := PencilMark.new("wall:" + key_of(line))
		hidden.stroke(_hidden_way(line), 2.4, hash(a), WALL_INK, 0.8, true)
		return hidden
	if str(line["known"]) != "told":
		return null
	var way: PackedVector2Array = _ways.get(key_of(line), PackedVector2Array())
	if way.size() < 2:
		return null
	var mark := PencilMark.new("line:" + key_of(line))
	mark.stroke(_with_hops(way, key_of(line)), 3.2, hash(mark.key), BALLPOINT if bool(line.get("idea", false)) else GRAPHITE, 0.8)
	for end: String in [a, b]:
		if _hangs(thing_with(end)):
			# The plug sits in the hole, so that nobody has to guess which of them it is.
			var hole: Rect2 = holes[end]
			var x: float = hole.get_center().x
			mark.stroke(PackedVector2Array([Vector2(x, (bodies[thing_with(end)] as Rect2).end.y), Vector2(x, hole.end.y)]), 3.2, hash(end), GRAPHITE, 0.4)
			mark.stroke(PackedVector2Array([Vector2(x - 7.0, hole.end.y), Vector2(x + 7.0, hole.end.y)]), 7.0, hash(end) + 1, GRAPHITE, 0.4)
	return mark


## Where two cables cross, one of them goes over the other in a small bow, so that nobody takes a crossing for a joint. The line is never broken.
## It is the one that goes straight there, because a bow is easiest to see on a straight line. Else it is the one that was drawn last.
func _with_hops(way: PackedVector2Array, key: String) -> PackedVector2Array:
	var crossings: Array[Vector2] = []
	var is_later: bool = true
	for other: String in _ways:
		if other == key:
			is_later = false
			continue
		var its: PackedVector2Array = _ways[other]
		for i: int in way.size() - 1:
			for j: int in its.size() - 1:
				var at: Variant = Geometry2D.segment_intersects_segment(way[i], way[i + 1], its[j], its[j + 1])
				if at == null:
					continue
				var more: float = _turn(way, i, at as Vector2) - _turn(its, j, at as Vector2)
				if more > 0.12 or (more > -0.12 and not is_later):
					continue
				# By the holes everything lies close anyway.
				if minf((at as Vector2).distance_to(way[0]), (at as Vector2).distance_to(way[-1])) > HOP * 2.0:
					crossings.append(at as Vector2)
	if crossings.is_empty():
		return way
	var out := PackedVector2Array([way[0]])
	var last: Vector2 = way[0]
	var from: Vector2 = way[0]
	var is_over: bool = false
	for i: int in way.size() - 1:
		var steps: int = maxi(1, ceili(way[i].distance_to(way[i + 1]) / 2.0))
		for s: int in range(1, steps + 1):
			var at: Vector2 = way[i].lerp(way[i + 1], float(s) / float(steps))
			var is_near: bool = crossings.any(func(one: Vector2) -> bool: return one.distance_to(at) < HOP)
			if is_near and not is_over:
				from = last
			elif is_over and not is_near:
				# It leaves the line where the bow begins and is back on it where the bow ends, also when the line turns in between.
				out.append_array(_bow(from, at))
			if not is_near and s == steps:
				out.append(at)
			is_over = is_near
			last = at
	if is_over:
		out.append(last)
	return out


## Half a ring from one point to the other. Up, or to the right on a line that goes steeply down, unless something stands there.
func _bow(from: Vector2, to: Vector2) -> PackedVector2Array:
	var side: Vector2 = (to - from).orthogonal().normalized()
	if side.y > 0.5 or (side.y > -0.5 and side.x < 0.0):
		side = -side
	var bow: PackedVector2Array = _half_ring(from, to, side)
	var other: PackedVector2Array = _half_ring(from, to, -side)
	return other if _is_in_the_way(bow) and not _is_in_the_way(other) else bow


static func _half_ring(from: Vector2, to: Vector2, side: Vector2) -> PackedVector2Array:
	var middle: Vector2 = (from + to) * 0.5
	var out := PackedVector2Array()
	for i: int in 13:
		var angle: float = PI * float(i) / 12.0
		out.append(middle + (from - middle) * cos(angle) + side * HOP * sin(angle))
	return out


func _is_in_the_way(bow: PackedVector2Array) -> bool:
	for rects: Dictionary in [bodies, labels]:
		for id: String in rects:
			if _is_hit(bow, rects[id] as Rect2):
				return true
	return false


## How much a cable turns near this place, which lies on the piece of it after point `number`.
static func _turn(way: PackedVector2Array, number: int, at: Vector2) -> float:
	var back: PackedVector2Array = way.slice(0, number + 1)
	back.reverse()
	return absf((at - _along(at, back)).angle_to(_along(at, way.slice(number + 1)) - at))


## Where one is a little further on.
static func _along(at: Vector2, points: PackedVector2Array) -> Vector2:
	var left: float = AROUND
	for point: Vector2 in points:
		if at.distance_to(point) >= left:
			return at.move_toward(point, left)
		left -= at.distance_to(point)
		at = point
	return at


## Two houses with a paper each and a socket in the wall of each: the cable between them lies in the ground, and everybody has known about it from the
## start. So it is on the drawing before anybody has asked where the sockets lead.
func _with_yard(drawing: Dictionary) -> Dictionary:
	if (drawing["lines"] as Array).any(func(line: Dictionary) -> bool: return str(line["known"]) == "wall"):
		return drawing
	var houses: Array = (drawing["rooms"] as Array).filter(func(room: Dictionary) -> bool: return room.has("sheet")).map(func(room: Dictionary) -> String: return str(room["id"]))
	var sockets: Array = (drawing["things"] as Array).filter(func(thing: Dictionary) -> bool: return str(thing["look"]) == "wall" and houses.has(str(thing["room"])) and (thing["ends"] as Array).size() == 1)
	if sockets.size() != 2 or str(sockets[0]["room"]) == str(sockets[1]["room"]):
		return drawing
	var out: Dictionary = drawing.duplicate()
	out["lines"] = (drawing["lines"] as Array) + [{"a": sockets[0]["ends"][0]["id"], "b": sockets[1]["ends"][0]["id"], "known": "wall", "planned": false, "alone": false}]
	return out


## From one paper to the other, and not inside a wall.
func _is_yard(line: Dictionary) -> bool:
	return str(line["known"]) == "wall" and sheet_of(str(things[thing_with(str(line["a"]))]["room"])) != sheet_of(str(things[thing_with(str(line["b"]))]["room"]))


func _yard_name(line: Dictionary) -> PencilMark:
	var mark := PencilMark.new("note:yard:" + key_of(line))
	mark.words(_word("yard"), _yard_name_at(line).position + Vector2(0, 21), SMALL, WALL_INK)
	return mark


## Right of where it comes up on the second paper.
func _yard_name_at(line: Dictionary) -> Rect2:
	var way: PackedVector2Array = _hidden_way(line)
	return Rect2(way[-1].x + 14.0, way[1].y - 15.0, Pen.width_of(_word("yard"), SMALL, "pen"), 28.0)


## Inside a wall, over the sockets. Under the yard, below them.
func _hidden_way(line: Dictionary) -> PackedVector2Array:
	var a: String = line["a"]
	var from: Rect2 = holes[a]
	var to: Rect2 = holes[str(line["b"])]
	if from.position.x > to.position.x:
		var other: Rect2 = from
		from = to
		to = other
	if _is_yard(line):
		var low: float = 0.0
		for end: String in [a, str(line["b"])]:
			low = maxf(low, (bodies[thing_with(end)] as Rect2).end.y)
		return PackedVector2Array([Vector2(from.get_center().x, low + 5.0), Vector2(from.get_center().x + 10.0, low + 40.0), Vector2(to.get_center().x - 10.0, low + 40.0), Vector2(to.get_center().x, low + 5.0)])
	var number: float = float((things[thing_with(a)]["ends"] as Array).find_custom(func(end: Dictionary) -> bool: return str(end["id"]) == a))
	var deep: float = 24.0
	if (_drawing["rooms"] as Array).any(func(room: Dictionary) -> bool: return room.has("stone")):
		deep = 30.0
		# Through the thick wall the longer one goes over the shorter one, so that it is seen at once which goes where.
		number = clampf((to.get_center().x - from.get_center().x - 160.0) / 50.0, 0.0, 3.0)
	var up: float = minf(from.position.y, to.position.y) - deep - 12.0 * number
	return PackedVector2Array([Vector2(from.get_center().x, from.position.y - 4.0), Vector2(from.get_center().x + 10.0, up), Vector2(to.get_center().x - 10.0, up), Vector2(to.get_center().x, to.position.y - 4.0)])


## A wall one does not make a hole in: strokes across it, as in every drawing of a house.
func _stone(id: String, box: Rect2) -> PencilMark:
	var mark := PencilMark.new("stone:" + id)
	var its: int = hash(id) + 300
	var y: float = box.position.y + 30.0
	while y < box.end.y + 20.0:
		var low := Vector2(box.position.x + 5.0, minf(y, box.end.y - 2.0))
		var high := Vector2(box.end.x - 5.0, maxf(y - 38.0, box.position.y + 3.0))
		mark.stroke(PackedVector2Array([low, high]), 1.3, its + int(y), Color(WALL_INK, 0.62))
		y += 27.0
	return mark


## What comes along lies beside the rooms until somebody has said where it goes.
func _waits(id: String) -> PencilMark:
	var mark := PencilMark.new("waits:" + id)
	mark.words(_word("waits"), (labels[id] as Rect2).position + Vector2(0, 23.0 + ROW), SMALL, WALL_INK)
	return mark


## Zeb has put this one in as it was drawn: a short tick with his ballpoint, on the straightest bit of the line.
func _tick(line: Dictionary) -> PencilMark:
	var way: PackedVector2Array = _ways.get(key_of(line), PackedVector2Array())
	if way.size() < 2:
		return null
	var at: Vector2 = way[0].lerp(way[1], 0.5)
	var longest: float = 0.0
	for i: int in way.size() - 1:
		var far: float = way[i].distance_to(way[i + 1])
		if far > longest:
			longest = far
			at = way[i].lerp(way[i + 1], 0.5)
	var mark := PencilMark.new("tick:" + key_of(line))
	mark.stroke(PackedVector2Array([at + Vector2(-8, -3), at + Vector2(-2, 6), at + Vector2(12, -14)]), 3.4, hash(mark.key), BALLPOINT, 0.6)
	return mark


## The told cable near this place on the paper: its two ends, or nothing.
func cable_at(at: Vector2, near: float = 11.0) -> Array:
	var best: Array = []
	for key: String in _ways:
		var way: PackedVector2Array = _ways[key]
		for i: int in way.size() - 1:
			var far: float = Geometry2D.get_closest_point_to_segment(at, way[i], way[i + 1]).distance_to(at)
			if far < near:
				near = far
				best = Array(key.split("|"))
	return best


## Where the address of a thing stands: beside a name that is over it, and under one that is not.
func address_spot(id: String) -> Vector2:
	if not _is_over(things[id]):
		return _under_name(id)
	var label: Rect2 = labels[id]
	return label.position + Vector2(Pen.width_of(written_name(things[id]), TEXT, "pen") + 16.0, 24.0)


## Where the first line under a name is.
func _under_name(id: String) -> Vector2:
	return (labels[id] as Rect2).position + Vector2(0, 23.0 + ROW * float(_name_lines(things[id]).size()))


## The first line that is free beside a thing: there a suggestion about it is written.
func free_line(id: String) -> Vector2:
	var tried: int = mini(3, (_drawing["tried"] as Array).filter(func(one: Dictionary) -> bool: return str(one["from"]) == id).size())
	return _under_name(id) + Vector2(0, ROW * float(tried + (1 if bool(things[id]["address"]["known"]) else 0)))


func address_at(id: String) -> Vector2:
	return _under_name(id)


## Every cable on the paper, in short pieces: what is laid on it should cover as little as it can of them.
func cable_pieces() -> Array[Rect2]:
	var out: Array[Rect2] = []
	for key: String in _ways:
		var way: PackedVector2Array = _ways[key]
		for i: int in way.size() - 1:
			var steps: int = maxi(1, ceili(way[i].distance_to(way[i + 1]) / 36.0))
			for s: int in steps:
				out.append(Rect2(way[i].lerp(way[i + 1], (float(s) + 0.5) / float(steps)) - Vector2(18, 18), Vector2(36, 36)))
	return out


## The lines under a name: its address, and what it gets hold of and what not.
func _beside(id: String) -> Array[PencilMark]:
	var out: Array[PencilMark] = []
	var thing: Dictionary = things[id]
	var at: Vector2 = address_spot(id)
	var alone: Array = (thing["ends"] as Array).filter(func(end: Dictionary) -> bool: return bool(end.get("own", false))).map(func(end: Dictionary) -> String: return str(end["name"]))
	if not alone.is_empty():
		# Beside the box, where one looks for what is special about it.
		var own := PencilMark.new("own:%s:%s" % [id, "".join(PackedStringArray(alone))])
		var beside: Vector2 = aside_of(bodies[id]).position + Vector2(4, 22)
		own.words(", ".join(PackedStringArray(alone)), beside, TEXT)
		own.words(_word("own_net"), beside + Vector2(0, 28), TEXT)
		out.append(own)
	var address: Dictionary = thing["address"]
	if bool(address["known"]) and str(thing["look"]) != "switch":
		var text: String = str(address["text"]) if str(address["text"]) != "" else _word("no_address")
		var mark := PencilMark.new("address:%s:%s%s" % [id, text, address.get("how", "")])
		mark.words(text, at, TEXT)
		# Whoever has an address typed in is the one to look at. The others ask for theirs, and nothing is written about that.
		if str(address.get("how", "")) == "typed":
			var beside := Vector2(Pen.width_of(text, TEXT, "pen") + 8.0, 0)
			# At the very edge of the paper there is no room for it. Zeb has said it.
			if at.x + beside.x + Pen.width_of(_word("typed"), SMALL, "pen") <= sheet_of(str(thing["room"])).end.x - 10.0:
				mark.words(_word("typed"), at + beside, SMALL)
		out.append(mark)
		at.y += ROW
	if _lends.has(id):
		var where: Rect2 = _lends[id]
		var lent := PencilMark.new("lends:%s:%s:%d,%d" % [id, lends_text(thing), int(where.position.x), int(where.position.y)])
		lent.words(lends_text(thing), where.position + Vector2(3, 23), SMALL)
		out.append(lent)
	var tried: Array = (_drawing["tried"] as Array).filter(func(one: Dictionary) -> bool: return str(one["from"]) == id)
	# There is room for three. The internet is always one of them.
	tried.sort_custom(func(one: Dictionary, other: Dictionary) -> bool: return str(one["to"]) != "internet" and str(other["to"]) == "internet")
	for one: Dictionary in tried.slice(-3):
		var to: String = str(one["to"])
		var name: String = _word("net") if to == "internet" else _short(to)
		var mark := PencilMark.new("tried:%s>%s:%s:%d" % [id, to, one["ok"], int(at.y)])
		tick_or_cross(mark, at + Vector2(1, -17), bool(one["ok"]), hash(to))
		mark.words(name, at + Vector2(27, 0), SMALL)
		out.append(mark)
		at.y += ROW
	return out


static func tick_or_cross(mark: PencilMark, at: Vector2, yes: bool, its: int, ink: Color = GRAPHITE) -> void:
	if yes:
		mark.stroke(PackedVector2Array([at + Vector2(0, 9), at + Vector2(5, 15), at + Vector2(17, 0)]), 2.4, its, ink, 0.6)
	else:
		mark.stroke(PackedVector2Array([at + Vector2(1, 1), at + Vector2(15, 15)]), 2.4, its, ink, 0.6)
		mark.stroke(PackedVector2Array([at + Vector2(15, 0), at + Vector2(0, 14)]), 2.4, its + 1, ink, 0.6)


## "the printer" is "printer" on a list.
static func short_name(name: String) -> String:
	return name.trim_prefix("the ")


## What a thing is called where there is only room for a word or two.
func _short(id: String) -> String:
	return str((words.get("short", {}) as Dictionary).get(id, short_name(str((things.get(id, {}) as Dictionary).get("name", id)))))


func _word(key: String) -> String:
	return str((words.get("drawing", {}) as Dictionary).get(key, key))


## A small old slip that somebody once left with a drawing in the folder. It lies where it covers the least of it.
class OldSlip:
	extends Control

	const WIDE := 372.0
	const WRITTEN := 27
	const DATED := 23

	var _date: String = ""
	var _lines := PackedStringArray()

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		visible = false

	## `job` is firm.zeb.september_job, {"date", "text"}, or {} for a drawing without a slip. `layout` has drawn what it lies on.
	func show_job(job: Dictionary, layout: CallLayout) -> void:
		visible = str(job.get("text", "")) != ""
		if not visible:
			return
		_date = str(job.get("date", ""))
		_lines = Pen.broken(str(job["text"]), WRITTEN, WIDE - 44.0, "pen")
		size = Vector2(WIDE, (56.0 if _date != "" else 24.0) + ROW * float(_lines.size()) + 14.0)
		pivot_offset = size * 0.5
		rotation = -0.012
		position = _place_on(layout)
		queue_redraw()

	## The free place nearest to the lower right corner.
	func _place_on(layout: CallLayout) -> Vector2:
		var keep: Array[Rect2] = layout._taken()
		for id: String in layout.things:
			keep.append_array(layout.written_about(id))
		var cables: Array[Rect2] = layout.cable_pieces()
		var last: Vector2 = SIZE - size - Vector2(40, 18)
		var best: Vector2 = last
		var least: float = INF
		var y: float = last.y
		while y >= 76.0:
			var x: float = last.x
			while x >= 20.0:
				var its: Rect2 = Rect2(Vector2(x, y), size).grow(5.0)
				var cost: float = last.distance_to(Vector2(x, y))
				for one: Rect2 in keep:
					if cost >= least:
						break
					cost += its.intersection(one).get_area() * 4.0
				for one: Rect2 in cables:
					if cost >= least:
						break
					cost += its.intersection(one).get_area()
				if cost < least:
					least = cost
					best = Vector2(x, y)
				x -= 26.0
			y -= 26.0
		return best

	func _draw() -> void:
		# Torn off along its lower edge, gone yellow, and held by a paper clip.
		var edge: PackedVector2Array = Pen.torn(Vector2(0, size.y - 3.0), Vector2(size.x, size.y - 6.0), 3.0, 909)
		edge.reverse()
		var page := PackedVector2Array([Vector2(1, 2), Vector2(size.x - 2.0, 0)])
		page.append_array(edge)
		var shade: PackedVector2Array = page.duplicate()
		for i: int in shade.size():
			shade[i] += Vector2(3, 5)
		draw_colored_polygon(shade, Color(0.06, 0.07, 0.08, 0.26))
		draw_colored_polygon(page, Color("e6d9b4"))
		page.append(page[0])
		draw_polyline(page, Color("9a8c69"), 1.0, true)
		draw_line(Vector2(size.x * 0.52, 3), Vector2(size.x * 0.515, size.y - 8.0), Color("cdbd93"), 1.6, true)
		var y: float = 34.0
		if _date != "":
			Pen.write(self, Vector2(22, y), _date, DATED, Color("6a5f47"))
			y += 32.0
		for line: String in _lines:
			Pen.write(self, Vector2(22, y), line, WRITTEN, BALLPOINT, "pen")
			y += ROW
		var clip := Color("7d8084")
		var a := Vector2(size.x - 44.0, -12.0)
		draw_polyline(PackedVector2Array([a + Vector2(3, 32), a, a + Vector2(5, -5), a + Vector2(13, -5), a + Vector2(18, 0), a + Vector2(18, 40), a + Vector2(14, 45), a + Vector2(10, 45), a + Vector2(7, 40), a + Vector2(7, 8)]), clip, 2.4, true)
