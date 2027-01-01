extends "res://tests/case.gd"
## Base for the tests of the clinic's autumn. at(evening) gives a host on the evening that has just come, 1 to 5, played there through the host
## from a real save of the version before: tests/saves/v7_nobody.json, or v7_dragan.json with somebody employed.
##
## Where a command still answers NOT_YET, because the piece that fills it in is not there, _stand_in() writes down what
## the contract says that it would have come to. When the piece is in, the command goes through and _stand_in() is never asked.

const EVENINGS: PackedStringArray = ["", "xray", "log", "copy", "alone", "papers"]
const OURS := "070-174 06 41"

static var _kept: Dictionary = {}
## What has been written down instead of done, for the test that says so.
static var stood_in: PackedStringArray = PackedStringArray()


## The game as it was saved before any of this, brought forward.
func old_save(who: String = "nobody") -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string("res://tests/saves/v7_%s.json" % who)) as Dictionary


## With nobody employed it is as the game is, where no note hangs in the window. A firm with somebody in it needs that it can.
func opened(who: String = "nobody") -> void:
	Staff.forced = 0 if who == "nobody" else 1
	OutWork.forced = 1
	MillWork.forced = 1
	Errands.forced = 1
	Care.forced = 1
	Care.forced_c3 = 0  # see case_care_c3.gd
	Zeb.forced = 0  # the autumn is tested by itself. He has tests of his own
	WalkIn.forced = 0  # and so has Barbro, who joins an evening at the end of August


## The runner keeps what a test has set for the files after it, and they expect Zeb as data/site_work.json has him.
func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		Zeb.forced = -1
		WalkIn.forced = -1
		Staff.forced = -1
		Care.forced_c2 = -1
		Care.forced_c3 = -1
		ZebDays.forced = -1


func before_care(who: String = "nobody") -> GameHost:
	opened(who)
	var h: GameHost = host()
	check(h.load_save(SaveFile.migrate(old_save(who))), "the old save loads")
	return h


## The evening that has just come. `who` is who works for the firm.
func at(evening: Variant, who: String = "nobody") -> GameHost:
	opened(who)
	var key: String = "%s_%d" % [who, evening]
	if not _kept.has(key):
		var h: GameHost
		if evening == 1:
			h = before_care(who)
		else:
			h = at(evening - 1, who)
			call("finish_" + EVENINGS[evening - 1], h)
		come_to(h, EVENINGS[evening])
		_kept[key] = JSON.stringify(h.to_save())
	var out: GameHost = host()
	check(out.load_save(JSON.parse_string(_kept[key]) as Dictionary), "evening %d loads" % evening)
	return out


func come_to(h: GameHost, evening: String) -> void:
	go(h, "garage")
	for _day: int in 40:
		if care_of(h).stage == evening:
			return
		var next: int = Care.next_day(h._sim.firm)
		end_day(h, mini(next, h._sim.firm.day + h._sim.firm.rest_max()) if next > h._sim.firm.day else -1)
	check(false, "%s never comes: %s" % [evening, str(firm(h).get("care", {}).get("stage", "nothing"))])


func go(h: GameHost, place: String) -> void:
	if str(h.get_state()["place"]["at"]) != place:
		does(h, GoCommand.new(place))


func address(h: GameHost, device_id: String) -> String:
	var ports: Dictionary = device(h, device_id)["ports"] as Dictionary
	return str(ports[ports.keys()[0]]["ip"])


func reloaded(h: GameHost) -> GameHost:
	# A test may have changed the game without a command. The calendar and the judgement of each place are worked out once for each.
	h._rest = {}
	h._sim._site_found = {}
	h._sim._school_found = {}
	var out: GameHost = host(7)
	check(out.load_save(JSON.parse_string(JSON.stringify(h.to_save())) as Dictionary), "the save loads")
	same(out.get_state(), h.get_state(), "the state")
	equal(JSON.stringify(out.to_save()), JSON.stringify(h.to_save()), "it would save the same")
	return out


## The two are the same. Says where they are not.
func same(actual: Variant, expected: Variant, path: String) -> void:
	if actual is Dictionary and expected is Dictionary:
		for key: Variant in (expected as Dictionary).keys() + (actual as Dictionary).keys().filter(func(other: Variant) -> bool: return not expected.has(other)):
			same((actual as Dictionary).get(key, "(gone)"), (expected as Dictionary).get(key, "(gone)"), "%s.%s" % [path, key])
	elif typeof(actual) != typeof(expected) or actual != expected:
		equal(actual, expected, path)


func c(h: GameHost) -> Dictionary:
	return firm(h)["care"]


func say(h: GameHost, who: String, line: String) -> Dictionary:
	return does(h, CareSayCommand.new(who, line))


## A command of a piece that may not be there yet. Returns true when it was done.
func does_or(h: GameHost, command: NetCommand, instead: Callable) -> bool:
	var reply: Dictionary = h.submit(command)
	if str(reply["code"]) == "NOT_YET":
		stood_in.append(command.type_name())
		instead.call()
		h._sim.after_command(command.type_name())
		return false
	check(bool(reply["ok"]), "%s was refused: %s %s" % [command.type_name(), reply["code"], reply["text"]])
	return true


## At the school the computers that got no address have to ask again when the box has some for them. The player lets one, and whoever sits at
## the others does the same. False when there is nobody to let.
func let_one_ask(h: GameHost) -> bool:
	var asks: Array = firm(h)["school"]["can_ask"]
	if asks.is_empty():
		return false
	does(h, RenewAddressCommand.new(str(asks[0])))
	return true


