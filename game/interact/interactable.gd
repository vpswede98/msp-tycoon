class_name Interactable
extends Node3D
## Something the player can point at and click. There are no colliders: the game picks
## the interactable whose centre is closest to the line of sight, which is forgiving
## for small things such as ports.

@export var kind: String = ""      ## "port", "pc", "router", "jobs", "trace"
@export var target: String = ""    ## a port id such as "switch/7", or a device id
@export var radius: float = 0.1    ## how far from the centre a look still counts, metres
@export var reach: float = 1.6     ## how close the player must be
@export var priority: int = 1      ## lower wins when two overlap (ports are 0)
@export var faces_out: bool = false ## only usable from the side its +Z points to
@export var enabled: bool = true
## For something wide and flat, such as a door: half its width and half its height, in its own x and y. The
## nearest point of it counts then, and not only its middle.
@export var half: Vector2 = Vector2.ZERO
## For something long and thin, such as a cable on a wall: the points it goes through, as seen from here. All of
## it can be clicked then.
var along: PackedVector3Array = PackedVector3Array()
## The rest of it, that is meant too when nothing else is there: a box round all that is seen of it, as seen from
## here, or points that a body goes through and how thick it is. Everything else in the same place comes first.
var rest_box: AABB = AABB()
var rest_along: PackedVector3Array = PackedVector3Array()
var rest_radius: float = 0.04
## Somebody's own body, part by part: they are clicked where they are seen, and a hand's breadth beside them they are not.
var rest_parts: Array[MeshInstance3D] = []
## Other things that are meant as well, such as the casing, the keyboard and the computer that belong to a screen. They
## answer from every side, also when the thing itself only does from in front, and after everything else.
var _body: Array[Node3D] = []
var _body_boxes: Array[AABB] = []
var _covers: Array[MeshInstance3D] = []   ## furniture that hides them

## How far something sticks out of it along its own +Z, such as a plug out of a socket. All of that is meant too.
var sticks_out: float = 0.0

## Above 0 it is meant before all that has less, whatever that is: a place for what is in the arms.
var goes_first: int = 0

## A plug in a socket, as empty hands see it: how far it sticks out, and how far beside it a look still means it. That is a little more than
## for an empty socket (0.0105), so halfway between the two it is the plug.
const PLUG_LONG := 0.036
const PLUG_ROUND := 0.0125
## What of a plug and its cable hides the sockets behind it: how far beside the middle of the boot and of the cable, and how much of the cable, from
## the plug on. Further out it hangs in front of everything else on the box.
const ON_THE_BOOT := 0.0075
const ON_THE_CABLE := 0.005
const CABLE_LONG := 0.07
const ON_THE_LINE := 0.010  ## metres from the middle of it
const REST := 40.0   ## added to the score of the rest
const CHEST := 0.12       ## metres round the middle of somebody's chest
const SEEN_NEAR := 0.025  ## metres beside somebody that still are on them
const SWAYS := 0.12       ## metres somebody moves who stands still: from one foot to the other, or a hand
const BODY := 100.0  ## added to the score of what belongs to it: even a cable beside the look comes first


func _ready() -> void:
	add_to_group("interactable")


## Returns a score (lower is better) or -1.0 if the ray does not select this. `further` is
## how much longer than usual the arm may be, to know what was meant from too far away.
## `any_side` is for what can be felt for without being seen.
func pick_score(origin: Vector3, direction: Vector3, further: float = 0.0, wider: float = 0.0, any_side: bool = false) -> float:
	if not enabled or not is_visible_in_tree():
		return -1.0
	if not along.is_empty():
		# On the line itself it is meant before anything else. Beside it, everything that is really there comes first.
		var on_it: float = _score(point_for(origin, direction), minf(radius, ON_THE_LINE), origin, direction, further, wider, any_side)
		if on_it >= 0.0:
			return on_it
		var beside: float = _score(point_for(origin, direction), radius, origin, direction, further, wider, any_side)
		return beside + REST * 2.0 if beside >= 0.0 else -1.0
	var score: float = _score(point_for(origin, direction), radius, origin, direction, further, wider, any_side)
	if score >= 0.0:
		return score
	if not rest_parts.is_empty():
		var on_them: Vector3 = _seen_of_parts(origin, direction)
		if on_them != Vector3.INF:
			score = _score(on_them, rest_radius, origin, direction, further, wider, any_side)
	elif rest_box.size != Vector3.ZERO:
		var to_own: Transform3D = global_transform.affine_inverse()
		var hit: Variant = rest_box.intersects_ray(to_own * origin, to_own.basis * direction)
		if hit != null:
			score = _score(global_transform * (hit as Vector3), rest_radius, origin, direction, further, wider, any_side)
	elif rest_along.size() > 1:
		score = _score(_nearest_along(origin, origin + direction * reach * 1.5, rest_along), rest_radius, origin, direction, further, wider, any_side)
	if score >= 0.0:
		return score + REST
	var seen: Vector3 = _seen_of_body(origin, direction)
	if seen != Vector3.INF:
		score = _score(seen, rest_radius, origin, direction, further, wider, true)
	return score + BODY if score >= 0.0 else -1.0


