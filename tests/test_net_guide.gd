extends "res://tests/case_net.gd"
## Somebody who has started on the two networks in their own way, stopped half way, and from
## there does exactly what the friend says and nothing else. It has to lead to the end from
## anywhere, without cutting off anybody who had got in, and without a gap in what he says.

const SETUPS := 40
const TURNS := 45

var _rng := RandomNumberGenerator.new()
var _friend: Dictionary = _data("friend")
var _isp: Dictionary = _data("isp")
var _letters: Dictionary = _data("letters")
var _made: int = 0


func _data(name: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string("res://data/%s.json" % name)) as Dictionary


func _chance(part: float) -> bool:
	return _rng.randf() < part


func _one(from: Array) -> Variant:
	return from[_rng.randi_range(0, from.size() - 1)]


## A command that may be refused. Then this setup goes without it.
func _try(h: GameHost, command: NetCommand) -> bool:
	return bool(h.submit(command)["ok"])


## Whoever sits at PC-2 follows the network he is on.
func _jocke(h: GameHost) -> void:
	var wanted: Dictionary = Guide.pc2_settings(h.get_state(), _friend)
	if not Guide.pc2_matches(h.get_state(), wanted):
		_try(h, SetPcAddressCommand.new("pc2", wanted["ip"], wanted["mask"], wanted["gateway"], ""))


# --- half finished ---

## The small switch stands on the bench too, with a cable to the big one.
func _with_small_switch() -> GameHost:
	if not _played.has("small"):
		var h: GameHost = boxes()
		buy(h, "s8")
		cable(h, "switch8/8", "switch/22")
		_played["small"] = JSON.stringify(h.to_save())
	var out: GameHost = host()
	check(out.load_save(JSON.parse_string(_played["small"]) as Dictionary), "the save with the small switch loads")
	return out


func _start_somewhere(h: GameHost) -> void:
	if bool(device(h, "switch8")["present"]):
		for id: String in ["server", "pc1", "pc2"]:
			if _chance(0.5):
				unplug(h, id + "/eth0")
				cable(h, id + "/eth0", "switch8/%d" % (1 + ["server", "pc1", "pc2"].find(id)))
	elif _chance(0.1):
		unplug(h, "server/eth0")
		if _chance(0.5):
			cable(h, "server/eth0", "router5/lan2")
	if _chance(0.15):
		# Narrow masks: they meet at the router, in one and the same network.
		pc_dns(h, "pc1", "192.168.1.100", "192.168.1.1", "198.51.100.53")
		for customer: String in ["micke", "gittan", "zeb"]:
			_try_moved(h, customer, HOME[customer], "192.168.1.1", 0, "255.255.255.192")
	var vlans: Array = [10, 20, 30].filter(func(_id: int) -> bool: return _chance(0.6))
	for id: int in vlans:
		vlan(h, id, "" if _chance(0.5) else "Room %d" % id)
	var tagged: Array = []
	for id: int in vlans:
		var name: String = "" if _chance(0.5) else "Net %d" % id
		var ip: String = "%s.%d.%d" % [_one(["10.0", "192.168", "172.16"]), id + 1, _one([1, 1, 62])]
		var small: String = _one([M, M, "255.255.255.192"])
		if _chance(0.4):
			if _try(h, SetRouterNetCommand.new("router5", 0, net_of(ip, "lan1", id, name, small))):
				tagged.append(id)
		elif _chance(0.6) and device(h, "router5")["nets"].filter(func(net: Dictionary) -> bool: return int(net["id"]) > 1 and int(net["tag"]) == 0).size() < 1:
			_try(h, SetRouterNetCommand.new("router5", 0, net_of(ip, "lan3", 0, name, small)))
			if _chance(0.6):
				if _chance(0.7):
					access(h, "20", id)
				cable(h, "router5/lan3", "switch/20")
	var up: String = str(device(h, "router5")["ports"]["lan1"]["peer"]).get_slice("/", 1)
	if not tagged.is_empty() and _chance(0.7):
		trunk(h, up, 1, tagged.filter(func(_id: int) -> bool: return _chance(0.8)))
	match _rng.randi_range(0, 3):
		0:
			if _chance(0.6):
				# A tag nobody asked for, on a port that is an ordinary one.
				_try_moved(h, "zeb", HOME["zeb"], "192.168.1.1", _one([10, 77]), M)
			if not vlans.is_empty():
				access(h, "5", _one(vlans))
		1, 2:
			trunk(h, "5", 1, vlans.filter(func(_id: int) -> bool: return _chance(0.8)))
			for customer: String in ["micke", "gittan", "zeb"]:
				if not tagged.is_empty() and _chance(0.5):
					_move_one(h, customer, _one(tagged))
	if not vlans.is_empty() and _chance(0.35):
		var id: int = _one(vlans)
		for pc_id: String in ["pc1", "pc2"]:
			if _chance(0.8) and str(device(h, pc_id)["ports"]["eth0"]["peer"]).begins_with("switch/"):
				access(h, str(device(h, pc_id)["ports"]["eth0"]["peer"]).get_slice("/", 1), id)
	if _chance(0.15):
		unplug(h, _one(["pc1/eth0", "pc2/eth0"]))
	if _chance(0.15) and str(device(h, "router5")["ports"]["lan1"]["peer"]) != "":
		unplug(h, "router5/lan1")
	for net: Dictionary in device(h, "router5")["nets"]:
		if int(net["id"]) > 1 and _chance(0.3):
			reach(h, int(net["id"]), 1, false)


