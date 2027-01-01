extends "res://tests/case.gd"
## Every paper that is placed by numbers in the office and the garage from January to April lies ON something: not in it, not under it and not in the air in front of
## it, and no two that can be there at the same time hide each other. The places are the game's own constants, and what is under them is the rooms' own triangles.
## With them the sheet for the sign in the autumn, those on the hooks, which a hook has to go through, and the drawings and the list on the long wall.

const StandardPlay := preload("res://game/play/standard_play.gd")
const GRID := 11                  ## points along each side of a paper
const TOUCHES := 0.0015           ## metres: this far through a paper is a surface that it lies on
const IN_FRONT := 0.06            ## what is nearer than this in front of it is in it or on top of it
const BEHIND := 0.05
const HELD := 0.60                ## of the paper has something behind it
const HIDDEN := 0.40              ## and so much of a lower one may be hidden
const LYING := SpringDesk.LYING
const A4 := SpringDesk.A4
const A5 := SpringDesk.A5
const NOT_THERE: PackedStringArray = ["Cape", "SignPaper", "Outside"]     ## what has been taken down, what is looked at by itself, and the street
## Those that lie there from the day somebody works for the firm.
const WORKS: Array[String] = ["letters", "hired", "folder", "zebs_note", "telephone"]
const MOMENTS: Dictionary = {
	"January, the letters": ["homes", "shop", "note"],
	"January, the price": ["homes", "shop", "pad", "envelope"],
	"January, those who came": ["homes", "shop", "malin", "kent_ove", "dragan"],
	"January, Marita came": ["homes", "shop", "marita"],
	"February": ["shop", "how"],
	"March, the first day": ["march", "march_bill", "march_tyres", "march_form", "how"],
	"April, the letter about the street": ["street", "sweep", "parts"],
	"April, it has been read": ["street", "sweep", "parts_read"],
	"April, the shop writes again": ["shop", "pad"],
	"April, the homes write again": ["homes", "pad", "street"],
	"on the wall": ["pinned", "slip", "how_hangs", "rota"],
	"on the hooks": ["hook_1", "hook_2", "hook_3", "hook_4"],
	"in the garage": ["garage_pad", "garage_envelope", "garage_hired", "garage_note", "garage_folder"],
}


class Paper:
	var name: String
	var on: String                  ## "desk", "office" or "garage"
	var at: Transform3D             ## its face along +Z, its top along +Y
	var size: Vector2
	var gap: float                  ## how far behind it something is
	var held: float

	func _init(called: String, where: String, place: Transform3D, how_large: Vector2, away: float = 0.004, share: float = HELD) -> void:
		name = called
		on = where
		at = place
		size = how_large
		gap = away
		held = share


## A paper of ErrandPlay's has its face along its own +Y.
static func _flat(at: Transform3D) -> Transform3D:
	return at * Transform3D(LYING, Vector3.ZERO)


static func _on_desk(at: Array, high: float) -> Transform3D:
	return SpringDesk._on_desk(at) * Transform3D(LYING, Vector3(0, high, 0))


