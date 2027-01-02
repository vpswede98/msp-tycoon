class_name StandardRun
extends RefCounted
## Doing what the paper says, in a home, line by line. Whoever goes there stands there, and every line becomes the same commands as the player's
## own, through the same checks, one after the other. A line that is refused leaves everything the way it was before that line.

const S := preload("res://sim/standard.gd")


## The homes are there from now on, and the first one is set up the way the paper will say, by the same lines with "the same" on them all.
static func begin(sim: NetworkSim, trial: bool = false) -> void:
	var standard: Standard = sim.firm.standard
	if standard.is_on():
		return
	standard.trial = trial
	for site: String in S.order():
		standard.places[site] = S.blank()
		Sites.put_in_place(sim, site)
	IspLines.add_more(sim, S.PART)
	var first: String = S.order()[0]
	var start: Dictionary = S.file()["start"]
	if HomeDay.is_on(sim.firm):
		# The player has done it already, and it stays the way it is. Outside of the story there is nothing that says why the paper would have other numbers.
		if standard.story.is_empty() and StandardWay.why_not(sim) != "":
			HomeRun.set_up(sim, true)
		sim._site_found = {}
		return
	_as_somebody(sim, first, func() -> void:
		for line: String in S.LINES:
			_do(sim, first, line, S.SAME, start))


## Somebody goes there with the last paper, does it from the top, tries everything and tells about it. They want their office back after a while:
## a line that there is no time for is not begun, and neither is anything below it. It is still to be done the next time. What is crossed out takes
## no time, and is never left: there is nothing to do, or something from an earlier paper to remove on the way out.
static func visit(sim: NetworkSim, site: String) -> void:
	var standard: Standard = sim.firm.standard
	var its: Dictionary = standard.places[site]
	var paper: Dictionary = standard.papers[-1]
	var before: Dictionary = its["choices"]
	var due: Array = standard.due(site)
	var refused: Array = []
	var left: Array = []
	var told: Array = []
	var went_in: Array = []
	var tally: Dictionary = {"gone": 0, "halves": int(S.file()["hours"]["visit"])}
	var with: Dictionary = S.values(sim)
	_as_somebody(sim, site, func() -> void:
		for line: String in due:
			var how: String = paper[line]
			if how != S.LEAVE and (not left.is_empty() or int(tally["halves"]) + S.price(how) > S.day()):
				left.append(line)
				continue
			tally["halves"] += S.price(how)
			var found: Dictionary = _do(sim, site, line, how, with)
			if not bool(found["ok"]):
				refused.append(line)
			elif how != S.LEAVE and (found["tells"] as Array).is_empty():
				went_in.append(S.LINES.find(line) + 1)
			elif how == S.LEAVE and str(before.get(line, S.LEAVE)) != S.LEAVE and bool(found["took_away"]):
				tally["gone"] += 1
			told.append_array(found["tells"]))
	var tells: Array = [S._tell("begin", {"place": Sites.called(sim, site), "version": standard.version(), "hours": S.hours_text(int(tally["halves"]))})]
	if StandardDay.is_on(sim.firm):
		tells[0]["values"]["by"] = _by(sim)
	if paper.values().all(func(how: String) -> bool: return how == S.LEAVE) and int(tally["gone"]) == 0:
		tells.append(S._tell("nothing"))
	elif went_in.size() == S.LINES.size():
		tells.append(S._tell("all_in"))
	elif not went_in.is_empty():
		tells.append(S._tell("went_in" if went_in.size() > 1 else "went_in_one", {"lines": S.listed(went_in)}))
	if int(tally["gone"]) > 0:
		tells.append(S._tell("gone"))
	tells.append_array(told)
	if not left.is_empty():
		tells.append(S._tell("time", {"line": S.LINES.find(str(left[0])), "hours": S.hours_text(S.day())}))
	sim._site_found = {}
	# Nobody needs to hear that a line there was no time for has not been done.
	var wrong: Array = S.checks(sim, site).filter(func(one: Dictionary) -> bool: return not bool(one["ok"]) and not left.has(str(one["id"])))
	if not left.is_empty():
		tells.append(S._tell("tried_so_far" if wrong.is_empty() else "tried"))
	else:
		tells.append(S._tell("tried_works" if wrong.is_empty() else "tried"))
	var net_is_down: bool = not wrong.is_empty() and str(wrong[0]["id"]) == "net"
	for check: Dictionary in wrong:
		tells.append(S.saw(sim, site, check, net_is_down))
	its.merge({"version": standard.version(), "choices": paper.duplicate(), "refused": refused, "left": left, "halves": int(its["halves"]) + int(tally["halves"]), "hand": false, "tells": tells}, true)


