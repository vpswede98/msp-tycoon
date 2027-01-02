class_name StreetMan
extends Node3D
## One of the two who move the cable in the street, in the night with the phone. The model is stiff parts (tools/blender/make_street_night.py), put on each
## other as Lineman's are. He takes the pose he is told, a heavy part more slowly than a light one, and never stands quite still. He decides nothing.

const HIPS := 0.93              ## over his soles, when he stands straight
const QUICK: Dictionary[String, float] = {
	"Pelvis": 3.0, "Torso": 3.4, "Head": 5.0, "UpperArmL": 4.6, "UpperArmR": 4.6, "ForearmL": 6.0, "ForearmR": 6.0, "ThighL": 3.4, "ThighR": 3.4, "ShinL": 4.0, "ShinR": 4.0}

## Degrees for each part. x is forward and up when negative, z is out to his left when positive. "low" is how far his hips are under where they are when he stands straight.
## In the hole he leans over what he holds. One elbow rests on the edge.
const IN_THE_HOLE: Dictionary = {"low": 0.03,
	"Torso": Vector3(17, 0, -4), "Head": Vector3(20, 6, 0), "UpperArmL": Vector3(-34, 0, 12), "ForearmL": Vector3(-62, 0, 0), "UpperArmR": Vector3(-26, 0, -9), "ForearmR": Vector3(-74, 0, 0),
	"ThighL": Vector3(-9, 0, 4), "ShinL": Vector3(16, 0, 0), "ThighR": Vector3(4, 0, -4), "ShinR": Vector3(6, 0, 0)}
## He has straightened his back to talk, and an arm lies along the edge.
const TALKS: Dictionary = {"low": 0.0,
	"Torso": Vector3(3, 0, 3), "Head": Vector3(-14, 0, -3), "UpperArmL": Vector3(-44, 0, 26), "ForearmL": Vector3(-48, 0, 0), "UpperArmR": Vector3(-8, 0, -11), "ForearmR": Vector3(-40, 0, 0),
	"ThighL": Vector3(-3, 0, 4), "ShinL": Vector3(5, 0, 0), "ThighR": Vector3(2, 0, -4), "ShinR": Vector3(3, 0, 0)}
## The one with the fibre, on one knee at the case.
const KNEELS: Dictionary = {"low": 0.405,
	"Torso": Vector3(24, 0, 0), "Head": Vector3(22, 0, 0), "UpperArmL": Vector3(-46, 0, -4), "ForearmL": Vector3(-52, 0, 0), "UpperArmR": Vector3(-44, 0, 4), "ForearmR": Vector3(-58, 0, 0),
	"ThighL": Vector3(-88, 0, 6), "ShinL": Vector3(88, 0, 0), "ThighR": Vector3(2, 0, -5), "ShinR": Vector3(86, 0, 0)}
## When it is done: hands round a cup.
const STANDS: Dictionary = {"low": 0.0,
	"Torso": Vector3(4, 0, 2), "Head": Vector3(6, 0, 0), "UpperArmL": Vector3(-24, 0, -4), "ForearmL": Vector3(-88, 0, 0), "UpperArmR": Vector3(-22, 0, 5), "ForearmR": Vector3(-84, 0, 0),
	"ThighL": Vector3(-4, 0, 4), "ShinL": Vector3(6, 0, 0), "ThighR": Vector3(1, 0, -4), "ShinR": Vector3(3, 0, 0)}

## How much each of them moves while it works, in degrees, and how fast.
const WORKS: Dictionary[String, Vector3] = {"ForearmL": Vector3(3.5, 0, 0), "ForearmR": Vector3(5.0, 0, 0), "UpperArmR": Vector3(2.5, 0, 1.0), "Head": Vector3(2.0, 3.0, 0)}

var works: bool = true
var _body: Node3D
var _parts: Dictionary[String, Node3D] = {}
var _angles: Dictionary[String, Vector3] = {}
var _low: float = 0.0
var _pose: Dictionary = STANDS
var _clock: float = 0.0
var _looks_at: Node3D
var _turn: float = 0.0          ## how far the head has been turned toward whoever he talks to


static func make(model: String, layer: int, begins: float) -> StreetMan:
	var out := StreetMan.new()
	out.name = model.to_pascal_case()
	out._clock = begins
	out._body = (load("res://assets/models/%s.glb" % model) as PackedScene).instantiate() as Node3D
	out.add_child(out._body)
	for part: String in Lineman.ON_WHAT.keys() + ["Pelvis"]:
		out._parts[part] = out._body.find_child(part, true, false) as Node3D
	for mesh: Node in out._body.find_children("*", "MeshInstance3D", true, false):
		(mesh as MeshInstance3D).layers = layer
	return out


func _ready() -> void:
	for part: String in Lineman.ON_WHAT:
		_parts[part].reparent(_parts[Lineman.ON_WHAT[part]], true)
	for pair: Array in [["HandL", "ForearmL"], ["HandR", "ForearmR"], ["Lamp", "Head"]]:
		var marker: Node3D = _body.find_child(str(pair[0]), true, false) as Node3D
		if marker != null:
			marker.reparent(_parts[str(pair[1])], true)
	for part: String in _parts:
		_angles[part] = _pose.get(part, Vector3.ZERO)
	_low = float(_pose["low"])
	_show_pose()


## The pose he goes over to, or takes at once.
func take(pose: Dictionary, at_once: bool = false) -> void:
	_pose = pose
	if at_once and is_node_ready():
		for part: String in _parts:
			_angles[part] = _pose.get(part, Vector3.ZERO)
		_low = float(_pose["low"])
		_show_pose()


## Who he turns his head to, or nobody.
func look_at_player(who: Node3D) -> void:
	_looks_at = who


## Where his face is, for whoever turns to him.
func face() -> Vector3:
	return _parts["Head"].global_position + Vector3(0, 0.10, 0)


func hand(side: String) -> Node3D:
	return _body.find_child("Hand" + side, true, false) as Node3D


func lamp() -> Node3D:
	return _body.find_child("Lamp", true, false) as Node3D


func _process(delta: float) -> void:
	_clock += delta
	var wanted: float = 0.0
	if _looks_at != null:
		var to: Vector3 = to_local(_looks_at.global_position)
		wanted = clampf(rad_to_deg(atan2(to.x, to.z)), -62.0, 62.0)
	_turn = lerpf(_turn, wanted, 1.0 - exp(-3.6 * delta))
	for part: String in _parts:
		var to_angles: Vector3 = _pose.get(part, Vector3.ZERO)
		if works and WORKS.has(part):
			# Small and uneven, with a rest now and then: hands that feel their way.
			var busy: float = smoothstep(-0.35, 0.25, sin(_clock * 0.47) + 0.4 * sin(_clock * 0.19))
			to_angles += WORKS[part] * busy * (sin(_clock * 2.9 + float(part.length())) * 0.6 + sin(_clock * 1.7 + 1.0) * 0.4)
		_angles[part] = _angles[part].lerp(to_angles, 1.0 - exp(-QUICK[part] * delta))
	_low = lerpf(_low, float(_pose["low"]), 1.0 - exp(-3.0 * delta))
	_show_pose()


func _show_pose() -> void:
	_body.position.y = -_low
	for part: String in _parts:
		var degrees: Vector3 = _angles[part]
		if part == "Torso":
			degrees += Vector3(sin(_clock * 1.35) * 0.7, _turn * 0.22, sin(_clock * 0.52) * 0.6)
		elif part == "Head":
			degrees += Vector3(0, _turn * 0.78, 0)
		_parts[part].rotation_degrees = degrees
