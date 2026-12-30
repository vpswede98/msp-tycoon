extends RefCounted
## Somebody who does anything at all, sensible or not, always the same for the same number.
## It looks at the state and says what to do next, as a command in the shape of to_dict(), or as
## one of the golden test's own steps: see golden.gd.

const NAMES: PackedStringArray = ["stadsnat.example", "STADSNAT.example", "nobody.example", "micke.example", "folkrace.example", "not a name", ""]
const FIXED: PackedStringArray = ["192.168.1.10", "192.168.1.20", "192.168.1.1", "192.168.2.1", "10.0.0.20", "10.10.10.1", "10.10.10.10", "172.16.5.9",
		"203.0.113.1", "203.0.113.58", "203.0.113.59", "203.0.113.77", "198.51.100.10", "198.51.100.53", "192.0.2.44", "192.0.2.90", "192.0.2.200", "8.8.8.8"]
const BAD: PackedStringArray = ["", "192.168.1", "192.168.1.0", "192.168.1.255", "300.1.1.1", "127.0.0.1", "224.0.0.5", "0.0.0.0", "abc", " 192.168.1.44 "]
const MASKS: PackedStringArray = ["255.255.255.0", "255.255.255.0", "255.255.255.0", "255.255.255.0", "255.255.255.0", "255.255.0.0", "255.255.255.128", "255.255.255.252", "255.0.0.0"]
const BAD_MASKS: PackedStringArray = ["", "255.0.255.0", "255.255.255.255", "128.0.0.0", "24"]
const PORTS: Array = [22, 80, 22, 80, 443, 8006, 53, 5060, 9100, 21, 0, 65535, 70000, -1]
const PEOPLE: PackedStringArray = ["micke", "gittan", "zeb", "tomas", "ingegerd"]
const ITEMS: PackedStringArray = ["r5", "r5g", "s8", "t140", "mem2", "disk146", "shelf", "s24v", "r8", "nothing"]
const PLANS: PackedStringArray = ["bas", "villa", "foretag", "foretag", "none"]
const SYSTEMS: PackedStringArray = ["barkbat", "barkbat", "barkbat", "fjallko", ""]
const NOT_THERE: PackedStringArray = ["ghost", "", "net:micke", "vm99"]
## What it does, and how often.
const DOES: Dictionary = {
	"look": 26, "probe": 5, "cable": 13, "pull": 4, "move": 4, "pc": 9, "good_pc": 4, "old_router": 3, "lan": 2, "internet": 4, "nat": 2, "dhcp": 4,
	"net": 6, "remove_net": 1, "reach": 3, "vlan": 4, "remove_vlan": 1, "port_vlan": 6, "rule": 7, "rule_change": 4, "rule_move": 3,
	"rule_remove": 1, "open_up": 3, "extra": 3, "server": 4, "machine": 4, "machine_set": 5, "machine_power": 4, "machine_delete": 1, "machine_stop": 3, "people": 9, "serve": 3,
	"money": 5, "place": 4, "return": 1, "stop": 3, "day": 9, "words": 2, "night": 0.6, "through_night": 0.3, "reload": 2, "back": 5, "broken": 3, "shake": 5, "reset": 0.05,
}

var _rng := RandomNumberGenerator.new()
var _state: Dictionary = {}
var _queue: Array[Callable] = []  # what it has set out to do, one after the other


func _init(number: int) -> void:
	_rng.seed = 7_919 * (number + 1)


## What to do now. The state is GameHost.get_state()'s.
func next(state: Dictionary) -> Dictionary:
	_state = state
	if not _queue.is_empty() and _rng.randf() < 0.85:
		return (_queue.pop_front() as Callable).call() as Dictionary
	if str(state["firm"]["night"]["state"]) == "on" and _rng.randf() < 0.4:
		return _do("through_night" if _queue.is_empty() and _chance(0.3) else "night")
	var sum: float = 0.0
	for what: String in DOES:
		sum += float(DOES[what])
	var at: float = _rng.randf() * sum
	for what: String in DOES:
		at -= float(DOES[what])
		if at <= 0.0:
			return _do(what)
	return _do("look")


