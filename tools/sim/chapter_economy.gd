extends SceneTree
## Plays the first chapter from day 0 to its last page through commands, along three routes,
## and prints the money at the end of every month. Exits with 1 when a route does not get
## there.
##
##   godot --headless --path . --script res://tools/sim/chapter_economy.gd
##
## sensible   the fixed plan at once, one stop for both parts, everyone told
## expensive  another plan first, the dearer router, a switch nobody needs, a stop for each part
## untold     as sensible, but nobody is told about a stop

const PLAYER := "res://tests/case_firm.gd"
const LAST_DAY := 400


func _init() -> void:
	var ended: bool = true
	for route: String in ["sensible", "expensive", "untold"]:
		ended = _play(route) and ended
	quit(0 if ended else 1)


func _play(route: String) -> bool:
	var play: RefCounted = (load(PLAYER) as GDScript).new() as RefCounted
	var h := GameHost.new(1)
	if route == "expensive":
		_dear_start(play, h)
	else:
		play.call("online", h)
	play.call("_first_customer", h)
	for customer: String in ["gittan", "zeb", "tomas", "ingegerd"]:
		play.call("until_asked", h, customer)
		if customer == "ingegerd" and route != "sensible":
			_parts(play, h, route)
			play.call("machine_for", h, customer)
			play.call("door_for", h, customer, 1)
			play.call("does", h, PointNameCommand.new(customer))
			play.call("ask", h, customer)
			play.call("does", h, SendInvoiceCommand.new(customer))
		else:
			play.call("serve", h, customer)
		play.call("until_paid", h, customer)
	if route == "untold":
		_untold_move(play, h)
	else:
		play.call("move_server", h)
	while str(_firm(h)["chapter"]["state"]) == "open" and int(_firm(h)["day"]) < LAST_DAY:
		h.submit(EndDayCommand.new())
	_report(route, h, play.get("failures") as PackedStringArray)
	return str(_firm(h)["chapter"]["state"]) == "closed" and (play.get("failures") as PackedStringArray).is_empty()


func _firm(h: GameHost) -> Dictionary:
	return h.get_state()["firm"] as Dictionary


func _dear_start(play: RefCounted, h: GameHost) -> void:
	play.call("fibre", h, "villa")
	play.call("buy", h, "r5g")
	play.call("buy", h, "s8")
	for cable: Array in [["pc1/eth0", "switch/1"], ["pc2/eth0", "switch/2"], ["fibre/lan", "router5/wan"], ["router5/lan1", "switch/24"]]:
		play.call("does", h, ConnectCableCommand.new(cable[0], cable[1]))
	play.call("does", h, SetRouterLanCommand.new("router5", "192.168.1.1", "255.255.255.0"))
	play.call("pc_dns", h, "pc1", "192.168.1.10", "192.168.1.1", "198.51.100.53")
	play.call("does", h, ChangePlanCommand.new("foretag"))
	h.submit(EndDayCommand.new())
	play.call("internet", h, "203.0.113.58")


func _parts(play: RefCounted, h: GameHost, route: String) -> void:
	var told: bool = route != "untold"
	for item: String in ["mem2", "disk146"]:
		play.call("does", h, OrderItemCommand.new(item))
	h.submit(EndDayCommand.new())
	if told:
		play.call("does", h, PlanStopCommand.new(["mem2"], "now", told))
		play.call("does", h, PlanStopCommand.new(["disk146"], "tonight", told))
	else:
		play.call("does", h, PlanStopCommand.new(["mem2", "disk146"], "tonight", told))
	h.submit(EndDayCommand.new())


func _untold_move(play: RefCounted, h: GameHost) -> void:
	while str(_firm(h)["move"]["state"]) == "none":
		h.submit(EndDayCommand.new())
	var reply: Dictionary = play.call("does", h, OrderItemCommand.new("shelf")) as Dictionary
	h.submit(EndDayCommand.new())
	play.call("does", h, PlaceDeviceCommand.new(int(reply["order_id"])))
	play.call("does", h, PlanStopCommand.new(["move"], "tonight", false))
	h.submit(EndDayCommand.new())


func _report(route: String, h: GameHost, problems: PackedStringArray) -> void:
	var firm: Dictionary = _firm(h)
	print("")
	print("%s: %s on day %d, %s" % [route, firm["chapter"]["state"], int(firm["day"]), firm["date"]["text"]])
	print("  day  month       in    out  result   money    owed")
	for month: Dictionary in firm["months"]:
		var money: int = 0
		var owed: int = 0
		for line: Dictionary in firm["book"]:
			if int(line["day"]) > int(month["day"]):
				break
			money = int(line["balance"])
			if str(line["text"]) in ["Lent by Jocke", "Paid back to Jocke"]:
				owed += int(line["amount"])
		print("  %3d  %-9s %5d  %5d  %6d  %6d  %6d" % [month["day"], month["month"], month["in"], month["out"], int(month["in"]) - int(month["out"]), money, owed])
	for problem: String in problems:
		print("  PROBLEM " + problem)
