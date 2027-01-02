class_name HomeDay
extends RefCounted
## "The first one by hand": a working day at Sippbacken, the first of the three homes, from ten in the morning until supper at five. It comes only when the
## envelope was won, five working days after it was opened. What is not finished by five is done on the next working day. Whoever does not go there is expected once more, and
## after the second working day nobody came Jocke does it: see HomeRun.
##
## This class holds the state, which is a dictionary in SpringJob.day_one, and says when the day comes, who is there, what can be looked at and what a save
## may hold. The work and its clock are in HomeWork, what is asked and the end of it in HomeEnd, and what is said in HomeTalk. The figures are in
## data/home_day.json, the words in data/home_day_words.json, and the home itself in data/home_net.json. Nothing is left to chance.
## internal/HOME_DAY_BUILD.md is the contract.
##
## The home is a place like any other while the day goes on, and is only heard of on the phone before and after it.

const PATH := "res://data/home_day.json"
const WORDS := "res://data/home_day_words.json"

const MORNING := "morning"    ## we are expected there today, and have not gone
const THERE := "there"
const WAITING := "waiting"    ## home again, and something is left to do on another day
const OVER := "over"
const STAGES: PackedStringArray = ["morning", "there", "waiting", "over"]

## The long cable: brought, not brought and nobody knows, not brought and somebody has said so.
const HERE := "here"
const MISSING := "missing"
const NOTICED := "noticed"

const LOOKED := "looked"
const TOLD := "told"
## Whoever lives there and has a hand free.
const HELPER := "electrician"


static func value(key: String) -> Variant:
	return OutWork.read_file(PATH)[key]


static func words(part: String) -> Variant:
	return OutWork.read_file(WORDS)[part]


static func place() -> String:
	return HomeNet.place()


## "at": how the router, the new switch and the wireless have been put up, "" for what is still in its box. "runs": the cables between the lift room and the
## office. "alarm": "", "up" when its cable is there, "net" when somebody has pulled a cord and it came that way. "line": "cut" when its telephone line has
## been cut and joined again. "low": when the wireless was hung where the linen cart goes, and what it took. "own": what whoever is with us is doing. "floor":
## when it is polished today, [] on other days. "lost": what made the day longer, for the pad. "log": what has happened in the house. "took": half hours.
static func blank() -> Dictionary:
	return {"stage": MORNING, "day": -1, "nth": 1, "missed": 0, "with": "", "found": {}, "looked": [], "cable": HERE, "at": {"box": "", "switch": "", "air": ""}, "runs": [], "alarm": "", "lift": false, "called": false,
			"line": "", "low": [], "own": {}, "floor": [], "coffee": 0, "password": false, "lost": [], "log": [], "took": 0, "done": false, "left": [], "billed": -1}


static func of(firm: Firm) -> Dictionary:
	return firm.spring.day_one


static func is_on(firm: Firm) -> bool:
	return not of(firm).is_empty()


static func is_there(firm: Firm) -> bool:
	return is_on(firm) and str(of(firm)["stage"]) == THERE


static func is_over(firm: Firm) -> bool:
	return is_on(firm) and str(of(firm)["stage"]) == OVER


## The morning we are expected there. It begins in the garage, where the car is.
static func is_the_morning(firm: Firm) -> bool:
	return is_on(firm) and str(of(firm)["stage"]) == MORNING and firm.day == int(of(firm)["day"])


## It is ahead, or going on. The paper with how we do it is not written before it is over: see StandardRun.begin().
static func is_awaited(firm: Firm) -> bool:
	if is_on(firm):
		return not is_over(firm) and not is_jockes_turn(firm)
	if firm.standard.is_on():
		return false
	return SpringJob.is_open() and not firm.spring.has_come_to(SpringJob.OVER) or _can_come(firm)


## Nobody has come on as many days as she waits for us. Then Jocke goes there on the next working day, whoever was there before. On the morning of the last of those days this is
## true already: what comes afterwards is in the calendar, and a player who goes there all the same has the day as it always is.
static func is_jockes_turn(firm: Firm) -> bool:
	if not is_on(firm):
		return false
	var most: int = int(value("missed_most"))
	return is_the_morning(firm) and int(of(firm)["missed"]) + 1 >= most or str(of(firm)["stage"]) == WAITING and int(of(firm)["missed"]) >= most