static func _papers() -> Dictionary[String, Paper]:
	var all: Array[Paper] = []
	for which: String in SpringDesk.ENVELOPES:
		all.append(Paper.new(which, "desk", _on_desk(SpringDesk.ENVELOPES[which], 0.0024), SpringDesk.SIZES[which], 0.006))
	all.append(Paper.new("note", "desk", _on_desk(SpringDesk.NOTE_ON_DESK, 0.0012), A5))
	for who: String in SpringChairs.LIE:
		var under: int = int(SpringChairs.LIE[who][3])
		all.append(Paper.new(who, "desk", _on_desk(SpringChairs.LIE[who], 0.0012 + 0.0022 * float(under)), A4, 0.004 + 0.0025 * float(under)))
	all.append(Paper.new("pad", "desk", _flat(SpringPad._at(SpringPad.ON_DESK[SpringPad.PAD], SpringDesk.DESK_TOP)), SpringPad.PAGE))
	all.append(Paper.new("envelope", "desk", _flat(SpringPad._at(SpringPad.ON_DESK[SpringPad.ENVELOPE], SpringDesk.DESK_TOP + 0.0036)), SpringPad.C5, 0.007))
	for which: String in MarchPlay.LIES:
		var lies: Array = MarchPlay.LIES[which]
		var is_letter: bool = which == MarchPlay.LETTER
		all.append(Paper.new(which, "desk", _on_desk(lies, float(lies[3]) + (0.0024 if is_letter else 0.0012)), SpringDesk.SIZES[which] if is_letter else A4 if which == MarchPlay.FORM else A5, 0.004 + float(lies[3]) + (0.002 if is_letter else 0.0)))
	var how: Transform3D = StandardPlay.LIES * Transform3D(Basis(Vector3.RIGHT, StandardPlay.TILT), Vector3.ZERO)
	all.append(Paper.new("how", "desk", _flat(how), ErrandPlay.PAPER * StandardPlay.LARGE, 0.007))
	# The letter about the street lies on one bill, and the other leans on it until it has been read.
	var street: Transform3D = SpringDesk._on_desk(PhoneDesk.LIES).translated(Vector3(0, PhoneDesk.OVER_THE_BILL, 0))
	all.append(Paper.new("street", "desk", street * Transform3D(LYING, Vector3(0, 0.0024, 0)), SpringDesk.SIZES[PhoneDesk.WHICH], 0.011))
	for one: Array in PhoneDesk.BILLS:
		var place := Vector3(float(one[0]), float(one[3]), float(one[1]))
		all.append(Paper.new(str(one[5]), "desk", street * Transform3D(Basis(Vector3.UP, float(one[2])) * Basis(Vector3.RIGHT, float(one[4])) * LYING, place), SpringDesk.SIZES[PhoneDesk.WHICH], 0.018 if float(one[4]) != 0.0 else 0.010))
		if float(one[4]) != 0.0:
			place.y = PhoneDesk.UNDER_IT
			all.append(Paper.new(str(one[5]) + "_read", "desk", street * Transform3D(Basis(Vector3.UP, float(one[2])) * LYING, place), SpringDesk.SIZES[PhoneDesk.WHICH], 0.010))
	for key: String in ErrandPlay.ON_DESK:
		all.append(Paper.new("hired" if key == "paper" else key, "desk", _flat(Transform3D(Basis(Vector3.UP, ErrandPlay.TURNED[key]), ErrandPlay.ON_DESK[key])), ErrandPlay.PAPER))
	var cover := Vector2(ZebPlay.COVER.x, ZebPlay.COVER.z)
	all.append(Paper.new("folder", "desk", _flat(ZebPlay.DESK_FOLDER), cover))
	all.append(Paper.new("zebs_note", "desk", _flat(ZebPlay.DESK_NOTE), ErrandPlay.PAPER, 0.004, 0.40))      # across the keys, over both edges of the keyboard
	all.append(Paper.new("telephone", "desk", _flat(ZebPlay.DESK_PHONE.translated(Vector3(0, 0.014, 0))), Vector2(0.046, 0.106), 0.020))
	# On the walls and the glass.
	all.append(Paper.new("glass", "office", SpringDesk.ON_GLASS * Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO), A5))
	all.append(Paper.new("pinned", "office", MarchPlay.PINNED.translated_local(Vector3(0, 0, 0.002)), A5, 0.006))
	all.append(Paper.new("slip", "office", MarchPlay.SLIP.translated_local(Vector3(0, 0, 0.002)), A5, 0.006))
	all.append(Paper.new("how_hangs", "office", StandardPlay.WALL, StandardPlay.SHEET, 0.006))
	all.append(Paper.new("rota", "office", PhoneDesk.ON_WALL.translated_local(Vector3(0, 0, 0.002)), A4, 0.006))
	all.append(Paper.new("note_of_old", "office", _flat(ErrandPlay.ON_GLASS) * Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO), ErrandPlay.PAPER, 0.007))
	all.append(Paper.new("list", "office", Transform3D(Basis(Vector3.UP, PI * 0.5) * Basis(Vector3.BACK, deg_to_rad(FixPlay.LIST_LEAN)), FixPlay.LIST_AT), ErrandPlay.PAPER * FixPlay.LIST_SIZE))
	# In the garage. The pad is on a paper that curls, and the envelope and the paper for the school are on leads.
	all.append(Paper.new("garage_pad", "garage", _flat(SpringPad._at(SpringPad.ON_BENCH[SpringPad.PAD], SpringPad.BENCH_TOP)), SpringPad.PAGE, 0.011))
	all.append(Paper.new("garage_envelope", "garage", _flat(SpringPad._at(SpringPad.ON_BENCH[SpringPad.ENVELOPE], SpringPad.BENCH_TOP + 0.0036)), SpringPad.C5, 0.011))
	all.append(Paper.new("garage_hired", "garage", _flat(ErrandPlay.ON_TABLE), ErrandPlay.PAPER, 0.008))
	all.append(Paper.new("garage_note", "garage", _flat(ZebPlay.GARAGE_NOTE), ErrandPlay.PAPER, 0.006))
	all.append(Paper.new("garage_folder", "garage", _flat(ZebPlay.GARAGE_FOLDER), cover))
	var out: Dictionary[String, Paper] = {}
	for one: Paper in all:
		out[one.name] = one
	return out


