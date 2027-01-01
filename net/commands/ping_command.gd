class_name PingCommand
extends NetCommand
## Send a ping from a PC to an address or to a name. It changes nothing in the network. That the PC in the
## premises got an answer from outside is remembered, at the sawmill that the cable over the yard stopped one, and what is
## found out for Lars-Åke while Zeb is at school.
## The host answers with what happened and where. For a name the PC first asks its DNS
## server for the address.

var from_device: String = ""
var target: String = ""
## With a count, as in ping -c 50, every question is asked by itself: this is which one of them it is, and how many were
## asked for. Both are 0 for a plain ping.
var number: int = 0
var count: int = 0


func _init(device: String = "", target_text: String = "", number_value: int = 0, count_value: int = 0) -> void:
	from_device = device
	target = target_text.strip_edges()
	number = number_value
	count = count_value


## One of many in a row takes a second, so a minute goes by with every sixtieth.
func share_of_time() -> int:
	return 1 if number <= 1 or number % 60 == 1 else 0


func type_name() -> String:
	return "ping"


func to_dict() -> Dictionary:
	var out: Dictionary = {"type": type_name(), "from_device": from_device, "target": target}
	return out if count == 0 else out.merged({"number": number, "count": count})


func read(data: Dictionary) -> void:
	from_device = str(data.get("from_device", ""))
	target = str(data.get("target", "")).strip_edges()
	number = int(data.get("number", 0))
	count = int(data.get("count", 0))


func validate(sim: NetworkSim) -> Dictionary:
	if not sim.has_device(from_device):
		return refuse("UNKNOWN_DEVICE", sim.error_text("UNKNOWN_DEVICE", {"device": from_device}))
	if not sim.is_sender(from_device):
		return refuse("NOT_A_PC", sim.error_text("NOT_A_PC", {"device": sim.device_name(from_device)}))
	if not sim.is_present(from_device):
		return refuse("NOT_HERE", sim.error_text("NOT_IN_THE_ROOM", {"device": sim.device_name(from_device)}))
	if Ip.parse(target) < 0 and not Ip.is_name(target):
		return refuse("BAD_ADDRESS", sim.error_text("BAD_ADDRESS_TARGET", {"value": target}), "target")
	if count != 0 or number != 0:
		if count < 1 or count > most(sim) or number < 1 or number > count:
			return refuse("BAD_COUNT", sim.error_text("BAD_COUNT", {"most": most(sim)}), "count")
	return accept()


## The largest count.
static func most(sim: NetworkSim) -> int:
	return int((sim._balance["ping"] as Dictionary)["most"])


func apply(sim: NetworkSim) -> Dictionary:
	var result: Dictionary = sim.ping_name(from_device, target) if Ip.parse(target) < 0 else sim.ping(from_device, Ip.parse(target))
	if from_device == OutWork.OFFICE_PC:
		OutWork.note_answer(sim, result)
	LastTry.note(sim, result)
	MillWork.note_ping(sim, result, number)
	ZebAway.note_ping(sim, result)
	RoofWay.note_ping(sim, result)
	RaceDay.note_ping(sim, result)
	return {"ping": result}
