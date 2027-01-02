class_name CliLab
extends CliSession
## The same window with a box on a sheet in network mode at the other end: a router, a switch that routes, or the switch of the story, which can have an
## address of its own there. What each of them knows is in data/cli_lab.json, and is read by CliLabWords.
##
## Everything is worked out from what the state says of the box, so what is set in its windows is there here at once, and the other way round.

const TRUNKS: PackedStringArray = ["mode_access", "mode_trunk", "access_vlan", "allowed", "allowed_add", "allowed_remove", "native"]
const SIDES: Dictionary = {"ospf_cost": "cost", "ospf_hello": "hello", "ospf_dead": "dead"}
const MAKER := "Tallnet "
const POOL_KEYS: Dictionary = {"pool_router": "gateway", "pool_dns": "dns"}

var _at: Dictionary = {}              ## the interface one is in, as in CliLabWords
var _has_tag: bool = false            ## encapsulation has been typed for one that is not there yet
var _list: Dictionary = {}            ## the access list one is in: {"name", "extended"}
var _pool: Dictionary = {}            ## the range one is in, as CliLabShow.pools() gives it. One that is not there yet has "id" 0 and "net" 0
var _next_pool: Dictionary = {}       ## the same as it will be when the host has said yes


func open(state: Dictionary, device_id: String) -> Array[String]:
	_words = CliLabWords.new(str(state["devices"][device_id]["model"]))
	_at = {}
	_pool = {}
	return super(state, device_id)


func answer(replies: Array[Dictionary], state: Dictionary) -> Array[String]:
	var lines: Array[String] = super(replies, state)
	var next: Dictionary = _next_pool
	_next_pool = {}
	if replies.is_empty() or not bool(replies[-1].get("ok", false)):
		return lines
	if replies[-1].has("ask"):
		lines.append_array(CliLabShow.asked(_words, replies[-1]["ask"]))
	if not next.is_empty():
		_pool = next.merged({"id": int(replies[-1]["id"])}, true)
	return lines


func help(line: String, state: Dictionary) -> Array[String]:
	see(state)
	var lines: Array[String] = CliLabLists.help(_lab(), line, _place()) if is_alive() and _ask.is_empty() else ([] as Array[String])
	return lines if not lines.is_empty() else super(line, state)


func complete(line: String, state: Dictionary) -> String:
	see(state)
	var whole: String = CliLabLists.complete(_lab(), line, _place()) if is_alive() and _ask.is_empty() else ""
	return whole if whole != "" else super(line, state)


func _wrong(line: String, understood: Dictionary) -> Array[String]:
	if str(understood["wrong"]) == "invalid" and _lab().lack != "":
		return CliHelp.fold(_words.say("acl_lacks", {"word": _lab().lack}))
	return super(line, understood)


func _lab() -> CliLabWords:
	return _words as CliLabWords


func _name() -> String:
	return super() if _model() == "K24" else str(_box.get("name", "")).replace(" ", "-")


func _is_core() -> bool:
	return bool(_box.get("core", false))


## Whether it has a port to the internet.
func _has_outside() -> bool:
	return str(_box.get("kind", "")) == "nat_router" and not bool(_box.get("routed", false))


func _mode_of(it: Dictionary) -> String:
	if it["kind"] == "vlan":
		return "svi"
	if it["kind"] == "sub":
		return "sub"
	if it["kind"] == "group":
		return "group"
	if _box["kind"] == "switch" or _is_core():
		return "port"
	return "wan" if _is_outside(it) else "if"


func _is_outside(it: Dictionary) -> bool:
	return _has_outside() and it["kind"] == "port" and int(it["number"]) == 0


## The network of the box at this interface, as the state has it, or {}.
func _net_at(it: Dictionary) -> Dictionary:
	return CliLabShow.net_at(_lab(), _box, it)


## The number LabVlanIp knows the place by.
func _where(it: Dictionary) -> int:
	return int(it["number"]) if it["kind"] == "vlan" else LabVlanIp.ALONE + int(it["number"])


func _refuse(id: String, values: Dictionary = {}) -> Array[String]:
	return CliHelp.fold(_words.say(id, values))


