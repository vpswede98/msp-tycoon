class_name ShopNameCommand
extends NetCommand
## Set one of the two names of Barometerboden: `owner` is whose it is, `ip` where it leads, and `minutes` how long others keep what they were told. An empty `ip` or 0 minutes
## leaves that as it is. It can be done from either end.

var owner: String = ""
var ip: String = ""
var minutes: int = 0


func _init(owner_value: String = "", ip_value: String = "", minutes_value: int = 0) -> void:
	owner = owner_value.strip_edges()
	ip = ip_value.strip_edges()
	minutes = minutes_value


func type_name() -> String:
	return "shop_name"


func takes_time() -> bool:
	return false


func to_dict() -> Dictionary:
	return {"type": type_name(), "owner": owner, "ip": ip, "minutes": minutes}


func read(data: Dictionary) -> void:
	owner = str(data.get("owner", "")).strip_edges()
	ip = str(data.get("ip", "")).strip_edges()
	minutes = NetworkSim._whole(data.get("minutes", 0))


func validate(sim: NetworkSim) -> Dictionary:
	return ShopNames.check(sim, owner, ip, minutes)


func apply(sim: NetworkSim) -> Dictionary:
	return ShopNames.put_name(sim, owner, ip, minutes)
