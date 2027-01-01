extends "res://tests/case_lab.gd"
## What is said about a sheet, and who reaches whom on it. Each kind of fault is built once, and has to be found, under its own name and only that.


func _found(h: LabHost) -> Array:
	return LabCheck.findings(h.sheet()).map(func(one: Dictionary) -> String: return str(one["what"]))


## The first thing found is this, and all three lines about it are whole and never the same twice in a row.
func _finds(h: LabHost, what: String, about: Array = []) -> void:
	var found: Array[Dictionary] = LabCheck.findings(h.sheet())
	if found.is_empty() or str(found[0]["what"]) != what:
		check(false, "expected %s, got %s" % [what, found])
		return
	for id: String in about:
		check((found[0]["about"] as Array).has(id), "%s is about %s" % [what, id])
	var before: String = ""
	for i: int in 6:
		var line: Dictionary = LabCheck.say(h.sheet())[0]
		var text: String = str(line["text"])
		check(text != before, what + ": the same line twice in a row: " + text)
		check(text != "" and not text.contains("{") and not text.contains("}") and not text.contains("  "), what + ": a gap in: " + text)
		check(line["who"] in ["jocke", "zeb"], what + ": somebody says it")
		if line["who"] == "zeb":
			check(text[0] == text[0].to_lower() or _begins_with_name(h, text), what + ": he writes without capitals: " + text)
		before = text


func _begins_with_name(h: LabHost, text: String) -> bool:
	return Array(LabCheck.hosts(h.sheet())).any(func(id: String) -> bool: return text.begins_with(h.sheet().device_name(id))) \
			or Array(h.sheet().ids()).any(func(id: String) -> bool: return text.begins_with(h.sheet().device_name(id)))


## Two computers on one cable.
func _pair(h: LabHost, a_ip: String, b_ip: String, a_mask: String = M, b_mask: String = M) -> Array[String]:
	var out: Array[String] = [at(h, a_ip, "", a_mask), at(h, b_ip, "", b_mask)]
	join(h, out[0] + "/eth0", out[1] + "/eth0")
	return out


## 10.0.1.0 - R - 10.0.2.0, and back come [a, b, r].
func _routed(h: LabHost, a_gateway: String = "10.0.1.1", b_gateway: String = "10.0.2.1") -> Array[String]:
	var r: String = put(h, "r40")
	face(h, r, 1, "10.0.1.1")
	face(h, r, 2, "10.0.2.1")
	var a: String = at(h, "10.0.1.10", a_gateway)
	var b: String = at(h, "10.0.2.10", b_gateway)
	join(h, a + "/eth0", r + "/port1")
	join(h, b + "/eth0", r + "/port2")
	return [a, b, r]


## Two routers between two computers: [a, b, r1, r2]. The routes are given as [to, via] for each.
func _two_routers(h: LabHost, first: Array, second: Array) -> Array[String]:
	var r1: String = put(h, "r40")
	var r2: String = put(h, "r40")
	face(h, r1, 1, "10.0.1.1")
	face(h, r1, 2, "10.0.12.1", M30)
	face(h, r2, 1, "10.0.12.2", M30)
	face(h, r2, 2, "10.0.2.1")
	join(h, r1 + "/port2", r2 + "/port1")
	for one: Array in [[r1, first], [r2, second]]:
		if not (one[1] as Array).is_empty():
			route(h, one[0], one[1][0], one[1][1])
	var a: String = at(h, "10.0.1.10", "10.0.1.1")
	var b: String = at(h, "10.0.2.10", "10.0.2.1")
	join(h, a + "/eth0", r1 + "/port1")
	join(h, b + "/eth0", r2 + "/port2")
	return [a, b, r1, r2]


func test_nothing_and_all_well() -> void:
	var h: LabHost = lab()
	_finds(h, "EMPTY")
	h = lab()
	_pair(h, "10.0.0.1", "10.0.0.2")
	_finds(h, "ALL_WELL")
	h = lab()
	_routed(h)
	_finds(h, "ALL_WELL")
	h = lab()
	_two_routers(h, ["10.0.2.0", "10.0.12.2"], ["10.0.1.0", "10.0.12.1"])
	_finds(h, "ALL_WELL")


func test_what_there_is_to_say_of_little() -> void:
	var h: LabHost = lab()
	put(h, "s8")
	_finds(h, "NO_COMPUTER")
	h = lab()
	var r: String = put(h, "r40")
	face(h, r, 1, "10.0.1.1")
	var a: String = at(h, "10.0.1.10", "10.0.1.1")
	join(h, a + "/eth0", r + "/port1")
	_finds(h, "ALONE", [a])
	h = lab()
	var first: Array[String] = _pair(h, "10.0.0.1", "10.0.0.2")
	var second: Array[String] = _pair(h, "10.0.0.3", "10.0.0.4")
	_finds(h, "NO_CABLE", [first[0], second[0]])
	check(_found(h).has("ALL_WELL"), "each of them works")


