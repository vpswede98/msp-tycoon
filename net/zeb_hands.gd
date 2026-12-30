class_name ZebHands
extends RefCounted
## What Zeb does with his hands at a customer's. He sends the same commands as the player does, and they are checked in the same way:
## where he stands decides what he can reach. What there is to do is worked out by ZebCall.plan().

## He is there, and has done what he could by himself before he rang.
static func pick_up(sim: NetworkSim) -> void:
	var zeb: Zeb = sim.firm.zeb
	var id: String = str(zeb.call["id"])
	sim.add_person(Zeb.WHO, id)
	if str(zeb.call["state"]) == Zeb.RINGS:
		for pair: Array in Zeb.info(id).get("fixes", []) as Array:
			_do(sim, ConnectCableCommand.new(str(pair[0]), str(pair[1])))
		if Zeb.info(id).has("idea"):
			_draw_his_idea(sim)
		if Zeb.info(id).has("slips"):
			# The line has an address of its own here, and the old box asks for it.
			_do(sim, SetInternetCommand.new(ZebSlips.old_box(sim), "auto"))
	ZebCall.answer(sim)
	if int(zeb.call["paper"]) == ZebCall.TAKEN:
		_build(sim)


## He has thought of something himself. It is on the paper when he calls: his new box, on a cable to the first free hole in the old one. When there is
## none he takes the hole of what is not used, and when nothing is he puts a switch between: the customer's own when it does nothing where it is.
static func _draw_his_idea(sim: NetworkSim) -> void:
	var call: Dictionary = sim.firm.zeb.call
	var id: String = str(call["id"])
	var idea: Dictionary = Zeb.info(id)["idea"]
	var air: String = str(idea["air"])
	var told: Dictionary = call["told"]
	for thing: String in ZebCall.things(id):
		if (ZebCall.things(id)[thing] as Dictionary).has("box") and sim.is_present(ZebCall.device_of(id, thing)):
			told["carried:" + thing] = ""  # from the last time, and paid for
			told["stands:" + thing] = ZebCall.stood_before(sim, id, thing)
	_ask_and_lend(sim, air)
	_do(sim, SetInternetCommand.new(str(idea["box"]), "auto"))
	(call["bought"] as Array).append({"item": "w4", "price": int(Zeb.item(sim.firm, "w4")["price"])})
	var between: String = str(idea["switch"])
	var by_the_box: String = str(ZebCall.things(id)[idea["box"]]["room"])
	var hole: String = ZebCall._end(sim, id, str(idea["box"]))
	var drew: String = "free"
	if hole == "" and sim.peer_of(str(idea["spare"]) + "/eth0") != "" and sim.device_of(sim.peer_of(str(idea["spare"]) + "/eth0")) == str(idea["box"]):
		hole = sim.peer_of(str(idea["spare"]) + "/eth0")
		_pull(sim, hole)
		drew = "spare"
	if hole == "" and sim.is_present(between) and ZebCall.room_now(id, told, between) == by_the_box:
		hole = ZebCall._end(sim, id, between)
		drew = "there"
	if hole == "":
		var its: Array = ZebCall.ends(sim, id, between).map(func(port_id: String) -> String: return sim.peer_of(port_id)).filter(func(peer: String) -> bool: return peer != "") if sim.is_present(between) else []
		if its.size() > 2:
			drew = "none"  # it is needed where it is, and he has no other
		else:
			hole = _put_between(sim, between, its)
			drew = "moved" if told.has("carried:" + between) else "switch"
			told["stands:" + between] = by_the_box
	if hole != "":
		_draw_line(sim, hole, air + "/" + NetworkSim.WAN)
	told["drew"] = drew


