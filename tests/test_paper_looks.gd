extends "res://tests/case.gd"
## The same paper in the room and in the hands. Every paper that can be clicked in the garage and at the office is on
## the list in PaperLooks, the colours there are those of the model that lies in the room, and the page that opens
## is drawn in them.

const SCENES: PackedStringArray = ["res://game/garage/garage.tscn", "res://game/places/office.tscn"]
## Kinds of spots that open a page, and things that are not paper.
const PAPER_KINDS: PackedStringArray = ["mail", "leaflet", "pricelist", "cashbook", "calendar", "letter", "thing"]
const NOT_PAPER: PackedStringArray = ["puck"]
## The envelope on the floor is what the letter comes in.
const SAME: Dictionary = {"letter_isp_new": "letter_isp"}
const NEAR := 0.05


func _spots_of(path: String) -> PackedStringArray:
	var out := PackedStringArray()
	var room: Node = (load(path) as PackedScene).instantiate()
	for node: Node in room.find_children("*", "Node3D", true, false):
		var spot := node as Interactable
		if spot != null and PAPER_KINDS.has(spot.kind):
			var id: String = spot.target if spot.kind == "thing" else spot.kind
			if id == "calendar" and path.contains("office"):
				id = "office_calendar"
			if not NOT_PAPER.has(id):
				out.append(str(SAME.get(id, id)))
	room.free()
	return out


func test_every_paper_is_on_the_list() -> void:
	var found := PackedStringArray()
	for path: String in SCENES:
		found.append_array(_spots_of(path))
	for id: String in found:
		equal(PaperLooks.PAPERS.has(id), true, "how %s looks is written down" % id)
	for id: String in PaperLooks.PAPERS:
		equal(found.has(id), true, "%s is in one of the rooms" % id)


func test_the_colours_are_those_in_the_room() -> void:
	for id: String in PaperLooks.PAPERS:
		var look: Dictionary = PaperLooks.PAPERS[id]
		if look.has("inside"):
			continue
		var seen: Dictionary = _materials_of("res://assets/models/%s.glb" % look["model"])
		for part: int in 2:
			var material: String = str(look[["paper", "ink"][part]])
			if material == "":
				continue
			equal(seen.has(material), true, "%s has %s in it: %s" % [id, material, seen.keys()])
			if seen.has(material):
				var there: Color = seen[material]
				var here: Color = look["colours"][part]
				# Black ink is black, whatever the printer. Everything else is the same colour.
				if material in ["PrintDark", "NewsInk"]:
					equal(here.get_luminance() < 0.3 and there.get_luminance() < 0.3, true, "%s is printed in black" % id)
				else:
					equal(Vector3(there.r - here.r, there.g - here.g, there.b - here.b).length() < NEAR, true, "%s: %s there, %s here" % [id, there.to_html(false), here.to_html(false)])


## Our own figures lie with Gittan's paper, on the paper of our own printer.
func test_the_slip_under_gittans_paper() -> void:
	var room: Node = (load("res://game/places/office.tscn") as PackedScene).instantiate()
	var slip: Node = room.get_node_or_null("Papers/Terms/Slip")
	equal(slip != null, true, "the slip lies there")
	if slip != null:
		var paper := (slip.get_node("Paper") as MeshInstance3D).material_override as StandardMaterial3D
		equal(paper.albedo_color.is_equal_approx(PaperLooks.SLIP), true, "it is as white as the opened one")
	room.free()
	equal(FileAccess.get_file_as_string("res://ui/sheets/paper_sheet.gd").contains("PaperLooks.SLIP"), true, "the opened one uses the same colour")


## The pages take their colours from the list, and carry the mark of whoever sent them.
func test_the_pages_are_drawn_from_the_list() -> void:
	for entry: Array in [["paper_sheet", ["PaperLooks.PAPER,", "PaperLooks.stadsnat("]], ["isp_sheet", ["PaperLooks.STADSNAT_GREEN", "PaperLooks.stadsnat("]],
			["calendar_sheet", ["PaperLooks.tyre(", "PaperLooks.lake("]], ["invoice_sheet", ["PaperLooks.COPY_YELLOW if is_sent", "PaperLooks.FORM_GREEN", "PaperLooks.PEN_BLUE"]],
			["shop_sheet", ["PaperLooks.COPIED"]], ["advert_sheet", ["PaperLooks.PAPER"]]]:
		var code: String = FileAccess.get_file_as_string("res://ui/sheets/%s.gd" % entry[0])
		for word: String in entry[1]:
			equal(code.contains(word), true, "%s uses %s" % [entry[0], word])


func _materials_of(path: String) -> Dictionary:
	var out: Dictionary = {}
	var model: Node = (load(path) as PackedScene).instantiate()
	for node: Node in model.find_children("*", "MeshInstance3D", true, false):
		var mesh: Mesh = (node as MeshInstance3D).mesh
		for i: int in mesh.get_surface_count():
			var material := mesh.surface_get_material(i) as BaseMaterial3D
			if material != null:
				out[material.resource_name if material.resource_name != "" else material.resource_path.get_file().get_basename()] = material.albedo_color
	model.free()
	return out
