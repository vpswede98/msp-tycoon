extends "res://tests/case_firm.gd"
## Base for the tests of the places outside the garage. The clinic is put in place the way it is when
## the phone has rung, and the player is there. Everything after that goes through commands.

const CARD_COMPANY := "198.51.100.80"


## The clinic as it is found, at the end of chapter 1 with `after`, or else on day 0.
func clinic(after: bool = false) -> GameHost:
	var h: GameHost = at("after") if after else host()
	h._sim.put_in_place("clinic")
	h._sim.place = "clinic"
	return h


func address(h: GameHost, device_id: String) -> String:
	var ports: Dictionary = device(h, device_id)["ports"] as Dictionary
	return str(ports[ports.keys()[0]]["ip"])


func reloaded(h: GameHost) -> GameHost:
	h._rest = {}  # a test may have changed the game without a command, and the calendar is worked out once for each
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


## What SiteCheck says of the clinic.
func judged(h: GameHost) -> Dictionary:
	return SiteCheck.judge(h._sim, "clinic")


## Something bought for the clinic that has come. Returns the order's id.
func brought(h: GameHost, item: String) -> int:
	return h._sim.firm.bring(item, "clinic")


## A new box in place of the clinic's own.
func swapped(h: GameHost, item: String) -> void:
	does(h, SwapDeviceCommand.new(brought(h, item)))


## The router from our attic, inside on 192.168.5.1 and handing out addresses.
func attic(h: GameHost) -> void:
	does(h, PlaceDeviceCommand.new(Sites.bring_old_router(h._sim, "clinic")))
	does(h, SetRouterLanCommand.new("k_r5", "192.168.5.1", "255.255.255.0"))
	does(h, SetDhcpCommand.new("k_r5", true, "192.168.5.100", "192.168.5.150"))


## A card machine with an address typed in.
func card(h: GameHost, ip: String, gateway: String) -> void:
	does(h, SetCardMachineCommand.new(false, ip, "255.255.255.0", gateway))


## A network of its own for the waiting room, on a port of the clinic's new router. Returns its id.
func waiting_room(h: GameHost, port: String, tag: int = 0, ip: String = "192.168.2.1") -> int:
	var wanted: Dictionary = net_of(ip, port, tag, "Waiting room")
	var start: String = ip.get_basename()
	wanted["dhcp"] = {"on": true, "first": start + ".100", "last": start + ".150"}
	return int(does(h, SetRouterNetCommand.new("k_router", 0, wanted)).get("net_id", 0))


## The two networks do not reach each other.
func no_reach(h: GameHost, other: int) -> void:
	for pair: Array in [[1, other], [other, 1]]:
		does(h, SetReachCommand.new("k_router", pair[0], pair[1], false))


## The box in the waiting room as nothing but an antenna, by a cable of its own from `port` in the cupboard.
func antenna(h: GameHost, port: String) -> void:
	does(h, SetDhcpCommand.new("k_air", false))
	for end: String in ["k_air/lan1", "k_panel/c4", "k_panel/r4"]:
		unplug(h, end)
	does(h, ConnectCableCommand.new(port, "k_panel/c4"))
	does(h, ConnectCableCommand.new("k_panel/r4", "k_air/lan1"))


## On every invoice there is, sent or to be written, the amounts that can be read make what is to be paid.
func invoices_add_up(h: GameHost, label: String) -> int:
	var sheet: Sheet = (load("res://ui/sheets/invoice_sheet.gd") as GDScript).new()
	sheet.call("show_invoice", JSON.parse_string(FileAccess.get_file_as_string("res://data/invoice.json")), firm(h).merged({"machine": {}}))
	var pages: int = (sheet.get("_pages") as Array).size()
	for at: int in pages:
		sheet.set("_at", at)
		sheet.call("_show_page")
		var sum: int = 0
		for row: Node in (sheet.get("_table") as Node).get_children():
			if row is HBoxContainer:
				sum += kronor((row.get_child(-1) as Label).text)
		equal(sum, kronor((sheet.get("_pay_sum") as Label).text), "%s: invoice %d adds up" % [label, at + 1])
		check(sum > 0, "%s: invoice %d is for something" % [label, at + 1])
	sheet.free()
	return pages


## An amount as it is written: "- 1 600 kr" is -1600.
func kronor(text: String) -> int:
	var digits: String = ""
	for letter: String in text:
		digits += letter if letter.is_valid_int() else ""
	return int(digits) * (-1 if text.contains("-") or text.contains("\u2212") else 1)
