class_name ZebAlone
extends RefCounted
## What Zeb did alone at Gun-Britt's in September, and what came of it: a printer with a typed address in the middle of what the router lends, what he
## has to write down from now on, and the evening his mother calls.
##
## The place is "alone" in data/zeb_sites.json, and it carries on from "sewing". The call itself is like the others, in ZebCall and ZebHands. They ask
## here for what is only so in this one. What the player has decided is kept in Zeb.notes and Zeb.mum.

const ID := "alone"
const HAS_CALLED := "zeb_mum_called"   ## among what has been seen: she has been on the phone, and nobody answered
const BEFORE := "sewing"
const BOX := "a_box"
const SWITCH := "a_s8"
const PRINTER := "a_print"
const HELP := "a_temp"
const SHOP := "shop"

## What he can be told to write down, and how many of them.
const NOTES: PackedStringArray = ["cables", "typed", "outside", "done"]
const PICKS := 2

const WAITS := "waits"
const RINGS := "rings"
const DONE := "done"
const TWO_DAYS := "two_days"
const AS_NOW := "as_now"
const CHOICES: PackedStringArray = ["two_days", "as_now"]

## Whether any of this comes: "open_zeb_c" in data/site_work.json. A test can say otherwise, as with Zeb.forced.
static var forced: int = -1


static func is_open() -> bool:
	return Zeb.is_open() and Zeb.is_autumn_open() and ZebDays.is_open() \
			and (forced == 1 if forced != -1 else bool(OutWork.read_file(OutWork.PATH).get("open_zeb_c", false)))


static func _facts() -> Dictionary:
	return OutWork.read_file(Zeb.SITES_PATH)[ID]


## The call that is not finished is this one. It is so in a save from when this was open too, and that one can always be finished.
static func is_here(sim: NetworkSim) -> bool:
	return str(sim.firm.zeb.call.get("id", "")) == ID


static func _done(firm: Firm, id: String) -> Dictionary:
	for one: Dictionary in firm.zeb.done:
		if str(one["id"]) == id:
			return one
	return {}


# ---------------------------------------------------------------------------
# The place

static func _net(sim: NetworkSim) -> RouterNet:
	return sim.dev(BOX).nets[0]


static func _at(net: RouterNet, number: int) -> int:
	return Ip.network_of(net.ip, net.mask) + number


## What has come since the summer, on top of what ZebCall._carry_on() has put there: the router lends more addresses than before, the printer has one of
## them typed in, and the laptop of the Christmas help has been lent the very same. The call has begun, so that it is known what stands where.
static func setup_site(sim: NetworkSim) -> void:
	var told: Dictionary = sim.firm.zeb.call["told"]
	for box: String in [BOX, SWITCH]:
		if sim.is_present(box):
			told["stands:" + box] = ZebCall.stood_before(sim, ID, box)
	var facts: Dictionary = _facts()["lends"]
	var router: NetworkSim.SimDevice = sim.dev(BOX)
	var net: RouterNet = _net(sim)
	net.dhcp_on = true
	net.dhcp_first = _at(net, int(facts["first"]))
	net.dhcp_last = _at(net, int(facts["last"]))
	if router.wan_mode != "auto":
		IspLines._release(router)
		router.wan_mode = "auto"
	for thing: String in ["a_till", "a_card", "a_rose", "a_back"]:
		# Somebody may have typed one in while it was built in the summer, high up where the printer has its own now. They all ask by themselves since then.
		sim.dev(thing).auto = true
	sim._settle()
	var holes: Array = _free_in(sim, true)
	if holes.size() < 2 and _can_move_switch(sim):
		_put_switch(sim)
		holes = _free_in(sim, true)
	if holes.size() < 2:
		holes = _free_in(sim, false)
	if sim.is_present(SWITCH):
		told["carried:" + SWITCH] = ""  # it is hers, and paid for
	net.leases = {}
	net.renewed = {}
	net.leases[HELP] = _at(net, int(facts["help"]))
	sim._join(str(holes[0]), PRINTER + "/eth0")
	sim._join(str(holes[1]), HELP + "/eth0")
	sim._settle()


## Whether this hole is on the same network as the till, which has the internet.
static func _is_inside(sim: NetworkSim, port_id: String) -> bool:
	return ZebCall.makes_a_ring(sim, port_id, sim.peer_of("a_till/eth0"))


