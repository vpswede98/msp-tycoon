class_name ZebSlips
extends RefCounted
## The paper the player writes for Zeb when he goes where he has no signal: which lines there are, what SlipRunner is given for them, and what he
## tells when he has come up again. A player's computer only sends the ids of the lines, in their order. ZebHands.do_slip() does what they say.
##
## A machine that has been lent an address keeps it until it asks again, also when another box hangs at the other end of its cable. That is only so
## in these calls. Such a machine has its address standing, and "keeps:<thing>" in what is known of the call says that nobody has typed it in.
##
## All of this works on Zeb.call. The lines and the words are under "slips" and "ran" in data/zeb_calls.json.

const CHOSEN := "slips"            ## in what is known of the call: the ids on the paper, with a space between them
const RAN := "ran"                 ## what he has to tell about it, as keys in "ran", until he has told it
const RAN_DAY := "ran_day"
const KEEPS := "keeps:"
const HUNG := "hung:"              ## what was in this hole of the old box when he took it out
const WHOLE := "whole"             ## nothing was missing on the last paper, and the shop works because of it
const TRY := "try_card"
const BACK := "back"


static func has(sim: NetworkSim) -> bool:
	return not sim.firm.zeb.call.is_empty() and ZebCall.about(sim).has("slips")


## The paper can be written now: he is on the phone, and has not begun, or has put everything back.
static func can_write(sim: NetworkSim) -> bool:
	return has(sim) and ZebCall.is_open(sim) and int(sim.firm.zeb.call["paper"]) == ZebCall.DRAWN


static func chosen(sim: NetworkSim) -> Array:
	return Array(str((sim.firm.zeb.call["told"] as Dictionary).get(CHOSEN, "")).split(" ", false))


static func _ids(sim: NetworkSim) -> Array:
	return (ZebCall.about(sim)["slips"] as Array).map(func(one: Dictionary) -> String: return str(one["id"]))


## For the state: [{"id", "text", "if_not": it belongs under the last try, "is_try", "picked"}], what is on the paper first and in that order.
static func lines(sim: NetworkSim) -> Array:
	if not can_write(sim):
		return []
	var on_it: Array = chosen(sim)
	var all: Array = ZebCall.about(sim)["slips"]
	var out: Array = []
	for id: String in on_it + _ids(sim).filter(func(one: String) -> bool: return not on_it.has(one)):
		for one: Dictionary in all:
			if str(one["id"]) == id:
				out.append({"id": id, "text": one["text"], "if_not": id == BACK, "is_try": id == TRY, "picked": on_it.has(id)})
	return out


static func check(sim: NetworkSim, ids: Array) -> Dictionary:
	if not can_write(sim):
		return NetCommand.refuse("NO_CALL", sim.error_text("ZEB_NO_CALL")) if ZebDays.is_open() else Care.not_yet(sim)
	if ids.is_empty():
		return NetCommand.refuse("BAD_VALUE", sim.error_text("SLIPS_NONE"), "slips")
	var known: Array = _ids(sim)
	for at: int in ids.size():
		if not ids[at] is String or not known.has(ids[at]) or ids.find(ids[at]) != at:
			return NetCommand.refuse("BAD_VALUE", sim.error_text("SLIPS_UNREADABLE"), "slips")
	return NetCommand.accept()


static func write(sim: NetworkSim, ids: Array) -> Dictionary:
	sim.firm.zeb.call["told"][CHOSEN] = " ".join(PackedStringArray(ids))
	return {"slips": ids.duplicate()}


# ---------------------------------------------------------------------------
# The two boxes

static func _box(sim: NetworkSim) -> String:
	return str(ZebCall.about(sim)["swaps"][_item(sim)])


static func _item(sim: NetworkSim) -> String:
	return str((ZebCall.about(sim)["swaps"] as Dictionary).keys()[0])


static func old_box(sim: NetworkSim) -> String:
	return ZebCall.device_of(str(sim.firm.zeb.call["id"]), _box(sim))


static func new_box(sim: NetworkSim) -> String:
	return str(ZebCall.about(sim)["brings"][_item(sim)])


