class_name ZebSame
extends RefCounted
## "The same numbers": Kent Berg at Bergs Mack has bought the car wash next door, and both houses have a router with the same network inside.
##
## The place is "mack" in data/zeb_sites.json, and its petrol station carries on from "two". The call itself is like the others, in ZebCall and ZebHands.
## They ask here for what is only so in this one.

const ID := "mack"

## The two houses, and who looks for the player in each of them: "eyes" in the call in data/zeb_calls.json.
const PETROL := "petrol"
const WASH := "wash"
const KENT := "kent"
const ZEB := "zeb"

## How it can be built: one network for both houses, or one for each.
const ONE := "one"
const APART := "apart"

const ROUTER := "mk_r"           ## at the petrol station
const WASH_ROUTER := "mk_wash_r"
const DESK := "mk_kent"          ## Kent's computer
const PUMP := "mk_pump"
const TILL := "mk_till"
const SWITCH := "mk_s8"
const YARD := "mk_yard/p1"       ## where the cable under the yard comes up at the petrol station
const NEED := "sales"            ## Kent opens the till

## What stands on a page or a screen. Kent does not go near those, so Zeb walks over the yard for them.
const PAGES: PackedStringArray = ["address", "lends", "new_numbers", "open_for", "stop_lending", "lend"]

## How far ahead a day is looked for.
const AHEAD := 60

## Whether any of this comes: "open_zeb_d" in data/site_work.json. A test can say otherwise, as with Zeb.forced.
static var forced: int = -1


static func is_open() -> bool:
	return Zeb.is_open() and Zeb.is_autumn_open() \
			and (forced == 1 if forced != -1 else bool(OutWork.read_file(OutWork.PATH).get("open_zeb_d", false)))


## The call that is not finished is this one. It is so in a save from when this was open too, and that one can always be finished.
static func is_here(sim: NetworkSim) -> bool:
	return str(sim.firm.zeb.call.get("id", "")) == ID


## Who looks in this house: Kent, who is asked on the phone, or Zeb, who stands there.
static func eyes(house: String) -> String:
	var its: Dictionary = (OutWork.read_file(Zeb.CALLS_PATH)["calls"] as Dictionary).get(ID, {})
	return str((its.get("eyes", {}) as Dictionary).get(house, ZEB))


static func _facts() -> Dictionary:
	return OutWork.read_file(Zeb.SITES_PATH)[ID]


# ---------------------------------------------------------------------------
# When it comes

## The first day from this one on that he can go there, or -1 while nobody can know. It is never before its date in data/zeb_calls.json. While the clinic's
## night and the Monday after it have not been, it waits for them: with a day of its own in between it would push the night a week ahead.
static func fitting_day(firm: Firm, from: int) -> int:
	var first: int = maxi(from, Zeb.day_named(str(Zeb.info(ID)["not_before"])))
	if firm.care.is_on() and Care.is_c2_open():
		if not firm.care.is_done(Care.MONDAY):
			return -1
		first = maxi(first, GameDate.add_working_days(int(firm.care.done[Care.MONDAY]), int(_facts()["after_monday"])))
	for day: int in range(first, first + AHEAD):
		if ZebDays.arrives(firm, day) >= 0:
			return day
	return GameDate.working_day_from(first)


# ---------------------------------------------------------------------------
# The place

## What has come since the summer, on top of what ZebCall._carry_on() has put there: the cable under the yard goes in the first free hole of Kent's router.
## Everything at the petrol station asks by itself, and both routers ask for the address on their internet side.
static func setup_site(sim: NetworkSim) -> void:
	for thing: String in [DESK, PUMP]:
		sim.dev(thing).auto = true
	for box: String in [ROUTER, WASH_ROUTER]:
		var router: NetworkSim.SimDevice = sim.dev(box)
		IspLines._release(router)
		router.wan_mode = "auto"
		router.nets[0].dhcp_on = true
	for port: String in sim.dev(ROUTER).port_order:
		if port != NetworkSim.WAN and sim.peer_of(ROUTER + "/" + port) == "":
			sim._join(ROUTER + "/" + port, YARD)
			break
	sim._settle()


