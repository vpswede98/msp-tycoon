class_name Roofs
extends RefCounted
## Over the roofs: a Saturday afternoon on the roof over our office, with one of two flat antennas. The other hangs on the garage, and when they
## look at each other there is a network cable of air between the two houses.
##
## This class holds the state and the work on the roof: what hangs there, which way it looks and how strong the other one is heard. When it
## happens is in RoofDays, what goes over the air and the copy every night in RoofWay, and what Jocke wants next in GuideRoofs. The shape of the
## signal is in data/roofs.json. Nothing of it is left to chance. docs/ROOFS_BUILD.md, section 5, is the contract.

const PATH := "res://data/roofs.json"
const WORDS := "res://data/roofs_words.json"
## In "place" of the state while the player is up there. It is on no map: the way there is the stairs of our own house.
const SITE := "roof"

const NONE := "none"        ## nobody has said anything of it
const TOLD := "told"        ## Jocke calls from the roof, and waits for an answer
const NO := "no"            ## the player said no, or never picked up
const ORDERED := "ordered"  ## agreed: what is missing is ordered, and then it is the Saturday
const READY := "ready"      ## the Saturday has come, and nobody has been up yet
const UP := "up"            ## the player has been up there
const AIMED := "aimed"      ## the two have heard each other with the bolts tight
const LIT := "lit"          ## and the box in the office is joined to something
const OVER := "over"        ## the office has reached the server in the garage, and the internet had no part in it
const STATES: PackedStringArray = ["none", "told", "no", "ordered", "ready", "up", "aimed", "lit", "over"]
## From the Saturday on. The hatch stays open for whoever wants to go up again.
const OPEN_ROOF: PackedStringArray = ["ready", "up", "aimed", "lit", "over"]

const DISHES := "dishes"
const BOXES := "boxes"
const R8 := "r8"
const PARTS: PackedStringArray = ["dishes", "boxes", "r8"]
const OURS := "o_dish"
const THEIRS := "g_dish"
const JOCKE := "jocke"
## A trace that stopped before it got to the garage, and one whose answer never came back.
const SEEN_STOP := "stop"
const SEEN_BACK := "back"

## For a test: 1 lets it come and 0 does not, whatever the data says. -1 asks the data.
static var forced: int = -1

var state: String = NONE
## The Saturday it is, the first evening he called about it and the last one.
var day: int = -1
var told_day: int = -1
var last_call: int = -1
## The day the garage was reached, or -1.
var over_day: int = -1
## How much of it hangs there: 0 nothing, then the upper band, the lower band and the antenna.
var mounted: int = 0
var cable_down: bool = false
## Which way it looks, in degrees from straight at the garage. Plus is to the right and up.
var aim: Dictionary = {"side": 0.0, "up": 0.0}
var clamped: bool = false
## Who changed the router in the office: "you", "jocke" or "".
var r8_by: String = ""
var seen: Array = []
## What Jocke has been asked.
var asked: Array = []
## The last nights: [{"day", "state": "done", "part" or "none", "minutes", "share"}].
var nights: Array = []


## Whether it comes at all: "open_roofs" in data/site_work.json. Without routes there is nothing to do with it.
static func is_open() -> bool:
	return (forced == 1 if forced != -1 else bool(OutWork.read_file(OutWork.PATH).get("open_roofs", false))) and Routes.is_open()


static func value(key: String) -> Variant:
	return OutWork.read_file(PATH)[key]


static func words() -> Dictionary:
	return OutWork.read_file(WORDS)


## True from the evening he has called.
func is_on() -> bool:
	return state != NONE


func is_up_there() -> bool:
	return OPEN_ROOF.has(state)


# ---------------------------------------------------------------------------
# How strong the other one is heard

## The number Jocke reads out: how far under zero it is, so the smaller the better. "none" when there is nothing to hear.
static func signal_at(side: float, up: float) -> int:
	var its: Dictionary = value("signal")
	var best: float = float(its["none"])
	for top: Dictionary in its["tops"] as Array:
		var off: float = pow((side - float(top["side"])) / float(top["side_wide"]), 2.0) + pow((up - float(top["up"])) / float(top["up_wide"]), 2.0)
		best = minf(best, float(top["best"]) + float(its["off_at_width"]) * off)
	# The church tower stands in the way there, and takes its part from one step to the next.
	var tower: Dictionary = its["tower"]
	if side >= float(tower["from"]) and side <= float(tower["to"]):
		best += float(tower["worse"])
	return mini(roundi(best), int(its["none"]))


func strength() -> int:
	return signal_at(float(aim["side"]), float(aim["up"])) if cable_down and mounted == _all_of_it() else int(value("signal")["none"])


