class_name CallPaper
extends Control
## The big sheet on the desk with a customer's network on it, while Zeb is on the phone. It draws what is new with the
## pencil, rubs out what is gone, and knows what the mouse points at. It decides nothing: it is given the drawing
## from the state, and says what was pointed at, clicked, or joined with a line.
##
## A place on it that can be pointed at is a spot: a thing ("f_box"), an end ("f_box/lan2") or a room ("room:shop"). Before anything is
## built a cable is one too ("line:f_box/lan2|f_till/eth0"), so that it can be rubbed out.

signal clicked(spot: String)
## A line has been pulled from one spot to another. `to` is "" when it ended on nothing.
signal pulled(from: String, to: String)
## A thing has been taken hold of and let go of here on the paper.
signal carried(id: String, at: Vector2)
signal sounded(sound: String, volume_db: float)
signal settled                ## the hand is still again

const Pen := preload("res://ui/pen.gd")
const Paper := preload("res://ui/paper_theme.gd")
const PENCIL := preload("res://game/materials/shaders/pencil.gdshader")
const SIZE := CallLayout.SIZE
const LONGEST := 2.6             ## seconds for everything that is new after one answer. More than that goes faster
const PULL_FROM := 9.0           ## pixels the mouse goes before it is a line and not a click
const SQUARE := 30.0             ## the paper's own squares

static var _tooth: ImageTexture

## How fast the hand is. Tests make it quicker.
var pace: float = 1.0
var layout := CallLayout.new()
var cables_too: bool = false     ## a cable can be pointed at
var can_carry: Array = []        ## the things that can be pulled to another place
var pencil_at := Vector2.INF     ## where the point is while something is drawn, in this paper's own measures

var _of: String = ""             ## whose drawing it is
var _marks: Dictionary = {}      ## key -> PencilMark, everything that is on the paper or on its way
var _order: Array[String] = []
var _queue: Array[Dictionary] = []  ## {"mark", "rub"}: what the hand has left to do
var _time: float = 0.0
var _hurry: float = 1.0
var _sound_in: float = 0.0
var _ghosts: Array[PencilMark] = []  ## what has been rubbed out never goes quite away
var _wish: Array[PencilMark] = []    ## the suggestion, in the coloured pencil
var _wish_time: float = -1.0
var _doodle: PencilMark
var _doodled: float = 0.0
var _doodle_until: float = 0.0
var _spots: Array[Dictionary] = []
var _on: String = ""             ## the spot under the mouse or the keyboard
var _picked: String = ""         ## the one that is being asked about
var _only: Array = []            ## when one more has to be pointed out: those that can be
var _choosing: bool = false
var _down_at := Vector2.INF
var _down_on: String = ""
var _pulling: bool = false
var _pull_to := Vector2.ZERO
var _held: Dictionary = {}       ## {"look", "size", "name"}: what is carried over the paper now, from the paper itself or from his bag
var _held_at := Vector2.INF
var _sheets: Array = []          ## the papers, the lowest first. None is one that covers all of it

var _ground: Control
var _dry: Control
var _wet: Control
var _blue: Control
var _hand: Control


func _init() -> void:
	custom_minimum_size = SIZE
	size = SIZE
	focus_mode = Control.FOCUS_ALL
	mouse_filter = Control.MOUSE_FILTER_STOP
	_ground = _layer(_draw_ground, false, 0.0)
	_dry = _layer(_draw_dry, true, 0.0)
	_wet = _layer(_draw_wet, true, 0.0)
	_blue = _layer(_draw_blue, true, 1.0)
	_hand = _layer(_draw_hand, true, 0.0)
	for change: Signal in [focus_entered, focus_exited]:
		change.connect(func() -> void: _hand.queue_redraw())
	mouse_exited.connect(_mouse_leaves)


func _layer(draw_it: Callable, pencil: bool, coarse: float) -> Control:
	var layer := Control.new()
	layer.size = SIZE
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if pencil:
		layer.material = pencil_material(coarse)
	layer.draw.connect(draw_it)
	add_child(layer)
	return layer


static func pencil_material(coarse: float = 0.0) -> ShaderMaterial:
	if _tooth == null:
		var noise := FastNoiseLite.new()
		noise.seed = 11
		noise.frequency = 0.21
		noise.fractal_octaves = 3
		_tooth = ImageTexture.create_from_image(noise.get_seamless_image(256, 256))
	var material := ShaderMaterial.new()
	material.shader = PENCIL
	material.set_shader_parameter("tooth", _tooth)
	material.set_shader_parameter("coarse", coarse)
	return material


