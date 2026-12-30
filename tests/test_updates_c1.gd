extends "res://tests/case_care.gd"
## Updates and restarts on a computer: sim/pc_care.gd. The first one is the yellow box in the saw house.

const SAW := "m_saw"


func patched(h: GameHost, id: String) -> Array:
	return [device(h, id)["patch"], device(h, id)["restart"]]


func at_the_mill() -> GameHost:
	var h: GameHost = at(5)
	go(h, "mill")
	return h


func mill_paper(h: GameHost) -> String:
	for one: Dictionary in firm(h)["errands"]["papers"]:
		if str(one["id"]) == "care_mill":
			return str(one["state"])
	return ""


func test_the_yellow_box_is_an_update_and_a_restart() -> void:
	var h: GameHost = at_the_mill()
	equal([c(h)["yellow_box"], mill_paper(h)], [true, "open"], "the box is there")
	var clock: int = int(firm(h)["clock"])
	does(h, InstallUpdateCommand.new(SAW))
	equal(int(firm(h)["clock"]) - clock, 25, "how long it takes")
	equal([patched(h, SAW), c(h)["yellow_box"], mill_paper(h)], [[1, true], true, "open"], "installed, and it waits for a restart")
	h = reloaded(h)
	equal(patched(h, SAW), [1, true], "the save knows that it waits")
	var again: Dictionary = h.submit(InstallUpdateCommand.new(SAW))
	refused(again, "ALREADY", "installed twice")
	check(str(again["text"]).contains("Restart"), "it says what is left to do: " + str(again["text"]))
	clock = int(firm(h)["clock"])
	does(h, RestartPcCommand.new(SAW))
	equal(int(firm(h)["clock"]) - clock, 4, "a restart is short")
	equal([patched(h, SAW), c(h)["yellow_box"], mill_paper(h)], [[1, false], false, "done"], "the box is gone")
	refused(h.submit(InstallUpdateCommand.new(SAW)), "ALREADY", "there is nothing more to install")
	reloaded(h)
	equal((firm(h)["errands"]["owed"] as Array).filter(func(one: Dictionary) -> bool: return one["id"] == "care_mill").size(), 1, "Rolf pays once")
	check((c(h)["lines"]["rolf"] as Array).has("yellow/you_done"), "Rolf can be told")


func test_a_restart_alone_takes_nothing_away() -> void:
	var h: GameHost = at_the_mill()
	does(h, RestartPcCommand.new(SAW))
	equal([patched(h, SAW), c(h)["yellow_box"], mill_paper(h)], [[0, false], true, "open"], "the box is back when the computer is")


## The update comes over the internet, and is asked for by name. Whatever stops it is what stops any other connection.
func test_it_has_to_be_fetched() -> void:
	var h: GameHost = at_the_mill()
	var was: Dictionary = device(h, SAW)
	var ip: String = str(was["ports"]["eth0"]["ip"])
	var gateway: String = str(was["gateway"])
	var dns: String = str(was["dns"])
	for wrong: Array in [["", dns, "no gateway"], [gateway, "", "no DNS server"], [gateway, "192.168.0.99", "a DNS server that is not there"]]:
		does(h, SetPcAddressCommand.new(SAW, ip, "255.255.255.0", wrong[0], wrong[1]))
		_is_stopped(h, str(wrong[2]))
	does(h, SetPcAddressCommand.new(SAW, ip, "255.255.255.0", gateway, dns))
	var end: String = h._sim.peer_of("m_router/wan")
	unplug(h, "m_router/wan")
	_is_stopped(h, "the router has no internet")
	cable(h, "m_router/wan", end)
	does(h, InstallUpdateCommand.new(SAW))
	unplug(h, "m_router/wan")
	does(h, RestartPcCommand.new(SAW))
	equal(patched(h, SAW), [1, false], "a restart needs no internet")


## Without its cable a computer that gets its address from the network has no name server either. What is said is that the cable is out.
func test_without_a_cable_it_says_so() -> void:
	var h: GameHost = at(3)
	drive_to_clinic(h)
	var end: String = h._sim.peer_of("k_rec/eth0")
	unplug(h, "k_rec/eth0")
	var reply: Dictionary = h.submit(InstallUpdateCommand.new("k_rec"))
	refused(reply, "NO_UPDATE_SERVER", "no cable")
	equal(reply["text"], "No network connection. Plug the cable back in before running the update.", "in plain words")
	equal([reply["connect"]["code"], reply["connect"]["fail_device"]], ["NO_LINK", "k_rec"], "and Why shows the same place")
	cable(h, "k_rec/eth0", end)
	for id: String in h.get_state()["devices"]:
		for net: RouterNet in h._sim.dev(id).nets:
			net.dhcp_on = false
	unplug(h, "k_rec/eth0")
	cable(h, "k_rec/eth0", end)
	reply = h.submit(InstallUpdateCommand.new("k_rec"))
	refused(reply, "NO_UPDATE_SERVER", "no address")
	check(str(reply["text"]).begins_with("No network connection. The reception PC has no IP address."), "with its cable in it is the address: " + str(reply["text"]))


func _is_stopped(h: GameHost, what: String) -> void:
	var before: String = JSON.stringify(h.to_save())
	var reply: Dictionary = h.submit(InstallUpdateCommand.new(SAW))
	refused(reply, "NO_UPDATE_SERVER", what)
	var way: Dictionary = reply.get("connect", {})
	check(str(way.get("code", "OK")) != "OK" and not str(reply["text"]).contains("{"), "%s: why, and in words: %s" % [what, str(reply["text"])])
	equal(way.get("code", ""), h._sim.connect_name(SAW, "uppdatering.example", 443)["code"], what + ": the same as anybody finds who tries it")
	equal(JSON.stringify(h.to_save()), before, what + ": nothing has changed")


