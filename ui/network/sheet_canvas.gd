class_name SheetCanvas
extends Control
## The big sheet of squared paper: what stands on it, how it is joined, and the hand that moves it. It shows a state and tells what the hand
## wants. It changes nothing by itself: see NetworkMode.
##
## Everything on the sheet has a key: "d:<device>", "c:<cable>", "t:<text>" and "f:<ring>". Places are in millimetres of the paper, and
## a device's place is its middle.

const Pen := preload("res://ui/pen.gd")
const Paper := preload("res://ui/paper_theme.gd")

signal opened(device_id: String)                       ## its settings are wanted
signal menu_wanted(key: String, at: Vector2)           ## what can be done with it. "" is the paper itself
signal used(key: String, at: Vector2, mm: Vector2)     ## clicked while another tool than the hand is held
signal moved(places: Dictionary)                       ## key -> Vector2
signal ring_drawn(area: Rect2)
signal chosen_changed
signal view_changed

enum Tool { HAND, CABLE, PING, WORDS, RING }

const SQUARE := 5.0
const NEAREST := 9.0
const FARTHEST := 0.5
const STILL := 5.0                     ## pixels the mouse may move in a click
const PAPER := Color("eeebdf")
const LINE := Color(0.42, 0.55, 0.66, 0.34)
const OFF := 1.6                       ## from a drawing to the end of a cable
const APART := 7.0                     ## two cables between the same two
const LINKED := Color("2f5b3c")
const NAME := 5.4                      ## how high the letters are
const NETS_SHOWN := 4                    ## of those that share a cable

## The size of the paper in millimetres.
var sheet: Vector2 = Vector2(3000, 2000):
	set(value):
		sheet = value
		_ground.size = sheet * zoom
var state: Dictionary = {}
## port id -> what stands beside the socket
var label_of: Callable = func(port_id: String) -> String: return port_id.get_slice("/", 1)
var tool: Tool = Tool.HAND:
	set(value):
		tool = value
		loose_from = ""
		_ring = Rect2()
		_over.queue_redraw()
		mouse_default_cursor_shape = Control.CURSOR_ARROW if value == Tool.HAND else Control.CURSOR_CROSS
var chosen: Array[String] = []
## The socket or the device that a cable or a ping goes from, until its other end is clicked.
var loose_from: String = ""
## What a message has passed: [{"cable", "from": device, "back": bool}], and where it is now, as in the same with "t", or {"device", "stopped"}
var trail: Array = []
var message: Dictionary = {}
## A device or a socket that somebody talks about, and is ringed in.
var pointed: Array = []
var sheet_name: String = ""
var drawn_by: String = ""

## Pixels to a millimetre. The ground is as big as the paper: what is drawn outside a control is gone when the control itself is out of sight.
var zoom: float = 3.0:
	set(value):
		zoom = value
		_ground.size = sheet * zoom
var _ground: Ground
var _over: Over
var _cables: Dictionary = {}           ## id -> {"a", "b", "points" in mm, "lit_a", "lit_b"}
var _ends: Dictionary = {}             ## port id -> the Rect2 of its label, in pixels of the ground
var _hover: String = ""
var _at: Vector2 = Vector2.ZERO
var _press: Dictionary = {}            ## what the left button went down on
var _pan_from: Vector2 = Vector2.INF
var _panned: bool = false
var _ring: Rect2 = Rect2()
var _shift: Vector2 = Vector2.ZERO     ## how far what is held has been moved, in mm
var _held: Array[String] = []
var _space: bool = false
var _seen_all: bool = false


func _init() -> void:
	clip_contents = true
	focus_mode = Control.FOCUS_ALL
	_ground = Ground.new(self)
	add_child(_ground)
	_ground.size = sheet * zoom
	_over = Over.new(self)
	add_child(_over)


func _ready() -> void:
	resized.connect(func() -> void: _hold_view())


# ---------------------------------------------------------------------------
# What it shows

func show_state(new_state: Dictionary) -> void:
	state = new_state
	chosen = chosen.filter(has)
	if _hover != "" and not has(_hover):
		_hover = ""
	if not _press.is_empty() and not has(str(_press.get("key", ""))):
		_press = {}
	_held = _held.filter(has)
	if loose_from != "" and not devices().has(loose_from.get_slice("/", 0)):
		loose_from = ""
	_lay_cables()
	redraw()


func redraw() -> void:
	_ground.queue_redraw()
	_over.queue_redraw()


func again() -> void:
	_over.queue_redraw()


func devices() -> Dictionary:
	return state.get("devices", {}) as Dictionary


func _lab() -> Dictionary:
	return state.get("lab", {}) as Dictionary


func has(key: String) -> bool:
	var id: String = key.substr(2)
	match key.left(2):
		"d:":
			return devices().has(id) and (_lab().get("places", {}) as Dictionary).has(id)
		"c:":
			return _cables.has(int(id)) or (state.get("cables", []) as Array).any(func(cable: Dictionary) -> bool: return int(cable["id"]) == int(id))
		"t:":
			return not text_of(int(id)).is_empty()
		"f:":
			return not frame_of(int(id)).is_empty()
	return false


func text_of(id: int) -> Dictionary:
	for text: Dictionary in _lab().get("texts", []) as Array:
		if int(text["id"]) == id:
			return text
	return {}


func frame_of(id: int) -> Dictionary:
	for frame: Dictionary in _lab().get("frames", []) as Array:
		if int(frame["id"]) == id:
			return frame
	return {}


func _moved_by(key: String) -> Vector2:
	return _shift if _held.has(key) else Vector2.ZERO


func place_of(device_id: String) -> Vector2:
	var at: Array = (_lab().get("places", {}) as Dictionary).get(device_id, [0, 0]) as Array
	return Vector2(float(at[0]), float(at[1])) + _moved_by("d:" + device_id)


func area_of(key: String) -> Rect2:
	var id: String = key.substr(2)
	match key.left(2):
		"d:":
			return Rect2(place_of(id) - GearDrawing.SIZE * 0.5, GearDrawing.SIZE)
		"t:":
			var text: Dictionary = text_of(int(id))
			var rows: PackedStringArray = str(text.get("text", "")).split("\n")
			var wide: float = 6.0
			for row: String in rows:
				wide = maxf(wide, Pen.width_of(row, 24) / 24.0 * 7.0)
			return Rect2(Vector2(float(text.get("x", 0)), float(text.get("y", 0))) + _moved_by(key) - Vector2(1, 6), Vector2(wide + 2.0, float(rows.size()) * 8.0))
		"f:":
			var frame: Dictionary = frame_of(int(id))
			return Rect2(Vector2(float(frame["x"]), float(frame["y"])) + _moved_by(key), Vector2(float(frame["w"]), float(frame["h"])))
	return Rect2()


