class_name HomeClock
extends RefCounted
## The clock at Sippbacken, and what happens in the house at its times whatever the player does: the floor, the medicine list, the bread, the linen cart and
## supper. The clock moves in half hours, and only while something is being worked at: see HomeWork, which begins the work and says what it has done. Whoever is
## with us can do one thing of their own meanwhile.

## While something is worked at: "ladder" in the corridor, "cuts" when the old network is off meanwhile, "with" whoever has the other end, "left" half hours.
const IDLE: Dictionary = {"ladder": false, "cuts": false, "with": "", "left": 0}


## This many half hours go by. `done` is called at the end of the last one, before what the house does at that time. Returns how many of them were worked: fewer
## when the floor in the corridor came in between.
static func pass_by(sim: NetworkSim, halves: int, work: Dictionary, out: Dictionary, done: Callable = Callable(), counts: bool = true) -> int:
	var its: Dictionary = HomeDay.of(sim.firm)
	var now: Dictionary = IDLE.merged(work, true)
	for i: int in halves:
		now["left"] = halves - 1 - i
		sim.firm.clock += int(HomeDay.value("step"))
		its["took"] += 1 if counts else 0
		_ours(sim, out)
		if int(now["left"]) == 0 and done.is_valid():
			done.call()
		if _house(sim, now, out):
			return i + 1
	return halves


## Whoever is with us has come half an hour further.
static func _ours(sim: NetworkSim, out: Dictionary) -> void:
	var own: Dictionary = HomeDay.of(sim.firm)["own"]
	if own.is_empty():
		return
	own["left"] -= 1
	if int(own["left"]) == 0:
		HomeDay.of(sim.firm)["own"] = {}
		HomeOwn.finish(sim, own, out)


## What the house does at this time. Returns true when it stopped what the player was doing.
static func _house(sim: NetworkSim, work: Dictionary, out: Dictionary) -> bool:
	var its: Dictionary = HomeDay.of(sim.firm)
	var now: int = sim.firm.clock
	var house: Dictionary = HomeDay.words("house")
	var stopped: bool = false
	if now == HomeDay.at("talked") and str(its["with"]) == "dragan":
		HomeDay.learns(sim.firm, "medicine", "dragan")
		_note(sim, "talked")
		say(sim, out, house["talked"])
	if (HomeDay.value("house")["list"] as Array).any(func(at: String) -> bool: return GameDate.minutes_of(at) == now):
		_list(sim, work, out)
	if not (its["floor"] as Array).is_empty():
		if now == int(its["floor"][0]):
			stopped = _floor(sim, work, out)
		elif now == int(its["floor"][1]):
			_note(sim, "floor_dry")
			say(sim, out, house["floor_dry"])
	if now >= HomeDay.at("son") and is_son_day(sim.firm) and str(its["with"]) == "dragan" and str(work["with"]) != "dragan":
		its["with"] = ""
		its["own"] = {}
		_note(sim, "son")
		say(sim, out, house["son"])
	if now == HomeDay.at("coffee"):
		_note(sim, "bread")
		say(sim, out, house["bread"])
		if HomeWork.has_floor_cable(sim):
			_note(sim, "walker")
			for line: Dictionary in house["walker"]:
				say(sim, out, line)
			HomeWork.take_up_floor(sim, out)
	if not (its["low"] as Array).is_empty() and now == int(its["low"][0]) + int(HomeDay.value("house")["cart_after"]):
		_note(sim, "cart")
		say(sim, out, house["cart"])
		HomeWork.take_down_low(sim, out)
	if now == HomeDay.minutes("supper") and int(its["nth"]) == 1:
		_note(sim, "supper")
		say(sim, out, house["supper"])
	return stopped