static func _is_there(sim: NetworkSim, thing: String) -> bool:
	return sim.is_present(ZebCall.device_of(ID, thing)) and not ZebCall.is_gone(sim.firm.zeb.call.get("told", {}), thing)


static func _is_router(thing: String) -> bool:
	return ZebCall.things(ID).has(thing) and str(ZebCall.things(ID)[thing]["look"]) == "router"


## The routers that have not been taken away.
static func _routers(sim: NetworkSim) -> Array:
	return ZebCall.things(ID).keys().filter(func(thing: String) -> bool: return _is_router(thing) and _is_there(sim, thing))


static func _net(sim: NetworkSim, router: String) -> RouterNet:
	return sim.dev(router).nets[0]


static func _ip(sim: NetworkSim, host: String) -> int:
	return (sim.dev(host).ports["eth0"] as NetworkSim.SimPort).ip


static func _hosts(sim: NetworkSim) -> Array:
	return ZebCall.things(ID).keys().filter(func(thing: String) -> bool: return sim.is_present(ZebCall.device_of(ID, thing)) and sim.device_kind(ZebCall.device_of(ID, thing)) in NetworkSim.HOST_KINDS)


## Whether these two ends of cables are on the same piece of network.
static func _are_joined(sim: NetworkSim, a: String, b: String) -> bool:
	return a != "" and b != "" and (a == b or ZebCall.makes_a_ring(sim, a, b))


## The machines on the inside of this router, also those behind a switch.
static func _behind(sim: NetworkSim, router: String) -> Array:
	return _hosts(sim).filter(func(host: String) -> bool: return _are_joined(sim, sim.peer_of(host + "/eth0"), router + "/lan1"))


## The router that this machine is on the inside of, first of all one that lends addresses, or "".
static func _router_of(sim: NetworkSim, host: String) -> String:
	var its: Array = _routers(sim).filter(func(router: String) -> bool: return _behind(sim, router).has(host))
	for router: String in its:
		if _net(sim, router).dhcp_on:
			return router
	return str(its[0]) if not its.is_empty() else ""


static func _has_somebody(sim: NetworkSim, ip: int, but: String = "") -> bool:
	return Array(sim._device_order).any(func(id: String) -> bool: return id != but and sim.site_of(id) == ID and sim.is_present(id) and sim.dev(id).ports.values().any(func(port: NetworkSim.SimPort) -> bool: return port.ip == ip))


## How it has been built: ONE, APART, or "" while it does not work. It can be asked when he has gone home as well.
static func way(sim: NetworkSim) -> String:
	if not Sites.is_known(sim, ID) or not bool(sim.how_site(ID)["mended"]):
		return ""
	return ONE if _are_joined(sim, sim.peer_of(DESK + "/eth0"), sim.peer_of(TILL + "/eth0")) else APART


# ---------------------------------------------------------------------------
# Who looks, and how long it takes

static func _house_of(sim: NetworkSim, what: String) -> String:
	var thing: String = what if ZebCall.things(ID).has(what) else (ZebCall.thing_at(ID, what) if what.contains("/") else "")
	return ZebCall.room_now(ID, sim.firm.zeb.call["told"], thing) if thing != "" else ""


## Who has to be at this thing or end for that question or that work.
static func _who(sim: NetworkSim, kind: String, what: String) -> String:
	var house: String = _house_of(sim, what)
	return ZEB if house == "" or kind in PAGES else eyes(house)


## Zeb has to leave the house he is in for it.
static func _walks(sim: NetworkSim, kind: String, what: String) -> bool:
	var house: String = _house_of(sim, what)
	return house != "" and kind in PAGES and eyes(house) != ZEB


## Whether he can look at this by himself before he calls.
static func is_near(sim: NetworkSim, thing: String) -> bool:
	return not is_here(sim) or eyes(_house_of(sim, thing)) == ZEB


## The minutes of something that is only done here.
static func minutes(what: String) -> int:
	return int((_facts()["minutes"] as Dictionary)[what])