## Out through address translation and not in again: nothing is wrong, and it is said that it goes one way.
func test_one_way() -> void:
	var h: LabHost = lab()
	var r40: String = put(h, "r40")
	face(h, r40, 1, "10.0.1.1")
	face(h, r40, 2, "10.0.12.1", M30)
	var r5: String = put(h, "r5")
	join(h, r5 + "/wan", r40 + "/port2")
	does(h, SetInternetCommand.new(r5, "fixed", "10.0.12.2", M30, "10.0.12.1"))
	var a: String = at(h, "10.0.1.10", "10.0.1.1")
	var b: String = at(h, "192.168.0.10", "192.168.0.1")
	join(h, a + "/eth0", r40 + "/port1")
	join(h, b + "/eth0", r5 + "/lan1")
	gives(h, b, "10.0.1.10", "OK", "out")
	gives(h, a, "192.168.0.10", "NO_ROUTE", "and not in")
	_finds(h, "ONE_WAY", [a, b])


func test_one_by_itself() -> void:
	var h: LabHost = lab()
	var all: Array[String] = _pair(h, "10.0.0.1", "10.0.0.2")
	var loose: String = put(h, "s8")
	_finds(h, "LOOSE", [loose])
	check(_found(h).has("ALL_WELL"), "the rest still works")
	does(h, LabRemoveCommand.new(loose))
	does(h, SetPcAddressCommand.new(all[1], "", "", ""))
	_finds(h, "NO_IP", [all[1]])


func test_faults_on_a_computer() -> void:
	var h: LabHost = lab()
	var all: Array[String] = _pair(h, "10.0.0.1", "10.0.0.1")
	_finds(h, "DUPLICATE_IP", all)
	h = lab()
	all = _pair(h, "10.0.0.10", "10.0.0.200", M, "255.255.255.128")
	_finds(h, "MASK", all)
	h = lab()
	all = _pair(h, "10.0.1.10", "10.0.2.10")
	_finds(h, "TWO_NETWORKS", all)
	h = lab()
	all = _routed(h, "")
	_finds(h, "NO_GATEWAY", [all[0], all[2]])
	h = lab()
	all = _routed(h, "10.0.1.2")
	_finds(h, "GATEWAY_NOBODY", [all[0]])
	h = lab()
	all = _pair(h, "10.0.0.1", "10.0.0.2")
	does(h, SetPcAddressCommand.new(all[0], "10.0.0.1", M, "10.0.0.2"))
	_finds(h, "GATEWAY_HOST", all)


func test_faults_in_routes() -> void:
	var h: LabHost = lab()
	var all: Array[String] = _two_routers(h, [], ["10.0.1.0", "10.0.12.1"])
	_finds(h, "NO_ROUTE", [all[2]])
	h = lab()
	all = _two_routers(h, ["10.0.2.0", "10.0.12.2"], [])
	# From the other end it is that router that knows no way, so whoever is asked first is told of.
	check(_found(h)[0] in ["NO_RETURN_ROUTE", "NO_ROUTE"], "a way in one direction only: %s" % [_found(h)])
	check((LabCheck.findings(h.sheet())[0]["about"] as Array).has(all[3]), "it is about the router that knows no way")
	h = lab()
	all = _two_routers(h, ["10.0.2.0", "10.0.12.2"], ["10.0.1.0", "10.0.12.1"])
	face(h, all[3], 1, "10.0.12.3", "255.255.255.0")
	face(h, all[2], 2, "10.0.12.1", "255.255.255.0")
	_finds(h, "NEXT_ROUTER", [all[2]])


func test_two_routers_that_point_at_each_other() -> void:
	var h: LabHost = lab()
	var all: Array[String] = _two_routers(h, ["10.0.9.0", "10.0.12.2"], ["10.0.9.0", "10.0.12.1"])
	route(h, all[2], "10.0.2.0", "10.0.12.2")
	route(h, all[3], "10.0.1.0", "10.0.12.1")
	# A computer has an address from the network that both of them believe the other has.
	var lost: String = at(h, "10.0.9.10", "10.0.9.1")
	join(h, lost + "/eth0", all[3] + "/port3")
	check(_found(h).has("PORT_BARE"), "the port it hangs on has no address")
	gives(h, all[0], "10.0.9.10", "HOST_UNREACHABLE", "round and round")


