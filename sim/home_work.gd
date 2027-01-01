class_name HomeWork
extends RefCounted
## What is worked at with the hands at Sippbacken: the boxes, the cable through the concrete, the wireless, the alarm. Each piece takes what stands in
## data/home_day.json, in half hours, with somebody at the other end or without. What nobody had seen in January costs more, and it is said when it happens and not
## before. HomeClock moves the clock, HomeOwn is what somebody else does meanwhile, and HomeDay has the state.
##
## What is plugged in where is ConnectCableCommand's, as everywhere. Only both ends have to be in the same room: see why_no_cable().

const PHONE := "ha_phone"
const OLD := "ha_old"
const NEW := "ha_switch"
const THINGS: Dictionary = {"box": "ha_box", "switch": "ha_switch", "air": "ha_air"}
const LIFT := "lift"
const OFFICE := "office"
## The short cables in the box are no longer than this, in metres.
const SHORT := 5.0


static func info(what: String, how: String) -> Dictionary:
	return (HomeDay.value("works").get(what, {}) as Dictionary).get(how, {}) as Dictionary


static func is_ladder(what: String, how: String) -> bool:
	return bool(info(what, how).get("ladder", false))


static func _is_pull(facts: Dictionary) -> bool:
	return bool(facts.get("pull", false))


static func needs_reel(what: String, how: String) -> bool:
	return float(info(what, how).get("metres", 0)) > SHORT


static func late_halves(id: String) -> int:
	return int(HomeDay.value("late")[id])


# ---------------------------------------------------------------------------
# What can be done now

## Whether it is there to be chosen at all. What nobody knows of is not, and nobody does again on the second day what went wrong on the first.
static func is_offered(sim: NetworkSim, what: String, how: String) -> bool:
	var its: Dictionary = HomeDay.of(sim.firm)
	var facts: Dictionary = info(what, how)
	if facts.is_empty() or bool(facts.get("first_day", false)) and int(its["nth"]) > 1:
		return false
	match what + "/" + how:
		"through/pipe", "through/pipe_lift":
			return HomeDay.knows(sim.firm, "pipe")
		"through/floor":
			return not has_lost(sim.firm, "walker")
		"air/low":
			return not has_lost(sim.firm, "low")
		"fetch/cable":
			return str(its["cable"]) == HomeDay.NOTICED
		"coffee/sit":
			return HomeClock.was_today(sim.firm, "bread") and not HomeClock.was_today(sim.firm, "coffee") and int(its["coffee"]) < (HomeDay.words("coffee") as Array).size()
	return true


## What is in the way of it whoever does it, as the code of a refusal, or "".
static func why_not(sim: NetworkSim, what: String, how: String) -> String:
	var its: Dictionary = HomeDay.of(sim.firm)
	if bool(its["done"]) and what != "coffee":
		return "HOME_FINISHED"
	if (its["at"] as Dictionary).get(what, "") == how or what == "alarm" and str(its["alarm"]) != "" or what == "lift" and bool(its["lift"]):
		return "HOME_DONE"
	if what == "through" and (its["runs"] as Array).size() >= (HomeDay.value("runs") as Array).size():
		return "HOME_TWO_CABLES"
	if str((its["own"] as Dictionary).get("what", "")) == what:
		return "HOME_OURS_AT_IT"
	if needs_reel(what, how) and str(its["cable"]) == HomeDay.NOTICED:
		return "HOME_NO_CABLE"
	if what == "alarm" and not bool(its["called"]) and HomeDay.knows(sim.firm, "alarm"):
		return "HOME_CALL_FIRST"
	if what == "switch" and how == "over" and not _fits_over(sim):
		return "HOME_PORTS"
	return ""


