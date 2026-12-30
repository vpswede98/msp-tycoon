extends "res://tests/case_care.gd"
## The pupil's joke at the school, whatever the player has made of the network there: afterwards the front row is always without and can be mended.

const MASK := "255.255.255.0"
const FRONT: PackedStringArray = ["s_pc01", "s_pc02", "s_pc03", "s_pc04"]


## The school as the player left it, and then the joke. The fourth evening, so that nothing of the joke is there before.
func played(before: Callable) -> GameHost:
	var h: GameHost = at(4)
	go(h, "school")
	before.call(h)
	equal(without(h), [], "all sixteen are on the internet before it")
	SchoolPrank.play(h._sim)
	h._sim._settle()
	return h


func without(h: GameHost) -> Array:
	h._sim._school_found = {}
	return (h._sim.how_site("school")["room"] as Array).filter(func(one: Dictionary) -> bool: return not bool(one["ok"])).map(func(one: Dictionary) -> String: return one["id"])


## Whom the joke hits, that a save holds it, and that both the player and somebody who works there can put it right.
func hits_and_mends(h: GameHost, how: String, label: String) -> void:
	equal([care_of(h).school["how"], without(h)], [how, Array(FRONT)], label + ": the front row, and nobody else")
	var seen: Dictionary = {}
	for one: Dictionary in _numbers(h):
		check(not seen.has(one["ip"]), "%s: %s has a number of its own, %s" % [label, one["id"], one["ip"]])
		seen[one["ip"]] = true
	for command: NetCommand in CareErrand._put_right(h._sim):
		does(h, command)
	if how == "range":
		equal(without(h), Array(FRONT), label + ": they have asked once and got nothing, and wait")
		check(let_one_ask(h), label + ": one of them can ask again")
	equal(without(h), [], label + ": put right")


func _numbers(h: GameHost) -> Array:
	var out: Array = []
	for id: String in device_ids(h):
		for port: String in device(h, id)["ports"]:
			var ip: String = str(device(h, id)["ports"][port]["ip"])
			if ip != "" and port.begins_with("eth"):
				out.append({"id": id, "ip": ip})
	return out


func device_ids(h: GameHost) -> Array:
	var all: Dictionary = h.get_state()["devices"]
	return all.keys().filter(func(id: String) -> bool: return str(all[id]["site"]) == "school" and bool(all[id]["present"]))


func test_as_it_mostly_is() -> void:
	hits_and_mends(played(func(_h: GameHost) -> void: pass), "range", "addresses from the box")


func test_typed_in_on_the_front_row() -> void:
	hits_and_mends(played(func(h: GameHost) -> void:
		for at_pc: int in 4:
			does(h, SetPcAddressCommand.new(FRONT[at_pc], "192.168.10.%d" % (210 + at_pc), MASK, "192.168.10.1", "198.51.100.53"))), "typed", "typed in")


## Everybody but the front row has typed addresses, so there is nobody to leave a few addresses for.
func test_nobody_else_asks_the_box() -> void:
	var h: GameHost = played(func(host_now: GameHost) -> void:
		var number: int = 200
		for id: String in device_ids(host_now):
			var pc_now: Dictionary = device(host_now, id)
			if pc_now["kind"] == "pc" and pc_now.get("auto", false) and not FRONT.has(id):
				does(host_now, SetPcAddressCommand.new(id, "192.168.10.%d" % number, MASK, "192.168.10.1", "198.51.100.53"))
				number += 1)
	for id: String in FRONT:
		equal([device(h, id).get("auto", false), device(h, id)["gateway"]], [false, "192.168.13.37"], id + " has had its page changed")
	hits_and_mends(h, "typed", "nobody else asks")


## Two of the four have typed addresses and two ask, so a short list at the box would only hit half of them.
func test_some_typed_and_some_not() -> void:
	hits_and_mends(played(func(h: GameHost) -> void:
		for id: String in FRONT.slice(0, 2):
			does(h, SetPcAddressCommand.new(id, "192.168.10.%d" % (210 + FRONT.find(id)), MASK, "192.168.10.1", "198.51.100.53"))), "typed", "two typed and two not")


## A second box on the same wires has addresses for the front row when the first has run out, so running out hurts nobody.
func test_another_box_would_help_them() -> void:
	var h: GameHost = played(func(host_now: GameHost) -> void:
		does(host_now, PlaceDeviceCommand.new(host_now._sim.firm.bring("r5", "school")))
		does(host_now, SetRouterLanCommand.new("s_r5", "192.168.20.1", MASK))
		does(host_now, SetDhcpCommand.new("s_r5", true, "192.168.20.100", "192.168.20.199"))
		does(host_now, SetInternetCommand.new("s_r5", "auto"))
		cable(host_now, "s_r5/wan", "s_box/lan3")
		cable(host_now, "s_r5/lan1", "s_switch/20"))
	equal([device(h, "s_box")["dhcp"]["first"], device(h, "s_r5")["dhcp"]["first"]], ["192.168.10.100", "192.168.20.100"], "both boxes hand out what they did")
	hits_and_mends(h, "typed", "two boxes")


func test_saved_and_the_same_every_time() -> void:
	var ends: Array = []
	for _time: int in 2:
		var h: GameHost = played(func(host_now: GameHost) -> void:
			does(host_now, SetPcAddressCommand.new("s_pc02", "192.168.10.210", MASK, "192.168.10.1", "198.51.100.53")))
		ends.append(JSON.stringify(h.to_save()))
		equal([without(h), device(h, "s_pc02")["ports"]["eth0"]["ip"]], [Array(FRONT), "192.168.10.210"], "its number is left alone")
	equal(ends[0] == ends[1], true, "the same")