func _do(what: String) -> Dictionary:
	if what in ["vlan", "remove_vlan", "port_vlan"] and not bool(_state["devices"]["switch"]["managed"]) and _chance(0.85):
		what = "look"
	match what:
		"look":
			return _look()
		"probe":
			var asks: Array = []
			for round: int in 8:
				asks.append([_pick(_everybody()), _address(), _pick([0, 0, 0, _port_number(), _port_number()]), _pick(["tcp", "tcp", "udp"])])
			return {"type": "=probe", "asks": asks}
		"cable":
			return _cable()
		"move":
			# The same cable, in another port at one end.
			var old: Dictionary = _pick(_state["cables"]) if not (_state["cables"] as Array).is_empty() else {"id": 999, "a": "", "b": ""}
			var stays: String = str(old["a"] if str(old["b"]).begins_with("switch") else old["b"])
			_queue.push_front(func() -> Dictionary: return {"type": "connect_cable", "port_a": stays, "port_b": "switch/%d" % _rng.randi_range(1, 24)})
			return {"type": "disconnect_cable", "cable_id": int(old["id"])}
		"pull":
			var cables: Array = _state["cables"]
			return {"type": "disconnect_cable", "cable_id": 999 if cables.is_empty() or _chance(0.05) else int(_pick(cables)["id"])}
		"pc":
			return {"type": "set_pc_address", "device_id": _device(["pc"]), "ip": _pick([_near(), _near(), _address()]), "mask": _mask(), "gateway": _pick(["", _address(), _gate()]), "dns": _pick(["", "198.51.100.53", "198.51.100.53", _address()])}
		"good_pc":
			return _good_pc(str(_pick(["pc1", "pc1", "pc2"])))
		"old_router":
			return {"type": "set_router_port", "port_name": _pick(["eth0", "eth1", "eth1", "eth0", "eth9"]), "ip": _address(), "mask": _mask()}
		"lan":
			return {"type": "set_router_lan", "device_id": _device(["nat_router"]), "ip": _pick(["192.168.1.1", "192.168.1.1", _address()]), "mask": _mask()}
		"internet":
			if _chance(0.4):
				return {"type": "set_internet", "device_id": _device(["nat_router"]), "mode": "auto", "ip": "", "mask": "", "gateway": ""}
			return {"type": "set_internet", "device_id": _device(["nat_router"]), "mode": _pick(["fixed", "fixed", "fixed", "fixed", "maybe"]), "ip": _pick(["203.0.113.58", "203.0.113.58", "203.0.113.77", _address()]),
					"mask": _mask(), "gateway": _pick(["203.0.113.1", "203.0.113.1", "203.0.113.1", _address()])}
		"nat":
			return {"type": "set_nat", "device_id": _device(["nat_router"]), "on": _chance(0.7)}
		"dhcp":
			var range_of: Array = _range(_nets())
			return {"type": "set_dhcp", "device_id": _device(["nat_router"]), "on": _chance(0.8), "first": range_of[0], "last": range_of[1], "net": _net_id()}
		"net":
			return _net()
		"remove_net":
			return {"type": "remove_router_net", "device_id": _device(["nat_router"]), "id": _net_id()}
		"reach":
			return {"type": "set_reach", "device_id": _device(["nat_router"]), "from_id": _net_id(), "to_id": _net_id(), "on": _chance(0.4)}
		"vlan":
			return {"type": "set_vlan", "device_id": _device(["switch"]), "id": _pick([1, 10, 10, 20, 20, 30, 99, 0, 4095]), "name": _pick(["Servers", "PCs", "", "A name that is far too long for a label"])}
		"remove_vlan":
			return {"type": "remove_vlan", "device_id": _device(["switch"]), "id": _vlan()}
		"port_vlan":
			var allowed: Array = []
			for round: int in _rng.randi_range(0, 3):
				allowed.append(_vlan())
			return {"type": "set_port_vlan", "device_id": _device(["switch"]), "port": _switch_port(), "mode": _pick(["access", "access", "trunk", "trunk", "both"]), "vlan": _vlan(), "allowed": allowed}
		"rule":
			return {"type": "add_rule", "device_id": _device(["nat_router"]), "rule": _rule()}
		"rule_change":
			return {"type": "change_rule", "device_id": _device(["nat_router"]), "rule_id": _rule_id(), "rule": _rule()}
		"rule_move":
			return {"type": "move_rule", "device_id": _device(["nat_router"]), "rule_id": _rule_id(), "step": _pick([-1, 1, -1, 1, 2])}
		"rule_remove":
			return {"type": "remove_rule", "device_id": _device(["nat_router"]), "rule_id": _rule_id()}
		"open_up":
			# A door that was only for one address is opened to everybody, and its owner tries.
			for rule: Dictionary in _state["devices"]["router5"]["rules"]:
				if str(rule["from"]) != "any" and str(rule["action"]) == "allow":
					var open: Dictionary = rule.duplicate()
					open["from"] = "any"
					_queue = [func() -> Dictionary: return {"type": "ask_customer", "customer_id": "zeb"}, func() -> Dictionary: return {"type": "ask_customer", "customer_id": "tomas"}]
					return {"type": "change_rule", "device_id": "router5", "rule_id": int(rule["id"]), "rule": open}
			return _people()
		"extra":
			if _chance(0.4):
				return {"type": "order_extra_address"}
			return {"type": "set_extra_address", "device_id": _device(["nat_router"]), "ip": _pick(["203.0.113.59", "203.0.113.59", "", _address()])}
		"server":
			return _pick([{"type": "level_server"}, {"type": "set_power", "on": _chance(0.75)}, {"type": "set_power", "on": true},
					{"type": "set_server_address", "ip": _near(), "mask": _mask(), "gateway": _pick([_gate(), _gate(), ""])}, {"type": "buy_server"}])
		"machine":
			return _new_machine(str(_pick(["", "", _person()])))
		"machine_set":
			var machine: Dictionary = _machine()
			if _chance(0.5) and not machine.is_empty():
				# Only one thing is changed.
				var same: Dictionary = {"type": "set_machine", "machine_id": machine["id"], "memory": int(machine["memory"]), "disk": int(machine["disk"]),
						"ip": machine["ip"], "mask": machine["mask"], "gateway": machine["gateway"], "customer": "", "vlan": int(machine.get("vlan", 0))}
				var change: Array = _pick([["ip", _near()], ["gateway", _gate()], ["customer", _person()], ["vlan", _tag()], ["memory", 1024], ["disk", 40]])
				same[change[0]] = change[1]
				return same
			var made: Dictionary = _new_machine(str(_pick(["", _person()])))
			for key: String in ["name", "system"]:
				made.erase(key)
			made.merge({"type": "set_machine", "machine_id": machine.get("id", "vm9")}, true)
			return made
		"machine_power":
			return {"type": "set_machine_power", "machine_id": _machine().get("id", "vm9"), "on": _chance(0.75)}
		"machine_delete":
			return {"type": "delete_machine", "machine_id": _machine().get("id", "vm9")}
		"machine_stop":
			# Stopped, and then taken away or made another size, or both parts of a wrong order.
			var id: String = str(_machine().get("id", "vm9"))
			var gone: bool = _chance(0.35)
			_queue = [func() -> Dictionary: return {"type": "delete_machine", "machine_id": id} if gone else _resized(id),
					func() -> Dictionary: return {"type": "set_machine_power", "machine_id": id, "on": true}, func() -> Dictionary: return {"type": "ask_customer", "customer_id": _person()}]
			return {"type": "set_machine_power", "machine_id": id, "on": false}
		"people":
			return _people()
		"serve":
			return _serve()
		"money":
			return _pick([{"type": "order_fibre", "plan_id": _pick(PLANS)}, {"type": "change_plan", "plan_id": _pick(PLANS)}, {"type": "order_item", "item_id": _pick(ITEMS)},
					{"type": "order_item", "item_id": _pick(ITEMS)}, {"type": "order_item", "item_id": _pick(ITEMS)}, {"type": "buy_server"}])
		"place":
			if _chance(0.15):
				return {"type": "store_device", "device_id": _pick(["router", "router", "router5", "pc1"])}
			return {"type": "place_device", "order_id": _order()}
		"return":
			return {"type": "return_item", "order_id": _order()}
		"stop":
			if _chance(0.15):
				return {"type": "cancel_stop"}
			return {"type": "plan_stop", "what": _pick([["network"], ["network"], ["mem2"], ["mem2", "disk146"], ["disk146"], ["move"], ["move", "mem2"], ["mem2", "mem2"], [], ["shelf"]]),
					"when": _pick(["now", "tonight", "tonight", "later"]), "told": _chance(0.6)}
		"day":
			return {"type": "end_day", "to_day": _pick([-1, -1, int(_state["firm"]["day"]) + 1, int(_state["firm"]["day"]) + 1, int(_state["firm"]["day"]) + 4, 0])}
		"words":
			return _pick([{"type": "set_firm_name", "name": _pick(["Garaget", "", "Nät och bilar", "x".repeat(80)])}, {"type": "close_chapter"}, {"type": "close_chapter"},
					{"type": "note_seen", "key": _pick(["done", "micke_mail", "micke_talked", "router_full", "mail_zeb_net", "mail_net", "tyre_note", "mail_gittan", "No Key"])}])
		"night":
			return _night()
		"through_night":
			_queue = [func() -> Dictionary: return {"type": "roll_generator"}, func() -> Dictionary: return {"type": "plug", "thing": "radiator", "on": false},
					func() -> Dictionary: return {"type": "plug", "thing": _pick(["pc2", "switch8", "fibre"]), "on": false}, func() -> Dictionary: return {"type": "generator_lead", "outlet": 1},
					func() -> Dictionary: return {"type": "start_generator"},
					func() -> Dictionary: return _do("move") if _chance(0.6) else _look(), func() -> Dictionary: return {"type": "night_call_micke"}, func() -> Dictionary: return {"type": "end_day", "to_day": -1}]
			return {"type": "night_door"}
		"reload":
			return {"type": "=reload"}
		"back":
			_queue.clear()
			return {"type": "=back"}
		"shake":
			return {"type": "=shake", "seed": _rng.randi_range(0, 1_000_000)}
		"broken":
			return {"type": "=broken", "seed": _rng.randi_range(0, 1_000_000)}
		"reset":
			return {"type": "reset"}
	return {"type": "unknown"}