## The player has never worked there: Jocke has done all of it. After a day there what is left is done on the second, and that is counted in "nth".
static func is_all_jockes(firm: Firm) -> bool:
	return is_over(firm) and int(of(firm)["nth"]) == 1 and not (of(firm)["left"] as Array).is_empty()


# ---------------------------------------------------------------------------
# The dates

## In a save where the paper has been written already, somebody has been told that this home is done.
static func _can_come(firm: Firm) -> bool:
	return firm.spring.stage == SpringJob.OVER and SpringPrice.is_won(firm.spring) and not is_on(firm) and not firm.standard.is_on()


## The day it begins, from this day on, or -1.
static func next(firm: Firm, from: int) -> int:
	return GameDate.working_day_from(maxi(from, SpringDays.start_day(firm.spring))) if _can_come(firm) else -1


static func waiting(firm: Firm) -> Array[Dictionary]:
	var tomorrow: int = GameDate.working_day_from(firm.day + 1)
	if _can_come(firm):
		return [{"day": next(firm, firm.day + 1), "text": str(words("calendar")["first"]), "mark": str(words("calendar")["mark"]), "told": true}]
	if not is_on(firm) or is_over(firm) or is_jockes_turn(firm):
		return []
	var its: Dictionary = of(firm)
	return [{"day": maxi(tomorrow, int(its["day"])), "text": str(words("calendar")["first" if int(its["nth"]) == 1 else "again"]), "mark": str(words("calendar")["mark"]), "told": true}]


static func taken(firm: Firm) -> Array[int]:
	var out: Array[int] = []
	for one: Dictionary in waiting(firm):
		out.append_array([int(one["day"]), GameDate.working_day_from(int(one["day"]) + 1)])
	return out


## What the day brings. Whoever does not go there is expected on the next working day instead. The second time Jocke goes, and that is told once.
static func new_day(sim: NetworkSim, out: Array[Dictionary]) -> void:
	var firm: Firm = sim.firm
	if next(firm, firm.day) == firm.day:
		firm.spring.day_one = blank()
		var fresh: Dictionary = of(firm)
		fresh["cable"] = HERE if SpringPrice.has_found(firm.spring, "length") else MISSING
		lay_out(sim)
		Sites.put_in_place(sim, place())
		_begin(sim, "home_morning", out)
		return
	if not is_on(firm) or is_over(firm):
		return
	var its: Dictionary = of(firm)
	var event: String = "home_second"
	if str(its["stage"]) == MORNING:
		its["stage"] = WAITING
		its["missed"] += 1
		its["day"] = GameDate.working_day_from(firm.day)
		lay_out(sim)
	if int(its["missed"]) > 0 and int(its["nth"]) == 1:
		event = "home_again"
	if firm.day < int(its["day"]) or not GameDate.is_working_day(firm.day):
		return
	if is_jockes_turn(firm):
		_jocke_goes(sim)
		out.append({"type": "home_jocke" if is_all_jockes(firm) else "home_jocke_rest", "day": firm.day})
		return
	_begin(sim, event, out)


## The same as when something is left after our second day, and what did not work before he came is "left".
static func _jocke_goes(sim: NetworkSim) -> void:
	var its: Dictionary = of(sim.firm)
	its["cable"] = HERE
	sim.dev(HomeWork.PHONE).present = true
	sim._settle()
	its["left"] = HomeEnd.faults(sim).map(func(fault: Dictionary) -> String: return str(fault["id"]))
	HomeRun.finish(sim)
	its["stage"] = OVER
	lay_out(sim)
	sim._settle()


static func _begin(sim: NetworkSim, event: String, out: Array[Dictionary]) -> void:
	var its: Dictionary = of(sim.firm)
	its["stage"] = MORNING
	its["day"] = sim.firm.day
	lay_out(sim)
	IspLines.add_more(sim, Standard.PART)
	sim.firm.clock = minutes("leaves")
	out.append({"type": event, "day": sim.firm.day, "needs_player": true})


static func minutes(key: String) -> int:
	return GameDate.minutes_of(str(value(key)))


## A time of the house's own day, in minutes.
static func at(key: String) -> int:
	return GameDate.minutes_of(str(value("house")[key]))


