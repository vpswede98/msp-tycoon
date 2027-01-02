class_name NightGuest
extends RefCounted
## The night somebody calls from the clinic: whether it is on, who has it, what it can reach, and what the player can do about it. What is kept is in
## Care.night. Everything else is asked of the network.
##
## Nothing here is drawn by chance, and no seconds count. It begins on the reception computer. From one that has it, it goes on to every computer at
## the clinic that it gets in to on the port for shared files, when that one lacks the update, waits for its restart, or lets it in through its own
## firewall. It is tried after every command, and only installing a computer again takes it away. A computer without its cable and one that is switched off
## are the same to it.
##
## The player may go home when it reaches nobody. What is left is done the next evening, and on Sunday by others: the clinic opens on Monday.

const RANG := "rang"
const THERE := "there"
const HELD := "held"
const CLEAN := "clean"
const OVER := "over"
## At the churchyard, with a candle to put down.
const DAWN := "dawn"
## The night is on in each of these. Firm.clock goes on past midnight only then.
const STATES: PackedStringArray = ["rang", "there", "held", "clean", "over", "dawn"]
## It has been. What came of it is kept for the Monday, and the state shows it as "".
const PAST := "home"
## What Care.night has when it is not {}.
##   "day": the evening it began     "off": the computers that are switched off by hand
##   "has": who has it now, [{"device", "from", "way": "mail", "door" or "files", "at"}]     "had": everybody who has had it
##   "records": "" when they were never lost, "lost" or "back", and "from_copy": [copy id, night] they came back from
##   "copy_day": the day the copy at 02:00 has been asked for     "marja": what has been talked about, and where the candle was put
##   "cables": how the clinic was wired when it began, [[port, port]]     "outcome": how much was left when it was over: see outcome()
##   "unpaid": what Eva does not pay because of it, or {}: see CareWork.night_is_over()
const SHAPE: Dictionary = {"state": "", "day": 0, "has": [], "off": [], "records": "", "from_copy": [], "copy_day": -1, "marja": [], "had": [], "cables": [], "outcome": "", "unpaid": {}}
## What "unpaid" has when it is not {}.
const UNPAID: Dictionary = {"deal": "", "last": 0, "next": 0, "back": 0}
const OUTCOMES: PackedStringArray = ["", "friday", "days", "old", "none"]

const MAIL := "mail"
const DOOR := "door"
const FILES := "files"
const LOST := "lost"
const BACK := "back"
const REC := "k_rec"
const TREAT := "k_treat"


static func _facts() -> Dictionary:
	return Care.c2("night")


static func is_on(firm: Firm) -> bool:
	return STATES.has(str(firm.care.night.get("state", "")))


static func is_past(firm: Firm) -> bool:
	return str(firm.care.night.get("state", "")) == PAST


## True for a computer somebody has switched off by hand tonight.
static func is_off(sim: NetworkSim, device_id: String) -> bool:
	return is_on(sim.firm) and (sim.firm.care.night["off"] as Array).has(device_id)


## Whether this can stand in a save as Care.night.
static func is_usable(night: Dictionary) -> bool:
	if night.is_empty():
		return true
	if not Care._same_shape(night, SHAPE) or not (STATES.has(str(night["state"])) or str(night["state"]) == PAST) or not str(night["records"]) in ["", LOST, BACK] or int(night["day"]) < 0:
		return false
	if not Care._each_like(night["has"], {"device": "", "from": "", "way": "", "at": 0}) or not Care._all_text(night["off"]) or not Care._all_text(night["marja"]) or not Care._all_text(night["had"]):
		return false
	var unpaid: Dictionary = night["unpaid"]
	if not unpaid.is_empty() and (not Care._same_shape(unpaid, UNPAID) or not str(unpaid["deal"]) in ["month", "visit"] or int(unpaid["back"]) < 0):
		return false
	if not OUTCOMES.has(str(night["outcome"])) or not (night["cables"] as Array).all(func(ends: Variant) -> bool: return Care._all_text(ends) and (ends as Array).size() == 2):
		return false
	return (night["off"] as Array).all(func(id: String) -> bool: return Care.CLINIC_PCS.has(id)) \
			and (night["from_copy"] as Array).size() in [0, 2] and (night["from_copy"] as Array).all(func(one: Variant) -> bool: return one is int)