## The switch goes on the cable in LAN 1 of the old box, and the hole that is left for his own box is given back. `its` is what was plugged into it
## where it stood before: two things that it only joined are joined without it.
static func _put_between(sim: NetworkSim, between: String, its: Array) -> String:
	var idea: Dictionary = Zeb.info(str(sim.firm.zeb.call["id"]))["idea"]
	var fed: String = str(idea["box"]) + "/lan1"
	if sim.is_present(between):
		for peer: String in its:
			_pull(sim, peer)
		if its.size() == 2:
			_draw_line(sim, str(its[0]), str(its[1]))
	else:
		_unpack(sim, "s8")
	var far: String = sim.peer_of(fed)
	_pull(sim, fed)
	_draw_line(sim, fed, between + "/1")
	_draw_line(sim, between + "/3", far)
	return between + "/2"


## A line of his own, in his green pen.
static func _draw_line(sim: NetworkSim, from: String, to: String) -> void:
	_do(sim, ConnectCableCommand.new(from, to))
	sim.firm.zeb.call["told"][ZebCall._planned(from, to, "idea")] = ""


## The day after: everything is put in as it was drawn, and what came along is bought.
static func _build(sim: NetworkSim) -> void:
	var call: Dictionary = sim.firm.zeb.call
	for one: Dictionary in call["bought"]:
		_pay_for(sim, str(one["item"]), int(one["price"]))
	call["paper"] = ZebCall.BUILT
	for thing: String in ZebCall.things(str(call["id"])):
		var device: NetworkSim.SimDevice = sim.dev(ZebCall.device_of(str(call["id"]), thing))
		if device.present and device.kind in ["nat_router", "switch"]:
			_restart(sim, thing)
	sim._settle()
	ZebCall.built(sim, ZebCall._lines(sim).size())