## The cable from the street is in the old box, so that one still does the work.
static func is_old_in_use(sim: NetworkSim) -> bool:
	var its: String = sim.peer_of(str(ZebCall.ends(sim, str(sim.firm.zeb.call["id"]), str(sim.site_info(str(sim.firm.zeb.call["id"]))["line"]["box"]))[0]))
	return its != "" and sim.device_of(its) == old_box(sim)


static func is_changed(sim: NetworkSim) -> bool:
	return sim.is_present(new_box(sim)) and not is_old_in_use(sim)


## Everything is as it was before he came: the old box does the work, and the new one is in his bag.
static func is_untouched(sim: NetworkSim) -> bool:
	return not sim.is_present(new_box(sim)) and is_old_in_use(sim) and _all_work(sim)


static func _all_work(sim: NetworkSim) -> bool:
	return ZebCall._works_now(sim).size() == (ZebCall.about(sim)["needs"] as Dictionary).size()


# ---------------------------------------------------------------------------
# Addresses that are kept

static func _hosts(sim: NetworkSim) -> Array:
	var id: String = str(sim.firm.zeb.call["id"])
	return ZebCall.here(sim, id).filter(func(thing: String) -> bool: return str(ZebCall.things(id)[thing]["look"]) in ["pc", "card"])


static func _dev(sim: NetworkSim, thing: String) -> NetworkSim.SimDevice:
	return sim.dev(ZebCall.device_of(str(sim.firm.zeb.call["id"]), thing))


## The boxes that lend addresses to this machine now.
static func lenders(sim: NetworkSim, thing: String) -> Array:
	var end: String = str(ZebCall.ends(sim, str(sim.firm.zeb.call["id"]), thing)[0])
	var piece: Array = ZebCall._piece(sim, end, {})
	return [old_box(sim), new_box(sim)].filter(func(box: String) -> bool:
		return sim.is_present(box) and sim.dev(box).nets[0].dhcp_on and piece.any(func(port_id: String) -> bool: return sim.device_of(port_id) == box and sim.port_name_of(port_id) != NetworkSim.WAN))


## What every machine has now that asks by itself: {thing: [ip, mask, gateway, name server]}. For keep(), after something has been changed.
static func held(sim: NetworkSim) -> Dictionary:
	var out: Dictionary = {}
	for thing: String in _hosts(sim):
		var device: NetworkSim.SimDevice = _dev(sim, thing)
		var port: NetworkSim.SimPort = device.ports[device.port_order[0]] as NetworkSim.SimPort
		if device.auto and port.ip >= 0:
			out[thing] = [port.ip, port.mask, device.gateway, device.dns]
	return out


## Whoever would have got another address by now has not asked for one. `asked` is a machine that has.
static func keep(sim: NetworkSim, before: Dictionary, asked: String = "") -> void:
	var told: Dictionary = sim.firm.zeb.call["told"]
	for thing: String in before:
		var device: NetworkSim.SimDevice = _dev(sim, thing)
		var its: Array = before[thing]
		if thing != asked and device.auto and (device.ports[device.port_order[0]] as NetworkSim.SimPort).ip != int(its[0]):
			sim.set_pc_address(device.id, int(its[0]), int(its[1]), int(its[2]), int(its[3]))
			told[KEEPS + thing] = ""
	# What it kept is right again when it hangs on the box that lent it.
	for thing: String in _hosts(sim):
		if not told.has(KEEPS + thing):
			continue
		var device: NetworkSim.SimDevice = _dev(sim, thing)
		var from: Array = lenders(sim, thing)
		if from.size() == 1 and sim.dev(from[0]).nets[0].holds((device.ports[device.port_order[0]] as NetworkSim.SimPort).ip):
			told.erase(KEEPS + thing)
			sim.set_pc_auto(device.id)


