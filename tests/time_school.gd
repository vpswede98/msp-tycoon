extends SceneTree
## What one thing the player does at the school costs, with everything that is worked out for it.

func _init() -> void:
	var made: RefCounted = load("res://tests/save_player.gd").new()
	var h: GameHost = made.daytime()
	made.does(h, SayCommand.new("agneta", "come"))
	if int(made.s(h)["go_day"]) >= 0:
		made.home_until(h, func() -> bool: return int(made.firm(h)["day"]) >= int(made.s(h)["go_day"]))
	made.go(h, "school")
	var sim: NetworkSim = h._sim
	var cable: int = sim.port_at("s_pc05/eth0").cable_id
	var all: Array = [
		["look", func() -> NetCommand: return LookCommand.new("s_box")],
		["pull a cable", func() -> NetCommand: return DisconnectCableCommand.new(sim.port_at("s_pc05/eth0").cable_id, "s_pc05/eth0")],
		["plug it in", func() -> NetCommand: return ConnectCableCommand.new("s_pc05/eth0", "s_panel/r13")],
		["type an address", func() -> NetCommand: return SetPcAddressCommand.new("s_pc03", "192.168.10.50", "255.255.255.0", "192.168.10.1", "198.51.100.53")],
		["let it ask", func() -> NetCommand: return SetPcAutoCommand.new("s_pc03")],
		["a shorter time", func() -> NetCommand: return SetDhcpCommand.new("s_box", true, "192.168.10.100", "192.168.10.149", 1, 1440)],
		["a longer range", func() -> NetCommand: return SetDhcpCommand.new("s_box", true, "192.168.10.100", "192.168.10.200", 1, 11520)],
		["ping", func() -> NetCommand: return PingCommand.new("s_pc03", "192.168.10.1")],
	]
	for one: Array in all:
		_count(sim)
		var command: NetCommand = (one[1] as Callable).call()
		var from: int = Time.get_ticks_usec()
		var reply: Dictionary = h.submit(command)
		_say("%-16s %s" % [one[0], reply["ok"]], Time.get_ticks_usec() - from)
	for id: String in ["", "again "]:
		var from: int = Time.get_ticks_usec()
		h.get_state()
		_say(id + "state", Time.get_ticks_usec() - from)
	for part: String in ["judge", "settle", "tend", "note"]:
		var best: int = 1 << 40
		for turn: int in 5:
			sim._school_found = {}
			var from: int = Time.get_ticks_usec()
			match part:
				"judge": SchoolDay.judge(sim)
				"settle": sim._settle()
				"tend": Leases.tend(sim)
				"note": Guide.step(h.get_state())
			best = mini(best, Time.get_ticks_usec() - from)
		_say("best of 5: " + part, best)
	for name: String in ["v8_september", "v10_november"]:
		_parts(name)
	quit()


## Where one read of the state goes: the middle of many reads with nothing changed in between.
func _parts(name: String) -> void:
	var h := GameHost.new(1)
	print("-- ", name, " ", h.load_save(SaveFile.migrate(JSON.parse_string(FileAccess.get_file_as_string("res://tests/saves/%s.json" % name)) as Dictionary)))
	var sim: NetworkSim = h._sim
	h.get_state()
	var state: Dictionary = sim.get_state()
	print("   devices %d, ports %d, cables %d, places %s, day %d, at %s" % [sim._device_order.size(), Array(sim._device_order).reduce(func(sum: int, id: String) -> int: return sum + sim.dev(id).port_order.size(), 0), sim._cables.size(), sim.known, sim.firm.day, sim.place])
	var routers: Array = Array(sim._device_order).filter(func(id: String) -> bool: return sim.dev(id).kind == "nat_router")
	var ports: Array = []
	for id: String in sim._device_order:
		for port: String in sim.dev(id).port_order:
			ports.append(id + "/" + port)
	var all: Dictionary = {
		"whole": func() -> void: h.get_state(),
		"sim": func() -> void: sim.get_state(),
		"rest of the calendar": func() -> void: EndDayCommand.rest(sim, state),
		"lights": func() -> void: ports.map(func(id: String) -> bool: return NightPower._is_lit(sim, id)),
		"peers": func() -> void: ports.map(func(id: String) -> String: return sim.peer_of(id)),
		"powered": func() -> void: Array(sim._device_order).map(func(id: String) -> bool: return sim.has_power(id)),
		"routers' networks": func() -> void: routers.map(func(id: String) -> Array: return sim._nets_snapshot(sim.dev(id))),
		"routers to the ISP": func() -> void: routers.map(func(id: String) -> bool: return IspLines._reaches_isp(sim, id + "/wan") and IspLines.has_light(sim, id + "/wan")),
		"same on both sides": func() -> void: routers.map(func(id: String) -> Dictionary: return sim.same_on_both_sides(sim.dev(id))),
		"cable lengths": func() -> void: sim._cables.keys().map(func(id: int) -> int: return CableLength.length(sim, id)),
		"firm": func() -> void: sim.firm.snapshot(),
		"lines": func() -> void: IspLines.snapshot(sim),
		"known": func() -> void: LastTry.known(sim),
		"judgements": func() -> void: sim.known.filter(func(site: String) -> bool: return site != "garage").map(func(site: String) -> Dictionary: return sim.how_site(site)),
		"school": func() -> void: SchoolWork.snapshot(sim) if sim.known.has("school") else {},
		"clinic": func() -> void: OutWork.facts(sim),
		"office": func() -> void: OutWork.office_facts(sim),
		"mill": func() -> void: MillWork.facts(sim) if sim.known.has("mill") else {},
		"errands": func() -> void: Errands.snapshot(sim) if sim.firm.errands.is_on() else {},
		"staff": func() -> void: Staff.snapshot(sim) if sim.firm.errands.is_on() else {},
		"zeb": func() -> void: Zeb.snapshot(sim) if sim.firm.zeb.is_on() else {},
		"apart": func() -> void: sim._how_apart(),
		"who is in": func() -> void: sim.who_is_in(),
	}
	for part: String in all:
		var took: Array = []
		for turn: int in 41:
			var from: int = Time.get_ticks_usec()
			(all[part] as Callable).call()
			took.append(Time.get_ticks_usec() - from)
		took.sort()
		print("   %-22s %7.2f ms" % [part, took[20] / 1000.0])


func _count(_sim: NetworkSim) -> void:
	var wires: GDScript = load("res://sim/wires.gd")
	if "T" in wires:
		wires.set("T", {})


func _say(what: String, spent: int) -> void:
	print("TIME %-34s %7.1f ms" % [what, spent / 1000.0])
	var wires: GDScript = load("res://sim/wires.gd")
	if wires.get("T") is Dictionary:
		print("       ", wires.get("T"))
		wires.set("T", {})