# ---------------------------------------------------------------------------

func _look() -> Dictionary:
	var from: String = str(_pick(["pc1", "pc1", "pc1", "pc2", _device(["pc"])]))
	var target: String = _address() if _chance(0.8) else str(_pick(_host_names()))
	match _rng.randi_range(0, 6):
		0, 1, 2:
			return {"type": "ping", "from_device": from, "target": target}
		3:
			return {"type": "lookup", "from_device": from, "name": _pick(_host_names())}
	return {"type": "connect", "from_device": from, "target": target, "port": _port_number(), "proto": _pick(["tcp", "tcp", "tcp", "udp", "any"])}


func _cable() -> Dictionary:
	var free: Array[String] = []
	var all: Array[String] = []
	for device_id: String in _state["devices"]:
		var device: Dictionary = _state["devices"][device_id]
		var few: int = 0
		for port: String in device["ports"]:
			all.append(device_id + "/" + port)
			# Not every port of a big switch, or nothing else would ever be picked.
			if bool(device["present"]) and not bool(device["ports"][port]["link"]) and few < 5:
				free.append(device_id + "/" + port)
				few += 1
	if free.size() < 2 or _chance(0.08):
		return {"type": "connect_cable", "port_a": _pick(all), "port_b": _pick(all + ["ghost/eth0", "pc1", ""])}
	var a: String = str(_pick(free))
	free = free.filter(func(port: String) -> bool: return port.get_slice("/", 0) != a.get_slice("/", 0))
	if free.is_empty():
		free = all
	var hubs: Array[String] = free.filter(func(port: String) -> bool: return port.begins_with("switch"))
	return {"type": "connect_cable", "port_a": a, "port_b": _pick(hubs) if not hubs.is_empty() and _chance(0.6) else _pick(free)}