# ---------------------------------------------------------------------------
# What is on it

## Show a drawing. With `at_once` everything is there, as when a paper is taken out again. Otherwise the
## hand draws what is new, and rubs out what is not so any more.
func show_drawing(drawing: Dictionary, at_once: bool = false) -> void:
	if str(drawing.get("id", "")) != _of:
		_new_sheet()
		_of = str(drawing.get("id", ""))
	hurry()
	if at_once:
		_ghosts.clear()   # nobody saw it being drawn, so nobody has rubbed anything out
	var wanted: Array[PencilMark] = layout.marks(drawing)
	var sheets: Array = (drawing["rooms"] as Array).filter(func(room: Dictionary) -> bool: return room.has("sheet"))
	# The one where he is lies over the other.
	sheets.sort_custom(func(one: Dictionary, other: Dictionary) -> bool: return str(one["id"]) != layout.zeb_at and str(other["id"]) == layout.zeb_at)
	var rects: Array = sheets.map(func(room: Dictionary) -> Rect2: return CallLayout.rect_of(room["sheet"]))
	if rects != _sheets:
		_sheets = rects
		_ground.queue_redraw()
	var keys: Array = wanted.map(func(mark: PencilMark) -> String: return mark.key)
	for key: String in _order.duplicate():
		if not keys.has(key):
			_order.erase(key)
			if at_once:
				_marks.erase(key)
			else:
				_queue.append({"mark": _marks[key], "rub": true})
	for mark: PencilMark in wanted:
		if not _marks.has(mark.key):
			_order.append(mark.key)
			if not at_once:
				_queue.append({"mark": mark, "rub": false})
		_marks[mark.key] = mark
	_time = 0.0
	_sound_in = 0.0
	var all: float = 0.0
	for one: Dictionary in _queue:
		all += _time_for(one)
	_hurry = maxf(1.0, all / LONGEST)
	_find_spots()
	_redraw()
	if _queue.is_empty():
		settled.emit()


## Another customer is another sheet: nothing of the last one is left on it, not even what was rubbed out.
func _new_sheet() -> void:
	_marks.clear()
	_order.clear()
	_queue.clear()
	_ghosts.clear()
	_wish.clear()
	_wish_time = -1.0
	pencil_at = Vector2.INF


## Rubbing goes the same way over a long line and a short one.
static func _time_for(one: Dictionary) -> float:
	return 0.42 if bool(one["rub"]) else (one["mark"] as PencilMark).seconds()


func is_busy() -> bool:
	return not _queue.is_empty()


## Everything that is on its way is there now.
func hurry() -> void:
	while not _queue.is_empty():
		_finish_first()
	pencil_at = Vector2.INF
	_redraw()


func _finish_first() -> void:
	var one: Dictionary = _queue.pop_front()
	if bool(one["rub"]):
		var mark: PencilMark = one["mark"]
		if _marks.get(mark.key) == mark:
			_marks.erase(mark.key)
		# Where a light "?" stood there is nothing to be seen afterwards, and words are not left lying under what is drawn there.
		if not mark.key.get_slice(":", 0) in ["hole", "note", "here", "title", "signed"] and not _is_built_over(mark):
			_ghosts.append(mark)
			if _ghosts.size() > 14:
				_ghosts.pop_front()
	_time = 0.0


## A box that is gone, where another one stands now: its name and its holes would show through the new one, and its address would look like
## the address of the new one.
func _is_built_over(mark: PencilMark) -> bool:
	var kind: String = mark.key.get_slice(":", 0)
	var id: String = mark.key.get_slice(":", 1)
	if not kind in ["thing", "printed", "address", "lends", "empty", "lamp"] or layout.things.has(id) or layout.thing_with(id) != "":
		return false
	return kind in ["address", "lends"] or layout.bodies.values().any(func(box: Rect2) -> bool: return box.intersects(mark.bounds()))


## The suggestion: marks in the coloured pencil, or none. They are drawn at once by whoever pulled the line, or by the hand.
func show_wish(marks: Array[PencilMark], drawn: bool = false) -> void:
	_wish = marks
	_wish_time = 0.0 if not drawn and not marks.is_empty() else -1.0
	_blue.queue_redraw()


func has_wish() -> bool:
	return not _wish.is_empty()