## Tell him to do something. He asks first when something that works would go off, unless he has been told that he is right to go on.
## Returns {"text", "asks": bool, "works", "went_home"}.
static func suggest(sim: NetworkSim, kind: String, from: String, to: String, sure: bool) -> Dictionary:
	var call: Dictionary = sim.firm.zeb.call
	var is_same: bool = not (call["asks"] as Dictionary).is_empty() and [call["asks"]["kind"], call["asks"]["from"], call["asks"]["to"]] == [kind, from, to]
	ZebCall._say(sim, ZebCall.YOU, str(ZebCall._words("you", "sure")) if sure and is_same else ZebCall.suggestion_text(sim, kind, from, to))
	call["asks"] = {}
	if kind == "go":
		return _go(sim, from)
	if kind == "pack":
		var is_away: bool = str((call["told"] as Dictionary).get("at", "")) != ""
		call["told"]["bag"] = from
		ZebCall._take_time(sim, "fetch" if is_away else "nothing")
		return ZebCall.nothing_done(sim, str(ZebCall._words("did", "fetched" if is_away else "packed")).format({"box": str(Zeb.item(sim.firm, from)["name"]).to_lower()})).merged({"asks": false})
	var plan: Dictionary = ZebCall.plan(sim, kind, from, to)
	if str(plan["say"]) != "":
		(call["told"] as Dictionary).merge(plan.get("told", {}), true)
		ZebCall._take_time(sim, str(plan["time"]))
		return ZebCall.nothing_done(sim, str(plan["say"])).merged({"asks": false})
	if str(plan["asks"]) != "" and not sure:
		call["asks"] = {"kind": kind, "from": from, "to": to, "text": plan["asks"]}
		ZebCall._say(sim, ZebCall.HIM, str(plan["asks"]))
		return {"text": plan["asks"], "asks": true, "works": ZebCall.works(sim), "went_home": false}
	var is_blind: bool = ZebCall.is_blind(sim, kind, from, to)
	ZebCall._take_time(sim, str(plan["time"]))
	ZebSame.take_more(sim, kind, from)
	var touched: Array = _touched(sim, plan)
	var did: String = str(plan["did"])
	var could: Array = ZebCall.reached(sim) if not ZebCall.on_paper(sim) else []
	var held: Dictionary = ZebSlips.held(sim) if ZebSlips.has(sim) else {}
	if plan.has("box"):
		if not ZebCall.on_paper(sim):
			ZebCall.remember_cables(sim, str(ZebCall.about(sim)["brings"][plan["box"]]))
		_unpack(sim, str(plan["box"]))
		if not ZebCall.on_paper(sim):
			# He holds it in his hands, so he sees that its holes are empty.
			for port_id: String in ZebCall.ends(sim, str(call["id"]), str(ZebCall.about(sim)["brings"][plan["box"]])):
				call["told"]["cable:" + port_id] = ""
	var ring: bool = not _cables(sim, plan)
	if ring:
		did = "paper_ring" if ZebCall.on_paper(sim) else "ring"
	else:
		for thing: String in plan.get("stand", {}):
			call["told"]["stands:" + thing] = plan["stand"][thing]
		if plan.has("gone"):
			call["told"]["gone:" + str(plan["gone"])] = ""
		if plan.has("back_again"):
			(call["told"] as Dictionary).erase("gone:" + str(plan["back_again"]))
	if kind in ["own_net", "one_net"]:
		_divide(sim, from, kind == "own_net")
	if ZebCall.on_paper(sim):
		if plan.has("back") and not ring:
			_pack(sim, str(plan["back"]))
		for port_id: String in touched:
			if sim.is_present(sim.device_of(port_id)):
				ZebCall._tell_cable(sim, str(call["id"]), call["told"], port_id)
		ZebCall.forget_ways(sim)
		return ZebCall.nothing_done(sim, ZebCall._pick(sim, ZebCall._words("did", did)).format(plan["values"])).merged({"asks": false})
	var more: String = ""
	if kind == "address":
		if to == "itself" and ZebSlips.has(sim):
			_do(sim, SetPcAutoCommand.new(from))
			ZebSlips.wake(sim, from)
			plan["values"]["ip"] = Ip.to_text(ZebCall.address(sim, str(call["id"]), from))
			if str(plan["values"]["ip"]) == "":
				did = "asked_nobody"
		elif to == "itself":
			_do(sim, SetPcAutoCommand.new(from))
			plan["values"]["ip"] = Ip.to_text(ZebCall.address(sim, str(call["id"]), from))
			if str(plan["values"]["ip"]) == "":
				did = "asked_nobody"
		else:
			var typed: Dictionary = plan["typed"]
			(call["told"] as Dictionary).erase(ZebSlips.KEEPS + from)
			_do(sim, SetPcAddressCommand.new(from, str(typed["ip"]), str(typed["mask"]), str(typed["gateway"]), str(typed["dns"])))
			# He has read it off the other one, so that is known too.
			if to != "outside":
				ZebCall._mark_address(sim, str(call["id"]), call["told"], to)
		# What he has typed he knows.
		call["told"]["address:" + from] = Ip.to_text(ZebCall.address(sim, str(call["id"]), from))
	elif kind == "restart" and ZebCall.is_host(str(call["id"]), from):
		ZebSlips.wake(sim, from)
	elif kind == "restart":
		_restart(sim, from)
	elif kind in ["stop_lending", "lend"]:
		var lends: RouterNet = sim.dev(ZebCall.device_of(str(call["id"]), from)).nets[0]
		_do(sim, SetDhcpCommand.new(ZebCall.device_of(str(call["id"]), from), kind == "lend", Ip.to_text(lends.ip + 99), Ip.to_text(lends.ip + 149)))
		if ZebSame.is_here(sim):
			ZebSame.note_lends(sim, from)
	elif kind == "new_numbers":
		_new_numbers(sim, from, plan["numbers"])
	elif kind == "open_for":
		_open_for(sim, from, plan["opens"])
	elif kind == "pool_below":
		_do(sim, SetDhcpCommand.new(ZebCall.device_of(str(call["id"]), from), true, str(plan["range"]["first"]), str(plan["range"]["last"])))
		ZebAlone.note_lends(sim, from)
	elif plan.has("box") and sim.device_kind(str(Zeb.info(str(call["id"]))["brings"][plan["box"]])) == "nat_router":
		more = "\n" + str(ZebCall._words("did", "box_router"))
	elif plan.has("back") and not ring:
		_pack(sim, str(plan["back"]))
	if ZebSame.is_here(sim) and kind in ["new_numbers", "address"]:
		more += ZebSame.leftovers(sim, kind, from)
	if ZebSlips.has(sim):
		ZebSlips.keep(sim, held, from if kind in ["restart", "address"] else "")
	if plan.has("gone"):
		more += _without_address(sim)
	var reply: Dictionary = ZebCall.report(sim, ZebCall._pick(sim, ZebCall._words("did", did)).format(plan["values"]) + more, touched, is_blind, could).merged({"asks": false})
	ZebSlips.look_back(sim)
	return reply


