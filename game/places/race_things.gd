class_name RaceThings
extends RefCounted
## What was driven and carried out to the race, for whoever puts it in a room: what is solid, where one can step up, what opens,
## and what it shows. The models are made by tools/blender/make_race_things.py, the cars are RaceCar.
##
##   RaceThings.add_solids(room.get_node("Solid"), caravan, "race_caravan")
##   player.ground = func(feet: Vector3) -> float: return RaceThings.floor_over([[caravan, "race_caravan"]], feet, room.floor_at(feet))
##   RaceThings.set_open(caravan, "Door", 1.0)       # see OPENS
##   RaceThings.set_drum(drum, 45.0)                 # metres that have gone out of the hundred
##   RaceThings.set_mud(room, 0.6)                   # everything under it that takes mud
##
## All of it only shows. Nothing here decides.

## What a body does not get through, by model: [size, middle, turned]. In the model's own metres, its front to +Z.
const SOLIDS: Dictionary[String, Array] = {
	"race_caravan": [
		[Vector3(4.28, 2.34, 0.08), Vector3(0, 1.17, -1.00), 0.0], [Vector3(1.00, 2.34, 0.10), Vector3(-1.66, 1.17, 1.00), 0.0], [Vector3(2.70, 2.34, 0.10), Vector3(0.80, 1.17, 1.00), 0.0],
		[Vector3(0.08, 2.34, 2.08), Vector3(-2.13, 1.17, 0), 0.0], [Vector3(0.08, 2.34, 2.08), Vector3(2.13, 1.17, 0), 0.0],
		[Vector3(0.83, 1.10, 0.52), Vector3(-0.76, 0.90, -0.74), 0.0],       # the kitchen
		[Vector3(2.50, 1.60, 1.96), Vector3(0.88, 1.20, 0), 0.0],            # the benches, the table and the board over them
		[Vector3(1.20, 1.00, 0.50), Vector3(2.76, 0.50, 0), 0.0],            # the drawbar
		[Vector3(0.14, 2.34, 2.08), Vector3(-1.19, 1.17, 0), 0.0]],          # the wall with the curtain: there is no floor behind it
	"race_kiosk": [
		[Vector3(0.06, 2.0, 2.10), Vector3(-1.50, 1.0, 0), 0.0], [Vector3(0.06, 2.0, 2.10), Vector3(1.50, 1.0, 0), 0.0], [Vector3(1.98, 2.0, 0.06), Vector3(-0.53, 1.0, -1.0), 0.0],
		[Vector3(2.92, 2.0, 0.80), Vector3(0, 1.0, 0.66), 0.0],              # the table, and the cloth in front of it. Inside the side walls, so that these are met first
		[Vector3(0.40, 0.9, 0.30), Vector3(-1.00, 0.45, -0.44), 14.0], [Vector3(0.36, 0.9, 0.86), Vector3(1.27, 0.45, -0.06), 0.0],
		[Vector3(0.95, 1.9, 0.04), Vector3(1.86, 0.95, 1.31), -40.7], [Vector3(0.95, 1.9, 0.04), Vector3(-1.86, 0.95, 1.31), 40.7],       # its ropes
		[Vector3(0.95, 1.9, 0.04), Vector3(1.86, 0.95, -1.31), 40.7], [Vector3(0.95, 1.9, 0.04), Vector3(-1.86, 0.95, -1.31), -40.7]],
	"race_horsebox": [
		[Vector3(0.26, 2.2, 2.92), Vector3(-0.94, 1.1, 0.04), 0.0], [Vector3(0.26, 2.2, 1.90), Vector3(0.94, 1.1, 0.55), 0.0], [Vector3(0.06, 2.2, 0.42), Vector3(0.83, 1.1, -1.23), 0.0],
		[Vector3(1.66, 2.2, 0.34), Vector3(0, 1.1, -1.58), 0.0],
		[Vector3(1.60, 2.0, 0.06), Vector3(0, 1.2, 1.02), 0.0],              # the sheet
		[Vector3(0.52, 1.2, 0.46), Vector3(-0.10, 1.0, -1.16), 0.0], [Vector3(0.44, 1.0, 0.50), Vector3(0.50, 0.95, -1.24), 0.0],         # the projector, the computer
		[Vector3(0.90, 0.9, 1.40), Vector3(0, 0.45, -2.15), 0.0]],
	"race_finish_a": [[Vector3(0.36, 2.2, 0.36), Vector3(0, 1.1, 0), 0.0], [Vector3(0.12, 0.70, 0.62), Vector3(0.03, 1.75, 0.36), 0.0]],
	"race_finish_b": [[Vector3(0.36, 2.2, 0.36), Vector3(0, 1.1, 0), 0.0]],
	"race_time_box": [[Vector3(1.10, 1.7, 0.54), Vector3(0, 0.85, 0), 0.0]],
	"race_drum": [[Vector3(0.44, 0.8, 0.36), Vector3(0.03, 0.4, 0), 0.0]],
	"race_plank": [], "race_ramp": [], "race_megaphone": [],
}
## Where one steps up: [where, how high at its smallest z, how high at its largest z].
const FLOORS: Dictionary[String, Array] = {
	"race_caravan": [[Rect2(-2.12, -1.0, 1.92, 2.04), 0.462, 0.462], [Rect2(-1.10, 1.04, 0.48, 0.45), 0.265, 0.265]],
	"race_horsebox": [[Rect2(-0.85, -1.50, 1.72, 3.00), 0.455, 0.455], [Rect2(-0.82, 1.50, 1.64, 1.64), 0.455, 0.03]],
	"race_plank": [[Rect2(-0.25, -1.80, 0.50, 3.60), 0.108, 0.108]],
	"race_ramp": [[Rect2(-1.50, -0.68, 3.00, 0.62), 0.0, 0.118], [Rect2(-1.50, -0.06, 3.00, 0.12), 0.120, 0.120], [Rect2(-1.50, 0.06, 3.00, 0.62), 0.118, 0.0]],
}
## What opens: round which axis, and how far in degrees.
const OPENS: Dictionary[String, Array] = {
	"Door": [Vector3.UP, -168.0], "DoorSide": [Vector3.UP, 166.0], "Window": [Vector3.LEFT, 14.0], "Hatch": [Vector3.RIGHT, -82.0, 82.0], "Lid": [Vector3.BACK, 74.0], "TinLid": [Vector3.RIGHT, 104.0],
}
## The hole a shut door leaves in what is solid: [size, middle].
const DOORWAYS: Dictionary[String, Array] = {"Door": [Vector3(0.60, 2.1, 0.08), Vector3(-0.86, 1.05, 1.02)], "DoorSide": [Vector3(0.08, 2.0, 0.64), Vector3(0.84, 1.0, -0.71)]}