func _do(command: String, values: Dictionary, out: Dictionary) -> void:
	var before: String = _mode
	var lines: Array[String] = []
	var commands: Array = out["commands"]
	if TRUNKS.has(command) and _is_core() and _ports.any(_is_alone):
		out["lines"] = _refuse("alone", {"name": _lab().called({"kind": "port", "number": int(_ports.filter(_is_alone)[0]), "sub": 0})})
		return
	match command:
		"show_ports":
			lines = CliLabShow.ports(_lab(), _set_to, _lit())
		"show_running":
			lines = CliShow.with_head(_words, CliLabShow.config(_lab(), _box, _set_to, _name()))
		"show_running_if":
			var block: Array[String] = ["!"]
			block.append_array(CliLabShow.interface(_lab(), _box, _set_to, values["<if>"]))
			block.append("end")
			lines = CliShow.with_head(_words, block)
		"show_startup":
			lines = _startup()
		"show_version":
			if _model() == "K24":
				super(command, values, out)
				return
			lines = [_words.say("version", {"name": MAKER + _model(), "count": _words.port_count})]
		"show_if":
			lines = CliLabShow.interfaces(_lab(), _box)
		"show_route":
			lines = CliLabShow.routes(_lab(), _box)
		"show_neighbors":
			lines = CliLabShow.neighbors(_lab(), _box)
		"show_bindings":
			lines = CliLabShow.bindings(_lab(), _box)
		"show_lists":
			lines = CliLabLists.shown(_lab(), _box, str(values.get("<aclname>", "")))
		"save":
			if _model() == "K24":
				super(command, values, out)
				return
			lines = [_words.say("keeps")]
		"hostname":
			if str(values["<word>"]) != _name():
				commands.append(CliOrders.give_name(_device_id, str(values["<word>"])))
			_then = {"mode": "config"}
		"ping", "trace":
			commands.append(CliLabOrders.ask(_device_id, command, str(values["<ip>"])))
		"go":
			_at = values["<if>"]
			_has_tag = false
			_mode = _mode_of(_at)
			if _at["kind"] == "group":
				_ports.assign(CliLabTree.members(_box.get("bundles", {}), int(_at["number"])))
				lines = _refuse("group_empty", {"group": _at["number"]}) if _ports.is_empty() else lines
			else:
				_ports.assign([_lab().port_of(int(_at["number"]))] if _at["kind"] != "vlan" else [])
		"up":
			if _mode != "range":
				lines = _refuse("is_up", {"name": _lab().called(_at)})
		"ip_address":
			lines = _give_address(str(values["<ip>"]), str(values["<mask>"]), commands)
		"dhcp_address":
			commands.append(CliLabOrders.ask_provider(_device_id))
		"no_ip":
			lines = _take_address(_at, commands)
		"no_if":
			_then = {"mode": "config"}
			lines = _take_interface(values["<if>"], commands)
		"encapsulation":
			lines = _tag(int(values["<vlan>"]))
		"helper", "no_helper":
			var net: Dictionary = _net_at(_at)
			if str(net.get("ip", "")) == "":
				lines = _refuse("address_first", {"name": _lab().called(_at)})
			else:
				commands.append(CliLabOrders.relay(_device_id, int(net["id"]), str(values.get("<ip>", ""))))
		"alone", "joined":
			for port: String in _ports:
				if _is_alone(port) != (command == "alone"):
					commands.append(CliLabOrders.own_address(_device_id, LabVlanIp.ALONE + int(port), {"ip": ""} if command == "alone" else {}))
		"gateway", "no_gateway":
			var own: Dictionary = _box.get("own", {})
			if own.is_empty():
				if command == "gateway":
					lines = _refuse("own_first")
			else:
				_then = {"mode": "config"}
				commands.append(CliLabOrders.own_address(_device_id, int(own["vlan"]), own.merged({"gateway": str(values.get("<ip>", ""))}, true)))
		"routing":
			lines = [_words.say("routes_already")]
		"route":
			_then = {"mode": "config"}
			_give_route(str(values["<to>"]), str(values["<mask>"]), str(values["<via>"]), int(values.get("<number>", Routes.LEAST)), commands)
		"no_route":
			_then = {"mode": "config"}
			lines = _take_route(str(values["<to>"]), str(values["<mask>"]), str(values.get("<via>", "")), commands)
		"pool", "no_pool", "pool_network", "pool_router", "pool_dns", "no_pool_router", "no_pool_dns", "spare", "no_spare":
			lines = _do_pool(command, values, commands)
		"acl_std", "acl_ext":
			lines = _go_to_list(str(values["<aclname>"]), command == "acl_ext")
		"acl_permit", "acl_deny", "permit", "deny", "no_permit", "no_deny", "no_seq", "no_acl", "no_acl_std", "no_acl_ext":
			if command.contains("acl"):
				_then = {"mode": "config"}
			lines = _come_to(CliLabLists.change(_lab(), _device_id, _box, command, values, _list, 0), commands)
		"group_in", "group_out", "no_group_in", "no_group_out":
			var net: Dictionary = _net_at(_at)
			if net.is_empty() and not _is_outside(_at):
				lines = _refuse("in_a_vlan" if _is_core() and _at["kind"] == "port" else "address_first", {"name": _lab().called(_at)})
			else:
				lines = _come_to(CliLabLists.change(_lab(), _device_id, _box, command, values, _list, int(net.get("id", 0))), commands)
		"nat_list", "no_nat_list", "static_tcp", "static_udp", "no_static_tcp", "no_static_udp":
			_then = {"mode": "config"}
			lines = _come_to(CliLabLists.translate(_lab(), _device_id, _box, command, values, false), commands)
		"nat_inside", "nat_outside", "no_nat_inside", "no_nat_outside":
			lines = _come_to(CliLabLists.translate(_lab(), _device_id, _box, command, values, _is_outside(_at)), commands)
		"show_tree":
			lines = CliLabTree.shown(_lab(), _box, _set_to, _lit(), int(values["<vlan>"]))
		"show_trees":
			for vlan: int in _known():
				if not lines.is_empty():
					lines.append("")
				lines.append_array(CliLabTree.shown(_lab(), _box, _set_to, _lit(), vlan))
		"show_groups":
			lines = CliLabTree.summary(_lab(), _box)
		"tree_first", "no_tree_first", "tree_primary", "tree_secondary":
			_then = {"mode": "config"}
			var number: int = int(values.get("<first>", CliLabTree.NUMBERS.get(command, LabTree.ORDINARY)))
			if command == "tree_primary" or int((_set_to.get("tree_first", {}) as Dictionary).get(str(values["<vlan>"]), LabTree.ORDINARY)) != number:
				commands.append(CliLabOrders.tree(_device_id, int(values["<vlan>"]), number))
		"group_active", "group_passive", "no_group":
			if _ports.any(_is_alone):
				lines = _refuse("group_alone", {"name": _lab().called({"kind": "port", "number": int(_ports.filter(_is_alone)[0]), "sub": 0})})
			else:
				var before_that: Dictionary = _box.get("bundles", {})
				var after_that: Dictionary = CliLabTree.changed(before_that, _ports, int(values.get("<group>", 0)), command == "group_active")
				if after_that != before_that:
					commands.append(CliLabOrders.groups(_device_id, after_that))
		"ospf", "no_ospf", "router_id", "no_router_id", "network", "no_network", "quiet", "no_quiet", "default_own", "default_always", "no_default", "ospf_cost", "ospf_hello", "ospf_dead", \
				"no_ospf_cost", "no_ospf_hello", "no_ospf_dead":
			lines = _do_ospf(command, values, commands)
		_:
			super(command, values, out)
			if command == "range":
				_at = {}
			return
	out["lines"] = lines
	if not lines.is_empty() and lines[0].begins_with("% "):
		_then = {}
		_mode = before
	elif commands.is_empty() and not _then.is_empty():
		answer([], {"devices": {_device_id: _box}})


