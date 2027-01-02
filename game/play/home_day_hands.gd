class_name HomeDayHands
extends RefCounted
## What the player does with the hands on the working day at Sippbacken: carries what stands in the hall to where it goes, plugs the power in, tapes the new cable to the
## old one and pulls it through the concrete, climbs the ladder, puts the screws in, and walks along the corridor with a cable that goes up on its hooks.
##
## A piece of work is a few of these after each other, and the host is asked when the last one is done: then it takes the time that stood there from the beginning.
## What was begun and not finished is not saved: it stands in the hall again. HomeDayPlay has the people, the clock and everything that is said.

const MODELS := "res://assets/models/"
const BOXES: Array[String] = ["box", "switch", "air"]
const DEVICE: Dictionary[String, String] = {"box": "ha_box", "switch": "ha_switch", "air": "ha_air"}
## In the hall, on the free floor beside the bench: [model, where, how it is turned in degrees, which way it leans].
const IN_THE_HALL: Dictionary[String, Array] = {
	"box": ["shop_box_router", Vector3(2.20, 0, 5.16), 14.0, 0.0], "switch": ["shop_box_switch", Vector3(2.27, 0, 5.52), -9.0, 0.0], "air": ["shop_box_router", Vector3(1.80, 0, 5.42), 41.0, 0.0],
	"reel": ["home_reel", Vector3(1.62, 0, 5.94), 63.0, 0.0], "cables": ["home_cables", Vector3(1.62, 0, 5.94), 20.0, 0.0],
	"ladder": ["home_ladder_shut", Vector3(2.62, 0, 6.40), 180.0, -9.5], "drill": ["home_drill", Vector3(2.12, 0, 6.02), 118.0, 0.0],
}
const REEL_IN_LIFT := Transform3D(Basis(Vector3(0.0, 0, -1), Vector3(0, 1, 0), Vector3(1, 0, 0.0)), Vector3(2.20, 0, -2.06))
## Where each thing stands when it is up. The wireless has its own, see _air_at().
const STANDS: Dictionary[String, Array] = {
	"box/shelf": [Vector3(1.78, 1.242, -2.150), 3.0], "box/office": [Vector3(2.375, 1.520, 0.205), -4.0],
	"switch/shelf": [Vector3(2.110, 1.242, -2.160), -2.0], "switch/beside": [Vector3(1.655, 0, 0.268), -5.0], "switch/over": [Vector3(1.430, 0, 0.268), 4.0],
}
## Where the power goes: [node, its socket, which adapter, the words for it, what the lead passes on its way].
const POWER: Dictionary[String, Array] = {
	"box/shelf": ["LiftRoom/MainsNorth", "Socket_2", "power_adapter_b", "north", [Vector3(1.500, 1.310, -2.270), Vector3(1.600, 1.262, -2.262)]],
	"box/office": ["Office/Strip", "Socket_8", "power_adapter_b", "strip", [Vector3(2.120, 0.230, 0.070), Vector3(2.172, 0.560, 0.062), Vector3(2.176, 1.20, 0.060), Vector3(2.22, 1.485, 0.075)]],
	"switch/shelf": ["LiftRoom/MainsEast", "Socket_1", "power_adapter_a", "east", [Vector3(3.158, 1.02, -1.500), Vector3(3.166, 1.20, -1.80), Vector3(3.160, 1.30, -2.20), Vector3(2.90, 1.27, -2.284), Vector3(2.44, 1.255, -2.275)]],
	"switch/beside": ["Office/Strip", "Socket_4", "power_adapter_a", "strip", [Vector3(1.865, 0.10, 0.080), Vector3(1.800, 0.006, 0.110)]],
	"switch/over": ["Office/Strip", "Socket_4", "power_adapter_a", "strip", [Vector3(1.865, 0.10, 0.080), Vector3(1.720, 0.006, 0.095), Vector3(1.580, 0.006, 0.100)]],
}
## Where something is put, held or begun: [where, how far beside it still counts, how far away].
const SPOTS: Dictionary[String, Array] = {
	"box/shelf": [Vector3(1.78, 1.30, -2.12), 0.14, 2.0], "switch/shelf": [Vector3(2.12, 1.30, -2.12), 0.14, 2.0], "box/office": [Vector3(2.375, 1.60, 0.20), 0.15, 2.2],
	"switch/beside": [Vector3(1.66, 0.05, 0.29), 0.10, 2.2], "switch/over": [Vector3(1.420, 0.05, 0.29), 0.10, 2.2], "plugs": [Vector3(1.420, 0.05, 0.32), 0.12, 2.2],
	"air/radio": [Vector3(-1.86, 0.93, 3.31), 0.18, 2.2], "air/radio_socket": [Vector3(-1.86, 0.96, 3.31), 0.16, 2.2], "air/ceiling": [Vector3(0.02, 2.36, -7.90), 0.24, 2.4], "air/high": [Vector3(-1.09, 2.02, -6.75), 0.22, 2.2],
	"air/low": [Vector3(-1.09, 0.70, -6.75), 0.20, 2.0], "ladder/ceiling": [Vector3(0.02, 0.06, -7.80), 0.36, 3.0], "ladder/high": [Vector3(-0.80, 0.06, -6.75), 0.34, 3.0],
	"reel/lift": [Vector3(2.20, 0.10, -2.02), 0.24, 2.4], "drill/office": [Vector3(1.36, 1.40, 0.06), 0.15, 2.0], "drill/lift": [Vector3(1.36, 1.40, -0.26), 0.15, 2.0],
	"pipe": [Vector3(1.62, 2.13, -0.28), 0.15, 2.4], "feed": [Vector3(1.62, 2.13, -0.28), 0.15, 2.4], "pull": [Vector3(1.62, 2.10, 0.09), 0.17, 2.4],
	"floor": [Vector3(1.10, 0.05, -1.05), 0.26, 2.4], "floor_end": [Vector3(1.55, 0.30, 0.12), 0.18, 2.2], "air_end": [Vector3.ZERO, 0.22, 2.4], "line_end": [Vector3(2.02, 0.95, -2.27), 0.20, 2.1],
	"climb": [Vector3.ZERO, 0.30, 2.0], "mains": [Vector3.ZERO, 0.10, 2.0],
}
const HELD_DOWN: Array[String] = ["pull", "feed", "air/ceiling", "air/high", "air/low", "drill/office", "drill/lift"]
## The ladder: where it stands, which way whoever climbs it stands from it.
const LADDER: Dictionary[String, Array] = {"ceiling": [Vector3(0.06, 0, -7.78), 0.0], "high": [Vector3(-0.74, 0, -6.62), 72.0]}
const TREAD := 0.235
const HIGHEST := 0.47
const IN_ARMS := Vector3(0.0, -0.37, -0.56)
const LADDER_IN_ARMS := Vector3(-0.06, -0.52, -0.60)
const REEL_IN_ARMS := Vector3(0.0, -0.60, -0.60)
const DRILL_IN_HAND := Vector3(0.17, -0.37, -0.50)
const SMALL_IN_HAND := Vector3(0.16, -0.15, -0.44)
const STROKES := 8
const STROKE := 0.62               ## seconds of pulling with one hand before the other takes over
const CATCHES: Array[int] = [3, 6]
const TOO_LONG := 1.1              ## seconds that somebody can go on pulling before the tape comes off
const SCREWS := 4
const SCREW := 1.25
const DRILLS := 5.0
const FIRST_CENTIMETRE := 1.3
const NEAR_THE_HOOK := 1.30
const UNDER_THE_DESK := Vector3(1.47, 0.12, 0.30)   ## what whoever goes down there looks at
const EYES_FROM_IT := 0.66
const GONE_FROM_IT := 1.6          ## metres on the floor, and whoever was down there has walked away
const LOOK_SPOTS: Array[String] = ["AirCeiling", "AirWallHigh", "AirWallLow"]

