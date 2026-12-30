class_name StripPlugs
extends RefCounted
## The plugs in the power strip on the wall. A plug that is pulled out hangs in its own lead
## under its socket, and goes back up when it is put in. The strip's own plug, out of the wall, lies on top of the
## strip, and that one is seen all the way. The same sockets are on the sheet of the
## strip (data/night.json says which).

## Under the room's Firm node: the plug and its lead. The two old plugs are part of the strip's
## model, so for them it says which socket they turn round.
const LEADS: Dictionary = {
	"pc1": [["PowerStrip/Plug_1", "MonitorPowerCable", 0], ["PowerStrip/Plug_2", "PcPowerCable", 1]],
	"switch8": [["Switch8/PowerAdapter", "Switch8/PowerLead"]],
	"server": [["ExtensionLead/Plug", "ExtensionLead/Lead"]],
	"router5": [["Router5/PowerAdapter", "Router5/PowerLead"]],
	"fibre": [["FibreBox/PowerAdapter", "FibreBox/PowerLead"]],
	"router": [["OldRouterLead/Plug6", "OldRouterLead/Cable"]],
	"switch": [["Plug7", "SwitchPowerCable"]],
	"radiator": [["Plug8", "RadiatorCable"]],
	"pc2": [["Plug9", "TableLead"]],
}
## The strip's own plug, in the socket on the wall.
const IN_THE_WALL: Array = ["StripFeed/PlugInWall", "StripFeed/Cable"]
const LIES := "StripFeed/PlugLies"
## How it comes out, in seconds. The sound wall_plug_out has the same times (tools/audio/make_surge_sounds.py).
const GIVES := 0.30     ## until then it holds, and is rocked out of it
const IN_THE_HAND := 0.43
const LANDS := 0.66
const RESTS := 1.05     ## after one hop
const OUT_OF_THE_WALL := 0.060
const GOES_IN := 0.34   ## and back into the wall
const BEADS := 28       ## of its cord, while it moves
const DROP := 0.082     ## how far under its socket a loose plug hangs
const LOOP := 0.028     ## the bend of the lead above it

var _firm: Node3D
var _strip: Node3D
var _out: Dictionary = {}      # thing -> true while its plug hangs loose
var _off_the_wall: bool = false
var _seats: Dictionary = {}    # plug path -> [where it sits, the lead's points]
var _way: Tween


func _init(firm: Node3D) -> void:
	_firm = firm
	_strip = firm.get_node("PowerStrip") as Node3D


## `plugs` is thing -> whether it is in. What is not named is in.
func show_plugs(plugs: Dictionary) -> void:
	for thing: String in LEADS:
		var out: bool = plugs.has(thing) and not bool(plugs[thing])
		if out == _out.has(thing):
			continue
		if out:
			_out[thing] = true
		else:
			_out.erase(thing)
		for pair: Array in LEADS[thing]:
			_move(pair, out)


## Whether the strip's own plug sits in the wall. Else it lies on top of the strip. With `moving` it is seen on its way.
func show_wall(plugged: bool, moving: bool = false) -> void:
	if _off_the_wall != plugged:
		return
	_off_the_wall = not plugged
	if _way != null:
		_way.kill()
		_way = null
	if not moving:
		_wall_at(RESTS if _off_the_wall else 0.0)
		return
	_way = _firm.create_tween()
	if _off_the_wall:
		_way.tween_method(_wall_at, 0.0, RESTS, RESTS)
	else:
		_way.tween_method(func(t: float) -> void: _wall_at(lerpf(LANDS, GIVES, t)), 0.0, 1.0, GOES_IN).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		_way.tween_method(func(t: float) -> void: _wall_at(lerpf(GIVES, 0.0, t)), 0.0, 1.0, 0.07)


