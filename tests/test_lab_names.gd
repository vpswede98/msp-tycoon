extends "res://tests/case_lab.gd"
## A student's homework: an office and a warehouse with a router each and a route between them, a web page by its name, and guests who are kept out. What
## is said when the name can't be looked up goes on from where the question stopped, and the two in the corner begin with what was just tried.

const PAGE := "www.firm.example"
const SERVER := "192.168.10.10"


## Everything works by address. The names are only known in the office, until somebody tells R2.
func _homework(h: LabHost, server_gateway: String = "192.168.10.1") -> Dictionary:
	var n: Dictionary = {"r1": put(h, "r40", "R1"), "r2": put(h, "r40", "R2"), "s1": put(h, "s8", "S1"), "s2": put(h, "s8", "S2")}
	face(h, n["r1"], 1, "192.168.10.1")
	face(h, n["r1"], 2, "192.168.50.1")
	face(h, n["r1"], 3, "10.0.0.1", M30)
	face(h, n["r2"], 1, "10.0.0.2", M30)
	face(h, n["r2"], 2, "192.168.20.1")
	route(h, n["r1"], "192.168.20.0", "10.0.0.2")
	route(h, n["r2"], "192.168.10.0", "10.0.0.1")
	route(h, n["r2"], "192.168.50.0", "10.0.0.1")
	does(h, SetDhcpCommand.new(n["r1"], true, "192.168.10.100", "192.168.10.150", 1))
	does(h, SetDhcpCommand.new(n["r1"], true, "192.168.50.100", "192.168.50.150", 2))
	does(h, SetDhcpCommand.new(n["r2"], true, "192.168.20.100", "192.168.20.150", 2))
	does(h, LabNameServerCommand.new(n["r1"], SERVER))
	does(h, SetReachCommand.new(n["r1"], 2, 1, false))
	join(h, n["r1"] + "/port1", n["s1"] + "/1")
	join(h, n["r1"] + "/port3", n["r2"] + "/port1")
	join(h, n["r2"] + "/port2", n["s2"] + "/1")
	n["server"] = serving(h, SERVER, server_gateway, ["web", "names"], {PAGE: SERVER})
	join(h, n["server"] + "/eth0", n["s1"] + "/4")
	for one: Array in [["pc1", "PC-1", "s1", 2], ["pc3", "PC-3", "s2", 2], ["pc4", "PC-4", "s2", 3]]:
		n[one[0]] = put(h, "pc", one[1])
		join(h, n[one[0]] + "/eth0", "%s/%d" % [n[one[2]], one[3]])
	n["guest"] = put(h, "laptop", "Laptop-1")
	join(h, n["guest"] + "/eth0", n["r1"] + "/port2")
	return n


func _page(h: LabHost, from: String, to: String = PAGE) -> Dictionary:
	var result: Dictionary = does(h, ConnectCommand.new(from, to, 80, "tcp"))["connect"]
	filled(result, "a page")
	return result


func _has(text: String, parts: Array, label: String) -> void:
	for part: String in parts:
		check(text.contains(part), "%s says %s: %s" % [label, part, text])


func _has_not(text: String, parts: Array, label: String) -> void:
	for part: String in parts:
		check(not text.contains(part), "%s doesn't say %s: %s" % [label, part, text])


func _why(result: Dictionary) -> String:
	return str(result["plain"]) + " " + str(result["check"])


## Everything the two of them say when they are asked this many times: one string for each time.
func _asked(h: LabHost, times: int) -> PackedStringArray:
	var out := PackedStringArray()
	for i: int in times:
		var said: Array[Dictionary] = LabCheck.answer(h.sheet())
		for line: Dictionary in said:
			check(line["text"] != "" and not line["text"].contains("{") and not line["text"].contains("  "), "a gap in: " + line["text"])
		out.append(" / ".join(said.map(func(line: Dictionary) -> String: return "%s: %s" % [line["who"], line["text"]])))
	return out


# ---------------------------------------------------------------------------
# Why?

func test_a_router_that_was_told_of_no_name_server() -> void:
	var h: LabHost = lab()
	var n: Dictionary = _homework(h)
	equal(str(_page(h, n["pc1"])["code"]), "OK", "in the office the page opens")
	var result: Dictionary = _page(h, n["pc3"])
	equal(str(result["code"]), "DNS_NO_ANSWER", "and in the warehouse it doesn't")
	var last: String = str(result["forward"][-1]["what"])
	_has_not(last, ["internet"], "the last stop")
	_has(last, ["name server"], "the last stop")
	_has(_why(result), ["R2", "Its name server", SERVER, "Server-1", "PC-3", "Ask again"], "why")
	_has_not(_why(result), ["ping", "Ping", "at all"], "why")


## The name server is typed in, and PC-3 still asks the one it was told of before.
func test_settings_from_before() -> void:
	var h: LabHost = lab()
	var n: Dictionary = _homework(h)
	does(h, LabNameServerCommand.new(n["r2"], SERVER))
	var result: Dictionary = _page(h, n["pc3"])
	if str(result["code"]) != "OK":  # a router that asks for the others answers it now
		_has(_why(result), ["PC-3", "R2", "Ask again", SERVER], "why")
		_has_not(str(result["forward"][-1]["what"]), ["internet", "Nobody has told"], "the last stop")
	does(h, RenewAddressCommand.new(n["pc3"]))
	equal(str(_page(h, n["pc3"])["code"]), "OK", "asked again, it opens")


