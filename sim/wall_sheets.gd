class_name WallSheets
extends RefCounted
## The drawings of the networks the firm looks after: which there are, on which wall they hang, and which of them
## the player still has in a pocket.
##
## A drawing that was taken along to a customer is in the pocket when the player drives away from there. Back at
## the desk it can be put up again. Whoever does something else finds it on the wall the next time: it is there as
## soon as the player has left the room it hangs in, or gone home. Nothing in the story ever waits for it.
##
## A sheet is called after the place it shows, or after the customer whose machine is on it. A new customer that is
## visited is added to VISITED, and to data/sketch.json. Where each hangs is in data/wall.json.

const OURS := "garage"
## A drawing from one of Zeb's calls, before the name of the call.
const CALL := "zeb:"
## The network Zeb has drawn and built by himself. It is no place in the game, so the drawing is all there is of it.
const OWN_PATH := "res://data/zeb_sheet.json"
## The customers that are driven to, in the order the firm got to know them.
const VISITED: PackedStringArray = [OutWork.CLINIC, MillWork.MILL, SchoolDay.SITE]


## Every sheet there is, in the order they were put up. The garage is only drawn once the firm has moved out of it:
## nobody needs a drawing of the room they stand in.
static func sheets(state: Dictionary) -> Array[String]:
	var firm: Dictionary = state["firm"]
	var out: Array[String] = []
	if wall_place(firm) != OURS:
		out.append(OURS)
	var customers: Dictionary = firm.get("customers", {}) as Dictionary
	for customer: String in customers:
		if str((customers[customer] as Dictionary)["state"]) in ["invoiced", "paid"]:
			out.append(customer)
	for place: String in VISITED:
		if not ((firm.get(place, {}) as Dictionary).get("looked", []) as Array).is_empty():
			out.append(place)
	# What was drawn while Zeb was on the phone hangs at the office once he has hung up for good. The wall in the garage has no
	# room for it: there they lie in his folder.
	if wall_place(firm) == OURS:
		return out
	for one: Dictionary in (firm.get("zeb", {}) as Dictionary).get("calls", []):
		out.append(CALL + str(one["id"]))
	var own: Dictionary = own_drawing(firm.get("zeb", {}) as Dictionary)
	if not own.is_empty():
		out.append(CALL + str(own["id"]))
	return out


## What Zeb drew by himself, as ZebCall.drawing() gives the others, with "customer", "date" and what the folder says about it. {} before he has told about it: see
## ZebAway.snapshot(). `zeb` is firm.zeb.
static func own_drawing(zeb: Dictionary) -> Dictionary:
	var form: Dictionary = (zeb.get("away", {}) as Dictionary).get("form", {}) as Dictionary
	if str(form.get("state", "")) != ZebAway.DONE:
		return {}
	var shop: Dictionary = form["shop"]
	return (OutWork.read_file(OWN_PATH)["own_drawing"] as Dictionary).duplicate(true).merged({"title": shop["title"], "customer": shop["customer"], "date": shop["date"], "text": form["folder_text"]})


## The drawing from one of Zeb's calls, or the one he made by himself. `id` is without CALL.
static func call_drawing(zeb: Dictionary, id: String) -> Dictionary:
	var own: Dictionary = own_drawing(zeb)
	return own if str(own.get("id", "")) == id else (zeb["drawings"] as Dictionary)[id]


## Every thing there can be on that drawing, for CallLayout.setup().
static func call_things(id: String) -> Dictionary:
	var own: Dictionary = OutWork.read_file(OWN_PATH)["own_drawing"]
	if str(own["id"]) != id:
		return Zeb.info(id)["things"]
	var out: Dictionary = {}
	for thing: Dictionary in own["things"]:
		out[thing["id"]] = thing
	return out


static func is_customer(state: Dictionary, sheet: String) -> bool:
	return (state["firm"].get("customers", {}) as Dictionary).has(sheet)


## What hangs there now.
static func pinned(state: Dictionary) -> Array[String]:
	var away: Array = pocket(state)
	return sheets(state).filter(func(sheet: String) -> bool: return not away.has(sheet))


static func pocket(state: Dictionary) -> Array:
	return (state["firm"] as Dictionary).get("pocket", []) as Array


## The room they hang in: by the bench in the garage, and at the office from the evening there is a desk in it.
## `firm` is the firm's part of the state.
static func wall_place(firm: Dictionary) -> String:
	return OutWork.OFFICE if str((firm.get("office", {}) as Dictionary).get("desk", "")) != "" else OURS


# ---------------------------------------------------------------------------
# What the host does with them

static func _wall(sim: NetworkSim) -> String:
	return OutWork.OFFICE if sim.firm.office.desk != "" else OURS


static func _has_drawn(sim: NetworkSim, place: String) -> bool:
	match place:
		OutWork.CLINIC:
			return not sim.firm.clinic.looked.is_empty()
		MillWork.MILL:
			return not sim.firm.mill.looked.is_empty()
	return not sim.firm.school.looked.is_empty()


## The player leaves the place they are in.
static func leave(sim: NetworkSim) -> void:
	if sim.place == _wall(sim):
		sim.firm.pocket.clear()
	elif VISITED.has(sim.place) and _has_drawn(sim, sim.place) and not sim.firm.pocket.has(sim.place):
		sim.firm.pocket.append(sim.place)


## Whether the player can put it up here and now.
static func can_pin(sim: NetworkSim, sheet: String) -> bool:
	return sim.place == _wall(sim) and sim.firm.pocket.has(sheet)


## From a save. One from before the wall has nothing in the pocket, so everything hangs. Null when it cannot be used.
static func read(saved: Variant) -> Variant:
	var out: Array[String] = []
	if saved == null:
		return out
	if not saved is Array:
		return null
	for sheet: Variant in saved as Array:
		if not sheet is String or not VISITED.has(str(sheet)) or out.has(str(sheet)):
			return null
		out.append(str(sheet))
	return out