## Who can take the other end: whoever came along and has nothing else to do, or Karl-Erik Ström. He feeds the pipe from the lift room, and on the second day he
## takes the other end of anything.
static func holder(sim: NetworkSim, what: String, how: String) -> String:
	var its: Dictionary = HomeDay.of(sim.firm)
	if not _is_pull(info(what, how)):
		return ""
	if str(its["with"]) != "" and (its["own"] as Dictionary).is_empty():
		return str(its["with"])
	return HomeDay.HELPER if how == "pipe" or int(its["nth"]) > 1 else ""


## What it says that it takes, in half hours, before anybody has begun.
static func halves(sim: NetworkSim, what: String, how: String, with: String) -> int:
	var facts: Dictionary = info(what, how)
	if how == "drill" and not HomeDay.knows(sim.firm, "pipe") and not HomeDay.knows(sim.firm, "concrete"):
		return late_halves("concrete")  # as long as in any other wall
	return int(facts["two" if with != "" else "alone"])


## The day's own limits for something that takes this long: the floor, supper, and the son at the gate. "" when nothing is in the way.
static func why_no_time(sim: NetworkSim, what: String, how: String, takes: int, with: String) -> String:
	var its: Dictionary = HomeDay.of(sim.firm)
	var ladder: String = HomeClock.why_no_ladder(sim.firm, takes) if is_ladder(what, how) else ""
	if ladder != "":
		return ladder
	if HomeClock.after(sim.firm, takes) > HomeDay.minutes("supper") and (int(its["nth"]) == 1 or what == "wait"):
		return "HOME_SUPPER" if int(its["nth"]) == 1 else "HOME_WAITED"
	return "HOME_SON" if with == "dragan" and HomeClock.is_son_day(sim.firm) and HomeClock.after(sim.firm, takes) > HomeDay.at("son") else ""


static func check(sim: NetworkSim, what: String, how: String, with: String) -> Dictionary:
	var there: Dictionary = HomeDay.check_there(sim)
	if not bool(there["ok"]):
		return there
	if not is_offered(sim, what, how):
		return HomeDay.refuse(sim, "HOME_NO_WORK", {}, "what" if (HomeDay.value("works") as Dictionary).get(what, {}).is_empty() else "how")
	var why: String = why_not(sim, what, how)
	if why == "" and with != "" and with != holder(sim, what, how) and (_is_pull(info(what, how)) or with != str(HomeDay.of(sim.firm)["with"])):
		return HomeDay.refuse(sim, "HOME_BUSY" if with == str(HomeDay.of(sim.firm)["with"]) else "HOME_NOT_THEM", said(sim, with), "with_whom")
	if why == "":
		why = why_no_time(sim, what, how, halves(sim, what, how, with), with)
	return NetCommand.accept() if why == "" else HomeDay.refuse(sim, why, said(sim, with, halves(sim, what, how, with)), "how")


## The names and times in a refusal.
static func said(sim: NetworkSim, who: String, takes: int = 0) -> Dictionary:
	var its: Dictionary = HomeDay.of(sim.firm)
	var floor_times: Array = its["floor"] if not (its["floor"] as Array).is_empty() else [HomeDay.at_floor(0), HomeDay.at_floor(1)]
	var named: String = who if who != "" else str(its["with"])
	return {"who": HomeTalk.called(named), "from": GameDate.time_text(int(floor_times[0])), "until": GameDate.time_text(int(floor_times[1])), "end": GameDate.time_text(HomeClock.after(sim.firm, takes))}


# ---------------------------------------------------------------------------
# Doing it

## The reply: {"from", "until": minutes, "halves": what the clock went, "done", "says": [{"who", "text", "at"}] in the order it happens, "lost": what made it longer,
## [{"id", "halves", "text"}], "pull": what is said from the other end while the cable comes, {"who", "lines", "off"}, or {}}.
static func reply(sim: NetworkSim) -> Dictionary:
	return {"from": sim.firm.clock, "until": sim.firm.clock, "halves": 0, "done": false, "says": [], "lost": [], "pull": {}}