func _redraw() -> void:
	_dry.queue_redraw()
	_wet.queue_redraw()
	_blue.queue_redraw()
	_hand.queue_redraw()


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	if not _queue.is_empty():
		_draw_on(delta * pace)
	elif _shows_doodle() and _doodled < _doodle_until:
		_doodled = minf(_doodled + delta * 0.8 * pace, _doodle_until)
		_scratch(delta, true)
		_wet.queue_redraw()
		if _doodled >= _doodle_until:
			pencil_at = Vector2.INF
	if _wish_time >= 0.0:
		_wish_time += delta * pace
		_blue.queue_redraw()


func _draw_on(delta: float) -> void:
	_time += delta * _hurry
	var one: Dictionary = _queue[0]
	while _time >= _time_for(one):
		var left: float = _time - _time_for(one)
		_finish_first()
		_dry.queue_redraw()
		if _queue.is_empty():
			pencil_at = Vector2.INF
			_wet.queue_redraw()
			_hand.queue_redraw()
			settled.emit()
			return
		one = _queue[0]
		_time = left
		_sound_in = 0.0
	_scratch(delta, (one["mark"] as PencilMark).is_writing(_time), bool(one["rub"]))
	_wet.queue_redraw()


## The next take of a sound when the last one is over.
func _scratch(delta: float, writes: bool, rubs: bool = false) -> void:
	_sound_in -= delta
	if _sound_in > 0.0:
		return
	_sound_in = 0.52 if rubs else (0.46 if writes else 0.40)
	sounded.emit("pencil_rub" if rubs else ("pencil_write" if writes else "pencil_line"), -9.0 if rubs else -7.0)


# ---------------------------------------------------------------------------
# While he crawls about somewhere, the hand draws something of its own in the corner

const DOODLE_AT := Vector2(1190, 44)   ## beside the title, where nothing else is drawn

## `share` of the doodle is there after this, 0 to 1. A game that is loaded has it as it was.
func doodle(share: float, at_once: bool = false) -> void:
	if _doodle == null:
		_doodle = _make_doodle()
	_doodle_until = _doodle.seconds() * clampf(share, 0.0, 1.0)
	if at_once:
		_doodled = _doodle_until
	_wet.queue_redraw()


func stop_doodling() -> void:
	if _doodled < _doodle_until:
		_doodle_until = _doodled
		pencil_at = Vector2.INF


## On two papers the date it was finished on is written where the doodle is, and nobody writes that on top of a spruce.
func _shows_doodle() -> bool:
	return _doodle != null and (layout.signed == "" or _sheets.is_empty())


## A spruce, a cube, a spiral and a moped that has seen better days: what a hand does while somebody else talks.
static func _make_doodle() -> PencilMark:
	var mark := PencilMark.new("doodle")
	var a: Vector2 = DOODLE_AT
	for i: int in 3:
		var wide: float = 8.0 + 6.0 * float(i)
		var y: float = -21.0 + 13.0 * float(i)
		mark.stroke(PackedVector2Array([a + Vector2(0.0, y - 13.0), a + Vector2(-wide, y + 5.0), a + Vector2(-wide * 0.35, y + 2.0)]), 1.7, 70 + i)
		mark.stroke(PackedVector2Array([a + Vector2(0.0, y - 13.0), a + Vector2(wide * 0.95, y + 6.0), a + Vector2(wide * 0.3, y + 2.0)]), 1.7, 80 + i)
	mark.stroke(PackedVector2Array([a + Vector2(-2, 10), a + Vector2(-3, 21), a + Vector2(4, 21), a + Vector2(3, 10)]), 1.7, 91)
	var spiral := PackedVector2Array()
	for i: int in 90:
		var t: float = float(i) / 89.0
		spiral.append(a + Vector2(58, -14) + Vector2(cos(t * 21.0), sin(t * 21.0) * 0.9) * (1.5 + 19.0 * t))
	mark.raw(spiral, 1.6)
	var c: Vector2 = a + Vector2(-86, -14)
	mark.box(Rect2(c, Vector2(27, 25)), 1.7, 95)
	mark.stroke(PackedVector2Array([c, c + Vector2(11, -11), c + Vector2(39, -12), c + Vector2(27, 0)]), 1.7, 96)
	mark.stroke(PackedVector2Array([c + Vector2(39, -12), c + Vector2(38, 14), c + Vector2(27, 25)]), 1.7, 97)
	for i: int in 6:
		mark.stroke(PackedVector2Array([c + Vector2(3.0 + 4.0 * float(i), 24), c + Vector2(8.0 + 4.0 * float(i), 2)]), 1.2, 98 + i)
	return mark