## All that stands on the sheet, or an empty area.
func everything() -> Rect2:
	var out := Rect2()
	for key: String in all_keys():
		var area: Rect2 = area_of(key)
		if key.begins_with("d:"):
			area = area.grow_side(SIDE_BOTTOM, 14.0)
		out = area if out.size == Vector2.ZERO else out.merge(area)
	return out


func all_keys() -> Array[String]:
	var out: Array[String] = []
	for id: String in _lab().get("places", {}) as Dictionary:
		if devices().has(id):
			out.append("d:" + id)
	for text: Dictionary in _lab().get("texts", []) as Array:
		out.append("t:%d" % int(text["id"]))
	for frame: Dictionary in _lab().get("frames", []) as Array:
		out.append("f:%d" % int(frame["id"]))
	return out


# ---------------------------------------------------------------------------
# Where one looks

func to_mm(at: Vector2) -> Vector2:
	return (at - _ground.position) / zoom


func to_screen(mm: Vector2) -> Vector2:
	return mm * zoom + _ground.position


func middle() -> Vector2:
	return to_mm(size * 0.5)


func look_at(mm: Vector2, at: Vector2 = Vector2.INF) -> void:
	_ground.position = ((size * 0.5 if at == Vector2.INF else at) - mm * zoom).round()
	_hold_view()


func zoom_to(wanted: float, at: Vector2) -> void:
	var under: Vector2 = to_mm(at)
	var now: float = clampf(wanted, FARTHEST, NEAREST)
	if is_equal_approx(now, zoom):
		return
	zoom = now
	look_at(under, at)
	redraw()
	view_changed.emit()


## All of it in the part of the screen that no other paper covers.
func see_all(free: Rect2) -> void:
	var what: Rect2 = everything().grow(14.0)
	if everything().size == Vector2.ZERO:
		what = Rect2(sheet * 0.5 - Vector2(160, 100), Vector2(320, 200))
	zoom = clampf(minf(free.size.x / what.size.x, free.size.y / what.size.y), FARTHEST, 4.4)
	look_at(what.get_center(), free.get_center())
	redraw()
	view_changed.emit()


## Exactly this part of the paper from the upper left corner on, for a picture.
func show_part(area: Rect2, its_zoom: float) -> void:
	zoom = its_zoom
	_ground.position = -area.position * zoom
	redraw()


## Some of the paper is always in sight.
func _hold_view() -> void:
	var least: Vector2 = Vector2(160, 120)
	_ground.position = _ground.position.clamp(least - sheet * zoom, size - least).round()
	_over.queue_redraw()


# ---------------------------------------------------------------------------
# Cables

func _lay_cables() -> void:
	_cables = {}
	var places: Dictionary = _lab().get("places", {}) as Dictionary
	var between: Dictionary = {}
	for cable: Dictionary in state.get("cables", []) as Array:
		var pair: Array = [str(cable["a"]).get_slice("/", 0), str(cable["b"]).get_slice("/", 0)]
		if not places.has(pair[0]) or not places.has(pair[1]):
			continue
		pair.sort()
		(between.get_or_add(pair, []) as Array).append(cable)
	for pair: Array in between:
		var cables: Array = between[pair]
		for i: int in cables.size():
			var cable: Dictionary = cables[i]
			var a: String = str(cable["a"]).get_slice("/", 0)
			var b: String = str(cable["b"]).get_slice("/", 0)
			var aside: float = (float(i) - float(cables.size() - 1) * 0.5) * APART * (1.0 if a == str(pair[0]) else -1.0)
			_cables[int(cable["id"])] = {"a": str(cable["a"]), "b": str(cable["b"]), "points": way_between(place_of(a), place_of(b), aside, int(cable["id"]), _depth(a), _depth(b))}


## From the edge of the one drawing to the edge of the other, with the small bend a cable has that somebody has laid down.
func way_between(from: Vector2, to: Vector2, aside: float, line_seed: int, from_depth: float, to_depth: float) -> PackedVector2Array:
	var along: Vector2 = (to - from).normalized() if from.distance_to(to) > 0.1 else Vector2.RIGHT
	var out: Vector2 = along.orthogonal() * aside
	var a: Vector2 = _edge(from, from + out, along, from_depth)
	var b: Vector2 = _edge(to, to + out, -along, to_depth)
	if (b - a).dot(along) <= 0.0:
		return PackedVector2Array([a, b])
	var bow: float = (0.5 if line_seed % 2 == 0 else -0.5) * minf(a.distance_to(b) * 0.05, 5.0) + aside * 0.4
	var points := PackedVector2Array()
	for i: int in 13:
		var t: float = float(i) / 12.0
		points.append(a.lerp(b, t) + along.orthogonal() * sin(t * PI) * bow)
	return points


## From the middle of a device to below what is written under it.
func _depth(id: String) -> float:
	var device: Dictionary = devices()[id]
	return GearDrawing.low_of(GearDrawing.kind_of(device)) - GearDrawing.SIZE.y * 0.5 + 7.0 + (5.5 if address_line(device) != "" else 0.0)


## Where a line from inside a drawing comes out of it.
static func _edge(centre: Vector2, from: Vector2, along: Vector2, depth: float) -> Vector2:
	var half: Vector2 = GearDrawing.SIZE * 0.5 + Vector2(OFF, OFF)
	if along.y > 0.0:
		half.y = depth + OFF
	var far: float = INF
	if absf(along.x) > 0.0001:
		far = minf(far, (centre.x + signf(along.x) * half.x - from.x) / along.x)
	if absf(along.y) > 0.0001:
		far = minf(far, (centre.y + signf(along.y) * half.y - from.y) / along.y)
	return from + along * maxf(far, 0.0)


func cable_way(cable_id: int) -> PackedVector2Array:
	return (_cables.get(cable_id, {}) as Dictionary).get("points", PackedVector2Array()) as PackedVector2Array


static func along_way(points: PackedVector2Array, share: float) -> Vector2:
	if points.is_empty():
		return Vector2.ZERO
	var at: float = clampf(share, 0.0, 1.0) * float(points.size() - 1)
	var i: int = mini(floori(at), points.size() - 2)
	return points[i].lerp(points[i + 1], at - float(i)) if points.size() > 1 else points[0]


