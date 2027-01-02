class_name TraceWords
extends RefCounted
## The words of a ping, a connection or a question to a name server: what each hop says, what the
## result is called and what to do about it. The texts come from data/result_codes.json.
##
## A result begins as _blank_result() and is done when it has been through _finish(), which also
## ticks the jobs that a ping has proved.

## "VLAN 10 (Servers)", or only its number on a switch that nobody has the password to.
static func vlan_text(sim: NetworkSim, device: NetworkSim.SimDevice, vlan: int) -> String:
	for known: Dictionary in device.vlans:
		if int(known["id"]) == vlan and not str(known["name"]).is_empty() and not device.locked:
			return str(sim._net_texts.get("vlan", "")).format(known)
	return str(sim._net_texts.get("vlan_bare", "")).format({"id": vlan})


static func tag_text(sim: NetworkSim, tag: int) -> String:
	return str(sim._net_texts.get("tag" if tag > 0 else "no_tag", "")).format({"tag": tag})


static func _blank_connect(sim: NetworkSim, from_device: String, target_text: String, port: int, proto: String) -> Dictionary:
	var result: Dictionary = _blank_result(from_device, target_text)
	result["port"] = port
	result["proto"] = proto
	result["service"] = sim.hosting.service_name(proto, port)
	return result


static func _door_text(sim: NetworkSim, proto: String, port: int) -> String:
	var service: String = sim.hosting.service_name(proto, port)
	var text: String = "%s port %d" % [proto.to_upper(), port]
	return text if service.is_empty() else "%s (%s)" % [text, service]


static func _blank_result(from_device: String, target_text: String) -> Dictionary:
	return {
		"code": "OK", "from": from_device, "target": target_text, "title": "", "text": "", "check": "", "plain": "",
		"forward": [], "back": [], "fail_device": "", "fail_port": "",
		"cables_forward": [], "cables_back": [], "times_ms": [], "dup_devices": [],
		"name": "", "resolved": "", "internet": false, "cause": "",
	}


static func _start_values(sim: NetworkSim, from_device: String, target_text: String) -> Dictionary:
	var source: NetworkSim.SimDevice = sim._dev(from_device)
	var source_port: NetworkSim.SimPort = source.ports[sim.own_port(source)] as NetworkSim.SimPort
	return {
		"from": source.name, "target": target_text, "dest": target_text,
		"device": source.name, "port": source_port.label, "gateway": Ip.to_text(source.gateway),
		"address": "", "names": "", "place": Sites.called(sim, source.site), "reason": "", "isp": sim.firm.isp_name(), "inside": "", "outside": "", "router": "",
		"name": "", "dns": Ip.to_text(source.dns), "resolved": "", "next": "", "what": "ping",
	}


## Why a question got no answer: the place it stopped and what that place said. When no
## single hop failed, the words the failure has as a result code.
static func _stopped_reason(sim: NetworkSim, result: Dictionary, values: Dictionary, code: String, variant: String) -> String:
	for raw: Variant in (result["forward"] as Array) + (result["back"] as Array):
		var hop: Dictionary = raw as Dictionary
		if not bool(hop["ok"]):
			return DeviceNames.fill(str(sim._return_reasons.get("STOPPED_AT", "")), {"device": hop["name"], "hop": hop["what"]})
	return _code_text(sim, code, "text", values, variant)


static func _rewrite(hop: Dictionary, key: String, what: String, ok: bool) -> void:
	hop["key"] = key
	hop["what"] = what
	hop["ok"] = ok


static func _range_text(ip: int, mask: int) -> String:
	return Ip.range_text(ip, mask)


## The name of the last thing in the room that sent a packet on before the fibre box
## carried it out.
static func _sent_it_out(sim: NetworkSim, hops: Array) -> String:
	var last: String = ""
	for raw: Variant in hops:
		var hop: Dictionary = raw as Dictionary
		if sim.device_kind(str(hop["device"])) == "fibrebox":
			break
		if not sim.device_kind(str(hop["device"])) in ["switch", "panel"]:
			last = str(hop["name"])
	return last


static func _finish(sim: NetworkSim, result: Dictionary, code: String, fail_device: String, fail_port: String, values: Dictionary,
		variant: String, is_ping: bool) -> Dictionary:
	result["code"] = code
	if code == "VLAN_MISMATCH" and variant.begins_with(Wires.GONE):
		result["gone"] = true  # not two VLANs, but one that the switch does not have
	result["fail_device"] = fail_device
	result["fail_port"] = fail_port
	if code != "OK":
		values = Routes.with_its_place(sim, str(result["from"]), fail_device, (result["forward"] as Array) + (result["back"] as Array), values)
	for key: String in ["title", "text", "check", "plain"]:
		result[key] = _connect_text(sim, code, key, values, variant) if result.has("proto") else _code_text(sim, code, key, values, variant)
	if is_ping:
		sim.jobs.note_ping(sim, result)
		_note_online(sim, result)
		_note_server(sim, result)
	return result


