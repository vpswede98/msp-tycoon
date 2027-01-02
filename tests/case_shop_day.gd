extends "res://tests/case_spring.gd"
## Base for the tests of the Wednesday at Barometerboden. shop("malin") gives a host on the morning of 28 January, with whoever is asked for along, or "nobody".

const OLD := "203.0.113.147"
const LATE := 1440


func shop(who: String = "malin") -> GameHost:
	spring_opened()
	var key: String = "shop_" + who
	if not _kept.has(key):
		var h: GameHost = on("letters", who)
		answers_letters(h, "no", "wait")
		if who == "nobody":
			does(h, SkipNoteCommand.new())
		else:
			does(h, HangNoteCommand.new())
			until(h, "chairs")
			if who == "marita":
				# She only writes when none of the first three was taken.
				go(h, "office")
				does(h, HireCommand.new("nobody"))
				until(h, "chairs")
			to_before(h, who)
		until(h, "shop")
		calls_up(h, "shop")
		calls_up(h, "shop", "first")
		for _day: int in 12:
			if not day(h).is_empty():
				break
			does(h, EndDayCommand.new())
		equal(day(h).get("stage", "nothing"), "today", "the morning has come")
		equal(h._sim.firm.staff.hired, "" if who == "nobody" else who, "and it is %s who works here" % who)
		_kept[key] = JSON.stringify(h.to_save())
	var out: GameHost = host()
	check(out.load_save(JSON.parse_string(_kept[key]) as Dictionary), "the morning loads")
	return out


## The state in the rules.
func day(h: GameHost) -> Dictionary:
	return h._sim.firm.spring.shop_day


func works(h: GameHost, what: String, by: String = "you", how: String = "") -> Dictionary:
	return does(h, ShopWorkCommand.new(what, how, by))


func stops(h: GameHost, what: String, code: String, by: String = "you", how: String = "") -> void:
	refuses(h, ShopWorkCommand.new(what, how, by), code)


func refuses(h: GameHost, command: NetCommand, code: String) -> void:
	var reply: Dictionary = h.submit(command)
	equal(str(reply.get("code", "OK")), code, "%s is refused" % command.type_name())
	check(str(reply.get("text", "")).contains(" ") and not str(reply.get("text", "")).contains("{"), "and says why: %s" % reply.get("text", ""))


func faults(h: GameHost) -> Array:
	return ShopEnd.faults(h._sim).map(func(one: Dictionary) -> String: return str(one["id"]))


func until_free(h: GameHost) -> void:
	if not (day(h)["own"] as Dictionary).is_empty():
		works(h, "wait", "you", "them")


## The machines and the ways in, as somebody of ours makes them. With nobody employed the test does it as Jocke would, without the time it takes.
func built(h: GameHost) -> void:
	if str(day(h)["with"]) != "":
		works(h, "machines", "ours", "server")
		until_free(h)
		works(h, "ways", "ours")
		until_free(h)
	else:
		equal(ShopHands.machines(h._sim, "server"), "machines", "there is room")
		equal(ShopHands.ways(h._sim), "ways", "they can be reached")
	h._sim.after_command("add_rule")


## The morning until everything can be copied: whoever is with us makes the machines while the player copies to the disk.
func copied(h: GameHost) -> void:
	does(h, ShopDriveCommand.new("table"))
	works(h, "machines", "ours", "server")
	works(h, "out")
	until_free(h)
	works(h, "ways", "ours")
	until_free(h)
	works(h, "fetch", "ours")
	until_free(h)
	works(h, "in", "ours")
	until_free(h)


## The same as somebody of ours makes, by the player alone at the server: three machines on a network of their own, the second address, and a door for each.
func by_hand(h: GameHost) -> void:
	var gate: String = IspLines._gate(h._sim).id
	var net: Dictionary = ShopHands._net_for(h._sim, NetworkSim.SERVER)
	for owner: String in ShopDay.OWNERS:
		var size: Dictionary = ShopDay.value("machines")[owner]
		does(h, CreateMachineCommand.new(ShopDay.words("machine_names")[owner], int(size["memory"]), int(size["disk"]), str(size["system"]), Ip.to_text(ShopHands._free_address(h._sim, net)), Ip.to_text(int(net["mask"])),
				Ip.to_text(int(net["router"])), owner, int(net["tag"]), NetworkSim.SENDER, NetworkSim.SERVER, ShopHands._nic_of(h._sim, NetworkSim.SERVER)))
		does(h, SetMachinePowerCommand.new(ShopDay.machine_of(h._sim, owner).id, true))
	_own_net(h, gate, int(net["tag"]))
	if h._sim.firm.extra_state() == "none":
		does(h, OrderExtraAddressCommand.new())
	if h._sim.dev(gate).extra_ip < 0:
		does(h, SetExtraAddressCommand.new(gate, h._sim.firm.extra_address()))
	for owner: String in ShopDay.OWNERS:
		_door(h, gate, owner)