# ---------------------------------------------------------------------------
# With a paper, where he can't call

## One line of the paper, for SlipRunner, or what takes it back. {} for one that is not his. See ZebSlips.compiled().
static func do_slip(sim: NetworkSim, _who: String, slip: Dictionary) -> Dictionary:
	var minutes: Dictionary = Zeb.value("minutes")
	var held: Dictionary = ZebSlips.held(sim)
	var undo: Array = []
	var takes: int = 0
	match str(slip.get("does", "")):
		"old_out":
			_old_out(sim)
			undo = [slip.merged({"does": "old_back"}, true)]
			takes = int(minutes["old_out"])
		"new_in":
			_new_in(sim)
			undo = [slip.merged({"does": "new_away"}, true)]
			takes = int(minutes["new_in"])
		"old_back":
			_old_back(sim)
			takes = int(minutes["old_out"])
		"new_away":
			for port_id: String in _with_cable(sim, ZebSlips.new_box(sim)):
				_pull(sim, port_id)
			_pack(sim, ZebSlips._item(sim))
			takes = int(minutes["take_back"])
		"card_on", "pcs_on":
			for thing: String in ZebSlips._machines(sim, "card" if str(slip["does"]) == "card_on" else "pc"):
				ZebSlips.wake(sim, thing)
				takes += int(minutes["off_and_on"])
			return NetCommand.accept().merged({"minutes": takes, "undo": []})
		_:
			return {}
	ZebSlips.keep(sim, held)
	return NetCommand.accept().merged({"minutes": takes, "undo": undo})


static func _with_cable(sim: NetworkSim, device_id: String) -> Array:
	return Array(sim.dev(device_id).port_order).map(func(port: String) -> String: return device_id + "/" + port).filter(func(port_id: String) -> bool: return sim.peer_of(port_id) != "")


## The old box goes out, and its cables hang loose. Which hole each of them was in he remembers.
static func _old_out(sim: NetworkSim) -> void:
	var told: Dictionary = sim.firm.zeb.call["told"]
	for port_id: String in _with_cable(sim, ZebSlips.old_box(sim)):
		told[ZebSlips.HUNG + port_id.get_slice("/", 1)] = sim.peer_of(port_id)
		_pull(sim, port_id)
	if sim.is_present(ZebSlips.new_box(sim)):
		told["gone:" + ZebSlips._box(sim)] = ""


## The new box gets the cables that hang loose, each in the hole with the same name. When none does, the old one is still there with all of them, and he puts
## a cable of his own between the two.
static func _new_in(sim: NetworkSim) -> void:
	var told: Dictionary = sim.firm.zeb.call["told"]
	var old: String = ZebSlips.old_box(sim)
	var fresh: String = ZebSlips.new_box(sim)
	_unpack(sim, ZebSlips._item(sim))
	var loose: bool = false
	for port: String in sim.dev(old).port_order:
		var peer: String = str(told.get(ZebSlips.HUNG + port, ""))
		if peer != "" and sim.peer_of(peer) == "":
			_do(sim, ConnectCableCommand.new(peer, fresh + "/" + port))
			loose = true
	if loose:
		told["gone:" + ZebSlips._box(sim)] = ""
		return
	var hole: String = ZebCall._end(sim, str(sim.firm.zeb.call["id"]), ZebSlips._box(sim))
	if hole != "":
		_do(sim, ConnectCableCommand.new(hole, fresh + "/lan1"))