## The player goes there, and home again. It takes time only when something was changed.
static func go(sim: NetworkSim, site: String) -> void:
	sim.firm.standard.at = site
	sim.firm.standard.came_to = S.how_set(sim, site)


static func come_home(sim: NetworkSim) -> void:
	var standard: Standard = sim.firm.standard
	var its: Dictionary = standard.places[standard.at]
	if S.how_set(sim, standard.at) != standard.came_to:
		var hours: Dictionary = S.file()["hours"]
		its["halves"] = int(its["halves"]) + int(hours["by_hand"] if int(its["halves"]) == 0 else hours["mend"])
		its["hand"] = true
	standard.at = ""
	standard.came_to = ""


## What is left in a home is done by hand, by somebody who has time: every cable back where it was, and then the lines that hold everywhere. `by` tells about it.
static func by_hand(sim: NetworkSim, site: String, by: String) -> void:
	var its: Dictionary = sim.firm.standard.places[site]
	for info: Dictionary in sim.site_info(site)["devices"]:
		HomeWork.unplug(sim, str(info["id"]), true)
		sim._factory(sim.dev(str(info["id"])))
	for ends: Array in sim.site_info(site)["cables"]:
		sim._join(str(ends[0]), str(ends[1]))
	sim._settle()
	var paper: Dictionary = S.file()["by_hand"]
	_as_somebody(sim, site, func() -> void:
		for line: String in S.LINES:
			_do(sim, site, line, str(paper[line]), StandardWay.plain()))
	sim._settle()
	its.merge({"halves": int(its["halves"]) + int(S.file()["hours"]["by_hand"]), "hand": true, "tells": [S._tell("by_hand", {"by": by})]}, true)


static func _by(sim: NetworkSim) -> String:
	return StandardDay.YOU if StandardDay.goes(sim.firm) == NetworkSim.PLAYER else StandardDay.goes(sim.firm)


# ---------------------------------------------------------------------------

## While `work` runs, whoever goes with the paper is in that home. Afterwards everybody is where they were.
static func _as_somebody(sim: NetworkSim, site: String, work: Callable) -> void:
	var who: String = StandardDay.goes(sim.firm)
	var was: String = str(sim.people.get(who, ""))
	sim.add_person(who, site)
	work.call()
	if was == "":
		sim.remove_person(who)
	else:
		sim.add_person(who, was)


## One line: {"ok", "tells": what there is to say about it, and nothing when it went the way the paper would have it, "took_away"}.
static func _do(sim: NetworkSim, site: String, line: String, how: String, with: Dictionary) -> Dictionary:
	var kept: Dictionary = _keep(sim, site)
	var out: Dictionary = {"ok": true, "tells": [], "took_away": false}
	var ways: Dictionary = {"outside": _outside, "inside": _inside, "visitors": _visitors, "apart": _apart, "alarm": _let_in.bind("alarm"), "lift": _let_in.bind("lift")}
	var reply: Dictionary = (ways[line] as Callable).call(sim, site, how, with, out)
	if not bool(reply["ok"]):
		_put_back(sim, site, kept)
		var values: Dictionary = {"line": S.LINES.find(line) + 1, "text": reply.get("text", "")}
		var id: String = "refused"
		if str(reply["code"]) == "NOT_MANAGED":
			id = "refused_switch"
		elif reply.has("value"):
			id = "refused_off"
			values["value"] = reply["value"]
		out = {"ok": false, "tells": [S._tell(id, values)], "took_away": false}
	return out


