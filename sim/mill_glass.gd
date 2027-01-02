class_name MillGlass
extends RefCounted
## The fibre at the sawmill, as something that is put up by hand: the two converters on the walls, their power leads, the
## fibre on its drum, the plug that goes in through the wall of each house, and the hooks it hangs in on the way.
## Any order works. Light does not care whether the fibre hangs or lies in the sand, so only the plugs and the
## power decide what works. The hooks are for the tractor.
##
## What has been done is in MillJob.glass:
##   "open"   the box has been opened, and the things in it are there to be taken
##   "boxes"  for each converter {"wall", "along", "up", "power"}: millimetres from the wall's corner and from the floor
##   "ends"   for each house: "" while no plug has come in there, "in" while it hangs loose by the wall, or its port
##   "hung"   the hooks the fibre lies in
##   "at"     where the drum stands in the yard, millimetres in x and z, or [] while it is in the box
## The walls, the sockets and the hooks are in data/sites.json under "glass".

const IN := "in"
const SIDES: PackedStringArray = [MillYard.OFFICE, MillYard.SAW]
const BOX_OF: Dictionary[String, String] = {"office": "m_fo", "saw": "m_fs"}


static func fresh() -> Dictionary:
	return {"open": false, "boxes": {"m_fo": _no_box(), "m_fs": _no_box()}, "ends": {MillYard.OFFICE: "", MillYard.SAW: ""}, "hung": [], "at": []}


static func _no_box() -> Dictionary:
	return {"wall": "", "along": 0, "up": 0, "power": false}


## How it was before anybody had to do it by hand: everything up, with its plugs where the cables say.
static func all_up(ends: Dictionary) -> Dictionary:
	var out: Dictionary = fresh()
	var facts: Dictionary = facts_of()
	out["open"] = true
	for side: String in SIDES:
		out["boxes"][BOX_OF[side]] = ((facts["usual"] as Dictionary)[side] as Dictionary).merged({"power": true})
	out["ends"] = ends
	out["hung"] = hooks()
	out["at"] = ((facts["drum_ends"] as Array)).duplicate()
	return ClinicJob.whole(out)


static func facts_of() -> Dictionary:
	return (OutWork.read_file(NetworkSim.SITES_PATH)[MillWork.MILL] as Dictionary)["glass"]


static func hooks() -> Array:
	return (facts_of()["hooks"] as Array).map(func(hook: Dictionary) -> String: return str(hook["id"]))


static func _glass(sim: NetworkSim) -> Dictionary:
	return sim.firm.mill.glass


static func side_of(device_id: String) -> String:
	return str(BOX_OF.find_key(device_id)) if BOX_OF.values().has(device_id) else ""


# ---------------------------------------------------------------------------
# The converters

## Why a converter cannot sit there, as a key in data/command_errors.json, or "". Asked while the player still points.
## A strip of a wall can say its own reason, as a fifth value. A box that `hangs` there in an older game is let in, and then
## moved by move_old_boxes().
static func why_not_there(wall_id: String, along: int, up: int, hangs: bool = false) -> String:
	var facts: Dictionary = facts_of()
	if not (facts["walls"] as Dictionary).has(wall_id):
		return "GLASS_NO_WALL"
	var wall: Dictionary = facts["walls"][wall_id]
	var half: Array = facts["box_half"]
	if along < int(half[0]) or along > int(wall["long"]) - int(half[0]) or up < int(wall["low"]) or up > int(wall["high"]):
		return "GLASS_NO_WALL"
	for taken: Array in wall["taken"]:
		if hangs and taken.size() > 4:
			continue
		if along > int(taken[0]) - int(half[0]) and along < int(taken[1]) + int(half[0]) and up > int(taken[2]) - int(half[1]) and up < int(taken[3]):
			return str(taken[4]) if taken.size() > 4 else "GLASS_IN_THE_WAY"
	return "" if socket_for(wall_id, along, up) != "" else "GLASS_NO_SOCKET"