## What it takes on top of the work itself: Kent has to be told where to look, and the way over the yard is long.
static func take_more(sim: NetworkSim, kind: String, what: String) -> void:
	if not is_here(sim):
		return
	if _walks(sim, kind, what):
		ZebCall._take_time(sim, "yard")
	elif _who(sim, kind, what) == KENT:
		ZebCall._take_time(sim, "kent")


## Whether anybody can try to get from the one to the other. The same number can be in both houses, so an answer from the other side says nothing. What Kent
## opens the till with is a program, and that shows which one it is.
static func can_try(sim: NetworkSim, from: String, to: String) -> bool:
	return not is_here(sim) or (from == DESK and to == TILL) or _house_of(sim, from) == _house_of(sim, to)


## An answer, with who gives it. Some of what Kent says has his name in it already.
static func voiced(sim: NetworkSim, about: String, what: String, text: String) -> String:
	if text == "" or _who(sim, what, about) != KENT or text.contains("kent"):
		return text
	return str(ZebCall.about(sim)["kent_says"]).format({"text": text})


## What he says after an answer, a line each: `more` is what came along with it, and then what only comes here.
static func adds(sim: NetworkSim, about: String, what: String, more: String) -> String:
	var told: Dictionary = sim.firm.zeb.call["told"]
	var lines: Array = [voiced(sim, about, what, more) if what == "reach" else more]
	if what == "address" and _is_router(about):
		lines.append_array(_page(sim, about))
	if _walks(sim, what, about) and not told.has("walked"):
		told["walked"] = ""
		lines.append(str(ZebCall.about(sim)["walks_back"]))
	if what == "address":
		told[ZebCall._key(about, "address", "")] = ""  # ask() writes what the answer was
		if not proposal(sim).is_empty() and not told.has("proposed"):
			told["proposed"] = ""
			lines.append(str(proposal(sim)["text"]))
	return "\n".join(PackedStringArray(lines.filter(func(line: String) -> bool: return line != "")))


## What else there is on a router's own page: its other side, and whether the other router has the same number.
static func _page(sim: NetworkSim, router: String) -> Array:
	var told: Dictionary = sim.firm.zeb.call["told"]
	var out: Array = []
	var outer: int = sim.port_address(router + "/" + NetworkSim.WAN)
	if outer >= 0:
		out.append(str(ZebCall._words("answers", "address_outer")).format({"ip": Ip.to_text(outer)}))
	elif not sim.same_on_both_sides(sim.dev(router)).is_empty():
		out.append(str(ZebCall._words("answers", "same_on_wan")))
	for other: String in _routers(sim):
		if other != router and told.has(ZebCall._key(other, "address", "")) and _net(sim, other).ip == _net(sim, router).ip:
			out.append(str(ZebCall._words("answers", "same_twice")).format({"ip": Ip.to_text(_net(sim, router).ip)}))
	return out


# ---------------------------------------------------------------------------
# What he thinks himself

## When he has read both routers and the till he sees which house is the easier one to change: the one where nobody has typed anything in.
## {"kind", "from", "to", "text"}, or {}.
static func proposal(sim: NetworkSim) -> Dictionary:
	if not is_here(sim):
		return {}
	var told: Dictionary = sim.firm.zeb.call["told"]
	if not [ROUTER, WASH_ROUTER, TILL].all(func(thing: String) -> bool: return _is_there(sim, thing) and told.has("address:" + thing)) \
			or not [ROUTER, WASH_ROUTER].all(func(thing: String) -> bool: return told.has(ZebCall._key(thing, "address", ""))):
		return {}
	var here: RouterNet = _net(sim, ROUTER)
	var there: RouterNet = _net(sim, WASH_ROUTER)
	if not Ip.overlaps(here.ip, here.mask, there.ip, there.mask) or not there.holds(_ip(sim, TILL)) or sim.dev(TILL).auto \
			or _behind(sim, ROUTER).any(func(host: String) -> bool: return not sim.dev(host).auto):
		return {}
	return {"kind": "new_numbers", "from": ROUTER, "to": free_net(sim), "text": str(ZebCall.about(sim)["proposal"])}


# ---------------------------------------------------------------------------
# What can be done there, and nowhere else