## Where on the sheet a message is that has gone `share` of the way through a cable, from the end at `from`.
func on_cable(cable_id: int, from: String, share: float) -> Vector2:
	var cable: Dictionary = _cables.get(cable_id, {}) as Dictionary
	if cable.is_empty():
		return place_of(from)
	return along_way(cable["points"], share if str(cable["a"]).get_slice("/", 0) == from else 1.0 - share)


# ---------------------------------------------------------------------------
# What is under the pointer

func key_at(at: Vector2) -> String:
	var mm: Vector2 = to_mm(at)
	var places: Array = (_lab().get("places", {}) as Dictionary).keys()
	places.reverse()
	for id: String in places:
		if devices().has(id) and area_of("d:" + id).grow_side(SIDE_BOTTOM, 7.0).has_point(mm):
			return "d:" + id
	for text: Dictionary in _lab().get("texts", []) as Array:
		if area_of("t:%d" % int(text["id"])).has_point(mm):
			return "t:%d" % int(text["id"])
	var local: Vector2 = at - _ground.position
	for id: int in _cables:
		for end: String in ["a", "b"]:
			if (_ends.get(_cables[id][end], Rect2()) as Rect2).has_point(local):
				return "c:%d" % id
		var points: PackedVector2Array = _cables[id]["points"]
		for i: int in points.size() - 1:
			if Geometry2D.get_closest_point_to_segment(mm, points[i], points[i + 1]).distance_to(mm) * zoom < 8.0:
				return "c:%d" % id
	for frame: Dictionary in _lab().get("frames", []) as Array:
		var key: String = "f:%d" % int(frame["id"])
		var area: Rect2 = area_of(key)
		if Rect2(area.position - Vector2(0, 9), Vector2(maxf(Pen.width_of(str(frame["name"]), 24) / 24.0 * 7.0, 12.0), 9)).has_point(mm) \
				or (area.grow(2.0).has_point(mm) and not area.grow(-2.5).has_point(mm)):
			return key
	return ""


# ---------------------------------------------------------------------------
# The hand

func choose(keys: Array[String]) -> void:
	chosen = keys.filter(has)
	_over.queue_redraw()
	chosen_changed.emit()


func chosen_devices() -> Array[String]:
	var out: Array[String] = []
	for key: String in chosen:
		if key.begins_with("d:"):
			out.append(key.substr(2))
	return out


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		_on_button(event as InputEventMouseButton)
	elif event is InputEventMouseMotion:
		_on_motion(event as InputEventMouseMotion)
	elif event is InputEventPanGesture:
		_ground.position -= (event as InputEventPanGesture).delta * 24.0
		_hold_view()
		accept_event()
	elif event is InputEventMagnifyGesture:
		zoom_to(zoom * (event as InputEventMagnifyGesture).factor, (event as InputEventMagnifyGesture).position)
		accept_event()
	elif event is InputEventKey:
		_on_key(event as InputEventKey)


func _on_button(event: InputEventMouseButton) -> void:
	_at = event.position
	match event.button_index:
		MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN:
			if event.pressed:
				zoom_to(zoom * pow(1.13 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 1.13, maxf(event.factor, 0.2)), event.position)
			accept_event()
		MOUSE_BUTTON_MIDDLE, MOUSE_BUTTON_RIGHT:
			if event.pressed:
				grab_focus()
				_pan_from = event.position - _ground.position
				_press = {"right": event.button_index == MOUSE_BUTTON_RIGHT, "at": event.position, "key": ""}
				_panned = false
			else:
				_pan_from = Vector2.INF
				if not _panned and bool(_press.get("right", false)):
					var key: String = key_at(event.position)
					if key != "" and not chosen.has(key):
						choose([key] as Array[String])
					menu_wanted.emit(key, event.position)
				_press = {}
			accept_event()
		MOUSE_BUTTON_LEFT:
			if event.pressed:
				grab_focus()
				_on_left_down(event)
			else:
				_on_left_up(event)
			accept_event()


func _on_left_down(event: InputEventMouseButton) -> void:
	if _space:
		_pan_from = event.position - _ground.position
		_panned = true
		return
	var key: String = key_at(event.position)
	_press = {"key": key, "at": event.position, "mm": to_mm(event.position), "moved": false, "more": event.shift_pressed or event.ctrl_pressed}
	if tool != Tool.HAND:
		return
	if key == "":
		if not event.shift_pressed:
			choose([] as Array[String])
		return
	if bool(_press["more"]):
		return
	if not chosen.has(key):
		choose([key] as Array[String])


func _on_left_up(event: InputEventMouseButton) -> void:
	_pan_from = Vector2.INF
	if _press.is_empty() or _press.has("right"):
		return
	var press: Dictionary = _press
	_press = {}
	var key: String = str(press["key"])
	if tool == Tool.RING or (tool == Tool.HAND and key == ""):
		var area: Rect2 = _ring
		_ring = Rect2()
		_over.queue_redraw()
		if tool == Tool.RING:
			if area.size.x > 8.0 and area.size.y > 8.0:
				ring_drawn.emit(area)
			else:
				used.emit(key, event.position, to_mm(event.position))
			return
		if bool(press["moved"]):
			var inside: Array[String] = []
			if bool(press["more"]):
				inside.assign(chosen)
			for each: String in all_keys():
				var its: Rect2 = area_of(each)
				if (area.encloses(its) if each.begins_with("f:") else area.intersects(its)) and not inside.has(each):
					inside.append(each)
			choose(inside)
		return
	if tool != Tool.HAND:
		# A cable can be drawn from the one to the other in one pull as well.
		if bool(press["moved"]) and tool in [Tool.CABLE, Tool.PING] and key.begins_with("d:"):
			var there: String = key_at(event.position)
			used.emit(key, press["at"], press["mm"])
			if there.begins_with("d:") and there != key:
				used.emit(there, event.position, to_mm(event.position))
			return
		used.emit(key, event.position, to_mm(event.position))
		return
	if bool(press["moved"]):
		_let_go()
		return
	if bool(press["more"]):
		var some: Array[String] = chosen.duplicate()
		if some.has(key):
			some.erase(key)
		else:
			some.append(key)
		choose(some)
		return
	choose([key] as Array[String])
	if key.begins_with("d:"):
		opened.emit(key.substr(2))
	elif key.begins_with("t:") or key.begins_with("f:"):
		if event.double_click:
			menu_wanted.emit(key, event.position)