var has: String = ""               ## "", one of BOXES, "reel", "ladder", "drill", "adapter", "end" or "line"
var begun: Dictionary = {}         ## what has been begun: what -> {"how", "stage", ...}
var ladder_at: String = ""
var cables: HomeDayCables
var _p: HomeDayPlay
var _w: Dictionary
var _things: Dictionary[String, Node3D] = {}
var _spots: Dictionary[String, Interactable] = {}
var _takes: Dictionary[String, Interactable] = {}
var _held: Node3D
var _hold := Vector3.ZERO
var _turned: float = 0.0
var _small: DeskHands
var _on: float = 0.0
var _pulling: DeskHands
var _open_ladder: Node3D
var _leads: Dictionary[String, Array] = {}
var _end_view: CableView           ## the loose end, in the hand
var _line: String = ""             ## "alarm" or "lift", when it is one of those two that is in the hand
var _walks: Dictionary = {}        ## the cable that goes up while the player walks: {"id", "how", "at"}
var _pressed: String = ""          ## what the button is held down on
var _got: float = 0.0
var _caught: float = -1.0
var _caught_at: Array[int] = []
var _waits: float = 0.0
var _slack: float = 0.0
var _hole: Array[MeshInstance3D] = []
var _was_on_ladder: bool = false
var _went_down: bool = false       ## under the desk, for the switch, and not by a key


func _init(play: HomeDayPlay, words: Dictionary) -> void:
	_p = play
	_w = words


func say(key: String, values: Dictionary = {}) -> String:
	return _p.words_for(key, values)


# ---------------------------------------------------------------------------
# Coming and going

func enter() -> void:
	begun.clear()
	has = ""
	ladder_at = ""
	_walks = {}
	_pressed = ""
	_leads.clear()
	_hole.clear()
	_was_on_ladder = false
	_went_down = false
	for id: String in IN_THE_HALL:
		_make_thing(id)
	for id: String in SPOTS:
		_spots[id] = _spot("put", id, SPOTS[id][0], float(SPOTS[id][1]), float(SPOTS[id][2]))
		_spots[id].goes_first = 2
	_open_ladder = _model("home_ladder")
	_p.room.add_child(_open_ladder)
	_small = DeskHands.new()
	_p.room.add_child(_small)
	_pulling = DeskHands.new()
	_p.room.add_child(_pulling)
	for part: Array in [["LiftRoom/Later/Router", "box"], ["LiftRoom/Later/Switch", "switch"], ["DayRoom/Later/Air", "air"]]:
		var view := _p.room.get_node(part[0] as String) as Node3D
		view.reparent(_p.room)
		view.name = "Own" + (part[1] as String).capitalize()
		var page: Interactable = _spot("switch" if part[1] == "switch" else "router5", DEVICE[part[1]], Vector3(0, 0.03, 0), 0.10, 2.0 if part[1] != "air" else 2.6, view)
		page.name = "UsePage"
	cables = HomeDayCables.new()
	cables.name = "OwnCables"
	_p.room.add_child(cables)
	cables.setup(_p.room, _w)
	cables.made_device.connect(func(view: DeviceView) -> void:
		lets_be_reached(view)
		_p.add_device(view))
	_put_reel()


## Most sockets are down by the floor or up on a shelf, so whoever stands before them reaches a little further. They are small, and the box around them is looked at too.
static func lets_be_reached(view: DeviceView) -> void:
	for spot: Node in view.get_children():
		if spot is Interactable and (spot as Interactable).kind == "port":
			(spot as Interactable).goes_first = 1
			(spot as Interactable).reach = maxf((spot as Interactable).reach, 2.1)


func leave() -> void:
	_went_down = false
	_player().straighten()
	_player().carrying = false
	_player().heavy = false
	if _player().is_climbing():
		_player().stop_climbing()
	_things.clear()
	_spots.clear()
	_takes.clear()
	_held = null
	_end_view = null
	has = ""


func _player() -> Player:
	return _p._player


func _model(file: String) -> Node3D:
	return (load(MODELS + file + ".glb") as PackedScene).instantiate() as Node3D


## Something is held by the middle of a holder of its own, so that what is long can lie across the arms.
func _make_thing(id: String) -> void:
	var holder := Node3D.new()
	holder.name = "Own_" + id
	var model: Node3D = _model(IN_THE_HALL[id][0] as String)
	model.name = "Model"
	holder.add_child(model)
	_p.room.add_child(holder)
	_things[id] = holder
	_lay_in_the_hall(id)
	var high: Dictionary[String, float] = {"reel": 0.19, "ladder": 0.70, "drill": 0.10, "cables": 0.03}
	var spot: Interactable = _spot("take", id, Vector3(0, high.get(id, 0.06), 0), 0.20 if id != "ladder" else 0.26, 2.4, holder)
	spot.priority = 2
	_takes[id] = spot


func _lay_in_the_hall(id: String) -> void:
	var there: Array = IN_THE_HALL[id]
	_things[id].transform = Transform3D(Basis(Vector3.UP, deg_to_rad(float(there[2]))) * Basis(Vector3.RIGHT, deg_to_rad(float(there[3]))), there[1] as Vector3)
	if id == "ladder":
		(_things[id].get_node("Model") as Node3D).transform = Transform3D.IDENTITY


func _spot(kind: String, target: String, at: Vector3, radius: float, reach: float, parent: Node3D = null) -> Interactable:
	var spot := Interactable.new()
	spot.name = kind.capitalize() + target.replace("/", "_")
	spot.kind = kind
	spot.target = target
	spot.radius = radius
	spot.reach = reach
	(parent if parent != null else _p.room).add_child(spot)
	spot.position = at
	return spot


## The reel stands where the long cables begin once somebody has carried it there.
func _put_reel() -> void:
	if has == "reel":
		return
	if _reel_is_in_lift():
		_things["reel"].transform = REEL_IN_LIFT
	else:
		_lay_in_the_hall("reel")