# ---------------------------------------------------------------------------
# What is there

## Everything solid of a room, as [name, its corners three by three, the box round them], and its leads as [name, points, radius].
class Things:
	var solid: Array[Array] = []
	var leads: Array[Array] = []

	func add(node: Node, at: Transform3D, called: String, also_hidden: bool) -> void:
		if NOT_THERE.has(str(node.name)):
			return
		var here: Transform3D = at
		if node is Node3D:
			if not (node as Node3D).visible and not also_hidden:
				return
			here = at * (node as Node3D).transform
		if node is CableRun:
			if (node as CableRun).points.size() > 1:
				leads.append([called, here * CableRun.smooth_path((node as CableRun).points, 0.005), (node as CableRun).radius])
		elif node is MeshInstance3D and (node as MeshInstance3D).mesh != null:
			var corners: PackedVector3Array = here * (node as MeshInstance3D).mesh.get_faces()
			if not corners.is_empty():
				solid.append([called, corners, here * (node as MeshInstance3D).mesh.get_aabb()])
		for child: Node in node.get_children():
			add(child, here, called + "/" + str(child.name), also_hidden)


## The desk stands where the player has put it, and what is on it goes with it: it is measured from its own middle.
static func _things(on: String, brown_paper: bool = false) -> Things:
	var out := Things.new()
	var room: Node = (load("res://game/garage/garage.tscn" if on == "garage" else "res://game/places/office.tscn") as PackedScene).instantiate()
	if on == "office":
		(room as OfficeRoom).set_paper(brown_paper)
		for child: Node in room.get_children():
			if child.name != &"Desk":
				out.add(child, Transform3D.IDENTITY, str(child.name), false)
	elif on == "desk":
		for child: Node in room.get_node("Desk").get_children():
			out.add(child, Transform3D.IDENTITY, str(child.name), true)
	else:
		out.add(room.get_node("Firm"), Transform3D.IDENTITY, "Firm", false)
	room.free()
	return out


## What is wrong with how a paper lies. Empty when nothing is.
static func _faults(paper: Paper, things: Things) -> PackedStringArray:
	var out := PackedStringArray()
	var back: Transform3D = paper.at.affine_inverse()
	var nearest := PackedFloat32Array()       # for each point the highest surface that is not in front of the paper
	nearest.resize(GRID * GRID)
	nearest.fill(-1.0)
	var box := AABB(Vector3(-paper.size.x * 0.5, -paper.size.y * 0.5, -BEHIND), Vector3(paper.size.x, paper.size.y, BEHIND + IN_FRONT))
	var step: Vector2 = paper.size * 0.96 / float(GRID - 1)
	var first: Vector2 = -paper.size * 0.48
	for one: Array in things.solid:
		if not (back * (one[2] as AABB)).grow(0.001).intersects(box):
			continue
		var corners: PackedVector3Array = back * (one[1] as PackedVector3Array)
		var is_in: int = 0
		for i: int in range(0, corners.size() - 2, 3):
			var a: Vector3 = corners[i]
			var b: Vector3 = corners[i + 1]
			var c: Vector3 = corners[i + 2]
			var low: Vector3 = a.min(b).min(c)
			var high: Vector3 = a.max(b).max(c)
			if low.z > IN_FRONT or high.z < -BEHIND or low.x > -first.x or high.x < first.x or low.y > -first.y or high.y < first.y:
				continue
			var across: float = (b.y - c.y) * (a.x - c.x) + (c.x - b.x) * (a.y - c.y)
			if absf(across) < 1e-12:
				continue
			for x: int in range(maxi(0, ceili((low.x - first.x) / step.x)), mini(GRID - 1, floori((high.x - first.x) / step.x)) + 1):
				for y: int in range(maxi(0, ceili((low.y - first.y) / step.y)), mini(GRID - 1, floori((high.y - first.y) / step.y)) + 1):
					var at: Vector2 = first + step * Vector2(x, y)
					var u: float = ((b.y - c.y) * (at.x - c.x) + (c.x - b.x) * (at.y - c.y)) / across
					var v: float = ((c.y - a.y) * (at.x - c.x) + (a.x - c.x) * (at.y - c.y)) / across
					if u < 0.0 or v < 0.0 or u + v > 1.0:
						continue
					var z: float = u * a.z + v * b.z + (1.0 - u - v) * c.z
					if z > TOUCHES and z < IN_FRONT:
						is_in += 1
					elif z <= TOUCHES:
						nearest[y * GRID + x] = maxf(nearest[y * GRID + x], z)
		if is_in > 0:
			out.append("%s is in or under %s" % [paper.name, one[0]])
	var held: int = 0
	for z: float in nearest:
		held += int(z >= -paper.gap)
	if float(held) / float(nearest.size()) < paper.held:
		out.append("%s lies on nothing: %d%% of it has something within %.0f mm" % [paper.name, roundi(100.0 * held / nearest.size()), paper.gap * 1000.0])
	for lead: Array in things.leads:
		for point: Vector3 in back * (lead[1] as PackedVector3Array):
			if absf(point.x) < paper.size.x * 0.5 and absf(point.y) < paper.size.y * 0.5 and point.z + float(lead[2]) > 0.0025 and point.z < IN_FRONT:
				out.append("%s goes through %s, %.1f mm over it" % [lead[0], paper.name, point.z * 1000.0])
				break
	return out


