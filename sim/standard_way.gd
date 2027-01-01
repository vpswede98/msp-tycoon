class_name StandardWay
extends RefCounted
## The way the player did the first home, for the paper with how we do it: which numbers it has, which hole the visitors are in, and which cable goes where. It is
## read off the home as it stands, so whatever works is written down as it is. What the lines of the paper can't say is in why_not(), and then the paper starts
## with the numbers of data/standard.json. The home itself is never changed. See Standard.values() and StandardDay.

const LENDS := "lends"
const NUMBERS := "numbers"
const ROUTER := "router"
const VISITORS := "visitors"
const WHOLE := "255.255.255.0"


## The numbers of data/standard.json, in the shape of read().
static func plain() -> Dictionary:
	var start: Dictionary = (Standard.file()["start"] as Dictionary).duplicate()
	for key: String in start:
		if start[key] is float:
			start[key] = int(start[key])      # as it is read off a home
	return start.merged({"guests": str(Standard.file()["network"]["visitors"]).format({"number": int(start["tag"])}).trim_suffix("."), "port": ""})


## {"wan", "net": "192.168.10", "first", "last", "tag", "hole", "port", "guests": "192.168.30", "alarm", "lift"}. The visitors are in a hole of the switch and have a "tag",
## or in a "port" of the router. "lift" is 0 when nobody lets the lift firm in.
static func read(sim: NetworkSim, site: String) -> Dictionary:
	var box: NetworkSim.SimDevice = sim.dev(Standard.thing(sim, site, "box"))
	var home: RouterNet = box.nets[0]
	var out: Dictionary = {"wan": Ip.to_text(sim.port_address(box.id + "/" + NetworkSim.WAN)), "net": Ip.to_text(home.ip).get_basename(),
			"first": Standard._last_part(home.dhcp_first), "last": Standard._last_part(home.dhcp_last), "tag": 0, "hole": 0, "port": "", "guests": "", "alarm": 0, "lift": 0}
	out.merge(_visitors(sim, site), true)
	for what: String in ["alarm", "lift"]:
		for rule: Dictionary in Standard.rules_for(sim, site, what):
			out[what] = Standard._last_part(Ip.parse(str(rule["to_ip"])))
	return out


## Where the cable from the visitors' box ends, through any wall sockets on the way, and which network that is.
static func _visitors(sim: NetworkSim, site: String) -> Dictionary:
	var box: NetworkSim.SimDevice = sim.dev(Standard.thing(sim, site, "box"))
	var switch: NetworkSim.SimDevice = sim.dev(Standard.thing(sim, site, "switch"))
	var air: NetworkSim.SimDevice = sim.dev(Standard.thing(sim, site, "air"))
	for port_name: String in air.port_order:
		if sim.is_wireless(air.id + "/" + port_name):
			continue
		var end: String = str(Wires.far_end(sim, air.id + "/" + port_name)["port"])
		if end == "":
			continue
		var hole: String = sim.port_name_of(end)
		for net: RouterNet in box.nets.slice(1):
			var guests: String = Ip.to_text(net.ip).get_basename()
			if net.mask != Ip.parse(WHOLE):
				continue
			if sim.device_of(end) == box.id and net.tag == 0 and net.port == hole:
				return {"port": hole, "guests": guests}
			if sim.device_of(end) == switch.id and net.tag > 0 and not (switch.ports[hole] as NetworkSim.SimPort).trunk and (switch.ports[hole] as NetworkSim.SimPort).vlan == net.tag:
				return {"tag": net.tag, "hole": int(hole), "guests": guests}
	return {}


## Why the player's own way can't be written on the paper: one of the names above, or "". What is typed in at the other homes is the same as it was here.
static func why_not(sim: NetworkSim) -> String:
	var site: String = Standard.order()[0]
	var start: Dictionary = plain()
	var box: NetworkSim.SimDevice = sim.dev(Standard.thing(sim, site, "box"))
	if not box.present or sim.port_address(box.id + "/" + NetworkSim.WAN) < 0:
		return ROUTER
	var home: RouterNet = box.nets[0]
	if home.ip != Ip.parse(str(start["net"]) + ".1") or home.mask != Ip.parse(WHOLE):
		return NUMBERS
	if not home.dhcp_on:
		return LENDS
	return VISITORS if str(read(sim, site)["guests"]) == "" else ""


# ---------------------------------------------------------------------------
# The drawing of the first home

## The rooms and the things of a home, for Standard.drawing(). In the first one they are where the player put them.
static func plan(sim: NetworkSim, site: String) -> Dictionary:
	var out: Dictionary = Standard.file()["plan"][site]
	if site != HomeDay.place() or not HomeDay.is_on(sim.firm):
		return out
	out = out.duplicate(true)
	var things: Dictionary = out["things"]
	var own: Dictionary = StandardDay.value("plan")
	var at: Dictionary = HomeDay.of(sim.firm)["at"]
	things[HomeWork.OLD] = (own["old"] as Dictionary).duplicate(true)
	var in_office: Array = ["box", "switch"].filter(func(thing: String) -> bool: return str(at[thing]) != "" and str(HomeDay.value("works")[thing][at[thing]]["room"]) == HomeWork.OFFICE)
	if not in_office.is_empty():
		for room: Dictionary in out["rooms"]:
			room["box"] = own["office"]["rooms"].get(room["id"], room["box"])
		for id: String in own["office"]["things"]:
			(things[id] as Dictionary).merge(own["office"]["things"][id], true)
		for thing: String in in_office:
			(things[HomeWork.THINGS[thing]] as Dictionary).merge(own["office"][thing], true)
	if str(HomeDay.value("works")["air"].get(str(at["air"]), {}).get("ladder", "")) == "true":
		for room: Dictionary in out["rooms"]:
			room["name"] = own["corridor"] if str(room["id"]) == "day" else room["name"]
	for id: String in own["says"]:
		var device: NetworkSim.SimDevice = sim.dev(id)
		var typed: String = str(own["asks" if device.auto else "typed"]).format({"ip": Ip.to_text(SiteCheck._address(device))})
		things[id]["says"] = str(own["says"][id]).format({"typed": typed})
	for id: String in things.keys():
		if not sim.is_present(id):
			things.erase(id)
	return out


## What sits in the other end of a cable, through the wall sockets and the new cables in the wall.
static func peer(sim: NetworkSim, port_id: String) -> String:
	return str(Wires.far_end(sim, port_id)["port"])