func _own_net(h: GameHost, gate: String, tag: int) -> void:
	var port: String = ShopHands._managed_port(h._sim, NetworkSim.SERVER)
	if port == "" or tag == 0:
		return
	var own: Dictionary = ShopDay.value("own_net")
	var switch_id: String = h._sim.device_of(port)
	var to_router: String = ShopHands._port_to(h._sim, switch_id, h._sim.dev(gate), h._sim.port_at(port).vlan)
	does(h, SetVlanCommand.new(switch_id, tag, str(own["name"])))
	for through: String in [port, to_router]:
		var it: NetworkSim.SimPort = h._sim.port_at(through)
		if not it.trunk or not it.allowed.is_empty() and not it.allowed.has(tag):
			does(h, SetPortVlanCommand.new(switch_id, h._sim.port_name_of(through), "trunk", it.vlan, (it.allowed if it.trunk else [it.vlan]) + [tag]))
	does(h, SetRouterNetCommand.new(gate, 0, {"name": str(own["name"]), "ip": str(own["ip"]), "mask": str(own["mask"]), "port": h._sim.port_name_of(h._sim.peer_of(to_router)), "tag": tag}))
	var nets: Array = h._sim.dev(gate).nets
	for one: RouterNet in nets.filter(func(each: RouterNet) -> bool: return each.tag == tag):
		for other: RouterNet in nets:
			if other != one and (one.reach.has(other.id) or other.reach.has(one.id)):
				does(h, SetReachCommand.new(gate, one.id, other.id, false))
				does(h, SetReachCommand.new(gate, other.id, one.id, false))


## Let in on the first of our addresses where the port isn't open to everybody already. The list only from the packing room.
func _door(h: GameHost, gate: String, owner: String) -> void:
	var is_list: bool = owner == ShopDay.LIST
	var inside: int = int(ShopDay.value("port"))
	var port: int = ShopWork.LIST_PORT if is_list else inside
	for outside_nr: int in range(1, IspLines.own_addresses(h._sim).size() + 1):
		if h._sim.dev(gate).rules.any(func(rule: Dictionary) -> bool: return int(rule["outside"]) == outside_nr and int(rule["port"]) in [0, port] and str(rule["from"]) == FirewallRule.ANY and str(rule["action"]) == FirewallRule.ALLOW):
			continue
		does(h, AddRuleCommand.new(gate, {"from": Ip.to_text(ShopDay.old_address()) if is_list else FirewallRule.ANY, "outside": outside_nr, "proto": "tcp", "port": port,
				"to_ip": Ip.to_text(h._sim.port_address(ShopDay.machine_of(h._sim, owner).id + "/" + Hosting.PORT)), "to_port": inside}))
		return


func outside(h: GameHost, owner: String) -> String:
	for address: int in IspLines.own_addresses(h._sim):
		if ShopClock.answers(h._sim, "net:unknown", address) == ShopDay.machine_of(h._sim, owner).id:
			return Ip.to_text(address)
	return ""


func name_all(h: GameHost, minutes: int = 0) -> void:
	for owner: String in ShopDay.SHOPS:
		does(h, ShopNameCommand.new(owner, outside(h, owner), minutes))


func keeps(h: GameHost, minutes: int) -> void:
	for owner: String in ShopDay.SHOPS:
		does(h, ShopNameCommand.new(owner, "", minutes))


## Every order is there once, in one place or lost, up to the minute that everything has been counted to.
func orders_are_right(h: GameHost, about: String = "") -> void:
	var its: Dictionary = day(h)
	var come: Array = (its["orders"] as Array).map(func(one: Dictionary) -> String: return str(one["id"]))
	for id: String in come:
		equal(come.count(id), 1, "%s once %s" % [id, about])
	for order: Dictionary in ShopDay.value("orders"):
		if ShopClock.order_minute(its, order) <= int(its["ran"]):
			check(come.has(str(order["id"])), "%s is counted %s" % [order["id"], about])


func kr_lost(h: GameHost) -> int:
	return ShopClock.sum(ShopClock.lost_since(day(h), 0))