## The server's job is done when it answers a ping from the player's PC.
static func _note_server(sim: NetworkSim, result: Dictionary) -> void:
	var forward: Array = result["forward"] as Array
	if str(result["from"]) == NetworkSim.SENDER and str(result["code"]) == "OK" and str((forward[forward.size() - 1] as Dictionary)["device"]) == NetworkSim.SERVER:
		sim.firm.customers.tick(Customers.JOB_SERVER, sim.firm.day)


## What a finished ping from the player's PC proves about getting online.
static func _note_online(sim: NetworkSim, result: Dictionary) -> void:
	if str(result["from"]) != NetworkSim.SENDER:
		return
	var code: String = str(result["code"])
	if code == "NO_NAT":
		sim.firm.note_seen("no_nat")
	elif code == "NO_DNS_SERVER":
		sim.firm.note_seen("no_dns")
	if code != "OK" or not bool(result["internet"]):
		return
	var translated: bool = false
	for hop: Variant in result["forward"] as Array:
		if str((hop as Dictionary)["key"]) == "nat_out":
			translated = true
	if translated:
		sim.firm.tick_online(Firm.JOB_INTERNET)
	if not str(result["name"]).is_empty():
		sim.firm.tick_online(Firm.JOB_NAME)


## A text for a result code. With a variant such as "far" the key "text_far" is used
## when the code has one.
static func _code_text(sim: NetworkSim, code: String, key: String, values: Dictionary, variant: String = "") -> String:
	var entry: Dictionary = sim._codes.get(code, {}) as Dictionary
	if not variant.is_empty() and entry.has(key + "_" + variant):
		return DeviceNames.fill(str(entry[key + "_" + variant]), values)
	return DeviceNames.fill(str(entry.get(key, "")), values)


## The same for a connection. Where a code has words of its own for one, those are used.
static func _connect_text(sim: NetworkSim, code: String, key: String, values: Dictionary, variant: String = "") -> String:
	var entry: Dictionary = sim._connect_texts.get(code, {}) as Dictionary
	for place: Dictionary in [entry, sim._codes.get(code, {})]:
		if not variant.is_empty() and place.has(key + "_" + variant):
			return DeviceNames.fill(str(place[key + "_" + variant]), values)
	if entry.has(key):
		return DeviceNames.fill(str(entry[key]), values)
	return _code_text(sim, code, key, values)


## One step of a path. "key" names the hop text, or the result code where it stopped.
static func _hop(device: NetworkSim.SimDevice, in_port: String, out_port: String, what: String, ok: bool, key: String) -> Dictionary:
	return {"device": device.id, "name": device.name, "in": in_port, "out": out_port, "what": what, "ok": ok, "key": key}


static func _name_list(sim: NetworkSim, device_ids: Array[String]) -> String:
	var names: PackedStringArray = PackedStringArray()
	for device_id: String in device_ids:
		names.append(DeviceNames.in_text(sim.device_name(device_id)))
	return " and ".join(names)


## A rule the way a person would read it out: "TCP port 22 from anyone". With two public
## addresses it says which one as well.
static func _rule_text(sim: NetworkSim, device: NetworkSim.SimDevice, rule: Dictionary) -> String:
	var proto: String = str(rule["proto"])
	var values: Dictionary = {
		"proto": str(sim._rule_texts.get("both", "")) if proto == NetworkSim.ANY else proto.to_upper(),
		"port": str(sim._rule_texts.get("all_ports", "")) if int(rule["port"]) == 0 else str(sim._rule_texts.get("one_port", "")).format({"port": rule["port"]}),
		"from": str(sim._rule_texts.get("anyone", "")) if str(rule["from"]) == NetworkSim.ANY else str(rule["from"]),
		"address": _outside_text(sim, device, int(rule["outside"])),
	}
	var key: String = "rule" if device.extra_ip < 0 and int(rule["outside"]) == 1 else "rule_at"
	return DeviceNames.fill(str(sim._rule_texts.get(key, "")), values)


static func _outside_text(sim: NetworkSim, device: NetworkSim.SimDevice, outside: int) -> String:
	var address: int = device.extra_ip if outside == 2 else (device.ports[NetworkSim.WAN] as NetworkSim.SimPort).ip
	return Ip.to_text(address) if address >= 0 else str(sim._rule_texts.get("address_%d" % outside, ""))


## How something was passed on. A switch with VLANs says which one it was in, once there is
## more to say than the first.
static func _passed_text(sim: NetworkSim, between: NetworkSim.SimDevice, passed: Dictionary, passed_values: Dictionary) -> String:
	var key: String = str(passed["kind"])
	if between.managed and key == "switch":
		passed_values["vlan"] = vlan_text(sim, between, int(passed["vlan"]))
		passed_values["tag"] = int(passed["tag"])
		if int(passed["tag"]) > 0:
			key = "switch_tag"
		elif int(passed["vlan"]) != 1:
			key = "switch_vlan"
	elif key.begins_with("air_"):
		passed_values["other"] = sim.device_name(AirLink.other(sim, between.id))
	elif key == "wall":
		passed_values["socket"] = str(passed["in"]).substr(1)
	elif key == "bridge" and (sim.is_wireless(between.id + "/" + str(passed["in"])) or sim.is_wireless(between.id + "/" + str(passed["out"]))):
		key = "bridge_air"
	return DeviceNames.fill(str(sim._hop_texts.get(key, "")), passed_values)