## "good", "slow" or "" for one that hears nothing it can use.
func quality() -> String:
	var now: int = strength()
	return "good" if now <= int(value("signal")["good"]) else "slow" if now <= int(value("signal")["works"]) else ""


## With loose bolts the wind turns it, so nothing goes over the air.
func holds() -> bool:
	return clamped and quality() != ""


static func _all_of_it() -> int:
	return (value("mount") as Array).size()


## The antennas are there when they hang there, and hear each other when ours looks that way. Asked after everything done up there and after a
## save has been read.
static func turn_on(sim: NetworkSim) -> void:
	var its: Roofs = sim.firm.roofs
	if not its.is_up_there():
		return
	sim.dev(OURS).present = its.mounted == _all_of_it()
	sim.air_up = its.holds()
	sim._settle()


# ---------------------------------------------------------------------------
# Yes or no

static func _refuse(sim: NetworkSim, code: String, values: Dictionary = {}, field: String = "") -> Dictionary:
	return NetCommand.refuse(code, sim.error_text(code, values), field)


static func check_answer(sim: NetworkSim) -> Dictionary:
	return NetCommand.accept() if sim.firm.roofs.state == TOLD else _refuse(sim, "ROOFS_NOT_ASKED")


static func answer(sim: NetworkSim, yes: bool) -> Dictionary:
	sim.firm.roofs.state = ORDERED if yes else NO
	RoofDays.settle(sim)
	return {"day": sim.firm.roofs.day} if yes else {}


# ---------------------------------------------------------------------------
# What is needed

## Which part an item in the shop is, or "".
static func part_of(item_id: String) -> String:
	for part: String in PARTS:
		if str(value("parts")[part]["item"]) == item_id:
			return part
	return ""


## True for what is only bought for the roof.
static func is_for_the_roof(item_id: String) -> bool:
	return part_of(item_id) in [DISHES, BOXES]


## The order it was bought as, or {}.
static func _order_of(firm: Firm, part: String) -> Dictionary:
	for order: Dictionary in firm._orders:
		if str(order["item"]) == str(value("parts")[part]["item"]) and str(order.get("site", "")) == OutWork.OFFICE and not str(order["state"]) in ["returned", "broken"]:
			return order
	return {}


static func _is_here(sim: NetworkSim, part: String) -> bool:
	if part == R8:
		return sim.has_device(OutWork.OFFICE_ROUTER) and sim.dev(OutWork.OFFICE_ROUTER).net_limit > 1 or str(_order_of(sim.firm, part).get("state", "")) == "arrived"
	return sim.firm.auction.owns_lots.has(str(value("parts")[part]["lot"])) or str(_order_of(sim.firm, part).get("state", "")) in ["arrived", "placed"]


## What nobody has bought yet.
static func missing(sim: NetworkSim) -> Array[String]:
	return _parts(func(part: String) -> bool: return not _is_here(sim, part) and _order_of(sim.firm, part).is_empty())


## What is bought and not here yet.
static func coming(sim: NetworkSim) -> Array[String]:
	return _parts(func(part: String) -> bool: return not _is_here(sim, part) and not _order_of(sim.firm, part).is_empty())


static func _parts(which: Callable) -> Array[String]:
	var out: Array[String] = []
	for part: String in PARTS:
		if bool(which.call(part)):
			out.append(part)
	return out


## The shop has the antennas and their boxes from when Jocke has called until ours hang there, if we have none.
static func is_for_sale(firm: Firm) -> bool:
	return firm.roofs.state == ORDERED


static func check_order(sim: NetworkSim, item_id: String, site: String) -> Dictionary:
	var item: Dictionary = sim.firm.item_info(item_id)
	if site != OutWork.OFFICE:
		return _refuse(sim, "ORDER_ONLY_THERE", {"place": Sites.called(sim, OutWork.OFFICE)}, "item")
	return NetCommand.accept() if missing(sim).has(part_of(item_id)) else _refuse(sim, "ALREADY_OWNED_OTHER", {"name": str(item["said"])}, "item")


# ---------------------------------------------------------------------------
# Up and down

static func check_up(sim: NetworkSim) -> Dictionary:
	var its: Roofs = sim.firm.roofs
	if sim.place == SITE:
		return _refuse(sim, "ROOFS_UP_ALREADY")
	if its.state == ORDERED:
		return _refuse(sim, "ROOFS_NOT_TODAY", {"date": GameDate.of(its.day)["text"]})
	if not its.is_up_there():
		return _refuse(sim, "ROOFS_NOT_ASKED")
	return NetCommand.accept() if sim.place == OutWork.OFFICE else _refuse(sim, "ROOFS_FROM_OFFICE")