# ---------------------------------------------------------------------------

func _look_at(on: String) -> void:
	var things: Things = _things(on)
	check(things.solid.size() > 5, "%s has things in it: %d" % [on, things.solid.size()])
	for paper: Paper in _papers().values():
		if paper.on == on:
			for fault: String in _faults(paper, things):
				check(false, fault)


func test_on_the_desk() -> void:
	_look_at("desk")


func test_on_the_walls_and_the_glass() -> void:
	_look_at("office")


func test_in_the_garage() -> void:
	_look_at("garage")


## How much of `lower` is hidden by `upper`, and the least there is between them there.
static func _hides(upper: Paper, lower: Paper) -> Array:
	var back: Transform3D = upper.at.affine_inverse() * lower.at
	var hidden: int = 0
	var apart: float = INF
	var over: float = 0.0
	for x: int in GRID * 2 + 1:
		for y: int in GRID * 2 + 1:
			var point: Vector3 = back * Vector3((float(x) / float(GRID * 2) - 0.5) * lower.size.x, (float(y) / float(GRID * 2) - 0.5) * lower.size.y, 0.0)
			if absf(point.x) < upper.size.x * 0.5 and absf(point.y) < upper.size.y * 0.5:
				hidden += 1
				apart = minf(apart, absf(point.z))
				over -= point.z
	return [float(hidden) / pow(GRID * 2 + 1, 2.0), apart, over]


func test_none_hides_another() -> void:
	var papers: Dictionary[String, Paper] = _papers()
	papers.merge(_on_the_hooks())
	for when: String in MOMENTS:
		var there: Array = (MOMENTS[when] as Array).duplicate()
		if papers[str(there[0])].on == "desk":
			there.append_array(WORKS)
		for i: int in there.size():
			for j: int in range(i + 1, there.size()):
				var one: Paper = papers[str(there[i])]
				var other: Paper = papers[str(there[j])]
				var found: Array = _hides(one, other)
				if float(found[0]) == 0.0:
					continue
				var is_over: bool = float(found[2]) > 0.0
				var share: float = float(_hides(one, other)[0] if is_over else _hides(other, one)[0])
				var names: Array = [when, one.name if is_over else other.name, other.name if is_over else one.name]
				check(share <= HIDDEN, "%s: %s hides %d%% of %s" % [names[0], names[1], roundi(share * 100.0), names[2]])
				check(share < 0.01 or float(found[1]) >= 0.0005 or one.name == "parts" or other.name == "parts", "%s: %s and %s are in each other" % names)


# ---------------------------------------------------------------------------
# The sheet for the sign, the hooks and the long wall