## The lowest network that no router there has inside, such as "192.168.2.0".
static func free_net(sim: NetworkSim) -> String:
	for number: int in range(1, 255):
		var net: int = Ip.parse(str(Zeb.value("own_net")) % number + "0")
		if not _routers(sim).any(func(router: String) -> bool: return Ip.overlaps(net, _net(sim, router).mask, _net(sim, router).ip, _net(sim, router).mask)):
			return Ip.to_text(net)
	return ""


## Whether this router can be given another network inside. Both can, and nothing says which of them is the better one.
static func can_renumber(sim: NetworkSim, router: String) -> bool:
	return is_here(sim) and _is_router(router) and _is_there(sim, router)


## Whether something can be let in through this router to one of the machines behind it.
static func can_open_for(sim: NetworkSim, router: String) -> bool:
	return can_renumber(sim, router) and not _listeners(sim).is_empty()


## The machines on the drawing with a program that somebody can open.
static func _listeners(sim: NetworkSim) -> Array:
	return ZebCall.near(sim, ID, sim.firm.zeb.call["told"]).filter(func(thing: String) -> bool: return _port_of(sim, thing) > 0)


static func _port_of(sim: NetworkSim, thing: String) -> int:
	for one: Dictionary in sim.dev(ZebCall.device_of(ID, thing)).info.get("listens", []) as Array:
		return int(one["port"])
	return 0


static func can_ask_lends(sim: NetworkSim, thing: String) -> bool:
	return can_renumber(sim, thing) and _net(sim, thing).dhcp_on


static func _range_values(net: RouterNet) -> Dictionary:
	return {"first": Ip.to_text(net.dhcp_first), "last": Ip.to_text(net.dhcp_last)}


## What it lends is on the drawing from then on, and "" when it lends nothing.
static func note_lends(sim: NetworkSim, thing: String) -> void:
	sim.firm.zeb.call["told"]["lends:" + thing] = "{first} to {last}".format(_range_values(_net(sim, thing))) if _net(sim, thing).dhcp_on else ""


static func lends_text(sim: NetworkSim, thing: String) -> String:
	note_lends(sim, thing)
	return ZebCall._pick(sim, ZebCall._words("answers", "lends")).format(_range_values(_net(sim, thing)).merged({"about": ZebCall.called(sim, ID, {}, thing), "thing": ZebCall.called(sim, ID, {}, thing)}))


## For ZebCall.can_suggest(), about one thing on the drawing.
static func suggests(sim: NetworkSim, thing: String) -> Array:
	var out: Array = []
	if can_renumber(sim, thing):
		out.append({"kind": "new_numbers", "from": thing, "to": [free_net(sim)]})
		out.append({"kind": "stop_lending" if _net(sim, thing).dhcp_on else "lend", "from": thing, "to": []})
	if can_open_for(sim, thing):
		out.append({"kind": "open_for", "from": thing, "to": _listeners(sim)})
	return out


## Whether this machine can be given a number that its router does not lend.
static func can_type_outside(sim: NetworkSim, thing: String) -> bool:
	return is_here(sim) and _router_of(sim, ZebCall.device_of(ID, thing)) != ""


## The range a router lends from in this network, above any number that somebody has typed in at its beginning.
static func range_in(sim: NetworkSim, net: int) -> Dictionary:
	var facts: Dictionary = _facts()["lends"]
	var first: int = net + int(facts["first"])
	while _hosts(sim).any(func(host: String) -> bool: return not sim.dev(host).auto and _ip(sim, host) == first):
		first += 1
	return {"first": Ip.to_text(first), "last": Ip.to_text(net + int(facts["last"]))}


