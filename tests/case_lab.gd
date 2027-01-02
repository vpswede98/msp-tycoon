extends "res://tests/case.gd"
## Base for the tests of network mode: a sheet, and short ways to put things on it, join them and set them up by commands.

const M := "255.255.255.0"
const M30 := "255.255.255.252"


func lab() -> LabHost:
	return LabHost.new(1)


## Put one out. Its id comes back.
func put(h: LabHost, model: String, called: String = "") -> String:
	var many: int = h.sheet().ids().size()
	var id: String = str(does(h, LabAddCommand.new(model, 100 + 250 * (many % 11), 100 + 250 * (many / 11 % 7))).get("device", ""))
	if called != "":
		does(h, SetNameCommand.new(id, called))
	return id


func join(h: LabHost, a: String, b: String) -> void:
	does(h, ConnectCableCommand.new(a, b))


## A computer with an address of its own.
func at(h: LabHost, ip: String, gateway: String = "", mask: String = M, dns: String = "") -> String:
	var id: String = put(h, "pc")
	does(h, SetPcAddressCommand.new(id, ip, mask, gateway, dns))
	return id


## A server with an address of its own, which answers to `services`.
func serving(h: LabHost, ip: String, gateway: String = "", services: Array = [], names: Dictionary = {}) -> String:
	var id: String = put(h, "g140")
	does(h, SetServerAddressCommand.new(ip, M, gateway, id))
	if not services.is_empty():
		does(h, LabServeCommand.new(id, services, names))
	return id


## An address on a routed port, 1 to 4.
func face(h: LabHost, router_id: String, number: int, ip: String, mask: String = M) -> void:
	does(h, SetRouterNetCommand.new(router_id, number, {"ip": ip, "mask": mask}))


func route(h: LabHost, router_id: String, to: String, via: String, mask: String = M, distance: int = 1) -> void:
	does(h, SetRouteCommand.new(router_id, 0, to, mask, via, distance))


func net(h: LabHost, router_id: String, ip: String, port: String, tag: int = 0, mask: String = M) -> int:
	return int(does(h, SetRouterNetCommand.new(router_id, 0, {"name": "", "ip": ip, "mask": mask, "port": port, "tag": tag})).get("net_id", 0))


func access(h: LabHost, switch_id: String, port: String, vlan: int) -> void:
	does(h, SetPortVlanCommand.new(switch_id, port, "access", vlan))


func trunk(h: LabHost, switch_id: String, port: String, native: int, allowed: Array) -> void:
	does(h, SetPortVlanCommand.new(switch_id, port, "trunk", native, allowed))


func pinged(h: LabHost, from: String, to: String) -> Dictionary:
	return does(h, PingCommand.new(from, to)).get("ping", {}) as Dictionary


func gives(h: LabHost, from: String, to: String, code: String, label: String) -> Dictionary:
	var result: Dictionary = pinged(h, from, to)
	if str(result.get("code", "")) != code:
		check(false, "%s: expected %s, got %s: %s" % [label, code, result.get("code", ""), result.get("text", "")])
	filled(result, label)
	return result


## No text on the way or at its end has a gap in it.
func filled(result: Dictionary, label: String) -> void:
	var all: PackedStringArray = [str(result.get("title", "")), str(result.get("text", "")), str(result.get("plain", "")), str(result.get("check", ""))]
	for hop: Dictionary in result.get("hops", []):
		all.append(str(hop.get("text", "")))
	for text: String in all:
		check(not text.contains("{") and not text.contains("}") and not text.contains("  "), "%s: a gap in: %s" % [label, text])


func says_no(h: LabHost, command: NetCommand, code: String, label: String) -> void:
	var reply: Dictionary = h.submit(command)
	check(not bool(reply["ok"]), label + ": is refused")
	equal(str(reply["code"]), code, label)
	check(str(reply["text"]) != "" and not str(reply["text"]).contains("{"), label + ": says why: " + str(reply["text"]))
