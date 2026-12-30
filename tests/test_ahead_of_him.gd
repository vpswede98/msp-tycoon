extends "res://tests/case_firm.gd"
## The first evenings, by somebody who runs ahead: what is right already is never called wrong, he
## praises only what is as it should be, and says all that is wrong at once.

const Calendar := preload("res://ui/sheets/calendar_sheet.gd")
const M := "255.255.255.0"


func _friend() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string("res://data/friend.json")) as Dictionary


func _jocke(h: GameHost) -> void:
	var wanted: Dictionary = _friend()[Guide.pc2_plan(h.get_state())] as Dictionary
	if not Guide.pc2_matches(h.get_state(), wanted):
		pc(h, "pc2", wanted["ip"], wanted["mask"], wanted["gateway"])


func _bench(h: GameHost) -> void:
	_jocke(h)
	cable(h, "pc1/eth0", "switch/1")
	cable(h, "pc2/eth0", "switch/2")
	pc(h, "pc1", "192.168.1.10")
	ping(h, "pc1", "192.168.1.20")
	cable(h, "router/eth0", "switch/3")
	router(h, "eth0", "192.168.1.1")
	ping(h, "pc1", "192.168.1.1")
	unplug(h, "pc2/eth0")
	cable(h, "pc2/eth0", "router/eth1")
	_jocke(h)
	router(h, "eth1", "192.168.2.1")
	pc(h, "pc1", "192.168.1.10", "255.255.255.0", "192.168.1.1")
	equal(ping(h, "pc1", "192.168.2.20")["code"], "OK", "the bench works")


func _seen(h: GameHost, key: String) -> void:
	check(bool(h.submit(NoteSeenCommand.new(key))["ok"]), "noting %s is accepted" % key)


func _data(name: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string("res://data/%s.json" % name)) as Dictionary


func _up_to_the_ping(h: GameHost) -> void:
	_bench(h)
	_seen(h, "micke_mail")
	fibre(h)
	buy(h)
	cable(h, "fibre/lan", "router5/wan")
	unplug(h, "router/eth0")
	cable(h, "switch/3", "router5/lan1")
	unplug(h, "pc2/eth0")
	cable(h, "pc2/eth0", "switch/2")
	_jocke(h)


func _lines(h: GameHost) -> FriendLines:
	return FriendLines.new(h.get_state(), _friend(), _data("isp"), _data("letters"), {})


func _goes(h: GameHost, held: String) -> Array:
	var target: Dictionary = Guide.held_target(h.get_state(), held)
	if target.is_empty():
		return []
	return target["to"] if (target["from"] as Array).has(held) else target["from"]


func test_a_cable_before_its_turn_is_right() -> void:
	var h: GameHost = host()
	equal(Guide.step(h.get_state()), "cable_pc1", "his own PC is first")
	for held: String in ["pc1/eth0", "pc2/eth0", "router/eth0", "router/eth1"]:
		check(_goes(h, held).has("switch/1"), "a cable from %s can go in the switch at once" % held)
		equal(_lines(h).in_hand(held).contains("put it away"), false, "and nobody asks for it to be put away")
	equal(_lines(h).in_hand("pc2/eth0"), "The cable in your hand comes from PC-2, Jocke's PC. Click any free port on the switch to plug it in.", "the card says where it goes")
	equal(_goes(h, "switch/5"), ["pc1/eth0"], "from the switch it goes to the PC that comes first")
	cable(h, "pc2/eth0", "switch/2")
	cable(h, "router/eth0", "switch/3")
	equal(Guide.step(h.get_state()), "cable_pc1", "what is in stays in, and his own PC is still next")
	cable(h, "pc1/eth0", "switch/1")
	equal(Guide.step(h.get_state()), "address_pc1", "then the cables are done")
	equal(_goes(h, "switch/5"), [], "nothing is left for one more")
	check(_lines(h).in_hand("switch/5").contains("Right click to put it away"), "so that one is put away")


func test_the_cable_in_the_hand_when_a_plug_is_pulled() -> void:
	var h: GameHost = host()
	_bench(h)
	_seen(h, "micke_mail")
	fibre(h)
	buy(h)
	equal(_goes(h, "fibre/lan"), ["router5/wan"], "the fibre goes in the router")
	cable(h, "fibre/lan", "router5/wan")
	check((_goes(h, "router5/lan1") as Array).has("switch/2"), "a new cable from the router goes in the switch, not in a plug that is in use")
	unplug(h, "router/eth0")
	equal(_goes(h, "switch/3"), ["router5/lan1"], "the plug pulled out of the old router goes in the new one")
	equal(_lines(h).in_hand("switch/3"), "The cable in your hand comes from port 3 on the switch. Click port 1 on the new router to plug it in.", "in words")