## An address that fits where this PC is plugged in, as far as can be told from the router's list.
func _good_pc(device_id: String) -> Dictionary:
	var nets: Array = _nets()
	var net: Dictionary = {"ip": "192.168.1.1", "mask": "255.255.255.0"}
	for found: Dictionary in nets:
		if (found["near"] as Array).has(device_id):
			net = found
	return {"type": "set_pc_address", "device_id": device_id, "ip": str(net["ip"]).get_slice(".", 0) + "." + str(net["ip"]).get_slice(".", 1) + "." + str(net["ip"]).get_slice(".", 2)
			+ (".10" if device_id == "pc1" else ".20"), "mask": net["mask"], "gateway": net["ip"], "dns": "198.51.100.53"}


func _net() -> Dictionary:
	var ip: String = str(_pick(["10.10.10.1", "10.10.20.1", "192.168.50.1", "192.168.1.65", _address()]))
	var base: String = ip.get_slice(".", 0) + "." + ip.get_slice(".", 1) + "." + ip.get_slice(".", 2)
	var net: Dictionary = {"name": _pick(["Servers", "PCs", "", "Guests"]), "ip": ip, "mask": _mask(), "port": _pick(["lan1", "lan2", "lan3", "lan4", "lan4", "", "wan"]),
			"tag": _pick([0, 0, 10, 20, 20, 5000]), "dhcp": {"on": _chance(0.4), "first": base + ".100", "last": base + _pick([".150", ".150", ".90", ""])}}
	var id: int = 0 if _chance(0.6) else _net_id()
	if id > 0 and _chance(0.7):
		var part: String = str(_pick(net.keys()))
		net = {part: net[part]}
	elif id == 1:
		net["port"] = ""
		net["tag"] = 0
	return {"type": "set_router_net", "device_id": _device(["nat_router"]), "id": id, "net": net}