# ---------------------------------------------------------------------------
# When it begins

## The records open in the treatment room, and the reception computer gets its mail.
static func is_clinic_working(sim: NetworkSim) -> bool:
	var works: Array[String] = OutWork.works(sim)
	return works.has("journal") and works.has("rec_out")


## Whether the phone rings when the player goes home tonight.
static func is_due(sim: NetworkSim) -> bool:
	var care: Care = sim.firm.care
	return care.is_on() and care.stage == Care.NIGHT and care.night.is_empty() and not care.is_done(Care.NIGHT) and Care._fits_day(sim.firm, Care.NIGHT, sim.firm.day) and Care.is_quiet_for(sim, Care.NIGHT)


static func begin(sim: NetworkSim) -> void:
	var firm: Firm = sim.firm
	var care: Care = firm.care
	OutWork.leave(sim)
	sim.place = NetworkSim.GARAGE
	care.night = SHAPE.duplicate(true)
	care.night.merge({"state": RANG, "day": firm.day, "records": LOST, "cables": _cables_now(sim)}, true)
	firm.clock = maxi(firm.clock, GameDate.in_the_night(str(_facts()["calls_at"])))
	# The day's errands are over, and nothing of them keeps anybody from driving there now.
	firm.errands.used = 0
	firm.errands.been = []
	sim._settle()
	_spoil_copies(sim)
	if _is_page_open(sim):
		_empty_our_server(sim)
	_give(sim, str(_facts()["first"]), "", MAIL)
	_spread(sim)
	sim._settle()


static func _cables_now(sim: NetworkSim) -> Array:
	var out: Array = []
	for cable: Dictionary in sim._cables.values():
		if sim.site_of(sim.device_of(str(cable["a"]))) == OutWork.CLINIC and sim.site_of(sim.device_of(str(cable["b"]))) == OutWork.CLINIC:
			out.append([str(cable["a"]), str(cable["b"])])
	return out


## The computer was busy with something else at a quarter to five, so that day's copy was never made and the one before it still lies there. A disk
## that always sits in the computer has had its files locked with all the others.
static func _spoil_copies(sim: NetworkSim) -> void:
	var today: int = sim.firm.day
	for one: Dictionary in sim.firm.care.copies:
		var nights: Array = one["nights"]
		if not CopyWork._is_at_night(one) and nights.has(today):
			nights.erase(today)
			var before: int = CopyWork._run_before(one, today)
			if nights.is_empty() and int(one["since"]) <= before:
				nights.append(before)
		if (_facts()["always_in"] as Array).has(one["to"]):
			one["bad"] = nights.duplicate()


## Anybody on the internet gets an answer from our server's own page.
static func _is_page_open(sim: NetworkSim) -> bool:
	var gate: NetworkSim.SimDevice = IspLines._gate(sim)
	if gate == null or not sim.is_present(NetworkSim.SERVER):
		return false
	var page: int = sim.hosting.service_port("page")
	return gate.rules.any(func(rule: Dictionary) -> bool:
		if not OutWork._is_for_the_page(sim, rule, page):
			return false
		var address: int = sim.port_address(gate.id + "/" + NetworkSim.WAN) if int(rule["outside"]) == 1 else gate.extra_ip
		return address >= 0 and not OutWork._stranger_at_page(sim, address, int(rule["port"]) if int(rule["port"]) > 0 else page).is_empty())


## Somebody has been in there and thrown away the clinic's machines, with the copies on them.
static func _empty_our_server(sim: NetworkSim) -> void:
	for machine: NetworkSim.SimDevice in sim.hosting.machines().duplicate():
		if not CopyWork._is_the_clinics(sim, machine.id):
			continue
		for one: Dictionary in sim.firm.care.copies:
			if str(one["to"]) == machine.id:
				_nothing_left(one)
		sim.hosting.remove(machine.id)
	sim._settle()


static func _nothing_left(one: Dictionary) -> void:
	one["nights"] = []
	one["bad"] = []
	one["tried_back"] = -1