var _reel_there: bool = false


func _reel_is_in_lift() -> bool:
	var its: Dictionary = _p.its()
	return _reel_there or not (its["runs"] as Array).is_empty() or str(how_of("air", str(its["at"]["air"])).get("room", "")) == "lift"


# ---------------------------------------------------------------------------
# What there is to do, as the host has it

## One way of doing one piece, or {} when it is not offered.
func how_of(what: String, how: String) -> Dictionary:
	for work: Dictionary in _p.its().get("works", []) as Array:
		if str(work["id"]) == what:
			for one: Dictionary in work["hows"] as Array:
				if str(one["id"]) == how:
					return one
	return {}


func _is_up(what: String) -> bool:
	return str(_p.its()["at"].get(what, "")) != ""


## What it costs, as it is told before it is begun: how long, and who takes the other end.
func cost(what: String, how: String) -> String:
	var one: Dictionary = how_of(what, how)
	if one.is_empty():
		return ""
	var out: String = _p.big(str(one["hours"])) + "."
	if bool(one["pull"]):
		out += " " + (say("with", {"who": _p.name_of(str(one["with"]))}) if str(one["with"]) != "" else say("alone", {"hours": _p.shortest(what, how)}) if _p.shortest(what, how) != "" else "")
	return out.strip_edges()


# ---------------------------------------------------------------------------
# What is there

## Everything as it is now: what stands in the hall, what is up, and what can be clicked.
func sync() -> void:
	var its: Dictionary = _p.its()
	var cable: String = str(its["cable"])
	_things["reel"].visible = cable == HomeDay.HERE
	_things["cables"].visible = cable != HomeDay.HERE
	_put_reel()
	for what: String in BOXES:
		if begun.has(what) and str(its["at"][what]) == str(begun[what]["how"]):
			begun.erase(what)
		_stand(what)
	_ladder()
	_show_power()
	var hangs: Dictionary = {}
	for run: Dictionary in its["runs"] as Array:
		hangs[str(run["id"])] = str(run["way"])
	if HomeDayCables.WAY_OF.has(str(its["at"]["air"])):
		hangs["air"] = str(its["at"]["air"])
	if str(its["alarm"]) != "":
		hangs["alarm"] = "line"
	if bool(its["lift"]):
		hangs["lift"] = "line"
	cables.show_what_hangs(hangs, _p._devices)
	_dead_cable()
	_show_hole((its["runs"] as Array).any(func(run: Dictionary) -> bool: return str(run["way"]) == "drill"))
	_which_can_be_clicked()


## The old telephone cable in the pipe came out with the first new one.
func _dead_cable() -> void:
	(_p.room.get_node("Office/DeadCable") as Node3D).visible = not (_p.its()["runs"] as Array).any(func(run: Dictionary) -> bool: return str(run["way"]).begins_with("pipe")) and not _is_pulling()


func _is_pulling() -> bool:
	return begun.has("through") and str(begun["through"]["stage"]) == "pull" and int(begun["through"]["got"]) > 0


func _show_hole(on: bool) -> void:
	if on and _hole.is_empty():
		for side: float in [1.0, -1.0]:
			var ring := MeshInstance3D.new()
			var disc := CylinderMesh.new()
			disc.top_radius = 0.0075
			disc.bottom_radius = 0.0095
			disc.height = 0.002
			ring.mesh = disc
			var dark := StandardMaterial3D.new()
			dark.albedo_color = Color("2b2926")
			dark.roughness = 1.0
			ring.material_override = dark
			_p.room.add_child(ring)
			ring.transform = Transform3D(Basis(Vector3.RIGHT, PI * 0.5 * side), Vector3(HomeDayCables.HOLE.x, HomeDayCables.HOLE.y, 0.051 if side > 0.0 else -0.251))
			_hole.append(ring)
	for ring: MeshInstance3D in _hole:
		ring.visible = on


func _view(what: String) -> DeviceView:
	return _p._devices[DEVICE[what]]


## Where it is, up or on its way there.
func _stand(what: String) -> void:
	var how: String = str(begun[what]["how"]) if begun.has(what) else str(_p.its()["at"][what])
	var view: DeviceView = _view(what)
	view.visible = how != ""
	if how == "":
		return
	if what == "air":
		view.transform = _air_at(how)
		# Its other sockets are up there with it. What is plugged in is the end of its cable.
		for port: String in view.port_names:
			if port != "lan1":
				(view.get_node("Port_" + port) as Interactable).enabled = how == "radio_socket"
	else:
		# In place of the old one it stands beside it until the last plug is over.
		var there: Array = STANDS[what + "/" + ("beside" if how == "over" and begun.has(what) else how)]
		view.transform = Transform3D(Basis(Vector3.UP, deg_to_rad(float(there[1]))), there[0] as Vector3)


static func _air_at(how: String) -> Transform3D:
	match how:
		"ceiling":
			return Transform3D(Basis(Vector3(0, 0, 1), Vector3(0, -1, 0), Vector3(1, 0, 0)), Vector3(0.02, 2.418, -7.90))
		"high":
			return Transform3D(Basis(Vector3(0, 0, 1), Vector3(1, 0, 0), Vector3(0, 1, 0)), Vector3(-1.097, 2.04, -6.75))
		"low":
			return Transform3D(Basis(Vector3(0, 0, 1), Vector3(1, 0, 0), Vector3(0, 1, 0)), Vector3(-1.097, 0.72, -6.75))
	return Transform3D(Basis(Vector3.UP, deg_to_rad(9.0)), Vector3(-1.85, 0.861, 3.29))


## The leads to the mains, for what stands there with its power in.
func _show_power() -> void:
	var wanted: Array[String] = []
	for what: String in ["box", "switch"]:
		var how: String = str(begun[what]["how"]) if begun.has(what) else str(_p.its()["at"][what])
		if how != "" and not (begun.has(what) and str(begun[what]["stage"]) == "mains"):
			wanted.append(what + "/" + ("beside" if how == "over" and begun.has(what) else how))
	for id: String in _leads.keys():
		if not wanted.has(id):
			for node: Node in _leads[id]:
				node.queue_free()
			_leads.erase(id)
	for id: String in wanted:
		if not _leads.has(id):
			_leads[id] = _make_lead(id)


func _mains(id: String) -> Transform3D:
	var node := _p.room.get_node(POWER[id][0] as String) as Node3D
	return (node.find_child(POWER[id][1] as String, true, false) as Node3D).global_transform.orthonormalized()


