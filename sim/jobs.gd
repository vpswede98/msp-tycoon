class_name Jobs
extends RefCounted
## The three jobs on the first page of the clipboard. Each is ticked by a real ping
## result, never by a button. Once ticked, a job stays ticked until everything is reset.
## The words on the clipboard are in data/jobs.json.

const COUNT := 3
const SENDER := "pc1"
const OTHER_PC := "pc2"
const ROUTER := "router"

var _done: Array[bool] = [false, false, false]


func snapshot() -> Array[bool]:
	return _done.duplicate()


func reset() -> void:
	_done = [false, false, false]


## Take over a saved snapshot. Returns false, with nothing changed, when it does not fit.
func restore(done: Array) -> bool:
	if done.size() != COUNT or done.any(func(one: Variant) -> bool: return not one is bool):
		return false
	_done = [bool(done[0]), bool(done[1]), bool(done[2])]
	return true


## Look at a finished ping and tick whatever it proves.
func note_ping(sim: NetworkSim, result: Dictionary) -> void:
	if str(result.get("from", "")) != SENDER or str(result.get("code", "")) != "OK":
		return
	var target: int = Ip.parse(str(result.get("target", "")))
	var own: int = sim.port_address(SENDER + "/eth0")
	if target < 0 or target == own:
		return  # a PC answering itself proves nothing about the network
	var other: int = sim.port_address(OTHER_PC + "/eth0")
	if target == other:
		_done[0] = true
		var through_router: bool = false
		for hop: Variant in result.get("forward", []) as Array:
			if str((hop as Dictionary).get("device", "")) == ROUTER:
				through_router = true
		if through_router and not Ip.same_network(own, other, sim.port_mask(SENDER + "/eth0")):
			_done[2] = true
	for port_name: String in ["eth0", "eth1"]:
		if target == sim.port_address(ROUTER + "/" + port_name):
			_done[1] = true