func _rule() -> Dictionary:
	var ways: Array = [["any", 1, "tcp", 22], ["any", 1, "tcp", 80]]
	var customers: Dictionary = _state["firm"]["customers"]
	for who: String in customers:
		for door: Dictionary in customers[who].get("doors", []):
			ways.append([_pick(["any", str(customers[who].get("only_from", "any"))]), _pick([1, 2]), door["proto"], int(door["port"])])
	var way: Array = _pick(ways)
	var machine: Dictionary = _machine()
	var rule: Dictionary = {"action": "allow", "from": way[0] if str(way[0]) != "" else "any", "outside": way[1], "proto": way[2], "port": way[3], "to_ip": machine.get("ip", "192.168.1.30"), "to_port": 0}
	if _chance(0.55):
		var change: Array = _pick([["action", "block"], ["action", "block"], ["from", _address()], ["from", "192.0.2.90"], ["from", "192.0.2.77"], ["outside", _pick([1, 2, 3])], ["proto", _pick(["any", "udp", "icmp"])],
				["port", _port_number()], ["port", 0], ["to_ip", _address()], ["to_port", _port_number()]])
		rule[change[0]] = change[1]
	return rule


func _new_machine(customer: String) -> Dictionary:
	var wants: Dictionary = _state["firm"]["customers"].get(customer, {})
	var out: Dictionary = {"type": "create_machine", "name": _pick(["folkrace", "webb", "copy", "Bad Name", "", "box%d" % _rng.randi_range(1, 99)]), "memory": _pick([256, 256, 512, 1024, 4096, 100]),
			"disk": _pick([10, 10, 20, 40, 900, 1]), "system": _pick(SYSTEMS), "ip": _near(), "mask": _mask(), "gateway": _pick([_gate(), _gate(), _gate(), "", _address()]),
			"customer": customer, "vlan": _tag()}
	if wants.has("needs") and wants["needs"] is Dictionary and (wants["needs"] as Dictionary).has("memory") and _chance(0.7):
		out.merge({"name": customer + str(_rng.randi_range(1, 99)), "memory": int(wants["needs"]["memory"]), "disk": int(wants["needs"]["disk"]), "system": str(wants["needs"].get("system", "barkbat"))}, true)
	return out


## The same machine with other sizes, which may be too small for whoever is on it.
func _resized(id: String) -> Dictionary:
	for machine: Dictionary in _state["devices"]["server"].get("machines", []):
		if str(machine["id"]) == id:
			return {"type": "set_machine", "machine_id": id, "memory": _pick([128, 256, 512, 1024]), "disk": _pick([4, 5, 10, 20, 40]), "ip": machine["ip"], "mask": machine["mask"],
					"gateway": machine["gateway"], "customer": "", "vlan": int(machine.get("vlan", 0))}
	return {"type": "delete_machine", "machine_id": id}


func _people() -> Dictionary:
	var who: String = _person()
	match _rng.randi_range(0, 8):
		0, 1:
			return {"type": "answer_customer", "customer_id": who}
		2, 3, 4:
			return {"type": "ask_customer", "customer_id": who}
		5:
			return {"type": "ask_micke"}
		6:
			return {"type": "send_invoice", "customer_id": who, "note": _pick(["", "Copy, March", "x".repeat(200)])}
	return {"type": "point_name", "customer_id": who, "ip": _pick(["", "203.0.113.58", "203.0.113.59", _address()])}