func _make_lead(id: String) -> Array:
	var adapter: Node3D = _model(POWER[id][2] as String)
	_p.room.add_child(adapter)
	adapter.global_transform = _mains(id)
	var out: Vector3 = (adapter.find_child("Cable_Out", true, false) as Node3D).global_position
	var goes_in: Transform3D = (_view(id.get_slice("/", 0)).find_child("Cable_Power", true, false) as Node3D).global_transform
	# The socket for the power looks away from the middle of the box.
	var away: Vector3 = (goes_in.origin - _view(id.get_slice("/", 0)).global_position) * Vector3(0, 0, 1)
	var lead := CableRun.new()
	lead.radius = 0.0021
	lead.colour = Color("1f2022")
	var points := PackedVector3Array([out, out + Vector3(0, -0.03, 0.004)])
	points.append_array(PackedVector3Array(POWER[id][4] as Array))
	points.append_array([goes_in.origin + away.normalized() * 0.045 + Vector3(0, 0.004, 0), goes_in.origin + away.normalized() * 0.004] as Array[Vector3])
	lead.points = points
	_p.room.add_child(lead)
	return [adapter, lead]


func _ladder() -> void:
	_open_ladder.visible = ladder_at != ""
	_things["ladder"].visible = ladder_at == ""
	if ladder_at != "":
		_open_ladder.transform = Transform3D(Basis(Vector3.UP, deg_to_rad(float(LADDER[ladder_at][1]))), LADDER[ladder_at][0] as Vector3)
		_spots["climb"].global_position = _open_ladder.global_transform * Vector3(0, 0.62, 0.18)


## The ones that mean something with what is in the hands now.
func _which_can_be_clicked() -> void:
	var its: Dictionary = _p.its()
	var on: Array[String] = []
	match has:
		"box", "switch":
			on.assign(STANDS.keys().filter(func(id: String) -> bool: return id.begins_with(has + "/") and str(its["at"][has]) != id.get_slice("/", 1)))
		"air":
			for how: String in ["radio", "low"]:
				on.append("air/" + how)
			if ladder_at != "":
				on.append("air/" + ladder_at if _player().is_climbing() else "climb")
		"ladder":
			on = ["ladder/ceiling", "ladder/high"]
		"reel":
			on = ["reel/lift"]
		"drill":
			on = ["drill/office", "drill/lift"]
		"adapter":
			on = ["mains"]
		"line":
			on = ["line_end"]
		"end":
			if not _walks.is_empty():
				on.append("floor_end" if str(_walks["how"]) == "floor" else "air_end")
			else:
				on = ["pipe", "floor"]
				if begun.has("air"):
					on.append("air_end")
		"":
			if begun.has("through") and str(begun["through"]["stage"]) == "pull":
				on = ["pull", "feed"]
			if begun.has("switch") and str(begun["switch"]["stage"]) == "plugs":
				on.append("plugs")
			if begun.has("air") and str(begun["air"]["how"]) == "radio":
				on.append("air/radio_socket")
	for id: String in _spots:
		var spot: Interactable = _spots[id]
		spot.enabled = on.has(id) and (not id.contains("/") or id.begins_with("ladder/") or id == "reel/lift" or not how_of(_piece_of(id), _way_of(id)).is_empty())
	if begun.has("air"):
		_spots["air_end"].global_position = _view("air").global_position + Vector3(0, 0.03, 0)
	for id: String in ["box", "switch"]:
		if begun.has(id):
			_spots["mains"].global_position = _mains(id + "/" + _place_of(id)).origin + Vector3(0, 0, 0.0)
	for id: String in _takes:
		_takes[id].enabled = has == "" and _things[id].visible and not (begun.has(id) and id in BOXES) and not (id == "ladder" and ladder_at != "")
	_takes["cables"].enabled = has == "" and _things["cables"].visible
	if ladder_at != "" and has == "" and not _player().is_climbing():
		_spots["climb"].enabled = true
	# Where the box hangs there is no bare ceiling or wall to look at any more.
	for id: String in LOOK_SPOTS:
		var bare := _p.room.find_child(id, true, false) as Interactable
		if bare != null:
			bare.enabled = not begun.has("air") and str(its["at"]["air"]) == ""


func _place_of(what: String) -> String:
	var how: String = str(begun[what]["how"])
	return "beside" if how == "over" else how


## "drill/office" is a way to get the cable through.
static func _piece_of(id: String) -> String:
	return "through" if id.begins_with("drill/") else id.get_slice("/", 0)


static func _way_of(id: String) -> String:
	return "drill" if id.begins_with("drill/") else id.get_slice("/", 1)


# ---------------------------------------------------------------------------
# What stands at the dot

func prompt(target: Interactable) -> Array:
	var its: Dictionary = _p.its()
	var id: String = target.target
	if target.kind == "take":
		if id == "cables":
			if str(its["cable"]) == HomeDay.MISSING:
				return [say("short"), true, ""]
			var drive: Dictionary = how_of("fetch", "cable")
			return [say("fetch"), str(drive.get("why", "")) == "", _p.big(str(drive.get("hours", ""))) + "." if str(drive.get("why", "")) == "" else str(drive["why"])]
		if id == "reel" and _reel_is_in_lift():
			return [say("end"), true, ""]
		if id in BOXES and _is_up(id):
			return [say("again." + id), true, say("again_note")]
		return [say("take." + id), true, ""]
	if target.kind != "put":
		return []
	if id == "climb":
		return [say("climb"), true, say("climb_note") if has == "air" else ""]
	if id in ["pull", "feed"]:
		var way: String = "pipe" if id == "pull" else "pipe_lift"
		var why: String = str(how_of("through", way).get("why", ""))
		return [say("hold." + id), why == "", why if why != "" else _pull_note(way)]
	if id == "mains":
		return [say("put.mains"), true, say("right_part")] if not _is_above_it() else [say("put.down"), true, ""]
	if id == "plugs":
		return [say("put.plugs") if not _is_above_it() else say("put.down"), true, ""]
	if id in ["pipe", "floor", "line_end", "air_end", "floor_end"]:
		var piece: Array = _piece_at(id)
		var stops: String = str(how_of(piece[0], piece[1]).get("why", ""))
		if how_of(piece[0], piece[1]).is_empty():
			return [say("put." + id), false, say("no_air")]
		return [say("put." + id), stops == "", stops if stops != "" else cost(piece[0], piece[1])]
	if id.begins_with("ladder/"):
		var air: Dictionary = how_of("air", id.get_slice("/", 1))
		return [say("put." + id), str(air.get("why", "")) == "", str(air.get("why", ""))]
	if id == "reel/lift":
		return [say("put." + id), true, ""]
	var what: String = _piece_of(id)
	var one: Dictionary = how_of(what, _way_of(id))
	if str(one["why"]) != "":
		return [say("put." + id), false, str(one["why"])]
	if id in ["air/ceiling", "air/high", "air/low"]:
		return [say("hold.screw") if _got > 0.0 else say("put." + id), true, say("hold_note") + " " + cost(what, _way_of(id))]
	if what == "through":
		return [say("put." + id), true, say("hold_note") + " " + cost(what, "drill")]
	return [say("put." + id), true, cost(what, _way_of(id))]