## What is known of the place is this home as it stands, and it is on the map while we are expected there. Without the day it is what it is in data/standard_sites.json.
static func lay_out(sim: NetworkSim) -> void:
	if not is_on(sim.firm):
		sim._sites[place()] = OutWork.read_file(Standard.SITES_PATH)[place()]
		return
	var info: Dictionary = HomeNet.info()
	info["by_phone"] = not str(of(sim.firm)["stage"]) in [MORNING, THERE]
	sim._sites[place()] = info


# ---------------------------------------------------------------------------
# There and back

static func refuse(sim: NetworkSim, code: String, values: Dictionary = {}, field: String = "") -> Dictionary:
	return NetCommand.refuse(code, sim.error_text(code, values), field)


static func check_visit(sim: NetworkSim) -> Dictionary:
	if is_the_morning(sim.firm):
		return NetCommand.accept()
	if is_there(sim.firm):
		return refuse(sim, "ALREADY_THERE", {"place": Sites.called(sim, place())})
	return refuse(sim, "SPRING_NOT_TODAY", {"date": SpringJob._date(int(of(sim.firm)["day"]))})


## The reply has "place", "clock", and "says": who opens the door, and what whoever came along does first.
static func visit(sim: NetworkSim) -> Dictionary:
	var its: Dictionary = of(sim.firm)
	OutWork.leave(sim)
	sim.place = place()
	sim.firm.clock = minutes("starts")
	its["stage"] = THERE
	its["with"] = SpringJob.goes_along(sim.firm)
	its["own"] = {}
	its["done"] = false
	its["floor"] = [at_floor(0), at_floor(1)] if (value("house")["floor_weekdays"] as Array).any(func(weekday: Variant) -> bool: return int(weekday) == GameDate.weekday_of(sim.firm.day)) else []
	sim.dev(HomeWork.PHONE).present = true
	sim._settle()
	return {"place": place(), "clock": sim.firm.clock, "says": HomeTalk.at_the_door(sim)}


static func at_floor(end: int) -> int:
	return GameDate.minutes_of(str(value("house")["floor"][end]))


static func check_there(sim: NetworkSim) -> Dictionary:
	return NetCommand.accept() if is_there(sim.firm) and sim.place == place() else refuse(sim, "SPRING_NOT_THERE")


## Before we go: whoever is with us finishes, and Inger Stavling has a look if she has not had one. On the second day there is no third, so what does not work then is
## "left", and Jocke does it: see HomeRun, which comes between this and leave(). Returns the reply that leave() goes on with.
static func wrap_up(sim: NetworkSim) -> Dictionary:
	var its: Dictionary = of(sim.firm)
	var out: Dictionary = HomeWork.reply(sim)
	HomeEnd.wait_for_ours(sim, out)
	var wrong: Array = HomeEnd.faults(sim)
	if not wrong.is_empty():
		its["done"] = false
		its["left"] = wrong.map(func(fault: Dictionary) -> String: return str(fault["id"])) if int(its["nth"]) > 1 else []
	elif not bool(its["done"]):
		HomeEnd.finish(sim, out)
	return out


## Home again, to the garage, at dusk. "says" is what is said at the door, and "pad" what stands on the pad when the home is done. What is left after the first day
## is done on the next working day.
static func leave(sim: NetworkSim, out: Dictionary) -> Dictionary:
	var its: Dictionary = of(sim.firm)
	out.merge({"place": NetworkSim.GARAGE, "pad": []})
	HomeWork.clear_away(sim)
	its["missed"] = mini(int(its["missed"]), int(value("missed_most")) - 1)      # in a save from when she waited for ever it can be more, and now we have been there
	if not bool(its["done"]) and (its["left"] as Array).is_empty():
		its["stage"] = WAITING
		its["day"] = GameDate.working_day_from(sim.firm.day + 1)
		its["nth"] = 2
		# In the evening what was missing is packed, and Inger Stavling has told the alarm centre.
		its["cable"] = HERE
		its["called"] = true
		HomeClock.say(sim, out, words("leave")["tomorrow"], {"date": SpringJob._date(int(its["day"]))})
	else:
		if not (its["left"] as Array).is_empty():
			HomeClock.say(sim, out, words("leave")["jocke"], {"date": SpringJob._date(HomeEnd.jocke_day(sim.firm))})
		its["stage"] = OVER
		out["pad"] = HomeEnd.pad(sim)
	sim.place = NetworkSim.GARAGE
	OutWork.arrive(sim)
	sim.firm.clock = maxi(sim.firm.clock, sim.firm.evening())
	lay_out(sim)
	sim._settle()
	return out