static func _old_back(sim: NetworkSim) -> void:
	var told: Dictionary = sim.firm.zeb.call["told"]
	told.erase("gone:" + ZebSlips._box(sim))
	for port: String in sim.dev(ZebSlips.old_box(sim)).port_order:
		var peer: String = str(told.get(ZebSlips.HUNG + port, ""))
		if peer != "" and sim.is_present(sim.device_of(peer)) and sim.peer_of(peer) == "":
			_do(sim, ConnectCableCommand.new(ZebSlips.old_box(sim) + "/" + port, peer))


## The old box may have done more than join the cables. He sees it on the screens at once.
static func _without_address(sim: NetworkSim) -> String:
	var id: String = str(sim.firm.zeb.call["id"])
	var told: Dictionary = sim.firm.zeb.call["told"]
	var without: Array = ZebCall.near(sim, id, told).filter(func(thing: String) -> bool: return str(ZebCall.things(id)[thing]["look"]) == "pc" and ZebCall.address(sim, id, thing) < 0 and sim.peer_of(str(ZebCall.ends(sim, id, thing)[0])) != "")
	if without.is_empty():
		return ""
	for thing: String in without:
		ZebCall._mark_address(sim, id, told, thing)
	return "\n" + str(ZebCall._words("did", "no_number" if without.size() == 1 else "no_numbers")).format({"list": " and ".join(PackedStringArray(without.map(func(thing: String) -> String: return ZebCall.called(sim, id, told, thing))))})


## He goes to the other customer. What he has learned he looks at first, and what he has seen before he puts right by himself.
static func _go(sim: NetworkSim, room: String) -> Dictionary:
	var call: Dictionary = sim.firm.zeb.call
	var first: bool = not (call["told"] as Dictionary).has("been:" + room)
	ZebCall._take_time(sim, "ride")
	var lines: Array = ZebCall.arrive(sim, room)
	for line: String in lines:
		ZebCall._say(sim, ZebCall.HIM, line)
	var alone: Dictionary = ZebCall.about(sim)["visits"][room].get("alone", {})
	if not alone.is_empty():
		ZebCall._see_all(sim)
	elif first:
		ZebCall.look_first(sim)
	# He has seen it before, so nobody has to tell him, now or when he comes back to it.
	if alone.is_empty() or ZebCall.room_works(sim, room) or sim.peer_of(str(ZebCall.ends(sim, str(call["id"]), str(alone["from"]))[0])) == str(alone["to"]):
		if str(lines[-1]) != ZebCall._still(sim) and ZebCall.room_works(sim, room):
			ZebCall._say(sim, ZebCall.HIM, ZebCall._still(sim))
		return ZebCall._after(sim, "\n".join(PackedStringArray(lines))).merged({"asks": false})
	var plan: Dictionary = ZebCall.plan(sim, "cable", str(alone["from"]), str(alone["to"]))
	var touched: Array = _touched(sim, plan)
	_cables(sim, plan)
	ZebCall._take_time(sim, "cable")
	var reply: Dictionary = ZebCall.report(sim, "\n".join(PackedStringArray(ZebCall.alone_lines(sim, alone))), touched)
	call["tries"] = int(call["tries"]) - 1  # nobody had to tell him
	for port_id: String in touched:
		if sim.peer_of(port_id) != "":
			call["told"][ZebCall._planned(port_id, sim.peer_of(port_id), "alone")] = ""
	reply["text"] = "\n".join(PackedStringArray(lines)) + "\n" + str(reply["text"])
	return reply.merged({"asks": false})