# ---------------------------------------------------------------------------
# What it can reach

## Nothing on this computer keeps out who gets as far as its shared files.
static func is_old(device: NetworkSim.SimDevice) -> bool:
	return device.patch < PcCare.safe() or device.restart


## Every address at the clinic that may lead to this computer: its own, and the outside of each router.
static func _addresses(sim: NetworkSim, to: String) -> Array[int]:
	var out: Array[int] = []
	var all: Array[int] = [SiteCheck._address(sim.dev(to))]
	for router: NetworkSim.SimDevice in CareDoor.routers(sim):
		all.append(sim.port_address(router.id + "/" + NetworkSim.WAN))
		all.append(router.extra_ip)
	for ip: int in all:
		if ip >= 0 and not out.has(ip):
			out.append(ip)
	return out


## The way from one computer towards an address, as Walk gives it, with "at_port": the port it has when it arrives.
static func _walked(sim: NetworkSim, from: String, address: int, port: int) -> Dictionary:
	var own: int = SiteCheck._address(sim.dev(from))
	if own < 0 or address < 0:
		return {"code": "NO_IP", "end_device": "", "source": -1, "cables": [], "at_port": 0}
	var connection: Dictionary = {"proto": _facts()["door"]["proto"], "port": port, "at_port": port, "forwarded": []}
	var started: Array[String] = []
	var out: Dictionary = sim._walk(from, own, address, "connection", false, [], started, connection)
	out["at_port"] = int(connection.get("at_port", 0))
	return out


## What arrives counts, whether or not an answer finds its way back. Nobody is asked who has no power.
static func gets_in(sim: NetworkSim, from: String, to: String) -> bool:
	if not sim.has_power(from) or not sim.has_power(to):
		return false
	var door: Dictionary = _facts()["door"]
	for address: int in _addresses(sim, to):
		for port: int in CareDoor.ports_to_ask(sim):
			var way: Dictionary = _walked(sim, from, address, port)
			if str(way["code"]) == "OK" and str(way["end_device"]) == to and int(way["at_port"]) == int(door["port"]) \
					and (is_old(sim.dev(to)) or PcCare.guard_stops(sim.dev(to), int(way["source"]), str(door["proto"]), int(door["port"])).is_empty()):
				return true
	return false


## [[from, to]]: one that has it, and one that it gets in to, whether or not that one has it as well.
static func pairs(sim: NetworkSim) -> Array:
	var before: CableLength.View = sim._links
	sim._links = CableLength.View.BEST
	var out: Array = []
	for from: String in Care.CLINIC_PCS:
		for to: String in Care.CLINIC_PCS:
			if from != to and sim.dev(from).ill and gets_in(sim, from, to):
				out.append([from, to])
	sim._links = before
	return out


## Whoever walks by on the internet gets to the X-ray computer. That Corvane does is another matter.
static func _is_open_to_the_street(sim: NetworkSim) -> bool:
	var stranger: String = str(Care.value("strangers")["walks_by"])
	return sim.has_power(XrayAlone.machine()) and (Care.found(sim)["street"] as Array).any(func(one: Dictionary) -> bool: return str(one["from"]) == stranger)


static func _give(sim: NetworkSim, to: String, from: String, way: String) -> void:
	var night: Dictionary = sim.firm.care.night
	sim.dev(to).ill = true
	(night["has"] as Array).append({"device": to, "from": from, "way": way, "at": sim.firm.clock})
	if not (night["had"] as Array).has(to):
		(night["had"] as Array).append(to)
	for one: Dictionary in sim.firm.care.copies:
		if str(one["to"]) == to:
			one["bad"] = (one["nights"] as Array).duplicate()


## It only comes to more of them here, never to fewer.
static func _spread(sim: NetworkSim) -> void:
	var xray: String = XrayAlone.machine()
	if not sim.dev(xray).ill and _is_open_to_the_street(sim):
		_give(sim, xray, str(Care.value("strangers")["walks_by"]), DOOR)
	var before: CableLength.View = sim._links
	sim._links = CableLength.View.BEST
	var goes_on: bool = true
	while goes_on:
		goes_on = false
		for from: String in Care.CLINIC_PCS:
			for to: String in Care.CLINIC_PCS:
				if sim.dev(from).ill and not sim.dev(to).ill and gets_in(sim, from, to):
					_give(sim, to, from, DOOR if is_old(sim.dev(to)) else FILES)
					goes_on = true
	sim._links = before