## The free holes for the inside in the first box with two of them, the switch before the router. With `in_shop` only in one that stands there.
static func _free_in(sim: NetworkSim, in_shop: bool) -> Array:
	var told: Dictionary = sim.firm.zeb.call["told"]
	for box: String in [SWITCH, BOX]:
		if not sim.is_present(box) or (in_shop and str(told.get("stands:" + box, "")) != SHOP):
			continue
		var free: Array = Array(sim.dev(box).port_order).filter(func(port: String) -> bool: return port != NetworkSim.WAN) \
				.map(func(port: String) -> String: return box + "/" + port).filter(func(port_id: String) -> bool: return sim.peer_of(port_id) == "" and _is_inside(sim, port_id))
		if free.size() >= 2:
			return free
	return []


static func _peers(sim: NetworkSim, box: String) -> Array:
	return Array(sim.dev(box).port_order).map(func(port: String) -> String: return sim.peer_of(box + "/" + port)).filter(func(peer: String) -> bool: return peer != "")


## It is in his bag, or it only joins two cables where it is.
static func _can_move_switch(sim: NetworkSim) -> bool:
	return not sim.is_present(SWITCH) or _peers(sim, SWITCH).size() <= 2


## There was no free hole in the shop, so he put a small switch on the cable to the till.
static func _put_switch(sim: NetworkSim) -> void:
	if sim.is_present(SWITCH):
		var its: Array = _peers(sim, SWITCH)
		for peer: String in its:
			sim.disconnect_cable(sim.port_at(peer).cable_id)
		if its.size() == 2:
			sim._join(str(its[0]), str(its[1]))
	else:
		sim._factory(sim.dev(SWITCH))
		sim.dev(SWITCH).present = true
	var till: String = "a_till/eth0"
	var fed_by: String = sim.peer_of(till)
	sim.disconnect_cable(sim.port_at(till).cable_id)
	sim._join(fed_by, SWITCH + "/1")
	sim._join(SWITCH + "/2", till)
	sim.firm.zeb.call["told"]["stands:" + SWITCH] = SHOP
	sim._settle()


# ---------------------------------------------------------------------------
# Whether it is done

## The first thing there with a typed address that the router can lend to somebody else, or "".
static func _in_the_way(sim: NetworkSim) -> String:
	for box: String in sim._device_order:
		var router: NetworkSim.SimDevice = sim.dev(box)
		if router.site != ID or router.kind != "nat_router" or not router.present:
			continue
		for net: RouterNet in router.nets:
			if not net.dhcp_on:
				continue
			for thing: String in sim._device_order:
				var device: NetworkSim.SimDevice = sim.dev(thing)
				if device.site != ID or not device.present or device.auto or not device.kind in NetworkSim.HOST_KINDS:
					continue
				var ip: int = (device.ports[device.port_order[0]] as NetworkSim.SimPort).ip
				if ip >= net.dhcp_first and ip <= net.dhcp_last:
					return thing
	return ""


## It will not happen again when the next computer comes: no typed address is among those that are lent.
static func is_safe(sim: NetworkSim) -> bool:
	return _in_the_way(sim) == ""


## Everybody gets where they should, and it will last.
static func network_works(sim: NetworkSim) -> bool:
	return is_here(sim) and bool(sim.how_site(ID)["mended"]) and is_safe(sim)


## All that is left is to say what he should write down.
static func needs_notes(sim: NetworkSim) -> bool:
	return is_open() and network_works(sim) and sim.firm.zeb.notes.size() != PICKS


## For ZebCall.works(), about what is more than the needs of the place.
static func is_settled(sim: NetworkSim) -> bool:
	return is_safe(sim) and (sim.firm.zeb.notes.size() == PICKS or not is_open())


## What is left when everybody gets where they should, in his words, or "".
static func still(sim: NetworkSim) -> String:
	var thing: String = _in_the_way(sim)
	if thing != "":
		var values: Dictionary = _range_values(_net(sim))
		values.merge({"thing": ZebCall.called(sim, ID, {}, thing), "ip": Ip.to_text(ZebCall.address(sim, ID, thing)), "router": ZebCall.called(sim, ID, {}, BOX)})
		return ZebCall._pick(sim, ZebCall._words("did", "still_in_pool")).format(values)
	return str(ZebCall.about(sim).get("notes_ask", "")) if needs_notes(sim) else ""


# ---------------------------------------------------------------------------
# What can be asked and said there, and nowhere else

