class_name TalkCommand
extends NetCommand
## Talk to somebody who is in the same place, or say one of the things there are to say to them. The reply
## holds "topic": what they talk about now, as in SiteTalk.

var who: String = ""
var line: String = ""


func _init(who_value: String = "", line_value: String = "") -> void:
	who = who_value.strip_edges()
	line = line_value.strip_edges()


func type_name() -> String:
	return "talk"


func to_dict() -> Dictionary:
	return {"type": type_name(), "who": who, "line": line}


func read(data: Dictionary) -> void:
	who = str(data.get("who", "")).strip_edges()
	line = str(data.get("line", "")).strip_edges()


func validate(sim: NetworkSim) -> Dictionary:
	var state: Dictionary = sim.get_state()
	if not SiteTalk.present(state).has(who):
		return refuse("NOBODY", sim.error_text("NOBODY_THERE"), "who")
	if line != "" and not SiteTalk.says(state, who).has(line):
		return refuse("UNKNOWN_LINE", sim.error_text("UNKNOWN_LINE"), "line")
	return AuctionTalk.check(sim, who, line)


func apply(sim: NetworkSim) -> Dictionary:
	var topic: String = SiteTalk.topic(sim.get_state(), who) if line == "" else "say/" + line
	var clinic: ClinicJob = sim.firm.clinic
	var what: String = SpringTalk.key(sim, who, topic)
	if what == "":
		what = AuctionTalk.key(sim, who, topic)
	if topic != "" and not clinic.heard.has(what):
		clinic.heard.append(what)
	if topic == SiteTalk.WHAT_HAPPENED and who == "birgitta" and clinic.state == ClinicJob.CALLED:
		clinic.come_to(ClinicJob.SEEN, sim.firm.day)
	match who + "/" + line:
		"eva/son":
			clinic.told_son = true
		"gittan/count":
			sim.firm.office.counted = true
	if who == "micke" and topic.begins_with("seated") and not sim.firm.office.micke:
		sim.firm.office.micke = true
		sim.firm.office.micke_day = sim.firm.day
	if who == MillWork.ROLF:
		MillWork.note_talk(sim, topic)
	if who == WalkIn.WHO:
		WalkIn.note_talk(sim, line)
	return AuctionTalk.note_talk(sim, who, topic).merged(SpringTalk.note_talk(sim, who, topic)).merged({"topic": topic})