## The ports whose lamps never rest, {switch: [ports]}: on the way to everybody it tries, let in or not, and on the way out.
static func _busy(sim: NetworkSim) -> Dictionary:
	var out: Dictionary = {}
	var before: CableLength.View = sim._links
	sim._links = CableLength.View.BEST
	for from: String in Care.CLINIC_PCS:
		if not sim.dev(from).ill or not sim.has_power(from):
			continue
		var towards: Array[int] = [(sim.dev(NetworkSim.ISP).ports[NetworkSim.ISP_PORT] as NetworkSim.SimPort).ip]
		for to: String in Care.CLINIC_PCS:
			if to != from:
				towards.append(SiteCheck._address(sim.dev(to)))
		for address: int in towards:
			for cable_id: int in _walked(sim, from, address, int(_facts()["door"]["port"]))["cables"]:
				_note_lamps(sim, cable_id, out)
	sim._links = before
	for id: String in out:
		(out[id] as Array).sort_custom(func(a: String, b: String) -> bool: return a.to_int() < b.to_int())
	return out


static func _note_lamps(sim: NetworkSim, cable_id: int, out: Dictionary) -> void:
	for end: String in [str(sim._cables[cable_id]["a"]), str(sim._cables[cable_id]["b"])]:
		var id: String = sim.device_of(end)
		if sim.device_kind(id) != "switch":
			continue
		if not out.has(id):
			out[id] = []
		if not (out[id] as Array).has(end.get_slice("/", 1)):
			(out[id] as Array).append(end.get_slice("/", 1))


## What is heard from the disk in each: "net" while it works for others as well, "own" when it is alone with it, "" when it rests.
static func _disks(sim: NetworkSim) -> Dictionary:
	var out: Dictionary = {}
	for id: String in [REC, TREAT]:
		out[id] = "" if not sim.dev(id).ill or not sim.has_power(id) else "net" if sim.peer_of(id + "/eth0") != "" else "own"
	return out


# ---------------------------------------------------------------------------
# How far it has come

## Asked after every command while it is on, also after those that only look.
static func after(sim: NetworkSim, _type: String) -> void:
	var night: Dictionary = sim.firm.care.night
	if str(night["state"]) == DAWN:
		return
	if str(night["state"]) == RANG and sim.place == OutWork.CLINIC:
		night["state"] = THERE
	if sim.firm.clock >= GameDate.in_the_night(str(_facts()["copy_at"])):
		_copy_hour(sim)
	_spread(sim)
	if str(night["state"]) != RANG:
		night["state"] = _state_now(sim)


static func _state_now(sim: NetworkSim) -> String:
	if not pairs(sim).is_empty():
		return THERE
	# The X-ray computer is Corvane's to put right. By itself it hurts nobody.
	if Array(Care.CLINIC_PCS).any(func(id: String) -> bool: return sim.dev(id).ill and id != XrayAlone.machine()):
		return HELD
	return OVER if _is_all_back(sim) else CLEAN


static func _is_all_back(sim: NetworkSim) -> bool:
	if str(sim.firm.care.night["records"]) == LOST and has_good_copy(sim):
		return false
	var works: Array[String] = OutWork.works(sim)
	return (sim.site_info(OutWork.CLINIC)["needs"] as Array).all(func(need: Dictionary) -> bool:
		return works.has(str(need["id"])) or (str(need["id"]) == XrayAlone.NEED and _is_xray_left_out(sim)))


static func _is_xray_left_out(sim: NetworkSim) -> bool:
	var id: String = XrayAlone.machine()
	return sim.dev(id).ill or not sim.has_power(id) or sim.peer_of(id + "/eth0") == ""