static func closed(sim: NetworkSim, out: Dictionary) -> Dictionary:
	out["until"] = sim.firm.clock
	@warning_ignore("integer_division")
	out["halves"] = (int(out["until"]) - int(out["from"])) / int(HomeDay.value("step"))
	return out


static func work(sim: NetworkSim, what: String, how: String, with: String) -> Dictionary:
	var out: Dictionary = reply(sim)
	var its: Dictionary = HomeDay.of(sim.firm)
	var facts: Dictionary = info(what, how)
	var texts: Dictionary = HomeDay.words("work_says")
	if _is_missing_cable(sim, what, how, out):
		return out
	if how == "drill" and not HomeDay.knows(sim.firm, "pipe"):
		HomeClock.pass_by(sim, late_halves("concrete"), {"with": with}, out)
		HomeDay.learns(sim.firm, "concrete", HomeDay.TOLD)
		HomeDay.learns(sim.firm, "pipe", HomeDay.TOLD)
		lose(sim, "concrete", late_halves("concrete"), out)
		HomeClock.say(sim, out, texts["stop_drill"])
		return closed(sim, out)
	var takes: int = halves(sim, what, how, with)
	var late: Array = lates(sim, what, how)
	var more: int = late.reduce(func(sum: int, id: String) -> int: return sum + late_halves(id), 0)
	if _is_pull(facts) and with != "":
		out["pull"] = {"who": with}.merged(HomeDay.words("pull")[with] as Dictionary)
	var now: Dictionary = {"ladder": is_ladder(what, how), "cuts": what == "switch" and (how == "over" or str(its["at"]["switch"]) == "over"), "with": with}
	var finish: Callable = func() -> void:
		out["done"] = true
		for id: String in late:
			came_late(sim, id, late_halves(id), out)
		put_up(sim, what, how, out)
		if what == "fetch":
			lose(sim, "length", takes, out)
			HomeClock.say(sim, out, texts["fetched"])
	var worked: int = HomeClock.pass_by(sim, takes + more, now, out, finish, what != "coffee")
	if not bool(out["done"]):
		HomeClock.pass_by(sim, late_halves("floor"), {}, out)  # the ladder comes down, and the cable with it
		lose(sim, "floor", worked + late_halves("floor"), out)
	elif how == "drill":
		lose(sim, "drill", takes - int(info("through", "pipe")["two"]), out)
	elif takes > int(facts["two"]):
		lose(sim, "alone", takes - int(facts["two"]), out)
	return closed(sim, out)


## Nobody measured, so nobody brought a long one. It is seen when somebody needs it, and that takes no time.
static func _is_missing_cable(sim: NetworkSim, what: String, how: String, out: Dictionary) -> bool:
	if not needs_reel(what, how) or str(HomeDay.of(sim.firm)["cable"]) != HomeDay.MISSING:
		return false
	HomeDay.of(sim.firm)["cable"] = HomeDay.NOTICED
	HomeDay.learns(sim.firm, "length", HomeDay.TOLD)
	HomeClock.say(sim, out, HomeDay.words("work_says")["no_cable"])
	return true


## What makes this take longer, since nobody has seen it: the ids of data/home_day.json, "late". On the second day everybody knows.
static func lates(sim: NetworkSim, what: String, how: String) -> Array:
	var out: Array = []
	if int(HomeDay.of(sim.firm)["nth"]) > 1:
		return out
	if bool(info(what, how).get("sockets", false)) and not HomeDay.knows(sim.firm, "sockets"):
		out.append("sockets")
	if what == "air":
		if not HomeDay.knows(sim.firm, "air"):
			out.append("air")
		# This was to be got ready at home, so whoever hears of it today is as late.
		if not SpringPrice.has_found(sim.firm.spring, "visitors") and not has_lost(sim.firm, "visitors"):
			out.append("visitors")
	if what == "alarm" and not bool(HomeDay.of(sim.firm)["called"]):
		out.append("alarm")
	return out


