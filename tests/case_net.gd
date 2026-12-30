extends "res://tests/case_firm.gd"
## Base for the tests of VLANs and networks: the room with the new switch and router in it,
## and short ways to set them up by commands.

const M := "255.255.255.0"
const SERVER := "192.168.1.5"


## Every setup starts from the evening the boxes went in. It is played once.
func boxes() -> GameHost:
	if not _played.has("boxes"):
		var h: GameHost = at("zeb")
		new_boxes(h)
		_played["boxes"] = JSON.stringify(h.to_save())
	var out: GameHost = host()
	check(out.load_save(JSON.parse_string(_played["boxes"]) as Dictionary), "the save with the boxes in loads")
	return out


func vlan(h: GameHost, id: int, name: String = "") -> void:
	does(h, SetVlanCommand.new("switch", id, name))


func access(h: GameHost, port: String, id: int) -> void:
	does(h, SetPortVlanCommand.new("switch", port, "access", id))


func trunk(h: GameHost, port: String, native: int, allowed: Array) -> void:
	does(h, SetPortVlanCommand.new("switch", port, "trunk", native, allowed))


func net(h: GameHost, ip: String, port: String, tag: int = 0, name: String = "", mask: String = M) -> int:
	return int(does(h, SetRouterNetCommand.new("router5", 0, net_of(ip, port, tag, name, mask))).get("net_id", 0))


func reach(h: GameHost, from: int, to: int, on: bool) -> Dictionary:
	return does(h, SetReachCommand.new("router5", from, to, on))


## Change a machine: its address, gateway and tag.
func moved(h: GameHost, customer: String, ip: String, gateway: String, tag: int = 0, mask: String = M) -> Dictionary:
	for made: Dictionary in device(h, "server")["machines"]:
		if str(made["customer"]) == customer:
			return does(h, SetMachineCommand.new(str(made["id"]), int(made["memory"]), int(made["disk"]), ip, mask, gateway, "", tag))
	return {}


## A ping that stops: its code, words that are filled in and hold each of `says`.
func stops(h: GameHost, from: String, to: String, code: String, says: Array, label: String) -> Dictionary:
	var result: Dictionary = ping(h, from, to)
	equal(result["code"], code, label)
	texts_filled(result, label)
	check(str(result["check"]) != "", label + ": says what to do")
	var all: String = "%s %s %s" % [result["title"], result["text"], result["plain"]]
	for part: String in says:
		check(all.contains(part), "%s: names %s in: %s" % [label, part, all])
	check(not all.contains("  "), label + ": no gap in the text")
	return result