static func _is_router(sim: NetworkSim, thing: String) -> bool:
	return is_here(sim) and ZebCall.things(ID).has(thing) and str(ZebCall.things(ID)[thing]["look"]) == "router"


static func can_ask_lends(sim: NetworkSim, thing: String) -> bool:
	return _is_router(sim, thing) and _net(sim).dhcp_on


static func can_shrink(sim: NetworkSim, thing: String) -> bool:
	return can_ask_lends(sim, thing)


static func _range_values(net: RouterNet) -> Dictionary:
	return {"first": Ip.to_text(net.dhcp_first), "last": Ip.to_text(net.dhcp_last)}


## He has seen on its page what it lends. That is on the drawing from then on.
static func note_lends(sim: NetworkSim, thing: String) -> void:
	sim.firm.zeb.call["told"]["lends:" + thing] = "{first} to {last}".format(_range_values(_net(sim)))


static func lends_text(sim: NetworkSim, thing: String) -> String:
	note_lends(sim, thing)
	return ZebCall._pick(sim, ZebCall._words("answers", "lends")).format(_range_values(_net(sim)).merged({"about": ZebCall.called(sim, ID, {}, thing), "thing": ZebCall.called(sim, ID, {}, thing)}))


## For the drawing.
static func lends_entry(told: Dictionary, thing: String) -> Dictionary:
	return {"known": told.has("lends:" + thing), "text": str(told.get("lends:" + thing, ""))}


## Both ways out go by what the router lends, so whoever has not asked for that is guessing.
static func is_blind(sim: NetworkSim) -> bool:
	return not (sim.firm.zeb.call["told"] as Dictionary).has("lends:" + BOX)


## The router lends fewer addresses, all of them below the ones that are typed in.
static func plan_pool(sim: NetworkSim, from: String, out: Dictionary) -> void:
	var net: RouterNet = _net(sim)
	var last: int = _at(net, int(_facts()["lends"]["below"]))
	if net.dhcp_last <= last:
		return ZebCall._nothing(out, "as_it_is", {})
	out["did"] = "pool_below"
	out["time"] = "stop_lending"
	out["range"] = {"first": Ip.to_text(net.dhcp_first), "last": Ip.to_text(last)}
	out["values"] = (out["range"] as Dictionary).merged({"from": ZebCall.called(sim, ID, {}, from), "router": ZebCall.called(sim, ID, {}, from)})
	for holder: String in net.leases:
		var need: String = ZebCall._need_at(sim, holder) if int(net.leases[holder]) > last else ""
		if need != "" and str(out["asks"]) == "":
			out["asks"] = str(ZebCall._words("asks", "works_now")).format({"need": ZebCall.about(sim)["needs"][need]["name"]})


## `from` gets the lowest number nobody has, from the first one that is typed in here and up, and never one that the router lends.
static func plan_outside(sim: NetworkSim, from: String, out: Dictionary) -> void:
	var net: RouterNet = _net(sim)
	var device: NetworkSim.SimDevice = sim.dev(ZebCall.device_of(ID, from))
	var own: NetworkSim.SimPort = device.ports[device.port_order[0]] as NetworkSim.SimPort
	if not device.auto and net.holds(own.ip) and not _is_lent(net, own.ip) and device.gateway == net.ip:
		return ZebCall._nothing(out, "like_same", {"ip": Ip.to_text(own.ip)})
	var ip: int = _at(net, int(_facts()["lends"]["typed_from"]))
	while _is_lent(net, ip) or ip == net.ip or _has_somebody(sim, ip):
		ip += 1
	var names: int = device.dns if device.dns >= 0 else sim.name_server_of(sim.dev(BOX))
	out["typed"] = {"ip": Ip.to_text(ip), "mask": Ip.to_text(net.mask), "gateway": Ip.to_text(net.ip), "dns": Ip.to_text(names)}
	out["did"] = "address_outside"
	out["time"] = "give_address"
	out["values"] = _range_values(net).merged({"ip": Ip.to_text(ip), "from": ZebCall.called(sim, ID, {}, from), "thing": ZebCall.called(sim, ID, {}, from), "router": ZebCall.called(sim, ID, {}, BOX)})


static func _is_lent(net: RouterNet, ip: int) -> bool:
	return net.dhcp_on and ip >= net.dhcp_first and ip <= net.dhcp_last


