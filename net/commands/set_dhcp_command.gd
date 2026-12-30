class_name SetDhcpCommand
extends NetCommand
## Let the router hand out addresses on one of its inside networks, from the first to the last of a
## range, or stop it. Stopping keeps the range that was set and does not look at the fields. `minutes` is how
## long each address is lent for, 0 for no time. It is left out when that stays as it is.

var device_id: String = ""
var on: bool = false
var first: String = ""
var last: String = ""
var net: int = RouterNet.FIRST
var minutes: int = -1


func _init(device_id_value: String = "", on_value: bool = false, first_value: String = "",
		last_value: String = "", net_value: int = RouterNet.FIRST, minutes_value: int = -1) -> void:
	device_id = device_id_value.strip_edges()
	on = on_value
	first = first_value.strip_edges()
	last = last_value.strip_edges()
	net = net_value
	minutes = minutes_value


func type_name() -> String:
	return "set_dhcp"


func to_dict() -> Dictionary:
	var out: Dictionary = {"type": type_name(), "device_id": device_id, "on": on, "first": first, "last": last, "net": net}
	if minutes != -1:
		out["minutes"] = minutes
	return out


func read(data: Dictionary) -> void:
	device_id = str(data.get("device_id", "")).strip_edges()
	on = bool(data.get("on", false))
	first = str(data.get("first", "")).strip_edges()
	last = str(data.get("last", "")).strip_edges()
	net = int(data.get("net", RouterNet.FIRST))
	# Something that is no whole number is refused, not left out.
	minutes = -1 if not data.has("minutes") else (int(data["minutes"]) if NetCommand._is_like(data["minutes"], 0) and int(data["minutes"]) >= 0 else -2)


func validate(sim: NetworkSim) -> Dictionary:
	if sim.device_kind(device_id) != "nat_router" or not sim.is_present(device_id):
		return refuse("UNKNOWN_DEVICE", sim.error_text("NOT_A_NAT_ROUTER", {"device": sim.device_name(device_id)}))
	if not sim.has_net(device_id, net):
		return refuse("UNKNOWN_NET", sim.error_text("UNKNOWN_NET"))
	if not on:
		return accept()
	for field: String in ["first", "last"]:
		var text: String = first if field == "first" else last
		if text.is_empty():
			return refuse("BAD_RANGE", sim.error_text("RANGE_EMPTY"), field)
		if Ip.parse(text) < 0:
			return refuse("BAD_RANGE", sim.error_text("RANGE_FORMAT", {"value": text}), field)
	if minutes != -1:
		var time: Dictionary = Leases.check_time(sim, minutes)
		if not time.is_empty():
			return time
	return sim.check_dhcp(device_id, net, Ip.parse(first), Ip.parse(last))


func apply(sim: NetworkSim) -> Dictionary:
	sim.set_dhcp(device_id, net, on, Ip.parse(first), Ip.parse(last), minutes)
	return {}