# ---------------------------------------------------------------------------
# What can be pointed at

func _find_spots() -> void:
	_spots.clear()
	for end: String in layout.holes:
		_spots.append({"id": end, "rect": (layout.holes[end] as Rect2).grow(3.0), "kind": "end"})
	for id: String in layout.bodies:
		var body: Rect2 = layout.bodies[id]
		var label: Rect2 = layout.labels[id]
		label.size.y = 30.0
		_spots.append({"id": id, "rect": body, "more": label, "kind": "thing"})
	for id: String in layout.rooms:
		var walls: Rect2 = layout.rooms[id]
		_spots.append({"id": "room:" + id, "rect": Rect2(walls.position + Vector2(8, 2), Vector2(Pen.width_of(layout._room_name(id), CallLayout.SMALL, "pen") + 14.0, 31)), "kind": "room", "floor": walls})


func spot(id: String) -> Dictionary:
	for one: Dictionary in _spots:
		if str(one["id"]) == id:
			return one
	if id.begins_with("line:"):
		var way: PackedVector2Array = layout.way_of(id.trim_prefix("line:").get_slice("|", 0), id.get_slice("|", 1))
		if way.size() > 1:
			@warning_ignore("integer_division")
			var i: int = (way.size() - 1) / 2
			return {"id": id, "rect": Rect2(way[i].lerp(way[i + 1], 0.5) - Vector2(8, 8), Vector2(16, 16)), "kind": "line"}
	return {}


## The room one stands in there, or "".
func room_at(at: Vector2) -> String:
	for id: String in layout.rooms:
		if (layout.rooms[id] as Rect2).has_point(at):
			return id
	return ""


## Where the names of the rooms stand.
func room_names() -> Array:
	return _spots.filter(func(one: Dictionary) -> bool: return one.has("floor")).map(func(one: Dictionary) -> Rect2: return one["rect"])


## Something is carried over the paper with the mouse: {"look", "size", "name"}. With {} it has been let go of.
func hold(what: Dictionary) -> void:
	_held = what
	_held_at = Vector2.INF
	_blue.queue_redraw()


func hold_at(at: Vector2) -> void:
	_held_at = at
	_blue.queue_redraw()


func is_holding() -> bool:
	return not _held.is_empty()


## What is at this place on the paper, or "". A line of a cable counts as nothing: its ends are what one asks about.
func spot_at(at: Vector2) -> String:
	var best: String = ""
	for one: Dictionary in _spots:
		if _choosing and not _only.has(one["id"]):
			continue
		if _choosing and one.has("floor") and (one["floor"] as Rect2).has_point(at):
			return str(one["id"])
		if str(one["kind"]) == "end" and (one["rect"] as Rect2).has_point(at):
			return str(one["id"])
		if best == "" and ((one["rect"] as Rect2).grow(3.0).has_point(at) or (one.get("more", Rect2()) as Rect2).has_point(at)):
			best = str(one["id"])
	if best == "" and cables_too and not _choosing and _held.is_empty():
		var ends: Array = layout.cable_at(at)
		if not ends.is_empty():
			best = "line:%s|%s" % ends
	return best


## Something has been picked, and what can be done with it stands beside it. "" when nothing is.
func pick(id: String) -> void:
	_picked = id
	if id != "":
		_on = id
	_hand.queue_redraw()


## One more has to be pointed out, and it can only be one of these.
func choose_among(ids: Array) -> void:
	_choosing = true
	_only = ids
	_on = str(ids[0]) if has_focus() and not ids.is_empty() else ""
	_hand.queue_redraw()


func choose_any() -> void:
	_choosing = false
	_only = []
	_hand.queue_redraw()


func pointed() -> String:
	return _on


