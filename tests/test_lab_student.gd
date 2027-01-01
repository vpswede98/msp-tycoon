extends "res://tests/case_lab.gd"
## What a student stumbled on when they sat down with network mode for the first time. Each of these was wrong or unclear then.

const LAB := "res://data/lab.json"


func has(h: LabHost, id: String) -> String:
	return str(device(h, id)["ports"]["eth0"]["ip"])


## Two VLANs with two computers in each, and R1 with a network in both over one cable, which hands out the addresses.
func _two_vlans(h: LabHost) -> Dictionary:
	var s: String = put(h, "s8v")
	var r: String = put(h, "r8", "R1")
	does(h, SetVlanCommand.new(s, 10, "Office"))
	does(h, SetVlanCommand.new(s, 20, "Guests"))
	for port: int in [1, 2]:
		access(h, s, str(port), 10)
		access(h, s, str(port + 2), 20)
	trunk(h, s, "8", 1, [10, 20])
	join(h, r + "/lan1", s + "/8")
	var out: Dictionary = {"s": s, "r": r}
	for pair: Array in [[10, "10.0.10."], [20, "10.0.20."]]:
		var id: int = net(h, r, pair[1] + "1", "lan1", pair[0])
		does(h, SetDhcpCommand.new(r, true, pair[1] + "50", pair[1] + "60", id))
	for at_port: Array in [["a", 1], ["b", 2], ["c", 3], ["d", 4]]:
		out[at_port[0]] = put(h, "pc")
		join(h, out[at_port[0]] + "/eth0", "%s/%d" % [s, at_port[1]])
	return out


## The router is taken away. A lease holds until its time is out, so the neighbours still reach each other.
func test_the_router_is_taken_away() -> void:
	var h: LabHost = lab()
	var n: Dictionary = _two_vlans(h)
	equal([has(h, n["a"]), has(h, n["b"]), has(h, n["c"]), has(h, n["d"])], ["10.0.10.50", "10.0.10.51", "10.0.20.50", "10.0.20.51"], "all four are given one")
	gives(h, n["a"], "10.0.20.51", "OK", "from one VLAN to the other")
	does(h, LabRemoveCommand.new(n["r"]))
	equal([has(h, n["a"]), has(h, n["b"]), has(h, n["c"]), has(h, n["d"])], ["10.0.10.50", "10.0.10.51", "10.0.20.50", "10.0.20.51"], "and they keep them")
	gives(h, n["a"], "10.0.10.51", "OK", "inside a VLAN")
	gives(h, n["d"], "10.0.20.50", "OK", "inside the other")
	gives(h, n["a"], "10.0.20.51", "GATEWAY_UNREACHABLE", "between them")
	equal([device(h, n["a"])["lent_how"], device(h, n["a"])["lent_by"]], ["gone", "R1"], "it says who lent it")
	var before: Dictionary = h.get_state()["devices"]
	var other: LabHost = lab()
	check(other.load_save(JSON.parse_string(JSON.stringify(h.sheet().to_save()))), "it can be saved and read")
	equal(other.get_state()["devices"], before, "and is the same")
	does(h, RenewAddressCommand.new(n["a"]))
	check(has(h, n["a"]).begins_with("169.254."), "asked again, it is given none: " + has(h, n["a"]))
	equal(has(h, n["b"]), "10.0.10.51", "that was its own business")
	h.undo()
	equal(h.get_state()["devices"], before, "taken back")
	access(h, n["s"], "3", 10)
	check(has(h, n["c"]).begins_with("169.254."), "moved to another VLAN it asks: " + has(h, n["c"]))
	does(h, DisconnectCableCommand.new(int(device(h, n["d"])["ports"]["eth0"]["cable_id"])))
	equal(has(h, n["d"]), "", "without a cable it has none")
	join(h, n["d"] + "/eth0", n["s"] + "/4")
	check(has(h, n["d"]).begins_with("169.254."), "and with it in again it asks: " + has(h, n["d"]))