static func _has_somebody(sim: NetworkSim, ip: int) -> bool:
	return Array(sim._device_order).any(func(id: String) -> bool: return sim.site_of(id) == ID and sim.dev(id).ports.values().any(func(port: NetworkSim.SimPort) -> bool: return port.ip == ip))


## Where the player stands, for ZebCall.hint(): "in_pool" when it works and will not last, "notes" when only the paper is left.
static func hint(sim: NetworkSim, out: Dictionary) -> Dictionary:
	var told: Dictionary = sim.firm.zeb.call["told"]
	if told.has("lends:" + BOX):
		out["skip"] = 2
	elif told.has("address:" + PRINTER) and told.has("address:" + HELP):
		out["skip"] = 1
	if needs_notes(sim):
		out["key"] = "notes"
	elif bool(sim.how_site(ID)["mended"]) and not is_safe(sim):
		out["key"] = "in_pool"
		out["thing"] = ZebCall.called(sim, ID, {}, _in_the_way(sim))
	return out


# ---------------------------------------------------------------------------
# The folder

## The job he did alone in between, for the folder: {"date", "text"}, or {}. It is worked out from the day the shop was done, so a game from before
## anybody spoke of it has it too. Nothing of it before the day itself.
static func september_job(firm: Firm) -> Dictionary:
	var summer: Dictionary = _done(firm, BEFORE)
	if not is_open() or summer.is_empty():
		return {}
	var facts: Dictionary = _facts()["september"]
	# Everybody speaks of September, so it was in September however late the shop was done.
	var day: int = clampi(int(summer["day"]) + int(facts["after"]), Zeb.day_named(str(facts["from"])), Zeb.day_named(str(facts["to"])))
	day = GameDate.working_day_from(day)
	if day > firm.day:
		return {}
	return {"date": str(GameDate.of(day)["text"]), "text": str(facts["text"])}


## The drawing of the shop as it was when he left it in the summer: as ZebCall.drawing(), with "date" and "september_job". {} in every other call.
static func folder_drawing(sim: NetworkSim) -> Dictionary:
	var summer: Dictionary = _done(sim.firm, BEFORE)
	if not is_here(sim) or summer.is_empty():
		return {}
	return ZebCall.finished_drawing(sim, BEFORE, summer["told"]).merged({"date": str(GameDate.of(int(summer["day"]))["text"]), "september_job": september_job(sim.firm)})


# ---------------------------------------------------------------------------
# What he writes down

## The words can stand as a list of {"id", "text"} or under their ids.
static func _listed(words: Variant) -> Array:
	if words is Array:
		return words
	return (words as Dictionary).keys().map(func(id: String) -> Dictionary: return (words[id] as Dictionary).merged({"id": id}) if words[id] is Dictionary else {"id": id, "text": words[id]})


static func notes_choices() -> Array:
	return _listed(Zeb.file()["write_down"]).map(func(one: Dictionary) -> Dictionary: return {"id": one["id"], "text": one["text"]})


static func check_notes(sim: NetworkSim, picks: Array) -> Dictionary:
	if not is_open():
		return Care.not_yet(sim)
	if not is_here(sim) or not ZebCall.is_open(sim):
		return NetCommand.refuse("NO_CALL", sim.error_text("ZEB_NO_CALL"))
	if not needs_notes(sim):
		return NetCommand.refuse("NOT_NOW", sim.error_text("ZEB_NOTES_NOT_NOW"))
	if picks.is_empty() or not are_notes(picks):
		return NetCommand.refuse("BAD_VALUE", sim.error_text("ZEB_NOTES_TWO"), "picks")
	return NetCommand.accept()


## None, or two different ones.
static func are_notes(picks: Variant) -> bool:
	return picks is Array and (picks as Array).size() in [0, PICKS] and (picks as Array).all(func(one: Variant) -> bool: return one is String and NOTES.has(one) and (picks as Array).count(one) == 1)


static func pick_notes(sim: NetworkSim, picks: Array) -> Dictionary:
	sim.firm.zeb.notes = picks.duplicate()
	for one: Dictionary in notes_choices():
		if picks.has(one["id"]):
			ZebCall._say(sim, ZebCall.YOU, str(one["text"]))
	var said: Array = [str(ZebCall.about(sim).get("noted", "")), str(ZebCall.about(sim)["ends_it"])].filter(func(line: String) -> bool: return line != "")
	for line: String in said:
		ZebCall._say(sim, ZebCall.HIM, line)
	return ZebCall._after(sim, "\n".join(PackedStringArray(said))).merged({"notes": picks.duplicate()})