## One customer's machine with a tag, and as far as its owner came with the rest of it.
func _move_one(h: GameHost, customer: String, tag: int) -> void:
	for net: Dictionary in device(h, "router5")["nets"]:
		if int(net["tag"]) != tag:
			continue
		var ip: String = Ip.to_text(Ip.network_of(Ip.parse(net["ip"]), Ip.parse(net["mask"])) + 30 + ORDER.find(customer))
		var old: String = HOME[customer]
		if _chance(0.2):
			_try_moved(h, customer, old, "192.168.1.1", tag, M)
			return
		if _try_moved(h, customer, ip, net["ip"], tag, net["mask"]) and _chance(0.8):
			for rule_now: Dictionary in device(h, "router5")["rules"]:
				if str(rule_now["to_ip"]) == old:
					var changed: Dictionary = rule_now.duplicate()
					changed["to_ip"] = ip
					does(h, ChangeRuleCommand.new("router5", int(rule_now["id"]), changed))


## The Server window only opens for a PC that can reach the server.
func _try_moved(h: GameHost, customer: String, ip: String, gateway: String, tag: int, mask: String) -> bool:
	for made: Dictionary in device(h, "server")["machines"]:
		if str(made["customer"]) == customer:
			return _try(h, SetMachineCommand.new(made["id"], int(made["memory"]), int(made["disk"]), ip, mask, gateway, "", tag))
	return false


# --- and then by the book ---

func _set_port(h: GameHost, port: String, link: Dictionary) -> void:
	does(h, SetPortVlanCommand.new("switch", port, link["mode"], int(link["vlan"]), link["allowed"]))


func _mask_of(values: Dictionary) -> String:
	return Ip.to_text(Ip.mask_from_prefix(str(values["net_range"]).get_slice("/", 1).to_int()))