## It is said now, and known from now on.
static func came_late(sim: NetworkSim, id: String, cost: int, out: Dictionary) -> void:
	HomeDay.learns(sim.firm, id, HomeDay.TOLD)
	if id == "alarm":
		HomeDay.of(sim.firm)["called"] = true
	lose(sim, id, cost, out)
	HomeClock.say(sim, out, HomeDay.words("work_says")["car" if id == "alarm" else id])


## Something made the day longer, or would have. It stands on the pad in the evening.
static func lose(sim: NetworkSim, id: String, cost: int, out: Dictionary) -> void:
	var its: Dictionary = HomeDay.of(sim.firm)
	(its["lost"] as Array).append({"id": id, "halves": cost, "nth": int(its["nth"])})
	(out["lost"] as Array).append({"id": id, "halves": cost, "text": HomeEnd.lost_line(id, cost)})


static func has_lost(firm: Firm, id: String) -> bool:
	return (HomeDay.of(firm)["lost"] as Array).any(func(one: Dictionary) -> bool: return str(one["id"]) == id)


# ---------------------------------------------------------------------------
# What is there when it is done

static func put_up(sim: NetworkSim, what: String, how: String, out: Dictionary) -> void:
	var its: Dictionary = HomeDay.of(sim.firm)
	var texts: Dictionary = HomeDay.words("work_says")
	match what:
		"box":
			unplug(sim, THINGS["box"])
			_stand(sim, "box", how)
		"through":
			var id: String = (HomeDay.value("runs") as Array).filter(func(one: String) -> bool: return not sim.is_present(one))[0]
			sim.dev(id).present = true
			(its["runs"] as Array).append({"id": id, "way": how, "halves": int(info(what, how)["two"])})
			if how.begins_with("pipe") and not HomeClock.was_today(sim.firm, "pipe_done"):
				HomeClock._note(sim, "pipe_done")
				HomeClock.say(sim, out, texts["pipe_done"])
			elif how == "drill":
				HomeClock.say(sim, out, texts["drilled"])
		"air":
			unplug(sim, THINGS["air"])
			_stand(sim, "air", how)
			its["low"] = [sim.firm.clock, int(info("air", "low")["two"])] if how == "low" else []
			if sim.peer_of(PHONE + "/wlan") == "":
				sim._join(THINGS["air"] + "/air", PHONE + "/wlan")
		"switch":
			_put_up_switch(sim, how, out)
		"alarm":
			its["alarm"] = "up"
		"lift":
			its["lift"] = true
		"fetch":
			its["cable"] = HomeDay.HERE
		"coffee":
			HomeClock._note(sim, "coffee")
			HomeClock.say(sim, out, HomeDay.words("coffee")[int(its["coffee"])])
			its["coffee"] += 1
	sim._settle()


static func _stand(sim: NetworkSim, thing: String, how: String) -> void:
	sim.dev(THINGS[thing]).present = true
	HomeDay.of(sim.firm)["at"][thing] = how


## Every cable out of it. The wireless has none, and goes only with the box itself.
static func unplug(sim: NetworkSim, device_id: String, with_wireless: bool = false) -> void:
	for port_name: String in sim.dev(device_id).port_order:
		var port_id: String = device_id + "/" + port_name
		if sim.peer_of(port_id) != "" and (with_wireless or not sim.is_wireless(port_id)):
			sim.disconnect_cable(sim.port_at(port_id).cable_id)


## In place of the old one it gets every cable in the same number. When it is moved to the lift room again, the old one is put back with them.
static func _put_up_switch(sim: NetworkSim, how: String, out: Dictionary) -> void:
	var was: String = str(HomeDay.of(sim.firm)["at"]["switch"])
	_stand(sim, "switch", how)
	if how == "over":
		if was == "shelf":
			unplug(sim, NEW)
		_move_all(sim, OLD, NEW)
		sim.dev(OLD).present = false
		HomeClock.say(sim, out, HomeDay.words("work_says")["over"])
		return
	sim.dev(OLD).present = true
	if how == "shelf":
		if was == "over":
			_move_all(sim, NEW, OLD)
		unplug(sim, NEW)