func _startup() -> Array[String]:
	if _model() != "K24":
		return CliLabShow.config(_lab(), _box, _set_to, _name())
	var kept: Dictionary = _box.get("startup", {})
	if kept.is_empty():
		return super()
	var called: String = str(kept.get("called", ""))
	return CliLabShow.config(_lab(), {"kind": "switch", "own": kept.get("own", {}), "bundles": kept.get("bundles", {})}, CliShow.settings(kept), called if called != "" else _model())


# ---------------------------------------------------------------------------
# Addresses

func _is_alone(port: String) -> bool:
	return _is_core() and not _net_at({"kind": "port", "number": int(port), "sub": 0}).is_empty()


static func _is_same_network(ip: String, mask: String, other: String) -> bool:
	return other != "" and Ip.parse(ip) >= 0 and Ip.is_valid_mask(Ip.parse(mask)) and Ip.same_network(Ip.parse(ip), Ip.parse(other), Ip.parse(mask))


func _give_address(ip: String, mask: String, commands: Array) -> Array[String]:
	if _box["kind"] == "switch":
		var own: Dictionary = _box.get("own", {})
		var gateway: String = str(own.get("gateway", ""))
		commands.append(CliLabOrders.own_address(_device_id, int(_at["number"]), {"ip": ip, "mask": mask, "gateway": gateway if _is_same_network(ip, mask, gateway) else ""}))
		if not own.is_empty() and int(own["vlan"]) != int(_at["number"]):
			_then = {"lines": _refuse("moved", {"before": own["vlan"], "now": _at["number"]})}
		return []
	if _is_outside(_at):
		var gateway: String = str(_box["wan"]["gateway"])
		commands.append(CliLabOrders.internet(_device_id, ip, mask, gateway if _box["wan"]["mode"] == "fixed" and _is_same_network(ip, mask, gateway) else ""))
		return []
	var net: Dictionary = _net_at(_at)
	# A range that would lie outside the new network goes with the old one.
	var range: Dictionary = net.get("dhcp", {})
	var keeps: bool = bool(range.get("on", false)) and _is_same_network(ip, mask, str(range["first"])) and _is_same_network(ip, mask, str(range["last"]))
	if _is_core():
		if _at["kind"] == "port" and net.is_empty():
			return _refuse("in_a_vlan", {"name": _lab().called(_at)})
		commands.append(CliLabOrders.own_address(_device_id, _where(_at), {"ip": ip, "mask": mask, "first": range["first"] if keeps else "", "last": range["last"] if keeps else ""}))
		return []
	if _at["kind"] == "sub" and net.is_empty() and not _has_tag:
		return _refuse("tag_first", {"tag": _at["sub"]})
	var its: Dictionary = {"ip": ip, "mask": mask}
	if net.is_empty():
		its.merge({"name": "", "port": _lab().port_of(int(_at["number"])), "tag": int(_at["sub"])})
	elif not keeps:
		its["dhcp"] = {"on": false, "first": "", "last": ""}
	commands.append(CliLabOrders.network(_device_id, int(net.get("id", 0)), its))
	return []


