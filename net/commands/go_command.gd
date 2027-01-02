class_name GoCommand
extends NetCommand
## Drive to another place the player knows: a customer, the garage or the firm's own premises. The auction, the home and the roof have commands of their own.

var place: String = ""


func _init(place_value: String = "") -> void:
	place = place_value.strip_edges()


func type_name() -> String:
	return "go"


func to_dict() -> Dictionary:
	return {"type": type_name(), "place": place}


func read(data: Dictionary) -> void:
	place = str(data.get("place", "")).strip_edges()


func validate(sim: NetworkSim) -> Dictionary:
	if sim.firm.auction.is_there() and sim.who == NetworkSim.PLAYER:
		return refuse("AUCTION_NOT_HOME", sim.error_text("AUCTION_NOT_HOME"))
	if (sim.firm.spring.is_there() or HomeDay.is_there(sim.firm)) and sim.who == NetworkSim.PLAYER:
		return refuse("SPRING_STILL_THERE", sim.error_text("SPRING_STILL_THERE"))
	if sim.place == ShopDay.SITE and sim.who == NetworkSim.PLAYER:
		return refuse("SHOP_STILL_THERE", sim.error_text("SHOP_STILL_THERE"))
	if sim.place == Roofs.SITE and sim.who == NetworkSim.PLAYER:
		return refuse("ROOFS_NOT_DOWN", sim.error_text("ROOFS_NOT_DOWN"))
	if sim.place == RaceDay.SITE and sim.who == NetworkSim.PLAYER:
		return refuse("RACE_NOT_HOME", sim.error_text("RACE_NOT_HOME"))
	if not Sites.is_known(sim, place) or Sites.is_by_phone(sim, place) or place in [Auction.SITE, SpringJob.SITE, HomeDay.place(), Roofs.SITE, ShopDay.SITE, RaceDay.SITE]:
		return refuse("UNKNOWN_PLACE", sim.error_text("UNKNOWN_PLACE"), "place")
	var values: Dictionary = {"place": Sites.called(sim, place)}
	if place == sim.place:
		return refuse("ALREADY_THERE", sim.error_text("ALREADY_THERE", values), "place")
	var opens: Dictionary = Sites.opens(sim, place)
	if not bool(opens["open"]):
		values["date"] = str(GameDate.of(int(opens["day"]))["text"])
		return refuse("PLACE_CLOSED", sim.error_text("PLACE_CLOSED", values), "place")
	if sim.who == NetworkSim.PLAYER:
		return Errands.check_room(sim, Errands.cost_of_going(sim, place), place)
	return accept()


func apply(sim: NetworkSim) -> Dictionary:
	# What is agreed with the people there is about the player's visits, so only those are written down.
	var from: String = sim.place
	if sim.who != NetworkSim.PLAYER:
		sim.place = place
	else:
		OutWork.leave(sim)
		Care.leave(sim)
		sim.place = place
		OutWork.arrive(sim)
		Errands.went(sim, place)
	if place == SchoolDay.SITE:
		SchoolDay.arrive(sim)
	elif from == SchoolDay.SITE:
		# The computers are switched off again.
		sim._settle()
		if sim.who == NetworkSim.PLAYER:
			return {"events": SchoolWork.leave(sim)}
	return {}