## The router gets another network inside, and lends addresses from it if it did so before.
static func plan_numbers(sim: NetworkSim, from: String, to: String, out: Dictionary) -> void:
	var net: RouterNet = _net(sim, from)
	var ip: String = Ip.to_text(Ip.parse(to) + 1)
	out["numbers"] = range_in(sim, Ip.parse(to)).merged({"ip": ip, "mask": Ip.to_text(net.mask), "on": net.dhcp_on})
	out["values"] = (out["numbers"] as Dictionary).merged({"from": ZebCall.called(sim, ID, {}, from), "thing": ZebCall.called(sim, ID, {}, from)})
	out["did"] = "new_numbers" if net.dhcp_on else "has_now"
	# Whatever asks by itself has a new address in a moment. What is typed in stops.
	for host: String in _behind(sim, from).filter(func(one: String) -> bool: return not sim.dev(one).auto):
		var need: String = ZebCall._need_at(sim, host)
		if need != "" and str(out["asks"]) == "":
			out["asks"] = str(ZebCall._words("asks", "works_now_address")).format({"need": ZebCall.about(sim)["needs"][need]["name"]})


## One port of the router leads to this machine.
static func plan_opening(sim: NetworkSim, from: String, to: String, out: Dictionary) -> void:
	var host: String = ZebCall.device_of(ID, to)
	var ip: int = _ip(sim, host)
	var port: int = _port_of(sim, to)
	var outer: int = sim.port_address(from + "/" + NetworkSim.WAN)
	var values: Dictionary = {"from": ZebCall.called(sim, ID, {}, from), "thing": ZebCall.called(sim, ID, {}, to), "ip": Ip.to_text(ip), "port": port, "outer": Ip.to_text(outer) if outer >= 0 else str(_facts()["outer_later"])}
	if ip < 0:
		return ZebCall._nothing(out, "open_for_none", values)
	if not _net(sim, from).holds(ip):
		if sim.dev(host).auto or _router_of(sim, host) != from:
			return ZebCall._nothing(out, "open_for_none" if sim.dev(host).auto else "open_for_elsewhere", values)
		# It still has a number from the network that was there before, and the page takes only its own. Zeb says what he sees and does not understand it.
		# What is wrong is for the player to think out. The third time he has written down what everything in there has.
		var lines: Array = ZebCall._words("did", "open_for_outside")
		var before: int = mini(int(str((sim.firm.zeb.call["told"] as Dictionary).get("refused", "0"))), lines.size() - 1)
		out["told"] = {"refused": str(before + 1)}
		out["say"] = str(lines[before]).format(values.merged({"all": _numbers_in(sim, from)}))
		out["time"] = "nothing"
		return
	if _openings(sim, from, port).any(func(rule: Dictionary) -> bool: return Ip.parse(str(rule["to_ip"])) == ip):
		return ZebCall._nothing(out, "open_for_there", values)
	out["opens"] = {"proto": "tcp", "port": port, "to_ip": Ip.to_text(ip)}
	out["values"] = values
	out["did"] = "open_for"


## What this router and everything behind it have, as Zeb writes it down: "the till in the car wash 192.168.1.100".
static func _numbers_in(sim: NetworkSim, router: String) -> String:
	var lines: Array = ["%s %s" % [ZebCall.called(sim, ID, {}, router), Ip.to_text(_net(sim, router).ip)]]
	for host: String in _behind(sim, router).filter(func(one: String) -> bool: return _ip(sim, one) >= 0):
		lines.append("%s %s" % [ZebCall.called(sim, ID, {}, host), Ip.to_text(_ip(sim, host))])
	return ", ".join(PackedStringArray(lines))


## The rules in this router that let something in on that port.
static func _openings(sim: NetworkSim, router: String, port: int) -> Array:
	return sim.dev(router).rules.filter(func(rule: Dictionary) -> bool: return str(rule["action"]) == FirewallRule.ALLOW and int(rule["port"]) == port)


## The ids of those that lead to somebody else than who it is opened for now. Of two for the same port only the first one counts.
static func old_openings(sim: NetworkSim, router: String, port: int, to_ip: String) -> Array:
	return _openings(sim, router, port).filter(func(rule: Dictionary) -> bool: return str(rule["to_ip"]) != to_ip).map(func(rule: Dictionary) -> int: return int(rule["id"]))