func _take_address(it: Dictionary, commands: Array) -> Array[String]:
	if _box["kind"] == "switch":
		if int((_box.get("own", {}) as Dictionary).get("vlan", 0)) == int(it["number"]):
			commands.append(CliLabOrders.own_address(_device_id, int(it["number"]), {}))
		return []
	if _is_outside(it):
		commands.append(CliLabOrders.internet(_device_id, "", "", ""))
		return []
	var net: Dictionary = _net_at(it)
	if str(net.get("ip", "")) == "":
		return []
	if _is_core():
		commands.append(CliLabOrders.own_address(_device_id, _where(it), {} if it["kind"] == "vlan" else {"ip": ""}))
	elif it["kind"] == "port" and bool(_box["routed"]):
		commands.append(CliLabOrders.bare(_device_id, int(net["id"])))
	elif it["kind"] == "vlan":
		return _refuse("first_stays", {"name": _lab().called(it)})
	else:
		_has_tag = it["kind"] == "sub"
		commands.append(CliLabOrders.remove_network(_device_id, int(net["id"])))
	return []


func _take_interface(it: Dictionary, commands: Array) -> Array[String]:
	if it["kind"] == "port":
		return _refuse("port_stays", {"name": _lab().called(it)})
	if it["kind"] == "group":
		var together: Array[String] = CliLabTree.members(_box.get("bundles", {}), int(it["number"]))
		if together.is_empty():
			return _refuse("no_group", {"group": it["number"]})
		commands.append(CliLabOrders.groups(_device_id, CliLabTree.changed(_box["bundles"], together, 0, false)))
		return []
	var no: Array[String] = _take_address(it, commands)
	_has_tag = false
	return no


func _tag(tag: int) -> Array[String]:
	if tag != int(_at["sub"]):
		return _refuse("tag_is_name", {"tag": tag, "name": _lab().called(_at.merged({"sub": tag}, true))})
	_has_tag = true
	return []


# ---------------------------------------------------------------------------
# Access lists

func _go_to_list(name: String, extended: bool) -> Array[String]:
	if not LabAcl.can_be(name, extended):
		return _refuse("acl_number")
	var there: Dictionary = LabAcl.find(_box["lists"], name)
	if not there.is_empty() and there["extended"] != extended:
		return _refuse("acl_kind", {"list": name})
	_list = {"name": name, "extended": extended}
	_mode = "eacl" if extended else "acl"
	return []


