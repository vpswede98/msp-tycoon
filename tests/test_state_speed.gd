extends "res://tests/case_zeb.gd"
## The state is read after every command, so what has not changed is not worked out again. This counts work and never time: what is kept is the very same
## thing the next time somebody asks, and it is made anew when one of the things it is made of has changed.


## Counts how often everything is read.
class Counted extends NetworkSim:
	var reads: int = 0

	func get_state() -> Dictionary:
		reads += 1
		return super()


## Zeb is on the phone from the driving school, and is done at the florist's.
func _done_at_florist() -> GameHost:
	return on_phone("driving")


func _drawing(h: GameHost) -> Dictionary:
	return h.get_state()["firm"]["zeb"]["drawings"]["florist"]


func _fresh(h: GameHost) -> Dictionary:
	return ZebCall.finished_drawing(h._sim, "florist", _told(h))


func _told(h: GameHost) -> Dictionary:
	return h._sim.firm.zeb.done[0]["told"]


func test_a_finished_call_is_drawn_once() -> void:
	var h: GameHost = _done_at_florist()
	var first: Dictionary = _drawing(h)
	equal(first, _fresh(h), "what is kept is what would be drawn")
	check(is_same(first, _drawing(h)), "two states in a row have the same drawing")
	does(h, AskZebCommand.new("customer", "changed", ""))
	check(is_same(first, _drawing(h)), "a question at the driving school does not draw the florist's again")
	does(h, EndDayCommand.new())
	check(is_same(first, _drawing(h)), "and neither does another day")


## One thing at a time that a drawing goes by: after each of them it is what would be drawn now, and when it is put back it is as it was.
func test_a_finished_call_is_drawn_again_when_something_there_changes() -> void:
	var h: GameHost = _done_at_florist()
	var sim: NetworkSim = h._sim
	var told: Dictionary = _told(h)
	var before: Dictionary = _drawing(h)
	var till: NetworkSim.SimDevice = sim.dev("f_till")
	var box: NetworkSim.SimDevice = sim.dev("f_box")
	told["address:f_till"] = ""
	told["address:f_box"] = ""
	told["lamps:f_box"] = ""
	_is_new(h, before, "what he has told")
	var port: NetworkSim.SimPort = till.ports[till.port_order[0]]
	for one: Array in [
			[till, "auto", not till.auto, "how it gets its address"], [till, "dead", true, "a dead computer"], [till, "present", false, "a computer that is gone"], [box, "stored", true, "a box that is put away"],
			[port, "ip", Ip.parse("10.9.8.7"), "the address of a computer"], [box.nets[0], "ip", Ip.parse("10.9.8.1"), "the address of the router"], [box, "net_limit", 2, "a box with several networks"]]:
		var was: Variant = one[0].get(one[1])
		before = _drawing(h)
		one[0].set(one[1], one[2])
		if one[1] == "net_limit":
			equal(_drawing(h), _fresh(h), one[3])  # it is seen on a hole that has a network to itself
		else:
			_is_new(h, before, one[3])
		one[0].set(one[1], was)
		equal(_drawing(h), before, "%s, put back" % one[3])
	before = _drawing(h)
	var end: String = "f_till/" + till.port_order[0]
	var other: String = sim.peer_of(end)
	sim.disconnect_cable(port.cable_id)
	_is_new(h, before, "a cable that is pulled")
	sim.connect_cable(end, other)
	equal(_drawing(h)["lines"], before["lines"], "the cable is back")
	before = _drawing(h)
	sim.firm.zeb.call["id"] = "florist"
	sim.firm.zeb.call["paper"] = ZebCall.DRAWN
	equal(ZebCall.kept_drawing(sim, "florist", told), ZebCall.finished_drawing(sim, "florist", told), "while he is there again with a paper")
	check(ZebCall.kept_drawing(sim, "florist", told) != before, "and that shows on it")


func _is_new(h: GameHost, before: Dictionary, what: String) -> void:
	var now: Dictionary = _drawing(h)
	equal(now, _fresh(h), what)
	check(now != before, "%s shows on the drawing" % what)


