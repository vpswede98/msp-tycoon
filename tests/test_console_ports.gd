extends "res://tests/case_console.gd"
## Ports of the switch from the auction that nothing gets through: in a VLAN that is not on it, and shut down. What it prints of them, and what the
## trace says. Also the names of its VLANs, and how long it has been on.


## Our own switch with nothing in it: the computer on the desk in port 9, with an address of its own, the router in port 10, and somebody in front
## of (config)#.
func wired() -> GameHost:
	var h: GameHost = emptied()
	between(h, "9", "10")
	var router: String = _router(h)
	does(h, SetPcAddressCommand.new(OFFICE_PC, router.substr(0, router.rfind(".")) + ".77", "255.255.255.0", router))
	sits_down(h)
	type(h, ["enable", "configure terminal"])
	equal(_ping(h)["code"], "OK", "the desk reaches the router through it")
	return h


func _router(h: GameHost) -> String:
	return str(device(h, "o_router")["lan"]["ip"])


func _ping(h: GameHost) -> Dictionary:
	return ping(h, OFFICE_PC, _router(h))


## A ping that stops: its code, and words that are filled in and hold each of `says`.
func _stops(h: GameHost, code: String, says: Array, label: String) -> Dictionary:
	var result: Dictionary = _ping(h)
	equal(result["code"], code, label)
	texts_filled(result, label)
	var all: String = "%s\n%s\n%s\n%s" % [result["title"], result["text"], result["plain"], result["check"]]
	for part: String in says:
		check(all.contains(part), "%s: names %s in: %s" % [label, part, all])
	return result


## The row of a port in show interfaces status, without its blanks.
func _status(h: GameHost, port: String) -> String:
	for row: String in type(h, ["do show interfaces status"]):
		if row.begins_with("Fa0/%s " % port):
			return " ".join(row.split(" ", false))
	return ""


func _config(h: GameHost, port: String) -> Array[String]:
	var lines: Array[String] = type(h, ["do show running-config interface fa0/" + port])
	return lines.slice(lines.find("!") + 2, -1)


## They stay in it, they are dead, and they live again.
func test_a_vlan_that_goes_leaves_its_ports_in_it() -> void:
	var h: GameHost = wired()
	type(h, ["int range fa0/9-12", "switchport access vlan 60"])
	equal(_ping(h)["code"], "OK", "both in 60")
	equal(" ".join(type(h, ["no vlan 60"])), "VLAN 60 is gone. These ports are still in it, and nothing gets through them: Fa0/9, Fa0/10, Fa0/11, Fa0/12.", "it says so, from inside a port as well")
	var table: String = "\n".join(type(h, ["do show vlan brief"]))
	check(not table.contains("60") and not table.contains("Fa0/9,") and not table.contains("Fa0/12"), "none of it in the list: " + table)
	equal([_status(h, "9"), _status(h, "12"), _status(h, "8")], ["Fa0/9 inactive 60", "Fa0/12 inactive 60", "Fa0/8 notconnect 1"], "but every port is there")
	equal(_config(h, "9"), [" switchport mode access", " switchport access vlan 60"] as Array[String], "and says where it is")
	var result: Dictionary = _stops(h, "VLAN_MISMATCH", ["port 9 is in VLAN 60, and there is no VLAN 60 on this switch", "Nothing gets through a port like that"], "the desk")
	equal([result["fail_device"], result["fail_port"], result.get("gone", false)], [K24, K24 + "/9", true], "where, and why")
	type(h, ["vlan 60"])
	equal([_ping(h)["code"], _status(h, "9")], ["OK", "Fa0/9 connected 60"], "it is there again, and so are they")
	type(h, ["no vlan 60", "interface fa0/9", "switchport access vlan 1"])
	result = _stops(h, "VLAN_MISMATCH", ["port 10 is in VLAN 60, and there is no VLAN 60 on this switch"], "now only the router's port")
	equal([result["fail_port"], result.get("gone", false)], [K24 + "/10", true], "that one")
	type(h, ["interface fa0/10", "switchport access vlan 1"])
	equal(_ping(h)["code"], "OK", "another VLAN is as good")
	type(h, ["interface fa0/11", "switchport access vlan 60"])
	check("\n".join(type(h, ["do show vlan brief"])).contains("Fa0/11, Fa0/12"), "whoever puts a port in it gets it made, also a port that was in it")


## A computer that asks for its address gets none through such a port, and is told of the same port.
func test_an_address_asked_for_through_a_dead_port() -> void:
	for said: Array in [[["interface fa0/9", "switchport access vlan 60", "no vlan 60"], "port 9. That one is in VLAN 60, and there is no VLAN 60 on this switch"], [["interface fa0/9", "shutdown"], "port 9"]]:
		var h: GameHost = wired()
		does(h, SetPcAutoCommand.new(OFFICE_PC))
		equal(_ping(h)["code"], "OK", "it gets one through a live port")
		type(h, said[0])
		replug_the_cable(h)
		_stops(h, "NO_LEASE", [said[1]], str(said[0]))