## What CliLabLists made of a line. Nothing goes to the host when it is refused.
func _come_to(its: Dictionary, commands: Array) -> Array[String]:
	if its.has("refused"):
		return CliHelp.fold(str(its["refused"]))
	commands.append_array(its["commands"] as Array)
	return its["lines"]


# ---------------------------------------------------------------------------
# Routes

func _give_route(to: String, mask: String, via: String, distance: int, commands: Array) -> void:
	var wan: Dictionary = _box["wan"]
	if _has_outside() and Ip.parse(to) == 0 and Ip.parse(mask) == 0 and distance == Routes.LEAST and wan["mode"] == "fixed" and _is_same_network(str(wan["ip"]), str(wan["mask"]), via):
		if Ip.parse(via) != Ip.parse(str(wan["gateway"])):
			commands.append(CliLabOrders.internet(_device_id, str(wan["ip"]), str(wan["mask"]), via))
		return
	var id: int = 0
	for route: Dictionary in _routes_to(to, mask):
		if Ip.parse(str(route["via"])) == Ip.parse(via):
			id = int(route["id"])
			if int(route["distance"]) == distance:
				return
	commands.append(CliLabOrders.route(_device_id, id, to, mask, via, distance))


func _routes_to(to: String, mask: String) -> Array:
	return (_box["routes"] as Array).filter(func(route: Dictionary) -> bool: return Ip.parse(str(route["to"])) == Ip.parse(to) and Ip.parse(str(route["mask"])) == Ip.parse(mask))


func _take_route(to: String, mask: String, via: String, commands: Array) -> Array[String]:
	for route: Dictionary in _routes_to(to, mask):
		if via == "" or Ip.parse(str(route["via"])) == Ip.parse(via):
			commands.append(CliLabOrders.remove_route(_device_id, int(route["id"])))
	var wan: Dictionary = _box["wan"]
	if _has_outside() and Ip.parse(to) == 0 and Ip.parse(mask) == 0 and wan["mode"] == "fixed" and str(wan["gateway"]) != "" and (via == "" or Ip.parse(via) == Ip.parse(str(wan["gateway"]))):
		commands.append(CliLabOrders.internet(_device_id, str(wan["ip"]), str(wan["mask"]), ""))
	if commands.is_empty():
		return _refuse("no_such_route")
	return []


# ---------------------------------------------------------------------------
# Addresses it gives to others

func _do_pool(command: String, values: Dictionary, commands: Array) -> Array[String]:
	match command:
		"pool", "no_pool":
			var name: String = str(values["<word>"])
			var there: Array = CliLabShow.pools(_box).filter(func(one: Dictionary) -> bool: return str(one["name"]).to_lower() == name.to_lower())
			if command == "pool":
				_mode = "dhcp"
				_pool = there[0] if not there.is_empty() else {"id": 0, "net": 0, "name": name, "ip": "", "mask": "", "gateway": "", "dns": ""}
				return []
			if there.is_empty():
				return _refuse("no_such_pool", {"name": name})
			_then = {"mode": "config"}
			commands.append(CliLabOrders.pool(_device_id, int(there[0]["id"]), {}) if int(there[0]["net"]) == 0 else _stop_giving(there[0]))
		"pool_network":
			var ip: int = Ip.parse(str(values["<ip>"]))
			var mask: int = Ip.parse(str(values["<mask>"]))
			_send_pool({"ip": Ip.to_text(ip), "mask": Ip.to_text(mask), "first": Ip.to_text(Ip.network_of(ip, mask) + 1), "last": Ip.to_text(Ip.broadcast_of(ip, mask) - 1)}, commands)
		"pool_router", "pool_dns", "no_pool_router", "no_pool_dns":
			_send_pool({str(POOL_KEYS[command.trim_prefix("no_")]): str(values.get("<ip>", ""))}, commands)
			if commands.is_empty():
				return _refuse("waits_for_network")
		"spare", "no_spare":
			_then = {"mode": "config"}
			var pair: Array = [str(values["<ip>"]), str(values.get("<to>", values["<ip>"]))]
			var pairs: Array = (_box["spared"] as Array).duplicate(true)
			var is_there: bool = pairs.has(pair)
			if command == "no_spare" and not is_there:
				return _refuse("no_such_spared")
			if command == "spare" and is_there:
				return []
			if is_there:
				pairs.erase(pair)
			else:
				pairs.append(pair)
			commands.append(CliLabOrders.spare(_device_id, pairs))
	return []