# ---------------------------------------------------------------------------
# His mother

static func _test_day() -> int:
	return Zeb.day_named(str((Zeb.value("exams") as Array)[0]))


## Whether what somebody has in Zeb.mum can be used.
static func is_mum(mum: Dictionary) -> bool:
	if mum.is_empty():
		return true
	if not Care._same_shape(mum, _blank(0)) or not str(mum["state"]) in [WAITS, RINGS, DONE] or int(mum["day"]) < 0:
		return false
	return CHOICES.has(str(mum["choice"])) if str(mum["state"]) == DONE else str(mum["choice"]) == ""


static func _blank(day: int) -> Dictionary:
	return {"state": WAITS, "day": day, "choice": "", "until": -1, "test_day": -1, "passed": false}


## She calls on this day. What she asks about is the weeks before his test, so once that day has come she does not.
static func _comes_on(zeb: Zeb, day: int) -> void:
	zeb.mum = _blank(day) if day < _test_day() else {}


## He is done at the shop. He sat up late, and she hears of it on the next working day.
static func plan_mum(firm: Firm) -> void:
	var here: Dictionary = _done(firm, ID)
	if is_open() and firm.zeb.stage == Zeb.WORKS and firm.zeb.mum.is_empty() and not here.is_empty():
		_comes_on(firm.zeb, maxi(GameDate.add_working_days(int(here["day"]), 1), GameDate.working_day_from(firm.day)))


## The evening the clinic opens after that night waits for nobody, and nobody else calls then.
static func _is_monday(firm: Firm) -> bool:
	return Care.next_stage(firm) == Care.MONDAY and Care.is_day_for(firm, Care.MONDAY)


## Asked every day before Zeb's own calls. Returns the event when she calls.
static func new_day(sim: NetworkSim) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var firm: Firm = sim.firm
	if not is_open():
		return out
	plan_mum(firm)
	var mum: Dictionary = firm.zeb.mum
	if mum.is_empty():
		return out
	if str(mum["choice"]) == AS_NOW and firm.day > int(mum["test_day"]):
		mum["passed"] = true
	if str(mum["state"]) != WAITS or firm.day < int(mum["day"]):
		return out
	if Zeb.is_held_back(sim) or _is_monday(firm) or not GameDate.is_working_day(firm.day):
		_comes_on(firm.zeb, GameDate.add_working_days(firm.day, 1))
		return out
	if firm.day >= _test_day():
		firm.zeb.mum = {}
		return out
	if firm.day < _latest(firm) and (FullDays.has_company(firm, mini(_test_day(), _latest(firm) + 1)) or Zeb.is_due(sim) or Care.next_stage(firm) != "" and Care.is_day_for(firm, Care.next_stage(firm))):
		return out  # she calls when something else has been done that day: see FullDays
	return ring(firm)


## She does not wait for company for ever, whatever the player leaves undone. When nobody has answered her she calls again on the day the calendar says.
static func _latest(firm: Firm) -> int:
	var here: Dictionary = _done(firm, ID)
	return firm.day if firm.has_seen(HAS_CALLED) or here.is_empty() else GameDate.add_working_days(int(here["day"]), 1) + FullDays.value("small_waits")


## She has had time to hear of it, and it is before his test.
static func is_due(sim: NetworkSim) -> bool:
	var mum: Dictionary = sim.firm.zeb.mum
	return is_open() and str(mum.get("state", "")) == WAITS and sim.firm.day >= int(mum["day"]) and sim.firm.day < _test_day() and not Zeb.is_held_back(sim)


static func ring(firm: Firm) -> Array[Dictionary]:
	firm.zeb.mum["state"] = RINGS
	firm.zeb.mum["day"] = firm.day
	return [{"type": "zeb_mum", "day": firm.day, "needs_player": true}]


## Nobody answered her, so she calls again.
static func night(firm: Firm) -> void:
	if is_calling(firm):
		firm.note_seen(HAS_CALLED)
		_comes_on(firm.zeb, GameDate.add_working_days(firm.day, 1))


static func is_calling(firm: Firm) -> bool:
	return str(firm.zeb.mum.get("state", "")) == RINGS


## She is on the phone this evening, so nothing else begins.
static func mum_takes_evening(firm: Firm) -> bool:
	return is_open() and is_calling(firm)


