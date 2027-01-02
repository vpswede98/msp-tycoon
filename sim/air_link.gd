class_name AirLink
extends RefCounted
## Two dishes that hear each other through the air. To everything that is plugged in at the two ends they are one long cable: what
## goes in at one comes out at the other, tags and all.
##
## Each dish has two ports: "lan", where the cable goes in, and "air", where nothing can be plugged in. That the two hear each other
## is NetworkSim.air_up. Whoever turns them sets it, and it is in no save of its own.

const KIND := "bridge"
const AIR := "air"
const LAN := "lan"


## The dish this one is turned towards.
static func other(sim: NetworkSim, dish_id: String) -> String:
	return str(sim.dev(dish_id).info.get("hears", ""))


## True when both dishes hang there and hear each other. Without power neither does, unless `dark` says that it does not count.
static func is_up(sim: NetworkSim, dish_id: String, dark: bool = false) -> bool:
	var far: String = other(sim, dish_id)
	return sim.air_up and sim.is_present(dish_id) and sim.is_present(far) and (dark or (sim.has_power(dish_id) and sim.has_power(far)))


## The light on a dish that says that it hears the other one.
static func is_lit(sim: NetworkSim, port_id: String) -> bool:
	var dish_id: String = sim.device_of(port_id)
	return sim.port_name_of(port_id) == AIR and sim.device_kind(dish_id) == KIND and is_up(sim, dish_id)


## What came in by the cable goes out at the other end. This is a step of Wires._spread().
static func cross(sim: NetworkSim, dish: NetworkSim.SimDevice, item: Dictionary, cables: Array, queue: Array[Dictionary], seen: Dictionary, dark: bool) -> void:
	var tag: int = int(item["tag"])
	var far: String = other(sim, dish.id)
	if not is_up(sim, dish.id, dark) or seen.has(Wires._key(far + "/" + LAN, tag)):
		return
	seen[Wires._key(far + "/" + LAN, tag)] = true
	var passed: Array = (item["passed"] as Array).duplicate()
	# No cable goes between them, so the first has no way out and the second no way in, as with the fibre.
	passed.append({"device": dish.id, "in": LAN, "out": "", "kind": "air_out"})
	passed.append({"device": far, "in": "", "out": LAN, "kind": "air_in"})
	queue.append({"port": far + "/" + LAN, "hole": sim.dev(far).ports[LAN], "tag": tag, "cables": cables, "passed": passed, "start": item["start"]})
