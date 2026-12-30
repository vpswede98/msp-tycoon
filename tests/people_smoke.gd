extends SceneTree
## Somebody is clicked where they are seen: on the hair, the hand and the shoe, and not on the floor beside them. It is the
## same rule in every room, so all the models are looked at.

const MODELS: Array[String] = ["jocke_standing", "jocke_indoors", "gittan", "micke", "agneta"]
const EYE := Vector3(0.35, 1.62, 1.6)
const BESIDE := 0.06       ## metres outside the outline that are nobody any more

var passed: int = 0
var failed: int = 0


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	_on_them_and_beside_them()
	_whoever_sways_is_still_meant()
	print("PEOPLE_SMOKE passed=%d failed=%d" % [passed, failed])
	quit(1 if failed > 0 else 0)


func check(what: String, good: bool, more: String = "") -> void:
	if good:
		passed += 1
	else:
		failed += 1
	print("%s  %s%s" % ["ok  " if good else "FAIL", what, "" if good else "  (" + more + ")"])


func _spot_on(body: Node3D) -> Interactable:
	var spot := Interactable.new()
	spot.kind = "person"
	spot.reach = 6.0
	spot.priority = 2
	body.add_child(spot)
	var torso: Node3D = body.find_child("Torso*", true, false) as Node3D
	spot.global_position = _box_of(torso).get_center() if torso != null else _box_of(body).get_center()
	spot.answer_as_somebody(body)
	return spot


func _meshes(top: Node) -> Array[MeshInstance3D]:
	var all: Array[MeshInstance3D] = []
	for node: Node in [top] + top.find_children("*", "MeshInstance3D", true, false):
		if node is MeshInstance3D and (node as MeshInstance3D).mesh != null:
			all.append(node as MeshInstance3D)
	return all


func _box_of(top: Node) -> AABB:
	var box := AABB()
	for mesh: MeshInstance3D in _meshes(top):
		var own: AABB = mesh.global_transform * mesh.get_aabb()
		box = box.merge(own) if box.has_volume() else own
	return box


## How near the look comes to anything of them, metres, by going round it in rings.
func _is_near(body: Node3D, to: Vector3, within: float) -> bool:
	var way: Vector3 = (to - EYE).normalized()
	var aside: Vector3 = way.cross(Vector3.UP).normalized()
	var above: Vector3 = aside.cross(way).normalized()
	for ring: float in [0.0, 0.33, 0.66, 1.0] as Array[float]:
		for i: int in 12:
			var from: Vector3 = EYE + (aside * cos(TAU * i / 12.0) + above * sin(TAU * i / 12.0)) * within * ring
			for mesh: MeshInstance3D in _meshes(body):
				var into: Transform3D = mesh.global_transform.affine_inverse()
				if not mesh.mesh.generate_triangle_mesh().intersect_ray(into * from, (into.basis * way).normalized()).is_empty():
					return true
	return false


func _on_them_and_beside_them() -> void:
	for model: String in MODELS:
		var body: Node3D = (load("res://assets/models/%s.glb" % model) as PackedScene).instantiate() as Node3D
		root.add_child(body)
		var spot: Interactable = _spot_on(body)
		var box: AABB = _box_of(body)
		var on: int = 0
		var beside: int = 0
		var missed := PackedStringArray()
		var wrong := PackedStringArray()
		for x: int in 13:
			for y: int in 21:
				var to: Vector3 = box.position + Vector3(lerpf(-0.25, box.size.x + 0.25, x / 12.0), box.size.y * y / 20.0, box.size.z * 0.5)
				var answers: bool = spot.pick_score(EYE, (to - EYE).normalized()) >= 0.0
				if _is_near(body, to, 0.0):
					on += 1
					if not answers:
						missed.append(str(to))
				elif not _is_near(body, to, BESIDE) and spot.global_position.distance_to(to) > 0.25:
					beside += 1
					if answers:
						wrong.append(str(to))
		check("%s: enough was looked at" % model, on > 15 and beside > 15, "%d on, %d beside" % [on, beside])
		check("%s answers wherever they are seen" % model, missed.is_empty(), str(missed))
		check("%s does not answer beside them" % model, wrong.is_empty(), str(wrong))
		body.free()


## The dot is held still on the edge of somebody, and they shift their weight away from it: the click is still for them. Not when they have walked off.
func _whoever_sways_is_still_meant() -> void:
	var body: Node3D = (load("res://assets/models/agneta.glb") as PackedScene).instantiate() as Node3D
	root.add_child(body)
	var spot: Interactable = _spot_on(body)
	var box: AABB = _box_of(body)
	var edge := Vector3.INF
	for x: int in 60:
		var to: Vector3 = Vector3(lerpf(box.position.x - 0.1, box.get_center().x, x / 59.0), box.position.y + box.size.y * 0.45, box.get_center().z)
		if spot.pick_score(EYE, (to - EYE).normalized()) >= 0.0:
			edge = to
			break
	check("there is an edge of them to look at", edge != Vector3.INF)
	var way: Vector3 = (edge - EYE).normalized()
	body.position.x += 0.06
	check("a step to the side takes them out from under the dot", spot.pick_score(EYE, way) < 0.0)
	check("and they are still meant", spot.has_only_swayed(EYE, way))
	check("a yellow tag there goes first", spot.is_only_the_rest(EYE, way))
	body.position.x += 0.60
	check("whoever walks away is not", not spot.has_only_swayed(EYE, way))
	body.position.x -= 0.60
	spot.reach = 0.5
	check("nor whoever is out of reach", not spot.has_only_swayed(EYE, way))
	body.free()