func _gui_input(event: InputEvent) -> void:
	var motion := event as InputEventMouseMotion
	if motion != null:
		_mouse_moves(motion.position)
		return
	var click := event as InputEventMouseButton
	if click != null and click.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		if click.pressed:
			_mouse_moves(click.position)
			_down_at = click.position
			_down_on = spot_at(click.position)
		else:
			_mouse_lets_go(click.position)
		return
	if click != null and click.button_index == MOUSE_BUTTON_RIGHT and click.pressed:
		accept_event()
		clicked.emit("")
		return
	var step := Vector2.ZERO
	for way: Array in [["ui_left", Vector2.LEFT], ["ui_right", Vector2.RIGHT], ["ui_up", Vector2.UP], ["ui_down", Vector2.DOWN]]:
		if event.is_action_pressed(way[0], true):
			step = way[1]
	if step != Vector2.ZERO:
		accept_event()
		_step(step)
	elif event.is_action_pressed("ui_accept"):
		accept_event()
		clicked.emit(_on)


func _mouse_moves(at: Vector2) -> void:
	if _down_at != Vector2.INF and not _pulling and _down_on.contains("/") and not _down_on.begins_with("line:") and not _choosing and at.distance_to(_down_at) > PULL_FROM:
		_pulling = true
		show_wish([] as Array[PencilMark])
		sounded.emit("pencil_line", -9.0)
	elif _down_at != Vector2.INF and _held.is_empty() and can_carry.has(_down_on) and at.distance_to(_down_at) > PULL_FROM:
		var body: Rect2 = layout.bodies[_down_on]
		show_wish([] as Array[PencilMark])
		hold({"id": _down_on, "look": str(layout.things[_down_on]["look"]), "size": body.size, "name": str(layout.things[_down_on]["name"]), "by": body.position - _down_at})
		sounded.emit("pencil_write", -13.0)
	if _held.has("id"):
		hold_at(at)
	if _pulling:
		if _pull_to.distance_to(at) > 60.0:
			_sound_in -= 0.2
		_pull_to = at
		_blue.queue_redraw()
	var now: String = spot_at(at)
	if now != _on:
		_on = now
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if now != "" else Control.CURSOR_ARROW
		_hand.queue_redraw()


func _mouse_leaves() -> void:
	if not _pulling and _held.is_empty() and _on != "":
		_on = ""
		_hand.queue_redraw()


func _mouse_lets_go(at: Vector2) -> void:
	var from: String = _down_on
	var pulls: bool = _pulling
	_down_at = Vector2.INF
	_pulling = false
	_blue.queue_redraw()
	if _held.has("id"):
		hold({})
		carried.emit(from, at)
		return
	if pulls:
		var to: String = spot_at(at)
		pulled.emit(from, "" if to == from else to)
	elif from == spot_at(at):
		clicked.emit(from)


func is_pulling() -> bool:
	return _pulling


## The keyboard goes to the nearest one in this direction.
func _step(way: Vector2) -> void:
	var from: Vector2 = Vector2(200, 80)
	if _on != "" and not spot(_on).is_empty():
		from = (spot(_on)["rect"] as Rect2).get_center()
	var best: String = ""
	var least: float = INF
	for one: Dictionary in _spots:
		if str(one["id"]) == _on or (_choosing and not _only.has(one["id"])):
			continue
		var there: Vector2 = (one["rect"] as Rect2).get_center() - from
		var along: float = there.dot(way)
		var aside: float = absf(there.dot(way.orthogonal()))
		if along > 4.0 and along + aside * 2.4 < least:
			least = along + aside * 2.4
			best = str(one["id"])
	if best == "" and _on == "" and not _spots.is_empty():
		best = str(_spots[0]["id"])
	if best != "":
		_on = best
		_hand.queue_redraw()


# ---------------------------------------------------------------------------
# Drawing it

func _draw_dry() -> void:
	for ghost: PencilMark in _ghosts:
		ghost.draw_on(_dry, INF, 0.085)
	var coming: Array = _queue.map(func(one: Dictionary) -> PencilMark: return one["mark"])
	for key: String in _order:
		if not coming.has(_marks[key]):
			(_marks[key] as PencilMark).draw_on(_dry)


func _draw_wet() -> void:
	if _shows_doodle() and _doodled > 0.0:
		var tip: Vector2 = _doodle.draw_on(_wet, _doodled, 0.62)
		if _doodled < _doodle_until and _queue.is_empty():
			pencil_at = tip
	for i: int in _queue.size():
		var one: Dictionary = _queue[i]
		var mark: PencilMark = one["mark"]
		if not bool(one["rub"]):
			if i == 0:
				var tip: Vector2 = mark.draw_on(_wet, _time)
				if tip != Vector2.INF:
					pencil_at = tip
			continue
		var share: float = clampf(_time / _time_for(one), 0.0, 1.0) if i == 0 else 0.0
		mark.draw_on(_wet, INF, lerpf(1.0, 0.085, share))
		if i == 0:
			var over: Rect2 = mark.bounds()
			var half: float = minf(over.size.x * 0.5, 40.0)
			pencil_at = over.get_center() + Vector2(sin(_time * 38.0) * maxf(half, 12.0), cos(_time * 9.0) * 6.0)


