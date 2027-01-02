class_name CliLabLists
extends RefCounted
## Access lists and address translation in the window that is typed in: what each line asks the host for, and how both are printed.

const NAMED: Dictionary = {"acl_std": false, "acl_ext": true, "no_acl_std": false, "no_acl_ext": true}


# ---------------------------------------------------------------------------
# Lines that change something

## What a line about access lists comes to: {"commands", "lines"}, or {"refused": what it says}. `list` is the one the window is in, `net_id` the network of
## the interface it is in.
static func change(words: CliLabWords, id: String, box: Dictionary, command: String, values: Dictionary, list: Dictionary, net_id: int) -> Dictionary:
	var its: Dictionary = box["lists"]
	match command:
		"acl_permit", "acl_deny":
			var name: String = values["<acl>"]
			return _add(words, id, its, name, int(name) > LabAcl.STANDARD_LAST, command.trim_prefix("acl_"), values["<rule>"], 0)
		"permit", "deny":
			return _add(words, id, its, list["name"], list["extended"], command, _rule(values), int(values.get("<seq>", 0)))
		"no_permit", "no_deny":
			return _take(words, id, its, list["name"], "%s %s" % [command.trim_prefix("no_"), _rule(values)["text"]])
		"no_seq":
			return _take(words, id, its, list["name"], str(values["<seq>"]))
		"no_acl", "no_acl_std", "no_acl_ext":
			var name: String = str(values.get("<acl>", values.get("<aclname>", "")))
			var there: Dictionary = LabAcl.find(its, name)
			if there.is_empty() or (NAMED.has(command) and there["extended"] != NAMED[command]):
				return {"refused": words.say("no_such_acl", {"list": name})}
			return _send(id, LabAcl.without_list(its, name))
		"group_in", "group_out":
			var name: String = values["<aclname>"]
			var out: Dictionary = _send(id, LabAcl.with_place(its, net_id, command.trim_prefix("group_"), name))
			if LabAcl.find(its, name).is_empty():
				out["lines"].append_array(CliHelp.fold(words.say("acl_unknown", {"list": name})))
			return out
		"no_group_in", "no_group_out":
			var side: String = command.trim_prefix("no_group_")
			if str((its["at"].get(str(net_id), {}) as Dictionary).get(side, "")) != str(values["<aclname>"]):
				return {"refused": words.say("not_there", {"list": values["<aclname>"]})}
			return _send(id, LabAcl.with_place(its, net_id, side, ""))
	return {}


static func _rule(values: Dictionary) -> Dictionary:
	return values["<ext>"] if values.has("<ext>") else values["<std>"]


static func _send(id: String, its: Dictionary) -> Dictionary:
	return {"commands": [CliLabOrders.lists(id, its)], "lines": [] as Array[String]}


static func _add(words: CliLabWords, id: String, its: Dictionary, name: String, extended: bool, does: String, rule: Dictionary, seq: int) -> Dictionary:
	var text: String = "%s %s" % [does, rule["text"]]
	if LabAcl.has_line(LabAcl.find(its, name), text):
		return {"commands": [], "lines": [words.say("acl_there")] as Array[String]}
	var out: Dictionary = _send(id, LabAcl.with_line(its, name, extended, text if seq == 0 else "%d %s" % [seq, text]))
	var mask: Array = LabAclWords.mask_in(rule["rule"])
	if not mask.is_empty():
		out["lines"].append_array(CliHelp.fold(words.say("acl_mask", {"mask": mask[0], "right": mask[1]})))
	return out


static func _take(words: CliLabWords, id: String, its: Dictionary, name: String, text: String) -> Dictionary:
	var left: Dictionary = LabAcl.without_line(its, name, text)
	return _send(id, left) if not left.is_empty() else {"refused": words.say("no_such_line", {"list": name})}