## The next evening that is hers, or -1. While she is on the phone it is the one after this, for whoever does not answer.
static func mum_day(firm: Firm) -> int:
	if not is_open():
		return -1
	if is_calling(firm):
		return GameDate.add_working_days(firm.day, 1)
	return int(firm.zeb.mum["day"]) if str(firm.zeb.mum.get("state", "")) == WAITS else -1


## For Zeb.waiting(). Nobody knows that she calls before she has done it.
static func waiting(firm: Firm) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if mum_day(firm) < 0:
		return out
	var words: Dictionary = Zeb.file()["calendar"]
	if is_calling(firm):
		out.append({"day": mum_day(firm), "text": words["mum_again"], "told": true, "unforeseen": true})
	elif not (firm.care.is_on() and not firm.care.is_done(firm.care.stage)):
		out.append({"day": mum_day(firm), "text": words["customer"]})
		if firm.day < _latest(firm) and FullDays.has_company(firm, mini(_test_day(), _latest(firm) + 1)):
			out[-1]["then"] = -1
	return out


static func check_mum(sim: NetworkSim, choice: String) -> Dictionary:
	if not is_open():
		return Care.not_yet(sim)
	if not is_calling(sim.firm):
		return NetCommand.refuse("NOT_RINGING", sim.error_text("ZEB_NOT_RINGING"))
	if not CHOICES.has(choice):
		return NetCommand.refuse("BAD_VALUE", sim.error_text("ZEB_MUM_CHOICE"), "choice")
	return NetCommand.accept()


static func answer_mum(sim: NetworkSim, choice: String) -> Dictionary:
	var mum: Dictionary = sim.firm.zeb.mum
	mum["state"] = DONE
	mum["choice"] = choice
	mum["day"] = sim.firm.day
	if choice == TWO_DAYS:
		mum["until"] = Zeb.day_named(str(Zeb.value("mum_until")))
		CareErrand.plan_again(sim)
	else:
		mum["test_day"] = _test_day()
	return {"choice": choice, "text": "\n".join(PackedStringArray(_reply(choice)))}


## What she says to the answer.
static func _reply(choice: String) -> Array:
	for one: Dictionary in _listed(Zeb.file()["mum"]["choices"]):
		if str(one["id"]) == choice:
			var answer: Variant = one.get("answer", [])
			return answer if answer is Array else [answer]
	return []


static func _has_two_days(zeb: Zeb) -> bool:
	return is_open() and str(zeb.mum.get("choice", "")) == TWO_DAYS


## He works two afternoons a week on this day, as was agreed with her.
static func is_two_days_active(firm: Firm, day: int) -> bool:
	return _has_two_days(firm.zeb) and day >= int(firm.zeb.mum["day"]) and day <= int(firm.zeb.mum["until"])


## Whether this is one of the days he does not come for that reason. In the holidays there is no school to be tired in.
static func keeps_him_home(firm: Firm, day: int) -> bool:
	return is_two_days_active(firm, day) and not ZebDays.is_whole_day(day) \
			and not (Zeb.value("mum_weekdays") as Array).any(func(weekday: Variant) -> bool: return int(weekday) == GameDate.weekday_of(day))


## Whether the month that is added up on this day had any of those weeks in it.
static func has_fewer_hours(zeb: Zeb, day: int) -> bool:
	if zeb == null or day < 0 or not _has_two_days(zeb):
		return false
	var date: Dictionary = GameDate.of(day)
	var is_january: bool = int(date["month"]) == 1
	var last_time: int = GameDate.day_of(int(date["year"]) - int(is_january), 12 if is_january else int(date["month"]) - 1, int(date["day"]))
	return int(zeb.mum["day"]) < day and int(zeb.mum["until"]) >= last_time


# ---------------------------------------------------------------------------

## For the state: Zeb.mum with who she is, what she says and what can be answered. {} while nothing of this is open.
static func mum_snapshot(firm: Firm) -> Dictionary:
	if not is_open() or firm.zeb.mum.is_empty():
		return {}
	var out: Dictionary = firm.zeb.mum.duplicate()
	var words: Dictionary = Zeb.file()["mum"]
	var is_on: bool = is_calling(firm)
	out.merge({"who": words["who"] if str(out["state"]) != WAITS else "", "lines": (words["lines"] as Array).duplicate() if is_on else _reply(str(out["choice"])),
			"choices": _listed(words["choices"]).map(func(one: Dictionary) -> Dictionary: return {"id": one["id"], "text": one["text"]}) if is_on else []})
	return out
