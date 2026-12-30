class_name FirewallRule
extends RefCounted
## One line in the router's firewall list: who may come in, on which port, and which machine
## they are sent to. The list is read from the top and the first rule that fits decides.
##
## A rule is {"id", "action": "allow" or "block", "from": "any" or an address, "outside": 1 or 2,
## "proto": "tcp", "udp" or "any", "port": 0 for all, "to_ip", "to_port": 0 for the same}.
## `outside` is which of our public addresses it came in at. A block rule leads nowhere.

const ALLOW := "allow"
const BLOCK := "block"
const ANY := "any"
const ACTIONS: PackedStringArray = ["allow", "block"]
## What makes two rules the same line.
const PARTS: PackedStringArray = ["action", "from", "outside", "proto", "port", "to_ip", "to_port"]


## A rule as it is kept: every part there, addresses without leading zeros, nothing that
## says the same thing in two ways. What cannot be read is left as it is, or as -1 for a
## number, for the check to refuse.
static func tidy(raw: Dictionary) -> Dictionary:
	var rule: Dictionary = {
		"action": str(raw.get("action", ALLOW)).strip_edges(), "from": _address(raw.get("from", ANY)),
		"outside": whole(raw.get("outside", 1)), "proto": str(raw.get("proto", "tcp")).strip_edges(), "port": whole(raw.get("port", -1)),
		"to_ip": _address(raw.get("to_ip", "")), "to_port": whole(raw.get("to_port", 0)),
	}
	if str(rule["action"]) == BLOCK:
		rule["to_ip"] = ""
		rule["to_port"] = 0
	elif int(rule["to_port"]) == int(rule["port"]):
		rule["to_port"] = 0
	return rule


static func same(a: Dictionary, b: Dictionary) -> bool:
	for part: String in PARTS:
		if a[part] != b[part]:
			return false
	return true


## True when everything that fits `inner` fits `outer` too.
static func covers(outer: Dictionary, inner: Dictionary) -> bool:
	return int(outer["outside"]) == int(inner["outside"]) and str(outer["proto"]) in [ANY, str(inner["proto"])] \
			and int(outer["port"]) in [0, int(inner["port"])] and str(outer["from"]) in [ANY, str(inner["from"])]


## What in a rule does not fit a connection, of "from", "outside", "proto" and "port". Empty
## when it fits.
static func misses(rule: Dictionary, from: String, outside: int, proto: String, port: int) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	if not str(rule["from"]) in [ANY, from]:
		out.append("from")
	if int(rule["outside"]) != outside:
		out.append("outside")
	if not str(rule["proto"]) in [ANY, proto]:
		out.append("proto")
	if not int(rule["port"]) in [0, port]:
		out.append("port")
	return out


## The rule that decides about a connection, or {} when none fits.
static func deciding(rules: Array, from: String, outside: int, proto: String, port: int) -> Dictionary:
	for raw: Variant in rules:
		if misses(raw as Dictionary, from, outside, proto, port).is_empty():
			return raw as Dictionary
	return {}


## The rule above this place in the list that decides everything this one could, or {}.
static func hidden_by(rules: Array, place: int) -> Dictionary:
	for above: int in place:
		if covers(rules[above] as Dictionary, rules[place] as Dictionary):
			return rules[above] as Dictionary
	return {}


## The port on the machine inside that a connection to `port` ends at.
static func inside_port(rule: Dictionary, port: int) -> int:
	return int(rule["to_port"]) if int(rule["to_port"]) != 0 else port


static func whole(value: Variant) -> int:
	if value is int or value is float:
		return int(value) if float(value) == floorf(float(value)) and absf(float(value)) < 1e9 else -1
	return str(value).to_int() if str(value).is_valid_int() and str(value).length() < 10 else -1


static func _address(value: Variant) -> String:
	var text: String = str(value).strip_edges()
	var parsed: int = Ip.parse(text)
	return Ip.to_text(parsed) if parsed >= 0 else text
