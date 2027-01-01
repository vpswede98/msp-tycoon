class_name LabAnswer
extends RefCounted
## What the computer that sent a ping writes itself about what came of it, in the words of ping on Windows. "" where that is not known: when it
## differs between makes, and when the sheet does not know what happens. Where each line comes from is in docs/NOTE_CHECKS.md.

const LOST := "Request timed out."
const NOT_SENT := "PING: transmit failed. General failure."
const FROM := "Reply from %s: %s"
const NOBODY := "Destination host unreachable."
const NO_WAY := "Destination net unreachable."
const ROUND := "TTL expired in transit."
const NO_NAME := "Ping request could not find host %s. Please check the name and try again."
const TTL := 128
## Where it was thrown away before anybody had read where it was going.
const UNREAD: Array[String] = ["VLAN_MISMATCH", "PORT_SHUT"]
const UNKNOWN: Array[String] = ["DUPLICATE_IP", "SAME_ON_BOTH_SIDES", LabRings.LOOP, LabRings.NOT_KNOWN]


static func of(sim: LabSim, result: Dictionary) -> String:
	var code: String = result["code"]
	if result.has("proto") or UNKNOWN.has(code) or str(result.get("target", "")) == "":
		return ""
	if code == "OK":
		return "Reply from %s" % result["target"]
	if code in ["NO_DNS_SERVER", "DNS_NO_ANSWER", "NAME_NOT_FOUND"]:
		return NO_NAME % result["name"]
	var there: Array = result["forward"]
	if there.is_empty():
		return ""
	var last: Dictionary = there[-1]
	if bool(last["ok"]):
		return LOST if not UNKNOWN.has(str((result["back"] as Array)[-1]["key"]) if not (result["back"] as Array).is_empty() else "") else ""
	if UNKNOWN.has(str(last["key"])):
		return ""
	var from: String = result["from"]
	if last["device"] == from and not last["key"] in ["GATEWAY_UNREACHABLE", "HOST_UNREACHABLE"]:
		return NOT_SENT
	if last["key"] in ["not_a_router", "BLOCKED_BETWEEN_NETWORKS"]:
		return LOST  # it was handed over, and dropped without a word
	# Who had it in the hand last, of those that send something on by its address.
	var sender: String = from
	for hop: Dictionary in there:
		if sim.device_kind(hop["device"]) in ["nat_router", "isp", "nethost"] and not str(hop["key"]) in Routes.PASSED and not UNREAD.has(str(hop["key"])):
			sender = hop["device"]
	if sender == from:
		if LabDhcp.is_near(LabCheck.address_of(sim, from)) != LabDhcp.is_near(Ip.parse(result["target"])):
			return ""
		return FROM % [Ip.to_text(LabCheck.address_of(sim, from)), NOBODY]
	if sim.device_kind(sender) != "nat_router":
		return LOST
	var says: String = NOBODY
	if last["key"] == LabAcl.CODE:
		# What Windows writes when a router says that it may not pass is not known here. When the router's word does not get back, it hears nothing.
		return LOST if _heard_from(sim, sender, from, there, LabAcl.UNREACHABLE) < 0 else ""
	match str(last["key"]):
		"too_many_hops":
			sender = _where_it_runs_out(sim, there)
			says = ROUND
		"NO_ROUTE", "NO_LINK":
			says = NO_WAY if last["device"] == sender else NOBODY
	var for_whom: int = Ip.parse(result["target"])
	if says == NOBODY and not Routes.ways(sim, sim.dev(sender)).any(func(way: Dictionary) -> bool: return bool(way["up"]) and Ip.same_network(int(way["to"]), for_whom, int(way["mask"]))):
		says = NO_WAY  # without a light on the port, that network is gone from what it knows
	var own: int = _heard_from(sim, sender, from, there, LabAcl.TIME_EXCEEDED if says == ROUND else LabAcl.UNREACHABLE)
	return FROM % [Ip.to_text(own), says] if own >= 0 else LOST


## The address a router says it from, or -1 when what it says never gets back to the one that asked.
static func _heard_from(sim: LabSim, router: String, from: String, there: Array, word: String) -> int:
	var to: int = LabCheck.address_of(sim, from)
	var home: String = from
	for hop: Dictionary in there:
		if hop["device"] == router:
			break
		if hop["key"] == "nat_out":
			# It goes to the router that put its own address on, and that one knows who it was for.
			home = hop["device"]
			to = sim.port_address(home + "/" + NetworkSim.WAN)
	var device: NetworkSim.SimDevice = sim.dev(router)
	var way: Dictionary = Walk._nat_route(sim, device, to)
	if str(way["side"]) == "":
		return -1
	var own: int = (way["net"] as RouterNet).ip if way["side"] == "lan" else (device.ports[NetworkSim.WAN] as NetworkSim.SimPort).ip
	var none: Array[Dictionary] = []
	var started: Array[String] = []
	sim.fault_word = word
	var back: Dictionary = Walk._walk(sim, router, own, to, "reply", true, none, started)
	sim.fault_word = ""
	return own if back["code"] == "OK" and back["end_device"] == home else -1


## The router that has it when it has been passed on as many times as a computer lets it.
static func _where_it_runs_out(sim: LabSim, there: Array) -> String:
	var routers: Array[String] = []
	for hop: Dictionary in there:
		if sim.device_kind(hop["device"]) == "nat_router" and bool(hop["ok"]) and not str(hop["key"]) in Routes.PASSED:
			routers.append(hop["device"])
	var round_of: int = 1
	while round_of < routers.size() / 2 and routers.slice(-round_of) != routers.slice(-2 * round_of, -round_of):
		round_of += 1
	var at: int = TTL - 1
	while at >= routers.size():
		at -= round_of
	return routers[at]
