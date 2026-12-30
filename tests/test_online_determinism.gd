extends "res://tests/case.gd"
## The same seed and the same commands give the same game, also once it has days, money,
## orders, addresses from the ISP and names in it.


## A session with a bit of everything, wrong turns included.
func _play(h: GameHost) -> Array:
	var out: Array = []
	lan(h)
	out.append(ping(h, "pc1", "192.168.1.20"))
	h.submit(OrderFibreCommand.new("bas"))
	h.submit(OrderItemCommand.new("s8"))
	end_day(h)
	h.submit(PlaceDeviceCommand.new(1))
	skip(h)
	pc(h, "pc1", "192.168.1.10", "255.255.255.0", "192.168.1.1")
	cable(h, "fibre/lan", "router/eth1")
	router(h, "eth1", "203.0.113.58")
	out.append(ping(h, "pc1", "203.0.113.1"))
	h.submit(ReturnItemCommand.new(1))
	h.submit(OrderItemCommand.new("r5g"))
	skip(h)
	h.submit(PlaceDeviceCommand.new(2))
	unplug(h, "fibre/lan")
	unplug(h, "router/eth0")
	h.submit(StoreDeviceCommand.new("router"))
	cable(h, "fibre/lan", "router5/wan")
	cable(h, "router5/lan1", "switch/24")
	h.submit(SetRouterLanCommand.new("router5", "192.168.1.1", "255.255.255.0"))
	h.submit(SetInternetCommand.new("router5", "auto"))
	pc_dns(h, "pc1", "192.168.1.10", "192.168.1.1", "")
	for target: String in ["203.0.113.1", "198.51.100.10", "stadsnat.example"]:
		out.append(ping(h, "pc1", target))
	h.submit(SetNatCommand.new("router5", false))
	out.append(ping(h, "pc1", "203.0.113.1"))
	h.submit(SetNatCommand.new("router5", true))
	pc_dns(h, "pc1", "192.168.1.10", "192.168.1.1", "198.51.100.53")
	out.append(h.submit(LookupCommand.new("pc1", "stadsnat.example"))["lookup"])
	out.append(ping(h, "pc1", "stadsnat.example"))
	h.submit(ChangePlanCommand.new("foretag"))
	end_day(h)
	out.append(ping(h, "pc1", "stadsnat.example"))
	days_until(h, 30)
	h.submit(NoteSeenCommand.new("done"))
	out.append(h.get_state())
	return out


func _session(seed_value: int) -> Array:
	return _play(host(seed_value))


func test_the_session_is_what_it_is_meant_to_be() -> void:
	var out: Array = _session(1)
	var codes: Array = []
	for i: int in out.size() - 1:
		codes.append(out[i]["code"])
	equal(codes, ["OK", "NO_NAT", "OK", "OK", "NO_DNS_SERVER", "NO_NAT", "OK", "OK", "OK"], "the results along the way")
	var state: Dictionary = out[out.size() - 1]
	equal(state["firm"]["online"], [true, true, true, true], "all four jobs")
	equal(state["firm"]["seen"], {"no_nat": true, "no_dns": true, "done": true}, "what was seen")
	equal(state["firm"]["day"], 30, "the day")
	equal(state["firm"]["money"], 8000 - 249 + 249 - 995 - 1195 - 200 - 495, "the money")
	equal(state["devices"]["router5"]["wan"]["ip"], "203.0.113.58", "the fixed address after the plan change")


func test_same_seed_same_game() -> void:
	equal(_session(42), _session(42), "two runs with seed 42")


func test_another_seed_changes_only_the_times() -> void:
	var one: Array = _session(1)
	var different: bool = false
	for seed_value: int in range(2, 8):
		var other: Array = _session(seed_value)
		equal(other[other.size() - 1], one[one.size() - 1], "the state does not depend on the seed")
		for i: int in one.size() - 1:
			equal(other[i]["code"], one[i]["code"], "nor does any result code")
			if other[i]["times_ms"] != one[i]["times_ms"]:
				different = true
	check(different, "but the reply times do")


func test_replaying_the_log_gives_the_same_game() -> void:
	var first: GameHost = host(7)
	var results: Array = _play(first)
	var second: GameHost = host(7)
	var replayed: Array = []
	for entry: Dictionary in first.get_log():
		var reply: Dictionary = second.submit(NetCommand.from_dict(JSON.parse_string(JSON.stringify(entry)) as Dictionary))
		check(bool(reply["ok"]), "%s is accepted again" % str(entry["type"]))
		if reply.has("ping"):
			replayed.append(reply["ping"])
		if reply.has("lookup"):
			replayed.append(reply["lookup"])
	equal(second.get_state(), first.get_state(), "state after replay")
	results.pop_back()
	equal(replayed, results, "every ping and lookup after replay")
	equal(second.to_save(), first.to_save(), "and the two would save the same")
