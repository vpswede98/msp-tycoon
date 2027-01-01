class_name HomeRun
extends RefCounted
## What is left at Sippbacken when we have been there twice, or when nobody has come on two days, Jocke does on the next working day. He begins from the beginning: everything out of its box once more, on
## the shelf in the lift room, one cable through the pipe, and then the same lines that the paper will have. So nothing the player did can be in his way.

const S := preload("res://sim/standard.gd")


static func finish(sim: NetworkSim) -> void:
	set_up(sim, HomeDay.has_promised(sim.firm, "lift"))


## The whole home in the plain way, whatever stood there before.
static func set_up(sim: NetworkSim, with_lift: bool) -> void:
	var its: Dictionary = HomeDay.of(sim.firm)
	var site: String = HomeDay.place()
	for info: Dictionary in sim.site_info(site)["devices"]:
		HomeWork.unplug(sim, str(info["id"]), true)
		sim._factory(sim.dev(str(info["id"])))
	for device_id: String in HomeNet.brought():
		sim.dev(device_id).present = true
	var air: String = str(its["at"]["air"])
	its["at"] = {"box": "shelf", "switch": "shelf", "air": air if str(HomeWork.info("air", air).get("room", "")) == HomeWork.LIFT and air != "low" else "high"}
	its["runs"] = (its["runs"] as Array).slice(0, 1)
	if (its["runs"] as Array).is_empty():
		(its["runs"] as Array).append({"id": HomeDay.value("runs")[0], "way": "pipe", "halves": 0})
	its["runs"][0]["id"] = HomeDay.value("runs")[0]
	for id: String in HomeDay.value("runs"):
		sim.dev(id).present = id == str(its["runs"][0]["id"])
	its["low"] = []
	its["lift"] = with_lift
	its["called"] = true
	its["password"] = bool(its["password"]) or HomeDay.has_promised(sim.firm, "password")
	for ends: Array in HomeDay.value("rest"):
		if with_lift or not ends.has("ha_lift/eth0"):
			sim._join(str(ends[0]), str(ends[1]))
	sim._settle()
	StandardRun._as_somebody(sim, site, func() -> void:
		for line: String in S.LINES:
			if line != "lift" or with_lift:
				StandardRun._do(sim, site, line, S.SAME, S.file()["start"]))
	its["alarm"] = "net"
	sim._settle()