static func _act(sim: NetworkSim, command: NetCommand) -> Dictionary:
	return SlipRunner.act(sim, StandardDay.goes(sim.firm), command)


## One command after the other, until one is refused.
static func _all(sim: NetworkSim, commands: Array) -> Dictionary:
	var reply: Dictionary = NetCommand.accept()
	for command: NetCommand in commands:
		reply = _act(sim, command)
		if not bool(reply["ok"]):
			break
	return reply


static func _outside(sim: NetworkSim, site: String, how: String, with: Dictionary, out: Dictionary) -> Dictionary:
	if how == S.LEAVE:
		return NetCommand.accept()
	var ip: String = str(with["wan"])
	if how == S.LOOK:
		ip = str(sim.firm.lines[site]["ip"])
	var network: Dictionary = S.file()["network"]
	return _act(sim, SetInternetCommand.new(S.thing(sim, site, "box"), "fixed", ip, str(network["mask"]), str(network["gateway"])))


static func _inside(sim: NetworkSim, site: String, how: String, with: Dictionary, out: Dictionary) -> Dictionary:
	if how == S.LEAVE:
		return NetCommand.accept()
	var first: int = int(with["first"])
	var last: int = int(with["last"])
	if how == S.LOOK:
		var free: Dictionary = S.free_range(sim, site, with)
		first = int(free["first"])
		last = int(free["last"])
		if not (free["in_the_way"] as Array).is_empty():
			var there: String = free["in_the_way"][0]
			(out["tells"] as Array).append(S._tell("look_inside_moved", {"thing": S._named(there), "number": Ip.to_text(S.address(sim, there)), "first": first}))
	var box: String = S.thing(sim, site, "box")
	var net: String = str(with["net"]) + "."
	return _all(sim, [SetRouterLanCommand.new(box, net + "1", str(S.file()["network"]["mask"])), SetDhcpCommand.new(box, true, net + str(first), net + str(last))])


## What was made for visitors before is taken away first, so that the paper is what counts.
static func _visitors(sim: NetworkSim, site: String, how: String, with: Dictionary, out: Dictionary) -> Dictionary:
	var box: String = S.thing(sim, site, "box")
	var switch: String = S.thing(sim, site, "switch")
	var air: String = S.thing(sim, site, "air") + "/lan1"
	var tag: int = int(with["tag"])
	var port: String = str(with.get("port", ""))
	var name: String = str(S.file()["network"]["visitors_name"])
	for net: RouterNet in sim.dev(box).nets.duplicate():
		if net.id != RouterNet.FIRST and net.name == name:
			out["took_away"] = true
			var gone: Dictionary = _act(sim, RemoveRouterNetCommand.new(box, net.id))
			if not bool(gone["ok"]):
				return gone
			if net.tag == 0 and sim.peer_of(air) == box + "/" + net.port:
				var back: String = _free_hole(sim, switch)
				if back != "":
					_all(sim, [DisconnectCableCommand.new(sim.port_at(air).cable_id), ConnectCableCommand.new(air, switch + "/" + back)])
	if tag > 0 and sim.has_vlan(switch, tag):
		out["took_away"] = true
		_act(sim, RemoveVlanCommand.new(switch, tag))
		for port_name: String in sim.dev(switch).port_order:
			if (sim.dev(switch).ports[port_name] as NetworkSim.SimPort).trunk:
				_act(sim, SetPortVlanCommand.new(switch, port_name, "access", 1))
	if how == S.LEAVE:
		return NetCommand.accept()
	var inside: String = str(with["guests"]) + "." if with.has("guests") else str(S.file()["network"]["visitors"]).format({"number": tag})
	var wanted: Dictionary = {"name": name, "ip": inside + "1", "mask": str(S.file()["network"]["mask"]), "port": "lan1", "tag": tag,
			"dhcp": {"on": true, "first": inside + "100", "last": inside + "200"}}
	if port != "":
		return _in_the_port(sim, box, air, wanted, port, out) if how == S.SAME else _on_the_router(sim, box, air, wanted, out, true)
	var hole: String = str(int(with["hole"]))
	if how == S.LOOK:
		var where: String = sim.peer_of(air)
		if sim.device_of(where) == switch and sim.dev(switch).managed:
			hole = sim.port_name_of(where)
			if hole != str(int(with["hole"])):
				(out["tells"] as Array).append(S._tell("look_visitors", {"hole": hole, "tag": tag}))
		else:
			return _on_the_router(sim, box, air, wanted, out)
	return _all(sim, [SetVlanCommand.new(switch, tag, name), SetPortVlanCommand.new(switch, hole, "access", tag), SetPortVlanCommand.new(switch, "1", "trunk", 1, [tag]), SetRouterNetCommand.new(box, 0, wanted)])


