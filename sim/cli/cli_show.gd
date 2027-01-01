class_name CliShow
extends RefCounted
## What the show lines print. Everything is made from how the box is set at that moment, and nothing is remembered.

const PORTS_IN_A_ROW := 4
const VLAN_ROW := "%s %s %s %s"
const TRUNK_ROW := "%s%s%s%s%s"


## How a switch is set, from its entry in the state or from what was saved on it:
## {"called", "vlans": [{"id", "name"}], "ports": {name: {"trunk", "vlan", "allowed"}}, "stp_off": the VLANs without spanning tree}, and only when there
## is any, "shut": true for a port and "secret", its password as in SecretWord.
static func settings(raw: Dictionary) -> Dictionary:
	var ports: Dictionary = {}
	for port: String in raw.get("ports", {}) as Dictionary:
		var set_to: Dictionary = raw["ports"][port] as Dictionary
		var allowed: Array[int] = []
		for id: Variant in set_to.get("allowed", []) as Array:
			allowed.append(int(id))
		ports[port] = {"trunk": bool(set_to.get("trunk", str(set_to.get("mode", "")) == "trunk")), "vlan": int(set_to.get("vlan", 1)), "allowed": allowed}
		if bool(set_to.get("shut", false)):
			ports[port]["shut"] = true
	var off: Array[int] = []
	for id: Variant in raw.get("stp_off", []) as Array:
		off.append(int(id))
	var out: Dictionary = {"called": str(raw.get("called", "")), "vlans": raw.get("vlans", []), "ports": ports, "stp_off": off}
	if str(raw.get("secret", "")) != "":
		out["secret"] = str(raw["secret"])
	for key: String in ["tree_first", "bundles"]:  # only on a sheet in network mode
		if raw.has(key):
			out[key] = raw[key]
	return out


## The numbers of the VLANs it has.
static func known(set_to: Dictionary) -> Array[int]:
	var out: Array[int] = []
	for vlan: Dictionary in set_to["vlans"]:
		out.append(int(vlan["id"]))
	return out


## Every VLAN a trunk carries, with and without a tag.
static func carried(port: Dictionary) -> Array[int]:
	var all: Array[int] = [int(port["vlan"])]
	for id: int in port["allowed"]:
		if not all.has(id):
			all.append(id)
	all.sort()
	return all


## [1, 10, 20, 21, 22] as "1,10,20-22".
static func numbers(ids: Array[int]) -> String:
	var out := PackedStringArray()
	var at: int = 0
	while at < ids.size():
		var last: int = at
		while last + 1 < ids.size() and ids[last + 1] == ids[last] + 1:
			last += 1
		out.append(str(ids[at]) if last == at else "%d-%d" % [ids[at], ids[last]])
		at = last + 1
	return ",".join(out)


## The settings as the lines that make them. Typed one by one into a box as it came from the factory, they set it the same way, but for one thing: a
## port that is in a VLAN the box does not have gets that VLAN made, like whenever such a line is typed.
static func config(words: CliWords, set_to: Dictionary, name: String) -> Array[String]:
	var out: Array[String] = ["!", "hostname " + name, "!"]
	if set_to.has("secret"):
		out.append_array(["enable secret 5 " + str(set_to["secret"]), "!"])
	for id: int in set_to["stp_off"]:
		out.append("no spanning-tree vlan %d" % id)
	if out[-1] != "!":
		out.append("!")
	for vlan: Dictionary in set_to["vlans"]:
		var called: String = str(vlan["name"])
		# VLAN 1 is always there, and has the name it has.
		if int(vlan["id"]) == 1:
			continue
		out.append("vlan %d" % int(vlan["id"]))
		if not called.is_empty():
			out.append(" name " + called)
		out.append("!")
	for port: String in set_to["ports"]:
		out.append_array(port_config(words, set_to, port))
		out.append("!")
	out.append("end")
	return out


