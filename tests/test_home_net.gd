extends "res://tests/case_spring.gd"
## Sippbacken's network as data: what works there today, that it can be wired by hand with what is in the room, and that a home wired so is one the
## standard can be made from.


## The home as it stands, with somebody of ours in it. Nothing in the game puts it in place yet.
func _home() -> GameHost:
	spring_opened()
	Standard.forced = 1
	var h: GameHost = host()
	check(h.load_save(SaveFile.migrate(old_save())), "it loads")
	h._sim._sites[HomeNet.place()] = HomeNet.info()
	Sites.put_in_place(h._sim, HomeNet.place())
	h._sim.add_person("malin", HomeNet.place())
	return h


func _notification(what: int) -> void:
	super(what)
	if what == NOTIFICATION_PREDELETE:
		Standard.forced = -1


func _act(h: GameHost, command: NetCommand) -> Dictionary:
	var reply: Dictionary = h.submit(command, GameHost.OWNER_ID, "malin")
	check(bool(reply["ok"]), "%s: %s" % [str(command.to_dict()), str(reply.get("text", ""))])
	return reply


func test_what_is_there_today() -> void:
	var h: GameHost = _home()
	var sim: NetworkSim = h._sim
	for id: String in ["ha_office", "ha_medicine", "ha_day", "ha_print"]:
		check(sim.peer_of(id + "/eth0") != "", id + " is plugged in")
	for id: String in ["ha_alarm", "ha_lift"]:
		equal(sim.peer_of(id + "/eth0"), "", id + " has an empty socket")
	equal(sim.peer_of("ha_fibre/lan"), "", "and so has the fibre box")
	for id: String in HomeNet.brought():
		check(sim.has_device(id) and not sim.is_present(id), id + " has not been brought")
	# As it says on the strip under the desk: three of the eight are used.
	var used: Array = range(1, 9).filter(func(socket: int) -> bool: return sim.peer_of("ha_panel/c%d" % socket) != "")
	equal(used, [1, 3, 5], "the office, the medicine and the day room")
	for id: String in SpringPrice.spots().filter(func(spot: String) -> bool: return spot.begins_with("ha_")):
		check(sim.has_device(id), id + " can be looked at, and is there")


## By hand, with the cables an evening has room for: the fibre box, the router and the new switch in the lift room, one cable through the pipe to the old
## switch, and the visitors' box on a hole of its own.
func test_it_can_be_wired_by_hand() -> void:
	var h: GameHost = _home()
	var sim: NetworkSim = h._sim
	for id: String in HomeNet.brought():
		sim.dev(id).present = true
	sim._settle()
	for ends: Array in [["ha_fibre/lan", "ha_box/wan"], ["ha_box/lan1", "ha_switch/1"], ["ha_switch/2", "ha_old/8"], ["ha_switch/3", "ha_alarm/eth0"], ["ha_switch/4", "ha_lift/eth0"], ["ha_switch/6", "ha_air/lan1"]]:
		_act(h, ConnectCableCommand.new(ends[0], ends[1]))
	sim._join("ha_air/air", "ha_phone/wlan")
	sim._settle()
	StandardRun.begin(sim)
	equal(sim.known.count(HomeNet.place()), 1, "the standard takes the home as it is")
	check(sim.peer_of("ha_old/8") == "ha_switch/2", "and leaves the cables alone")
	var wrong: Array = Standard.checks(sim, HomeNet.place()).filter(func(one: Dictionary) -> bool: return not bool(one["ok"]))
	equal(wrong.map(func(one: Dictionary) -> String: return str(one["id"])), [], "everything works there")
