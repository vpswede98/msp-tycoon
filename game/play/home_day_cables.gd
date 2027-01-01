class_name HomeDayCables
extends Node3D
## The cables that are put up at Sippbacken on the working day, and where they end. What hangs on the walls is drawn from the state, along the ways that the room has
## marked, on the hooks that are in the room and hidden until then. Every fixed cable ends in a socket of its own, in a row under the shelf in the lift room or beside
## the panel under the desk, so what is plugged in where is done with ordinary short cables. It decides nothing.

const END := "res://assets/models/home_end.glb"
const GREY := Color("9da2a4")
const THICK := 0.0029
## The ends in the lift room, from the left: x. They sit under the shelf, on the wall.
const ROW: Dictionary[String, float] = {"ha_run1": 1.70, "ha_run2": 1.80, "air": 1.92, "alarm": 2.04, "lift": 2.16}
const ROW_AT := Vector3(0, 0.930, -2.298)     ## so far below the shelf that it is seen by somebody who stands there
const DESK: Dictionary[String, Vector3] = {"ha_run1": Vector3(1.565, 0.36, 0.052), "ha_run2": Vector3(1.635, 0.36, 0.052)}
## Which way each piece goes, and to which of its points.
const WAY_OF: Dictionary[String, String] = {"radio": "DayRoom", "ceiling": "Corridor", "high": "Corridor", "low": "Corridor"}

var _room: Node3D
var _words: Dictionary
var _font: Font
var _drawn: Dictionary[String, Dictionary] = {}      ## what hangs there: id -> {"how", "node", "ends"}
var _free: CableRun                                   ## what is being pulled or walked with, as far as it has been laid


func setup(room: Node3D, words: Dictionary) -> void:
	_room = room
	_words = words
	for label: Node in room.find_children("Whose", "Label3D", true, false):
		_font = (label as Label3D).font
	_free = _tube("Laid")


func _tube(called: String) -> CableRun:
	var tube := CableRun.new()
	tube.name = called
	tube.radius = THICK
	tube.colour = GREY
	add_child(tube)
	return tube


# ---------------------------------------------------------------------------
# The ways

func _points(way: String) -> Array[Vector3]:
	var out: Array[Vector3] = []
	for point: Node in _room.get_node("Ways/" + way).get_children():
		if point is Marker3D:
			out.append((point as Marker3D).position)
	return out


## Under the shelf, out to the left of it and up to where the hooks begin.
func _from_the_row(id: String) -> Array[Vector3]:
	var x: float = ROW[id]
	return [Vector3(x, ROW_AT.y + 0.036, -2.290), Vector3(x - 0.03, ROW_AT.y + 0.062, -2.290), Vector3(1.42, ROW_AT.y + 0.070, -2.288), Vector3(1.365, 1.300, -2.284)]