## The same for a line about address translation. `is_out` says whether the interface the window is in leads to the internet.
static func translate(words: CliLabWords, id: String, box: Dictionary, command: String, values: Dictionary, is_out: bool) -> Dictionary:
	var its: Dictionary = box["lists"]
	if values.has("<if>") and values["<if>"] != {"kind": "port", "number": 0, "sub": 0}:
		return {"refused": words.say("nat_side")}
	match command:
		"nat_list":
			var out: Dictionary = {"commands": [], "lines": [] as Array[String]}
			if str(its["nat"]) != str(values["<aclname>"]):
				out = _send(id, its.merged({"nat": values["<aclname>"]}, true))
			if not bool(box["nat"]):
				out["commands"].append(CliLabOrders.translation(id, true))
			return out
		"no_nat_list":
			if not bool(box["nat"]) or str(its["nat"]) != str(values["<aclname>"]):
				return {"refused": words.say("no_such_spared")}
			var gone: Dictionary = _send(id, its.merged({"nat": ""}, true))
			gone["commands"].append(CliLabOrders.translation(id, false))
			return gone
		"static_tcp", "static_udp", "no_static_tcp", "no_static_udp":
			return _let_in(words, id, box, command, values)
		"nat_inside", "nat_outside":
			return {"commands": [], "lines": [words.say("nat_is_so")] as Array[String]} if is_out == (command == "nat_outside") else {"refused": words.say("nat_stays")}
	return {"refused": words.say("nat_stays")}


static func _let_in(words: CliLabWords, id: String, box: Dictionary, command: String, values: Dictionary) -> Dictionary:
	var outside: int = 1
	if values.has("<outip>") and Ip.parse(values["<outip>"]) != Ip.parse(str(box["wan"]["ip"])):
		outside = 2
		if Ip.parse(values["<outip>"]) != Ip.parse(str(box["wan"]["extra_ip"])):
			return {"refused": words.say("nat_not_ours", {"ip": values["<outip>"]})}
	var rule: Dictionary = FirewallRule.tidy({"proto": command.right(3), "port": values["<outport>"], "to_ip": values["<ip>"], "to_port": values["<inport>"], "outside": outside})
	for there: Dictionary in box["rules"]:
		if FirewallRule.same(FirewallRule.tidy(there), rule):
			return {"commands": [CliLabOrders.let_no_more(id, int(there["id"]))] if command.begins_with("no_") else [], "lines": [] as Array[String]}
	if command.begins_with("no_"):
		return {"refused": words.say("no_such_spared")}
	return {"commands": [CliLabOrders.let_in(id, rule)], "lines": [] as Array[String]}


# ---------------------------------------------------------------------------
# The question mark inside a line of a list

## What can follow, or [] when the line is not in the middle of a rule.
static func help(words: CliLabWords, line: String, mode: String) -> Array[String]:
	var its: Dictionary = _within(words, line, mode)
	if its.is_empty():
		return []
	var typed: String = its["typed"]
	var next: PackedStringArray = its["next"]
	if typed != "":
		var hits: PackedStringArray = CliWords.beginning(_only_words(next), typed)
		if not hits.is_empty():
			return ["  ".join(hits)]
		next = PackedStringArray(Array(next).filter(func(one: String) -> bool: return one.begins_with("<") and one != LabAclWords.END and typed[0] >= "0" and typed[0] <= "9"))
	var rows: Array[PackedStringArray] = []
	for one: String in next:
		if one == LabAclWords.END:
			rows.append(PackedStringArray([words.say("enter_key"), words.say("enter")]))
		else:
			rows.append(PackedStringArray([str(words.data["rule_holes"].get(one, one)), str(words.data["rule_words"][one])]))
	return CliHelp._table(rows)


## The line with its last word written out, or "" when it is not in a rule, or can become several.
static func complete(words: CliLabWords, line: String, mode: String) -> String:
	var its: Dictionary = _within(words, line, mode)
	if its.is_empty() or its["typed"] == "":
		return ""
	var hits: PackedStringArray = CliWords.beginning(_only_words(its["next"]), its["typed"])
	return line.left(line.rfind(" ") + 1) + hits[0] + " " if hits.size() == 1 else ""


static func _only_words(next: PackedStringArray) -> PackedStringArray:
	return PackedStringArray(Array(next).filter(func(one: String) -> bool: return not one.begins_with("<")))


static func _within(words: CliLabWords, line: String, mode: String) -> Dictionary:
	var before: String = line.left(line.rfind(" ") + 1)
	var out: Dictionary = words.sort_out(before, mode)
	var from: int = words.rule_at
	var hole: String = words.rule_hole
	if from < 0 and str(out["wrong"]) == "":
		# Nothing of the rule is there yet.
		for one: String in words.next_parts(out, true):
			if CliLabWords.RULES.has(one):
				from = before.length()
				hole = one
	if from < 0:
		return {}
	var said: Dictionary = LabAclWords.read(before, from, words.looks_at_more(hole, before))
	return {"typed": line.substr(before.length()), "next": said["next"]} if int(said["wrong_at"]) < 0 else {}