## Everything one customer needs, one thing at a time, with whatever happens in between.
func _serve() -> Dictionary:
	var open: Array[String] = []
	for who: String in _state["firm"]["customers"]:
		if str(_state["firm"]["customers"][who].get("state", "")) in ["asked", "reached"]:
			open.append(who)
	var who: String = str(_pick(open)) if not open.is_empty() else _person()
	var outside: int = int(_pick([1, 2]))
	var careless: bool = _chance(0.35)  # the door is open to everybody
	_queue.clear()
	_queue.append(func() -> Dictionary:
		var made: Dictionary = _new_machine(who)
		made.merge({"name": who + str(_rng.randi_range(1, 99)), "mask": "255.255.255.0", "gateway": _gate(), "vlan": 0}, true)
		return made)
	_queue.append(func() -> Dictionary: return {"type": "set_machine_power", "machine_id": _machine_of(who).get("id", "vm9"), "on": true})
	for number: int in (_state["firm"]["customers"].get(who, {}).get("doors", []) as Array).size():
		_queue.append(func() -> Dictionary:
			var person: Dictionary = _state["firm"]["customers"][who]
			var door: Dictionary = person["doors"][number]
			return {"type": "add_rule", "device_id": "router5", "rule": {"action": "allow", "from": str(person["only_from"]) if str(person["only_from"]) != "" and not careless else "any", "outside": outside,
					"proto": door["proto"], "port": int(door["port"]), "to_ip": _machine_of(who).get("ip", ""), "to_port": int(door["inside"])}})
	_queue.append(func() -> Dictionary: return {"type": "point_name", "customer_id": who, "ip": "203.0.113.58" if outside == 1 else "203.0.113.59"})
	_queue.append(func() -> Dictionary: return {"type": "ask_customer", "customer_id": who})
	_queue.append(func() -> Dictionary: return {"type": "send_invoice", "customer_id": who, "note": ""})
	return {"type": "answer_customer", "customer_id": who}


func _night() -> Dictionary:
	if _chance(0.15):
		return _do("move")
	var things: Array = (_state["firm"]["night"]["plugs"] as Dictionary).keys() + ["radiator", "router8"]
	return _pick([{"type": "night_look", "thing": _pick(things + ["light_switch"])}, {"type": "night_door"}, {"type": "roll_generator"}, {"type": "generator_lead", "outlet": _rng.randi_range(0, 3)},
			{"type": "start_generator"}, {"type": "start_generator"}, {"type": "stop_generator"}, {"type": "night_call_micke"},
			{"type": "wall_plug", "on": false}, {"type": "wall_plug", "on": _chance(0.3)}, {"type": "plug", "thing": _pick(things), "on": _chance(0.5)}, {"type": "plug", "thing": _pick(things), "on": false}, {"type": "plug", "thing": _pick(things), "on": true}])


# ---------------------------------------------------------------------------

func _chance(part: float) -> bool:
	return _rng.randf() < part


func _pick(from: Variant) -> Variant:
	return from[_rng.randi_range(0, from.size() - 1)]


## A device of one of these kinds that is there, and now and then another.
func _device(kinds: Array) -> String:
	var found: Array[String] = []
	for device_id: String in _state["devices"]:
		if kinds.has(str(_state["devices"][device_id]["kind"])) and (bool(_state["devices"][device_id]["present"]) or _chance(0.08)):
			found.append(device_id)
	return str(_pick(found)) if not found.is_empty() and _chance(0.96) else str(_pick(Array(_state["devices"].keys()) + Array(NOT_THERE)))


func _everybody() -> Array:
	var out: Array = (_state["devices"] as Dictionary).keys()
	for machine: Dictionary in _state["devices"]["server"].get("machines", []):
		out.append_array([machine["id"], machine["id"]])
	for home: String in ["unknown", "micke", "gittan", "zeb", "tomas", "tomas_new", "ingegerd", "stadsnat"]:
		out.append("net:" + home)
	return out


func _nets() -> Array:
	return _state["devices"]["router5"].get("nets", []) as Array


func _net_id() -> int:
	return int(_pick(_nets())["id"]) if _chance(0.95) else 9


func _gate() -> String:
	return str(_pick(_nets())["ip"])


## A free or taken address near one of the router's own.
func _near() -> String:
	var gate: String = _gate()
	return gate.get_slice(".", 0) + "." + gate.get_slice(".", 1) + "." + gate.get_slice(".", 2) + "." + str(_pick([5, 30, 31, 32, 33, 34, 35, 40, 10, 100])) if _chance(0.93) else _address()