func test_what_is_changed_waits_for_ask_again() -> void:
	var h: LabHost = lab()
	var n: Dictionary = _two_vlans(h)
	var id: int = int(device(h, n["r"])["nets"][1]["id"])
	does(h, SetDhcpCommand.new(n["r"], true, "10.0.10.100", "10.0.10.110", id))
	equal([has(h, n["a"]), device(h, n["a"])["lent_how"]], ["10.0.10.50", "changed"], "a new range")
	var late: String = put(h, "pc")
	access(h, n["s"], "5", 10)
	join(h, late + "/eth0", n["s"] + "/5")
	equal(has(h, late), "10.0.10.100", "one that asks now gets from the new one")
	check(LabCheck.findings(h.sheet()).any(func(one: Dictionary) -> bool: return one["what"] == "LEASE_CHANGED"), "that is told of")
	does(h, RenewAddressCommand.new(n["a"]))
	equal([has(h, n["a"]), device(h, n["a"])["lent_how"]], ["10.0.10.101", ""], "asked again")
	does(h, SetDhcpCommand.new(n["r"], false, "", "", id))
	equal([has(h, n["a"]), device(h, n["a"])["lent_how"]], ["10.0.10.101", "off"], "DHCP switched off")
	gives(h, n["a"], "10.0.20.50", "OK", "and everything goes on")
	does(h, SetDhcpCommand.new(n["r"], true, "10.0.10.50", "10.0.10.60", id))
	does(h, RenewAddressCommand.new(n["b"]))
	equal([has(h, n["b"]), device(h, n["b"])["lent_how"]], ["10.0.10.51", ""], "it asks for the one it had")
	for how: String in ["LEASE_GONE", "LEASE_OFF", "LEASE_CHANGED"]:
		check(OutWork.read_file(LabCheck.WORDS).has(how), "words for " + how)


## A copy has never asked anybody.
func test_a_copy_has_no_lease() -> void:
	var h: LabHost = lab()
	var n: Dictionary = _two_vlans(h)
	does(h, LabRemoveCommand.new(n["r"]))
	does(h, LabCopyCommand.new([n["a"]], 0, 300))
	var all: PackedStringArray = h.sheet().ids()
	equal(has(h, all[all.size() - 1]), "", "no cable, no address")


## A router that is only missing a route says so, and not that it has no address on its internet side.
func test_a_missing_route_is_called_that() -> void:
	var h: LabHost = lab()
	var r: String = put(h, "r8", "R1")
	var a: String = at(h, "192.168.0.10", "192.168.0.1")
	join(h, a + "/eth0", r + "/lan1")
	var result: Dictionary = gives(h, a, "10.9.9.9", "NO_ROUTE", "to a network behind another router")
	for text: String in [result["forward"][-1]["what"], result["title"], result["text"]]:
		check(not text.contains("internet side"), "not about the internet: " + text)
	check(str(result["forward"][-1]["what"]).contains("nobody has told it the way"), "it is the way: " + str(result["forward"][-1]["what"]))
	check(LabCheck.findings(h.sheet()).all(func(one: Dictionary) -> bool: return one["what"] != "NO_WAY_OUT"), "and Jocke says the same")


## Two on the same switch, and one of them has a mask that leaves the other out. There is no router, and none is named.
func test_the_answer_is_lost_at_the_other_computer() -> void:
	var h: LabHost = lab()
	var s: String = put(h, "s8")
	var a: String = at(h, "10.0.0.10")
	var b: String = at(h, "10.0.0.200", "", "255.255.255.128")
	join(h, a + "/eth0", s + "/1")
	join(h, b + "/eth0", s + "/2")
	var result: Dictionary = gives(h, a, "10.0.0.200", "NO_RETURN_ROUTE", "a mask too narrow")
	check(not str(result["plain"]).contains("router port"), "no router is named: " + str(result["plain"]))
	check(str(result["check"]).contains("same mask"), "what to do: " + str(result["check"]))
	# Between two networks, and the one that is to answer has no gateway.
	var r: String = put(h, "r40", "R1")
	face(h, r, 1, "10.0.1.1")
	face(h, r, 2, "10.0.2.1")
	var c: String = at(h, "10.0.1.10", "10.0.1.1")
	var d: String = at(h, "10.0.2.10")
	join(h, c + "/eth0", r + "/port1")
	join(h, d + "/eth0", r + "/port2")
	result = gives(h, c, "10.0.2.10", "NO_RETURN_ROUTE", "no gateway")
	check(str(result["plain"]).contains("no default gateway") and str(result["check"]).contains("type in a gateway"), "the cause: %s / %s" % [result["plain"], result["check"]])