## It is on the brown paper while that is up and on the glass when it is down, and the roll goes by behind it.
func test_the_sheet_for_the_sign() -> void:
	for is_up: bool in [true, false]:
		var room := (load("res://game/places/office.tscn") as PackedScene).instantiate() as OfficeRoom
		room.set_paper(is_up)
		var at: Transform3D = (room.get_node("Papers/SignPaper") as Node3D).transform
		room.free()
		for fault: String in _faults(Paper.new("sign", "office", _flat(at.orthonormalized()), A4 * 1.6, 0.007), _things("office", is_up)):
			check(false, "%s, with the brown paper %s" % [fault, "up" if is_up else "down"])
	var room := (load("res://game/places/office.tscn") as PackedScene).instantiate() as OfficeRoom
	room.set_paper(true)
	var passed: int = 0
	for i: int in range(1, 40):
		room.call("_roll_paper", 1.0 - float(i) / 40.0)
		var roll := room.get("_paper_roll") as MeshInstance3D
		var sheet := room.get_node("Papers/SignPaper") as Node3D
		var thick: float = (roll.mesh as CylinderMesh).top_radius
		if absf(roll.position.y - sheet.position.y) < A4.y * 0.8 + thick:
			passed += 1
			check(sheet.position.z + 0.002 < roll.position.z - thick, "The roll goes through the sheet at %.2f" % roll.position.y)
	check(passed > 5, "The roll goes by it")
	room.free()


## The marks of the board as they are in the room.
static func _hooks() -> Array[Transform3D]:
	var room: Node = (load("res://game/places/office.tscn") as PackedScene).instantiate()
	var board := room.get_node("Salon/Hooks") as Node3D
	var out: Array[Transform3D] = [(room.get_node("Salon") as Node3D).transform * board.transform]
	for number: int in range(1, 5):
		var hook := board.find_child("Hook_%d" % number, true, false) as Node3D
		var at: Vector3 = hook.position
		var above: Node = hook.get_parent()
		while above != room:
			at = (above as Node3D).transform * at
			above = above.get_parent()
		out.append(Transform3D(Basis.IDENTITY, at))
	room.free()
	return out


static func _on_the_hooks() -> Dictionary[String, Paper]:
	var hooks: Array[Transform3D] = _hooks()
	var face: Basis = hooks[0].basis.orthonormalized()
	var out: Dictionary[String, Paper] = {}
	for number: int in range(1, 5):
		out["hook_%d" % number] = Paper.new("hook_%d" % number, "office", _flat(ErrandPlay.on_hook(face, hooks[number].origin, number)), ErrandPlay.PAPER)
		out["bill_%d" % number] = Paper.new("bill_%d" % number, "office", BillPlay.on_hook(face, hooks[number].origin), BillDrawing.PAD / 1000.0)
	return out


## Whether something of the hooks goes through a paper within 2 cm of its upper edge, with paper left over it.
static func _is_hung(paper: Paper, things: Things) -> bool:
	var back: Transform3D = paper.at.affine_inverse()
	for one: Array in things.solid:
		if not str(one[0]).begins_with("Salon/Hooks"):
			continue
		var corners: PackedVector3Array = back * (one[1] as PackedVector3Array)
		for i: int in range(0, corners.size() - 2, 3):
			for side: int in 3:
				var from: Vector3 = corners[i + side]
				var to: Vector3 = corners[i + (side + 1) % 3]
				if (from.z > 0.0) == (to.z > 0.0):
					continue
				var through: Vector3 = from.lerp(to, from.z / (from.z - to.z))
				if absf(through.x) < 0.02 and through.y < paper.size.y * 0.5 - 0.001 and through.y > paper.size.y * 0.5 - 0.02:
					return true
	return false


func test_on_the_hooks() -> void:
	var things: Things = _things("office")
	var others := Things.new()
	others.solid = things.solid.filter(func(one: Array) -> bool: return not str(one[0]).begins_with("Salon/Hooks"))
	others.leads = things.leads
	var papers: Dictionary[String, Paper] = _on_the_hooks()
	check(papers.size() == 8, "four hooks, and two kinds of paper")
	for paper: Paper in papers.values():
		check(_is_hung(paper, things), "%s: the hook goes through its upper edge" % paper.name)
		paper.held = 0.0
		for fault: String in _faults(paper, others):
			check(false, fault)
		var low: Paper = Paper.new(paper.name, "office", paper.at.translated(Vector3(0, -0.020, 0)), paper.size)
		check(not _is_hung(low, things), "%s: two centimetres lower it hangs on nothing" % paper.name)