func _follow(h: GameHost, step: String, values: Dictionary, link: Dictionary) -> void:
	match step:
		"net_vlan":
			vlan(h, str(values["new_vlan"]).to_int(), "Servers")
		"net_router":
			_made += 1
			net(h, values["new_ip"], "lan" + str(values["free_lan"]), 0, "" if _made % 2 == 0 else "Made %d" % _made)
		"net_cable":
			_set_port(h, values["free_port"], link)
			cable(h, "router5/lan" + str(values["net_port"]), "switch/" + str(values["free_port"]))
		"net_link":
			_set_port(h, values["link_port"], link)
		"net_server":
			if str(values["server_port"]) == "":
				if str(device(h, "server")["ports"]["eth0"]["peer"]) != "":
					unplug(h, "server/eth0")
				cable(h, "server/eth0", "switch/" + str(values["free_port"]))
			access(h, str(device(h, "server")["ports"]["eth0"]["peer"]).get_slice("/", 1), str(values["vlan"]).to_int())
			if str(values["link_port"]) != "":
				access(h, values["link_port"], str(values["vlan"]).to_int())
		"net_back":
			cable(h, "router5/lan" + str(values["free_lan"]), "switch/" + str(values["back_port"]))
		"net_untag":
			for made: Dictionary in device(h, "server")["machines"]:
				if str(made["name"]) == str(values["machine"]):
					does(h, SetMachineCommand.new(made["id"], int(made["memory"]), int(made["disk"]), made["ip"], made["mask"], made["gateway"], "", 0))
		"net_tag":
			if str(values["link_port"]) == "":
				if str(device(h, "server")["ports"]["eth0"]["peer"]) != "":
					unplug(h, "server/eth0")
				cable(h, "server/eth0", "switch/" + str(values["free_port"]))
			_set_port(h, values["link_port"] if str(values["link_port"]) != "" else values["free_port"], link)
			for made: Dictionary in device(h, "server")["machines"]:
				if str(made["name"]) == str(values["machine"]):
					does(h, SetMachineCommand.new(made["id"], int(made["memory"]), int(made["disk"]), made["ip"], made["mask"], made["gateway"], "", str(values["tag"]).to_int()))
		"net_page":
			does(h, SetServerAddressCommand.new(values["suggest_ip"], _mask_of(values), values["net_ip"]))
		"net_address":
			for made: Dictionary in device(h, "server")["machines"]:
				if str(made["name"]) == str(values["machine"]):
					does(h, SetMachineCommand.new(made["id"], int(made["memory"]), int(made["disk"]), values["suggest_ip"], _mask_of(values), values["net_ip"], "", int(made["vlan"])))
		"net_rules":
			for made: Dictionary in device(h, "router5")["rules"]:
				if int(made["id"]) == int(values["rule_id"]):
					equal(str((device(h, "router5")["rules"] as Array).find(made) + 1), str(values["rule_no"]), "the note gives the rule the number it has in the list")
					var changed: Dictionary = made.duplicate()
					changed["to_ip"] = values["rule_should"]
					does(h, ChangeRuleCommand.new("router5", int(made["id"]), changed))
		"net_reach", "net_open":
			var ids: Dictionary = {}
			for net_now: Dictionary in device(h, "router5")["nets"]:
				ids[net_now["called"]] = int(net_now["id"])
			reach(h, ids[values["from_net"]], ids[values["to_net"]], step == "net_open")
		"net_own_pc":
			var id: String = "pc1" if str(values["idle_pc"]) == "PC-1" else "pc2"
			var held: String = str(device(h, id)["ports"]["eth0"]["peer"])
			if str(values["vlan"]) != "" and not held.begins_with("switch/"):
				if held != "":
					unplug(h, id + "/eth0")
				cable(h, id + "/eth0", "switch/" + str(values["free_port"]))
			if str(values["vlan"]) != "":
				access(h, str(device(h, id)["ports"]["eth0"]["peer"]).get_slice("/", 1), str(values["vlan"]).to_int())
			if id == "pc1":
				pc_dns(h, id, values["suggest_ip"], values["net_ip"], "198.51.100.53", _mask_of(values))
		_:
			check(false, "nobody can do that: " + step)


## Everything in curly brackets in his lines for this step has something to say.
func _nothing_is_empty(h: GameHost, step: String, label: String) -> void:
	var lines := FriendLines.new(h.get_state(), _friend, _isp, _letters)
	var values: Dictionary = lines.net_values()
	values.merge(lines.isp_values())
	var find := RegEx.create_from_string("\\{(\\w+)\\}")
	for key: String in _friend["online"][step]:
		for found: RegExMatch in find.search_all(str(_friend["online"][step][key])):
			var name: String = found.get_string(1)
			check(str(values.get(name, "")) != "", "%s: %s has nothing for {%s}" % [label, step, name])
	for block: String in lines.note(step):
		check(not block.contains("{") and not block.contains("  \n") and not block.ends_with(" "), "%s: a gap on the note for %s: %s" % [label, step, block])


