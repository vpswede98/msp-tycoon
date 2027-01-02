extends "res://tests/case_spring.gd"
## Base for the tests of the day at Sippbacken. morning(who, seen, says) gives a host on the morning we are expected there, with the homes won; there() has driven
## to it. `seen` is what was found in January, and `says` what else than the four stood on the paper. plain() wires the home and sets it in the plain way through
## the host, as a player would.

const EVERYTHING: Array = ["length", "concrete", "pipe", "sockets", "alarm", "air", "visitors", "medicine", "floor", "password", "lift"]
const PIECES: Array = ["box", "through", "air", "switch", "alarm", "lift"]
const WHO: Array = ["malin", "kent_ove", "dragan", "marita", "nobody"]
const HOURS := 27
const MASK := "255.255.255.0"

var _table: Array[String] = []


## Only what was found can be promised: the game offers no other lines, and refuses a save with one.
func morning(who: String = "malin", seen: Array = EVERYTHING, says: Array = []) -> GameHost:
	check(says.all(func(id: String) -> bool: return seen.has(id)), "what stands on the paper was found in January: %s of %s" % [says, seen])
	var h: GameHost = on("over", "malin" if who == "marita" else who)
	var paper: Dictionary = rules(h).envelope
	paper["found"] = {}
	for id: String in seen:
		paper["found"][id] = SpringPrice.LOOKED
	paper["says"] = DEMANDS + says
	paper["lines"] = {"hours": HOURS}
	if who == "marita":
		h._sim.firm.staff.hired = who
		rules(h).hired = who
	until_morning(h)
	return h


## Home until the day at Sippbacken has come.
func until_morning(h: GameHost, days: int = 14) -> void:
	go(h, "garage")
	for _day: int in days:
		if HomeDay.is_the_morning(h._sim.firm):
			return
		does(h, EndDayCommand.new())
	check(false, "the day at Sippbacken never comes: %s" % firm(h)["date"]["text"])


func there(who: String = "malin", seen: Array = EVERYTHING, says: Array = []) -> GameHost:
	var h: GameHost = morning(who, seen, says)
	does(h, VisitHomeCommand.new())
	return h


func day(h: GameHost) -> Dictionary:
	return h._sim.firm.spring.day_one


func clock(h: GameHost) -> String:
	return GameDate.time_text(h._sim.firm.clock)


## The one who would take the other end takes it.
func works(h: GameHost, what: String, how: String, with: Variant = null) -> Dictionary:
	return does(h, HomeWorkCommand.new(what, how, HomeWork.holder(h._sim, what, how) if with == null else str(with)))


func moment(h: GameHost, what: String) -> Dictionary:
	return does(h, HomeMomentCommand.new(what))


func ids(reply: Dictionary, key: String = "lost") -> Array:
	return (reply[key] as Array).map(func(one: Dictionary) -> String: return str(one["id"]))


func said_by(reply: Dictionary) -> Array:
	return (reply["says"] as Array).map(func(one: Dictionary) -> String: return str(one["who"]))


func text_of(reply: Dictionary) -> String:
	return "\n".join(PackedStringArray((reply["says"] as Array).map(func(one: Dictionary) -> String: return str(one["text"]))))


func plug(h: GameHost, a: String, b: String) -> void:
	does(h, ConnectCableCommand.new(a, b))


func pull(h: GameHost, port: String) -> void:
	does(h, DisconnectCableCommand.new(h._sim.port_at(port).cable_id))


## The router's numbers, the home's network and the door for the alarm centre.
func sets_router(h: GameHost, with_lift: bool = false) -> void:
	does(h, SetInternetCommand.new("ha_box", "fixed", "203.0.113.131", MASK, "203.0.113.1"))
	does(h, SetRouterLanCommand.new("ha_box", "192.168.10.1", MASK))
	does(h, SetDhcpCommand.new("ha_box", true, "192.168.10.100", "192.168.10.200"))
	opens(h, "alarm", 5200, "192.168.10.50")
	if with_lift:
		opens(h, "lift", 8080, "192.168.10.77")


func opens(h: GameHost, what: String, port: int, to: String) -> void:
	does(h, AddRuleCommand.new("ha_box", {"action": FirewallRule.ALLOW, "from": Ip.to_text(Standard.outsider(h._sim, what)), "outside": 1, "proto": "tcp", "port": port, "to_ip": to}))


## A network for the visitors, on a port of the router (tag 0) or on a VLAN, and the two kept apart.
func visitors_net(h: GameHost, port: String, tag: int) -> void:
	does(h, SetRouterNetCommand.new("ha_box", 0, {"name": "Visitors", "ip": "192.168.30.1", "mask": MASK, "port": port, "tag": tag, "dhcp": {"on": true, "first": "192.168.30.100", "last": "192.168.30.200"}}))
	var id: int = h._sim.dev("ha_box").nets[-1].id
	if h._sim.dev("ha_box").nets[-1].reach.has(RouterNet.FIRST):
		does(h, SetReachCommand.new("ha_box", id, RouterNet.FIRST, false))
	if h._sim.dev("ha_box").nets[0].reach.has(id):
		does(h, SetReachCommand.new("ha_box", RouterNet.FIRST, id, false))


## The plain way: the router and the new switch on the shelf in the lift room, one cable to the old switch, and the wireless on the switch.
func plain(h: GameHost, with_lift: bool = false) -> void:
	for pair: Array in [["ha_fibre/lan", "ha_box/wan"], ["ha_box/lan1", "ha_switch/1"], ["ha_switch/2", "ha_run1/lift"], ["ha_run1/office", "ha_old/8"], ["ha_switch/3", "ha_alarm/eth0"], ["ha_switch/6", "ha_air/lan1"]]:
		plug(h, pair[0], pair[1])
	if with_lift:
		plug(h, "ha_switch/4", "ha_lift/eth0")
	sets_router(h, with_lift)
	does(h, SetVlanCommand.new("ha_switch", 30, "Visitors"))
	does(h, SetPortVlanCommand.new("ha_switch", "6", "access", 30))
	does(h, SetPortVlanCommand.new("ha_switch", "1", "trunk", 1, [30]))
	visitors_net(h, "lan1", 30)