const DRUM_METRES := 100.0
const DRUM_CORE := 0.051
const DRUM_FULL := 0.150


## The boxes that stop a body, under `solid`. A thing that moves carries its own: give its own StaticBody3D and Transform3D.IDENTITY.
static func add_solids(solid: CollisionObject3D, thing: Node3D, model: String, place: Transform3D = Transform3D(Basis.IDENTITY, Vector3.INF)) -> Array[CollisionShape3D]:
	var at: Transform3D = place
	if place.origin == Vector3.INF:
		at = solid.global_transform.affine_inverse() * thing.global_transform if thing.is_inside_tree() else thing.transform
	var made: Array[CollisionShape3D] = []
	for entry: Array in SOLIDS.get(model, []):
		made.append(_solid_box(solid, "%s_%d" % [thing.name, made.size() + 1], entry[0], at * Transform3D(Basis(Vector3.UP, deg_to_rad(entry[2])), entry[1])))
	for door: String in DOORWAYS:
		if thing.find_child(door, true, false) != null:
			var shut: CollisionShape3D = _solid_box(solid, "%s_%s" % [thing.name, door], DOORWAYS[door][0], at * Transform3D(Basis.IDENTITY, DOORWAYS[door][1]))
			made.append(shut)
	return made


static func _solid_box(solid: CollisionObject3D, box_name: String, size: Vector3, at: Transform3D) -> CollisionShape3D:
	var shape := BoxShape3D.new()
	shape.size = size
	var box := CollisionShape3D.new()
	box.shape = shape
	box.transform = at
	box.name = box_name
	solid.add_child(box)
	return box


## How high a foot is, there. `things` is [node, model] for each that can be stepped on, `ground` what lies under them.
static func floor_over(things: Array, feet: Vector3, ground: float) -> float:
	for entry: Array in things:
		var node := entry[0] as Node3D
		var at: Vector3 = node.global_transform.affine_inverse() * feet
		for area: Array in FLOORS.get(entry[1], []):
			var on: Rect2 = area[0]
			if on.has_point(Vector2(at.x, at.z)):
				var high: float = lerpf(area[1], area[2], (at.z - on.position.y) / on.size.y)
				return maxf(ground, (node.global_transform * Vector3(at.x, high, at.z)).y)
	return ground


## 0 shut, 1 as far as it goes. A third number is how far it is from shut in the model, for what is drawn open. With `solid`, a shut door stops a body and an open one lets it through.
static func set_open(thing: Node3D, part: String, share: float, solid: CollisionObject3D = null) -> void:
	var leaf := thing.find_child(part, true, false) as Node3D
	var turn: Array = OPENS[part]
	leaf.basis = Basis(turn[0], deg_to_rad(float(turn[1]) * share + (float(turn[2]) if turn.size() > 2 else 0.0)))
	if solid != null:
		var shut := solid.get_node_or_null("%s_%s" % [thing.name, part]) as CollisionShape3D
		if shut != null:
			shut.set_deferred("disabled", share > 0.5)


