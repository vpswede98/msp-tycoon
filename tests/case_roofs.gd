extends "res://tests/case_auction.gd"
## Base for the tests of the roof. at("rings"), at("agreed"), at("saturday"), at("on_roof"), at("hung"), at("tight"), at("down"), at("joined") and at("reached")
## give a host at that point, played there through the host from a real save (tests/saves/v7_nobody.json) with the roof switched on.
##
## In that save the garage and our office both have 192.168.1.0 inside, and the server in the garage is on 192.168.10.0. There has been no auction, so the
## antennas come from the shop: after_the_auction() is the same evening for somebody who has bought them in Gävle. At "tight" the antenna looks straight at the garage. At "joined" the box is in the office router with a network of its own.

const ROOF_STAGES: PackedStringArray = ["rings", "agreed", "saturday", "on_roof", "hung", "tight", "down", "joined", "reached"]
const M := "255.255.255.0"


## The letters of January, the homes and the race have tests of their own, and would stand before the roof on the card. They are off here, except for whoever asks for January.
var with_january: bool = false


func roofs_opened() -> void:
	opened()
	SpringJob.forced = 1 if with_january else 0
	Care.forced = 0
	Auction.forced = 0
	Console.forced = 0
	Standard.forced = 0
	RaceDay.forced = 0
	Routes.forced = 1
	Roofs.forced = 1


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		for one: GDScript in [Care, Auction, Console, SpringJob, Standard, RaceDay, Routes, Roofs]:
			one.forced = -1


func at(stage: Variant, who: String = "nobody") -> GameHost:
	if not ROOF_STAGES.has(str(stage)):
		return super(stage, who)
	roofs_opened()
	var key: String = "roofs_%s" % stage
	if not _kept.has(key):
		var h: GameHost
		if str(stage) == "rings":
			h = host()
			check(h.load_save(SaveFile.migrate(old_save())), "the old save loads")
			until_rings(h)
		else:
			h = at(ROOF_STAGES[ROOF_STAGES.find(str(stage)) - 1])
			call("to_" + str(stage), h)
		_kept[key] = JSON.stringify(h.to_save())
	var out: GameHost = host()
	check(out.load_save(JSON.parse_string(_kept[key]) as Dictionary), "%s loads" % stage)
	return out


## The evening he calls, in a game where the auction has been played and both the antennas and the box of chargers were bought there.
func after_the_auction() -> GameHost:
	Routes.forced = 0
	Roofs.forced = 0
	auction_opened()
	SpringJob.forced = 1 if with_january else 0
	if not _kept.has("roofs_after_the_auction"):
		var h: GameHost = at("selling")
		bids(h, [Auction.DISHES, Auction.POWER_BOXES])
		to_yard(h)
		to_over(h)
		Routes.forced = 1
		Roofs.forced = 1
		until_rings(h)
		_kept["roofs_after_the_auction"] = JSON.stringify(h.to_save())
	Routes.forced = 1
	Roofs.forced = 1
	var out: GameHost = host()
	check(out.load_save(JSON.parse_string(_kept["roofs_after_the_auction"]) as Dictionary), "the evening after the auction loads")
	return out


func devices(h: GameHost) -> Dictionary:
	return h.get_state()["devices"]


## The host says no, and why.
func no(h: GameHost, command: NetCommand, code: String) -> void:
	var reply: Dictionary = h.submit(command)
	refused(reply, code, "%s %s" % [command.type_name(), command.to_dict()], str(reply.get("field", "")))


func roofs(h: GameHost) -> Dictionary:
	return firm(h).get("roofs", {})


## Home every evening until Jocke calls.
func until_rings(h: GameHost, days: int = 260) -> void:
	go(h, "garage")
	for _day: int in days:
		if h._sim.firm.roofs.is_on():
			return
		does(h, EndDayCommand.new())
	check(false, "he never calls: %s" % firm(h)["date"]["text"])


func to_agreed(h: GameHost) -> void:
	does(h, AnswerRoofsCommand.new(true))


func order_what_is_missing(h: GameHost) -> void:
	for part: String in roofs(h)["needs"]:
		does(h, OrderItemCommand.new(str(Roofs.value("parts")[part]["item"]), "office"))


func to_saturday(h: GameHost) -> void:
	order_what_is_missing(h)
	until_saturday(h)


func until_saturday(h: GameHost) -> void:
	for _day: int in 40:
		if str(roofs(h)["state"]) == "ready":
			return
		does(h, EndDayCommand.new())
	check(false, "the Saturday never comes: %s" % firm(h)["date"]["text"])


## The new router first, if Jocke has not done that.
func to_on_roof(h: GameHost) -> void:
	change_router(h)
	does(h, GoUpCommand.new())


func change_router(h: GameHost) -> void:
	for order: Dictionary in firm(h)["orders"]:
		if str(order["item"]) == "r8" and str(order.get("site", "")) == "office" and str(order["state"]) == "arrived":
			does(h, SwapDeviceCommand.new(int(order["id"])))


func to_hung(h: GameHost) -> void:
	for part: String in Roofs.value("mount") as Array:
		does(h, MountDishCommand.new(part))
	does(h, DropCableCommand.new())


func to_tight(h: GameHost) -> void:
	aim(h, 0.0, 0.0)
	does(h, ClampDishCommand.new(true))


func aim(h: GameHost, side: float, up: float) -> int:
	return int(does(h, AimDishCommand.new(side, up))["signal"])


func to_down(h: GameHost) -> void:
	does(h, GoDownCommand.new())


## The box in port LAN 4 of the office router, and the numbers Jocke says.
func to_joined(h: GameHost) -> void:
	does(h, ConnectCableCommand.new("o_router/lan4", "o_dish/lan"))
	does(h, SetRouterNetCommand.new("o_router", 0, {"name": "Garage", "port": "lan4", "tag": 0, "ip": roofs(h)["our_ip"], "mask": M}))


func to_reached(h: GameHost) -> void:
	office_route(h)
	new_numbers(h)
	garage_route(h)


func office_route(h: GameHost) -> int:
	return int(does(h, SetRouteCommand.new("o_router", 0, roofs(h)["garage_net"], M, roofs(h)["their_ip"], 1)).get("route_id", 0))


## Our office gets other numbers than the garage has.
func new_numbers(h: GameHost) -> void:
	var ip: String = roofs(h)["new_ip"]
	does(h, SetRouterLanCommand.new("o_router", ip, M))
	does(h, SetDhcpCommand.new("o_router", true, ip.get_basename() + ".100", ip.get_basename() + ".150"))


func garage_route(h: GameHost) -> int:
	var its: Dictionary = roofs(h)
	go(h, "garage")
	return int(does(h, SetRouteCommand.new("router5", 0, its["office_net"], M, its["our_ip"], 1)).get("route_id", 0))