## The plugs from one switch to the same numbers in the other, or to the first free one. A cable between the two is taken away.
static func _move_all(sim: NetworkSim, from: String, to: String) -> void:
	for port_name: String in sim.dev(from).port_order:
		var peer: String = sim.peer_of(from + "/" + port_name)
		if peer == "":
			continue
		sim.disconnect_cable(sim.port_at(from + "/" + port_name).cable_id)
		var hole: String = port_name if sim.peer_of(to + "/" + port_name) == "" else free_hole(sim, to)
		if sim.device_of(peer) != to and hole != "":
			sim.connect_cable(peer, to + "/" + hole)


static func free_hole(sim: NetworkSim, device_id: String) -> String:
	for port_name: String in sim.dev(device_id).port_order:
		if sim.peer_of(device_id + "/" + port_name) == "":
			return port_name
	return ""


## Eight ports for what is in both of them now.
static func _fits_over(sim: NetworkSim) -> bool:
	var stays: bool = str(HomeDay.of(sim.firm)["at"]["switch"]) == "beside"
	var count: int = 0
	for device_id: String in [OLD, NEW] if stays else [OLD]:
		count += Array(sim.dev(device_id).port_order).filter(func(port_name: String) -> bool:
			var peer: String = sim.peer_of(device_id + "/" + port_name)
			return peer != "" and not sim.device_of(peer) in [OLD, NEW]).size()
	return count <= sim.dev(NEW).port_order.size()


static func has_floor_cable(sim: NetworkSim) -> bool:
	return (HomeDay.of(sim.firm)["runs"] as Array).any(func(run: Dictionary) -> bool: return str(run["way"]) == "floor")


## Whatever went through it is off.
static func take_up_floor(sim: NetworkSim, out: Dictionary) -> void:
	var its: Dictionary = HomeDay.of(sim.firm)
	for run: Dictionary in (its["runs"] as Array).duplicate():
		if str(run["way"]) == "floor":
			unplug(sim, str(run["id"]))
			sim.dev(str(run["id"])).present = false
			(its["runs"] as Array).erase(run)
			lose(sim, "walker", int(run["halves"]), out)
	sim._settle()


static func take_down_low(sim: NetworkSim, out: Dictionary) -> void:
	var its: Dictionary = HomeDay.of(sim.firm)
	unplug(sim, THINGS["air"], true)
	sim.dev(THINGS["air"]).present = false
	its["at"]["air"] = ""
	lose(sim, "low", int(its["low"][1]), out)
	its["low"] = []
	sim._settle()


## Nothing is left on a floor or where the linen cart goes when we drive home.
static func clear_away(sim: NetworkSim) -> void:
	var out: Dictionary = reply(sim)
	if has_floor_cable(sim):
		take_up_floor(sim, out)
	if not (HomeDay.of(sim.firm)["low"] as Array).is_empty():
		take_down_low(sim, out)


# ---------------------------------------------------------------------------
# Which room a thing is in

## "lift", "office", "day", "kitchen", "hall", "corridor", or "" for what is still in its box. The wireless box is where the other end of its cable is.
static func room_of(sim: NetworkSim, port_id: String) -> String:
	var device: String = sim.device_of(port_id)
	var its: Dictionary = HomeDay.of(sim.firm)
	for thing: String in THINGS:
		if THINGS[thing] == device:
			return str(info(thing, str(its["at"][thing])).get("room", ""))
	if (HomeDay.value("runs") as Array).has(device):
		return sim.port_name_of(port_id)
	return str((HomeDay.value("rooms") as Dictionary).get(sim.port_name_of(port_id) if device == "ha_panel" else device, ""))


