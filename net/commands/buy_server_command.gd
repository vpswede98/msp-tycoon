class_name BuyServerCommand
extends NetCommand
## Phone about the server in the paper and buy it. It is paid for now and stands inside the
## door the next day. It is sold as seen, so it cannot go back.

const ITEM := "t140"


func type_name() -> String:
	return "buy_server"


func validate(sim: NetworkSim) -> Dictionary:
	var owned: int = sim.firm.owned_order("server")
	if owned >= 0:
		return refuse("ALREADY_OWNED", sim.error_text("ALREADY_OWNED_SERVER", {"name": str(sim.firm.order_info(owned)["name"])}))
	return accept()


func apply(sim: NetworkSim) -> Dictionary:
	return sim.order_item(ITEM)