## The cable on the drum, with so many metres gone from it. It gets thinner as it does: slowly at first.
static func set_drum(drum: Node3D, out: float, of: float = DRUM_METRES) -> void:
	var cable := drum.find_child("Cable", true, false) as Node3D
	var thick: float = drum_radius(out, of) / DRUM_FULL
	cable.visible = out < of - 0.01
	cable.scale = Vector3(1.0, thick, thick)


static func drum_radius(out: float, of: float = DRUM_METRES) -> float:
	var left: float = clampf(1.0 - out / of, 0.0, 1.0)
	return sqrt(lerpf(DRUM_CORE * DRUM_CORE, DRUM_FULL * DRUM_FULL, left))


## The drum turns as this many metres leave it (or are wound on, below zero).
static func turn_drum(drum: Node3D, metres: float, out: float, of: float = DRUM_METRES) -> void:
	(drum.find_child("Reel", true, false) as Node3D).rotate_x(-metres / drum_radius(out, of))


## How dirty everything under `under` is: 0 washed yesterday, 1 after the final. What only stands there gets it round its feet, what
## is `driven` gets it over the windows.
static func set_mud(under: Node, mud: float, driven: bool = false) -> void:
	for part: Node in [under] + under.find_children("*", "MeshInstance3D", true, false):
		if part is MeshInstance3D and part.name != &"Inside":       # nobody walks into the caravan with that on their boots twice
			(part as MeshInstance3D).set_instance_shader_parameter("mud", mud if driven else mud * 0.38)


## A lamp of a model: LampClear and LampBroken of the time box, Lens of the projector, Eye of the finish, BrakeLight of a car.
static func set_lamp(thing: Node3D, lamp: String, glow: float) -> void:
	(thing.find_child(lamp, true, false) as MeshInstance3D).set_instance_shader_parameter("glow", glow)


## The lamp in the caravan's ceiling. It runs on what comes from the hut.
static func set_ceiling(caravan: Node3D, on: bool) -> void:
	set_lamp(caravan, "Inside", 1.5 if on else 0.0)
	var light := caravan.get_node_or_null("CeilingLight") as OmniLight3D
	if light == null:
		light = OmniLight3D.new()
		light.name = "CeilingLight"
		light.light_color = Color("ffd9a6")
		light.light_energy = 0.85
		light.omni_range = 2.15
		light.omni_attenuation = 0.8
		light.light_specular = 0.3
		light.shadow_enabled = false
		light.distance_fade_enabled = true
		light.distance_fade_begin = 14.0
		light.distance_fade_length = 4.0
		caravan.add_child(light)
		light.position = _within(caravan, caravan.find_child("LampAt", true, false) as Node3D).origin
	light.visible = on


## What the projector throws on the sheet. Nothing there: a lit, empty sheet. `lit` 0 is a lamp that is off.
static func set_picture(horse_box: Node3D, picture: Texture2D, lit: float) -> void:
	var sheet := horse_box.find_child("Sheet", true, false) as MeshInstance3D
	for i: int in sheet.mesh.get_surface_count():
		var cloth := sheet.get_active_material(i) as ShaderMaterial
		if cloth == null or not cloth.shader.resource_path.ends_with("race_sheet.gdshader"):
			continue
		if sheet.get_surface_override_material(i) == null:
			cloth = cloth.duplicate() as ShaderMaterial
			sheet.set_surface_override_material(i, cloth)
		cloth.set_shader_parameter("picture", picture)
	sheet.set_instance_shader_parameter("lit", lit)
	set_lamp(horse_box, "Lens", 2.4 * lit)


## What stands in the window of the time box, such as "0:58.4". Dark digits on grey-green, as those have.
static func show_time(box: Node3D, text: String) -> void:
	var digits := box.get_node_or_null("Time") as Label3D
	if digits == null:
		digits = Label3D.new()
		digits.name = "Time"
		var font := SystemFont.new()
		font.font_names = PackedStringArray(["Consolas", "Lucida Console"])
		font.font_weight = 700
		font.generate_mipmaps = true
		digits.font = font
		digits.font_size = 96
		digits.pixel_size = 0.046 / 96.0
		digits.outline_size = 0
		digits.shaded = true
		digits.modulate = Color("20261c")
		digits.double_sided = false
		digits.alpha_cut = Label3D.ALPHA_CUT_OPAQUE_PREPASS
		digits.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		box.add_child(digits)
		digits.transform = _within(box, box.find_child("DigitsAt", true, false) as Node3D)
	digits.text = text


static func _within(top: Node3D, part: Node3D) -> Transform3D:
	var at: Transform3D = Transform3D.IDENTITY
	var up: Node = part
	while up != top:
		at = (up as Node3D).transform * at if up is Node3D else at
		up = up.get_parent()
	return at.orthonormalized()