## Each drawing has as many sockets as the thing has.
func test_drawings_have_their_sockets() -> void:
	for group: Dictionary in LabSim.facts()["shelf"]:
		for model: Dictionary in group["models"]:
			var kind: String = ShelfSlip.kind_of(model)
			var box: Dictionary = model["box"]
			var count: int = int(box["port_count"]) if box.has("port_count") else (box["ports"] as Array).size()
			if kind in ["pc", "laptop"]:
				equal(GearDrawing.SOCKETS[kind], 0, "%s is seen from the front" % model["id"])
				continue
			equal(GearDrawing.SOCKETS[kind], count, "%s has as many sockets as it is drawn with" % model["id"])
			equal(_drawn(kind), count, "%s is drawn with them" % model["id"])
	for kind: String in GearDrawing.KINDS:
		check(kind == "box" or GearDrawing.SOCKETS.has(kind), "how many %s has" % kind)


## How many small squares there are in a drawing.
func _drawn(kind: String) -> int:
	var on := Node2D.new()
	var hand := Counter.new(on, Rect2(Vector2.ZERO, GearDrawing.SIZE), 1, Color.BLACK)
	GearDrawing.draw_with(hand, kind)
	on.free()
	return hand.squares


class Counter:
	extends GearDrawing.Hand

	var squares: int = 0

	func stroke(points: Array, _share: float = 1.0) -> void:
		if points.size() == 5 and points[0] == points[4] and absf(points[0].x - points[1].x) < 5.0 and absf(points[1].y - points[2].y) < 5.0:
			squares += 1

	func solid(_points_of: Array) -> void:
		pass

	func dot(_at: Vector2, _radius: float) -> void:
		pass

	func mark(_marked: Rect2, _colour: Color) -> void:
		pass

	func shade(_shaded: Rect2, _colour: Color) -> void:
		pass

	func cloud() -> void:
		pass


## The list says what a thing can do before it is put out.
func test_the_shelf_says_what_it_can() -> void:
	var said: Dictionary = {}
	for group: Dictionary in LabSim.facts()["shelf"]:
		for model: Dictionary in group["models"]:
			said[model["id"]] = str(model.get("can", ""))
			check(said[model["id"]] != "" and said[model["id"]].length() <= 28, "%s: a few words: %s" % [model["id"], said[model["id"]]])
	check(said["r8"].contains("16") and said["r5"].contains("one") and said["r40"].contains("four"), "how many networks a router holds")


## Nothing is said with a hole where a name should have been.
func test_a_vlan_without_a_name() -> void:
	var h: LabHost = lab()
	var s: String = put(h, "s8v")
	var a: String = at(h, "10.0.0.10")
	var b: String = at(h, "10.0.0.11")
	join(h, a + "/eth0", s + "/1")
	join(h, b + "/eth0", s + "/2")
	does(h, SetVlanCommand.new(s, 10, "Sales"))
	access(h, s, "2", 10)
	var result: Dictionary = gives(h, a, "10.0.0.11", "VLAN_MISMATCH", "in two VLANs")
	for text: String in [result["plain"], result["text"], result["check"], result["title"]] + (result["forward"] as Array).map(func(hop: Dictionary) -> String: return hop["what"]):
		for hole: String in [", .", ", ,", "()", "  ", " .", "\"\""]:
			check(not text.contains(hole), "a hole in: " + text)
	var sheet := SwitchSheet.new()
	sheet._state = device(h, s)
	equal([sheet.called(1), sheet.called(1, true), sheet.called(10), sheet.called(10, true)], ["VLAN 1", "VLAN 1", "VLAN 10, Sales", "VLAN 10, Sales,"], "on the switch's page")
	sheet.free()