# ---------------------------------------------------------------------------
# What is known, and what there is to look at

## Known since January, or since today.
static func knows(firm: Firm, id: String) -> bool:
	return SpringPrice.has_found(firm.spring, id) or (is_on(firm) and (of(firm)["found"] as Dictionary).has(id))


## Returns whether it is new.
static func learns(firm: Firm, id: String, by: String) -> bool:
	if knows(firm, id):
		return false
	of(firm)["found"][id] = by
	return true


static func spots() -> Array:
	return SpringPrice.spots() + ["boxes"]


static func check_look(sim: NetworkSim, spot: String) -> Dictionary:
	return check_there(sim) if spots().has(spot) else refuse(sim, "SPRING_NOTHING_THERE", {}, "spot")


## As in January, and it takes no time. The reply has "text", "first" and "found".
static func look(sim: NetworkSim, spot: String) -> Dictionary:
	var its: Dictionary = of(sim.firm)
	var text: String = look_text(sim, spot)
	var id: String = "" if spot == "boxes" else str(SpringPrice.value("looks")[spot].get("find", ""))
	if id != "":
		learns(sim.firm, id, LOOKED)
	if spot == "boxes" and str(its["cable"]) == MISSING:
		its["cable"] = NOTICED
	var is_first: bool = not (its["looked"] as Array).has(spot)
	if is_first:
		(its["looked"] as Array).append(spot)
	return {"text": text, "first": is_first, "found": id}


## What there is to see there now: what has been plugged in or pulled out since January is seen too.
static func look_text(sim: NetworkSim, spot: String) -> String:
	var its: Dictionary = of(sim.firm)
	var texts: Dictionary = words("looks")
	if spot == "boxes":
		return str(texts["boxes"]).format({"cable": texts["with_cable" if str(its["cable"]) == HERE else "no_cable"]})
	if spot == "pipe_through" and (its["runs"] as Array).any(func(run: Dictionary) -> bool: return str(run["way"]).begins_with("pipe")) or spot == "keyboard_note" and bool(its["password"]):
		return str(texts[spot])
	if spot == "outlet_panel":
		var used: int = range(1, 9).filter(func(socket: int) -> bool: return sim.peer_of("ha_panel/r%d" % socket) != "" and sim.peer_of("ha_panel/c%d" % socket) != "").size()
		return str(texts["outlet_panel"]).format({"used": used})
	if (value("looks_at") as Dictionary).has(spot):
		var port: String = str(value("looks_at")[spot])
		var was_used: bool = (HomeNet.info()["cables"] as Array).any(func(ends: Array) -> bool: return ends.has(port))
		var is_used: bool = sim.peer_of(port) != ""
		if was_used != is_used:
			return str(texts["in_use" if is_used else "empty"]).format({"was": texts["names"][spot]})
	return SpringPrice.look_text(sim.firm.spring, spot)


## Whether she was promised this on the paper in the envelope.
static func has_promised(firm: Firm, id: String) -> bool:
	return (firm.spring.envelope["says"] as Array).has(id)


# ---------------------------------------------------------------------------
# In the state and in a save

## For the state, under "spring" and "day_one". Everything that can be done now is in "works" and "own_works", each with how long it takes and with "why" when it cannot be:
## see HomeWork.snapshot(). "asked" is her paper, "pad" is there when the day is over, "rooms" is in which room each thing is.
static func snapshot(sim: NetworkSim) -> Dictionary:
	var its: Dictionary = of(sim.firm)
	var out: Dictionary = its.duplicate(true)
	out["date"] = SpringJob._date(int(its["day"]))
	out["place"] = place()
	out["called_with"] = str(Staff.info(str(its["with"]))["called"]) if str(its["with"]) != "" else ""
	out["asked"] = HomeEnd.asked(sim.firm)
	if is_there(sim.firm):
		out["letter"] = _letter(sim)
		out.merge(HomeWork.snapshot(sim), true)
		out["can_ask"] = HomeTalk.can_ask(sim.firm)
	if is_over(sim.firm):
		out["pad"] = HomeEnd.pad(sim)
	return out