func _draw_blue() -> void:
	if _pulling:
		var from: Rect2 = layout.holes.get(_down_on, Rect2(_down_at, Vector2.ZERO))
		var mark := PencilMark.new()
		mark.stroke(PackedVector2Array([from.get_center(), _pull_to]), 3.0, 5, CallLayout.COLOURED, 1.2)
		mark.draw_on(_blue)
	# Over the pad it is still in the bag, and there it would cover what is written.
	if not _held.is_empty() and Rect2(Vector2.ZERO, SIZE).has_point(_held_at):
		_draw_held()
	var time: float = _wish_time if _wish_time >= 0.0 else INF
	for mark: PencilMark in _wish:
		mark.draw_on(_blue, time)
		time -= mark.seconds()


## What is carried, in blue where it would be put down, and the room it is over.
func _draw_held() -> void:
	var size_of: Vector2 = _held["size"]
	var box := Rect2(_held_at + (_held.get("by", -size_of * 0.5) as Vector2), size_of)
	var room: String = room_at(_held_at)
	var mark := PencilMark.new()
	if room != "" and (not _choosing or _only.has("room:" + room)):
		mark.box((layout.rooms[room] as Rect2).grow(-9.0), 3.0, hash(room), CallLayout.COLOURED)
	CallLayout.sketch(mark, str(_held["look"]), box, 17, CallLayout.COLOURED)
	mark.words(str(_held["name"]), box.position + Vector2(10, -10), CallLayout.TEXT, CallLayout.COLOURED)
	mark.draw_on(_blue)


## A ring round what is pointed at, and a firmer one round what is being asked about.
func _draw_hand() -> void:
	if _choosing:
		for id: String in _only:
			if id != _on and not spot(id).is_empty():
				_corners((spot(id)["floor"] as Rect2).grow(-14.0) if spot(id).has("floor") else spot(id)["rect"] as Rect2)
	for id: String in [_picked, _on]:
		if id == "" or spot(id).is_empty() or (id == _on and _on == _picked and id != _picked):
			continue
		var rect: Rect2 = spot(id)["rect"]
		var mark := PencilMark.new()
		var firm: bool = id == _picked
		if str(spot(id)["kind"]) == "line":
			mark.stroke(layout.way_of(id.trim_prefix("line:").get_slice("|", 0), id.get_slice("|", 1)), 6.0 if firm else 5.0, 6, Color(CallLayout.COLOURED, 0.55))
		elif _choosing and spot(id).has("floor"):
			if _held.is_empty():
				mark.box((spot(id)["floor"] as Rect2).grow(-9.0), 3.0, hash(id), CallLayout.COLOURED)
		elif str(spot(id)["kind"]) == "room":
			mark.stroke(PackedVector2Array([Vector2(rect.position.x + 5.0, rect.end.y), Vector2(rect.end.x - 4.0, rect.end.y - 1.0)]), 2.6 if firm else 1.8, 4)
		elif rect.size.x > 110.0:
			# Round something broad a ring would go through its name.
			mark.box(rect.grow(7.0 if firm else 6.0), 2.8 if firm else 1.8, hash(id) + 3, Color(CallLayout.GRAPHITE, 0.95 if firm else 0.6))
		else:
			mark.ring(rect.get_center(), rect.size * 0.5 * (1.36 if rect.size.x < 60.0 else 1.16) + Vector2(5, 9 if rect.size.x > 60.0 else 5), 2.6 if firm else 1.7, hash(id) + 3, Color(CallLayout.GRAPHITE, 0.95 if firm else 0.6))
		mark.draw_on(_hand)


## The four corners of something that can be chosen.
func _corners(rect: Rect2) -> void:
	var r: Rect2 = rect.grow(5.0)
	var leg: float = minf(9.0, r.size.x * 0.3)
	for corner: Array in [[r.position, Vector2(1, 1)], [Vector2(r.end.x, r.position.y), Vector2(-1, 1)], [r.end, Vector2(-1, -1)], [Vector2(r.position.x, r.end.y), Vector2(1, -1)]]:
		var at: Vector2 = corner[0]
		var way: Vector2 = corner[1]
		_hand.draw_polyline(PackedVector2Array([at + Vector2(0, way.y * leg), at, at + Vector2(way.x * leg, 0)]), CallLayout.COLOURED, 2.4, true)


