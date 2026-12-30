extends "res://tests/case_night.gd"
## What a player pointed out about the strip's own plug, asked in words that the release they played also understands:
## it could be copied into that version as it is, and failed there on every one.

const ROOM_SCENE := "res://game/garage/garage.tscn"


## They took the rubber coupling at the strip's end, where the generator's lead comes in, for the strip's plug.
func test_the_coupling_is_not_taken_for_the_plug() -> void:
	var room: Node3D = (load(ROOM_SCENE) as PackedScene).instantiate() as Node3D
	var strip: Vector3 = _place(room, "Firm/PowerStrip")
	var coupling: Vector3 = _place(room, "GeneratorLead/Coupling")
	check(coupling.distance_to(strip) > 0.8, "the coupling is %.2f m from the strip" % coupling.distance_to(strip))
	room.free()


## White, on a white strip, on a white wall, in the light of a torch.
func test_the_plug_in_the_wall_can_be_seen() -> void:
	var room: Node3D = (load(ROOM_SCENE) as PackedScene).instantiate() as Node3D
	var plug: Color = _colour(room.get_node("Firm/StripFeed/PlugInWall"), 1.0)
	var strip: Color = _colour(room.get_node("Firm/PowerStrip"), 0.02)
	check(_light(strip) > 4.0 * _light(plug), "the plug is %.2f bright and what it lies against %.2f" % [_light(plug), _light(strip)])
	room.free()


## They could not tell whether it could be pulled before the first start. It could not.
func test_it_can_be_pulled_before_the_generator_is_started() -> void:
	var h: GameHost = woken()
	does(h, NightDoorCommand.new())
	does(h, RollGeneratorCommand.new())
	does(h, WallPlugCommand.new(false))
	for thing: String in ["radiator", "pc2"]:
		plug(h, thing, false)
	does(h, GeneratorLeadCommand.new(1))
	var reply: Dictionary = does(h, StartGeneratorCommand.new())
	equal(bool(reply.get("surge", false)), false, "nothing goes out on the street")


func _place(room: Node3D, path: String) -> Vector3:
	var at := Transform3D.IDENTITY
	var node: Node = room.get_node(path)
	while node != room:
		if node is Node3D:
			at = (node as Node3D).transform * at
		node = node.get_parent()
	return at.origin


## The lightest surface of a model that is at least `part` as large as its largest.
func _colour(model: Node, part: float) -> Color:
	var found: Array[Array] = []
	var most: float = 0.0
	for each: Node in [model] + model.find_children("*", "MeshInstance3D", true, false):
		var piece: MeshInstance3D = each as MeshInstance3D
		if piece == null or piece.mesh == null:
			continue
		for i: int in piece.mesh.get_surface_count():
			var material: BaseMaterial3D = piece.get_active_material(i) as BaseMaterial3D
			if material != null:
				found.append([_area(piece.mesh, i), material.albedo_color])
				most = maxf(most, found[-1][0])
	check(most > 0.0, "%s has a surface with a colour" % model.name)
	var out := Color.BLACK
	for surface: Array in found:
		if float(surface[0]) > most * part - 0.0000001 and _light(surface[1]) > _light(out):
			out = surface[1]
	return out


func _area(mesh: Mesh, surface: int) -> float:
	var arrays: Array = mesh.surface_get_arrays(surface)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(points.size()))
	var sum: float = 0.0
	for i: int in range(0, index.size() - 2, 3):
		sum += (points[index[i + 1]] - points[index[i]]).cross(points[index[i + 2]] - points[index[i]]).length() * 0.5
	return sum


func _light(colour: Color) -> float:
	return colour.srgb_to_linear().get_luminance()