## What a real computer writes beside the answer. Where each line comes from is in docs/NOTE_CHECKS.md.
func test_what_a_computer_writes() -> void:
	var h: LabHost = lab()
	var s: String = put(h, "s8")
	var r1: String = put(h, "r40", "R1")
	var r2: String = put(h, "r40", "R2")
	face(h, r1, 1, "10.0.1.1")
	face(h, r1, 2, "10.0.0.1", M30)
	face(h, r2, 1, "10.0.0.2", M30)
	face(h, r2, 2, "10.0.2.1")
	join(h, r1 + "/port1", s + "/1")
	join(h, r1 + "/port2", r2 + "/port1")
	var a: String = at(h, "10.0.1.10", "10.0.1.1")
	var b: String = at(h, "10.0.2.10", "10.0.2.1")
	join(h, a + "/eth0", s + "/2")
	join(h, b + "/eth0", r2 + "/port2")
	_writes(h, a, "10.0.1.99", "Reply from 10.0.1.10: Destination host unreachable.", "nobody has it on its own network")
	_writes(h, a, "10.0.2.10", "Reply from 10.0.1.1: Destination net unreachable.", "R1 has no route")
	route(h, r1, "10.0.2.0", "10.0.0.2")
	_writes(h, a, "10.0.2.10", "Request timed out.", "R2 knows no way back")
	_writes(h, a, "10.0.2.77", "Request timed out.", "nobody has it, and what R2 says of it never comes back")
	route(h, r2, "10.0.1.0", "10.0.0.1")
	_writes(h, a, "10.0.2.10", "Reply from 10.0.2.10", "both ways")
	_writes(h, a, "10.0.2.77", "Reply from 10.0.0.2: Destination host unreachable.", "R2 asks and nobody has it")
	route(h, r1, "10.0.3.0", "10.0.0.2")
	route(h, r2, "10.0.3.0", "10.0.0.1")
	_writes(h, a, "10.0.3.5", "Reply from 10.0.0.2: TTL expired in transit.", "back and forth until the 128th router throws it away")
	does(h, SetPcAddressCommand.new(a, "10.0.1.10", M, "10.0.1.250", ""))
	_writes(h, a, "10.0.2.10", "Reply from 10.0.1.10: Destination host unreachable.", "nobody has the gateway's address")
	does(h, SetPcAddressCommand.new(a, "10.0.1.10", M, "", ""))
	_writes(h, a, "10.0.2.10", "PING: transmit failed. General failure.", "no gateway")
	var c: String = at(h, "10.0.1.20")
	join(h, c + "/eth0", s + "/3")
	does(h, SetPcAddressCommand.new(a, "10.0.1.10", M, "10.0.1.20", ""))
	_writes(h, a, "10.0.2.10", "Request timed out.", "the gateway is an ordinary computer, which drops it")
	does(h, SetPcAddressCommand.new(c, "10.0.1.10", M, "", ""))
	_writes(h, a, "10.0.1.1", "", "two with the same address: that is not known")
	equal(LabAnswer.of(h.sheet(), h.submit(ConnectCommand.new(b, "10.0.2.1", 80, "tcp"))["connect"]), "", "a port is not pinged")


func _writes(h: LabHost, from: String, to: String, line: String, label: String) -> void:
	equal(LabAnswer.of(h.sheet(), pinged(h, from, to)), line, label)


## Out through a router that puts its own address on it, and stopped further on.
func test_what_it_writes_behind_translation() -> void:
	var h: LabHost = lab()
	var r5: String = put(h, "r5", "R5")
	var r1: String = put(h, "r40", "R1")
	face(h, r1, 1, "10.0.0.1")
	does(h, SetInternetCommand.new(r5, "fixed", "10.0.0.5", M, "10.0.0.1"))
	join(h, r5 + "/wan", r1 + "/port1")
	var a: String = at(h, "192.168.0.10", "192.168.0.1")
	join(h, a + "/eth0", r5 + "/lan1")
	_writes(h, a, "10.7.7.7", "Reply from 10.0.0.1: Destination net unreachable.", "R1 says so to R5, which knows who it was for")