## The points of a cable from its end in the lift room to the other one, and the hooks it hangs on: [points, [hook nodes]].
func way_of(id: String, how: String) -> Array:
	var out: Array[Vector3] = []
	var hooks: Array[String] = []
	var aside: float = 0.012 if id == "ha_run2" else 0.0
	match how:
		"pipe", "pipe_lift":
			var way: Array[Vector3] = _points("Office")
			out = _from_the_row(id) + (way.slice(2, 12) as Array[Vector3]) + _to_the_desk(id)
			hooks = _hooks("Office", 3, 12)
		"drill":
			var way: Array[Vector3] = _points("Office")
			out = _from_the_row(id) + (way.slice(2, 6) as Array[Vector3]) + ([Vector3(1.32, 1.75, -0.285), HOLE - Vector3(0, 0, 0.17), HOLE + Vector3(0, 0, 0.17), Vector3(1.27, 1.22, 0.075), way[11]] as Array[Vector3]) + _to_the_desk(id)
			hooks = _hooks("Office", 3, 6) + _hooks("Office", 12, 12)
		"floor":
			var way: Array[Vector3] = _points("Floor")
			way.reverse()
			out = ([Vector3(ROW[id], ROW_AT.y - 0.036, -2.290), Vector3(ROW[id], 0.40, -2.284), Vector3(ROW[id] - 0.10, 0.012, -2.24)] as Array[Vector3]) + (way.slice(1, 10) as Array[Vector3])
			out.append_array([Vector3(1.30, 0.012, 0.12), DESK[id] + Vector3(0, -0.10, 0.02), DESK[id] + Vector3(0, -0.036, 0.010)] as Array[Vector3])
		"radio":
			var way: Array[Vector3] = _points("DayRoom")
			out = _from_the_row("air") + (way.slice(2, 15) as Array[Vector3])
			hooks = _hooks("DayRoom", 3, 15)
		"ceiling":
			out = _from_the_row("air") + (_points("Corridor").slice(2, 12) as Array[Vector3])
			hooks = _hooks("Corridor", 3, 12)
		"high", "low":
			out = _from_the_row("air") + (_points("Corridor").slice(2, 10) as Array[Vector3])
			out.append_array([Vector3(1.02, 2.37, -6.80), Vector3(0.45, 2.372, -6.79), Vector3(-0.45, 2.372, -6.77), Vector3(-1.05, 2.365, -6.75)] as Array[Vector3])
			if how == "low":
				out.append_array([Vector3(-1.068, 1.90, -6.75), Vector3(-1.068, 1.10, -6.75)] as Array[Vector3])
			hooks = _hooks("Corridor", 3, 10)
		"line":
			var way: Array[Vector3] = _points("Alarm")
			if id == "alarm":
				out = way.slice(1, 6)
			else:
				out = [Vector3(2.945, 1.045, -0.94), Vector3(2.945, 1.030, -1.10), Vector3(3.10, 1.030, -1.225), Vector3(3.172, 1.12, -1.25), Vector3(3.172, 1.80, -1.27)] as Array[Vector3]
				for point: Vector3 in way.slice(2, 6):
					out.append(point + Vector3(0, 0.008, 0))
			out.append_array([Vector3(2.52, 1.16, -2.285), Vector3(2.44, ROW_AT.y + 0.075, -2.290), Vector3(ROW[id] + 0.03, ROW_AT.y + 0.062, -2.290), Vector3(ROW[id], ROW_AT.y + 0.036, -2.290)] as Array[Vector3])
			hooks = _hooks("Alarm", 3, 6)
	if aside != 0.0:
		for i: int in range(4, out.size() - 3):
			out[i] += Vector3(aside, -aside, aside * 0.5)
	return [PackedVector3Array(out), hooks]


## Where a new hole goes through the wall, in the middle of it.
const HOLE := Vector3(1.36, 1.40, -0.10)


func _to_the_desk(id: String) -> Array[Vector3]:
	var there: Vector3 = DESK[id]
	return [Vector3(1.268, 0.56, 0.078), Vector3(1.36, 0.470, 0.074), Vector3(there.x - 0.04, 0.455, 0.070), there + Vector3(0, 0.040, 0.010)]


func _hooks(way: String, first: int, last: int) -> Array[String]:
	var out: Array[String] = []
	for i: int in range(first, last + 1):
		if _room.has_node("Ways/%s/Hook%02d" % [way, i]):
			out.append("Ways/%s/Hook%02d" % [way, i])
	return out


# ---------------------------------------------------------------------------
# What hangs there

## `now` is what there is according to the state: id -> how. `devices` gives the views whose sockets are led out to the row.
func show_what_hangs(now: Dictionary, devices: Dictionary) -> void:
	for id: String in _drawn.keys():
		if str(now.get(id, "")) != str(_drawn[id]["how"]):
			_take_down(id, devices)
	for id: String in now:
		if not _drawn.has(id):
			_put_up(id, str(now[id]), devices)
	_show_hooks([])


func hangs(id: String) -> bool:
	return _drawn.has(id)


