extends "res://tests/case.gd"
## The yellow tag of somebody belongs over their head, also when they bend over a desk: ClinicPeople.over_head(). Measured in the model's own room, as
## there is no scene to stand in here.


func test_the_tag_goes_with_the_head() -> void:
	for who: ClinicPeople.Who in [ClinicPeople.Who.BIRGITTA, ClinicPeople.Who.EVA, ClinicPeople.Who.ROLF, ClinicPeople.Who.AGNETA]:
		var person := ClinicPeople.new()
		person.who = who
		person._ready()
		for pose: Array in [[0.0, 0.0, 0.0], [0.05, 0.54, 0.0], [0.30, 0.50, 0.10], [-0.05, -0.30, -0.10]]:
			for part: Array in [[person._lean, pose[0]], [person._pitch, pose[1]], [person._roll, pose[2]]]:
				part[0].goal = part[1]
				part[0].value = part[1]
			person._pose()
			var head: Node3D = person._parts["Head"]
			var hair: AABB = _of_all(head)
			var over: Vector3 = person._over_head_in_model()
			var middle: Vector3 = hair.get_center()
			var beside: float = Vector2(over.x - middle.x, over.z - middle.z).length()
			check(beside < 0.08, "%s, %s: %.3f beside the head" % [ClinicPeople.Who.find_key(who), pose, beside])
			check(over.y > hair.end.y - 0.01 and over.y < hair.end.y + 0.14, "%s, %s: %.3f over the hair" % [ClinicPeople.Who.find_key(who), pose, over.y - hair.end.y])
		person.free()


## Everything that is drawn of the head, as it stands in the model.
func _of_all(head: Node3D) -> AABB:
	var out := AABB()
	for node: Node in [head] + head.find_children("*", "MeshInstance3D", true, false):
		if node is MeshInstance3D:
			var way: Transform3D = Transform3D.IDENTITY
			var up: Node3D = node as Node3D
			while up != head:
				way = up.transform * way
				up = up.get_parent() as Node3D
			way = head.transform * way
			var box: AABB = AABB()
			var mesh: Mesh = (node as MeshInstance3D).mesh
			for i: int in mesh.get_surface_count():
				for point: Vector3 in mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]:
					var there: Vector3 = way * point
					box = AABB(there, Vector3.ZERO) if not box.has_surface() and box.position == Vector3.ZERO and box.size == Vector3.ZERO else box.expand(there)
			out = box if out.size == Vector3.ZERO else out.merge(box)
	return out
