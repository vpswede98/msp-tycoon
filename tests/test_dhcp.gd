extends "res://tests/case.gd"
## The router handing out addresses, and Micke's laptop asking for one.


func _laptop(h: GameHost) -> Array:
	var d: Dictionary = device(h, "laptop")
	return [d["ports"]["eth0"]["ip"], d["ports"]["eth0"]["mask"], d["gateway"]]


func _range(h: GameHost, first: String, last: String) -> Dictionary:
	return h.submit(SetDhcpCommand.new("router5", true, first, last))


func test_setting_and_refusals() -> void:
	var h: GameHost = host()
	refused(_range(h, "192.168.1.100", "192.168.1.150"), "UNKNOWN_DEVICE", "no router yet")
	online(h)
	equal(device(h, "router5")["dhcp"], {"on": false, "first": "", "last": "", "leases": []}, "off from the start")
	refused(_range(h, "", "192.168.1.150"), "BAD_RANGE", "no first", "first")
	refused(_range(h, "192.168.1.100", ""), "BAD_RANGE", "no last", "last")
	refused(_range(h, "192.168.1.100", "150"), "BAD_RANGE", "half an address", "last")
	refused(_range(h, "192.168.0.100", "192.168.1.150"), "OFF_NETWORK", "a first on another network", "first")
	refused(_range(h, "192.168.1.100", "192.168.2.1"), "OFF_NETWORK", "a last on another network", "last")
	refused(_range(h, "192.168.1.100", "192.168.1.255"), "OFF_NETWORK", "the broadcast address", "last")
	refused(_range(h, "192.168.1.150", "192.168.1.100"), "BAD_RANGE", "backwards", "last")
	refused(_range(h, "192.168.1.1", "192.168.1.50"), "BAD_RANGE", "holding the router", "first")
	check(bool(_range(h, "192.168.1.100", "192.168.1.100")["ok"]), "one address is a range")
	check(bool(_range(h, "192.168.1.100", "192.168.1.150")["ok"]), "the suggested range")
	equal(device(h, "router5")["dhcp"], {"on": true, "first": "192.168.1.100", "last": "192.168.1.150", "leases": []}, "on")
	does(h, SetDhcpCommand.new("router5", false, "", ""))
	equal(device(h, "router5")["dhcp"]["first"], "192.168.1.100", "switching it off keeps the range")


func test_the_laptop_gets_and_loses_an_address() -> void:
	var h: GameHost = host()
	online(h)
	check(not device(h, "pc1").has("auto"), "PC-1 is typed in by hand")
	refused(h.submit(PingCommand.new("laptop", "192.168.1.1")), "NOT_HERE", "a laptop that is not here")
	micke_here(h)
	equal(device(h, "laptop")["auto"], true, "the laptop asks for its address")
	refused(pc(h, "laptop", "192.168.1.60"), "AUTO_ADDRESS", "typing one in")
	equal(ping(h, "laptop", "192.168.1.1")["code"], "NO_LINK", "no cable")
	cable(h, "laptop/eth0", "switch/6")
	var none: Dictionary = ping(h, "laptop", "192.168.1.1")
	equal([none["code"], none["fail_device"]], ["NO_LEASE", "laptop"], "a cable, but nobody hands anything out")
	texts_filled(none, "no lease")
	equal(firm(h)["first"][1], false, "the job is not done")
	_range(h, "192.168.1.100", "192.168.1.150")
	equal(_laptop(h), ["192.168.1.100", "255.255.255.0", "192.168.1.1"], "the first in the range, with the router as gateway")
	equal(device(h, "laptop")["dns"], "", "no name server comes with it")
	equal(device(h, "router5")["dhcp"]["leases"], [{"device": "laptop", "name": "Micke's laptop", "ip": "192.168.1.100"}], "in the router's list")
	equal(firm(h)["first"][1], true, "the job is done")
	equal(ping(h, "laptop", "192.168.1.10")["code"], "OK", "and it works")
	_range(h, "192.168.1.90", "192.168.1.150")
	equal(_laptop(h)[0], "192.168.1.100", "it keeps an address that is still in the range")
	_range(h, "192.168.1.120", "192.168.1.150")
	equal(_laptop(h)[0], "192.168.1.120", "and gets another when it is not")
	unplug(h, "laptop/eth0")
	equal(_laptop(h), ["", "", ""], "it goes with the cable")
	equal(device(h, "router5")["dhcp"]["leases"], [], "from the list too")
	cable(h, "laptop/eth0", "router5/lan3")
	equal(_laptop(h)[0], "192.168.1.120", "a port on the router does as well")
	does(h, SetDhcpCommand.new("router5", false, "", ""))
	equal(_laptop(h)[0], "", "it goes with the setting")
	_range(h, "192.168.1.100", "192.168.1.150")
	unplug(h, "laptop/eth0")
	cable(h, "laptop/eth0", "switch/6")
	unplug(h, "router5/lan1")
	equal(_laptop(h)[0], "", "and with a link further away")


func test_an_overlap_is_a_duplicate() -> void:
	var h: GameHost = host()
	online(h)
	micke_here(h)
	dhcp(h, "192.168.1.10", "192.168.1.50")
	equal(_laptop(h)[0], "192.168.1.10", "the router does not know PC-1 typed that in")
	equal(firm(h)["first"][1], false, "so the job is not done")
	var clash: Dictionary = ping(h, "laptop", "192.168.1.1")
	equal(clash["code"], "DUPLICATE_IP", "two with one address")
	texts_filled(clash, "duplicate")
	equal(ping(h, "pc1", "192.168.1.1")["code"], "DUPLICATE_IP", "PC-1 notices too")
	pc(h, "pc1", "192.168.1.60", "255.255.255.0", "192.168.1.1")
	equal(firm(h)["first"][1], true, "moving PC-1 mends it")


func test_a_new_inside_network() -> void:
	var h: GameHost = host()
	online(h)
	micke_here(h)
	dhcp(h)
	does(h, SetRouterLanCommand.new("router5", "192.168.1.2", "255.255.255.0"))
	equal(_laptop(h)[2], "192.168.1.2", "the gateway follows the router")
	does(h, SetRouterLanCommand.new("router5", "10.0.0.1", "255.255.255.0"))
	equal([device(h, "router5")["dhcp"]["on"], _laptop(h)[0]], [false, ""], "a range that no longer fits is not handed out")
	refused(_range(h, "192.168.1.100", "192.168.1.150"), "OFF_NETWORK", "and cannot be switched on again", "first")
	check(bool(_range(h, "10.0.0.100", "10.0.0.150")["ok"]), "one that fits can")
	equal(_laptop(h), ["10.0.0.100", "255.255.255.0", "10.0.0.1"], "and is handed out")