## The numbers the fibre firm has given this home: {"from", "text", "lines": [{"name", "value"}]}.
static func _letter(sim: NetworkSim) -> Dictionary:
	var texts: Dictionary = words("letter")
	var network: Dictionary = Standard.file()["network"]
	var numbers: Dictionary = {"address": str(sim.firm.lines[place()]["ip"]), "mask": str(network["mask"]), "gateway": str(network["gateway"])}
	return {"from": texts["from"], "text": texts["text"], "lines": numbers.keys().map(func(key: String) -> Dictionary: return {"name": texts[key], "value": numbers[key]})}


## Whether this could have come to be.
static func is_sound(raw: Variant, firm_stage: String) -> bool:
	if not Care._same_shape(raw, blank()) or firm_stage != SpringJob.OVER:
		return false
	var its: Dictionary = raw
	if not STAGES.has(str(its["stage"])) or not int(its["nth"]) in [1, 2] or int(its["day"]) < 0 or int(its["missed"]) < 0 or not str(its["cable"]) in [HERE, MISSING, NOTICED] or int(its["took"]) < 0:
		return false
	if str(its["with"]) != "" and not Staff.PEOPLE.has(str(its["with"])) or not str(its["alarm"]) in ["", "up", "net"] or not str(its["line"]) in ["", "cut"] or not int(its["coffee"]) in [0, 1, 2]:
		return false
	for id: Variant in its["found"] as Dictionary:
		if not id is String or SpringPrice.find(id as String).is_empty() or not its["found"][id] is String:
			return false
	if not (its["looked"] as Array).all(func(one: Variant) -> bool: return one is String and spots().has(one)):
		return false
	for thing: String in blank()["at"]:
		if not (its["at"] as Dictionary).get(thing, null) is String or str(its["at"][thing]) != "" and not (value("works")[thing] as Dictionary).has(str(its["at"][thing])):
			return false
	var runs: Array = its["runs"]
	if runs.size() > (value("runs") as Array).size() or not runs.all(func(run: Variant) -> bool:
			return Care._same_shape(run, {"id": "", "way": "", "halves": 0}) and (value("runs") as Array).has(run["id"]) and (value("works")["through"] as Dictionary).has(run["way"])):
		return false
	if runs.size() == 2 and str(runs[0]["id"]) == str(runs[1]["id"]):
		return false
	for key: String in ["low", "floor"]:
		if not (its[key] as Array).size() in [0, 2] or not (its[key] as Array).all(func(one: Variant) -> bool: return one is int):
			return false
	if not (its["own"] as Dictionary).is_empty() and not (Care._same_shape(its["own"], {"what": "", "how": "", "left": 0, "late": []}) and str(its["with"]) != "" and int(its["own"]["left"]) > 0 \
			and (str(its["own"]["what"]) == HomeOwn.TIDY or not HomeWork.info(str(its["own"]["what"]), str(its["own"]["how"])).is_empty())):
		return false
	var lines: Dictionary = words("pad")["lost"]
	if not (its["lost"] as Array).all(func(one: Variant) -> bool: return Care._same_shape(one, {"id": "", "halves": 0, "nth": 0}) and lines.has(one["id"]) and int(one["halves"]) >= 0):
		return false
	if not (its["log"] as Array).all(func(one: Variant) -> bool: return Care._same_shape(one, {"id": "", "nth": 0, "at": 0})):
		return false
	return (its["left"] as Array).all(func(one: Variant) -> bool: return one is String) and int(its["billed"]) >= -1


## Whether the rest of a save agrees with it: the player is there while the day goes on and never otherwise, the home is known, and what has been put up is there.
static func fits(sim: NetworkSim) -> bool:
	if not is_on(sim.firm):
		return sim.place != place()
	var its: Dictionary = of(sim.firm)
	if not Sites.is_known(sim, place()) or is_there(sim.firm) != (sim.place == place()) or not sim.firm.lines.has(place()):
		return false
	if str(its["stage"]) in [MORNING, THERE] and sim.firm.day != int(its["day"]) or str(its["stage"]) == WAITING and sim.firm.day > int(its["day"]):
		return false
	for thing: String in its["at"]:
		if sim.is_present(HomeWork.THINGS[thing]) != (str(its["at"][thing]) != ""):
			return false
	for id: String in value("runs"):
		if sim.is_present(id) != (its["runs"] as Array).any(func(run: Dictionary) -> bool: return str(run["id"]) == id):
			return false
	IspLines.add_more(sim, Standard.PART)
	return true