## What she still would say, as ids.
func wrong(h: GameHost) -> Array:
	return HomeEnd.faults(h._sim).map(func(one: Dictionary) -> String: return str(one["id"]))


# ---------------------------------------------------------------------------
# A whole day by the rules alone, which is quick enough for every order

## What there is of a home as it was in the morning, for sets(): the same host is used for every order.
func kept(h: GameHost) -> Dictionary:
	var sim: NetworkSim = h._sim
	return {"day_one": day(h).duplicate(true), "clock": sim.firm.clock, "day": sim.firm.day}


## The pieces in this order, each as soon as it can be done, and home when nothing can: {"days", "took", "ends": [times], "told": [ids of what made it longer]}.
## Whoever can takes the other end, and what is missing is fetched.
func by_rules(sim: NetworkSim, order: Array, hows: Dictionary, ours: bool = false) -> Dictionary:
	var its_day: Dictionary = HomeDay.of(sim.firm)
	var left: Array = order.duplicate()
	var out: Dictionary = {"days": 1, "took": 0, "ends": [], "told": []}
	for _round: int in 60:
		its_day = HomeDay.of(sim.firm)
		left = left.filter(func(piece: String) -> bool: return not _is_there(sim, piece))  # whoever is with us may have finished one meanwhile
		if left.is_empty() and (its_day["own"] as Dictionary).is_empty():
			break
		if str(its_day["with"]) != "" and ours and left.has("air") and bool(HomeOwn.check(sim, "air", hows["air"])["ok"]):
			HomeOwn.ask(sim, "air", hows["air"])
			continue
		if _one_piece(sim, left, hows):
			continue
		if _try(sim, "wait", "sit"):
			continue
		if int(out["days"]) == 2:
			check(false, "%s ends in a wall at %s with %s" % [order, GameDate.time_text(sim.firm.clock), left])
			break
		(out["ends"] as Array).append(GameDate.time_text(sim.firm.clock))
		out["days"] = 2
		HomeWork.clear_away(sim)
		_next_day(sim)
		left = order.filter(func(piece: String) -> bool: return not _is_there(sim, piece))
	(out["ends"] as Array).append(GameDate.time_text(sim.firm.clock))
	its_day = HomeDay.of(sim.firm)
	out["took"] = int(its_day["took"])
	for one: Dictionary in its_day["lost"]:
		if not (out["told"] as Array).has(one["id"]):
			(out["told"] as Array).append(one["id"])
	return out


func _one_piece(sim: NetworkSim, left: Array, hows: Dictionary) -> bool:
	if _try(sim, "fetch", "cable"):
		return true
	for piece: String in left:
		if piece == "alarm" and HomeEnd.is_offered(sim, HomeEnd.CALL):
			HomeEnd.moment(sim, HomeEnd.CALL)
		var how: String = hows[piece]
		if piece == "through" and not HomeWork.is_offered(sim, piece, how):
			how = "drill"
		if _try(sim, piece, how):
			if _is_there(sim, piece):
				left.erase(piece)
			return true
	return false


func _try(sim: NetworkSim, what: String, how: String) -> bool:
	var with: String = HomeWork.holder(sim, what, how)
	if not bool(HomeWork.check(sim, what, how, with)["ok"]):
		return false
	HomeWork.work(sim, what, how, with)
	return true


func _is_there(sim: NetworkSim, piece: String) -> bool:
	var its_day: Dictionary = HomeDay.of(sim.firm)
	match piece:
		"through":
			return not (its_day["runs"] as Array).is_empty()
		"alarm":
			return str(its_day["alarm"]) != ""
		"lift":
			return bool(its_day["lift"])
	return str(its_day["at"][piece]) != ""


## The next working day without the evening between: what HomeDay.leave(), new_day() and visit() do to the state.
func _next_day(sim: NetworkSim) -> void:
	var its_day: Dictionary = HomeDay.of(sim.firm)
	its_day.merge({"stage": HomeDay.WAITING, "nth": 2, "cable": HomeDay.HERE, "called": true}, true)
	sim.firm.day = GameDate.working_day_from(sim.firm.day + 1)
	its_day.merge({"stage": HomeDay.MORNING, "day": sim.firm.day}, true)
	sim.place = NetworkSim.GARAGE
	HomeDay.visit(sim)


## Back to the morning, with nothing put up.
func sets(sim: NetworkSim, was: Dictionary) -> void:
	for device: Dictionary in sim.site_info(HomeDay.place())["devices"]:
		HomeWork.unplug(sim, str(device["id"]), true)
		sim._factory(sim.dev(str(device["id"])))
	for ends: Array in sim.site_info(HomeDay.place())["cables"]:
		sim._join(str(ends[0]), str(ends[1]))
	sim.firm.spring.day_one = (was["day_one"] as Dictionary).duplicate(true)
	sim.firm.clock = int(was["clock"])
	sim.firm.day = int(was["day"])
	sim.dev(HomeWork.PHONE).present = true
	sim._settle()


func every_order(pieces: Array) -> Array:
	if pieces.size() < 2:
		return [pieces]
	var out: Array = []
	for first: String in pieces:
		for rest_of: Array in every_order(pieces.filter(func(one: String) -> bool: return one != first)):
			out.append([first] + rest_of)
	return out