func test_faults_in_a_switch() -> void:
	var h: LabHost = lab()
	var s: String = put(h, "s8v")
	var a: String = at(h, "10.0.0.1")
	var b: String = at(h, "10.0.0.2")
	join(h, a + "/eth0", s + "/1")
	join(h, b + "/eth0", s + "/2")
	_finds(h, "ALL_WELL")
	does(h, SetVlanCommand.new(s, 10, ""))
	access(h, s, "2", 10)
	_finds(h, "VLAN", [s, a, b])
	h = lab()
	s = put(h, "k24")
	a = at(h, "10.0.0.1")
	b = at(h, "10.0.0.2")
	join(h, a + "/eth0", s + "/1")
	join(h, b + "/eth0", s + "/2")
	_finds(h, "ALL_WELL")
	does(h, SetPortsShutCommand.new(s, ["2"], true))
	_finds(h, "PORT_SHUT", [s])
	h = lab()
	s = put(h, "s8")
	var t: String = put(h, "s8")
	a = at(h, "10.0.0.1")
	join(h, a + "/eth0", s + "/1")
	for port: String in ["7", "8"]:
		join(h, s + "/" + port, t + "/" + port)
	_finds(h, "LOOP", [s, t])


func test_asking_for_an_address() -> void:
	var h: LabHost = lab()
	var s: String = put(h, "s8v")
	var r: String = put(h, "r8")
	var a: String = put(h, "pc")
	join(h, a + "/eth0", s + "/1")
	join(h, s + "/8", r + "/lan1")
	_finds(h, "NO_LEASE", [a])
	does(h, SetDhcpCommand.new(r, true, "192.168.0.100", "192.168.0.150"))
	check(not _found(h).has("NO_LEASE"), "it was given one")
	does(h, SetVlanCommand.new(s, 10, ""))
	access(h, s, "1", 10)
	_finds(h, "NO_LEASE_vlan", [a])


func test_the_same_answer_as_a_ping() -> void:
	var h: LabHost = lab()
	var all: Array[String] = _two_routers(h, ["10.0.2.0", "10.0.12.2"], ["10.0.1.0", "10.0.12.1"])
	does(h, SetPcAddressCommand.new(put(h, "pc"), "10.0.1.99", M))
	var answers: Array = LabCheck.everybody(h.sheet())
	equal(answers.size(), 6, "three, each to the other two")
	for one: Dictionary in answers:
		var there: Dictionary = pinged(h, one["from"], Ip.to_text(LabCheck.address_of(h.sheet(), one["to"])))
		equal(one["code"], there["code"], "%s to %s" % [one["from"], one["to"]])
		equal(one["at"], LabCheck.where(there), "where it stopped")
	equal(answers.filter(func(one: Dictionary) -> bool: return one["code"] == "OK").size(), 2, "those with a cable")


## Sixty things: four routers in a row, each with two switches and a dozen computers.
func _full(h: LabHost) -> void:
	var routers: Array[String] = []
	for i: int in 4:
		var r: String = put(h, "r40")
		routers.append(r)
		face(h, r, 1, "10.0.%d.1" % i)
		if i > 0:
			face(h, r, 2, "10.1.%d.2" % i, M30)
			face(h, routers[i - 1], 3, "10.1.%d.1" % i, M30)
			join(h, r + "/port2", routers[i - 1] + "/port3")
			for before: int in i:
				route(h, r, "10.0.%d.0" % before, "10.1.%d.1" % i)
	for i: int in 3:
		for after: int in range(i + 1, 4):
			route(h, routers[i], "10.0.%d.0" % after, "10.1.%d.2" % (i + 1))
	for i: int in 4:
		var s: Array[String] = [put(h, "s8v"), put(h, "s8v")]
		join(h, routers[i] + "/port1", s[0] + "/8")
		join(h, s[0] + "/7", s[1] + "/7")
		for n: int in 12:
			var pc: String = at(h, "10.0.%d.%d" % [i, 10 + n], "10.0.%d.1" % i)
			join(h, pc + "/eth0", "%s/%d" % [s[n / 6], n % 6 + 1])