func _on_motion(event: InputEventMouseMotion) -> void:
	_at = event.position
	if _pan_from != Vector2.INF:
		if not _panned and event.position.distance_to(_press.get("at", event.position)) < STILL:
			return
		_panned = true
		_ground.position = event.position - _pan_from
		_hold_view()
		accept_event()
		return
	if _press.has("mm") and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		_on_pull(event)
		accept_event()
		return
	var under: String = key_at(event.position)
	if under != _hover:
		_hover = under
		_over.queue_redraw()
	elif loose_from != "":
		_over.queue_redraw()


func _on_pull(event: InputEventMouseMotion) -> void:
	if not bool(_press["moved"]) and event.position.distance_to(_press["at"]) < STILL:
		return
	var first: bool = not bool(_press["moved"])
	_press["moved"] = true
	var key: String = str(_press["key"])
	var mm: Vector2 = to_mm(event.position)
	if tool == Tool.RING or (tool == Tool.HAND and key == ""):
		_ring = Rect2(_press["mm"], Vector2.ZERO).expand(mm)
		_over.queue_redraw()
		return
	if tool != Tool.HAND:
		_over.queue_redraw()
		return
	if key.begins_with("c:"):
		return
	if first:
		if not chosen.has(key):
			choose([key] as Array[String])
		_held = _with_what_is_inside(chosen)
	_shift = _snapped(mm - (_press["mm"] as Vector2), event.alt_pressed)
	_lay_cables()
	redraw()


## A ring takes along what stands in it.
func _with_what_is_inside(keys: Array[String]) -> Array[String]:
	var out: Array[String] = []
	for key: String in keys:
		if key.begins_with("c:"):
			continue
		if not out.has(key):
			out.append(key)
		if key.begins_with("f:"):
			for other: String in all_keys():
				if other != key and not out.has(other) and area_of(key).has_point(area_of(other).get_center()):
					out.append(other)
	return out


## Moved by whole squares, so that things stand in line. With Alt by the millimetre. Nothing is moved off the paper.
func _snapped(by: Vector2, free: bool) -> Vector2:
	var out: Vector2 = by.round() if free else (by / SQUARE).round() * SQUARE
	for key: String in _held:
		var was: Vector2 = _shift
		_shift = Vector2.ZERO
		var area: Rect2 = area_of(key)
		_shift = was
		out = out.clamp(Vector2(2, 2) - area.position, sheet - Vector2(2, 2) - area.end)
	return out.round()


func _let_go() -> void:
	var places: Dictionary = {}
	if _shift != Vector2.ZERO:
		for key: String in _held:
			var at: Vector2 = place_of(key.substr(2)) if key.begins_with("d:") else Vector2.ZERO
			if key.begins_with("t:"):
				var text: Dictionary = text_of(int(key.substr(2)))
				at = Vector2(float(text["x"]), float(text["y"])) + _shift
			elif key.begins_with("f:"):
				at = area_of(key).position
			places[key] = at.round()
	_held = []
	_shift = Vector2.ZERO
	if not places.is_empty():
		moved.emit(places)
	_lay_cables()
	redraw()


## Whether the hand is in the middle of something.
func is_busy() -> bool:
	return not _press.is_empty() or loose_from != ""


## Take back what the hand is doing. False when it does nothing.
func let_be() -> bool:
	if not _held.is_empty() or _ring.size != Vector2.ZERO:
		_held = []
		_shift = Vector2.ZERO
		_ring = Rect2()
		_press = {}
		_lay_cables()
		redraw()
		return true
	if loose_from != "":
		loose_from = ""
		_over.queue_redraw()
		return true
	return false


## Where a new thing may stand: here, or the nearest free place in ever wider rounds.
func free_place(near: Vector2) -> Vector2:
	var half: Vector2 = GearDrawing.SIZE * 0.5 + Vector2(3, 3)
	var start: Vector2 = (near / SQUARE).round() * SQUARE
	for round_no: int in 14:
		for step: int in maxi(round_no * 8, 1):
			var angle: float = TAU * float(step) / float(maxi(round_no * 8, 1)) - PI * 0.5
			var at: Vector2 = start + (Vector2(cos(angle) * 1.4, sin(angle)) * float(round_no) * 25.0 / SQUARE).round() * SQUARE
			at = at.clamp(half, sheet - half - Vector2(0, 10))
			var area := Rect2(at - GearDrawing.SIZE * 0.5, GearDrawing.SIZE + Vector2(0, 14)).grow(3.0)
			var is_free: bool = true
			for id: String in _lab().get("places", {}) as Dictionary:
				if area.intersects(Rect2(place_of(id) - GearDrawing.SIZE * 0.5, GearDrawing.SIZE + Vector2(0, 14))):
					is_free = false
					break
			if is_free:
				return at.round()
	return start


# ---------------------------------------------------------------------------
# Keys

func _on_key(event: InputEventKey) -> void:
	if event.keycode == KEY_SPACE:
		_space = event.pressed
		accept_event()
		return
	if not event.pressed or event.ctrl_pressed or event.meta_pressed:
		return
	var step: Vector2 = Vector2.ZERO
	match event.keycode:
		KEY_TAB:
			if _go_on(-1 if event.shift_pressed else 1):
				accept_event()
			return
		KEY_ENTER, KEY_KP_ENTER:
			if chosen.size() == 1 and not event.echo:
				var key: String = chosen[0]
				var at: Vector2 = to_screen(area_of(key).get_center()) if not key.begins_with("c:") else to_screen(along_way(cable_way(int(key.substr(2))), 0.5))
				if tool != Tool.HAND:
					used.emit(key, at, to_mm(at))
				elif key.begins_with("d:"):
					opened.emit(key.substr(2))
				else:
					menu_wanted.emit(key, at)
			elif chosen.is_empty() and tool in [Tool.WORDS, Tool.RING] and not event.echo:
				used.emit("", size * 0.5, middle())
			accept_event()
			return
		KEY_MENU:
			if chosen.size() >= 1:
				menu_wanted.emit(chosen[0], to_screen(area_of(chosen[0]).get_center()))
			accept_event()
			return
		KEY_LEFT:
			step = Vector2.LEFT
		KEY_RIGHT:
			step = Vector2.RIGHT
		KEY_UP:
			step = Vector2.UP
		KEY_DOWN:
			step = Vector2.DOWN
		KEY_PLUS, KEY_KP_ADD, KEY_EQUAL:
			zoom_to(zoom * 1.2, size * 0.5)
			accept_event()
			return
		KEY_MINUS, KEY_KP_SUBTRACT:
			zoom_to(zoom / 1.2, size * 0.5)
			accept_event()
			return
	if step == Vector2.ZERO:
		return
	accept_event()
	if chosen.is_empty() or tool != Tool.HAND:
		_ground.position -= step * 60.0
		_hold_view()
		return
	_held = _with_what_is_inside(chosen)
	_shift = _snapped(step * (1.0 if event.alt_pressed else SQUARE), event.alt_pressed)
	_let_go()