## A drawing is made again when one of the things at the place has changed. So nothing may stand there that is not one of the things.
func test_everything_that_stands_there_is_a_thing() -> void:
	for id: String in Zeb.order():
		var things: Array = ZebCall.things(id).keys().map(func(thing: String) -> String: return ZebCall.device_of(id, thing))
		for facts: Dictionary in Sites.read_all()[id]["devices"]:
			check(things.has(str(facts["id"])), "%s stands at %s and is no thing in the call" % [facts["id"], id])


func test_how_a_place_is_doing_is_worked_out_once() -> void:
	var h: GameHost = _done_at_florist()
	for site: String in [OutWork.CLINIC, OutWork.OFFICE]:
		var first: Dictionary = h._sim.how_site(site)
		check(is_same(first, h._sim.how_site(site)), site + ": the same one for everybody")
		equal(h.get_state()["firm"][site].keys().filter(func(key: String) -> bool: return first.has(key) and h.get_state()["firm"][site][key] != first[key]), [], site + ": the state has it")
		h._sim._settle()
		check(not is_same(first, h._sim.how_site(site)), site + ": worked out again when something has changed")
		equal(h._sim.how_site(site), first, site + ": and nothing had")


## Whoever gets a part of what is kept cannot change it for the others.
func test_what_is_shared_is_locked() -> void:
	var h: GameHost = _done_at_florist()
	for shared: Dictionary in [_drawing(h), h._sim.how_site(OutWork.CLINIC), h._sim.how_site(OutWork.OFFICE), h._sim._how_apart()]:
		check(_is_locked(shared), "locked all the way in")
		check(not (shared.duplicate(true) as Dictionary).is_read_only(), "a copy is not")
	check(not h.get_state().is_read_only() and not (h.get_state()["firm"][OutWork.CLINIC] as Dictionary).is_read_only(), "the state itself is a new one every time")


func _is_locked(value: Variant) -> bool:
	if value is Dictionary:
		return (value as Dictionary).is_read_only() and (value as Dictionary).values().all(_is_locked)
	if value is Array:
		return (value as Array).is_read_only() and (value as Array).all(_is_locked)
	return true


func test_a_file_is_read_once() -> void:
	var one: NetworkSim = NetworkSim.new(1)
	var other: NetworkSim = NetworkSim.new(2)
	check(is_same(one._balance, other._balance) and is_same(one.firm._shop, other.firm._shop) and is_same(one._error_texts, other._error_texts), "two games share what stands in the files")
	check(not is_same(one._sites, other._sites), "the list of places is a list of their own")


## Going home asks for everything once before the day passes and once on the evening it comes to, however many questions there are about it.
func test_going_home_reads_everything_twice() -> void:
	var sim := Counted.new(1)
	check(sim.load_save(SaveFile.migrate(_done_at_florist().to_save())), "it loads")
	var command := EndDayCommand.new(sim.firm.day + 1)
	check(bool(command.validate(sim)["ok"]), "he can go home")
	sim.reads = 0
	command.apply(sim)
	check(sim.reads <= 2, "read %d times" % sim.reads)


func test_a_date_is_the_same_the_second_time() -> void:
	for day: int in range(-40, 800, 7):
		var first: Dictionary = GameDate.of(day).duplicate()
		var is_free: bool = GameDate.is_holiday(day)
		equal(GameDate.of(day), first, "day %d" % day)
		equal(GameDate._civil(GameDate._start() + day), GameDate._count_up_to(GameDate._start() + day), "day %d is counted right" % day)
		equal(is_free, GameDate._falls_on_a_holiday(day), "day %d is a holiday or not" % day)


## Everybody who can ask who hears them: [device, port, network or null].
func _askers(sim: NetworkSim) -> Array:
	var out: Array = []
	for device: NetworkSim.SimDevice in Array(sim._device_order).map(func(id: String) -> NetworkSim.SimDevice: return sim.dev(id)) + sim.hosting.machines():
		for port_name: String in device.port_order:
			var nets: Array = device.nets.filter(func(net: RouterNet) -> bool: return sim.net_ports(device, net).has(port_name)) if port_name != NetworkSim.WAN else []
			for net: RouterNet in nets if not nets.is_empty() else [null]:
				out.append([device, port_name, net])
	return out