## The machine has been off and on, or been told to ask, so it asks for an address now. One with a typed address has nothing to ask for. When two boxes lend on
## the same cables it takes what comes first, and the new one is the faster of them.
static func wake(sim: NetworkSim, thing: String) -> void:
	var told: Dictionary = sim.firm.zeb.call["told"]
	var device: NetworkSim.SimDevice = _dev(sim, thing)
	if not device.auto and not told.has(KEEPS + thing):
		return
	told.erase(KEEPS + thing)
	sim.set_pc_auto(device.id)
	if lenders(sim, thing).size() < 2:
		return
	var net: RouterNet = sim.dev(new_box(sim)).nets[0]
	var ip: int = net.dhcp_first
	while _hosts(sim).any(func(other: String) -> bool: return other != thing and ZebCall.address(sim, str(sim.firm.zeb.call["id"]), other) == ip):
		ip += 1
	sim.set_pc_address(device.id, ip, net.mask, net.ip, net.ip)
	told[KEEPS + thing] = ""


static func wake_all(sim: NetworkSim) -> void:
	for thing: String in _hosts(sim):
		wake(sim, thing)


## In the evening the shop is turned off, and in the morning everything asks again.
static func night(sim: NetworkSim) -> void:
	if has(sim):
		wake_all(sim)


# ---------------------------------------------------------------------------
# He goes down with it

## The slips for SlipRunner. "If it doesn't work, put it back" is no line of its own there, but belongs to the try before it. Without one it is left out.
static func compiled(sim: NetworkSim, ids: Array) -> Array:
	var place: String = str(sim.firm.zeb.call["id"])
	var out: Array = []
	var last_try: int = -1
	for id: String in ids:
		match id:
			"old_out":
				out.append({"id": id, "op": "take_out", "port": old_box(sim) + "/" + NetworkSim.WAN, "does": id})
			"new_in":
				out.append({"id": id, "op": "put_in", "a": old_box(sim) + "/" + NetworkSim.WAN, "b": new_box(sim) + "/" + NetworkSim.WAN, "does": id})
			"card_on":
				out.append({"id": id, "op": "restart", "device": _machines(sim, "card")[0], "does": id})
			"pcs_on":
				out.append({"id": id, "op": "restart", "device": _machines(sim, "pc")[0], "does": id})
			TRY:
				last_try = out.size()
				out.append({"id": id, "op": "try", "site": place, "need": "card", "if_not": SlipRunner.GO_ON})
			BACK when last_try >= 0:
				out[last_try]["if_not"] = SlipRunner.UNDO
	return out


static func _machines(sim: NetworkSim, look: String) -> Array:
	var id: String = str(sim.firm.zeb.call["id"])
	return _hosts(sim).filter(func(thing: String) -> bool: return str(ZebCall.things(id)[thing]["look"]) == look)


## He does what is on the paper, and nothing else. What there is to tell is kept until he calls. Returns what he says before he goes down.
static func run(sim: NetworkSim) -> String:
	var zeb: Zeb = sim.firm.zeb
	var call: Dictionary = zeb.call
	var told: Dictionary = call["told"]
	var ids: Array = chosen(sim)
	told.erase(WHOLE)
	for key: String in told.keys():
		if key.begins_with(HUNG):
			told.erase(key)
	ZebCall._take_time(sim, "stairs")
	var slips: Array = compiled(sim, ids)
	var ran: Dictionary = {"said": [], "tried": false, "works": false, "went_back": false, "minutes": 0}
	if not slips.is_empty():
		ran = SlipRunner.run(sim, Zeb.WHO, str(call["id"]), slips, ZebHands.do_slip)
	call["minutes"] = int(call["minutes"]) + int(ran["minutes"])
	call["tries"] = int(call["tries"]) + 1
	if bool(ran["went_back"]):
		wake_all(sim)
	call["paper"] = ZebCall.DRAWN if is_untouched(sim) else ZebCall.BUILT
	told[RAN] = " ".join(PackedStringArray(_what_happened(sim, ids, ran)))
	# He is up again, and calls. When it is too late for that he does it the next working day.
	call["state"] = Zeb.WAITS
	call["asks"] = {}
	sim.remove_person(Zeb.WHO)
	var today: bool = sim.firm.clock < GameDate.minutes_of(str(Zeb.value("rings_until")))
	zeb.ring_day = sim.firm.day if today else GameDate.add_working_days(sim.firm.day, 1)
	told[RAN_DAY] = str(zeb.ring_day)
	return str(ZebCall.about(sim)["goes_down" if today else "goes_down_late"]).format({"day": str(GameDate.of(zeb.ring_day)["weekday_name"]).to_lower()})