## Everything that data/wall.json has a place for at the office, all of it at once and in the order it is hung, and the list beside it.
func test_the_drawings_on_the_long_wall() -> void:
	var part: Dictionary = (JSON.parse_string(FileAccess.get_file_as_string(PaperWall.WALL_PATH)) as Dictionary)["office"]
	var strip: float = SketchSheet.STRIP_HIGH / SketchSheet.SIZE.x
	var whole: float = PaperWall.DRAWING_HIGH / SketchSheet.SIZE.x
	var hung: Array[Array] = [["garage", part["papers"]["garage"], whole], ["micke", part["papers"]["micke"], strip]]
	for spot: Dictionary in part["next"]:
		hung.append(["customer_%d" % hung.size(), spot, strip])
	for place: String in ["contract:clinic", "clinic", "mill", "school"]:
		hung.append([place, part["papers"][place], PaperWall.LETTER.y / PaperWall.LETTER.x if place.begins_with("contract") else whole])
	check(hung.size() == (part["papers"] as Dictionary).size() + (part["next"] as Array).size(), "every place is looked at")
	for spot: Dictionary in part["drawings"]:
		hung.append(["call_%d" % hung.size(), spot, CallPaper.SIZE.y / CallPaper.SIZE.x])
	var boxes: Array[Rect2] = []
	for one: Array in hung:
		boxes.append(PaperWall.box_of(one[1], Vector2(1.0, float(one[2])) * float(one[1]["wide"])))
	var layer: PackedInt32Array = PaperWall.layers(boxes)
	var room: Node = (load("res://game/places/office.tscn") as PackedScene).instantiate()
	var wall: Transform3D = (room.get_node("Papers/Wall") as Node3D).transform
	room.free()
	var things: Things = _things("office")
	var papers: Array[Paper] = [_papers()["list"]]
	for i: int in hung.size():
		var spot: Dictionary = hung[i][1]
		var at := Transform3D(Basis(Vector3.BACK, deg_to_rad(float(spot["lean"]))), Vector3(float(spot["at"][0]), float(spot["at"][1]), PaperWall.APART * float(layer[i])))
		papers.append(Paper.new(hung[i][0], "office", wall * at, Vector2(1.0, float(hung[i][2])) * float(spot["wide"]), 0.012))
	for i: int in papers.size():
		for fault: String in _faults(papers[i], things):
			check(false, fault)
		for j: int in range(i + 1, papers.size()):
			var found: Array = _hides(papers[j], papers[i])
			check(float(found[0]) <= 0.10, "%s hides %d%% of %s" % [papers[j].name, roundi(float(found[0]) * 100.0), papers[i].name])
			check(float(found[0]) == 0.0 or float(found[1]) > 0.002, "%s and %s are in each other" % [papers[j].name, papers[i].name])


## A paper that is added to one of the tables is looked at here too.
func test_every_paper_is_looked_at() -> void:
	var papers: Dictionary[String, Paper] = _papers()
	var seen: Dictionary = {"glass": true, "note_of_old": true, "list": true}        # alone in the window, and with the drawings: see below
	for when: String in MOMENTS:
		for id: String in MOMENTS[when]:
			seen[id] = true
	for id: String in WORKS:
		seen[id] = true
	for id: String in papers:
		check(seen.has(id), "%s is in one of the moments" % id)
	papers.merge(_on_the_hooks())
	for id: String in seen:
		check(papers.has(id), "%s is a paper" % id)


## Where some of them were before 31 December 2026: under the computer, in the air before the window and in the middle of the garage.
func test_the_old_places_are_faults() -> void:
	var desk: Things = _things("desk")
	for old: Array in [["shop", [0.625, 0.045, -0.24], SpringDesk.SIZES["shop"]], ["tyres", [0.855, 0.110, 0.34], A5]]:
		check(not _faults(Paper.new(old[0], "desk", _on_desk(old[1], 0.0024), old[2], 0.006), desk).is_empty(), "%s was under the computer" % old[0])
	var glass := Transform3D(SpringDesk.ON_GLASS.basis * Basis(Vector3.UP, PI), Vector3(-0.98, 1.36, 3.354))
	check(not _faults(Paper.new("glass", "office", glass, A5), _things("office")).is_empty(), "The note hung in the air")
	var garage: Things = _things("garage")
	check(not _faults(Paper.new("hired", "garage", _flat(Transform3D(Basis(Vector3.UP, 0.22), Vector3(-0.62, 0.763, -1.62))), A5), garage).is_empty(), "The paper for the school hung in the air")
	check(not _faults(Paper.new("pad", "garage", _flat(SpringPad._at([0.02, -2.545, 0.16, 0.0], SpringPad.BENCH_TOP)), SpringPad.PAGE), garage).is_empty(), "The pad was in the computer")