## What a failure needs to be understood: the ports that matter and who is where.
func _picture(state: Dictionary) -> String:
	var out: PackedStringArray = PackedStringArray()
	for id: String in ["pc1", "pc2", "server"]:
		var port: Dictionary = state["devices"][id]["ports"]["eth0"]
		out.append("%s %s/%s on %s" % [id, port["ip"], port["mask"], port["peer"]])
	for made: Dictionary in state["devices"]["server"]["machines"]:
		out.append("%s %s tag %d" % [made["name"], made["ip"], int(made["vlan"])])
	for port_name: String in state["devices"]["switch"]["ports"]:
		var port: Dictionary = state["devices"]["switch"]["ports"][port_name]
		if str(port["peer"]) != "":
			out.append("port %s %s %d %s to %s" % [port_name, port["mode"], int(port["vlan"]), port["allowed"], port["peer"]])
	for net_now: Dictionary in state["devices"]["router5"]["nets"]:
		out.append("net %d %s on %s tag %d near %s" % [int(net_now["id"]), net_now["ip"], net_now["port"], int(net_now["tag"]), net_now["near"]])
	return "; ".join(out)


## What is lit up in the room for this step is there. The save was made without the first
## lessons, so those are ticked off here.
func _points_somewhere(state: Dictionary, step: String, label: String) -> void:
	state["jobs"] = [true, true, true]
	state["firm"]["online"] = [true, true, true, true]
	state["firm"]["seen"]["mail_reply_1"] = true
	equal(Guide.step(state), step, label + ": the same step in the whole story")
	var target: Dictionary = Guide.targets(state)
	check(str(target.get("kind", "none")) != "none", "%s: %s points at nothing" % [label, step])
	if str(target.get("kind", "")) == "cable":
		check(not (target["from"] as Array).is_empty() and not (target["to"] as Array).is_empty(), "%s: %s has two ends" % [label, step])


func _those_in(h: GameHost) -> Array:
	return ["micke", "gittan", "zeb"].filter(func(customer: String) -> bool: return h._sim.stopped_at_door(customer).is_empty())


func test_his_advice_leads_to_the_end_from_anywhere() -> void:
	_rng.seed = 41
	var met: Dictionary = {}
	for setup: int in SETUPS:
		var h: GameHost = boxes() if setup % 5 > 0 else _with_small_switch()
		_start_somewhere(h)
		var been: Dictionary = {}
		var path: Array[String] = []
		var were_in: Array = _those_in(h)
		for turn: int in TURNS:
			_jocke(h)
			if str(firm(h)["net"]["state"]) == "done":
				break
			var state: Dictionary = h.get_state()
			var step: String = Guide._apart_step(state)
			var label: String = "setup %d after %s" % [setup, str(path.slice(-7))]
			path.append(step)
			met[step] = int(met.get(step, 0)) + 1
			_nothing_is_empty(h, step, label)
			_points_somewhere(state, step, label)
			var values: Dictionary = Guide.net_values(state)
			if step == "net_router":
				check(str(values["free_lan"]) != "", "%s: a LAN port is named. %s" % [label, _picture(state)])
			_follow(h, step, values, ApartPlan.of(state)["link"])
			if not failures.is_empty():
				failures.append(label + " " + step + " " + _picture(state))
				return
			var in_now: Array = _those_in(h)
			for customer: String in were_in:
				if step != "net_server" and not (step == "net_tag" and customer == str(values["customer"])):
					check(in_now.has(customer), "%s: %s cut %s off" % [label, step, customer])
			were_in = in_now
			var now: String = JSON.stringify(h.get_state()["devices"])
			check(not been.has(now), "%s: %s led nowhere new. %s" % [label, step, _picture(state)])
			been[now] = true
			if not failures.is_empty():
				return
		equal([firm(h)["net"]["state"], firm(h)["net"]["cut_off"]], ["done", []], "setup %d ended, by way of %s" % [setup, str(path)])
		if not failures.is_empty():
			return
	for step: String in ["net_vlan", "net_router", "net_cable", "net_link", "net_server", "net_tag", "net_untag", "net_back", "net_page", "net_address", "net_rules", "net_reach", "net_own_pc"]:
		check(int(met.get(step, 0)) >= 1, "%s came up: %s" % [step, str(met)])