# ---------------------------------------------------------------------------
# Printing

## "show access-lists". `name` is "" for all of them.
static func shown(words: CliLabWords, box: Dictionary, name: String) -> Array[String]:
	var out: Array[String] = []
	for list: Dictionary in box["lists"]["lists"]:
		if name != "" and list["name"] != name:
			continue
		out.append("%s IP access list %s" % ["Extended" if bool(list["extended"]) else "Standard", list["name"]])
		for line: String in list["lines"]:
			var parts: PackedStringArray = line.split(" ")
			out.append("    " + (line if bool(list["extended"]) or parts.size() < 4 else "%s %s %s, wildcard bits %s" % [parts[0], parts[1], parts[2], parts[3]]))
	if out.is_empty():
		out.append(words.say("no_lists") if name == "" else words.say("no_such_acl", {"list": name}))
	return out


## The lines that make the lists, in the settings.
static func config(box: Dictionary) -> Array[String]:
	var out: Array[String] = []
	for list: Dictionary in box["lists"]["lists"]:
		var name: String = list["name"]
		var lines: Array = list["lines"]
		var is_even: bool = true
		for at: int in lines.size():
			is_even = is_even and str(lines[at]).begins_with("%d " % ((at + 1) * LabAcl.STEP))
		if name.is_valid_int() and is_even:
			for line: String in lines:
				out.append("access-list %s %s" % [name, LabAcl.bare(line)])
			continue
		out.append("ip access-list %s %s" % ["extended" if bool(list["extended"]) else "standard", name])
		for line: String in lines:
			out.append(" " + (LabAcl.bare(line) if is_even else line))
		out.append("!")
	return out


## The lines about address translation, for a router with a port to the internet.
static func config_nat(words: CliLabWords, box: Dictionary) -> Array[String]:
	var out: Array[String] = []
	var port: String = words.called({"kind": "port", "number": 0, "sub": 0})
	if not bool(box["nat"]):
		out.append(words.say("none_translated"))
	elif str(box["lists"]["nat"]) == "":
		out.append(words.say("all_translated"))
	else:
		out.append("ip nat inside source list %s interface %s overload" % [box["lists"]["nat"], port])
	for raw: Dictionary in box["rules"]:
		var rule: Dictionary = FirewallRule.tidy(raw)
		if rule["action"] != FirewallRule.ALLOW or rule["from"] != FirewallRule.ANY or not rule["proto"] in ["tcp", "udp"] or int(rule["port"]) == 0:
			out.append_array(_commented(words.say("rule_untyped", {"rule": _in_words(rule)})))
			continue
		out.append("ip nat inside source static %s %s %d %s %d" % [rule["proto"], rule["to_ip"], FirewallRule.inside_port(rule, int(rule["port"])),
				"interface " + port if int(rule["outside"]) == 1 else str(box["wan"]["extra_ip"]), rule["port"]])
	return out


## Each line of it begins with "!", so that nothing of it is taken for a command.
static func _commented(text: String) -> Array[String]:
	var out: Array[String] = []
	for line: String in CliHelp.fold(text.trim_prefix("! "), CliHelp.WIDTH - 2):
		out.append("! " + line)
	return out


static func _in_words(rule: Dictionary) -> String:
	var port: String = "every port" if int(rule["port"]) == 0 else "port %d" % int(rule["port"])
	var from: String = "" if rule["from"] == FirewallRule.ANY else " from " + str(rule["from"])
	var proto: String = "" if rule["proto"] == "any" else str(rule["proto"]).to_upper() + ", "
	return "%s%s%s %s" % [proto, port, from, "blocked" if rule["action"] == FirewallRule.BLOCK else "to " + str(rule["to_ip"])]


## The lines about lists and translation in one interface. `net_id` is 0 for the port to the internet.
static func at_interface(box: Dictionary, net_id: int, has_outside: bool) -> Array[String]:
	var out: Array[String] = []
	var place: Dictionary = box["lists"]["at"].get(str(net_id), {})
	for side: String in LabAcl.SIDES:
		if place.has(side):
			out.append(" ip access-group %s %s" % [place[side], side])
	if has_outside and bool(box["nat"]):
		out.append(" ip nat outside" if net_id == 0 else " ip nat inside")
	return out