## The keys in "ran" for what he tells, in the order it happened.
static func _what_happened(sim: NetworkSim, ids: Array, ran: Dictionary) -> Array:
	var how: Dictionary = {}
	for one: Dictionary in ran["said"]:
		if not how.has(one["id"]):
			how[one["id"]] = one["how"]
	var out: Array = ["up"]
	var skipped: bool = false
	var has_tried: bool = false
	for at: int in ids.size():
		var id: String = ids[at]
		var before: Array = ids.slice(0, at)
		if id == BACK:
			if not has_tried and not skipped:
				out.append("back_no_try")
			continue
		if str(how.get(id, "")) == SlipRunner.NOT_REACHED:
			skipped = true
			continue
		match id:
			"old_out":
				out.append("old_out_after" if before.has("new_in") else "old_out")
			"new_in":
				out.append("new_in" if before.has("old_out") else "new_in_beside")
			TRY:
				has_tried = true
				var good: bool = str(how[id]) == SlipRunner.WORKS
				out.append("try_yes" if good else "try_no")
				if ids.slice(at).has(BACK):
					out.append("back_unused" if good else ("back_done" if bool(ran["went_back"]) else "back_nothing"))
			_:
				out.append(id)
	if skipped:
		out.append("rest")
	var card: bool = ZebCall._works_now(sim).has("card")
	if int(sim.firm.zeb.call["paper"]) == ZebCall.DRAWN:
		out.append("again" if bool(ran["went_back"]) else "unchanged")
	elif is_old_in_use(sim) and card:
		out.append("still_old")
	elif card and not bool(ran["tried"]):
		out.append("lucky")
	elif not card:
		if not bool(ran["tried"]):
			out.append("found_out")
		out.append("only_cash")
	return out


## Every line is on the paper, and each stands after what it needs: the new box when the old one is out, the restarts when the new one is in, and the try
## when the card machine has asked again. The way back belongs to the try, so it stands after it.
static func is_whole(sim: NetworkSim, ids: Array) -> bool:
	if not _ids(sim).all(func(id: String) -> bool: return ids.has(id)):
		return false
	return [["old_out", "new_in"], ["new_in", "card_on"], ["new_in", "pcs_on"], ["card_on", TRY], [TRY, BACK]].all(func(pair: Array) -> bool: return ids.find(pair[0]) < ids.find(pair[1]))


# ---------------------------------------------------------------------------
# He calls again