## The hour of the night's copy has come, whether the player saw the clock pass it or went home before. Once for each night: a plug that was
## pulled while the clock went past counts as pulled in time.
static func _copy_hour(sim: NetworkSim) -> void:
	var night: Dictionary = sim.firm.care.night
	if int(night["copy_day"]) == sim.firm.day + 1:
		return
	night["copy_day"] = sim.firm.day + 1
	CopyWork.run_at_night(sim, sim.firm.day + 1)


## Why there is nothing to copy from the reception computer now, or "".
static func nothing_to_copy(sim: NetworkSim) -> String:
	if not is_on(sim.firm):
		return ""
	if not sim.has_power(CopyWork.source()):
		return Care.c2_text("is_off", {"device": sim.device_name(CopyWork.source())})
	return Care.c2_text("no_records") if str(sim.firm.care.night["records"]) == LOST and not sim.dev(CopyWork.source()).ill else ""


# ---------------------------------------------------------------------------
# Going home

static func _refuse(code: String, key: String, values: Dictionary = {}, field: String = "") -> Dictionary:
	return NetCommand.refuse(code, Care.c2_text(key, values), field)


## Whether the player can go home from it: not before it has been looked at, and not while it reaches somebody.
static func check_home(sim: NetworkSim) -> Dictionary:
	if not is_on(sim.firm):
		return NetCommand.accept()
	if str(sim.firm.care.night["state"]) == RANG:
		return _refuse("SOMEBODY_WAITS", "answer_first" if CareTalk.is_night_call(sim) else "go_first")
	var reached: Array = pairs(sim)
	if reached.is_empty():
		return NetCommand.accept()
	return _refuse("STILL_REACHES", "still_reaches", {"from": sim.device_name(str(reached[0][0])), "to": sim.device_name(str(reached[0][1]))})


## The player goes home. When all is in order the night is over. Otherwise the rest is there the next evening, and the last one is Sunday.
static func leave(sim: NetworkSim) -> void:
	_copy_hour(sim)
	if str(sim.firm.care.night["state"]) in [OVER, DAWN] or GameDate.weekday_of(sim.firm.day + 1) == 0:
		_finish(sim)


## Whatever the player has not done is done by others before Monday: a computer that has it is put right, the plugs are where they were, and the best copy there is is put back.
static func _finish(sim: NetworkSim) -> void:
	var care: Care = sim.firm.care
	var night: Dictionary = care.night
	if str(night["records"]) == LOST:
		var best: Array = _best_copy(sim)
		if not best.is_empty():
			night["records"] = BACK
			night["from_copy"] = best
	for id: String in Care.CLINIC_PCS:
		sim.dev(id).ill = false
	night["has"] = []
	night["off"] = []
	for ends: Array in night["cables"]:
		if sim.has_port(ends[0]) and sim.has_port(ends[1]) and sim.peer_of(ends[0]) == "" and sim.peer_of(ends[1]) == "" \
				and sim.is_present(sim.device_of(ends[0])) and sim.is_present(sim.device_of(ends[1])):
			sim.connect_cable(ends[0], ends[1])
	night["cables"] = []
	for one: Dictionary in care.copies:
		one["nights"] = CopyWork.good_nights(one)
		one["bad"] = []
	night["outcome"] = outcome(sim)
	CareWork.night_is_over(sim)
	night["state"] = PAST
	care.done[Care.NIGHT] = sim.firm.day
	sim._settle()


# ---------------------------------------------------------------------------
# The copies

## Every night there is to choose from, the disk from 2006 last: [{"copy_id", "kind", "night", "good"}].
static func nights(sim: NetworkSim) -> Array:
	var out: Array = []
	for one: Dictionary in sim.firm.care.copies:
		var good: Array = CopyWork.good_nights(one)
		for night: int in one["nights"]:
			out.append({"copy_id": int(one["id"]), "kind": str(one["kind"]), "night": night, "good": good.has(night)})
	if not CopyWork.is_old_gone(sim):
		out.append({"copy_id": CopyWork.OLD, "kind": "old", "night": CopyWork.old_day(), "good": true})
	return out


static func has_good_copy(sim: NetworkSim) -> bool:
	return nights(sim).any(func(one: Dictionary) -> bool: return bool(one["good"]))