## A switch that holds one network can't help. The router can give one of its own holes to somebody.
static func _on_the_router(sim: NetworkSim, box: String, air: String, wanted: Dictionary, out: Dictionary, as_written: bool = false) -> Dictionary:
	var commands: Array = []
	var where: String = sim.peer_of(air)
	if sim.device_of(where) != box:
		var hole: String = _free_hole(sim, box)
		if hole == "":
			return {"ok": false, "code": "PORT_IN_USE", "text": sim.error_text("PORT_IN_USE", {"port": "LAN"})}
		if where != "":
			commands.append(DisconnectCableCommand.new(sim.port_at(air).cable_id))
		commands.append(ConnectCableCommand.new(air, box + "/" + hole))
		wanted["port"] = hole
	else:
		wanted["port"] = sim.port_name_of(where)
	wanted["tag"] = 0
	if sim.device_of(where) != box:
		(out["tells"] as Array).append(S._tell("look_visitors_router" if where == "" else "look_visitors_port" if as_written else "look_visitors_moved", {"port": sim.port_label(sim.dev(box), str(wanted["port"]))}))
	commands.append(SetRouterNetCommand.new(box, 0, wanted))
	return _all(sim, commands)


## The visitors are in a port of the router at the first home, and in the same one here.
static func _in_the_port(sim: NetworkSim, box: String, air: String, wanted: Dictionary, port: String, _out: Dictionary) -> Dictionary:
	var where: String = sim.peer_of(air)
	var commands: Array = []
	if where != box + "/" + port:
		if sim.peer_of(box + "/" + port) != "":
			return {"ok": false, "code": "PORT_IN_USE", "text": sim.error_text("PORT_IN_USE", {"port": sim.port_label(sim.dev(box), port)})}
		if where != "":
			commands.append(DisconnectCableCommand.new(sim.port_at(air).cable_id))
		commands.append(ConnectCableCommand.new(air, box + "/" + port))
	wanted.merge({"port": port, "tag": 0}, true)
	commands.append(SetRouterNetCommand.new(box, 0, wanted))
	return _all(sim, commands)


static func _free_hole(sim: NetworkSim, device_id: String) -> String:
	for port_name: String in sim.dev(device_id).port_order:
		if port_name != NetworkSim.WAN and sim.peer_of(device_id + "/" + port_name) == "":
			return port_name
	return ""


