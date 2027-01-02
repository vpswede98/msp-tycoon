class_name LabTable
extends RefCounted
## The ways a router on a sheet uses, as "show ip route" lists them: to each network the ones that count the least, and none without a light.


## [{"code": "C", "S" or as LabOspf.ways() says, "to", "mask", "via": "" for a network of its own, "distance", "cost", "net": its network there or 0 for
## the internet side}], the lowest number first.
static func of(sim: LabSim, device: NetworkSim.SimDevice) -> Array[Dictionary]:
	var best: Dictionary = {}  # [network, mask] -> the ways to it
	for way: Dictionary in Routes.ways(sim, device):
		if not bool(way["up"]):
			continue
		var place: Array = [int(way["to"]), int(way["mask"])]
		if not best.has(place) or int(way["distance"]) < int(best[place][0]["distance"]):
			best[place] = [way]
		elif int(way["distance"]) == int(best[place][0]["distance"]) and str(way.get("code", "")) == str(best[place][0].get("code", "")):
			(best[place] as Array).append(way)
	var out: Array[Dictionary] = []
	for ways: Array in best.values():
		for way: Dictionary in ways:
			var net: RouterNet = way["net"]
			var is_near: bool = way["side"] != "default" and not way.has("via")
			out.append({"code": way.get("code", "C" if is_near else "S"), "to": Ip.to_text(way["to"]), "mask": Ip.to_text(way["mask"]), "distance": way["distance"], "cost": way.get("cost", 0),
					"via": "" if is_near else Ip.to_text(int(way.get("via", device.wan_gateway))), "net": net.id if net != null else 0})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return [Ip.parse(a["to"]), Ip.parse(a["mask"])] < [Ip.parse(b["to"]), Ip.parse(b["mask"])] if a["to"] != b["to"] or a["mask"] != b["mask"] else Ip.parse(a["via"]) < Ip.parse(b["via"]))
	return out