func care_of(h: GameHost) -> Care:
	return h._sim.firm.care


## The routers somebody from the internet meets on the way to the X-ray computer, the one at the fibre box first.
func way_in(h: GameHost) -> Array[String]:
	var out: Array[String] = []
	var inside: String = ""
	for id: String in ["k_router", "k_air", "k_r5", "k_r8"]:
		if not h._sim.is_present(id):
			continue
		if bool(device(h, id)["wan_linked"]):
			out.push_front(id)
		elif str(device(h, id)["ports"]["lan1"]["ip"]) == str(device(h, "k_treat")["gateway"]):
			inside = id
	if inside != "" and not out.has(inside):
		out.append(inside)
	return out


func drive_to_clinic(h: GameHost) -> void:
	while not OutWork.is_late_open(h._sim.firm, int(firm(h)["day"])):
		end_day(h)
	go(h, "clinic")


## A rule for Stellan's port in every router he meets.
func let_in(h: GameHost, more: Dictionary = {}) -> void:
	var way: Array[String] = way_in(h)
	for at_router: int in way.size():
		var to: String = address(h, "k_xray") if at_router == way.size() - 1 else str(device(h, way[at_router + 1])["ports"]["wan"]["ip"])
		does(h, AddRuleCommand.new(way[at_router], rule(5900, to, more)))


## The gateway typed in on the X-ray computer: the router that faces it.
func give_gateway(h: GameHost, gateway: String) -> void:
	does(h, SetPcAddressCommand.new("k_xray", address(h, "k_xray"), "255.255.255.0", gateway))


func finish_xray(h: GameHost) -> void:
	does(h, AnswerPhoneCommand.new("come"))
	drive_to_clinic(h)
	let_in(h, {"from": "192.0.2.150"})
	give_gateway(h, str(device(h, "k_treat")["gateway"]))
	equal(does(h, AskStellanCommand.new("try"))["tried"], "in_first_time", "Stellan gets in")


func finish_log(h: GameHost) -> void:
	var lines: Array = c(h)["log"]["lines"]
	for id: String in ["known", "tries", "stranger", "got"]:
		var line: String = id
		for one: Dictionary in lines:
			if str(one["who"]) == id:
				line = str(one["id"])
		if not does_or(h, MarkLogCommand.new(line), func() -> void: care_of(h).log["marks"] = ["1", "2", "3", "4"]):
			care_of(h).done["log"] = int(firm(h)["day"])
			return


func finish_copy(h: GameHost) -> void:
	drive_to_clinic(h)
	var today: int = int(firm(h)["day"])
	does_or(h, TryCopyBackCommand.new(0), func() -> void: care_of(h).old_page = today)
	say(h, "eva", "copy/copy_treat")
	say(h, "eva", "copy/catch/one_night")
	does_or(h, SetCopyCommand.new("k_rec", "k_treat", 1), func() -> void:
		var made: Dictionary = Care.blank_copy()
		made.merge({"id": 1, "kind": "copy_treat", "from": "k_rec", "to": "k_treat", "at": "16:45", "keeps": 1, "since": today}, true)
		care_of(h).copies = [made]
		care_of(h).next_copy = 2)
	does(h, PutLabelCommand.new("Karlssons Data", OURS))
	does_or(h, CopyNowCommand.new(1), func() -> void: care_of(h).copies[0]["nights"] = [today])
	does_or(h, TryCopyBackCommand.new(1), func() -> void: care_of(h).copies[0]["tried_back"] = today)


## The X-ray computer behind a router of its own, one opening for the pictures, and the way in from the street taken away.
func finish_alone(h: GameHost) -> void:
	does(h, ReplyMailCommand.new("eva_alone", "yes"))
	var order_id: int = int(does(h, OrderItemCommand.new("r5w", "clinic"))["order_id"])
	while str(h._sim.firm.order_info(order_id)["state"]) != "arrived":
		end_day(h)
	drive_to_clinic(h)
	does(h, PlaceDeviceCommand.new(order_id))
	wall(h)
	check(bool(c(h)["alone"]), "it is shut in: %s %s %s" % [str(c(h)["pictures_ok"]), str(c(h)["gets_at"]), str(c(h)["street"])])


func wall(h: GameHost) -> void:
	for id: String in way_in(h):
		for one: Dictionary in device(h, id)["rules"] as Array:
			if int(one["port"]) == 5900:
				does(h, RemoveRuleCommand.new(id, int(one["id"])))
	var socket: String = h._sim.peer_of("k_xray/eth0")
	unplug(h, "k_xray/eth0")
	cable(h, socket, "k_r5/wan")
	cable(h, "k_r5/lan1", "k_xray/eth0")
	does(h, SetRouterLanCommand.new("k_r5", "192.168.77.1", "255.255.255.0"))
	does(h, SetInternetCommand.new("k_r5", "fixed", "192.168.1.21", "255.255.255.0", str(device(h, "k_treat")["gateway"])))
	does(h, SetPcAddressCommand.new("k_xray", "192.168.77.20", "255.255.255.0", "192.168.77.1"))
	does(h, AddRuleCommand.new("k_r5", rule(104, "192.168.77.20")))
	does(h, SetPictureAddressCommand.new("192.168.1.21"))