## The mode stands first, since what comes after it depends on it.
static func port_config(words: CliWords, set_to: Dictionary, port: String) -> Array[String]:
	var how: Dictionary = set_to["ports"][port] as Dictionary
	var out: Array[String] = ["interface " + words.port_name(port)]
	if bool(how["trunk"]):
		out.append(" switchport mode trunk")
		if int(how["vlan"]) != 1:
			out.append(" switchport trunk native vlan %d" % int(how["vlan"]))
		out.append(" switchport trunk allowed vlan " + numbers(carried(how)))
	elif int(how["vlan"]) != 1:
		out.append(" switchport mode access")
		out.append(" switchport access vlan %d" % int(how["vlan"]))
	if how.has("shut"):
		out.append(" shutdown")
	return out


## What stands above the settings in use.
static func with_head(words: CliWords, lines: Array[String]) -> Array[String]:
	var bytes: int = "\n".join(lines).to_utf8_buffer().size()
	var out: Array[String] = [words.say("building"), "", words.say("size", {"bytes": bytes})]
	out.append_array(lines)
	return out


## One line for each VLAN, with the ports that are in it. A trunk is in none of them.
static func vlans(words: CliWords, set_to: Dictionary) -> Array[String]:
	var out: Array[String] = [
		VLAN_ROW % ["VLAN", "Name".rpad(32), "Status".rpad(9), "Ports"],
		VLAN_ROW % ["-".repeat(4), "-".repeat(32), "-".repeat(9), "-".repeat(31)],
	]
	for vlan: Dictionary in set_to["vlans"]:
		var id: int = int(vlan["id"])
		var name: String = str(vlan["name"])
		if name.is_empty():
			name = "default" if id == 1 else "VLAN%04d" % id
		var inside := PackedStringArray()
		for port: String in set_to["ports"]:
			if not bool(set_to["ports"][port]["trunk"]) and int(set_to["ports"][port]["vlan"]) == id:
				inside.append(words.short_port(port))
		out.append((VLAN_ROW % [str(id).rpad(4), name.rpad(32), "active".rpad(9), ", ".join(inside.slice(0, PORTS_IN_A_ROW))]).rstrip(" "))
		for at: int in range(PORTS_IN_A_ROW, inside.size(), PORTS_IN_A_ROW):
			out.append(" ".repeat(48) + ", ".join(inside.slice(at, at + PORTS_IN_A_ROW)))
	return out


## The trunks that have somebody at the other end. Those that have nobody, or are shut down, are named below, so that nobody looks for them in vain.
static func trunks(words: CliWords, set_to: Dictionary, lit: Array[String]) -> Array[String]:
	var up: Array[String] = []
	var dark := PackedStringArray()
	var shut := PackedStringArray()
	for port: String in set_to["ports"]:
		if bool(set_to["ports"][port]["trunk"]):
			if (set_to["ports"][port] as Dictionary).has("shut"):
				shut.append(words.short_port(port))
			elif lit.has(port):
				up.append(port)
			else:
				dark.append(words.short_port(port))
	var out: Array[String] = []
	if not up.is_empty():
		out.append(TRUNK_ROW % ["Port".rpad(12), "Mode".rpad(17), "Encapsulation".rpad(15), "Status".rpad(14), "Native vlan"])
		for port: String in up:
			out.append(TRUNK_ROW % [words.short_port(port).rpad(12), "on".rpad(17), "802.1q".rpad(15), "trunking".rpad(14), str(set_to["ports"][port]["vlan"])])
		# The first list is what somebody has typed, and the second those of them that the switch has.
		var there: Array[int] = known(set_to)
		for is_there: bool in [false, true]:
			out.append_array(["", "Port".rpad(12) + ("Vlans allowed and active in management domain" if is_there else "Vlans allowed on trunk")])
			for port: String in up:
				var ids: Array[int] = carried(set_to["ports"][port] as Dictionary).filter(func(id: int) -> bool: return not is_there or there.has(id))
				out.append(words.short_port(port).rpad(12) + (numbers(ids) if not ids.is_empty() else "none"))
	for left: Array in [["dark_trunks", dark], ["shut_trunks", shut]]:
		if (left[1] as PackedStringArray).is_empty():
			continue
		if not out.is_empty():
			out.append("")
		out.append_array(CliHelp.fold(words.say(str(left[0]), {"ports": ", ".join(left[1] as PackedStringArray)})))
	if out.is_empty():
		out.append(words.say("no_trunks"))
	return out


