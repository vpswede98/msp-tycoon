class_name CliLabTree
extends RefCounted
## What a switch on a sheet in network mode prints about spanning tree and about ports that count as one, and how lines about a group change which ports
## are in it. A group is {port: {"group", "active"}} for all of them, as LabBundle.put() takes it.

const NUMBERS: Dictionary = {"tree_primary": LabTree.BE_FIRST, "tree_secondary": LabTree.SECONDARY, "no_tree_first": LabTree.ORDINARY}
const ROLES: Dictionary = {"root": "Root", "desg": "Desg", "altn": "Altn", "back": "Back"}
const FLAGS: Dictionary = {LabBundle.IN: "P", LabBundle.ALONE: "I", LabBundle.APART: "s", LabBundle.DARK: "D"}


# ---------------------------------------------------------------------------
# Groups

## The numbers of the groups there are.
static func numbers(bundles: Dictionary) -> Array[int]:
	var out: Array[int] = []
	for port: String in bundles:
		if not out.has(int(bundles[port]["group"])):
			out.append(int(bundles[port]["group"]))
	out.sort()
	return out


static func members(bundles: Dictionary, group: int) -> Array[String]:
	var out: Array[String] = []
	for port: String in bundles:
		if int(bundles[port]["group"]) == group:
			out.append(port)
	return out


## All groups with these ports in this one, or with 0 in none.
static func changed(bundles: Dictionary, ports: Array[String], group: int, active: bool) -> Dictionary:
	var out: Dictionary = bundles.duplicate(true)
	for port: String in ports:
		out.erase(port)
		if group > 0:
			out[port] = {"group": group, "active": active}
	return out


## The line in the settings of a port that is in a group.
static func in_group(set_to: Dictionary, port: String) -> Array[String]:
	var its: Dictionary = (set_to.get("bundles", {}) as Dictionary).get(port, {})
	var out: Array[String] = []
	if not its.is_empty():
		out.append(" channel-group %d mode %s" % [its["group"], "active" if bool(its["active"]) else "passive"])
	return out


## The settings of a group are those of its lowest port, which the others are to have as well.
static func group_config(words: CliLabWords, set_to: Dictionary, group: int) -> Array[String]:
	var out: Array[String] = ["interface " + words.called({"kind": "group", "number": group, "sub": 0})]
	var ports: Array[String] = members(set_to.get("bundles", {}), group)
	if not ports.is_empty():
		out.append_array(CliShow.port_config(words, set_to, ports[0]).slice(1))
	return out


static func summary(words: CliLabWords, box: Dictionary) -> Array[String]:
	var grouped: Dictionary = box["grouped"]
	if grouped.is_empty():
		return [words.say("groups_none")]
	var out: Array[String] = []
	out.assign(words.say("group_flags").split("\n"))
	var bundles: Dictionary = box["bundles"]
	out.append_array(["", words.say("group_count", {"count": numbers(bundles).size()}), "", "Group  Port-channel  Protocol    Ports", "------+-------------+-----------+-----------------------------------------------"])
	var after: Array[String] = []
	for group: int in numbers(bundles):
		var ports: Array[String] = members(bundles, group)
		var leads: Dictionary = {}
		var cells := PackedStringArray()
		for port: String in ports:
			cells.append((words.short_port(port) + "(%s)" % FLAGS[grouped[port]["how"]]).rpad(12))
			if grouped[port]["lead"] != "":
				leads[grouped[port]["lead"]] = true
		var name: String = "%s%d(S%s)" % [CliLabWords.GROUP_SHORT, group, "D" if leads.is_empty() else "U"]
		for at: int in range(0, cells.size(), 4):
			var start: String = str(group).rpad(7) + name.rpad(16) + "LACP".rpad(10) if at == 0 else " ".repeat(33)
			out.append((start + "".join(cells.slice(at, at + 4))).strip_edges(false))
		if leads.size() > 1:
			after.append_array(CliHelp.fold(words.say("group_split", {"group": group})))
	return out + after


