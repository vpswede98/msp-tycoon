class_name ShopNames
extends RefCounted
## The page for Barometerboden's two names: where each of them leads, and how long others keep what they were told. See NameMemory for what comes of it.


static func check(sim: NetworkSim, owner: String, ip: String, minutes: int) -> Dictionary:
	if not ShopDay.is_today(sim.firm):
		return ShopDay.check_drive(sim, ShopDay.TABLE)
	if not ShopDay.SHOPS.has(owner):
		return ShopDay.refuse(sim, "UNKNOWN_CUSTOMER", {}, "owner")
	if minutes != 0 and not (ShopDay.value("kept_for") as Array).any(func(one: Variant) -> bool: return int(one) == minutes):
		return ShopDay.refuse(sim, "SHOP_KEPT_FOR", {}, "minutes")
	if ip == "":
		return NetCommand.accept()
	var address: int = Ip.parse(ip)
	if address < 0:
		return ShopDay.refuse(sim, "POINT_FORMAT", {"value": ip}, "ip")
	if address == ShopDay.old_address() or IspLines.own_addresses(sim).has(address):
		return NetCommand.accept()
	var own: Array = IspLines.own_addresses(sim).map(func(one: int) -> String: return Ip.to_text(one))
	return ShopDay.refuse(sim, "SHOP_NAME_NOT_OURS", {"value": ip, "ours": ", ".join(own), "old": Ip.to_text(ShopDay.old_address())}, "ip")


## The reply has "all_know": the minute from which nobody can remember another address.
static func put_name(sim: NetworkSim, owner: String, ip: String, minutes: int) -> Dictionary:
	var host: String = ShopDay.host_name(owner)
	ShopDay.of(sim.firm)["begun"] = true
	sim.name_memory.change(host, ShopClock.now(sim.firm), Ip.parse(ip) if ip != "" else -1, minutes if minutes > 0 else -1)
	return {"all_know": NameMemory.all_know_by(sim.name_memory.records(host))}