## Up the stairs of our own house, through the attic and out at the hatch. Whoever goes up has not left the office: nothing is locked and no kilometres are driven. While the player
## climbs, Jocke hangs the other one on the garage.
static func go_up(sim: NetworkSim) -> Dictionary:
	var its: Roofs = sim.firm.roofs
	Sites.put_in_place(sim, SITE)
	sim.place = SITE
	if its.state == READY:
		its.state = UP
		RoofWay.hang_theirs(sim)
	its._pass_time(sim, "up")
	turn_on(sim)
	return {"place": SITE}


static func check_there(sim: NetworkSim) -> Dictionary:
	return NetCommand.accept() if sim.place == SITE else _refuse(sim, "ROOFS_NOT_THERE")


## Whatever has been done up there stays as it is.
static func go_down(sim: NetworkSim) -> Dictionary:
	sim.place = OutWork.OFFICE
	sim.known.erase(SITE)
	if sim.firm.roofs.holds():
		sim.firm.roofs._pass_time(sim, "down")
	return {"place": sim.place}


## The afternoon goes as fast as the work does. On another day there is no hurry.
func _pass_time(sim: NetworkSim, what: String) -> void:
	if sim.firm.day == day:
		sim.firm.clock = maxi(sim.firm.clock, RoofDays.begins(day) + int(value("minutes")[what]))


# ---------------------------------------------------------------------------
# The work

static func check_mount(sim: NetworkSim, part: String) -> Dictionary:
	var there: Dictionary = check_there(sim)
	if not bool(there["ok"]):
		return there
	var order: Array = value("mount")
	var at: int = order.find(part)
	if at < 0:
		return _refuse(sim, "ROOFS_NO_PART", {}, "part")
	if at < sim.firm.roofs.mounted:
		return _refuse(sim, "ROOFS_UP_THERE", {}, "part")
	return NetCommand.accept() if at == sim.firm.roofs.mounted else _refuse(sim, "ROOFS_FIRST_" + str(order[sim.firm.roofs.mounted]).to_upper(), {}, "part")


## The antenna hangs the way it came to hang when nobody held it straight.
static func mount(sim: NetworkSim, part: String) -> Dictionary:
	var its: Roofs = sim.firm.roofs
	its.mounted += 1
	if its.mounted == _all_of_it():
		its.aim = {"side": float(value("hangs")["side"]), "up": float(value("hangs")["up"])}
	its._pass_time(sim, part)
	turn_on(sim)
	return {"mounted": its.mounted}


static func check_cable(sim: NetworkSim) -> Dictionary:
	var there: Dictionary = _check_hangs(sim)
	if not bool(there["ok"]):
		return there
	return _refuse(sim, "ROOFS_CABLE_IN") if sim.firm.roofs.cable_down else NetCommand.accept()


static func drop_cable(sim: NetworkSim) -> Dictionary:
	sim.firm.roofs.cable_down = true
	sim.firm.roofs._pass_time(sim, "cable")
	turn_on(sim)
	return {"signal": sim.firm.roofs.strength()}


static func _check_hangs(sim: NetworkSim) -> Dictionary:
	var there: Dictionary = check_there(sim)
	if not bool(there["ok"]) or sim.firm.roofs.mounted == _all_of_it():
		return there
	return _refuse(sim, "ROOFS_FIRST_" + str((value("mount") as Array)[sim.firm.roofs.mounted]).to_upper())


static func check_aim(sim: NetworkSim, side: float, up: float) -> Dictionary:
	var there: Dictionary = _check_hangs(sim)
	if not bool(there["ok"]):
		return there
	if not is_finite(side) or not is_finite(up) or absf(side) > float(value("most")["side"]) or absf(up) > float(value("most")["up"]):
		return _refuse(sim, "ROOFS_NO_FURTHER")
	return _refuse(sim, "ROOFS_CLAMPED") if sim.firm.roofs.clamped else NetCommand.accept()


## "hears" is false when there is nothing for him to read out.
static func turn(sim: NetworkSim, side: float, up: float) -> Dictionary:
	var its: Roofs = sim.firm.roofs
	its.aim = {"side": snappedf(side, 0.1), "up": snappedf(up, 0.1)}
	return {"signal": its.strength(), "hears": its.strength() < int(value("signal")["none"])}


static func check_clamp(sim: NetworkSim, on: bool) -> Dictionary:
	var there: Dictionary = _check_hangs(sim)
	if not bool(there["ok"]):
		return there
	return NetCommand.accept() if sim.firm.roofs.clamped != on else _refuse(sim, "ROOFS_TIGHT" if on else "ROOFS_LOOSE")


## The two bolts. They can be tightened whatever it looks at, and loosened again another day.
static func clamp_it(sim: NetworkSim, on: bool) -> Dictionary:
	var its: Roofs = sim.firm.roofs
	its.clamped = on
	if on:
		its._pass_time(sim, "clamped")
	turn_on(sim)
	return {"signal": its.strength(), "quality": its.quality()}


