class_name SetRouterNetCommand
extends NetCommand
## Give a router another network inside, with `id` 0, or change one it has. `net` is
## {"name", "ip", "mask", "port", "tag", "dhcp": {"on", "first", "last", and "minutes" for a lease time}}. For one that is there,
## what is left out stays as it is. Which networks may reach which is said in SetReachCommand.
## The reply holds "net_id".

var device_id: String = ""
var id: int = 0
var net: Dictionary = {}


func _init(device_id_value: String = "", id_value: int = 0, net_value: Dictionary = {}) -> void:
	device_id = device_id_value.strip_edges()
	id = id_value
	net = net_value.duplicate(true)


func type_name() -> String:
	return "set_router_net"


func to_dict() -> Dictionary:
	return {"type": type_name(), "device_id": device_id, "id": id, "net": net.duplicate(true)}


func read(data: Dictionary) -> void:
	device_id = str(data.get("device_id", "")).strip_edges()
	id = int(data.get("id", 0))
	net = (data["net"] as Dictionary).duplicate(true) if data.get("net", null) is Dictionary else {}


func validate(sim: NetworkSim) -> Dictionary:
	if sim.device_kind(device_id) != "nat_router" or not sim.is_present(device_id):
		return refuse("UNKNOWN_DEVICE", sim.error_text("NOT_A_NAT_ROUTER", {"device": sim.device_name(device_id)}))
	if id != 0 and not sim.has_net(device_id, id):
		return refuse("UNKNOWN_NET", sim.error_text("UNKNOWN_NET"))
	return sim.check_net(device_id, id, _whole_net(sim))


## The network as it will be, with what was left out filled in.
func _whole_net(sim: NetworkSim) -> Dictionary:
	var out: Dictionary = {"name": "", "ip": "", "mask": "", "port": "", "tag": 0, "dhcp": {"on": false, "first": "", "last": ""}}
	if id != 0:
		out.merge(sim.net_info(device_id, id), true)
	for key: String in ["name", "ip", "mask", "port"]:
		if net.has(key):
			out[key] = str(net[key]).strip_edges()
	if net.has("tag"):
		out["tag"] = NetworkSim._whole(net["tag"])
	if net.get("dhcp", null) is Dictionary:
		var dhcp: Dictionary = net["dhcp"] as Dictionary
		var minutes: int = NetworkSim._whole(dhcp["minutes"]) if dhcp.has("minutes") else int((out["dhcp"] as Dictionary).get("minutes", 0))
		out["dhcp"] = {"on": bool(dhcp.get("on", false)), "first": str(dhcp.get("first", "")).strip_edges(), "last": str(dhcp.get("last", "")).strip_edges()}
		if minutes != 0:
			out["dhcp"]["minutes"] = minutes
	return out


func apply(sim: NetworkSim) -> Dictionary:
	return {"net_id": sim.set_net(device_id, id, _whole_net(sim))}