## [copy id, night] of the newest one that can be opened, or [].
static func _best_copy(sim: NetworkSim) -> Array:
	var best: Dictionary = {}
	for one: Dictionary in nights(sim):
		if bool(one["good"]) and (best.is_empty() or int(one["night"]) > int(best["night"])):
			best = one
	return [int(best["copy_id"]), int(best["night"])] if not best.is_empty() else []


## What is left of the records: "friday" when only that day is missing, "days" when it is more, "old" when it is the disk from 2006, "none".
static func outcome(sim: NetworkSim) -> String:
	var night: Dictionary = sim.firm.care.night
	match str(night["records"]):
		LOST:
			return "none"
		"":
			return "friday"
	if int(night["from_copy"][0]) == CopyWork.OLD:
		return "old"
	var day_before: int = int(night["day"]) - 1
	while not GameDate.is_working_day(day_before):
		day_before -= 1
	return "friday" if int(night["from_copy"][1]) >= day_before else "days"


## For the state, {} before that night. When it has been, "state" is "" and what is left is "outcome", "had" and the rest of what is kept. While it is on
## also "pairs", "busy", "disks", "home": {"ok", "text"}, "talk": what she has not told yet, and "nights".
static func snapshot(sim: NetworkSim) -> Dictionary:
	var night: Dictionary = sim.firm.care.night
	if night.is_empty():
		return {}
	var out: Dictionary = night.duplicate(true)
	out.erase("cables")
	if not is_on(sim.firm):
		out["state"] = ""
		return out
	var home: Dictionary = check_home(sim)
	out.merge({"pairs": pairs(sim), "busy": _busy(sim), "disks": _disks(sim), "home": {"ok": bool(home["ok"]), "text": str(home.get("text", ""))},
			"talk": (_facts()["topics"] as Array).filter(func(topic: String) -> bool: return not (night["marja"] as Array).has(topic)), "nights": nights(sim)})
	out["outcome"] = outcome(sim)
	return out


# ---------------------------------------------------------------------------
# What the player does

## Nothing of this is done before somebody is there, and nothing after the light has been put out.
static func _is_at_work(sim: NetworkSim) -> bool:
	return is_on(sim.firm) and not str(sim.firm.care.night["state"]) in [RANG, DAWN]


static func check_power(sim: NetworkSim, device_id: String, on: bool) -> Dictionary:
	if not _is_at_work(sim):
		return Care.not_yet(sim)
	var values: Dictionary = {"device": sim.device_name(device_id) if sim.has_device(device_id) else "That"}
	if not Care.CLINIC_PCS.has(device_id):
		return _refuse("NOT_HERE", "power_not_here", values, "device_id")
	if on != is_off(sim, device_id):
		return _refuse("ALREADY", "on_already" if on else "off_already", values)
	return NetCommand.accept()


static func set_power(sim: NetworkSim, device_id: String, on: bool) -> Dictionary:
	var off: Array = sim.firm.care.night["off"]
	if on:
		off.erase(device_id)
	else:
		off.append(device_id)
	sim._settle()
	return {}


## To the clinic, or with Marja-Leena to the churchyard when everything works.
static func check_drive(sim: NetworkSim, to: String) -> Dictionary:
	if not is_on(sim.firm):
		return Care.not_yet(sim)
	var state: String = str(sim.firm.care.night["state"])
	if state == DAWN or not to in [OutWork.CLINIC, "churchyard"]:
		return _refuse("UNKNOWN_PLACE", "no_road", {}, "to")
	if to == OutWork.CLINIC:
		return NetCommand.accept() if sim.place != OutWork.CLINIC else NetCommand.refuse("ALREADY_THERE", sim.error_text("ALREADY_THERE", {"place": Sites.called(sim, to)}), "to")
	return NetCommand.accept() if state == OVER and sim.place == OutWork.CLINIC else _refuse("NOT_NOW", "not_finished", {}, "to")


