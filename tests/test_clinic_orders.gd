extends "res://tests/case_clinic.gd"
## The waiting room can be kept apart in four ways, each with many parts. A player may do the parts of one
## way in any order, and look at what the friend says after each. From every one of those places his advice
## has words, names something that is really so, and says that it is finished exactly when it is.

const M := "255.255.255.0"
const WAYS: Dictionary = {"P": [], "Q": ["r5_attic"], "R": ["r8"], "S": ["r8", "s24v"]}


## Each part: a command, or the end of a cable that is pulled out.
func _parts(way: String) -> Array:
	var air_on := SetDhcpCommand.new("k_air", true, "192.168.0.100", "192.168.0.150")
	var air_auto := SetInternetCommand.new("k_air", "auto")
	var room: Dictionary = net_of("192.168.5.1", "lan2", 0, "Waiting room")
	room["dhcp"] = {"on": true, "first": "192.168.5.100", "last": "192.168.5.150"}
	match way:
		"P":
			return ["k_fibre/lan", "k_air/lan1", "k_panel/c4", ConnectCableCommand.new("k_fibre/lan", "k_panel/c4"), SetInternetCommand.new("k_air", "fixed", "203.0.113.71", M, "203.0.113.1"), air_on, ConnectCableCommand.new("k_air/lan2", "k_panel/r5"),
					ConnectCableCommand.new("k_panel/c5", "k_router/wan"), SetInternetCommand.new("k_router", "auto")]
		"Q":
			return ["k_fibre/lan", "k_air/lan1", "k_panel/c4", SetRouterLanCommand.new("k_r5", "192.168.5.1", M), SetDhcpCommand.new("k_r5", true, "192.168.5.100", "192.168.5.150"),
					ConnectCableCommand.new("k_fibre/lan", "k_r5/wan"), SetInternetCommand.new("k_r5", "auto"), ConnectCableCommand.new("k_r5/lan1", "k_router/wan"),
					SetInternetCommand.new("k_router", "auto"), ConnectCableCommand.new("k_r5/lan2", "k_panel/c4"), air_auto, air_on]
		"R":
			return ["k_air/lan1", "k_panel/c4", SetRouterNetCommand.new("k_router", 0, room), ConnectCableCommand.new("k_router/lan2", "k_panel/c4"), air_auto, air_on, SetReachCommand.new("k_router", 1, 2, false), SetReachCommand.new("k_router", 2, 1, false)]
	return ["k_air/lan1", "k_panel/c4", SetVlanCommand.new("k_switch", 30, "Waiting room"), SetPortVlanCommand.new("k_switch", "20", "access", 30), SetPortVlanCommand.new("k_switch", "21", "access", 30),
			ConnectCableCommand.new("k_router/lan2", "k_switch/21"), SetRouterNetCommand.new("k_router", 0, room), ConnectCableCommand.new("k_switch/20", "k_panel/c4"),
			air_auto, air_on, SetReachCommand.new("k_router", 1, 2, false), SetReachCommand.new("k_router", 2, 1, false)]


func _start(way: String) -> GameHost:
	var h: GameHost = asked("month", WAYS[way])
	for order: Dictionary in GuideSites._orders(h.get_state(), "clinic", "arrived"):
		does(h, PlaceDeviceCommand.new(int(order["id"])) if str(order["item"]) == "r5_attic" else SwapDeviceCommand.new(int(order["id"])))
	return h


## True when it could be done now. What cannot, for instance a port in a VLAN that is not made yet, comes later.
func _tries(h: GameHost, part: Variant) -> bool:
	if part is NetCommand:
		return bool(h.submit(part as NetCommand)["ok"])
	if not bool(device(h, str(part).get_slice("/", 0))["ports"][str(part).get_slice("/", 1)]["link"]):
		return true
	unplug(h, str(part))
	return true


func test_forty_orders() -> void:
	var seen: Dictionary = {}
	var isp: Dictionary = Firm._read_json("res://data/isp.json")
	for way: String in WAYS:
		var from: Dictionary = _start(way).to_save()
		for number: int in 10:
			var h := GameHost.new(1)
			h.load_save(from)
			var label: String = "%s %d" % [way, number]
			var random := RandomNumberGenerator.new()
			random.seed = 40 + number
			var left: Array = _parts(way)
			for at: int in range(left.size() - 1, 0, -1):
				var other: int = random.randi() % (at + 1)
				var kept: Variant = left[at]
				left[at] = left[other]
				left[other] = kept
			var rounds: int = 0
			while not left.is_empty() and rounds < 20:
				rounds += 1
				var later: Array = []
				for part: Variant in left:
					if not _tries(h, part):
						later.append(part)
						continue
					var state: Dictionary = h.get_state()
					var step: String = Guide.step(state)
					seen[step] = true
					check(step.begins_with("keep_apart") or step == "show_apart", "%s: %s" % [label, step])
					equal(step == "show_apart", bool(judged(h)["apart"]) and bool(judged(h)["mended"]), label + ": finished exactly when it is")
					var said: String = SiteLines.step(state, isp, step, "say") + SiteLines.step(state, isp, step, "where")
					check(said != "" and not said.contains("{"), "%s: %s" % [label, said])
				left = later
			equal([left.size(), Guide.step(h.get_state())], [0, "show_apart"], label + ": it leads there")
			equal(does(h, ShowWorkCommand.new("apart"))["ok"], true, label + ": and Birgitta says yes")
	for step: String in ["keep_apart_switch", "keep_apart_cross", "keep_apart_no_internet", "keep_apart_lost", "show_apart"]:
		check(seen.has(step), step + " was come to: " + str(seen.keys()))
	OutWork.forced = -1