## A sheet torn from a big squared pad, with what a desk does to it.
func _draw_ground() -> void:
	for rect: Rect2 in _sheets if not _sheets.is_empty() else [Rect2(Vector2.ZERO, SIZE)]:
		_ground.draw_set_transform(rect.position)
		_draw_sheet(rect.size)
		if rect.end.x >= SIZE.x:
			_coffee(Vector2(1496, 6) - rect.position, 55.0, rect.size.x)
	_ground.draw_set_transform(Vector2.ZERO)


func _draw_sheet(its: Vector2) -> void:
	var white := Color("f3efe3")
	var ear := 34.0
	var top := PackedVector2Array()
	var x: float = 0.0
	var step: int = 0
	# The holes it was torn off along.
	while x < its.x:
		top.append(Vector2(x, 3.0 + float((step * 7) % 3)))
		top.append(Vector2(minf(x + 6.0, its.x), 1.0 + float((step * 5) % 2)))
		x += 11.0
		step += 1
	var outline: PackedVector2Array = top.duplicate()
	outline.append_array(PackedVector2Array([Vector2(its.x, 3), Vector2(its.x - 2.0, its.y - ear), Vector2(its.x - ear, its.y - 2.0), Vector2(1, its.y - 1.0)]))
	var shade: PackedVector2Array = outline.duplicate()
	for i: int in shade.size():
		shade[i] += Vector2(6, 8)
	_ground.draw_colored_polygon(shade, Paper.SHADOW)
	_ground.draw_colored_polygon(outline, white)
	var line := Color("b9c7cb", 0.42)
	var at: float = 20.0
	while at < its.x - 3.0:
		_ground.draw_line(Vector2(at, 8), Vector2(at, its.y - (3.0 if at < its.x - ear else 3.0 + at - its.x + ear)), line, 1.0)
		at += SQUARE
	at = 26.0
	while at < its.y - 3.0:
		_ground.draw_line(Vector2(2, at), Vector2(its.x - (3.0 if at < its.y - ear else 3.0 + at - its.y + ear), at), line, 1.0)
		at += SQUARE
	var corner := Vector2(its.x - 2.0, its.y - ear)
	var foot := Vector2(its.x - ear, its.y - 2.0)
	var tip := Vector2(its.x - ear + 2.0, its.y - ear - 1.0)
	_ground.draw_colored_polygon(PackedVector2Array([corner, foot, tip]), Color("dcd6c6"))
	_ground.draw_polyline(PackedVector2Array([corner, tip, foot]), Color("a59f90"), 1.0, true)


## Where a cup stood, and stood once more.
func _coffee(middle: Vector2, wide: float, end: float = SIZE.x) -> void:
	var brown := Color("8a5f33")
	for turn: Array in [[Vector2.ZERO, 0.0, 5.4, 0.20], [Vector2(9, -5), 2.1, 3.1, 0.12]]:
		var around: Vector2 = middle + (turn[0] as Vector2)
		var last := Vector2.INF
		for i: int in 91:
			var angle: float = float(turn[1]) + float(turn[2]) * float(i) / 90.0
			var out: float = wide + 1.3 * sin(angle * 3.0) + 0.6 * sin(angle * 11.0)
			var point: Vector2 = around + Vector2(cos(angle), sin(angle)) * out
			# The cup stood half beside the paper.
			if last != Vector2.INF and point.x < end - 3.0 and point.y > 5.0 and last.x < end - 3.0 and last.y > 5.0:
				var strength: float = float(turn[3]) * (0.65 + 0.5 * sin(angle * 1.7 + 0.6))
				_ground.draw_line(last, point, Color(brown, strength), 3.6 + 1.2 * sin(angle * 2.3), true)
				_ground.draw_line(last, point, Color(brown, strength * 0.9), 1.1, true)
			last = point
	for drop: Array in [[Vector2(-72, 22), 3.0], [Vector2(-80, 33), 1.6]]:
		_ground.draw_circle(middle + (drop[0] as Vector2), float(drop[1]), Color(brown, 0.22), true, -1.0, true)