## The same for the plug that sits in this socket. All of it that sticks out is meant, and not only the socket behind it, which from the side
## or from above is somewhere else in the picture. A lone socket is as easy to hit along its plug as in its mouth.
func plug_score(origin: Vector3, direction: Vector3, further: float = 0.0) -> float:
	if not enabled or not is_visible_in_tree():
		return -1.0
	var on_it: Vector3 = plug_point(origin, direction, global_position, global_basis.z)
	return _score(on_it, maxf(radius, PLUG_ROUND), origin, direction, further, 0.0, false)


## How far beside the middle of its plug the look goes, or beside the first bit of `cable`, the way the cable goes from there. INF when it meets neither.
func plug_seen(origin: Vector3, direction: Vector3, cable: PackedVector3Array, further: float = 0.0) -> float:
	if not enabled or not is_visible_in_tree() or (faces_out and global_basis.z.dot(origin - global_position) <= 0.0):
		return INF
	return on_the_plug(origin, direction, global_position, global_basis.z, cable, reach + further)


static func on_the_plug(origin: Vector3, direction: Vector3, socket: Vector3, out: Vector3, cable: PackedVector3Array, arm: float) -> float:
	var best: float = _beside(PackedVector3Array([socket, socket + out * PLUG_LONG]), origin, direction, arm, ON_THE_BOOT)
	return minf(best, _beside(cable, origin, direction, arm, ON_THE_CABLE))


static func _beside(line: PackedVector3Array, origin: Vector3, direction: Vector3, arm: float, most: float) -> float:
	var best: float = INF
	for i: int in line.size() - 1:
		var pair: PackedVector3Array = Geometry3D.get_closest_points_between_segments(origin, origin + direction * arm, line[i], line[i + 1])
		best = minf(best, pair[0].distance_to(pair[1]))
	return best if best <= most else INF


## The point of a plug that is nearest to the look. `out` is the way out of its socket.
static func plug_point(origin: Vector3, direction: Vector3, socket: Vector3, out: Vector3) -> Vector3:
	return Geometry3D.get_closest_points_between_segments(origin, origin + direction * 3.0, socket, socket + out * PLUG_LONG)[1]


## Let what belongs to it answer too, from wherever it is seen. `covers` is the furniture it may be hidden by.
func answer_with(nodes: Array[Node3D], covers: Array[Node3D]) -> void:
	_body.assign(nodes)
	_body_boxes.clear()
	for top: Node3D in nodes:
		var box := AABB()
		for node: Node in [top] + top.find_children("*", "MeshInstance3D", true, false):
			var mesh := node as MeshInstance3D
			if mesh != null and mesh.mesh != null and not mesh is CableRun:
				var own: AABB = top.global_transform.affine_inverse() * mesh.global_transform * mesh.get_aabb()
				box = box.merge(own) if box.size != Vector3.ZERO else own
		_body_boxes.append(box)
	_covers.clear()
	for top: Node3D in covers:
		for node: Node in [top] + top.find_children("*", "MeshInstance3D", true, false):
			if node is MeshInstance3D and (node as MeshInstance3D).mesh != null:
				_covers.append(node as MeshInstance3D)