# ---------------------------------------------------------------------------
# Spanning tree

## One VLAN: who is the root, what this switch has as its own number, and each port with a light that carries the VLAN. Ports that count as one are one line.
static func shown(words: CliLabWords, box: Dictionary, set_to: Dictionary, lit: Array[String], vlan: int) -> Array[String]:
	if not CliShow.known(set_to).has(vlan):
		return [words.say("tree_no_vlan", {"vlan": vlan})]
	var its: Dictionary = box["tree"][vlan]
	if not bool(its["on"]):
		return CliHelp.fold(words.say("tree_off", {"vlan": vlan}))
	var rows: Array[String] = []
	var after: Array[String] = []
	var has_gap: bool = int(its["cost"]) == LabTree.NO_NUMBER
	for port: String in lit:
		var how: Dictionary = set_to["ports"][port]
		var group: Dictionary = (box["grouped"] as Dictionary).get(port, {})
		if how.has("shut") or int(how["vlan"]) == 0 or not (CliShow.carried(how).has(vlan) if bool(how["trunk"]) else int(how["vlan"]) == vlan):
			continue
		if group.get("how", "") == LabBundle.APART or (group.get("how", "") == LabBundle.IN and group["lead"] != port):
			continue
		var role: String = ((its["ports"] as Dictionary).get(port, {"role": "desg"}) as Dictionary)["role"]
		var waits: bool = role in ["altn", "back"]
		rows.append(_port(words, box, port).rpad(20) + str(ROLES[role]).rpad(5) + ("BLK" if waits else "FWD").rpad(4) + _cost(int(box["port_costs"][port])).rpad(10) + "P2p")
		has_gap = has_gap or int(box["port_costs"][port]) == LabTree.NO_NUMBER
		if waits:
			for one: Dictionary in (box["ports"][port] as Dictionary).get("held", []):
				if int(one["vlan"]) == vlan:
					after.append_array(CliHelp.fold(words.say("tree_waits", {"port": _port(words, box, port), "since": _port(words, box, str(one["since"]))})))
	if rows.is_empty():
		return CliHelp.fold(words.say("tree_no_ports", {"vlan": vlan}))
	var out: Array[String] = ["VLAN%04d" % vlan, "  Spanning tree enabled protocol ieee", "  Root ID    Priority    %d" % (int(its["root_first"]) + int(its["root_vlan"]))]
	if bool(its["is_root"]):
		out.append("             This bridge is the root")
	else:
		out.append_array(["             Cost        %s" % _cost(int(its["cost"])), "             Port        %s" % _port(words, box, str(its["way"]))])
	out.append_array(["  Bridge ID  Priority    %d  (priority %d sys-id-ext %d)" % [int(its["first"]) + vlan, its["first"], vlan], "", "Interface".rpad(20) + "Role Sts Cost      Type",
			"-".repeat(19) + " ---- --- --------- ----"])
	if not bool(its["is_root"]):
		after.push_front(words.say("tree_root", {"root": its["root"]}))
	if its["unsure"] != "":
		after = CliHelp.fold(words.say("tree_unsure" if its["unsure"] == LabTree.BETWEEN else "tree_unsure_cost"))
	if has_gap and its["unsure"] != LabTree.COST:
		after.append_array(CliHelp.fold(words.say("tree_no_cost")))
	if not after.is_empty():
		after.push_front("")
	return out + rows + after


static func _cost(number: int) -> String:
	return str(number) if number != LabTree.NO_NUMBER else "-"


## "Gi0/1", or "Po1" for one that stands for its group.
static func _port(words: CliLabWords, box: Dictionary, port: String) -> String:
	var its: Dictionary = (box["grouped"] as Dictionary).get(port, {})
	return CliLabWords.GROUP_SHORT + str(its["group"]) if its.get("how", "") == LabBundle.IN else words.short_port(port)