func _piece_at(id: String) -> Array:
	match id:
		"pipe":
			return ["through", "pipe"]
		"floor", "floor_end":
			return ["through", "floor"]
		"line_end":
			return [_line, "line"]
	return ["air", str(begun["air"]["how"]) if begun.has("air") else ""]


func _pull_note(way: String) -> String:
	if _caught >= 0.0 and str(how_of("through", way)["with"]) == "":
		return say("caught")
	if int(begun["through"]["got"]) == 0:
		return say("hold_note") + " " + cost("through", way)
	return say("hold_note")


## What the card says about what is in the hands, or has been begun.
func card() -> String:
	if _player().is_climbing() and has == "":
		return say("down") + "."
	match has:
		"adapter":
			var what: String = "box" if begun.has("box") and str(begun["box"]["stage"]) == "mains" else "switch"
			return say("card.adapter", {"where": say("adapter_at." + str(POWER[what + "/" + _place_of(what)][3]))})
		"air":
			return say("card.air_up") if ladder_at != "" else say("card.air")
		"end":
			if not _walks.is_empty():
				return say("card.end_floor" if str(_walks["how"]) == "floor" else "card.end_air")
			if begun.has("air"):
				return say("card.end_air")
			return say("card.end_door") if bool(_p.room.call("is_door_open", "lift_room")) and _knows_pipe() else say("card.end")
		"box", "switch", "reel", "ladder", "drill", "line":
			return say("card." + has)
	if begun.has("switch") and str(begun["switch"]["stage"]) == "plugs":
		return say("card.plugs", {"left": _plugs_left().size()})
	if begun.has("through"):
		return say("card.pull")
	if begun.has("air"):
		return say("card.cable_radio" if str(begun["air"]["how"]) == "radio" else "card.cable_air")
	return ""


func _knows_pipe() -> bool:
	return not how_of("through", "pipe").is_empty()


## The yellow tags: where what is in the hands can go, in the room the player is in.
func marks() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for id: String in _spots:
		if not _spots[id].enabled or not (_w["mark"] as Dictionary).has(id):
			continue
		if id == "climb" and has != "air":
			continue
		if _p.is_behind_a_wall(_spots[id], _player().camera().global_position):
			continue
		out.append({"text": say("mark." + id), "at": _spots[id].global_position + Vector3(0, 0.10, 0), "kind": "put", "targets": [id]})
	if has == "" and begun.has("air") and str(_p.its()["cable"]) == HomeDay.HERE and _reel_is_in_lift():
		out.append({"text": say("mark.end"), "at": _things["reel"].global_position + Vector3(0, 0.44, 0), "kind": "take", "targets": ["reel"]})
	if has == "" and begun.is_empty() and int(_p.its()["took"]) == 0:
		out.append({"text": say("mark.boxes"), "at": Vector3(2.05, 0.34, 5.45), "kind": "take", "targets": BOXES.duplicate()})
	var feet: Vector3 = _player().global_position
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return feet.distance_to(a["at"]) < feet.distance_to(b["at"]))
	var near: Array[Dictionary] = out.filter(func(mark: Dictionary) -> bool: return not _p.is_hidden(mark["at"]))
	return near.slice(0, 3)


# ---------------------------------------------------------------------------
# A click

func use(target: Interactable) -> bool:
	if target.kind == "take":
		_take(target.target)
		return true
	if target.kind != "put":
		return false
	var id: String = target.target
	if id in ["mains", "plugs"] and _is_above_it():
		_get_down()
		return true
	if not bool(prompt(target)[1]):
		_p.nudge()
		return true
	if id in HELD_DOWN:
		_press(id)
		return true
	match id:
		"climb":
			_climb()
		"mains":
			_plug_power()
		"plugs":
			_move_plug()
		"reel/lift":
			_reel_there = true
			_let_go("reel")
			_p.sound_at("desk_thing", REEL_IN_LIFT.origin, -3.0)
		"pipe":
			_tape_it()
		"floor":
			_walks = {"id": _next_run(), "how": "floor", "at": 4}
			_p.sound("cable_slide", -6.0)
		"floor_end":
			_finish_walk("through", "floor")
		"air_end":
			_finish_walk("air", str(begun["air"]["how"]))
		"line_end":
			_finish_walk(_line, "line")
		"air/radio":
			_air_is_up("radio")
		"air/radio_socket":
			_work("air", "radio_socket")
		_:
			if id.begins_with("ladder/"):
				ladder_at = id.get_slice("/", 1)
				_let_go("ladder")
				_p.sound_at("ladder_alu", LADDER[ladder_at][0] as Vector3, -4.0)
			else:
				_put_down(id.get_slice("/", 0), id.get_slice("/", 1))
	_changed()
	return true


func _changed() -> void:
	if _p.room != null:
		_which_can_be_clicked()
		_p.refresh()


func _take(id: String) -> void:
	if id == "cables":
		if str(_p.its()["cable"]) == HomeDay.MISSING:
			_p.look_at_boxes()
		elif str(how_of("fetch", "cable").get("why", "")) == "":
			_p.drive_for_cable()
		else:
			_p.nudge()
		return
	if id == "reel" and _reel_is_in_lift():
		_take_end()
		return
	has = id
	_held = _things[id]
	_turned = 0.0
	_hold = {"ladder": LADDER_IN_ARMS, "reel": REEL_IN_ARMS, "drill": DRILL_IN_HAND}.get(id, IN_ARMS)
	if id == "ladder":
		# It lies across the arms.
		(_held.get_node("Model") as Node3D).transform = Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(0.62, 0, 0))
		_held.transform.basis = Basis.IDENTITY
	if id == "drill":
		_turned = PI
		InArms.light(_held)
		_small.hold_with(DeskHands.POLE, [Transform3D(Basis(Vector3.UP, PI), Vector3(0, 0.10, 0.10))] as Array[Transform3D])
		_on = 0.0
	else:
		_held.basis = Basis.IDENTITY
		InArms.take(_held)
	_player().carrying = true
	_player().heavy = id in ["reel", "ladder"]
	_p.sound("cable_take" if id != "ladder" else "ladder_alu", -6.0)
	_changed()


## Out of the hands. It is put where it stands now by whoever calls this.
func _let_go(id: String) -> void:
	if _held != null and is_instance_valid(_held):
		InArms.let_go(_held)
	_small.leave()
	_held = null
	has = ""
	_player().carrying = false
	_player().heavy = false
	if _things.has(id):
		if id == "reel":
			_put_reel()
		else:
			_lay_in_the_hall(id)
	_ladder()


## The box stands there, and the adapter is in the hand.
func _put_down(what: String, how: String) -> void:
	_let_go(what)
	_p.sound("carton_open", -6.0)
	begun[what] = {"how": how, "stage": "mains"}
	_stand(what)
	_p.sound_at("desk_thing", _view(what).global_position, -5.0)
	has = "adapter"
	_held = _model(POWER[what + "/" + _place_of(what)][2] as String)
	_p.room.add_child(_held)
	_held.global_position = _view(what).global_position
	_hold = SMALL_IN_HAND
	InArms.light(_held)
	_small.hold_with(DeskHands.PLUG, [Transform3D.IDENTITY] as Array[Transform3D])
	_on = 0.0
	if what == "switch" and how != "shelf":
		_get_down()


