extends "res://tests/case.gd"
## The player's camera reaches past everything that stands outside a place, and no picture is taken with a better one.

const SCENES: Dictionary[String, String] = {
	"garage": "res://game/garage/garage.tscn",
	"clinic": "res://game/places/clinic.tscn",
	"office": "res://game/places/office.tscn",
	"school": "res://game/places/school.tscn",
	"mill": "res://game/places/sawmill.tscn",
}


func test_the_camera_reaches_the_last_thing() -> void:
	for place: String in SCENES:
		var room: Node = (load(SCENES[place]) as PackedScene).instantiate()
		var start: Node3D = room.get_node_or_null("Player" if place == "garage" else "Start") as Node3D
		var eyes: Vector3 = start.position + Vector3.UP * 1.6
		var furthest: float = 0.0
		var what: String = ""
		for part: Node in room.find_children("*", "MeshInstance3D", true, false):
			var mesh: MeshInstance3D = part as MeshInstance3D
			if mesh.mesh == null:
				continue
			var at: Transform3D = _in_room(mesh, room)
			for surface: int in mesh.mesh.get_surface_count():
				for point: Vector3 in mesh.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX] as PackedVector3Array:
					var away: float = eyes.distance_to(at * point)
					if away > furthest:
						furthest = away
						what = str(room.get_path_to(mesh))
		check(Places.reach(place) > furthest, "%s sees %.0f m, and %s is %.0f m off" % [place, Places.reach(place), what, furthest])
		room.free()


func test_pictures_are_taken_with_the_players_reach() -> void:
	for file: String in DirAccess.get_files_at("res://tests"):
		if not file.ends_with("_pictures.gd"):
			continue
		for line: String in FileAccess.get_file_as_string("res://tests/" + file).split("\n"):
			if line.contains("camera.far = "):
				check(line.contains("Places.reach("), "%s has a reach of its own: %s" % [file, line.strip_edges()])


func _in_room(part: Node3D, room: Node) -> Transform3D:
	var at := Transform3D.IDENTITY
	var node: Node = part
	while node != null and node != room:
		if node is Node3D:
			at = (node as Node3D).transform * at
		node = node.get_parent()
	return at