## The place nearest to this one on the same wall where a converter can sit, or Vector2i(-1, -1) when there is none within `most`
## millimetres. What is in the way has straight edges, so only the places along those edges are tried: this is asked while the player points.
static func nearest_place(wall_id: String, along: int, up: int, most: int) -> Vector2i:
	var facts: Dictionary = facts_of()
	var wall: Dictionary = facts["walls"][wall_id]
	var half: Array = facts["box_half"]
	var low := Vector2i(int(half[0]), int(wall["low"]))
	var high := Vector2i(int(wall["long"]) - int(half[0]), int(wall["high"]))
	var here := Vector2i(clampi(along, low.x, high.x), clampi(up, low.y, high.y))
	var over: Array[int] = [here.x]
	var tall: Array[int] = [here.y]
	for taken: Array in wall["taken"]:
		over.append_array([int(taken[0]) - int(half[0]), int(taken[1]) + int(half[0])])
		tall.append_array([int(taken[2]) - int(half[1]), int(taken[3])])
	var best := Vector2i(-1, -1)
	var least: float = most + 1.0
	for x: int in over:
		for y: int in tall:
			var far: float = Vector2(x - along, y - up).length()
			if far < least and why_not_there(wall_id, x, y) == "":
				least = far
				best = Vector2i(x, y)
	return best


## Older games let a converter hang where one cannot be hung now, such as behind the door by the saw. Such a box is moved
## to the nearest free place, on its own wall if there is one. It keeps its plugs, its lead and its settings.
static func move_old_boxes(sim: NetworkSim) -> void:
	for side: String in SIDES:
		var box: Dictionary = _glass(sim)["boxes"][BOX_OF[side]]
		if str(box["wall"]) != "" and why_not_there(box["wall"], box["along"], box["up"]) != "":
			box.merge(nearest_free(box["wall"], box["along"], box["up"]), true)


## The free place nearest to a point on a wall, as {"wall", "along", "up"}, or {} when there is none.
static func nearest_free(wall_id: String, along: int, up: int) -> Dictionary:
	var walls: Dictionary = facts_of()["walls"]
	var half: Array = facts_of()["box_half"]
	var ids: Array = [wall_id] + walls.keys().filter(func(id: String) -> bool: return id != wall_id and walls[id]["side"] == walls[wall_id]["side"])
	for id: String in ids:
		var wall: Dictionary = walls[id]
		var alongs: Array = range(int(half[0]), int(wall["long"]) - int(half[0]) + 1, 20) + [along]
		var ups: Array = range(int(wall["low"]), int(wall["high"]) + 1, 20) + [up]
		for taken: Array in wall["taken"]:
			alongs.append_array([int(taken[0]) - int(half[0]), int(taken[1]) + int(half[0])])
			ups.append_array([int(taken[2]) - int(half[1]), int(taken[3])])
		var best: Dictionary = {}
		var least: int = 0
		for a: int in alongs:
			for u: int in ups:
				var far: int = (a - along) * (a - along) + (u - up) * (u - up)
				if (best.is_empty() or far < least) and why_not_there(id, a, u) == "":
					best = {"wall": id, "along": a, "up": u}
					least = far
		if not best.is_empty():
			return best
	return {}


## The nearest socket its power lead gets to, going along the walls, or "".
static func socket_for(wall_id: String, along: int, up: int) -> String:
	var facts: Dictionary = facts_of()
	var wall: Dictionary = facts["walls"][wall_id]
	var from := Vector3i(int(wall["x"]) + int(wall["dx"]) * along, up, int(wall["z"]) + int(wall["dz"]) * along)
	var best: String = ""
	var least: int = int(facts["lead"]) + 1
	for id: String in facts["sockets"]:
		var socket: Dictionary = facts["sockets"][id]
		if str(socket["side"]) != str(wall["side"]):
			continue
		var far: int = absi(from.x - int(socket["at"][0])) + absi(from.y - int(socket["at"][1])) + absi(from.z - int(socket["at"][2]))
		if far < least:
			least = far
			best = id
	return best


