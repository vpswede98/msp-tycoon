extends "res://tests/test_net_guide.gd"
## The two networks have eight parts. A player may have done any of them, in any order, before
## looking at what the friend says. From every combination his advice has to lead to the end:
## never a second VLAN or network, never something the player did taken back, never in a circle.

const PARTS: PackedStringArray = ["vlan", "cable", "server_port", "cable_port", "net", "machines", "server_ip", "rules"]
## Half of the combinations here, the other half in test_net_orders_b.gd, side by side.
var half: int = 0


func test_his_advice_leads_to_the_end_from_anywhere() -> void:
	check(true, "in its own file")


func _done(what: int, part: String) -> bool:
	return what & (1 << PARTS.find(part)) != 0


## Does the parts in `what`. False when the game itself does not allow that combination.
func _do_parts(h: GameHost, what: int) -> bool:
	if (_done(what, "server_port") or _done(what, "cable_port")) and not _done(what, "vlan"):
		return false
	if _done(what, "rules") and not _done(what, "net"):
		return false  # a rule can only lead to a network the router has
	if _done(what, "cable_port") and not _done(what, "cable"):
		return false
	# What is done in the Server window comes first: it needs the old way to the server.
	if _done(what, "machines"):
		for index: int in ORDER.size():
			if not _try_moved(h, ORDER[index], "192.168.10.%d" % (6 + index), "192.168.10.1", 0, M):
				return false
	if _done(what, "server_ip"):
		does(h, SetServerAddressCommand.new("192.168.10.5", M, "192.168.10.1"))
	if _done(what, "vlan"):
		vlan(h, 10, "Server")
	if _done(what, "cable"):
		cable(h, "router5/lan2", "switch/10")
	if _done(what, "server_port"):
		access(h, str(device(h, "server")["ports"]["eth0"]["peer"]).get_slice("/", 1), 10)
	if _done(what, "cable_port"):
		access(h, "10", 10)
	if _done(what, "net"):
		net(h, "192.168.10.1", "lan2", 0, "Servers")
	if _done(what, "rules"):
		for made: Dictionary in device(h, "router5")["rules"]:
			for index: int in ORDER.size():
				if str(made["to_ip"]) == str(HOME[ORDER[index]]):
					var changed: Dictionary = made.duplicate()
					changed["to_ip"] = "192.168.10.%d" % (6 + index)
					does(h, ChangeRuleCommand.new("router5", int(made["id"]), changed))
	return true


func test_every_combination() -> void:
	var tried: int = 0
	for what: int in 1 << PARTS.size():
		if what % 2 != half:
			continue
		var h: GameHost = boxes()
		if not _do_parts(h, what):
			continue
		tried += 1
		var label: String = "done before: " + ", ".join(Array(PARTS).filter(func(part: String) -> bool: return _done(what, part)))
		var path: Array[String] = []
		var been: Dictionary = {}
		for turn: int in 30:
			_jocke(h)
			if str(firm(h)["net"]["state"]) == "done":
				break
			var state: Dictionary = h.get_state()
			var step: String = Guide._apart_step(state)
			path.append(step)
			var now: String = JSON.stringify(state["devices"])
			check(not been.has(now), "%s: in a circle: %s" % [label, path])
			been[now] = true
			check(not (step == "net_vlan" and _done(what, "vlan")), "%s: asks for another VLAN" % label)
			check(not (step == "net_router" and _done(what, "net")), "%s: asks for another network: %s" % [label, path])
			check(not (step == "net_address" and _done(what, "machines")), "%s: takes the machines' addresses back: %s" % [label, path])
			check(not (step == "net_page" and _done(what, "server_ip")), "%s: takes the server's address back: %s" % [label, path])
			_nothing_is_empty(h, step, label)
			_points_somewhere(state, step, label)
			if not failures.is_empty():
				failures.append(_picture(state))
				return
			_follow(h, step, Guide.net_values(state), ApartPlan.of(state)["link"])
		equal([firm(h)["net"]["state"], firm(h)["net"]["cut_off"]], ["done", []], "%s ended by way of %s" % [label, path])
		equal((device(h, "switch")["vlans"] as Array).size(), 2, label + ": two VLANs and no more")
		equal((device(h, "router5")["nets"] as Array).size(), 2, label + ": two networks and no more")
		check(ApartPlan.vlan_of(h.get_state(), "server") != ApartPlan.vlan_of(h.get_state(), "pc1"), "%s: the server ended in a VLAN of its own: %s" % [label, path])
		if not failures.is_empty():
			return
	check(tried == (12 if half == 0 else 36), "every combination the game allows: %d" % tried)