static func _apart(sim: NetworkSim, site: String, how: String, _with: Dictionary, out: Dictionary) -> Dictionary:
	var box: String = S.thing(sim, site, "box")
	var others: Array = sim.dev(box).nets.filter(func(net: RouterNet) -> bool: return net.id != RouterNet.FIRST)
	var shut: bool = how == S.SAME or how == S.LOOK and str(S.file()["wishes"][site]) == "shut"
	if how == S.LOOK and not shut:
		(out["tells"] as Array).append(S._tell("look_apart_open"))
	if others.is_empty():
		if shut:
			out["tells"] = [S._tell("no_visitors")]
		return NetCommand.accept()
	var commands: Array = []
	for net: RouterNet in others:
		out["took_away"] = out["took_away"] or not net.reach.has(RouterNet.FIRST)
		commands.append_array([SetReachCommand.new(box, net.id, RouterNet.FIRST, not shut), SetReachCommand.new(box, RouterNet.FIRST, net.id, not shut)])
	return _all(sim, commands)


static func _let_in(sim: NetworkSim, site: String, how: String, with: Dictionary, out: Dictionary, what: String) -> Dictionary:
	var box: String = S.thing(sim, site, "box")
	for rule: Dictionary in S.rules_for(sim, site, what):
		out["took_away"] = true
		_act(sim, RemoveRuleCommand.new(box, int(rule["id"])))
	if how == S.LEAVE or how == S.SAME and int(with[what]) == 0:
		return NetCommand.accept()
	var to: String = "%s.%d" % [with["net"], int(with[what])]
	if how == S.LOOK:
		var there: int = S.address(sim, S.thing(sim, site, what))
		if there < 0:
			(out["tells"] as Array).append(S._tell("look_lift_none"))
			return NetCommand.accept()
		if to != Ip.to_text(there):
			to = Ip.to_text(there)
			(out["tells"] as Array).append(S._tell("look_alarm", {"value": to}))
	var reply: Dictionary = _all(sim, S.on_paper(sim, what).map(func(from: String) -> NetCommand: return AddRuleCommand.new(box, {"action": FirewallRule.ALLOW, "from": from, "outside": 1, "proto": "tcp", "port": int(S.file()["ports"][what]), "to_ip": to})))
	if str(reply.get("code", "")) == "OFF_NETWORK":
		reply["value"] = to
	return reply


# ---------------------------------------------------------------------------
# A line that is refused changes nothing

static func _keep(sim: NetworkSim, site: String) -> Dictionary:
	var switch: NetworkSim.SimDevice = sim.dev(S.thing(sim, site, "switch"))
	var ports: Dictionary = {}
	for port_name: String in switch.port_order:
		ports[port_name] = sim._port_vlans(switch.ports[port_name] as NetworkSim.SimPort)
	return {"box": Sites.settings(sim.dev(S.thing(sim, site, "box"))), "vlans": switch.vlans.duplicate(true), "ports": ports, "cables": S.cables_at(sim, site), "set": S.how_set(sim, site)}


static func _put_back(sim: NetworkSim, site: String, kept: Dictionary) -> void:
	if S.how_set(sim, site) == str(kept["set"]):
		return
	var switch: NetworkSim.SimDevice = sim.dev(S.thing(sim, site, "switch"))
	for pair: String in S.cables_at(sim, site):
		if not (kept["cables"] as Array).has(pair):
			sim.disconnect_cable(sim.port_at(pair.get_slice(" ", 0)).cable_id)
	for pair: String in kept["cables"]:
		if not S.cables_at(sim, site).has(pair):
			sim.connect_cable(pair.get_slice(" ", 0), pair.get_slice(" ", 1))
	switch.vlans = kept["vlans"]
	for port_name: String in kept["ports"]:
		var port: NetworkSim.SimPort = switch.ports[port_name] as NetworkSim.SimPort
		port.trunk = str(kept["ports"][port_name]["mode"]) == "trunk"
		port.vlan = int(kept["ports"][port_name]["vlan"])
		port.allowed.assign(kept["ports"][port_name]["allowed"] as Array)
	Sites.take_settings(sim, sim.dev(S.thing(sim, site, "box")), kept["box"] as Dictionary)
	sim._settle()
	sim._site_found = {}