static func hang_box(sim: NetworkSim, wall_id: String, along: int, up: int) -> String:
	var id: String = BOX_OF[str(facts_of()["walls"][wall_id]["side"])]
	(_glass(sim)["boxes"][id] as Dictionary).merge({"wall": wall_id, "along": along, "up": up, "power": false}, true)
	sim.dev(id).present = true
	sim.firm.mill.note("looked", id)
	sim._settle()
	return id


static func take_box(sim: NetworkSim, id: String) -> void:
	_glass(sim)["boxes"][id] = _no_box()
	sim._factory(sim.dev(id))
	sim._settle()


## False for a converter whose power lead is not in a socket.
static func has_lead_in(sim: NetworkSim, id: String) -> bool:
	return not sim.dev(id).present or bool(_glass(sim)["boxes"][id]["power"])


static func has_dark(sim: NetworkSim) -> bool:
	return bool(_glass(sim)["open"]) and BOX_OF.values().any(func(id: String) -> bool: return sim.has_device(id) and not has_lead_in(sim, id))


# ---------------------------------------------------------------------------
# The fibre

static func has_come_in(sim: NetworkSim, side: String) -> bool:
	return str(_glass(sim)["ends"][side]) != ""


## Both plugs are indoors, one in each house, so there is nothing more to roll out.
static func is_laid(sim: NetworkSim) -> bool:
	return has_come_in(sim, MillYard.OFFICE) and has_come_in(sim, MillYard.SAW)


## The fibre between the converters, or -1.
static func cable(sim: NetworkSim) -> int:
	return sim.port_at("m_fo/fibre").cable_id if sim.has_device("m_fo") else -1


## Whether the drum stands so near that the fibre reaches: in millimetres, in the plane of the yard.
static func is_drum_by(sim: NetworkSim, place: Array, reach: int) -> bool:
	var at: Array = _glass(sim)["at"]
	return at.size() == 2 and Vector2(int(at[0]) - int(place[0]), int(at[1]) - int(place[1])).length() <= reach


## Whether the fibre can be lifted into a hook: it lies all the way, or it has come in somewhere and the drum has been
## taken as far as the hook, seen from that house.
static func passes(sim: NetworkSim, hook_id: String) -> bool:
	return gets_to(_glass(sim), hook_id)


## The same from what a player's computer knows.
static func gets_to(glass: Dictionary, hook_id: String) -> bool:
	var inside: Array = Array(SIDES).filter(func(side: String) -> bool: return str(glass["ends"][side]) != "")
	if inside.size() == SIDES.size():
		return true
	if inside.is_empty() or (glass["at"] as Array).size() != 2:
		return false
	var first: String = str(inside[0])
	for hook: Dictionary in facts_of()["hooks"]:
		if str(hook["id"]) == hook_id:
			return way_to(first, hook["foot"]) <= way_to(first, glass["at"]) + int(facts_of()["slack"])
	return false


## How far a place in the yard is from a house, along the way the fibre goes.
static func way_to(side: String, place: Array) -> int:
	var line: Array = facts_of()["way"]
	var best: float = INF
	var out: float = 0.0
	var gone: float = 0.0
	var point := Vector2(int(place[0]), int(place[1]))
	for i: int in line.size() - 1:
		var a := Vector2(int(line[i][0]), int(line[i][1]))
		var b := Vector2(int(line[i + 1][0]), int(line[i + 1][1]))
		var near: Vector2 = Geometry2D.get_closest_point_to_segment(point, a, b)
		if near.distance_to(point) < best:
			best = near.distance_to(point)
			out = gone + a.distance_to(near)
		gone += a.distance_to(b)
	return roundi(out if side == MillYard.OFFICE else gone - out)