func test_he_praises_only_what_is_right() -> void:
	var h: GameHost = host()
	cable(h, "pc1/eth0", "switch/1")
	cable(h, "pc2/eth0", "switch/2")
	_jocke(h)
	pc(h, "pc1", "192.168.1.10")
	equal(_lines(h).answered(ping(h, "pc1", "192.168.1.20"), "pc1"), str(_friend()["ping"]["OK"]), "his PC answered")
	check(_lines(h).answered(ping(h, "pc1", "192.168.1.10"), "pc1").contains("your own address, 192.168.1.10"), "his own address is no news")
	pc(h, "pc1", "192.168.1.20")
	check(_lines(h).answered(ping(h, "pc1", "192.168.1.20"), "pc1").contains("You have my address, 192.168.1.20"), "nor is it when it is Jocke's")


func test_a_name_that_answers_from_the_wrong_place() -> void:
	var h: GameHost = at("micke")
	var name: String = str(firm(h)["customers"]["micke"]["host_name"])
	var ping: Dictionary = {"code": "OK", "target": name, "name": name, "resolved": "203.0.113.200", "port": 0}
	equal(Guide.odd_answer(h.get_state(), ping, "pc1"), {"about": "name_elsewhere", "who": "micke"}, "an address that is not ours")
	check(_lines(h).answered(ping, "pc1").contains("203.0.113.200"), "and he names it")
	ping["resolved"] = str(Guide.own_addresses(h.get_state())[0])
	check(not _lines(h).answered(ping, "pc1").contains("isn't our address"), "ours is ours")


func test_all_that_is_wrong_is_said_once() -> void:
	var h: GameHost = host()
	cable(h, "pc1/eth0", "switch/1")
	cable(h, "pc2/eth0", "switch/2")
	_jocke(h)
	pc(h, "pc1", "192.168.1.20", "255.255.0.0")
	check(_lines(h).step(Guide.step(h.get_state()), "say").contains("mask"), "the same address, and the mask as well")
	pc(h, "pc1", "10.0.0.7", "255.0.0.0")
	var line: String = _lines(h).step(Guide.step(h.get_state()), "say")
	check(line.contains("192.168.1") and line.contains(M), "the network and the mask: " + line)
	pc(h, "pc1", "192.168.1.77", "255.255.0.0")
	equal(Guide.step(h.get_state()), "wrong_mask_pc1", "only the mask is left")
	check(not "\n".join(_lines(h).note("wrong_mask_pc1")).contains("me "), "and the note asks for nothing else")


## 10.0.0.7 worked, then 192.168.1.77 with a wide mask: he was sent back to 10.0.0.
func test_no_more_is_asked_for_than_needed() -> void:
	var h: GameHost = host()
	cable(h, "pc1/eth0", "switch/1")
	cable(h, "pc2/eth0", "switch/2")
	cable(h, "router/eth0", "switch/3")
	_jocke(h)
	router(h, "eth0", "10.0.0.1")
	pc(h, "pc1", "192.168.1.77", "255.255.0.0")
	ping(h, "pc1", "192.168.1.20")
	equal(Guide.step(h.get_state()), "pc1_too_wide", "the mask reaches into the network he moves to")
	equal("\n".join(_lines(h).note("pc1_too_wide")), "mask  255.255.255.0", "the mask is all that is asked for")
	check(not _lines(h).step("pc1_too_wide", "say").contains("10.0.0"), "and not the address he came from")
	pc(h, "pc1", "192.168.1.77")
	check(Guide.step(h.get_state()) != "pc1_too_wide", "with that it is over")


func test_a_gateway_that_is_set_and_wrong() -> void:
	var h: GameHost = host()
	_bench(h)
	pc(h, "pc1", "192.168.1.10", M, "192.168.1.99")
	var state: Dictionary = h.get_state()
	state["jobs"] = [true, true, false]
	equal(Guide.step(state), "gateway_pc1", "the gateway is next")
	var lines := FriendLines.new(state, _friend(), _data("isp"), _data("letters"), {})
	check(lines.step("gateway_pc1", "say").contains("192.168.1.99"), "he sees the one that is there")


func test_the_old_router_is_only_in_the_way_when_it_is() -> void:
	var h: GameHost = host()
	_bench(h)
	_seen(h, "micke_mail")
	fibre(h)
	buy(h)
	router(h, "eth0", "192.168.1.254")
	cable(h, "fibre/lan", "router5/wan")
	cable(h, "router5/lan1", "switch/5")
	h.submit(SetRouterLanCommand.new("router5", "10.20.30.1", M))
	unplug(h, "pc2/eth0")
	cable(h, "pc2/eth0", "switch/2")
	_jocke(h)
	equal(Guide.step(h.get_state()), "pc1_to_router", "192.168.1.254 is in nobody's way, and the router keeps its own address")
	var note: String = "\n".join(_lines(h).note("pc1_to_router"))
	check(note.contains("me  10.20.30. and") and note.contains("gateway  10.20.30.1"), note)
	pc(h, "pc1", "10.20.30.50", M, "10.20.30.1")
	check(not Guide.step(h.get_state()) in ["pc1_to_router", "old_router_left", "router_inside", "router_still_factory"], "one walk was enough: " + Guide.step(h.get_state()))