## Out of the computer on the desk and in again, so that it asks once more.
func replug_the_cable(h: GameHost) -> void:
	unplug(h, OFFICE_PC + "/eth0")
	does(h, ConnectCableCommand.new(OFFICE_PC + "/eth0", K24 + "/9"))


## It is as true for the settings it starts with, and in the game's own save.
func test_such_ports_are_saved() -> void:
	var h: GameHost = wired()
	type(h, ["int range fa0/9 - 10", "switchport access vlan 60", "no vlan 60", "do wr"])
	replug(h)
	h = reloaded(h)
	equal([_ping(h)["code"], int(box(h)["ports"]["9"]["vlan"]), int(box(h)["startup"]["ports"]["9"]["vlan"])], ["VLAN_MISMATCH", 60, 60], "still dead")
	does(h, SetVlanCommand.new(K24, 60, ""))
	equal(_ping(h)["code"], "OK", "until it is there")
	does(h, SetPortVlanCommand.new(K24, "9", "access", 61))
	equal(_ping(h)["code"], "VLAN_MISMATCH", "a port can be put in one that is not there yet")
	does(h, SetVlanCommand.new(K24, 61, ""))
	check(not _stops(h, "VLAN_MISMATCH", ["VLAN 60", "VLAN 61"], "two VLANs").has("gone"), "and then it is another VLAN than the router's, and nothing else")


## A trunk goes on carrying the others. What is left in its list is shown as typed, and only what is there as active.
func test_a_trunk_and_a_vlan_that_goes() -> void:
	var h: GameHost = wired()
	type(h, ["vlan 60", "vlan 70", "interface fa0/9", "switchport mode trunk"])
	equal(_ping(h)["code"], "OK", "what has no tag is in 1 at both ends")
	type(h, ["no vlan 70"])
	var rows: Array[String] = type(h, ["do show interfaces trunk"])
	equal([rows[4], rows[7]], ["Fa0/9       1,60,70", "Fa0/9       1,60"], "allowed, and active")
	equal(" ".join(type(h, ["interface fa0/9", "switchport trunk native vlan 60", "no vlan 60"])), "VLAN 60 is gone. What comes without a tag is still put in it, and gets no further, on: Fa0/9.", "the native one")
	_stops(h, "VLAN_MISMATCH", ["port 9 is a trunk", "the native one", "There is no VLAN 60 on this switch"], "without a tag")
	equal(_config(h, "9"), [" switchport mode trunk", " switchport trunk native vlan 60", " switchport trunk allowed vlan 1,60,70"] as Array[String], "nothing of it is lost")
	type(h, ["interface fa0/9", "switchport trunk allowed vlan 60"])
	rows = type(h, ["do show interfaces trunk"])
	equal(rows[7], "Fa0/9       none", "nothing that is there is let through")


## A port that is shut is as good as no cable: no lamp at either end, nothing in and nothing out.
func test_shut_down() -> void:
	var h: GameHost = wired()
	equal(type(h, ["interface fa0/9", "shutdown"]), [] as Array[String], "done")
	equal([box(h)["ports"]["9"]["lit"], device(h, OFFICE_PC)["ports"]["eth0"]["lit"], box(h)["ports"]["9"]["link"], box(h)["unsaved"]], [false, false, true, true], "dark at both ends, with the cable in")
	equal([_status(h, "9"), _config(h, "9")], ["Fa0/9 disabled 1", [" shutdown"] as Array[String]], "it says so")
	var result: Dictionary = _stops(h, "PORT_SHUT", ["port 9", "shut down", "no shutdown"], "the way in")
	equal([result["fail_device"], result["fail_port"]], [K24, K24 + "/9"], "where")
	type(h, ["no shutdown", "interface fa0/10", "shut"])
	result = _stops(h, "PORT_SHUT", ["port 10", "shut down"], "the way out")
	equal([result["fail_port"], box(h)["ports"]["9"]["lit"], box(h)["ports"]["10"]["lit"]], [K24 + "/10", true, false], "the other one")
	type(h, ["int ra fa0/9 - 12", "shutdown"])
	check(["9", "10", "11", "12"].all(func(port: String) -> bool: return bool(box(h)["ports"][port].get("shut", false))), "four at once")
	_stops(h, "PORT_SHUT", ["port 9"], "the first one it comes to")
	type(h, ["no shutdown"])
	equal([_ping(h)["code"], box(h)["unsaved"], JSON.stringify(h.to_save()).contains("\"shut\"")], ["OK", false, false], "on again, and nothing is left of it")