## Pull one plug of the fibre. The other one stays where it is.
static func pull(sim: NetworkSim, port_id: String) -> void:
	sim.disconnect_cable(sim.port_at(port_id).cable_id)
	_glass(sim)["ends"][side_of(sim.device_of(port_id))] = IN


static func unplug_both(sim: NetworkSim) -> void:
	for side: String in SIDES:
		if has_come_in(sim, side):
			_glass(sim)["ends"][side] = IN


## After every command there: a plug that has got a cable sits in its port, and one whose converter has gone hangs loose.
static func tidy(sim: NetworkSim) -> void:
	if not sim.has_device("m_fo") or not bool(_glass(sim)["open"]):
		return
	for side: String in SIDES:
		var id: String = BOX_OF[side]
		if cable(sim) >= 0:
			_glass(sim)["ends"][side] = id + "/fibre"
		elif has_come_in(sim, side) and not sim.dev(id).present:
			_glass(sim)["ends"][side] = IN


## The morning after it began to work: Rolf has got what lay in the sand up on its hooks before he started the tractor.
static func new_day(sim: NetworkSim) -> void:
	if bool(_glass(sim)["open"]) and cable(sim) >= 0 and sim.firm.mill.has_come_to(MillJob.MENDED) and not sim.firm.mill.is_storm_open():
		_glass(sim)["hung"] = hooks()


## Whether a save can be as it says.
static func fits(sim: NetworkSim) -> bool:
	var glass: Dictionary = _glass(sim)
	var is_placed: bool = sim.firm._orders.any(func(order: Dictionary) -> bool:
		return str(order["item"]) == "fibre_set" and str(order.get("site", "")) == MillWork.MILL and str(order["state"]) == "placed")
	if bool(glass["open"]) != is_placed:
		return false
	for side: String in SIDES:
		var id: String = BOX_OF[side]
		var box: Dictionary = glass["boxes"][id]
		if sim.dev(id).present != (str(box["wall"]) != ""):
			return false
		if str(box["wall"]) != "" and (why_not_there(str(box["wall"]), int(box["along"]), int(box["up"]), true) != "" or str(facts_of()["walls"][box["wall"]]["side"]) != side):
			return false
		if str(box["wall"]) == "" and bool(box["power"]):
			return false
		if not str(glass["ends"][side]) in ["", IN, id + "/fibre"] or (str(glass["ends"][side]) == id + "/fibre" and not sim.dev(id).present):
			return false
	if (cable(sim) >= 0) != (str(glass["ends"]["office"]) == "m_fo/fibre" and str(glass["ends"]["saw"]) == "m_fs/fibre"):
		return false
	return bool(glass["open"]) or glass == fresh()


## Whether what stands in a save has the shape of it.
static func is_shaped(glass: Variant) -> bool:
	if not glass is Dictionary or not ClinicJob.is_like((glass as Dictionary).get("open", null), false) or not (glass as Dictionary).get("boxes", null) is Dictionary \
			or not (glass as Dictionary).get("ends", null) is Dictionary or not (glass as Dictionary).get("hung", null) is Array or not (glass as Dictionary).get("at", null) is Array:
		return false
	var pattern: Dictionary = _no_box()
	for side: String in SIDES:
		var box: Variant = (glass["boxes"] as Dictionary).get(BOX_OF[side], null)
		if not (glass["ends"] as Dictionary).get(side, null) is String or not box is Dictionary or not pattern.keys().all(func(key: String) -> bool: return ClinicJob.is_like((box as Dictionary).get(key, null), pattern[key])):
			return false
	if not (glass["hung"] as Array).all(func(hook: Variant) -> bool: return hooks().has(hook)):
		return false
	return (glass["at"] as Array).size() in [0, 2] and (glass["at"] as Array).all(func(number: Variant) -> bool: return number is int)