# ---------------------------------------------------------------------------
# Under the desk

## The switch is down there, and so is the power: nobody does that work through the top of the desk.
func _is_down_there() -> bool:
	return begun.has("switch") and str(begun["switch"]["how"]) != "shelf" and str(begun["switch"]["stage"]) in ["mains", "plugs"]


func _is_above_it() -> bool:
	return _is_down_there() and not begun.has("box") and _player().crouch_amount() < 0.3 and not _player().is_crouching()


func _get_down() -> void:
	if not _player().is_crouching():
		_player().toggle_crouch()
		_went_down = true
	_player().bend_over(UNDER_THE_DESK, EYES_FROM_IT)


## Up again when it is done, or put back, or when the player has walked away from it in the middle.
func _get_up() -> void:
	if not _went_down:
		return
	var feet: Vector3 = _player().global_position
	if _is_down_there() and Vector2(feet.x - UNDER_THE_DESK.x, feet.z - UNDER_THE_DESK.z).length() < GONE_FROM_IT:
		return
	_went_down = false
	_player().straighten()
	if _player().is_crouching():
		_player().toggle_crouch()


func _drop_small() -> void:
	if has in ["adapter"] and _held != null:
		_held.queue_free()
	_held = null
	has = ""
	_small.leave()


func _plug_power() -> void:
	var what: String = "box" if begun.has("box") and str(begun["box"]["stage"]) == "mains" else "switch"
	_drop_small()
	begun[what]["stage"] = "done"
	_p.sound_at("plug_strip_in", _spots["mains"].global_position, -4.0)
	_show_power()
	if str(begun[what]["how"]) == "over" and not _plugs_left().is_empty():
		begun[what]["stage"] = "plugs"
		_player().bend_over(UNDER_THE_DESK, EYES_FROM_IT)
		return
	_work(what, str(begun[what]["how"]))


# ---------------------------------------------------------------------------
# In place of the old switch

## The cables that still sit in the old one.
func _plugs_left() -> Array:
	var out: Array = []
	for id: int in _p._game._cables:
		var view: CableView = _p._game._cables[id]
		for end: int in 2:
			if (view.port_a if end == 0 else view.port_b).begins_with("ha_old/") and not (begun["switch"].get("moved", []) as Array).has(id):
				out.append([id, end])
	return out


func _move_plug() -> void:
	var next: Array = _plugs_left()[0]
	var view: CableView = _p._game._cables[int(next[0])]
	var port: String = (view.port_a if int(next[1]) == 0 else view.port_b).get_slice("/", 1)
	if not begun["switch"].has("moved"):
		begun["switch"]["moved"] = []
	(begun["switch"]["moved"] as Array).append(int(next[0]))
	_p.sound_at("plug_out", _p._devices["ha_old"].mouth(port).origin)
	view.seat(int(next[1]), _view("switch").mouth(port), true)
	view.settle()
	_p.sound_at("plug_in", _view("switch").mouth(port).origin, -2.0)
	if _plugs_left().is_empty():
		_work("switch", "over")


# ---------------------------------------------------------------------------
# The ladder and the wireless

func _climb() -> void:
	var foot: Vector3 = _open_ladder.global_transform * Vector3(0, 0, 0.34)
	var top: Vector3 = _open_ladder.global_transform * Vector3(0, 0.705, 0.143)
	var out: Vector3 = _open_ladder.global_basis.z.normalized()
	_player().climb_on(foot, top, out, TREAD, HIGHEST, TREAD)
	_p.sound_at("ladder_alu", foot, -4.0)
	_was_on_ladder = true


func _air_is_up(how: String) -> void:
	_let_go("air")
	begun["air"] = {"how": how, "stage": "cable"}
	_stand("air")
	_p.sound_at("desk_thing", _view("air").global_position, -5.0)


# ---------------------------------------------------------------------------
# A long cable

func _next_run() -> String:
	var used: Array = (_p.its()["runs"] as Array).map(func(run: Dictionary) -> String: return str(run["id"]))
	return "ha_run2" if used.has("ha_run1") else "ha_run1"


func _take_end() -> void:
	has = "end"
	_new_end(_loose_end())
	_p.sound("cable_take", -6.0)
	_changed()


func _loose_end() -> Transform3D:
	return (_things["reel"].find_child("Loose", true, false) as Node3D).global_transform.orthonormalized()


func _new_end(from: Transform3D) -> void:
	_end_view = CableView.new()
	_end_view.colour = HomeDayCables.GREY
	_p.room.add_child(_end_view)
	_end_view.run_out_of(0, from)
	_small.hold_with(DeskHands.PLUG, [Transform3D.IDENTITY] as Array[Transform3D])
	_on = 0.0


func _drop_end() -> void:
	if _end_view != null and is_instance_valid(_end_view):
		_end_view.queue_free()
	_end_view = null
	_small.leave()
	_walks = {}
	cables.lay_nothing()
	has = ""
	_line = ""


## A short cable out of the bag, from the alarm box or the lift's box to the shelf.
func take_line(which: String) -> void:
	_line = which
	has = "line"
	var port: String = "ha_%s/eth0" % which
	_new_end(Transform3D.IDENTITY)
	_end_view.seat(0, _p._devices[port.get_slice("/", 0)].mouth("eth0"), true)
	_p.sound("cable_take", -6.0)
	_p.sound_at("plug_in", _p._devices[port.get_slice("/", 0)].mouth("eth0").origin)
	_changed()


## The cable goes up on its hooks behind whoever walks with it.
func _walk() -> void:
	if has != "end" or (_walks.is_empty() and not begun.has("air")):
		return
	var feet: Vector3 = _player().global_position * Vector3(1, 0, 1)
	if _walks.is_empty():
		if feet.x > 1.05:
			return              # still in the lift room, and it can go anywhere
		_walks = {"id": "air", "how": str(begun["air"]["how"]), "at": 6}
		_changed()
	var way: PackedVector3Array = cables.way_of(str(_walks["id"]), str(_walks["how"]))[0]
	var at: int = int(_walks["at"])
	var best: int = at
	for i: int in range(at, way.size()):
		if (way[i] * Vector3(1, 0, 1)).distance_to(feet) < NEAR_THE_HOOK and i - at < 6:
			best = i + 1
	if best != at:
		_walks["at"] = best
		_p.sound_at("cable_slide" if str(_walks["how"]) == "floor" else "plug_in", way[best - 1], -9.0)
	if best != int(_walks.get("laid", -1)):
		_walks["laid"] = best
		cables.lay(str(_walks["id"]), str(_walks["how"]), best)