## She opens the medicine list in the office. Without a way to it she writes it by hand, and that is told at the end of the day.
static func _list(sim: NetworkSim, work: Dictionary, out: Dictionary) -> void:
	var house: Dictionary = HomeDay.words("house")
	var is_off: bool = bool(work["cuts"]) and int(work["left"]) > 0
	if not is_off and str(SiteCheck.trace(sim, HomeDay.place(), "medicine")["code"]) == "OK":
		_note(sim, "list_ok")
		say(sim, out, house["list_ok"])
		return
	_note(sim, "list_gone")
	HomeDay.learns(sim.firm, "medicine", HomeDay.TOLD)
	say(sim, out, house["list_gone"], {"time": GameDate.time_text(sim.firm.clock)})
	if HomeDay.has_promised(sim.firm, "medicine") and count(sim.firm, "list_gone") == 1:
		say(sim, out, house["list_promised"])


## The man with the machine. Marita has told him to wait, and he does. Everybody else takes the ladder down.
static func _floor(sim: NetworkSim, work: Dictionary, out: Dictionary) -> bool:
	var its: Dictionary = HomeDay.of(sim.firm)
	var house: Dictionary = HomeDay.words("house")
	var own: Dictionary = its["own"]
	var mine: int = int(work["left"]) if bool(work["ladder"]) else 0
	var ours: int = int(own["left"]) if not own.is_empty() and HomeWork.is_ladder(str(own["what"]), str(own["how"])) else 0
	if maxi(mine, ours) > 0 and str(its["with"]) == "marita":
		var later: int = maxi(mine, ours) * int(HomeDay.value("step"))
		its["floor"] = (its["floor"] as Array).map(func(at: int) -> int: return at + later)
		say(sim, out, house["floor_waits"], {"time": HomeEnd.time_text(maxi(mine, ours))})
		return false
	HomeDay.learns(sim.firm, "floor", HomeDay.TOLD)
	_note(sim, "floor_begins")
	if ours > 0:
		HomeOwn.break_off(sim, out)
	if mine > 0:
		_note(sim, "floor_break")
		say(sim, out, house["floor_break"])
	elif ours == 0:
		say(sim, out, house["floor_begins"], {"until": GameDate.time_text(int(its["floor"][1]))})
	return mine > 0


## Whether the player's own ladder can stand in the corridor for this long from now: "", or the code of what is in the way.
static func why_no_ladder(firm: Firm, halves: int) -> String:
	var its: Dictionary = HomeDay.of(firm)
	if (its["floor"] as Array).is_empty() or firm.clock >= int(its["floor"][1]):
		return ""
	if firm.clock >= int(its["floor"][0]):
		return "HOME_FLOOR_NOW"
	var is_over_noon: bool = after(firm, halves) > int(its["floor"][0])
	return "HOME_FLOOR_SOON" if is_over_noon and HomeDay.knows(firm, "floor") and str(its["with"]) != "marita" else ""


static func after(firm: Firm, halves: int) -> int:
	return firm.clock + halves * int(HomeDay.value("step"))


## The day Dragan's son is at the gate, at two.
static func is_son_day(firm: Firm) -> bool:
	return (HomeDay.value("house")["son_weekdays"] as Array).any(func(weekday: Variant) -> bool: return int(weekday) == GameDate.weekday_of(firm.day))


static func _note(sim: NetworkSim, id: String) -> void:
	(HomeDay.of(sim.firm)["log"] as Array).append({"id": id, "nth": int(HomeDay.of(sim.firm)["nth"]), "at": sim.firm.clock})


static func count(firm: Firm, id: String) -> int:
	return (HomeDay.of(firm)["log"] as Array).filter(func(one: Dictionary) -> bool: return str(one["id"]) == id).size()


## Whether it has happened today.
static func was_today(firm: Firm, id: String) -> bool:
	var its: Dictionary = HomeDay.of(firm)
	return (its["log"] as Array).any(func(one: Dictionary) -> bool: return str(one["id"]) == id and int(one["nth"]) == int(its["nth"]))


## Something is said or seen now: {"who", "text", "at"}. "who" is "" for what can be seen by anybody.
static func say(sim: NetworkSim, out: Dictionary, line: Dictionary, values: Dictionary = {}) -> void:
	(out["says"] as Array).append({"who": line["who"], "text": str(line["text"]).format(values), "at": sim.firm.clock})