# ---------------------------------------------------------------------------
# What is left to do, for Jocke. All of it from the state, since a player's computer has nothing else.

static func _of(state: Dictionary) -> Dictionary:
	return state["firm"]["mill"]["glass"]


static func is_open(state: Dictionary) -> bool:
	return bool(_of(state)["open"])


static func is_low(state: Dictionary) -> bool:
	return is_open(state) and str(_of(state)["ends"]["office"]) != "" and str(_of(state)["ends"]["saw"]) != "" and (_of(state)["hung"] as Array).size() < hooks().size()


## The houses whose converter is not on the wall, or hangs there without power.
static func without(state: Dictionary, what: String) -> Array:
	return Array(SIDES).filter(func(side: String) -> bool:
		var box: Dictionary = _of(state)["boxes"][BOX_OF[side]]
		return str(box["wall"]) == "" if what == "box" else str(box["wall"]) != "" and not bool(box["power"]))


## The next step while the fibre is being put up, or "" when what is left is to plug things in. Whatever has been begun is finished first.
static func step(state: Dictionary) -> String:
	if not is_open(state):
		return ""
	var ends: Dictionary = _of(state)["ends"]
	if not without(state, "power").is_empty():
		return "mill_fibre_power"
	if str(ends["office"]) == "" and str(ends["saw"]) == "" and without(state, "box").size() == 2:
		return "mill_fibre_walls"
	if str(ends["office"]) == "" or str(ends["saw"]) == "":
		return "mill_fibre_run"
	return "mill_fibre_walls" if not without(state, "box").is_empty() else ""


## What is plugged in next once everything is up, one thing at a time and one house at a time: {"do", "side"}, or {}.
## `here` is the house the player is in. The computer in the saw house has one socket, so the old cable comes out of it first.
static func next_plug(state: Dictionary, here: String) -> Dictionary:
	if not is_open(state) or step(state) != "":
		return {}
	var black: Array = ((state["firm"]["mill"] as Dictionary).get("black_in", []) as Array).map(func(one: Dictionary) -> String: return str(one["spot"]))
	var sides: Array = Array(SIDES).duplicate()  # the constant itself would change places
	if sides.has(here):
		sides.erase(here)
		sides.push_front(here)
	for side: String in sides:
		if str(_of(state)["ends"][side]) == IN:
			return {"do": "fibre", "side": side}
		if str(state["devices"][BOX_OF[side]]["ports"]["lan"]["peer"]) != "":
			continue
		return {"do": "black" if side == MillYard.SAW and black.has(side) else "lan", "side": side}
	for side: String in sides:
		if black.has(side):
			return {"do": "black", "side": side}
	return {}


## What his lines about it need: which house, and which hooks. The words are under "glass" in data/site_steps.json.
static func values(state: Dictionary) -> Dictionary:
	if not is_open(state):
		return {}
	var words: Dictionary = OutWork.read_file("res://data/site_steps.json")["glass"]
	var ends: Dictionary = _of(state)["ends"]
	var empty: Array = Array(SIDES).filter(func(side: String) -> bool: return str(ends[side]) == "")
	var low: Array = (facts_of()["hooks"] as Array).filter(func(hook: Dictionary) -> bool: return not (_of(state)["hung"] as Array).has(hook["id"])).map(func(hook: Dictionary) -> String: return str(words["hooks"][hook["id"]]))
	var hooks_text: String = ", ".join(PackedStringArray(low.slice(0, -1))) + (" and " if low.size() > 1 else "") + str(low[-1] if not low.is_empty() else "")
	return {"glass_box": words["box"][_which(without(state, "box"))], "glass_power": words["power"][_which(without(state, "power"))], "glass_end": words["end"][_which(empty)], "glass_hooks": hooks_text}


static func _which(sides: Array) -> String:
	return "both" if sides.size() > 1 else "none" if sides.is_empty() else str(sides[0])
