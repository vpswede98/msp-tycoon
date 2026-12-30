extends "res://tests/case.gd"
## Every model throws the shadow of all its pieces, drawn in one go. What it does in a room is in ui_smoke.gd.

const MODELS := "res://assets/models"


func _models() -> Array[String]:
	var files: Array[String] = []
	for file: String in ResourceLoader.list_directory(MODELS):
		if file.ends_with(".glb"):
			files.append(file)
	return files


func test_every_model_is_imported_the_same_way() -> void:
	for file: String in _models():
		var settings := ConfigFile.new()
		settings.load("%s/%s.import" % [MODELS, file])
		equal(settings.get_value("params", "import_script/path", ""), "res://tools/godot/model_post_import.gd", file + ": the script that joins its shadow")
		equal(settings.get_value("params", "meshes/create_shadow_meshes", true), false, file + ": no second copy of its points")


func test_a_shadow_is_as_large_as_the_thing() -> void:
	for file: String in _models():
		var model: Node3D = (load("%s/%s" % [MODELS, file]) as PackedScene).instantiate() as Node3D
		for node: Node in model.find_children("*", "Node3D", true, false):
			var shadow := node as JoinedShadow
			if shadow == null:
				continue
			var thing := AABB()
			for path: NodePath in shadow.parts:
				var part: MeshInstance3D = shadow.get_node(path) as MeshInstance3D
				check(part != null, "%s: %s is there" % [file, path])
				for surface: int in part.mesh.get_surface_count():
					var points: PackedVector3Array = part.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]
					for point: Vector3 in points:
						var at: Vector3 = _in(shadow.get_parent(), part, model) * point
						thing = thing.expand(at) if thing.has_volume() or thing.position != Vector3.ZERO else AABB(at, Vector3.ZERO)
			# Glass throws none, so the shadow may be the smaller one.
			check(thing.grow(0.002).encloses(shadow.shape.get_aabb()), "%s %s: nothing sticks out" % [file, shadow.get_parent().name])
		model.free()


func _in(first: Node, part: Node3D, model: Node3D) -> Transform3D:
	return _place(first as Node3D, model).affine_inverse() * _place(part, model)


func _place(node: Node3D, model: Node3D) -> Transform3D:
	return node.transform if node == model else _place(node.get_parent() as Node3D, model) * node.transform if node.get_parent() is Node3D else node.transform