## What stopped the question is what is told of, in the words of that.
func test_the_question_is_stopped_on_the_way() -> void:
	var h: LabHost = lab()
	var n: Dictionary = _homework(h)
	var guest: Dictionary = _page(h, n["guest"])
	# It was told to ask the office, and is kept out of there.
	equal(str(guest["cause"]), "BLOCKED_BETWEEN_NETWORKS", "the guest is kept out")
	_has(_why(guest), ["R1", PAGE, SERVER], "why the guest gets nothing")
	_has_not(_why(guest), ["Ping", "ping ", "is a name server", "at all"], "why the guest gets nothing")
	h = lab()
	n = _homework(h, "192.168.10.254")
	does(h, LabNameServerCommand.new(n["r2"], SERVER))
	does(h, RenewAddressCommand.new(n["pc3"]))
	var lost: Dictionary = _page(h, n["pc3"])
	equal(str(lost["code"]), "DNS_NO_ANSWER", "the answer never gets out of the office")
	_has(_why(lost), ["gateway", "Server-1"], "why the answer is lost")
	_has_not(_why(lost), ["Ping", "ping ", "at all"], "why the answer is lost")


func test_somebody_who_is_no_name_server() -> void:
	var h: LabHost = lab()
	var n: Dictionary = _homework(h)
	does(h, SetPcAddressCommand.new(n["pc1"], "192.168.10.20", M, "192.168.10.1", "192.168.10.30"))
	var other: String = serving(h, "192.168.10.30", "192.168.10.1", ["web"])
	join(h, other + "/eth0", n["s1"] + "/5")
	var result: Dictionary = _page(h, n["pc1"])
	_has(_why(result), ["Server-2", "Name server", SERVER], "why")
	_has_not(_why(result), ["Ping", "ping "], "why")
	does(h, SetPcAddressCommand.new(n["pc1"], "192.168.10.20", M, "192.168.10.1", ""))
	result = _page(h, n["pc1"])
	equal(str(result["code"]), "NO_DNS_SERVER", "nobody to ask")
	_has(_why(result), ["PC-1", SERVER, "Server-1"], "why")


## With nobody who knows the name, no server is named that would not help.
func test_nobody_knows_the_name() -> void:
	var h: LabHost = lab()
	var n: Dictionary = _homework(h)
	var result: Dictionary = _page(h, n["pc3"], "shop.example")
	_has_not(_why(result), [SERVER, "Server-1"], "why")
	_has(_why(result), ["R2"], "why")


# ---------------------------------------------------------------------------
# What the page says of how it was found

func test_a_page_by_its_name_says_who_knew_it() -> void:
	var h: LabHost = lab()
	var n: Dictionary = _homework(h)
	_has(LabNames.looked_up(h.sheet(), _page(h, n["pc1"])), [PAGE, SERVER, "Server-1"], "the lookup")
	equal(LabNames.looked_up(h.sheet(), _page(h, n["pc1"], SERVER)), "", "by its address nothing is looked up")
	equal(LabNames.looked_up(h.sheet(), _page(h, n["pc3"])), "", "and a question that failed is all there is to see")


# ---------------------------------------------------------------------------
# The two in the corner

func test_what_was_just_tried_comes_first() -> void:
	var h: LabHost = lab()
	var n: Dictionary = _homework(h)
	_page(h, n["pc3"])
	var said: PackedStringArray = _asked(h, 3)
	for i: int in said.size():
		_has(said[i], ["R2"], "asked %d times" % (i + 1))
		_has_not(said[i], ["Laptop-1"], "asked %d times" % (i + 1))
	_has(" ".join(said), [PAGE, "Its name server", SERVER], "all they said")
	# The same for an address that somebody is kept out from, which is otherwise the last thing to say.
	does(h, PingCommand.new(n["guest"], SERVER))
	_has(_asked(h, 1)[0], ["Laptop-1", "R1"], "the guest was tried")


## Also when nobody has tried it: there is a name here, and a whole network that can't look it up.
func test_a_name_that_a_network_can_not_look_up() -> void:
	var h: LabHost = lab()
	var n: Dictionary = _homework(h)
	_has(_asked(h, 1)[0], ["R2", PAGE], "nobody has tried it")
	does(h, LabNameServerCommand.new(n["r2"], SERVER))
	does(h, RenewAddressCommand.new(n["pc3"]))
	does(h, RenewAddressCommand.new(n["pc4"]))
	for said: String in _asked(h, 4):
		_has_not(said, [PAGE, "R2"], "it is mended")


## Once they have said that it may be meant, nobody asks whether it is.
func test_kept_out_and_left_alone() -> void:
	var h: LabHost = lab()
	var n: Dictionary = _homework(h)
	does(h, LabNameServerCommand.new(n["r2"], SERVER))
	does(h, RenewAddressCommand.new(n["pc3"]))
	does(h, RenewAddressCommand.new(n["pc4"]))
	for way: Array in [[2, 3], [3, 2]]:
		does(h, SetReachCommand.new(n["r1"], way[0], way[1], false))
	var left: bool = false
	var before: String = ""
	for said: String in _asked(h, 9):
		check(said != before, "never the same twice in a row: " + said)
		check(not left or not said.contains("on purpose"), "nobody asks after that: " + said)
		left = left or said.contains("leave it")
		before = said
	check(left, "it is said that it may be meant")


## What was tried and works now is no matter any more, and neither is what was tried on another sheet.
func test_what_was_tried_and_works() -> void:
	var h: LabHost = lab()
	var n: Dictionary = _homework(h)
	_page(h, n["guest"])
	_has(_asked(h, 1)[0], ["Laptop-1"], "tried")
	does(h, SetReachCommand.new(n["r1"], 2, 1, true))
	_has_not(_asked(h, 1)[0], ["Laptop-1"], "mended")
	_page(h, n["pc3"])
	does(h, LabRemoveCommand.new(n["pc3"]))
	check(not _asked(h, 1).is_empty(), "the one that tried is gone")
	h.load_save(lab().sheet().to_save())
	check(h.sheet().tried.is_empty(), "another sheet")
