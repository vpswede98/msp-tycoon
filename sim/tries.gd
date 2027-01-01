class_name Tries
extends RefCounted
## Customers who try to get in to their machines, from their own places and through every door
## they need, and strangers who should not get in. Micke also tries from his laptop in the garage.
##
## The connections are NetworkSim's own. Here is who makes them, and what it means that they work.

## The connection that stops a customer who tries from home now, or {} when they get in.
static func stopped_at_door(sim: NetworkSim, customer: String) -> Dictionary:
	for door: Dictionary in sim.firm.customers.doors(customer):
		var tried: Dictionary = _from_home(sim, customer, door, sim.firm.customers.size_of(customer))
		if str(tried["code"]) != "OK":
			return tried
	return {}


## Each way in this customer needs, tried now, ending with the first that fails.
static func _ways_in(sim: NetworkSim, customer: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for door: Dictionary in sim.firm.customers.doors(customer):
		out.append(_from_home(sim, customer, door, sim.firm.customers.size_of(customer)))
		if str(out[-1]["code"]) != "OK":
			break
	return out


## Which rule in the list would have led this customer to their own machine at this address, had
## another one not come before it, or 0.
static func _own_rule_below(sim: NetworkSim, customer: String, used: int, proto: String, port: int) -> int:
	var gate: NetworkSim.SimDevice = IspLines._gate(sim)
	for place: int in gate.rules.size():
		var rule: Dictionary = gate.rules[place]
		if str(rule["action"]) == FirewallRule.ALLOW and FirewallRule.misses(rule, Ip.to_text(sim.home_address(customer)), Walk._outside_of(gate, used), proto, port).is_empty() \
				and sim.hosting.machines().any(func(own: NetworkSim.SimDevice) -> bool: return own.customer == customer and Ip.to_text((own.ports[own.port_order[0]] as NetworkSim.SimPort).ip) == str(rule["to_ip"])):
			return place + 1
	return 0


## The other one of our addresses, when a rule there leads this customer to their own machine
## already and they only have to be told to use it, or "".
static func _own_door_elsewhere(sim: NetworkSim, customer: String, used: int, proto: String, port: int) -> String:
	var gate: NetworkSim.SimDevice = IspLines._gate(sim)
	for ip: int in sim.own_addresses():
		var rule: Dictionary = FirewallRule.deciding(gate.rules, Ip.to_text(sim.home_address(customer)), Walk._outside_of(gate, ip), proto, port)
		if ip == used or str(rule.get("action", "")) != FirewallRule.ALLOW:
			continue
		for own: NetworkSim.SimDevice in sim.hosting.machines():
			if own.customer == customer and Ip.to_text((own.ports[own.port_order[0]] as NetworkSim.SimPort).ip) == str(rule["to_ip"]):
				return Ip.to_text(ip)
	return ""


## True when a customer has ended up on a machine that is not theirs. A machine nobody has
## yet will do for Micke, who puts his forum on it. For the others there is nothing on it.
static func _is_wrong_machine(sim: NetworkSim, answerer: String, customer: String, code: String) -> bool:
	var machine: NetworkSim.SimDevice = sim.hosting.machine(answerer)
	if machine == null or machine.customer == customer:
		return false
	if machine.customer.is_empty():
		return customer != Customers.MICKE
	return code == "OK"


static func _is_big_enough(machine: NetworkSim.SimDevice, size: Dictionary) -> bool:
	return machine.memory >= int(size["memory"]) and machine.disk >= int(size["disk"])


## Micke tries his machine: from his laptop while he is in the garage, from home once he
## has left. Returns every connection he made, ending with the first that failed.
static func ask_micke(sim: NetworkSim) -> Array[Dictionary]:
	var customers: Customers = sim.firm.customers
	if customers.visit != "here":
		return _ask_from_home(sim, Customers.MICKE)
	var target: int = (micke_machine(sim).ports[Hosting.PORT] as NetworkSim.SimPort).ip
	var inside: Dictionary = sim._connect_into(TraceWords._blank_connect(sim, NetworkSim.LAPTOP, Ip.to_text(target), sim.hosting.service_port("ssh"), "tcp"), NetworkSim.LAPTOP, target,
			customers.size_of(Customers.MICKE), Customers.MICKE)
	if str(inside["code"]) == "OK":
		_install_forum(sim, inside)
		customers.come_to("inside")
		customers.tick(Customers.JOB_INSIDE, sim.firm.day)
	return [inside]


## A customer tries. Returns every connection that was made, ending with the first that failed.
static func ask_customer(sim: NetworkSim, customer: String) -> Array[Dictionary]:
	return ask_micke(sim) if customer == Customers.MICKE else _ask_from_home(sim, customer)


static func _ask_from_home(sim: NetworkSim, customer: String) -> Array[Dictionary]:
	if int(sim.firm.customers.of(customer)["name_ip"]) < 0:
		sim.point_name(customer)
	var tries: Array[Dictionary] = _tries_from_home(sim, customer, true)
	if str(tries[-1]["code"]) == "OK":
		if sim._is_private(customer) and not sim.firm.customers.has_come_to("reached", customer):
			sim.firm.customers.of(customer)["beside"] = _whose_door(sim, customer)
		sim.firm.customers.come_to("reached", customer, sim.firm.day)
		if customer == Customers.MICKE:
			sim.firm.customers.tick(Customers.JOB_REACHED, sim.firm.day)
		sim.firm.customers.note_worked(customer, sim.firm.day, true)
	return tries


## At the end of a day everyone who has got in before tries again. The first day somebody
## cannot, they write about it, and it is on the next day that the mail is read.
static func _try_everyone(sim: NetworkSim) -> Array[Dictionary]:
	var happened: Array[Dictionary] = []
	for customer: String in sim.firm.customers.ids():
		if not sim.firm.customers.has_come_to("reached", customer) or Bill.is_quiet(sim, customer):
			continue
		var code: String = str(_tries_from_home(sim, customer, false)[-1]["code"])
		if code == "OK":
			happened.append_array(sim.firm.customers.note_worked(customer, sim.firm.day + 1, false))
		else:
			happened.append_array(sim.firm.customers.note_failed(customer, code, sim.firm.day + 1))
	return happened


## Every door the customer needs, one after the other, until one fails. `wish` counts what
## they have asked for lately as well. Where nobody else may get in, a stranger tries last,
## and is only in the list when that worked.
static func _tries_from_home(sim: NetworkSim, customer: String, wish: bool) -> Array[Dictionary]:
	var is_micke: bool = customer == Customers.MICKE
	var person: Dictionary = sim.firm.customers.of(customer)
	if is_micke:
		person["ssh"] = false
		person["web"] = false
	var tries: Array[Dictionary] = []
	for door: Dictionary in sim.firm.customers.doors(customer):
		var tried: Dictionary = _from_home(sim, customer, door, sim.firm.customers.size_of(customer, wish))
		NameMemory.note(sim, customer, tried)
		tries.append(tried)
		if str(tried["code"]) != "OK":
			return tries
		if is_micke and int(door["inside"]) == sim.hosting.service_port("ssh"):
			person["ssh"] = true
			_install_forum(sim, tried)
		elif is_micke:
			person["web"] = true
		if sim._is_private(customer):
			var stranger: Dictionary = _stranger_at(sim, customer, door)
			# Who is sent to somebody else's machine has not got in to this one.
			if str(stranger["code"]) != "OK" or _end_of(stranger) != _end_of(tried):
				continue
			tries.append(_let_strangers_in(sim, stranger, customer, door))
			return tries
	return tries


## The device a connection that worked ended at.
static func _end_of(result: Dictionary) -> String:
	var forward: Array = result["forward"] as Array
	return str((forward[forward.size() - 1] as Dictionary)["device"])


## The machine Micke tries from inside: the newest running one that is big enough. With
## none running, the newest big one that is stopped, and with only small ones the newest
## of those. Null when there is none he could have at all.
static func micke_machine(sim: NetworkSim) -> NetworkSim.SimDevice:
	var size: Dictionary = sim.firm.customers.size_of(Customers.MICKE)
	var best: NetworkSim.SimDevice = null
	var best_rank: int = -1
	for machine: NetworkSim.SimDevice in sim.hosting.machines():
		if not machine.customer in ["", Customers.MICKE]:
			continue
		var rank: int = (2 if _is_big_enough(machine, size) else 0) + (1 if machine.on else 0)
		if rank >= best_rank:
			best = machine
			best_rank = rank
	return best


## Micke puts his forum on the machine he got in on, and it is his from then on.
static func _install_forum(sim: NetworkSim, result: Dictionary) -> void:
	var forward: Array = result["forward"] as Array
	var reached: NetworkSim.SimDevice = sim.hosting.machine(str((forward[forward.size() - 1] as Dictionary)["device"]))
	if reached != null:
		reached.customer = Customers.MICKE
		reached.web = true


## One connection from a customer's own place, by name.
static func _from_home(sim: NetworkSim, customer: String, door: Dictionary, size: Dictionary) -> Dictionary:
	var home: String = str(sim.firm.customers.of(customer)["home"])
	var target: int = NameMemory.where_from(sim, customer)
	var result: Dictionary = TraceWords._blank_connect(sim, home, Ip.to_text(target), int(door["port"]), str(door["proto"]))
	result["name"] = str(sim.firm.customers.info("host_name", customer))
	result["resolved"] = Ip.to_text(target)
	var own: Array[int] = sim.own_addresses()
	if own.is_empty() or own.has(target):
		return sim._connect_into(result, home, target, size, customer)
	var values: Dictionary = sim._start_values(home, Ip.to_text(target))
	values["name"] = result["name"]
	values["resolved"] = result["resolved"]
	values["current"] = Ip.to_text(own[0])
	var variant: String = ""
	if target == Ip.parse(str(sim.firm.customers.info("name_first", customer))):
		variant = "never"
	elif target == Ip.parse(sim.firm.extra_address()):
		variant = "second"
	result["internet"] = true
	result["forward"] = [
		TraceWords._hop(sim._dev(home), "", "", DeviceNames.fill(str(sim._hop_texts.get("name_answer", "")), values), true, "name_answer"),
		TraceWords._hop(sim._dev(NetworkSim.ISP), "", "", TraceWords._code_text(sim, "NAME_POINTS_ELSEWHERE", "hop", values, variant), false, "NAME_POINTS_ELSEWHERE"),
	]
	return sim._finish(result, "NAME_POINTS_ELSEWHERE", NetworkSim.ISP, "", values, variant, false)


## The same door, tried by somebody the customer has never heard of.
static func _stranger_at(sim: NetworkSim, customer: String, door: Dictionary) -> Dictionary:
	var stranger: String = str(sim.firm.customers.value("unknown_visitor"))
	var target: int = int(sim.firm.customers.of(customer)["name_ip"])
	var result: Dictionary = TraceWords._blank_connect(sim, stranger, Ip.to_text(target), int(door["port"]), str(door["proto"]))
	result["name"] = str(sim.firm.customers.info("host_name", customer))
	result["resolved"] = Ip.to_text(target)
	return sim._connect_into(result, stranger, target, {})


## Whose machine answers a stranger who tries this customer's address and port. "" when nobody's does.
static func _whose_door(sim: NetworkSim, customer: String) -> String:
	for door: Dictionary in sim.firm.customers.doors(customer):
		var stranger: Dictionary = _stranger_at(sim, customer, door)
		if str(stranger["code"]) != "OK":
			continue
		for machine: NetworkSim.SimDevice in sim.hosting.machines():
			if machine.id == _end_of(stranger) and str(machine.customer) != customer:
				return str(machine.customer)
	return ""


## Turn a stranger's connection that worked into what is wrong with that: which rule in
## the router's list it came in by, and what should stand there instead.
static func _let_strangers_in(sim: NetworkSim, result: Dictionary, customer: String, door: Dictionary) -> Dictionary:
	var stranger: String = str(result["from"])
	var forward: Array = result["forward"] as Array
	var last: Dictionary = forward[forward.size() - 1] as Dictionary
	var source: int = ((sim._outside[stranger] as NetworkSim.SimDevice).ports["eth0"] as NetworkSim.SimPort).ip
	var values: Dictionary = sim._start_values(stranger, str(result["target"]))
	values.merge({
		"device": last["name"], "who": sim.firm.customers.who_tries(customer), "stranger": Ip.to_text(source),
		"door": TraceWords._door_text(sim, str(door["proto"]), int(door["port"])), "proto": str(door["proto"]).to_upper(), "number": int(door["port"]),
		"only_from": Ip.to_text(sim.home_address(customer)),
		"rule": TraceWords._rule_text(sim, IspLines._gate(sim), FirewallRule.deciding(IspLines._gate(sim).rules, Ip.to_text(source),
				Walk._outside_of(IspLines._gate(sim), Ip.parse(str(result["target"]))), str(door["proto"]), int(door["port"]))),
	}, true)
	TraceWords._rewrite(last, "OPEN_TO_STRANGERS", TraceWords._code_text(sim, "OPEN_TO_STRANGERS", "hop", values), false)
	return sim._finish(result, "OPEN_TO_STRANGERS", str(last["device"]), "", values, "", false)