## A cable goes between two things in the same room. The refusal, or accept().
static func check_cable(sim: NetworkSim, port_a: String, port_b: String) -> Dictionary:
	if not HomeDay.is_there(sim.firm):
		return NetCommand.accept()
	var its: Dictionary = HomeDay.of(sim.firm)
	for port_id: String in [port_a, port_b]:
		if sim.device_of(port_id) == "ha_alarm" and str(its["alarm"]) == "":
			return HomeDay.refuse(sim, "HOME_ALARM_CABLE")
		if sim.device_of(port_id) == "ha_lift" and not bool(its["lift"]):
			return HomeDay.refuse(sim, "HOME_LIFT_CABLE")
	var rooms: Array = [room_of(sim, port_a), room_of(sim, port_b)]
	if rooms[0] == rooms[1] or rooms.has(""):
		return NetCommand.accept()  # what is not there is refused by the command itself
	var texts: Dictionary = HomeDay.words("rooms")
	var is_through: bool = rooms.has(LIFT) and rooms.has(OFFICE)
	return HomeDay.refuse(sim, "HOME_THROUGH" if is_through else "HOME_OTHER_ROOM", {"room": texts[rooms[0]], "other": texts[rooms[1]]})


# ---------------------------------------------------------------------------

## For the state. "works" and "own_works": [{"id", "name", "hows": [{"id", "name", "halves", "hours", "with", "why", ...}]}]. "with" is who would take the other end and
## "alone" what it takes without them. "why" is what is in the way now, or "". "hooks", "metres", "you" and "other" are for the hands: along which hooks the cable
## goes, how long it is, and the names of the places where the two stand.
static func snapshot(sim: NetworkSim) -> Dictionary:
	var its: Dictionary = HomeDay.of(sim.firm)
	var works: Array = []
	for what: String in HomeDay.value("works"):
		var hows: Array = []
		for how: String in HomeDay.value("works")[what]:
			if not is_offered(sim, what, how):
				continue
			var facts: Dictionary = info(what, how)
			var with: String = holder(sim, what, how)
			var takes: int = halves(sim, what, how, with)
			var why: Dictionary = check(sim, what, how, with)
			var one: Dictionary = {"id": how, "name": HomeDay.words("works")[what]["hows"][how], "halves": takes, "hours": HomeEnd.time_text(takes), "with": with, "alone": halves(sim, what, how, ""),
					"alone_hours": HomeEnd.time_text(halves(sim, what, how, "")), "why": "" if bool(why["ok"]) else str(why["text"]), "code": str(why["code"])}
			for key: String in ["pull", "ladder"]:
				one[key] = bool(facts.get(key, false))
			for key: String in ["hooks", "you", "other"]:
				one[key] = str(facts.get(key, ""))
			one["metres"] = float(facts.get("metres", 0))
			one["offer"] = HomeDay.words("work_says")["offers"] if with == HomeDay.HELPER and how == "pipe" else {}
			hows.append(one)
		if not hows.is_empty():
			works.append({"id": what, "name": HomeDay.words("works")[what]["name"], "hows": hows})
	var rooms: Dictionary = {}
	for device: Dictionary in sim.site_info(HomeDay.place())["devices"]:
		if sim.is_present(str(device["id"])):
			for port_name: String in sim.dev(str(device["id"])).port_order:
				var port_id: String = "%s/%s" % [device["id"], port_name]
				rooms[port_id] = room_of(sim, port_id)
	return {"clock": sim.firm.clock, "clock_text": GameDate.time_text(sim.firm.clock), "supper": HomeDay.minutes("supper"), "works": works, "own_works": HomeOwn.snapshot(sim), "moments": HomeEnd.moments(sim),
			"rooms": rooms, "own_text": HomeOwn.now_text(its)}