func _finish_walk(what: String, how: String) -> void:
	var with: String = str(how_of(what, how).get("with", ""))
	var where: Vector3 = _spots[{"through": "floor_end", "air": "air_end"}.get(what, "line_end")].global_position
	_drop_end()
	_p.sound_at("plug_in", where)
	_work(what, how, with)


# ---------------------------------------------------------------------------
# Through the pipe

func _tape_it() -> void:
	_drop_end()
	begun["through"] = {"how": "pipe", "stage": "pull", "got": 0}
	_caught_at.clear()
	_got = 0.0
	var way: PackedVector3Array = cables.way_of(_next_run(), "pipe")[0]
	var from: Vector3 = _loose_end().origin
	cables.lay_points(PackedVector3Array([from, from + Vector3(-0.05, 0.25, 0.10), Vector3(1.75, 1.10, -1.10), Vector3(1.66, 1.75, -0.48), Vector3(1.62, 2.10, -0.33), Vector3(1.62, 2.13, -0.26)]))
	_p.sound_at("tape_tight", way[10], -4.0)
	_p.goes_to_hold("through", "pipe")


func _press(id: String) -> void:
	_pressed = id
	if id in ["pull", "feed"]:
		_p.goes_to_hold("through", "pipe" if id == "pull" else "pipe_lift")
	elif not id in ["pull", "feed"] and _got <= 0.0:
		_got = 0.0001


func button_up() -> void:
	if _pressed != "" and _caught > 0.0:
		_caught = 0.0
		_waits = 1.5
		_let_it_back()
	_pressed = ""


## The other one lets it back a little, and then it comes.
func _let_it_back() -> void:
	var pull: Dictionary = _pull_words()
	if pull.is_empty():
		return
	_p.call_out(str(pull["who"]), str((pull["lines"] as Array)[1]), 1.3)
	_after.append([0.95, func() -> void: _p.call_out(str(pull["who"]), str((pull["lines"] as Array)[2]), 1.6)])


var _after: Array = []


func _pull_words() -> Dictionary:
	var with: String = str(how_of("through", _way_now).get("with", ""))
	return {} if with == "" else {"who": with}.merged(HomeDay.words("pull")[with] as Dictionary)


var _way_now: String = "pipe"


func _hold_on(delta: float) -> void:
	for later: Array in _after.duplicate():
		later[0] = float(later[0]) - delta
		if float(later[0]) <= 0.0:
			_after.erase(later)
			(later[1] as Callable).call()
	_waits = maxf(0.0, _waits - delta)
	if _waits <= 0.0 and _caught == 0.0:
		_caught = -1.0
	if _pressed == "":
		_pulling.leave()
		return
	var spot: Interactable = _spots[_pressed]
	var eye: Camera3D = _player().camera()
	if not spot.enabled or spot.pick_score(eye.global_position, -eye.global_basis.z, 0.3, 0.12, true) < 0.0:
		button_up()
		return
	if _pressed in ["pull", "feed"]:
		_pull(delta)
	elif _pressed.begins_with("drill/"):
		_drill(delta)
	else:
		_screw(delta)


func _pull(delta: float) -> void:
	_way_now = "pipe" if _pressed == "pull" else "pipe_lift"
	if _caught > 0.0:
		_caught += delta
		if _caught > TOO_LONG + 1.2:
			_tape_comes_off()
		return
	if _waits > 0.0:
		return
	var job: Dictionary = begun["through"]
	_got += delta
	if not _pulling.is_holding():
		_pulling.hold_with(DeskHands.POLE, [Transform3D(Basis(Vector3.UP, 0.4), Vector3.ZERO)] as Array[Transform3D])
	_show_pull(int(job["got"]) + clampf(_got / STROKE, 0.0, 1.0))
	if _got < STROKE:
		return
	_got = 0.0
	job["got"] = int(job["got"]) + 1
	if int(job["got"]) == 1:
		_dead_cable()
		_p.refresh()
	_p.sound_at("cable_slide", _spots[_pressed].global_position, -5.0)
	if int(job["got"]) >= STROKES:
		_pressed = ""
		_pulling.leave()
		cables.lay_nothing()
		_work("through", _way_now)
	elif CATCHES.has(int(job["got"])) and not _caught_at.has(int(job["got"])):
		_caught_at.append(int(job["got"]))
		_caught = 0.001
		_p.sound_at("tape_tight", _spots[_pressed].global_position, -5.0)
		var pull: Dictionary = _pull_words()
		if pull.is_empty():
			_p.tell(say("caught_alone"), 3.5)
		else:
			_p.call_out(str(pull["who"]), str((pull["lines"] as Array)[0]), 2.6)


func _tape_comes_off() -> void:
	begun["through"]["got"] = maxi(0, int(begun["through"]["got"]) - 2)
	_caught = -1.0
	_pressed = ""
	_waits = 1.2
	_p.sound_at("tape_shut", _spots["pull"].global_position, -4.0)
	var pull: Dictionary = _pull_words()
	if pull.is_empty():
		_p.tell(say("off_alone"), 5.0)
	else:
		_p.call_out(str(pull["who"]), str(pull["off"]), 5.0)


## The hand goes down with the cable, lets go and takes it again higher up. What has come through lies on the floor.
func _show_pull(part: float) -> void:
	var stroke: float = fmod(part, 1.0)
	var eye: Camera3D = _player().camera()
	var side: float = 0.05 if int(part) % 2 == 0 else -0.05
	if _pressed == "pull":
		var hand := Vector3(1.62 + side, 2.00 - 0.42 * stroke, 0.16 + 0.06 * stroke)
		_pulling.follow(Transform3D(eye.global_basis, hand), 1.0, eye)
		var points := PackedVector3Array([Vector3(1.62, 2.13, 0.05), Vector3(1.62, 2.11, 0.085), hand + Vector3(0, 0.05, 0), hand, hand + Vector3(0.01, -0.12, 0.02)])
		var long: float = part * 0.72
		if long > 0.5:
			points.append(Vector3(1.60, maxf(0.74, hand.y - long), 0.24))
		if long > 1.8:
			points.append_array(PackedVector3Array([Vector3(1.46, 0.752, 0.30), Vector3(1.40, 0.750, 0.44), Vector3(1.56, 0.752, 0.52), Vector3(1.66, 0.756, 0.40), Vector3(1.50, 0.758, 0.32)]))
		cables.lay_points(points)
	else:
		var hand := Vector3(1.62 + side, 1.72 + 0.34 * stroke, -0.42 + 0.06 * stroke)
		_pulling.follow(Transform3D(eye.global_basis, hand), 1.0, eye)
		var from: Vector3 = _loose_end().origin
		cables.lay_points(PackedVector3Array([from, from + Vector3(-0.05, 0.22, 0.12), Vector3(1.78, 1.10, -1.05), hand + Vector3(0.02, -0.14, -0.05), hand, Vector3(1.62, 2.11, -0.31), Vector3(1.62, 2.13, -0.25)]))
		_things["reel"].rotation.x = 0.0
		(_things["reel"].get_node("Model") as Node3D).rotation.y = 0.05 * sin(part * TAU)