## Where the look first meets what belongs to it, or INF when it does not, or meets the furniture before that.
func _seen_of_body(origin: Vector3, direction: Vector3) -> Vector3:
	var best := Vector3.INF
	var least: float = INF
	for i: int in _body.size():
		if not is_instance_valid(_body[i]) or not _body[i].is_visible_in_tree():
			continue
		var into: Transform3D = _body[i].global_transform.affine_inverse()
		var hit: Variant = _body_boxes[i].intersects_ray(into * origin, into.basis * direction)
		if hit == null:
			continue
		var at: Vector3 = _body[i].global_transform * (hit as Vector3)
		var away: float = (at - origin).dot(direction)
		if away > 0.0 and away < least:
			least = away
			best = at
	if best == Vector3.INF:
		return best
	for cover: MeshInstance3D in _covers:
		if not is_instance_valid(cover) or not cover.is_visible_in_tree():
			continue
		var into: Transform3D = cover.global_transform.affine_inverse()
		var met: Dictionary = cover.mesh.generate_triangle_mesh().intersect_ray(into * origin, (into.basis * direction).normalized())
		if not met.is_empty() and (cover.global_transform * (met["position"] as Vector3) - origin).dot(direction) < least - 0.005:
			return Vector3.INF
	return best



## This is a part of what answers for it: see answer_with().
func has_part(node: Node3D) -> bool:
	return _body.has(node)


## Whether something else that belongs to it, or the furniture, is met before a look has gone `away` metres to `part`: the screen that stands in
## front of the computer, or the wood of the counter.
func stands_before(part: Node3D, origin: Vector3, direction: Vector3, away: float) -> bool:
	for i: int in _body.size():
		if _body[i] == part or not is_instance_valid(_body[i]) or not _body[i].is_visible_in_tree():
			continue
		var into: Transform3D = _body[i].global_transform.affine_inverse()
		var hit: Variant = _body_boxes[i].intersects_ray(into * origin, into.basis * direction)
		if hit != null and _is_nearer(_body[i].global_transform * (hit as Vector3), origin, direction, away):
			return true
	for cover: MeshInstance3D in _covers:
		if not is_instance_valid(cover) or not cover.is_visible_in_tree():
			continue
		var into: Transform3D = cover.global_transform.affine_inverse()
		var met: Dictionary = cover.mesh.generate_triangle_mesh().intersect_ray(into * origin, (into.basis * direction).normalized())
		if not met.is_empty() and _is_nearer(cover.global_transform * (met["position"] as Vector3), origin, direction, away):
			return true
	return false


static func _is_nearer(point: Vector3, origin: Vector3, direction: Vector3, away: float) -> bool:
	var there: float = (point - origin).dot(direction)
	return there > 0.0 and there < away - 0.005


## This is somebody: the middle of the chest, and everywhere else that something of them is seen.
func answer_as_somebody(body: Node3D) -> void:
	radius = CHEST
	rest_parts.clear()
	for part: Node in [body] + body.find_children("*", "MeshInstance3D", true, false):
		if part is MeshInstance3D and (part as MeshInstance3D).mesh != null:
			rest_parts.append(part as MeshInstance3D)


## Where the look meets somebody, or passes them so closely that they are meant, or INF.
func _seen_of_parts(origin: Vector3, direction: Vector3) -> Vector3:
	var near: Array[MeshInstance3D] = []
	for part: MeshInstance3D in rest_parts:
		if not is_instance_valid(part) or not part.is_visible_in_tree():
			continue
		var into: Transform3D = part.global_transform.affine_inverse()
		if part.get_aabb().grow(SEEN_NEAR * 1.5).intersects_ray(into * origin, into.basis * direction) != null:
			near.append(part)
	if near.is_empty():
		return Vector3.INF
	var aside: Vector3 = direction.cross(Vector3.UP).normalized() * SEEN_NEAR
	var above: Vector3 = aside.cross(direction).normalized() * SEEN_NEAR
	for off: Vector3 in [Vector3.ZERO, aside, -aside, above, -above] as Array[Vector3]:
		var least: float = INF
		for part: MeshInstance3D in near:
			var into: Transform3D = part.global_transform.affine_inverse()
			var met: Dictionary = part.mesh.generate_triangle_mesh().intersect_ray(into * (origin + off), (into.basis * direction).normalized())
			if not met.is_empty():
				least = minf(least, (part.global_transform * (met["position"] as Vector3) - origin).dot(direction))
		if least < INF:
			return origin + direction * least
	return Vector3.INF