## The churchyard is no place on the map: the player is still at the clinic as far as the network goes.
static func drive(sim: NetworkSim, to: String) -> Dictionary:
	if to == OutWork.CLINIC:
		return GoCommand.new(to).apply(sim)
	sim.firm.care.night["state"] = DAWN
	sim.firm.clock = maxi(sim.firm.clock, GameDate.in_the_night(str(_facts()["dawn"])))
	return {}


static func check_wipe(sim: NetworkSim, device_id: String) -> Dictionary:
	if not _is_at_work(sim):
		return Care.not_yet(sim)
	if device_id == XrayAlone.machine():
		return _refuse("NOT_ALLOWED", "wipe_xray", {}, "device_id")
	if not Care.CLINIC_PCS.has(device_id) or not sim.dev(device_id).ill:
		return _refuse("NOTHING_WRONG", "nothing_wrong", {"device": sim.device_name(device_id) if sim.has_device(device_id) else "That"}, "device_id")
	return NetCommand.accept()


## Installed again from the disc: as it was when it was new, with no updates, no records and nothing that was copied to it. It starts from the disc, so one that
## was switched off is on afterwards. When it can still be reached by one that has it, it has it again at once.
static func wipe(sim: NetworkSim, device_id: String) -> Dictionary:
	var night: Dictionary = sim.firm.care.night
	sim._factory(sim.dev(device_id))
	night["has"] = (night["has"] as Array).filter(func(one: Dictionary) -> bool: return str(one["device"]) != device_id)
	(night["off"] as Array).erase(device_id)
	if device_id == CopyWork.source():
		night["records"] = LOST
		night["from_copy"] = []
	for one: Dictionary in sim.firm.care.copies:
		if str(one["to"]) == device_id:
			_nothing_left(one)
	sim._settle()
	return {}


static func check_put_back(sim: NetworkSim, device_id: String, copy_id: int, at_night: int) -> Dictionary:
	if not _is_at_work(sim):
		return Care.not_yet(sim)
	if device_id != CopyWork.source():
		return _refuse("BAD_VALUE", "only_rec", {}, "device_id")
	if is_off(sim, device_id):
		return _refuse("NO_POWER", "is_off", {"device": sim.device_name(device_id)})
	if sim.dev(device_id).ill:
		return _refuse("STILL_ILL", "still_ill")
	var found: Array = nights(sim).filter(func(one: Dictionary) -> bool: return int(one["copy_id"]) == copy_id and int(one["night"]) == at_night)
	if found.is_empty():
		return _refuse("NO_SUCH_COPY", "no_night", {}, "night")
	if sim.firm.care.night["from_copy"] == [copy_id, at_night]:
		return _refuse("ALREADY", "back_already")
	if copy_id != CopyWork.OLD:
		var way: Dictionary = CopyWork.knock(sim, str(CopyWork.of(sim, copy_id)["to"]))
		if not bool(way["ok"]):
			var out: Dictionary = NetCommand.refuse("NO_WAY_THERE", str(way["text"]))
			out["connect"] = way["connect"]
			return out
	if not bool(found[0]["good"]):
		return _refuse("BAD_COPY", "bad_night", {"date": GameDate.of(at_night)["text"]}, "night")
	return NetCommand.accept()


static func put_back(sim: NetworkSim, _device_id: String, copy_id: int, at_night: int) -> Dictionary:
	sim.firm.care.night["records"] = BACK
	sim.firm.care.night["from_copy"] = [copy_id, at_night]
	return {}


static func _candle_at(night: Dictionary) -> String:
	for spot: Variant in _facts()["spots"] as Array:
		if (night["marja"] as Array).has(spot):
			return str(spot)
	return ""


static func check_candle(sim: NetworkSim, spot: String) -> Dictionary:
	if not is_on(sim.firm) or str(sim.firm.care.night["state"]) != DAWN:
		return Care.not_yet(sim)
	if _candle_at(sim.firm.care.night) != "":
		return _refuse("ALREADY", "candle_down")
	return NetCommand.accept() if (_facts()["spots"] as Array).has(spot) else _refuse("BAD_VALUE", "no_spot", {}, "spot")


static func candle(sim: NetworkSim, spot: String) -> Dictionary:
	(sim.firm.care.night["marja"] as Array).append(spot)
	return {}