## `from` gets the lowest number that nobody has, from where typed ones begin and up, and never one that its router lends.
static func plan_outside(sim: NetworkSim, from: String, out: Dictionary) -> void:
	var router: String = _router_of(sim, ZebCall.device_of(ID, from))
	var net: RouterNet = _net(sim, router)
	var device: NetworkSim.SimDevice = sim.dev(ZebCall.device_of(ID, from))
	var own: int = _ip(sim, device.id)
	if not device.auto and net.holds(own) and not _is_lent(net, own) and device.gateway == net.ip and not _has_somebody(sim, own, device.id):
		return ZebCall._nothing(out, "like_same", {"ip": Ip.to_text(own)})
	var ip: int = Ip.network_of(net.ip, net.mask) + int(Zeb.value("typed_from"))
	while _is_lent(net, ip) or _has_somebody(sim, ip):
		ip += 1
	var names: int = device.dns if device.dns >= 0 else sim.name_server_of(sim.dev(router))
	out["typed"] = {"ip": Ip.to_text(ip), "mask": Ip.to_text(net.mask), "gateway": Ip.to_text(net.ip), "dns": Ip.to_text(names)}
	out["did"] = "address_outside"
	out["time"] = "give_address"
	out["values"] = {"ip": Ip.to_text(ip)}


static func _is_lent(net: RouterNet, ip: int) -> bool:
	return net.dhcp_on and ip >= net.dhcp_first and ip <= net.dhcp_last


## A router and a switch take each other's place. The holes of the switch are all alike, so the cables go in it in order, the one from INTERNET too. The other way
## round each of them goes back in the hole it came from, and one that is new in the first free hole.
static func plan_swap(sim: NetworkSim, old: String, new: String, out: Dictionary) -> void:
	var its: Array = Array(sim.dev(old).port_order)
	var holes: Array = Array(sim.dev(new).port_order)
	var from_before: Dictionary = {}
	if sim.device_kind(old) == "switch":
		for pair: Array in ZebCall._before(sim, ID, old):
			for way_round: Array in [pair, [pair[1], pair[0]]]:
				if sim.device_of(str(way_round[0])) == new:
					from_before[str(way_round[1])] = sim.port_name_of(str(way_round[0]))
	var used: Array = []
	var left: Array = []
	for number: int in its.size():
		var end: String = "%s/%s" % [old, its[number]]
		var peer: String = sim.peer_of(end)
		if peer == "":
			continue
		(out["cut"] as Array).append(end)
		var hole: String = str(from_before.get(peer, "")) if sim.device_kind(old) == "switch" else (str(holes[number]) if number < holes.size() else "")
		if hole == "" or used.has(hole):
			left.append(peer)
			continue
		used.append(hole)
		(out["join"] as Array).append([peer, "%s/%s" % [new, hole]])
	for peer: String in left:
		for hole: String in holes:
			if hole != NetworkSim.WAN and not used.has(hole):
				used.append(hole)
				(out["join"] as Array).append([peer, "%s/%s" % [new, hole]])
				break


## What is left as it was after an address has been changed: what is typed in, and an opening that leads to nobody. A line each, with a line break before it.
static func leftovers(sim: NetworkSim, kind: String, from: String) -> String:
	var lines: Array = []
	if kind == "new_numbers":
		for host: String in _behind(sim, from).filter(func(one: String) -> bool: return not sim.dev(one).auto and _ip(sim, one) >= 0 and not _net(sim, from).holds(_ip(sim, one))):
			ZebCall._see(sim.firm.zeb.call["told"], host)
			ZebCall._mark_address(sim, ID, sim.firm.zeb.call["told"], host)
			lines.append(str(ZebCall._words("did", "new_numbers_typed")).format({"thing": ZebCall.called(sim, ID, {}, host), "ip": Ip.to_text(_ip(sim, host))}))
	for lost: Dictionary in _lost_openings(sim):
		lines.append(str(ZebCall._words("did", "open_for_lost")).format(lost))
	return "" if lines.is_empty() else "\n" + "\n".join(PackedStringArray(lines))


static func _lost_openings(sim: NetworkSim) -> Array:
	var out: Array = []
	for router: String in _routers(sim):
		for rule: Dictionary in sim.dev(router).rules:
			if str(rule["action"]) == FirewallRule.ALLOW and not _has_somebody(sim, Ip.parse(str(rule["to_ip"]))):
				out.append({"from": ZebCall.called(sim, ID, {}, router), "port": rule["port"], "ip": rule["to_ip"]})
	return out