func test_sixty() -> void:
	var h: LabHost = lab()
	h.begin_step()
	_full(h)
	h.end_step()
	equal(h.sheet().ids().size(), 60, "a full sheet")
	says_no(h, LabAddCommand.new("pc", 1, 1), "LAB_FULL", "one more")
	var started: int = Time.get_ticks_usec()
	var all: LabCheck = LabCheck.begin(h.sheet())
	var begun: int = Time.get_ticks_usec() - started
	var longest: int = 0
	var shares: int = 0
	var ready: bool = false
	while not ready:
		var from: int = Time.get_ticks_usec()
		ready = all.go_on(4000)
		longest = maxi(longest, Time.get_ticks_usec() - from)
		shares += 1
	var whole: int = Time.get_ticks_usec() - started
	equal(all.answers.size(), 48 * 47, "everybody to everybody")
	equal(all.answers.filter(func(one: Dictionary) -> bool: return one["code"] != "OK").size(), 0, "all of them")
	started = Time.get_ticks_usec()
	LabCheck.say(h.sheet())
	print("sixty: begin %.1f ms, all %.1f ms in %d shares, the longest %.1f ms, say %.1f ms, %d sent" % [begun / 1000.0, whole / 1000.0, shares, longest / 1000.0,
			(Time.get_ticks_usec() - started) / 1000.0, all.tried])
	# How long it takes says as much about the computer. How many are sent does not.
	check(all.tried <= 72, "one of each kind is enough: %d" % all.tried)


## A pair that is not sent has the answer it would have had, on sheets where all sorts of things are wrong.
func test_twins_are_twins() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var saved: int = 0
	for round_no: int in 14:
		var h: LabHost = lab()
		var r: Array[String] = [put(h, "r40"), put(h, "r40")]
		var s: Array[String] = [put(h, "s8v"), put(h, "s8v"), put(h, "s8")]
		face(h, r[0], 1, "10.0.0.1")
		face(h, r[0], 2, "10.0.12.1", M30)
		face(h, r[1], 1, "10.0.12.2", M30)
		face(h, r[1], 2, "10.0.1.1", [M, "255.255.255.128"][rng.randi() % 2])
		for one: String in [s[0], s[1]]:
			does(h, SetVlanCommand.new(one, 10, ""))
		if rng.randi() % 4 > 0:
			route(h, r[0], "10.0.1.0", "10.0.12.2")
		if rng.randi() % 3 > 0:
			route(h, r[1], "10.0.0.0", "10.0.12.1", [M, "255.255.255.128", "255.255.0.0"][rng.randi() % 3])
		if rng.randi() % 3 == 0:
			route(h, r[1], "10.0.0.128", "10.0.12.1", "255.255.255.128", 5)
		if rng.randi() % 3 == 0:
			does(h, SetReachCommand.new(r[0], 2, 1, false))
		for ends: Array in [[r[0] + "/port2", r[1] + "/port1"], [r[0] + "/port1", s[0] + "/8"], [s[0] + "/7", s[1] + "/7"], [r[1] + "/port2", s[2] + "/8"]]:
			join(h, ends[0], ends[1])
		if rng.randi() % 2 == 0:
			trunk(h, s[0], "7", 1, [10])
			trunk(h, s[1], "7", [1, 10][rng.randi() % 2], [])
		if rng.randi() % 4 == 0:
			join(h, s[1] + "/6", s[2] + "/6")
		for i: int in 13:
			var side: int = [0, 0, 0, 1, 1, 1, 2, 2, 2, 0, 1, 2, 2][i]
			var third: int = 1 if side == 2 else 0
			var pc: String = put(h, "pc")
			does(h, SetPcAddressCommand.new(pc, "10.0.%d.%d" % [third, 20 + i + 128 * (rng.randi() % 2) - (1 if rng.randi() % 9 == 0 else 0)], [M, M, M, "255.255.255.128"][rng.randi() % 4], ""))
			var port: String = str(1 + [0, 1, 2, 0, 1, 2, 0, 1, 2, 3, 3, 3, 4][i])
			var its: Dictionary = device(h, pc)["ports"]["eth0"]
			if rng.randi() % 5 > 0:
				h.submit(SetPcAddressCommand.new(pc, its["ip"], its["mask"], "10.0.%d.1" % third))
			join(h, pc + "/eth0", s[side] + "/" + port)
			if side < 2 and rng.randi() % 5 == 0:
				access(h, s[side], port, 10)
		check(not LabCheck.say(h.sheet()).is_empty(), "sheet %d: there is always something to say" % round_no)
		var short: LabCheck = LabCheck.begin(h.sheet())
		var whole: LabCheck = LabCheck.begin(h.sheet(), true)
		while not short.go_on(1000000) or not whole.go_on(1000000):
			pass
		saved += whole.tried - short.tried
		for at_no: int in whole.answers.size():
			if short.answers[at_no] != whole.answers[at_no]:
				check(false, "sheet %d: %s is %s" % [round_no, short.answers[at_no], whole.answers[at_no]])
	check(saved > 200, "and it does save something: %d" % saved)