## What he says when he is back on the phone: how it went, line by line, and then what works and what does not.
static func tell(sim: NetworkSim) -> void:
	var call: Dictionary = sim.firm.zeb.call
	var told: Dictionary = call["told"]
	var words: Dictionary = ZebCall.about(sim)
	var overnight: bool = true
	var has_asked: bool = false
	if told.has(RAN):
		var ran: PackedStringArray = str(told[RAN]).split(" ", false)
		has_asked = ran.has("again") or ran.has("unchanged")
		for key: String in ran:
			ZebCall._say(sim, ZebCall.HIM, str(words["ran"][key]))
		overnight = int(str(told[RAN_DAY])) != sim.firm.day
		if ZebCall.works(sim) and is_whole(sim, chosen(sim)):
			told[WHOLE] = ""
		told.erase(RAN)
		told.erase(RAN_DAY)
	else:
		ZebCall._say(sim, ZebCall.HIM, str(ZebCall._words("home", "again")).format({"place": words["place"]}))
	ZebCall._all_known(sim)
	for thing: String in _hosts(sim):
		if told.has("address:" + thing):
			ZebCall._mark_address(sim, str(call["id"]), told, thing)
	for key: String in told.keys():
		if key.begins_with("tried:"):
			told[key] = "yes" if bool(ZebCall.reach(sim, str(call["id"]), key.trim_prefix("tried:").get_slice(">", 0), key.get_slice(">", 1))["ok"]) else "no"
	call["ok"] = ZebCall._works_now(sim)
	if is_untouched(sim):
		# After a night nothing may be left of what was wrong, and then it is written anew.
		call["paper"] = ZebCall.DRAWN
	if int(call["paper"]) == ZebCall.DRAWN:
		if not has_asked:
			ZebCall._say(sim, ZebCall.HIM, str(words["ran"]["write"]))
		return
	if overnight:
		ZebCall._say(sim, ZebCall.HIM, str(words["ran"]["overnight"]))
	if ZebCall.works(sim):
		for line: String in ZebCall._works_lines(sim):
			ZebCall._say(sim, ZebCall.HIM, line)
		return
	for need: String in words["needs"]:
		if not (call["ok"] as Array).has(need):
			ZebCall._say(sim, ZebCall.HIM, str(words["needs"][need]["off"]))
	if _all_work(sim):
		ZebCall._say(sim, ZebCall.HIM, str(words["not_changed"]))
	ZebCall._say(sim, ZebCall.HIM, str(words["ran"]["mend"]))


## After something he was told to do on the phone: when all of it is as it was before, he can go down with a new paper.
static func look_back(sim: NetworkSim) -> void:
	if has(sim) and ZebCall.is_open(sim) and int(sim.firm.zeb.call["paper"]) == ZebCall.BUILT and is_untouched(sim):
		sim.firm.zeb.call["paper"] = ZebCall.DRAWN
		ZebCall._say(sim, ZebCall.HIM, str(ZebCall.about(sim)["ran"]["write"]))


## Where the player stands, for Jocke. The same shape as ZebCall.hint() gives.
static func hint(sim: NetworkSim, out: Dictionary) -> Dictionary:
	var id: String = str(sim.firm.zeb.call["id"])
	var told: Dictionary = sim.firm.zeb.call["told"]
	if can_write(sim):
		if told.has(CHOSEN):
			var ids: Array = chosen(sim)
			if not ids.has("old_out") or not ids.has("new_in") or ids.find("old_out") > ids.find("new_in"):
				return out.merged({"key": "order"}, true)
			if ids.has(TRY) and (not ids.has("card_on") or ids.find("card_on") > ids.find(TRY) or ids.find("card_on") < ids.find("new_in")):
				return out.merged({"key": "asks_again"}, true)
			return out.merged({"key": "order"}, true)
		out["skip"] = 1 if told.has("customer:need") else 0
		return out
	for thing: String in _hosts(sim):
		if sim.peer_of(str(ZebCall.ends(sim, id, thing)[0])) == "":
			return out.merged({"key": "loose", "thing": ZebCall.called(sim, id, {}, thing)}, true)
	# The machines can all hang on the new box while the cable from the street hangs loose.
	var street: String = str(sim.site_info(id)["line"]["box"])
	if sim.peer_of(str(ZebCall.ends(sim, id, street)[0])) == "":
		return out.merged({"key": "loose", "thing": ZebCall.called(sim, id, {}, street)}, true)
	if sim.is_present(new_box(sim)) and is_old_in_use(sim):
		return out.merged({"key": "both"}, true)
	for thing: String in _hosts(sim):
		if told.has(KEEPS + thing):
			return out.merged({"key": "keeps", "thing": ZebCall.called(sim, id, {}, thing)}, true)
		if not _dev(sim, thing).auto and not ZebCall._works_now(sim).has(str(_need_of(sim, thing))):
			return out.merged({"key": "typed", "thing": ZebCall.called(sim, id, {}, thing)}, true)
	return out


static func _need_of(sim: NetworkSim, thing: String) -> String:
	for one: Dictionary in sim.site_info(str(sim.firm.zeb.call["id"]))["needs"]:
		if str(one["from"]) == ZebCall.device_of(str(sim.firm.zeb.call["id"]), thing):
			return str(one["id"])
	return ""
