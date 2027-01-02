class_name UseStandardCommand
extends NetCommand
## Somebody goes to one of the homes with the last paper and does what it says. With "self" the player goes there instead, to do it by hand, and
## with "back" they come home. Only the place and who goes are sent. What happens there is worked out here. See StandardRun.

var place: String = ""
var by: String = ""


func _init(place_value: String = "", by_value: String = "") -> void:
	place = place_value
	by = by_value


func type_name() -> String:
	return "use_standard"


func takes_time() -> bool:
	return false


func to_dict() -> Dictionary:
	return {"type": type_name(), "place": place, "by": by}


func read(data: Dictionary) -> void:
	place = str(data.get("place", ""))
	by = str(data.get("by", ""))


func validate(sim: NetworkSim) -> Dictionary:
	var standard: Standard = sim.firm.standard
	if not standard.is_shown():
		return refuse("NO_PAPER", sim.error_text("PAPER_NONE"))
	if not Standard.order().slice(1).has(place):
		return refuse("UNKNOWN_PLACE", sim.error_text("PAPER_PLACE"), "place")
	if not by in [StandardDay.goes(sim.firm), Standard.SELF, Standard.BACK]:
		return refuse("UNKNOWN_PERSON", sim.error_text("PAPER_WHO"), "by")
	var values: Dictionary = {"place": Sites.called(sim, place), "who": StandardDay.called(sim.firm)}
	if by == Standard.BACK:
		return accept() if standard.at == place else refuse("NOT_AWAY", sim.error_text("PAPER_NOT_AWAY", values))
	if standard.at != "":
		return refuse("AWAY", sim.error_text("PAPER_AWAY", {"place": Sites.called(sim, standard.at)}))
	if Standard.works(sim, place):
		return refuse("WORKS", sim.error_text("PAPER_WORKS", values))
	if by == Standard.SELF:
		return StandardDay.check_time(sim, place, by)
	if standard.version() == 0:
		return refuse("NOT_WRITTEN", sim.error_text("PAPER_NOT_WRITTEN"))
	# The same paper goes there again only for what there was no time for.
	if int(standard.places[place]["version"]) == standard.version() and (standard.places[place]["left"] as Array).is_empty():
		return refuse("SAME_PAPER", sim.error_text("PAPER_BEEN_THERE" if by != NetworkSim.PLAYER else "PAPER_BEEN_THERE_YOU", values))
	return StandardDay.check_time(sim, place, by)


func apply(sim: NetworkSim) -> Dictionary:
	var before: int = int(sim.firm.standard.places[place]["halves"])
	match by:
		Standard.SELF:
			StandardRun.go(sim, place)
		Standard.BACK:
			StandardRun.come_home(sim)
		_:
			StandardRun.visit(sim, place)
	if by != Standard.SELF:
		StandardDay.came_back(sim, int(sim.firm.standard.places[place]["halves"]) - before)
	return {"works": Standard.works(sim, place)}