# ---------------------------------------------------------------------------
# Screws and the drill

func _screw(delta: float) -> void:
	var how: String = _pressed.get_slice("/", 1)
	var before: int = int(_got / SCREW)
	if _got <= 0.001:
		_p.sound_at("screw", _spots[_pressed].global_position, -4.0)
		# It is held up there with one hand from now on, a little askew until the second screw.
		InArms.let_go(_held)
		_held.visible = false
		_view("air").visible = true
	_got += delta
	_view("air").transform = _air_at(how) * Transform3D(Basis(Vector3.UP, deg_to_rad(7.0) * (1.0 - smoothstep(0.0, SCREW * 1.6, _got))), Vector3.ZERO)
	var now: int = int(_got / SCREW)
	if now != before and now < SCREWS:
		_p.sound_at("screw", _spots[_pressed].global_position, -4.0)
	if now < SCREWS:
		return
	_got = 0.0
	_pressed = ""
	_held.visible = true
	_air_is_up(how)
	if str(_p.its()["cable"]) != HomeDay.HERE:
		_work("air", how)            # none of the short ones reaches up here, and that is seen now
	_changed()


func _drill(delta: float) -> void:
	var at: Vector3 = _spots[_pressed].global_position
	if _got <= 0.001:
		_p.sound_at("hammer_drill", at, -3.0)
	var before: float = _got
	_got += delta
	if floorf(_got / 1.5) != floorf(before / 1.5):
		_p.sound_at("hammer_drill", at, -3.0)
	var stops_at: float = DRILLS if _knows_pipe() or str(_p.its()["cable"]) != HomeDay.HERE else FIRST_CENTIMETRE
	if _got < stops_at:
		return
	_got = 0.0
	_pressed = ""
	_let_go("drill")
	_work("through", "drill")


# ---------------------------------------------------------------------------
# The host is asked

func _work(what: String, how: String, with: Variant = null) -> void:
	var one: Dictionary = how_of(what, how)
	var who: String = str(one.get("with", "")) if with == null else str(with)
	var reply: Dictionary = _p.work(what, how, who)
	if not bool(reply["ok"]) or not bool(reply.get("done", false)):
		undo(what)
	else:
		begun.erase(what)
		if what == "air":
			ladder_at = ""
	_got = 0.0
	sync()
	_p.refresh()


## It did not come to anything: back in the hall with it.
func undo(what: String) -> void:
	begun.erase(what)
	_caught = -1.0
	if what == "air":
		if _player().is_climbing():
			_player().stop_climbing()
		ladder_at = ""
	if what == "through":
		cables.lay_nothing()


# ---------------------------------------------------------------------------

func is_full() -> bool:
	return has != ""


## The right button.
func put_back() -> bool:
	match has:
		"":
			return false
		"adapter":
			var what: String = "box" if begun.has("box") and str(begun["box"]["stage"]) == "mains" else "switch"
			_drop_small()
			begun.erase(what)
			_p.tell(say("put_back." + what), 2.5)
		"end":
			_drop_end()
			_p.tell(say("put_back.end"), 2.5)
		"line":
			_p.sound_at("plug_out", _p._devices["ha_" + _line].mouth("eth0").origin)
			_drop_end()
			_p.tell(say("put_back.line"), 2.5)
		_:
			var id: String = has
			if id == "air" and _got > 0.0:
				_held.visible = true
				_got = 0.0
			_let_go(id)
			_p.tell(say("put_back." + id), 2.5)
	_p.sound("cable_drop", -7.0)
	sync()
	_p.refresh()
	return true


## A click that is about nothing one looks at: down from the ladder again.
func click_in_the_air(target: Interactable) -> bool:
	if not _player().is_climbing() or has != "" or (target != null and target.kind == "port"):
		return false
	_player().stop_climbing()
	return true


func process(delta: float) -> void:
	if _was_on_ladder and not _player().is_climbing():
		_was_on_ladder = false
		_changed()
	elif _player().is_climbing() and has == "air" and not _spots["air/" + ladder_at].enabled:
		_which_can_be_clicked()
	_get_up()
	_hold_on(delta)
	_walk()
	_follow(delta)


func _follow(delta: float) -> void:
	var eye: Camera3D = _player().camera()
	_on = minf(_on + delta / 0.25, 1.0)
	if _end_view != null and is_instance_valid(_end_view):
		if has == "end":
			var from: Transform3D = _loose_end()
			if not _walks.is_empty():
				var way: PackedVector3Array = cables.way_of(str(_walks["id"]), str(_walks["how"]))[0]
				var last: int = clampi(int(_walks["at"]) - 1, 1, way.size() - 1)
				from = Transform3D(Basis.looking_at((way[last - 1] - way[last]).normalized(), Vector3.UP if absf((way[last - 1] - way[last]).normalized().y) < 0.95 else Vector3.RIGHT), way[last])
			_end_view.run_out_of(0, from)
		_end_view.hold(1, Transform3D(eye.global_basis * Basis.looking_at(Hands.PLUG_POINTS, Vector3.UP), eye.global_transform * Hands.HAND_OFFSET))
		_small.follow(Transform3D(eye.global_basis, _end_view.plug_middle(1)), _on, eye)
		return
	if _held == null or not is_instance_valid(_held):
		return
	if has == "drill" and _pressed.begins_with("drill/") and _got > 0.0:
		var at: Vector3 = _spots[_pressed].global_position
		var out: float = 1.0 if _pressed == "drill/office" else -1.0
		var shake := Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * 0.0015
		_held.global_transform = _held.global_transform.interpolate_with(Transform3D(Basis(Vector3.UP, 0.0 if out < 0.0 else PI), at + shake + Vector3(0, -0.212, out * (0.31 - 0.02 * minf(_got, 5.0)))), clampf(delta * 18.0, 0.0, 1.0))
	elif has == "adapter":
		_held.global_transform = _held.global_transform.interpolate_with(eye.global_transform * Transform3D(Basis(Vector3.UP, PI * 0.9) * Basis(Vector3.RIGHT, 0.5), SMALL_IN_HAND), clampf(delta * 14.0, 0.0, 1.0))
		_small.follow(Transform3D(eye.global_basis, _held.global_position), _on, eye)
		return
	else:
		var level := Basis(Vector3.UP, eye.global_basis.get_euler().y)
		_held.global_transform = _held.global_transform.interpolate_with(Transform3D(level * Basis(Vector3.UP, _turned), eye.global_position + level * _hold), clampf(delta * 14.0, 0.0, 1.0))
	if has == "drill":
		_small.follow(_held.global_transform, _on, eye)