func _put_up(id: String, how: String, devices: Dictionary) -> void:
	var tube: CableRun = _tube(id)
	var way: Array = way_of(id, how)
	var points: PackedVector3Array = way[0]
	var port: String = {"air": "ha_air/lan1", "alarm": "ha_alarm/eth0", "lift": "ha_lift/eth0"}.get(id, "")
	var ends: Array[Node3D] = [_end(id, Transform3D(Basis.IDENTITY, Vector3(ROW[id], ROW_AT.y, ROW_AT.z)), str(_words["labels"][id]))]
	if port == "":
		ends.append(_end(id + "Office", Transform3D(Basis.IDENTITY, DESK[id]), str(_words["labels"]["office1" if id == "ha_run1" else "office2"])))
		_make_run(id, ends)
	else:
		var view: DeviceView = devices[port.get_slice("/", 0)]
		var mouth: Transform3D = view.mouth(port.get_slice("/", 1))
		var by_it: PackedVector3Array = [mouth.origin + mouth.basis.z * 0.055, mouth.origin + mouth.basis.z * 0.022]
		_plug_in(tube, mouth)
		if id == "air":
			points.append_array(by_it)
		else:
			by_it.reverse()
			points = by_it + points
		view.lead_out(port.get_slice("/", 1), ends[0].find_child("Port_01", true, false) as Node3D)
	tube.points = points
	_drawn[id] = {"how": how, "node": tube, "ends": ends, "hooks": way[1], "port": port}


func _take_down(id: String, devices: Dictionary) -> void:
	var port: String = str(_drawn[id]["port"])
	if port != "":
		(devices[port.get_slice("/", 0)] as DeviceView).lead_out(port.get_slice("/", 1), null)
	(_drawn[id]["node"] as Node).queue_free()
	if has_node(NodePath("View_" + id)):
		get_node(NodePath("View_" + id)).queue_free()
	for end: Node3D in _drawn[id]["ends"]:
		end.queue_free()
	_drawn.erase(id)


## A plug that stays in, at the far end.
func _plug_in(tube: Node3D, mouth: Transform3D) -> void:
	var plug := (load(CableView.PLUG_SCENE) as PackedScene).instantiate() as Node3D
	tube.add_child(plug)
	plug.global_transform = mouth.translated_local(Vector3(0, 0, -CableView.SEAT_DEPTH))


func _end(called: String, at: Transform3D, label: String) -> Node3D:
	var end := (load(END) as PackedScene).instantiate() as Node3D
	end.name = "End_" + called
	add_child(end)
	end.global_transform = at
	var words := Label3D.new()
	words.name = "Words"
	words.text = label
	words.font = _font
	words.font_size = 48
	words.pixel_size = 0.0088 / 48.0
	words.modulate = Color("28406e")
	words.outline_size = 4
	words.outline_modulate = words.modulate
	words.shaded = true
	(end.find_child("Label", true, false) as Node3D).add_child(words)
	words.position = Vector3(0, 0, 0.0006)
	return end


## The new cable is one device with a socket at each end.
func _make_run(id: String, ends: Array[Node3D]) -> void:
	var view := DeviceView.new()
	view.name = "View_" + id
	view.device_id = id
	view.port_names = PackedStringArray(["lift", "office"])
	view.flag_offset = Vector3(ROW[id], ROW_AT.y + 0.05, ROW_AT.z + 0.03)
	(ends[1].find_child("Port_01", true, false) as Node3D).name = "Port_02"
	for end: Node3D in ends:
		remove_child(end)
		view.add_child(end)
	add_child(view)
	made_device.emit(view)


signal made_device(view: DeviceView)


## The hooks of what hangs there, and those that whoever walks with a cable has come to.
func _show_hooks(more: Array) -> void:
	var on: Array = more.duplicate()
	for id: String in _drawn:
		on.append_array(_drawn[id]["hooks"] as Array)
	for way: Node in _room.get_node("Ways").get_children():
		for hook: Node in way.get_children():
			if not hook is Marker3D:
				(hook as Node3D).visible = on.has("Ways/%s/%s" % [way.name, hook.name])


# ---------------------------------------------------------------------------
# What somebody walks with

## Laid as far as the point with this number. The rest of it is in the hand.
func lay(id: String, how: String, count: int) -> void:
	var way: Array = way_of(id, how)
	var points: PackedVector3Array = (way[0] as PackedVector3Array).slice(0, maxi(count, 0))
	_free.points = points
	var there: Array = (way[1] as Array).filter(func(path: String) -> bool:
		var hook: Vector3 = (_room.get_node(path) as Node3D).position
		return Array(points).any(func(point: Vector3) -> bool: return point.distance_to(hook) < 0.12))
	_show_hooks(there)


func lay_points(points: PackedVector3Array) -> void:
	_free.points = points


func lay_nothing() -> void:
	_free.points = PackedVector3Array()
	_show_hooks([])
