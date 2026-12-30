extends "res://tests/case_care_c3.gd"
## What our servers ask about all the time, and what each lamp shows for it.

const CORNER := 445  ## the shared files of the computer in the reception


func shown(h: GameHost, id: int) -> Dictionary:
	for one: Dictionary in c(h)["watches"]:
		if int(one["id"]) == id:
			return one
	return {}


## The new server in the same network as the old one, with an address.
func beside(h: GameHost) -> void:
	second(h)
	into_switch(h, "eth0", "server/eth0")
	var old: Dictionary = device(h, "server")
	does(h, SetServerAddressCommand.new(str(old["ports"]["eth0"]["ip"]).get_basename() + ".240", "255.255.255.0", str(old["gateway"]), "server2"))


## A port at the clinic's address that rules let in to a computer that answers: one in every router on the way, the last to the computer and the others to
## the router behind them. Returns the port.
func open_port(h: GameHost) -> int:
	var pc_now: NetworkSim.SimDevice = h._sim.dev("k_rec")
	pc_now.guard = {"on": false, "open": []}
	var way: Array[String] = way_in(h)
	equal(way[0], Care.plug_to_pull(h._sim), "the first router on the way in is the one on the line")
	for at_router: int in way.size():
		var to: String = address(h, "k_rec") if at_router == way.size() - 1 else str(device(h, way[at_router + 1])["ports"]["wan"]["ip"])
		h._sim.add_rule(way[at_router], rule(CORNER, to))
	h._sim._settle()
	h._sim.after_command("add_rule")
	return CORNER


func test_looking_changes_nothing() -> void:
	var h: GameHost = at("lamp")
	watch(h, 1, clinic_ip(h), "clinic")
	watch(h, 2, clinic_ip(h), "door", CORNER)
	var before: int = h._sim._rng.state
	var saved: String = JSON.stringify(h.to_save())
	for _time: int in 100:
		h._sim._site_found = {}
		Watch.look(h._sim)
		Watch.would_see(h._sim)
	equal(h._sim._rng.state, before, "nothing is drawn")
	equal(h._sim._tried_out, "", "no plug is left out")
	equal(JSON.stringify(h.to_save()), saved, "and it would save the same")


func test_who_sees_the_clinic() -> void:
	var h: GameHost = at("lamp")
	equal([Watch.look(h._sim).size(), Watch.would_see(h._sim)], [0, []], "nobody asks")
	watch(h, 1, clinic_ip(h), "clinic")
	equal([shown(h, 1)["state"], shown(h, 1)["label"], Watch.would_see(h._sim)], ["ok", "clinic", [1]], "by a ping")
	var port: int = open_port(h)
	watch(h, 2, clinic_ip(h), "files", port)
	equal([shown(h, 2)["state"], Watch.would_see(h._sim)], ["ok", [1, 2]], "by both: %s" % str(shown(h, 2)))
	does(h, SetWatchCommand.new(1))
	equal(Watch.would_see(h._sim), [2], "by a port")
	equal(shown(h, 1), {}, "and that lamp is free")
	does(h, SetWatchCommand.new(2))
	equal([Watch.would_see(h._sim), c(h)["lamp"]["sees"]], [[], false], "by none")


func test_an_address_inside() -> void:
	var h: GameHost = at("lamp")
	watch(h, 1, str(device(h, "server")["gateway"]), "ours")
	equal([shown(h, 1)["state"], Watch.would_see(h._sim)], ["ok", []], "something in our garage answers, which says nothing of the clinic")
	check(str(shown(h, 1)["why"]).contains("garage"), "and it says so: %s" % shown(h, 1)["why"])
	watch(h, 2, "10.9.9.9", "reception")
	equal(shown(h, 2)["state"], "no", "a private address somewhere else is red from the start")
	for one: Dictionary in c(h)["watches"]:
		for key: String in ["plain", "why"]:
			check(str(one[key]) != "" and not str(one[key]).contains("{") and not str(one[key]).contains("!"), "%s: %s" % [key, one[key]])


func test_who_watches_the_watcher() -> void:
	var h: GameHost = at("lamp")
	beside(h)
	watch(h, 1, clinic_ip(h), "old")
	watch(h, 2, clinic_ip(h), "new", 0, "server2")
	equal([shown(h, 1)["state"], shown(h, 2)["state"]], ["ok", "ok"], "both ask: %s" % str(c(h)["watches"]))
	does(h, SetPowerCommand.new(false))
	equal([shown(h, 1)["state"], shown(h, 2)["state"]], ["dark", "ok"], "the old one off")
	equal(Watch.would_see(h._sim), [2], "and the new one still sees it")
	does(h, SetPowerCommand.new(true))
	does(h, SetPowerCommand.new(false, "server2"))
	equal([shown(h, 1)["state"], shown(h, 2)["state"]], ["ok", "dark"], "the new one off")
	does(h, SetPowerCommand.new(true, "server2"))
	unplug(h, "fibre/lan")
	equal([shown(h, 1)["state"], shown(h, 2)["state"]], ["dark", "dark"], "nothing gets out, so nobody is asking")
	reloaded(h)


func test_what_can_be_set() -> void:
	var h: GameHost = at("lamp")
	var ip: String = clinic_ip(h)
	for one: Array in [[5, "server", ip, "ping", 0, "", "BAD_VALUE", "id"], [0, "server", ip, "ping", 0, "", "BAD_VALUE", "id"], [5, "", "", "ping", 0, "", "BAD_VALUE", "id"],
			[1, "pc1", ip, "ping", 0, "", "BAD_VALUE", "from"], [1, "server2", ip, "ping", 0, "", "SERVER_NOT_HERE", "from"],
			[1, "server", "the clinic", "ping", 0, "", "BAD_ADDRESS", "to"], [1, "server", "203.0.113.999", "ping", 0, "", "BAD_ADDRESS", "to"], [1, "server", "0.0.0.0", "ping", 0, "", "BAD_ADDRESS", "to"],
			[1, "server", ip, "udp", 53, "", "BAD_VALUE", "ask"], [1, "server", ip, "ping", 80, "", "BAD_PORT", "port"], [1, "server", ip, "tcp", 0, "", "BAD_PORT", "port"],
			[1, "server", ip, "tcp", 65536, "", "BAD_PORT", "port"], [1, "server", ip, "ping", 0, "x".repeat(15), "BAD_VALUE", "label"]]:
		refused(h.submit(SetWatchCommand.new(one[0], one[1], one[2], one[3], one[4], one[5])), one[6], str(one), one[7])
	equal(care_of(h).watches, [], "nothing of it was set")
	for one: Array in [["tcp", 1, ""], ["tcp", 65535, "x".repeat(14)], ["ping", 0, ""]]:
		does(h, SetWatchCommand.new(1, "server", ip, one[0], one[1], one[2]))
		equal([care_of(h).watches.size(), shown(h, 1)["port"], shown(h, 1)["label"]], [1, one[1], one[2]], "the last one counts")
	for id: int in [4, 2, 3]:
		does(h, SetWatchCommand.new(id, "server", ip))
	equal(care_of(h).watches.map(func(one: Dictionary) -> int: return int(one["id"])), [1, 2, 3, 4], "four, in the order of the lamps")
	reloaded(h)
	for _twice: int in 2:
		does(h, SetWatchCommand.new(3))
	equal(care_of(h).watches.size(), 3, "one is freed, and freeing it again does no harm")