## New numbers are a guess before anybody has read both routers, and an opening before the machine's own number is known.
static func is_blind(sim: NetworkSim, kind: String, to: String) -> bool:
	var told: Dictionary = sim.firm.zeb.call["told"]
	if kind == "open_for":
		return not told.has("address:" + to)
	return _routers(sim).any(func(router: String) -> bool: return not told.has("address:" + router))


# ---------------------------------------------------------------------------
# What it costs

## So many changes it takes when nobody does anything twice, the way it has been built. One network each takes one more: new numbers, the till, and its port.
static func best(sim: NetworkSim) -> int:
	return int((Zeb.info(ID)["best_ways"] as Dictionary).get(way(sim), Zeb.info(ID)["best"]))


## The half hours that were agreed for this way. Jocke has told Kent both.
static func _halves(which: String) -> int:
	return int((Zeb.info(ID)["most_ways"] as Dictionary)[which])


## What stands on the bill: it goes by what was built.
static func billed(sim: NetworkSim) -> int:
	var built: String = way(sim)
	return (_halves(built) if built != "" else int(Zeb.info(ID)["most"])) - (1 if ZebCall.has_heard(sim.firm.zeb, ID) else 0)


## The hours for the drawing: both while nothing has been built.
static func agreed_text(sim: NetworkSim) -> String:
	if way(sim) != "":
		return Zeb.hours_text(billed(sim))
	return str(_facts()["either"]).format({"one": Zeb.hours_text(_halves(ONE)), "apart": Zeb.hours_text(_halves(APART))})


## What Jocke calls a thing. The names on the drawing are written the way Zeb writes.
static func _in_print(thing: String) -> String:
	var its: Dictionary = ZebCall.things(ID)[thing]
	return str(its.get("in_print", its["name"]))


## Where the player stands, for ZebCall.hint(). The keys are those of "mack_now" in data/site_steps.json:
## - "typed": a machine still has a number from before, or one that somebody else has been lent as well.
## - "stops": something at the petrol station that worked when he came does not any more.
## - "same": something has been tried, and both houses still have the same numbers.
## - "lost": the port leads to an address that nobody has. "shut": only the opening is missing.
## "skip" is 1 when both routers have been read: with only one of them nobody can know yet that they have the same number.
static func hint(sim: NetworkSim, out: Dictionary) -> Dictionary:
	var told: Dictionary = sim.firm.zeb.call["told"]
	out["skip"] = int([ROUTER, WASH_ROUTER].all(func(router: String) -> bool: return told.has(ZebCall._key(router, "address", ""))))
	if way(sim) != "":
		return out
	for host: String in _hosts(sim):
		var router: String = _router_of(sim, host)
		if router != "" and not sim.dev(host).auto and (not _net(sim, router).holds(_ip(sim, host)) \
				or _behind(sim, router).any(func(other: String) -> bool: return other != host and _ip(sim, other) == _ip(sim, host))):
			return out.merged({"key": "typed", "thing": _in_print(host)}, true)
	var off: Array = (sim.how_site(ID)["needs"] as Array).filter(func(need: Dictionary) -> bool: return not bool(need["ok"])).map(func(need: Dictionary) -> String: return str(need["id"]))
	for pair: Array in [["pump", PUMP], ["kent_net", DESK]]:
		if off.has(pair[0]):
			return out.merged({"key": "stops", "thing": _in_print(str(pair[1]))}, true)
	if int(sim.firm.zeb.call["tries"]) > 0 and _is_there(sim, WASH_ROUTER) and not sim.same_on_both_sides(sim.dev(WASH_ROUTER)).is_empty():
		return out.merged({"key": "same"}, true)
	if not _lost_openings(sim).is_empty():
		return out.merged({"key": "lost"}, true)
	if off == [NEED] and _router_of(sim, TILL) != "" and _router_of(sim, TILL) != _router_of(sim, DESK):
		return out.merged({"key": "shut"}, true)
	return out