func test_his_pc_in_a_switch_that_leads_nowhere() -> void:
	var h: GameHost = host()
	_up_to_the_ping(h)
	check(Guide.step(h.get_state()) != "cable_pc2_back", "his cable is back")
	buy(h, "s8")
	unplug(h, "pc2/eth0")
	equal(_lines(h).words_key(Guide.step(h.get_state())), "cable_pc2_loose", "a loose cable is not in the old router")
	cable(h, "pc2/eth0", "switch8/3")
	equal(Guide.step(h.get_state()), "cable_pc2_back", "he can't reach anything from there")
	check(_lines(h).step("cable_pc2_back", "say").contains("can't reach anything"), "and says so")
	cable(h, "switch8/1", "switch/8")
	check(Guide.step(h.get_state()) != "cable_pc2_back", "with a cable between the two switches he can")


func test_a_name_nobody_has_asked_for_is_not_asked_again() -> void:
	var h: GameHost = at("micke")
	var state: Dictionary = h.get_state()
	(state["firm"]["seen"] as Dictionary).erase("no_dns")
	var lines := FriendLines.new(state, _friend(), _data("isp"), _data("letters"), {})
	equal(lines.words_key("ping_name_again"), "ping_name_first", "the name server was typed in early")
	check(not lines.step("ping_name_again", "say").contains("again") and lines.step("ping_name_again", "say").contains("name server"), "what it is gets said anyway")


func test_the_name_on_the_note_is_taken() -> void:
	var h: GameHost = at("micke")
	check(machine(h, "Gittan's machine", "192.168.1.77", 64, 2) != "", "a name with an apostrophe")


func test_the_calendar_knows_no_more_than_the_player() -> void:
	var sent: Dictionary = {"customer": "micke", "sent_day": 20, "due_day": 24, "paid_day": -1}
	equal(Calendar.notes_of({"day": 20, "invoices": [sent]}), {}, "nobody has said when he pays")
	sent["paid_day"] = 24
	equal(Calendar.notes_of({"day": 24, "invoices": [sent]}), {24: PackedStringArray(["Micke pays"])}, "then it is known")
	for visit: Dictionary in [{"state": "coming", "day": 13}, {"state": "here", "day": 13}, {"state": "gone", "day": 14}]:
		equal(Calendar.notes_of({"day": 13, "visit": visit}), {13: PackedStringArray(["Micke comes"])}, "the evening he came stays where it was: " + str(visit["state"]))


## The evening the server stands there, with everything before it done.
func _server_evening(h: GameHost) -> Dictionary:
	var state: Dictionary = h.get_state()
	state["jobs"] = [true, true, true]
	state["firm"]["online"] = [true, true, true, true]
	state["firm"]["seen"][Guide.REPLY_KEY + "9"] = true
	return state


func _at(state: Dictionary) -> FriendLines:
	return FriendLines.new(state, _friend(), _data("isp"), _data("letters"), {})


## Its own address on the server: he pinged himself for ever and was praised for it.
func test_a_server_with_an_address_that_is_taken() -> void:
	var h: GameHost = host()
	online(h)
	server(h, "192.168.1.10")
	var state: Dictionary = _server_evening(h)
	equal(Guide.step(state), "server_same_address", "PC-1 has 192.168.1.10 too")
	var say: String = _at(state).step("server_same_address", "say")
	check(say.contains("as your PC: 192.168.1.10") and not say.contains("give it 192.168.1.10 "), "he says who, and gives another: " + say)
	does(h, SetServerAddressCommand.new("192.168.1.5", M, "192.168.1.1"))
	equal(Guide.step(_server_evening(h)), "ping_server", "then it can be pinged")


func test_a_server_in_a_switch_that_leads_nowhere() -> void:
	var h: GameHost = host()
	online(h)
	server(h)
	buy(h, "s8")
	unplug(h, "server/eth0")
	cable(h, "server/eth0", "switch8/2")
	var state: Dictionary = _server_evening(h)
	equal(Guide.step(state), "cable_server", "nobody can reach it there")
	check(_at(state).step("cable_server", "where").contains("small switch"), "and the card names the switch")
	equal(Guide.targets(state).get("from", []), ["switch8/2"], "the plug to pull is marked")
	cable(h, "switch8/1", "switch/8")
	equal(Guide.step(_server_evening(h)), "ping_server", "joined to the big one it will do")