## Somebody who was looked at a moment ago and has shifted their weight since: the look goes past them so closely that they are still meant.
func has_only_swayed(origin: Vector3, direction: Vector3) -> bool:
	if not enabled or not is_visible_in_tree():
		return false
	for part: MeshInstance3D in rest_parts:
		if not is_instance_valid(part) or not part.is_visible_in_tree():
			continue
		var into: Transform3D = part.global_transform.affine_inverse()
		var hit: Variant = part.get_aabb().grow(SWAYS).intersects_ray(into * origin, into.basis * direction)
		if hit != null and (part.global_transform * (hit as Vector3) - origin).dot(direction) <= reach:
			return true
	return false


## True when it is only the rest of it that is looked at, and a yellow tag there means something else.
func is_only_the_rest(origin: Vector3, direction: Vector3) -> bool:
	var score: float = pick_score(origin, direction)
	return score >= REST or (score < 0.0 and not rest_parts.is_empty())


func _score(point: Vector3, round_it: float, origin: Vector3, direction: Vector3, further: float, wider: float, any_side: bool) -> float:
	var to_centre: Vector3 = point - origin
	var away: float = to_centre.dot(direction)
	if away < 0.05 or away > reach + further:
		return -1.0
	if faces_out and not any_side and global_basis.z.dot(-to_centre) <= 0.0:
		return -1.0
	var off: float = (to_centre - direction * away).length()
	# From too far off a small socket is hard to hit, and the player is only told to step closer.
	if off > round_it + wider + (0.05 if away > reach else 0.0):
		return -1.0
	return float(priority) * 10.0 + off / round_it + away * 0.02


## Let all that is seen of a thing answer.
func answer_for(nodes: Array[Node3D]) -> void:
	var to_own: Transform3D = global_transform.affine_inverse()
	var box := AABB()
	for top: Node3D in nodes:
		for node: Node in [top] + top.find_children("*", "MeshInstance3D", true, false):
			var mesh := node as MeshInstance3D
			if mesh != null and mesh.mesh != null:
				var own: AABB = to_own * mesh.global_transform * mesh.get_aabb()
				box = box.merge(own) if box.size != Vector3.ZERO else own
	rest_box = box.grow(0.03)


## The point of it that is meant by somebody who looks this way.
func point_for(origin: Vector3, direction: Vector3) -> Vector3:
	if along.size() > 1:
		return _nearest_along(origin, origin + direction * reach * 1.5, along)
	if sticks_out > 0.0:
		return Geometry3D.get_closest_points_between_segments(origin, origin + direction * reach * 1.5, global_position, global_position + global_basis.z * sticks_out)[1]
	return global_position if half == Vector2.ZERO else _nearest(origin, direction, half)


## The point of it that is closest to somebody's eye.
func nearest_to(eye: Vector3) -> Vector3:
	return _nearest_along(eye, eye + Vector3(0, 0.001, 0), along) if along.size() > 1 else global_position


func _nearest_along(from: Vector3, to: Vector3, line: PackedVector3Array) -> Vector3:
	var best: Vector3 = global_position
	var least: float = INF
	for i: int in line.size() - 1:
		var pair: PackedVector3Array = Geometry3D.get_closest_points_between_segments(from, to, global_transform * line[i], global_transform * line[i + 1])
		var away: float = pair[0].distance_squared_to(pair[1])
		if away < least:
			least = away
			best = pair[1]
	return best


## The point of a flat thing that is closest to where the look meets it.
func _nearest(origin: Vector3, direction: Vector3, size: Vector2) -> Vector3:
	var to_own: Transform3D = global_transform.affine_inverse()
	var from: Vector3 = to_own * origin
	var way: Vector3 = to_own.basis * direction
	if absf(way.z) < 0.001 or from.z / way.z > 0.0:
		return global_position
	var hit: Vector3 = from - way * (from.z / way.z)
	return global_transform * Vector3(clampf(hit.x, -size.x, size.x), clampf(hit.y, -size.y, size.y), 0.0)