static func _touched(sim: NetworkSim, plan: Dictionary) -> Array:
	var out: Array = []
	for port_id: String in plan["cut"]:
		out.append_array([port_id, sim.peer_of(port_id)])
	for pair: Array in plan["join"]:
		out.append_array(pair)
	return out


## Pull some cables and put others in. When that makes a ring everything is put back as it was, and this returns false.
static func _cables(sim: NetworkSim, plan: Dictionary) -> bool:
	var pulled: Array = []
	for port_id: String in plan["cut"]:
		if sim.peer_of(port_id) != "":
			pulled.append([port_id, sim.peer_of(port_id)])
			_pull(sim, port_id)
	var made: Array = []
	for pair: Array in plan["join"]:
		if not ZebCall.makes_a_ring(sim, str(pair[0]), str(pair[1])):
			_do(sim, ConnectCableCommand.new(str(pair[0]), str(pair[1])))
			made.append(pair)
			continue
		for done: Array in made:
			_pull(sim, str(done[0]))
		for old: Array in pulled:
			_do(sim, ConnectCableCommand.new(str(old[0]), str(old[1])))
		return false
	return true


static func _pull(sim: NetworkSim, port_id: String) -> void:
	_do(sim, DisconnectCableCommand.new(sim.port_at(port_id).cable_id))


## A box from his bag. It is ours until it is used, and then the customer pays for it. A router asks for its own address and
## hands out others.
static func _unpack(sim: NetworkSim, item: String) -> void:
	var call: Dictionary = sim.firm.zeb.call
	var words: Dictionary = Zeb.info(str(call["id"]))
	var device: NetworkSim.SimDevice = sim.dev(str(words["brings"][item]))
	sim._factory(device)
	device.present = true
	sim._settle()
	var price: int = int(Zeb.item(sim.firm, item)["price"])
	if (call["told"] as Dictionary).has("carried:" + device.id):
		price = 0  # it is the customer's own
	(call["bought"] as Array).append({"item": item, "price": price})
	if not ZebCall.on_paper(sim):
		_pay_for(sim, item, price)
	(call["told"] as Dictionary).erase("bag")
	for thing: String in ZebCall.things(str(call["id"])):
		if ZebCall.device_of(str(call["id"]), thing) == device.id:
			ZebCall._see(call["told"], thing)
			if ZebCall.on_paper(sim):
				for port_id: String in ZebCall.ends(sim, str(call["id"]), thing):
					call["told"]["cable:" + port_id] = ""
	if device.kind == "nat_router":
		_ask_and_lend(sim, device.id)


## A router as he leaves it: it asks for its own address on one side, and lends addresses on the other.
static func _ask_and_lend(sim: NetworkSim, device_id: String) -> void:
	var ip: int = sim.dev(device_id).nets[0].ip
	_do(sim, SetInternetCommand.new(device_id, "auto"))
	_do(sim, SetDhcpCommand.new(device_id, true, Ip.to_text(ip + 99), Ip.to_text(ip + 149)))


## Give one hole in a router a network of its own, with its own addresses and no way to the others, or take it away again.
static func _divide(sim: NetworkSim, port_id: String, apart: bool) -> void:
	var device: NetworkSim.SimDevice = sim.dev(sim.device_of(port_id))
	if not apart:
		_do(sim, RemoveRouterNetCommand.new(device.id, ZebCall._net_at(device, port_id)))
		return
	var start: String = str(Zeb.value("own_net")) % (int(port_id.right(1)) * 10)
	var others: Array = device.nets.map(func(net: RouterNet) -> int: return net.id)
	var fresh: Dictionary = _do(sim, SetRouterNetCommand.new(device.id, 0, {"name": sim.port_label(device, sim.port_name_of(port_id)), "ip": start + "1", "mask": "255.255.255.0", "port": sim.port_name_of(port_id), "dhcp": {"on": true, "first": start + "100", "last": start + "150"}}))
	for other: int in others:
		# A router lets its networks talk to each other until somebody says that they may not.
		_do(sim, SetReachCommand.new(device.id, int(fresh["net_id"]), other, false))