## Who hears whom, for every device from every port, asked plainly or with what is kept.
func _all_ways(sim: NetworkSim, keep: bool) -> Dictionary:
	var out: Dictionary = {}
	var was: bool = Wires.remember(sim, keep)
	for one: Array in _askers(sim):
		for how: Array in [[false, false], [true, false], [false, true]]:
			out["%s/%s %s %s" % [one[0].id, one[1], one[2].id if one[2] != null else 0, how]] = Wires.segment(sim, one[0], one[1], one[2], how[0], how[1])
	Wires.remember(sim, was)
	return out


## The way back is only looked for where it can be another one than the way there. Here it is looked for everywhere: who is said to be heard and is not, or
## the other way round. Switches, wall sockets and fibre boxes have no address, so nobody asks for them.
func _wrong_about_the_way_back(sim: NetworkSim) -> Array:
	var out: Array = []
	var was: bool = Wires.remember(sim, true)
	for one: Array in _askers(sim):
		var device: NetworkSim.SimDevice = one[0]
		if device.kind in ["switch", "panel", "fibrebox"]:
			continue
		for dark: bool in [false, true]:
			for entry: Dictionary in Wires.segment(sim, device, one[1], one[2], false, dark):
				var other: NetworkSim.SimDevice = sim.dev(entry["device"])
				var is_heard: bool = device.outside or other.outside or Wires.segment(sim, other, entry["port"], sim.net_of(other, entry["net"]), false, dark).any(func(back: Dictionary) -> bool:
					return back["device"] == device.id and (back["net"] == one[2].id if one[2] != null else back["port"] == one[1]))
				if Wires.hears_back(sim, device, one[1], one[2], entry, dark) != is_heard:
					out.append("%s/%s and %s, dark %s: %s" % [device.id, one[1], other.id, dark, is_heard])
	Wires.remember(sim, was)
	return out


## Agneta has written, so that everything there is up to then is there: the servers, two networks, the office, the sawmill and the school.
func test_what_is_kept_of_who_hears_whom_goes_when_something_changes() -> void:
	var h: GameHost = asked_by_school()
	var sim: NetworkSim = h._sim
	# Whatever is in the first hole of the server's switch is in VLAN 20, and so is the first machine on the server. What the server sends has a tag.
	var hole: String = sim.peer_of("server/eth0")
	var its_switch: NetworkSim.SimDevice = sim.dev(sim.device_of(hole))
	check(its_switch.managed, "%s has VLANs" % hole)
	var trunk: NetworkSim.SimPort = sim.port_at(hole)
	trunk.trunk = true
	trunk.vlan = 1
	trunk.allowed.assign([20])
	_first_hole(its_switch, trunk).vlan = 20
	sim.hosting.machines()[0].vlan = 20
	var before: Dictionary = _all_ways(sim, false)
	check(_all_ways(sim, true) == before, "what is kept is what is found")
	var kept: Dictionary = sim._ways
	check(not kept.is_empty() and _all_ways(sim, true) == before and is_same(kept, sim._ways), "nothing has changed, so nothing is thrown away")
	for one: Array in _changes(h, its_switch, trunk):
		var undo: Variant = (one[1] as Callable).call()
		var now: Dictionary = _all_ways(sim, false)
		check(now != before or one.has("quiet"), "%s: somebody hears somebody else" % one[0])
		check(_all_ways(sim, true) == now, "%s: what was kept is gone" % one[0])
		equal(_wrong_about_the_way_back(sim), [], "%s: the way back" % one[0])
		(undo as Callable).call()
		check(_all_ways(sim, true) == before, "%s: and again when it is put back" % one[0])