# ---------------------------------------------------------------------------
# What follows by itself

## Runs after every command that changes something. It only ever goes forward: what has been reached once stays reached.
static func look(sim: NetworkSim) -> void:
	var its: Roofs = sim.firm.roofs
	for order: Dictionary in sim.firm._orders:
		if str(order["state"]) == "arrived" and is_for_the_roof(str(order["item"])):
			order.merge({"state": "placed", "device": OURS}, true)  # it lies in the office, and nobody unpacks it before the Saturday
	if its.state == ORDERED:
		RoofDays.settle(sim)
	if its.state in [UP, AIMED, LIT]:
		if RoofWay.is_there(sim):
			its.state = OVER
			its.over_day = sim.firm.day
		elif its.holds():
			its.state = LIT if sim.port_in_use(OURS + "/" + AirLink.LAN) else AIMED if its.state == UP else its.state


# ---------------------------------------------------------------------------
# In the state and in a save

func to_save() -> Dictionary:
	return {"state": state, "day": day, "told_day": told_day, "last_call": last_call, "over_day": over_day, "mounted": mounted, "cable_down": cable_down, "aim": aim.duplicate(), "clamped": clamped, "r8_by": r8_by,
			"seen": seen.duplicate(), "asked": asked.duplicate(), "nights": nights.duplicate(true)}


func reset() -> void:
	_take(Roofs.new().to_save())


func _take(data: Dictionary) -> void:
	for key: String in data:
		set(key, data[key])


## What the game shows of it, and everything GuideRoofs asks about. "needs" is what nobody has bought and "coming" what is on its way.
static func snapshot(sim: NetworkSim) -> Dictionary:
	var its: Roofs = sim.firm.roofs
	var out: Dictionary = its.to_save()
	out.merge({"signal": its.strength(), "quality": its.quality(), "holds": its.holds(), "date": str(GameDate.of(its.day)["text"]), "time": GameDate.time_text(RoofDays.begins(its.day)),
			"needs": missing(sim), "coming": coming(sim), "called_before": its.last_call > its.told_day, "server_shut": RoofWay.is_server_shut_in(sim)})
	if its.is_up_there():
		out.merge(RoofWay.snapshot(sim))
	return out


## Take over what to_save() gave. Returns false, with nothing changed, when it cannot be used.
func load_save(data: Dictionary) -> bool:
	var shape: Dictionary = Roofs.new().to_save()
	var usable: Dictionary = {}
	for key: String in shape:
		usable[key] = ClinicJob.whole(data.get(key, null))
		if not ClinicJob.is_like(usable[key], shape[key]):
			return false
	var its_aim: Dictionary = usable["aim"]
	if its_aim.size() != 2 or not ["side", "up"].all(func(way: String) -> bool:
			return (its_aim.get(way, null) is int or its_aim.get(way, null) is float) and absf(float(its_aim[way])) <= float(value("most")[way])):
		return false
	usable["aim"] = {"side": float(its_aim["side"]), "up": float(its_aim["up"])}
	if not STATES.has(str(usable["state"])) or str(usable["state"]) == NONE or not RoofDays.is_its_day(int(usable["day"])) or int(usable["told_day"]) < 0 \
			or int(usable["told_day"]) >= int(usable["day"]) or int(usable["last_call"]) < int(usable["told_day"]) or int(usable["last_call"]) >= int(usable["day"]):
		return false
	if int(usable["mounted"]) < 0 or int(usable["mounted"]) > _all_of_it() or not str(usable["r8_by"]) in ["", Auction.YOU, JOCKE] or (str(usable["state"]) == OVER) != (int(usable["over_day"]) >= 0):
		return false
	var is_whole: bool = int(usable["mounted"]) == _all_of_it()
	if (bool(usable["cable_down"]) or bool(usable["clamped"])) and not is_whole or (int(usable["mounted"]) > 0 and str(usable["state"]) in [TOLD, NO, ORDERED, READY]):
		return false
	if not (usable["seen"] as Array).all(func(one: Variant) -> bool: return one is String and one in [SEEN_STOP, SEEN_BACK]) or not Care._all_text(usable["asked"]):
		return false
	if not Care._each_like(usable["nights"], {"day": 0, "state": "", "minutes": 0, "share": 0}):
		return false
	_take(usable)
	return true


## Whether the rest of a save agrees with it: the player is up there only when the hatch is open, and nobody hears the roof on the map otherwise.
static func fits(sim: NetworkSim) -> bool:
	return Sites.is_known(sim, SITE) == (sim.place == SITE) and (sim.place != SITE or sim.firm.roofs.is_up_there())