func _range(nets: Array) -> Array:
	var gate: String = str(_pick(nets)["ip"])
	var base: String = gate.get_slice(".", 0) + "." + gate.get_slice(".", 1) + "." + gate.get_slice(".", 2)
	return _pick([[base + ".100", base + ".150"], [base + ".100", base + ".150"], [base + ".100", base + ".100"], [base + ".1", base + ".20"], [base + ".50", base + ".40"], ["", ""], [base + ".10", base + ".12"]])


## Mostly one that somebody has.
func _address() -> String:
	if _chance(0.06):
		return str(_pick(BAD))
	if _chance(0.35):
		return str(_pick(FIXED))
	var used: Array[String] = []
	for device_id: String in _state["devices"]:
		var device: Dictionary = _state["devices"][device_id]
		if str(device["kind"]) != "switch":
			for port: String in device["ports"]:
				if str(device["ports"][port]["ip"]) != "" and not used.has(str(device["ports"][port]["ip"])):
					used.append(str(device["ports"][port]["ip"]))
	for net: Dictionary in _nets():
		used.append(str(net["ip"]))
	for machine: Dictionary in _state["devices"]["server"].get("machines", []):
		used.append_array([str(machine["ip"]), str(machine["ip"])])
	return str(_pick(used)) if not used.is_empty() else str(_pick(FIXED))


func _mask() -> String:
	return str(_pick(MASKS)) if _chance(0.95) else str(_pick(BAD_MASKS))


func _port_number() -> int:
	var ports: Array = PORTS.duplicate()
	for who: String in _state["firm"]["customers"]:
		for door: Dictionary in _state["firm"]["customers"][who].get("doors", []):
			ports.append_array([int(door["port"]), int(door["inside"])])
	return int(_pick(ports))


func _host_names() -> Array:
	var names: Array = Array(NAMES).duplicate()
	for who: String in _state["firm"]["customers"]:
		if _state["firm"]["customers"][who].has("host_name"):
			names.append(str(_state["firm"]["customers"][who]["host_name"]))
	return names


func _vlan() -> int:
	var known: Array = []
	for device: String in ["switch", "switch8"]:
		for vlan: Dictionary in _state["devices"][device]["vlans"]:
			known.append(int(vlan["id"]))
	return int(_pick(known)) if _chance(0.93) else 77


func _tag() -> int:
	return int(_pick([0, 0, 0, 0, 0, 10, 20, _vlan(), 5000]))


## Mostly one with a cable.
func _switch_port() -> String:
	var cabled: Array[String] = []
	for port: String in _state["devices"]["switch"]["ports"]:
		if bool(_state["devices"]["switch"]["ports"][port]["link"]):
			cabled.append(port)
	return str(_pick(cabled)) if not cabled.is_empty() and _chance(0.85) else str(_rng.randi_range(1, 26))


func _rule_id() -> int:
	var rules: Array = _state["devices"]["router5"]["rules"]
	return int(_pick(rules)["id"]) if not rules.is_empty() and _chance(0.96) else 77


func _person() -> String:
	var known: Array[String] = []
	for who: String in _state["firm"]["customers"]:
		if str(_state["firm"]["customers"][who].get("state", "none")) != "none":
			known.append(who)
	return str(_pick(known)) if not known.is_empty() and _chance(0.85) else str(_pick(Array(PEOPLE) + ["olle"]))


func _machine() -> Dictionary:
	var machines: Array = _state["devices"]["server"].get("machines", [])
	return _pick(machines) if not machines.is_empty() else {}


## The newest one that is theirs, or the newest of all.
func _machine_of(who: String) -> Dictionary:
	var machines: Array = _state["devices"]["server"].get("machines", [])
	var out: Dictionary = machines[-1] if not machines.is_empty() else {}
	for machine: Dictionary in machines:
		if str(machine["customer"]) == who:
			out = machine
	return out


func _order() -> int:
	var orders: Array = _state["firm"]["orders"]
	var here: Array = orders.filter(func(order: Dictionary) -> bool: return str(order["state"]) == "arrived")
	if not here.is_empty() and _chance(0.7):
		orders = here
	return int(_pick(orders)["id"]) if not orders.is_empty() and _chance(0.95) else 77