## One thing each. What makes the change gives back what undoes it. A quiet one makes no difference with these cables.
func _changes(h: GameHost, vlan_switch: NetworkSim.SimDevice, trunk: NetworkSim.SimPort) -> Array:
	var sim: NetworkSim = h._sim
	var firm_now: Firm = sim.firm
	var sets := func(what: Variant, key: String, value: Variant) -> Callable:
		var was: Variant = what[key]
		what[key] = value
		return func() -> void: what[key] = was
	var many: NetworkSim.SimDevice = _one_with(sim, func(one: NetworkSim.SimDevice) -> bool: return one.nets.size() > 1)
	var plain: NetworkSim.SimPort = _first_hole(vlan_switch, trunk)
	var machine: NetworkSim.SimDevice = sim.hosting.machines()[0]
	var night: Dictionary = {"state": NightGuest.STATES[0], "off": [vlan_switch.id]}
	return [
		["a cable that is pulled", func() -> Callable:
			var number: int = plain.cable_id
			var ends: Dictionary = sim._cables[number]
			sim.disconnect_cable(number)
			return func() -> void: _put_back(sim, ends)],
		["a trunk with a VLAN of its own", sets.bind(trunk, "vlan", 20)],
		["a switch that is dead", sets.bind(vlan_switch, "dead", true)],
		["a port in another VLAN", sets.bind(plain, "vlan", 77)],
		["a trunk that is none any more", sets.bind(trunk, "trunk", false)],
		["a trunk that carries nothing", sets.bind(trunk, "allowed", trunk.allowed.slice(0, 0))],
		["a network with another tag", sets.bind(many.nets[1], "tag", 78)],
		["a router with one network", sets.bind(many, "net_limit", 1), "quiet"],
		["a machine in another VLAN", sets.bind(machine, "vlan", 79)],
		["a machine on another server", sets.bind(machine, "info", {"host": Hosting.SECOND, "nic": Hosting.PORT})],
		["the lamp's socket", sets.bind(firm_now.care, "lamp", {"off": vlan_switch.id})],
		["somebody pulled a plug at night", sets.bind(firm_now.care, "night", night)],
		["the night without power", func() -> Callable:
			var was: Array = [firm_now.night_call.state, firm_now.night_call.plugs]
			firm_now.night_call.state = NightCall.ON
			firm_now.night_call.plugs = {vlan_switch.id: false}
			return func() -> void:
				firm_now.night_call.state = was[0]
				firm_now.night_call.plugs = was[1]],
		["somebody of ours is at the school", sets.bind(sim.people, NetworkSim.PLAYER, SchoolDay.SITE)],
		["a line that is not there yet", sets.bind(firm_now.lines[SchoolDay.SITE], "state", "ordered")],
	]


## The first one with a cable that is not the trunk.
func _first_hole(on: NetworkSim.SimDevice, trunk: NetworkSim.SimPort) -> NetworkSim.SimPort:
	return on.ports.values().filter(func(port: NetworkSim.SimPort) -> bool: return port.cable_id >= 0 and port != trunk)[0]


func _one_with(sim: NetworkSim, fits: Callable) -> NetworkSim.SimDevice:
	for id: String in sim._device_order:
		if fits.call(sim.dev(id)):
			return sim.dev(id)
	return null


## The same cable with the same number, as if it had never been pulled.
func _put_back(sim: NetworkSim, ends: Dictionary) -> void:
	sim._cables[ends["id"]] = ends
	for end: String in [ends["a"], ends["b"]]:
		sim.port_at(end).cable_id = ends["id"]


## Somebody who does anything the game lets them do, and after every command what is kept is what would be found.
func test_what_is_kept_holds_whatever_is_done() -> void:
	var h: GameHost = asked_by_school()
	var player: RefCounted = (load("res://tests/save_player.gd") as GDScript).new()
	player.set("plain", h)
	player.set("late", true)
	(player.get("rng") as RandomNumberGenerator).seed = 28
	var done: int = 0
	for turn: int in 400:
		var command: NetCommand = NetCommand.from_dict(player.call("_wish"))
		if command == null or not bool(h.submit(command)["ok"]):
			continue
		done += 1
		check(_all_ways(h._sim, true) == _all_ways(h._sim, false), "command %d, %s" % [done, command.type_name()])
		equal(_wrong_about_the_way_back(h._sim), [], "command %d, %s: the way back" % [done, command.type_name()])
	check(done > 40, "%d commands" % done)
	for path: String in OutWork._files:
		equal(OutWork._files[path], Firm._read_json(path), "every game shares what is read from " + path)