## The next thing on the sheet, in the order they were put there. False when there is no next one, and the focus goes on to the papers.
func _go_on(way: int) -> bool:
	var keys: Array[String] = all_keys()
	for id: int in _cables:
		keys.append("c:%d" % id)
	var at: int = keys.find(chosen[0]) if chosen.size() == 1 else (-1 if way > 0 else keys.size())
	at += way
	if at < 0 or at >= keys.size():
		choose([] as Array[String])
		return false
	choose([keys[at]] as Array[String])
	bring_in(keys[at])
	return true


## Move the paper so that this can be seen.
func bring_in(key: String) -> void:
	var centre: Vector2 = to_screen(area_of(key).get_center() if not key.begins_with("c:") else along_way(cable_way(int(key.substr(2))), 0.5))
	var inside := Rect2(Vector2(330, 130), size - Vector2(330 + 420, 130 + 120))
	if inside.has_point(centre):
		return
	_ground.position += centre.clamp(inside.position, inside.end) - centre
	_hold_view()


func _notification(what: int) -> void:
	if what == NOTIFICATION_MOUSE_EXIT and _hover != "":
		_hover = ""
		_over.queue_redraw()
	elif what == NOTIFICATION_FOCUS_EXIT:
		_space = false
		_over.queue_redraw()
	elif what == NOTIFICATION_FOCUS_ENTER:
		_over.queue_redraw()


# ---------------------------------------------------------------------------
# Drawing

static func seed_of(device_id: String) -> int:
	return absi(hash(device_id)) % 90000 + 7


## The size of writing that is `high` millimetres on the paper, never too small to read.
func letters(high: float, least: int = 14, most: int = 60) -> int:
	return clampi(roundi(high * zoom), least, most)


## What stands under a device besides its name: the address people would ask for it by.
static func address_line(device: Dictionary) -> String:
	if not (device.get("own", {}) as Dictionary).is_empty():
		return with_length(device["own"] as Dictionary)
	if not str(device.get("kind", "")) in ["pc", "server", "card"]:
		return ""
	for port: Dictionary in (device["ports"] as Dictionary).values():
		if str(port["ip"]) != "":
			return with_length(port)
	return ""


## What a router has on one of its ports: its address there, or one for each network that shares the cable, with the tag it goes with.
static func addresses_on(router: Dictionary, port_name: String) -> PackedStringArray:
	var out := PackedStringArray()
	var nets: Array = (router.get("nets", []) as Array).filter(func(net: Dictionary) -> bool: return str(net["ip"]) != "" and (net["ports"] as Array).has(port_name))
	if nets.is_empty() or not nets.any(func(net: Dictionary) -> bool: return int(net["tag"]) > 0):
		var port: Dictionary = (router["ports"] as Dictionary)[port_name]
		return PackedStringArray([with_length(port)]) if str(port["ip"]) != "" else out
	for net: Dictionary in nets.slice(0, NETS_SHOWN if nets.size() > NETS_SHOWN + 1 else nets.size()):
		out.append(("VLAN %d: " % int(net["tag"]) if int(net["tag"]) > 0 else "no tag: ") + with_length(net))
	if nets.size() > out.size():
		out.append("and %d more" % (nets.size() - out.size()))
	return out


static func with_length(port: Dictionary) -> String:
	var bits: int = 0
	for part: String in str(port["mask"]).split("."):
		var left: int = int(part)
		while left > 0:
			bits += left & 1
			left >>= 1
	return "%s/%d" % [port["ip"], bits]