## Another network on the inside of a router. The range it lends from belongs to the old one and stops with it, so that is always set as well. Then everything
## behind it asks anew.
static func _new_numbers(sim: NetworkSim, thing: String, numbers: Dictionary) -> void:
	var device_id: String = ZebCall.device_of(str(sim.firm.zeb.call["id"]), thing)
	_do(sim, SetRouterLanCommand.new(device_id, str(numbers["ip"]), str(numbers["mask"])))
	_do(sim, SetDhcpCommand.new(device_id, true, str(numbers["first"]), str(numbers["last"])))
	if not bool(numbers["on"]):
		_do(sim, SetDhcpCommand.new(device_id, false, str(numbers["first"]), str(numbers["last"])))
	_restart(sim, thing)
	sim.firm.zeb.call["told"]["address:" + thing] = str(numbers["ip"])
	ZebSame.note_lends(sim, thing)


## One port in a router leads to one machine behind it. A line for the same port that leads somewhere else is taken away: only the first one would count.
static func _open_for(sim: NetworkSim, thing: String, opens: Dictionary) -> void:
	var device_id: String = ZebCall.device_of(str(sim.firm.zeb.call["id"]), thing)
	for rule_id: int in ZebSame.old_openings(sim, device_id, int(opens["port"]), str(opens["to_ip"])):
		_do(sim, RemoveRuleCommand.new(device_id, rule_id))
	_do(sim, AddRuleCommand.new(device_id, opens))


static func _pay_for(sim: NetworkSim, item: String, price: int) -> void:
	sim.firm._pay(price, str(Zeb.file()["book"]["box"]).format({"item": Zeb.item(sim.firm, item)["name"], "place": ZebCall.bill_name(sim)}), Firm.ONCE)


static func _pack(sim: NetworkSim, item: String) -> void:
	var call: Dictionary = sim.firm.zeb.call
	var words: Dictionary = Zeb.info(str(call["id"]))
	var device: NetworkSim.SimDevice = sim.dev(str(words["brings"][item]))
	for key: String in (call["told"] as Dictionary).keys():
		if key.contains(device.id) and not key.begins_with("planned:") and not key.begins_with("alone:"):
			(call["told"] as Dictionary).erase(key)
	sim._factory(device)
	device.present = false
	sim._settle()
	for one: Dictionary in (call["bought"] as Array).duplicate():
		if str(one["item"]) == item and not ZebCall.on_paper(sim):
			sim.firm._write(int(one["price"]), str(Zeb.file()["book"]["box_back"]).format({"item": Zeb.item(sim.firm, item)["name"], "place": ZebCall.bill_name(sim)}), Firm.ONCE)
		if str(one["item"]) == item:
			(call["bought"] as Array).erase(one)
	if words.has("visits"):
		call["told"]["bag"] = item


## The power is gone in this one box for a moment. A router hands out its addresses anew.
static func _restart(sim: NetworkSim, thing: String) -> void:
	var device: NetworkSim.SimDevice = sim.dev(ZebCall.device_of(str(sim.firm.zeb.call["id"]), thing))
	for net: RouterNet in device.nets:
		net.leases = {}
		net.renewed = {}
	device.started_day = sim.firm.day
	device.started_at = sim.firm.clock
	sim._settle()


## As GameHost does it: where he stands decides what he can reach, and a command that is refused changes nothing.
static func _do(sim: NetworkSim, command: NetCommand) -> Dictionary:
	sim.who = Zeb.WHO
	var verdict: Dictionary = PlaceRules.check(sim, command)
	if bool(verdict["ok"]):
		verdict = command.validate(sim)
	if bool(verdict["ok"]):
		verdict = NetCommand.accept().merged(command.apply(sim), true)
		sim.after_command(command.type_name())
	else:
		push_error("ZebHands: %s was refused: %s" % [command.type_name(), verdict["text"]])
	sim.who = NetworkSim.PLAYER
	return verdict