func test_shut_is_a_setting_like_the_others() -> void:
	var h: GameHost = wired()
	type(h, ["interface fa0/9", "shutdown"])
	replug(h)
	equal(_ping(h)["code"], "OK", "not saved, so it is on again")
	type(h, ["enable", "conf t", "interface fa0/9", "shutdown", "do wr"])
	replug(h)
	h = reloaded(h)
	equal([_ping(h)["code"], bool(box(h)["startup"]["ports"]["9"]["shut"])], ["PORT_SHUT", true], "saved")
	does(h, EmptyDeviceCommand.new(K24))
	equal(_ping(h)["code"], "OK", "the button turns every port on")
	sits_down(h)
	type(h, ["enable", "conf t", "interface fa0/9", "switchport mode trunk", "shutdown", "interface fa0/11", "switchport mode trunk", "interface fa0/12", "switchport mode trunk", "shutdown"])
	equal(type(h, ["do show interfaces trunk"]), ["Set as a trunk, but nothing answers at the other end: Fa0/11.", "", "Set as a trunk, but shut down: Fa0/9, Fa0/12."] as Array[String], "two ways to be no trunk")
	for ports: Array in [[], ["25"], [9], ["9", "x"], range(30).map(func(_no: int) -> String: return "9")]:
		refused(h.submit(SetPortsShutCommand.new(K24, ports, true)), "UNKNOWN_PORT", "ports %s" % str(ports), "ports")


## Its first VLAN has the name it has, and the others have names of one word.
func test_names_of_vlans() -> void:
	var h: GameHost = wired()
	equal(type(h, ["vlan 1", "name Office"]), ["% VLAN 1 is built in. It can't be removed, and it keeps its name."] as Array[String], "refused")
	equal(type(h, ["no vlan 1"]), ["% VLAN 1 is built in. It can't be removed, and it keeps its name."] as Array[String], "that too")
	check(type(h, ["do show vlan brief"])[2].begins_with("1    default "), "it is called what it was called")
	type(h, ["vlan 60"])
	equal(type(h, ["name Two Words"]), [" ".repeat("K24(config-vlan)#name Two ".length()) + "^", "% Invalid input detected at '^' marker."] as Array[String], "the second word")
	equal(box(h)["vlans"][1], {"id": 60, "name": ""}, "so it has no name")
	type(h, ["name Two-Words"])
	equal(box(h)["vlans"][1]["name"], "Two-Words", "one word is fine")
	refused(h.submit(SetVlanCommand.new(K24, 1, "Office")), "VLAN_ONE", "from anywhere", "name")
	refused(h.submit(SetVlanCommand.new(K24, 60, "Two Words")), "BAD_NAME", "from anywhere", "name")
	does(h, SetVlanCommand.new(K24, 1, ""))
	go(h, "garage")
	does(h, SetVlanCommand.new("switch", 1, "Two Words"))
	equal(device(h, "switch")["vlans"][0]["name"], "Two Words", "one with a page takes any name, as before")


## What it says of itself is its model and how long it has been on, by the game's own clock.
func test_show_version() -> void:
	var h: GameHost = connected()
	sits_down(h)
	equal(type(h, ["show version"]), ["% Type enable first."] as Array[String], "while it is locked")
	type(h, ["enable", WORD])
	var said: Array[String] = type(h, ["show version"])
	equal([said.size(), said[0]], [2, "Tallnet K24, 24 ports"], "two lines")
	replug(h)
	equal(type(h, ["show version"])[1], "DYGNET has been on for less than a minute.", "it has just started")
	type(h, ["enable", WORD, "configure terminal", "hostname " + GIVEN])
	var minutes: int = int(firm(h)["clock"]) - int(box(h)["started"]["minutes"])
	equal(type(h, ["do sh ver"])[1], "%s has been on for %s." % [GIVEN, "%d minute%s" % [minutes, "" if minutes == 1 else "s"] if minutes > 0 else "less than a minute"], "with the name it has now")
	does(h, SaveSettingsCommand.new(K24))
	does(h, EndDayCommand.new())
	go(h, "office")
	var since: int = (int(firm(h)["day"]) - int(box(h)["started"]["day"])) * GameDate.DAY_MINUTES + int(firm(h)["clock"]) - int(box(h)["started"]["minutes"])
	check(since > 600, "the night has gone: %d" % since)
	equal(type(h, ["do show version"])[1], "%s has been on for %s." % [GIVEN, CliShow.how_long(since)], "and it was on all the time")
	for pair: Array in [[1, "1 minute"], [59, "59 minutes"], [60, "1 hour"], [61, "1 hour, 1 minute"], [GameDate.DAY_MINUTES, "1 day"], [2 * GameDate.DAY_MINUTES + 125, "2 days, 2 hours, 5 minutes"]]:
		equal(CliShow.how_long(pair[0]), pair[1], "%d minutes" % pair[0])