## The paper and all that stands on it. It moves as a whole, and is only drawn again when something on it changes or one goes nearer.
class Ground:
	extends Control

	var _of: SheetCanvas

	func _init(of: SheetCanvas) -> void:
		_of = of
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var z: float = _of.zoom
		var whole := Rect2(Vector2.ZERO, _of.sheet * z)
		draw_rect(Rect2(whole.position + Vector2(7, 9), whole.size), Color(0.08, 0.06, 0.04, 0.42))
		draw_rect(whole, SheetCanvas.PAPER)
		_grid(whole, z)
		_folds(whole, z)
		_ring_of_coffee(z)
		_title_block(z)
		for frame: Dictionary in _of._lab().get("frames", []) as Array:
			_frame(frame, z)
		for id: int in _of._cables:
			_cable(id, z)
		for id: String in _of._lab().get("places", {}) as Dictionary:
			if _of.devices().has(id):
				_device(id, z)
		_ends(z)
		for text: Dictionary in _of._lab().get("texts", []) as Array:
			_text(text, z)
		draw_rect(whole, Color(SheetCanvas.Pen.INK_BLACK, 0.5), false, 1.0)

	func _grid(whole: Rect2, z: float) -> void:
		# From far away only every other line, or the paper turns grey.
		var step: float = SheetCanvas.SQUARE * (2.0 if z < 1.6 else 1.0)
		# On whole pixels, or some of the lines are lost between two.
		var wide: float = maxf(1.0, roundf(0.16 * z))
		var x: float = step
		while x < _of.sheet.x:
			draw_rect(Rect2(roundf(x * z), 0, wide, whole.end.y), SheetCanvas.LINE)
			x += step
		var y: float = step
		while y < _of.sheet.y:
			draw_rect(Rect2(0, roundf(y * z), whole.end.x, wide), SheetCanvas.LINE)
			y += step

	## It came folded, twice each way, and it has not been quite flat since: the light falls on one side of a fold and not on the other.
	func _folds(whole: Rect2, z: float) -> void:
		for share: float in [0.25, 0.5, 0.75]:
			var x: float = roundf((_of.sheet.x * share + 47.0) * z)
			var y: float = roundf((_of.sheet.y * share + 38.0) * z)
			for step: int in 4:
				var wide: float = (6.0 - 1.5 * float(step)) * z
				draw_rect(Rect2(x, 0, wide, whole.size.y), Color(0.30, 0.25, 0.16, 0.022))
				draw_rect(Rect2(0, y, whole.size.x, wide), Color(0.30, 0.25, 0.16, 0.022))
			draw_rect(Rect2(x - 1.5, 0, 1.5, whole.size.y), Color(1, 1, 0.97, 0.55))
			draw_rect(Rect2(0, y - 1.5, whole.size.x, 1.5), Color(1, 1, 0.97, 0.55))

	## Somebody has had their mug on it.
	func _ring_of_coffee(z: float) -> void:
		var at: Vector2 = (_of.sheet * 0.5 + Vector2(118.0, 58.0)) * z
		var brown := Color(0.42, 0.27, 0.13, 0.17)
		draw_arc(at, 41.0 * z, 0.5, 5.6, 90, brown, 2.3 * z, true)
		draw_arc(at + Vector2(0.6, 0.4) * z, 42.3 * z, 0.2, 5.9, 90, Color(brown, 0.24), 0.5 * z, true)
		draw_circle(at + Vector2(52, 17) * z, 1.5 * z, brown, true, -1.0, true)
		draw_circle(at + Vector2(56, 24) * z, 0.8 * z, brown, true, -1.0, true)

	## Down in the corner, as on every drawing: what it is.
	func _title_block(z: float) -> void:
		var area := Rect2((_of.sheet - Vector2(150, 30)) * z, Vector2(142, 22) * z)
		SheetCanvas.Pen.box(self, area, SheetCanvas.Pen.INK_BLUE, clampf(0.5 * z, 1.0, 3.0), 77)
		if _of.sheet_name != "":
			SheetCanvas.Pen.write(self, area.position + Vector2(5, 14.5) * z, _of.sheet_name.left(34), roundi(9.0 * z), SheetCanvas.Pen.INK_BLUE, "pen")

	func _frame(frame: Dictionary, z: float) -> void:
		var key: String = "f:%d" % int(frame["id"])
		var area: Rect2 = _of.area_of(key)
		var ink: Color = SheetCanvas.Pen.INK_BLUE
		var line_seed: int = 400 + int(frame["id"]) * 53
		var r: float = minf(minf(area.size.x, area.size.y) * 0.22, 14.0)
		var points := PackedVector2Array()
		for corner: Array in [[Vector2(area.position.x + r, area.position.y + r), PI], [Vector2(area.end.x - r, area.position.y + r), PI * 1.5],
				[Vector2(area.end.x - r, area.end.y - r), 0.0], [Vector2(area.position.x + r, area.end.y - r), PI * 0.5]]:
			for i: int in 5:
				points.append(((corner[0] as Vector2) + Vector2.from_angle(float(corner[1]) + PI * 0.5 * float(i) / 4.0) * r) * z)
		points.append(points[0] + Vector2(2.5, -11))
		SheetCanvas.Pen.line(self, points, Color(ink, 0.8), clampf(0.55 * z, 1.2, 3.2), line_seed, 1.0)
		SheetCanvas.Pen.write(self, (area.position + Vector2(3, -2.4)) * z, str(frame["name"]), _of.letters(7.0, 15), ink, "pen")

	func _cable(id: int, z: float) -> void:
		var cable: Dictionary = _of._cables[id]
		var points := PackedVector2Array()
		for point: Vector2 in cable["points"] as PackedVector2Array:
			points.append(point * z)
		var wide: float = clampf(0.75 * z, 1.4, 4.0)
		draw_polyline(points, SheetCanvas.PAPER, wide + 3.0, true)
		draw_polyline(points, SheetCanvas.Pen.INK_BLACK, wide, true)
		for end: String in ["a", "b"]:
			var port_id: String = str(cable[end])
			var port: Dictionary = _of.port(port_id)
			var at: Vector2 = points[0] if end == "a" else points[-1]
			var r: float = clampf(1.25 * z, 3.4, 8.0)
			draw_circle(at, r + 1.6, SheetCanvas.PAPER, true, -1.0, true)
			if bool(port.get("lit", false)):
				draw_circle(at, r, SheetCanvas.LINKED, true, -1.0, true)
			else:
				SheetCanvas.Pen.cross(self, at, r * 1.05, SheetCanvas.Pen.RED_PEN, clampf(0.55 * z, 1.4, 3.4), id * 7)

	## What stands beside each socket that is used: its name, and a router's address in it. A thing with one socket needs none. They stand beside the
	## cable, as near the socket as there is room.
	func _ends(z: float) -> void:
		_of._ends = {}
		if z < 1.35:
			return
		var font: Font = SheetCanvas.Paper.ui_font()
		var px: int = _of.letters(3.7, 13, 24)
		var taken: Array[Rect2] = []
		var at_device: Dictionary = {}
		for id: String in _of._lab().get("places", {}) as Dictionary:
			var its: Rect2 = _of.area_of("d:" + id)
			taken.append(Rect2(its.position * z, its.size * z))
			if _of.devices().has(id):
				taken.append(_under(id, z))
		for cable: Dictionary in _of._cables.values():
			for end: String in ["a", "b"]:
				(at_device.get_or_add(str(cable[end]).get_slice("/", 0), []) as Array).append(cable["points"])
		for cable: Dictionary in _of._cables.values():
			for end: String in ["a", "b"]:
				var port_id: String = str(cable[end])
				var its: Dictionary = _of.devices()[port_id.get_slice("/", 0)]
				if (its["ports"] as Dictionary).size() == 1:
					continue
				var rows: PackedStringArray = [str(_of.label_of.call(port_id))]
				if str(its["kind"]) in ["router", "nat_router"] and z >= 1.9:
					rows.append_array(SheetCanvas.addresses_on(its, port_id.get_slice("/", 1)))
				var wide: float = 0.0
				for row: String in rows:
					wide = maxf(wide, font.get_string_size(row, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x)
				var box := Vector2(wide + 6.0, float(rows.size()) * float(px) * 1.22 + 2.0)
				var area: Rect2 = _beside(cable["points"] as PackedVector2Array, end == "a", box, z, taken, at_device[port_id.get_slice("/", 0)] as Array)
				taken.append(area)
				_of._ends[port_id] = area
				draw_rect(area, Color(SheetCanvas.PAPER, 0.8))
				for i: int in rows.size():
					draw_string(font, area.position + Vector2(3.0, float(px) * (1.0 + 1.22 * float(i))), rows[i], HORIZONTAL_ALIGNMENT_LEFT, -1, px, SheetCanvas.Pen.INK_BLACK if i == 0 else SheetCanvas.Pen.INK_BLUE)

	func _beside(points: PackedVector2Array, from_first: bool, box: Vector2, z: float, taken: Array[Rect2], near: Array) -> Rect2:
		var long: float = maxf(points[0].distance_to(points[-1]) * z, 1.0)
		var along: Vector2 = (points[-1] - points[0]).normalized()
		var reach: float = absf(along.x) * box.x * 0.5 + absf(along.y) * box.y * 0.5
		var best := Rect2()
		for go: int in 5:
			var share: float = minf((reach + 7.0 + float(go) * 16.0) / long, 0.5)
			var on: Vector2 = SheetCanvas.along_way(points, share if from_first else 1.0 - share) * z
			for side: float in [-1.0, 1.0]:
				var out: Vector2 = Vector2(-along.y, along.x) * side * (1.0 if along.x >= 0.0 else -1.0)
				var centre: Vector2 = on + out * (absf(out.x) * box.x * 0.5 + absf(out.y) * box.y * 0.5 + 11.0)
				var area := Rect2((centre - box * 0.5).round(), box)
				if best.size == Vector2.ZERO:
					best = area
				if taken.any(func(other: Rect2) -> bool: return other.intersects(area)):
					continue
				if near.any(func(way: PackedVector2Array) -> bool: return _crosses(way[0] * z, way[-1] * z, area)):
					continue
				return area
		return best

	func _crosses(from: Vector2, to: Vector2, area: Rect2) -> bool:
		return area.has_point(from) or Geometry2D.segment_intersects_segment(from, to, area.position, area.end) != null \
				or Geometry2D.segment_intersects_segment(from, to, Vector2(area.end.x, area.position.y), Vector2(area.position.x, area.end.y)) != null

	## Where the name of a device stands, and its address.
	func _under(id: String, z: float) -> Rect2:
		var device: Dictionary = _of.devices()[id]
		var area: Rect2 = _of.area_of("d:" + id)
		var px: float = float(_of.letters(SheetCanvas.NAME, 15))
		var wide: float = SheetCanvas.Pen.width_of(str(device["name"]), int(px))
		var high: float = px * 1.3
		var address: String = SheetCanvas.address_line(device)
		if address != "":
			var small: int = _of.letters(3.9, 13, 26)
			wide = maxf(wide, SheetCanvas.Paper.ui_font().get_string_size(address, HORIZONTAL_ALIGNMENT_LEFT, -1, small).x)
			high += float(small) * 1.25
		return Rect2(area.get_center().x * z - wide * 0.5 - 3.0, _low(device, area) * z, wide + 6.0, high)

	## The lower edge of its drawing.
	func _low(device: Dictionary, area: Rect2) -> float:
		return area.position.y + GearDrawing.low_of(GearDrawing.kind_of(device))

	func _device(id: String, z: float) -> void:
		var device: Dictionary = _of.devices()[id]
		var area: Rect2 = _of.area_of("d:" + id)
		var ink: Color = SheetCanvas.Pen.INK_BLACK
		GearDrawing.draw(self, GearDrawing.kind_of(device), Rect2(area.position * z, area.size * z), SheetCanvas.seed_of(id), ink)
		if not bool(device.get("powered", true)):
			var font: Font = SheetCanvas.Paper.ui_font()
			var small: int = _of.letters(4.0, 13, 24)
			var wide_off: float = font.get_string_size("off", HORIZONTAL_ALIGNMENT_LEFT, -1, small).x
			var at := Vector2(area.end.x * z - wide_off - 6.0, area.position.y * z - 2.0)
			draw_rect(Rect2(at - Vector2(3, small), Vector2(wide_off + 6.0, float(small) * 1.35)), SheetCanvas.PAPER)
			draw_string(font, at, "off", HORIZONTAL_ALIGNMENT_LEFT, -1, small, SheetCanvas.Pen.RED_PEN)
		var middle_x: float = area.get_center().x * z
		var px: int = _of.letters(SheetCanvas.NAME, 15)
		var called: String = str(device["name"])
		var wide: float = SheetCanvas.Pen.width_of(called, px)
		var y: float = _low(device, area) * z + float(px) * 1.02
		draw_rect(Rect2(middle_x - wide * 0.5 - 3.0, y - float(px) * 0.86, wide + 6.0, float(px) * 1.14), Color(SheetCanvas.PAPER, 0.86))
		SheetCanvas.Pen.write(self, Vector2(middle_x - wide * 0.5, y), called, px, ink, "pen", 0.6)
		var address: String = SheetCanvas.address_line(device)
		if address != "" and z >= 1.35:
			var mono: Font = SheetCanvas.Paper.ui_font()
			var small: int = _of.letters(3.9, 13, 26)
			var its: float = mono.get_string_size(address, HORIZONTAL_ALIGNMENT_LEFT, -1, small).x
			draw_rect(Rect2(middle_x - its * 0.5 - 3.0, y + float(px) * 0.26, its + 6.0, float(small) * 1.25), Color(SheetCanvas.PAPER, 0.86))
			draw_string(mono, Vector2(middle_x - its * 0.5, y + float(px) * 0.26 + float(small)), address, HORIZONTAL_ALIGNMENT_LEFT, -1, small, SheetCanvas.Pen.INK_BLUE)

	func _text(text: Dictionary, z: float) -> void:
		var at: Vector2 = _of.area_of("t:%d" % int(text["id"])).position + Vector2(1, 6)
		for row: String in str(text["text"]).split("\n"):
			SheetCanvas.Pen.write(self, at * z, row, _of.letters(7.0, 14), SheetCanvas.Pen.INK_BLUE, "pen")
			at.y += 8.0


func port(port_id: String) -> Dictionary:
	return ((devices().get(port_id.get_slice("/", 0), {}) as Dictionary).get("ports", {}) as Dictionary).get(port_id.get_slice("/", 1), {}) as Dictionary


## What the hand does and what is being told: rings, the loose end, and the message on its way.
class Over:
	extends Control

	const MARKER := Color(0.93, 0.66, 0.20, 0.55)

	var _of: SheetCanvas

	func _init(of: SheetCanvas) -> void:
		_of = of
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	func _draw() -> void:
		for key: String in _of.chosen:
			_mark(key, SheetCanvas.Pen.INK_BLUE, 2.4)
		if _of._hover != "" and not _of.chosen.has(_of._hover) and _of._press.is_empty():
			_mark(_of._hover, Color(SheetCanvas.Pen.INK_BLUE, 0.45), 1.4)
		for about: Variant in _of.pointed:
			var id: String = str(about).get_slice("/", 0)
			if _of.has("d:" + id):
				var ring: Rect2 = _screen(_of.area_of("d:" + id).grow(6.0))
				SheetCanvas.Pen.ring(self, ring, SheetCanvas.Pen.RED_PEN, 2.6, SheetCanvas.seed_of(id))
		for passed: Dictionary in _of.trail:
			_passed(passed)
		if _of._ring.size != Vector2.ZERO:
			var area: Rect2 = _screen(_of._ring)
			if _of.tool == SheetCanvas.Tool.RING:
				SheetCanvas.Pen.box(self, area, SheetCanvas.Pen.INK_BLUE, 2.0, 5)
			else:
				_dashed(PackedVector2Array([area.position, Vector2(area.end.x, area.position.y), area.end, Vector2(area.position.x, area.end.y), area.position]))
		_loose_end()
		if not _of.message.is_empty():
			_message()

	func _screen(area: Rect2) -> Rect2:
		return Rect2(_of.to_screen(area.position), area.size * _of.zoom)

	func _dashed(points: PackedVector2Array) -> void:
		for i: int in points.size() - 1:
			draw_dashed_line(points[i], points[i + 1], SheetCanvas.Pen.INK_BLUE, 1.8, 7.0)

	func _mark(key: String, ink: Color, wide: float) -> void:
		if not _of.has(key):
			return
		if key.begins_with("c:"):
			var points := PackedVector2Array()
			for point: Vector2 in _of.cable_way(int(key.substr(2))):
				points.append(_of.to_screen(point))
			if points.size() > 1:
				draw_polyline(points, Color(ink, ink.a * 0.45), wide * 4.0, true)
			return
		# Four corners, the way one marks what is to be cut out.
		var area: Rect2 = _screen(_of.area_of(key)).grow(6.0)
		if key.begins_with("d:"):
			area = area.grow_side(SIDE_BOTTOM, float(_of.letters(SheetCanvas.NAME, 15)) * 1.2)
		var arm: float = minf(minf(area.size.x, area.size.y) * 0.28, 20.0)
		for corner: Array in [[area.position, Vector2(1, 1)], [Vector2(area.end.x, area.position.y), Vector2(-1, 1)], [area.end, Vector2(-1, -1)], [Vector2(area.position.x, area.end.y), Vector2(1, -1)]]:
			var at: Vector2 = corner[0]
			var way: Vector2 = corner[1]
			draw_polyline(PackedVector2Array([at + Vector2(way.x * arm, 0), at, at + Vector2(0, way.y * arm)]), ink, wide, true)

	func _loose_end() -> void:
		var from: String = _of.loose_from
		var to: Vector2 = _of._at
		if from == "":
			if _of._press.is_empty() or not bool(_of._press.get("moved", false)) or not _of.tool in [SheetCanvas.Tool.CABLE, SheetCanvas.Tool.PING] or not str(_of._press["key"]).begins_with("d:"):
				return
			from = str(_of._press["key"]).substr(2)
		_mark("d:" + from.get_slice("/", 0), SheetCanvas.Pen.INK_BLUE, 2.6)
		var centre: Vector2 = _of.to_screen(_of.place_of(from.get_slice("/", 0)))
		if _of.tool == SheetCanvas.Tool.PING:
			draw_dashed_line(centre, to, SheetCanvas.Pen.INK_BLUE, 2.0, 9.0)
			_envelope(to + Vector2(20, 20), false)
			return
		var points: PackedVector2Array = PackedVector2Array([centre, (centre + to) * 0.5 + Vector2(0, minf(centre.distance_to(to) * 0.12, 60.0)), to])
		draw_polyline(SheetCanvas.Pen.curve(points, 3, 0.4), SheetCanvas.Pen.INK_BLACK, clampf(0.75 * _of.zoom, 1.6, 4.0), true)
		# The plug in the hand.
		draw_rect(Rect2(to - Vector2(6, 5), Vector2(12, 10)), GearDrawing.FILL)
		draw_rect(Rect2(to - Vector2(6, 5), Vector2(12, 10)), SheetCanvas.Pen.INK_BLACK, false, 1.6)

	## Marker over what the message has passed, with arrows for which way it went. The way back runs beside the way there.
	func _passed(passed: Dictionary) -> void:
		var from: String = str(passed["from"])
		var back: bool = bool(passed["back"])
		var points := PackedVector2Array()
		var until: float = float(passed.get("t", 1.0))
		for i: int in 13:
			points.append(_of.to_screen(_of.on_cable(int(passed["cable"]), from, until * float(i) / 12.0)))
		if points[0].distance_to(points[-1]) < 2.0:
			return
		var aside: Vector2 = (points[-1] - points[0]).normalized().orthogonal() * -6.0
		for i: int in points.size():
			points[i] += aside
		var ink: Color = Color(SheetCanvas.Pen.INK_BLUE, 0.6) if back else MARKER
		draw_polyline(points, ink, 5.0, true)
		if until > 0.7:
			var tip: Vector2 = points[8]
			var way: Vector2 = (points[8] - points[6]).normalized()
			draw_colored_polygon(PackedVector2Array([tip + way * 11.0, tip - way * 7.0 + way.orthogonal() * 9.0, tip - way * 7.0 - way.orthogonal() * 9.0]), Color(ink, 0.95))

	func _message() -> void:
		var now: Dictionary = _of.message
		var at: Vector2
		if now.has("cable"):
			at = _of.to_screen(_of.on_cable(int(now["cable"]), str(now["from"]), float(now["t"])))
		else:
			var area: Rect2 = _screen(_of.area_of("d:" + str(now["device"])))
			at = Vector2(area.get_center().x, area.position.y - 4.0)
		_envelope(at, bool(now.get("back", false)))
		if bool(now.get("stopped", false)):
			SheetCanvas.Pen.cross(self, at, 19.0, SheetCanvas.Pen.RED_PEN, 4.4, 9)

	func _envelope(at: Vector2, back: bool) -> void:
		var half := Vector2(19, 12.5)
		var area := Rect2(at - half, half * 2.0)
		draw_rect(Rect2(area.position + Vector2(3, 4), area.size), Color(0, 0, 0, 0.28))
		draw_rect(area, Color("fbf8ee"))
		SheetCanvas.Pen.box(self, area, SheetCanvas.Pen.INK_BLACK, 2.0, 21)
		if back:
			# The answer: it has a tick on it.
			SheetCanvas.Pen.tick(self, at - Vector2(10, 9), 19.0, SheetCanvas.LINKED, 3.0)
		else:
			draw_polyline(PackedVector2Array([area.position + Vector2(1, 1), at + Vector2(0, 3), Vector2(area.end.x - 1.0, area.position.y + 1.0)]), SheetCanvas.Pen.INK_BLACK, 1.7, true)
