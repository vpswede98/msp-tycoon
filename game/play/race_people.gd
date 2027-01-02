class_name RacePeople
extends RefCounted
## Who stands where at the gravel pit, and what they do while they stand there. What they say is RaceTalk's.

const MODELS := "res://assets/models/"
const LASSE := "lasse"
const NAMED: PackedStringArray = ["micke", "jocke", "zeb", "rolf", "gittan", "bengan", "lasse"]
## Where those at the rope stand, one place for each of the eight that there are.
const ROPE: PackedStringArray = ["Crowd02", "Crowd05", "Crowd08", "Crowd11", "Crowd14", "Crowd16", "Crowd18", "Crowd19"]
const FIRST_OF_CROWD := 5
## Zeb sits beside the switch with his own computer, on a chair for camping.
const ZEB_AT := Vector3(3.30, 0.0, -7.20)
const ZEB_TURN := -128.0


## Micke, who has the megaphone in the hand that is free.
class MickeThere:
	extends VisitorView

	func say_started() -> void:
		speak(6.0)

	func say_ended() -> void:
		speak(0.05)

	func over_head() -> Vector3:
		return mouth() + Vector3(0, 0.32, 0)


class JockeThere:
	extends JockeStandingView

	func say_started() -> void:
		speak(6.0)

	func say_ended() -> void:
		speak(0.05)


var crowd: Array[Node3D] = []
var _play: PlacePlay


func _init(play: PlacePlay) -> void:
	_play = play


func enter() -> void:
	var room: Node3D = _play.room
	for who: String in NAMED:
		var somebody: Node3D = _somebody(who)
		somebody.name = who.capitalize()
		room.add_child(somebody)
		somebody.global_transform = _place(who)
		_play.add_person(who, somebody, RaceTalk.called(who))
		_play.make_solid(who, 0.24)
	var chair: Node3D = _bit("Chair")
	room.add_child(chair)
	chair.global_transform = room.call("stand_at", ZEB_AT.x, ZEB_AT.z, ZEB_TURN, 0.4)
	for i: int in ROPE.size():
		var one: Node3D = AuctionPeople.new((FIRST_OF_CROWD + i) as AuctionPeople.Person)
		one.name = "AtTheRope%d" % i
		room.add_child(one)
		one.global_transform = (room.call("spot", ROPE[i]) as Node3D).global_transform
		crowd.append(one)


func leave() -> void:
	crowd.clear()


func _somebody(who: String) -> Node3D:
	match who:
		"micke":
			var micke := MickeThere.new()
			micke.add_child(_model("micke"))
			var horn: Node3D = _model("race_megaphone")
			(micke.find_child("ForearmL", true, false) as Node3D).add_child(horn)
			horn.position = Vector3(0.0, -0.20, 0.06)
			horn.rotation_degrees = Vector3(62, 8, 0)
			return micke
		"jocke":
			var jocke := JockeThere.new()
			jocke.add_child(_model("jocke_indoors"))
			jocke.indoors = true
			return jocke
		"rolf":
			return RolfView.new()
		"gittan":
			return GittanView.new()
		"zeb":
			var zeb := ClinicPeople.new()
			zeb.who = ClinicPeople.Who.ZEB
			return zeb
		"bengan":
			var bengan := AuctionPeople.new(AuctionPeople.Person.JACKET)
			bengan.with_truck = false
			bengan.looks_like = _own("race_bengan")
			return bengan
	var lasse := AuctionPeople.new(AuctionPeople.Person.PO)
	lasse.looks_like = _own("race_lasse")
	return lasse


## Their own model once it is exported, by tools/blender/make_race_people.py. Until then they look like the two from the auction whose movements they have.
static func _own(file: String) -> String:
	return file if ResourceLoader.exists(MODELS + file + ".glb") else ""


func _place(who: String) -> Transform3D:
	if who == "zeb":
		return _play.room.call("stand_at", ZEB_AT.x, ZEB_AT.z, ZEB_TURN, 0.4)
	var there: Transform3D = (_play.room.call("spot", who.capitalize()) as Node3D).global_transform
	return Transform3D(Basis(Vector3.UP, there.basis.get_euler().y), there.origin)


static func _model(file: String) -> Node3D:
	return (load(MODELS + file + ".glb") as PackedScene).instantiate() as Node3D


## One of the small things that share a file.
static func _bit(which: String) -> Node3D:
	var all: Node3D = _model("race_bits")
	for part: Node in all.find_children("*", "MeshInstance3D", true, false):
		(part as Node3D).visible = str(part.name) == which
	return all


## In the evening those who had nothing to carry have gone.
func show_evening(on: bool) -> void:
	for one: Node3D in crowd:
		one.visible = not on