## The range one is in, with this changed. While it has no network yet, it is only remembered in this window.
func _send_pool(what: Dictionary, commands: Array) -> void:
	for there: Dictionary in CliLabShow.pools(_box):
		if int(_pool["id"]) > 0 and int(there["id"]) == int(_pool["id"]) and int(there["net"]) == 0:
			_pool = there  # it may have been changed in its window meanwhile
	var its: Dictionary = _pool.merged(what, true)
	if str(its["ip"]) == "":
		_pool = its
		return
	if int(_pool["net"]) > 0:
		# It was set in the window of that network, where only a range can be given.
		commands.append(_stop_giving(_pool))
	commands.append(CliLabOrders.pool(_device_id, int(_pool["id"]), its))
	_next_pool = its.merged({"net": 0}, true)


## A network that gives addresses by itself stops doing that.
func _stop_giving(pool: Dictionary) -> NetCommand:
	for net: Dictionary in _box["nets"]:
		if int(net["id"]) == int(pool["net"]):
			if _is_core():
				return CliLabOrders.own_address(_device_id, int(net["id"]), {"ip": net["ip"], "mask": net["mask"]})
			return CliLabOrders.network(_device_id, int(net["id"]), {"dhcp": {"on": false, "first": "", "last": ""}})
	return null


# ---------------------------------------------------------------------------
# OSPF

func _do_ospf(command: String, values: Dictionary, commands: Array) -> Array[String]:
	var its: Dictionary = (_box["ospf"]["set"] as Dictionary).duplicate(true)
	if its.is_empty():
		its = LabOspf.blank()
		its["process"] = 0
	var before: Dictionary = its.duplicate(true)
	match command:
		"ospf", "no_ospf":
			var number: int = int(values["<number>"])
			if command == "no_ospf":
				if int(its["process"]) != number:
					return _refuse("ospf_not_on")
				_then = {"mode": "config"}
				its = LabOspf.blank().merged({"process": 0, "sides": its["sides"]}, true)
			elif int(its["process"]) != 0 and int(its["process"]) != number:
				return _refuse("one_ospf", {"number": its["process"]})
			else:
				its["process"] = number
				_then = {"mode": "router"}
		"router_id", "no_router_id":
			its["id"] = str(values.get("<ip>", ""))
		"network", "no_network":
			var wild: int = Ip.parse(str(values["<wild>"]))
			var one: Dictionary = {"ip": Ip.to_text(Ip.parse(str(values["<ip>"])) & (Ip.FULL & ~wild)), "wild": Ip.to_text(wild), "area": int(values["<area>"])}
			var rest: Array = (its["networks"] as Array).filter(func(old: Dictionary) -> bool: return old["ip"] != one["ip"] or old["wild"] != one["wild"])
			if command == "network":
				# The same line with another area is the old one, moved.
				if rest.size() == (its["networks"] as Array).size():
					rest.append(one)
				else:
					rest = (its["networks"] as Array).map(func(old: Dictionary) -> Dictionary: return one if old["ip"] == one["ip"] and old["wild"] == one["wild"] else old)
			elif rest.size() == (its["networks"] as Array).size():
				return _refuse("no_such_network")
			its["networks"] = rest
		"quiet", "no_quiet":
			var net: Dictionary = _net_at(values["<if>"])
			if net.is_empty():
				return _refuse("address_first", {"name": _lab().called(values["<if>"])})
			(its["passive"] as Array).erase(int(net["id"]))
			if command == "quiet":
				(its["passive"] as Array).append(int(net["id"]))
				(its["passive"] as Array).sort()
		"default_own", "default_always", "no_default":
			its["default"] = str({"default_own": "own", "default_always": "always"}.get(command, ""))
		_:
			var net: Dictionary = _net_at(_at)
			if net.is_empty():
				return _refuse("address_first", {"name": _lab().called(_at)})
			var id: String = str(net["id"])
			var side: Dictionary = (its["sides"] as Dictionary).get(id, {"cost": 0, "hello": 0, "dead": 0})
			side[SIDES[command.trim_prefix("no_")]] = int(values.get("<number>", 0))
			its["sides"][id] = side
	if its != before:
		commands.append(CliLabOrders.ospf(_device_id, its))
	return []