## Every port, whether somebody is at the other end, and its VLAN. One in a VLAN that the switch does not have is inactive.
static func ports(words: CliWords, set_to: Dictionary, lit: Array[String]) -> Array[String]:
	var out: Array[String] = ["Port".rpad(10) + "Status".rpad(13) + "Vlan"]
	var there: Array[int] = known(set_to)
	for port: String in set_to["ports"]:
		var how: Dictionary = set_to["ports"][port] as Dictionary
		var status: String = "connected" if lit.has(port) else "notconnect"
		if how.has("shut"):
			status = "disabled"
		elif not bool(how["trunk"]) and not there.has(int(how["vlan"])):
			status = "inactive"
		out.append(words.short_port(port).rpad(10) + status.rpad(13) + ("trunk" if bool(how["trunk"]) else str(how["vlan"])))
	return out


## The ports that somebody is at the other end of in one VLAN, and which of them are shut because another one leads to the same place.
## `ports` is what the state says of them.
static func tree(words: CliWords, set_to: Dictionary, ports: Dictionary, lit: Array[String], vlan: int) -> Array[String]:
	if not known(set_to).has(vlan):
		return [words.say("tree_no_vlan", {"vlan": vlan})]
	if (set_to["stp_off"] as Array).has(vlan):
		return CliHelp.fold(words.say("tree_off", {"vlan": vlan}))
	var out: Array[String] = []
	var waits: Array[String] = []
	for port: String in lit:
		var how: Dictionary = set_to["ports"][port] as Dictionary
		if how.has("shut") or not (carried(how).has(vlan) if bool(how["trunk"]) else int(how["vlan"]) == vlan):
			continue
		var held: Array = ((ports[port] as Dictionary).get("held", []) as Array).filter(func(entry: Dictionary) -> bool: return int(entry["vlan"]) == vlan)
		out.append(words.short_port(port).rpad(20) + ("FWD" if held.is_empty() else "BLK"))
		if not held.is_empty():
			waits.append_array(CliHelp.fold(words.say("tree_waits", {"port": words.short_port(port), "since": words.short_port(str(held[0]["since"]))})))
	if out.is_empty():
		return CliHelp.fold(words.say("tree_no_ports", {"vlan": vlan}))
	var head: Array[String] = ["VLAN%04d" % vlan, "", "Interface".rpad(20) + "Sts", "-".repeat(19) + " ---"]
	if not waits.is_empty():
		waits.push_front("")
	return head + out + waits


## Which model it is, and how long it has been on. `minutes` is below 0 when nobody knows.
static func version(words: CliWords, name: String, count: int, called: String, minutes: int) -> Array[String]:
	var out: Array[String] = [words.say("version", {"name": name, "count": count})]
	if minutes >= 0:
		out.append(words.say("up_for" if minutes > 0 else "up_now", {"called": called, "time": how_long(minutes)}))
	return out


## "2 days, 1 hour, 5 minutes", without what there is none of.
static func how_long(minutes: int) -> String:
	var out := PackedStringArray()
	var left: int = minutes
	for unit: Array in [["day", GameDate.DAY_MINUTES], ["hour", 60], ["minute", 1]]:
		var count: int = left / int(unit[1])
		left -= count * int(unit[1])
		if count > 0:
			out.append("%d %s%s" % [count, unit[0], "" if count == 1 else "s"])
	return ", ".join(out)