## The strip's own plug as it is `t` seconds after somebody took hold of it.
func _wall_at(t: float) -> void:
	var plug: Node3D = _firm.get_node(str(IN_THE_WALL[0])) as Node3D
	var lead: CableRun = _firm.get_node(str(IN_THE_WALL[1])) as CableRun
	if not _seats.has(IN_THE_WALL[0]):
		_seats[IN_THE_WALL[0]] = [plug.transform, lead.points]
	var seat: Transform3D = _seats[IN_THE_WALL[0]][0]
	var straight: PackedVector3Array = _seats[IN_THE_WALL[0]][1]
	if t <= 0.0:
		plug.transform = seat
		lead.points = straight
		return
	var lies: Transform3D = (_firm.get_node(LIES) as Node3D).transform
	var into_room: Vector3 = seat.basis.z.normalized()
	# An old outlet holds on. It is rocked, comes a little, and then all at once.
	var works: float = clampf(t / GIVES, 0.0, 1.0)
	var comes: float = 0.007 * works * works + (OUT_OF_THE_WALL - 0.007) * (1.0 - pow(1.0 - clampf((t - GIVES) / (IN_THE_HAND - GIVES), 0.0, 1.0), 2.0))
	var rocks: float = deg_to_rad(6.0) * sin(works * TAU * 1.5) * smoothstep(0.0, 0.25, works) * (1.0 - smoothstep(0.0, 1.0, (t - GIVES) / 0.08))
	var held := Transform3D(seat.basis * Basis(Vector3.UP, rocks) * Basis(Vector3.RIGHT, rocks * 0.4), seat.origin + into_room * comes)
	var falls: float = clampf((t - IN_THE_HAND) / (LANDS - IN_THE_HAND), 0.0, 1.0)
	var at := Transform3D(Basis(held.basis.get_rotation_quaternion().slerp(lies.basis.get_rotation_quaternion(), smoothstep(0.1, 1.0, falls))), held.origin.lerp(lies.origin, falls))
	at.origin.y = lerpf(held.origin.y, lies.origin.y, falls * falls)
	if t > LANDS:  # one hop, and it leans over and back while it settles
		var after: float = clampf((t - LANDS) / (RESTS - LANDS), 0.0, 1.0)
		var hop: float = clampf(after / 0.69, 0.0, 1.0)
		at.origin.y += 0.012 * 4.0 * hop * (1.0 - hop)
		at.basis = Basis(into_room, deg_to_rad(9.0) * sin(after * TAU) * (1.0 - after)) * at.basis
	plug.transform = at
	var mouth: Vector3 = at * _mouth_of(seat, straight)
	var end: Vector3 = straight[0]
	# The cord is as long as it was. What is left over of it stands up in a bow between the two.
	var long: float = 0.0
	for i: int in straight.size() - 1:
		long += straight[i].distance_to(straight[i + 1])
	var tail: Vector3 = -at.basis.y.normalized()
	var spare: float = maxf(long - end.distance_to(mouth), 0.0)
	var up_from_strip: Vector3 = end + Vector3.UP * (0.030 + spare * 0.9)
	var out_of_plug: Vector3 = mouth + tail * (0.022 + spare * 0.5) + Vector3.UP * spare * 0.8 * falls
	var bow := PackedVector3Array()
	for i: int in BEADS + 1:
		bow.append(end.bezier_interpolate(up_from_strip, out_of_plug, mouth, float(i) / float(BEADS)))
	lead.points = bow


## Where its cord comes out, as seen from the plug.
func _mouth_of(seat: Transform3D, lead: PackedVector3Array) -> Vector3:
	return seat.affine_inverse() * lead[lead.size() - 1]


func _move(pair: Array, out: bool) -> void:
	var plug_path: String = pair[0]
	var plug: Node3D = _firm.get_node(plug_path) as Node3D
	var lead: CableRun = _firm.get_node(str(pair[1])) as CableRun
	if not _seats.has(plug_path):
		_seats[plug_path] = [plug.transform, lead.points]
	var seat: Array = _seats[plug_path]
	plug.transform = seat[0]
	lead.points = seat[1]
	if not out:
		return
	var into_room: Vector3 = _strip.global_basis.z.normalized()
	var socket: Vector3 = _strip.to_global(Vector3(-0.150 + 0.058 * float(pair[2]), 0.0, 0.0402)) if pair.size() > 2 else plug.global_position
	var rest: Array = Array(lead.points)
	var from_the_end: bool = lead.to_global(rest[-1]).distance_to(socket) < lead.to_global(rest[0]).distance_to(socket)
	if from_the_end:
		rest.reverse()
	var mouth: Vector3 = lead.to_global(rest.pop_front() as Vector3)
	var number: int = _seats.keys().find(plug_path)
	# The lead comes out at the bottom of a flat plug and at the back of a round one. Either way it
	# goes over the top when the plug falls.
	var straight: bool = (mouth - socket).normalized().dot(into_room) > 0.8
	# One whose lead comes from above is the right way up already.
	var from_above: bool = not straight and mouth.y > socket.y + 0.02
	var fall := Basis(_strip.global_basis.x.normalized(), -PI * 0.5) if straight else Basis.IDENTITY if from_above else Basis(into_room, PI)
	var lean := Basis(into_room, deg_to_rad([9.0, -13.0, 6.0, -7.0, 12.0][number % 5]))
	var hung := Transform3D(lean * fall, socket + Vector3.DOWN * (DROP + 0.007 * float(number % 3)) + into_room * (-0.012 if straight else -0.026)) \
			* Transform3D(Basis.IDENTITY, -socket)
	plug.global_transform = hung * plug.global_transform
	mouth = hung * mouth
	if from_above:
		var down := PackedVector3Array([lead.to_local(mouth), lead.to_local(mouth + Vector3.UP * LOOP)])
		while rest.size() > 2 and lead.to_global(rest[0]).y < mouth.y + LOOP * 2.0 and lead.to_global(rest[0]).distance_to(mouth) < DROP * 2.0:
			rest.pop_front()
		down.append_array(PackedVector3Array(rest))
		if from_the_end:
			down.reverse()
		lead.points = down
		return
	var side: float = -1.0 if number % 2 == 1 else 1.0
	var sideways: Vector3 = _strip.global_basis.x.normalized() * side
	var bend: Array[Vector3] = [mouth, mouth + Vector3.UP * LOOP * 0.7, mouth + Vector3.UP * LOOP + sideways * 0.012 + into_room * 0.004,
			mouth + Vector3.UP * LOOP * 0.4 + sideways * 0.026 + into_room * 0.004, mouth + Vector3.DOWN * 0.03 + sideways * 0.031]
	while rest.size() > 2 and lead.to_global(rest[0]).y > bend[-1].y - 0.012:
		rest.pop_front()
	var points := PackedVector3Array()
	for point: Vector3 in bend:
		points.append(lead.to_local(point))
	points.append_array(PackedVector3Array(rest))
	if from_the_end:
		points.reverse()
	lead.points = points