## Birgitta's computer goes down for a moment, and Eva has a patient's records open from it.
func test_a_restart_at_the_clinic_is_noticed() -> void:
	var h: GameHost = at(3)
	drive_to_clinic(h)
	var reply: Dictionary = does(h, InstallUpdateCommand.new("k_rec"))
	check(not reply.has("cut"), "installing disturbs nobody")
	reply = does(h, RestartPcCommand.new("k_rec"))
	equal(reply.get("cut", []), ["journal", "rec_out"], "what went off without anybody having been told")
	check(not reply.has("back"), "one thing is said, not two")
	check((h._sim.firm.clinic.cut as Array).all(func(one: Dictionary) -> bool: return bool(one["back"])), "and it works again")
	equal((h._sim.firm.clinic.cut as Array).filter(func(one: Dictionary) -> bool: return one["thing"] == "journal" and int(one["day"]) == int(firm(h)["day"])).size(), 1, "it is written down")
	reply = does(h, RestartPcCommand.new("k_rec"))
	check(not reply.has("cut"), "nobody says it twice in one evening")
	reloaded(h)
	check(ClinicOutage.off(h._sim).is_empty(), "nothing is off afterwards")


func test_whoever_asks_first_disturbs_nobody() -> void:
	var h: GameHost = at(3)
	drive_to_clinic(h)
	var before: int = h._sim.firm.clinic.cut.size()
	does(h, AskPauseCommand.new(true))
	does(h, InstallUpdateCommand.new("k_treat"))
	var reply: Dictionary = does(h, RestartPcCommand.new("k_treat"))
	check(not reply.has("cut"), "they knew")
	equal(h._sim.firm.clinic.cut.size(), before, "nothing is written down")
	check(h._sim.firm.clinic.paused_off, "and it was no pause for nothing")


## No firewall is switched on by it: the same doors answer as before, to the same people.
func test_nothing_else_is_changed_by_it() -> void:
	var h: GameHost = at(3)
	drive_to_clinic(h)
	var before: Dictionary = {}
	for from: String in ["k_treat", "k_guest", "k_card"]:
		for port: int in [8400, 445, 5900]:
			before[[from, port]] = h._sim.connect_port(from, h._sim.port_address("k_rec/eth0"), port)["code"]
	equal(before[["k_treat", 445]], "OK", "shared files answer")
	var settings: Dictionary = device(h, "k_rec")
	does(h, InstallUpdateCommand.new("k_rec"))
	does(h, RestartPcCommand.new("k_rec"))
	for one: Array in before:
		equal(h._sim.connect_port(one[0], h._sim.port_address("k_rec/eth0"), one[1])["code"], before[one], str(one))
	settings["patch"] = 1
	same(device(h, "k_rec"), settings, "k_rec")


func test_which_computers_get_updates() -> void:
	var h: GameHost = at(3)
	does(h, InstallUpdateCommand.new("pc1"))
	does(h, RestartPcCommand.new("pc1"))
	equal(patched(h, "pc1"), [1, false], "our own")
	drive_to_clinic(h)
	for id: String in ["k_xray", "k_card", "k_guest", "k_router"]:
		for command: NetCommand in [InstallUpdateCommand.new(id), RestartPcCommand.new(id)]:
			var reply: Dictionary = h.submit(command)
			check(not bool(reply["ok"]) and not str(reply["text"]).contains("{"), "%s of %s is refused: %s" % [command.type_name(), id, str(reply)])
	check(str(h.submit(InstallUpdateCommand.new("k_xray"))["text"]).contains("Corvane"), "whose rule it is")
	refused(at(1).submit(InstallUpdateCommand.new("pc1", "disc")), "BAD_VALUE", "no other way than over the network", "from")


## Whoever has been in the saw house before the box came has nothing to be rung about.
func test_updated_before_anybody_asked() -> void:
	var h: GameHost = at(4)
	go(h, "mill")
	does(h, InstallUpdateCommand.new(SAW))
	does(h, RestartPcCommand.new(SAW))
	end_day(h)
	go(h, "garage")
	finish_alone(h)
	come_to(h, "papers")
	equal([mill_paper(h), c(h)["yellow_box"]], ["", false], "no paper and no box")


## What Rolf reads aloud is the line that the box lay over, and nobody tells him twice that it is gone.
func test_rolf_reads_the_line_on_the_screen() -> void:
	var window: OrderWindow = OrderWindow.new()
	for day: int in 12:
		var shown: Array = window._orders_of(day).back()
		equal(CareTalk.last_order(day), shown.slice(1, 5), "day %d" % day)
	window.free()
	var h: GameHost = at_the_mill()
	does(h, InstallUpdateCommand.new(SAW))
	does(h, RestartPcCommand.new(SAW))
	var last: Array = CareTalk.last_order(int(firm(h)["day"]))
	var said: String = str(say(h, "rolf", "yellow/you_done")["text"])
	check(said.contains(str(last[2]).trim_suffix(" m")) and said.contains(str(last[3])) and not said.contains("{"), said)
	check(not (c(h)["lines"]["rolf"] as Array).has("yellow/you_done"), "it is said once")
