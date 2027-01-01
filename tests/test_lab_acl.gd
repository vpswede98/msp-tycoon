extends "res://tests/case_lab.gd"
## Access lists on a router. The first ones are networks as they are set in a course, some of them wrong in one place, with the answer real equipment
## gives. What each of them goes by is in docs/NOTE_CHECKS.md.

const PUBLIC := "198.51.100.53"


## Gives a router these lists, {name: lines}, at these places, {number of the network: {"in" or "out": name}}.
func lists(h: LabHost, id: String, all: Dictionary, places: Dictionary = {}, nat: String = "") -> void:
	does(h, LabAclCommand.new(id, _plain(all, places, nat)))


func _plain(all: Dictionary, places: Dictionary = {}, nat: String = "") -> Dictionary:
	var its: Dictionary = {"lists": [], "at": {}, "nat": nat}
	for name: String in all:
		its["lists"].append({"name": name, "extended": not name.is_valid_int() or int(name) > LabAcl.STANDARD_LAST, "lines": all[name]})
	for number: int in places:
		its["at"][str(number)] = places[number]
	return its


func finds(h: LabHost, what: String, label: String) -> void:
	var all: Array = LabCheck.findings(h.sheet())
	check(all.any(func(one: Dictionary) -> bool: return one["what"] == what), "%s: %s is told of: %s" % [label, what, all.map(func(one: Dictionary) -> String: return one["what"])])
	for turn: int in 3:
		for line: Dictionary in LabCheck.say(h.sheet()):
			check(not str(line["text"]).contains("{"), label + ": a gap in: " + str(line["text"]))


func reaches(h: LabHost, from: String, to: String, port: int, code: String, label: String, proto: String = "tcp") -> Dictionary:
	var result: Dictionary = connects(h, from, to, port, proto)
	equal(str(result.get("code", "")), code, "%s: %s" % [label, result.get("text", "")])
	filled(result, label)
	return result


## The list and the line that something was stopped by, on the way there or on the way back.
func stopped_by(result: Dictionary) -> Array:
	var way: Array = result["back"] if not (result.get("back", []) as Array).is_empty() else result["forward"]
	var its: Dictionary = way[-1].get("barred", {})
	return [its.get("list", ""), its.get("side", ""), its.get("line", "")]


## An office, guests and a server, each on a port of the same router.
func _three(h: LabHost) -> Dictionary:
	var r: String = put(h, "r40", "R1")
	for number: int in [1, 2, 3]:
		face(h, r, number, "10.0.%d.1" % number)
	var a: String = at(h, "10.0.1.10", "10.0.1.1")
	var b: String = at(h, "10.0.2.10", "10.0.2.1")
	var c: String = serving(h, "10.0.3.10", "10.0.3.1", ["web", "ssh", "names"])
	join(h, a + "/eth0", r + "/port1")
	join(h, b + "/eth0", r + "/port2")
	join(h, c + "/eth0", r + "/port3")
	return {"r": r, "a": a, "b": b, "c": c}


# 1. The guests may not reach the server, with a list that only looks at who sends. It stands where the server is, so the rest is still open to them.
func test_01_a_standard_list() -> void:
	var h: LabHost = lab()
	var n: Dictionary = _three(h)
	lists(h, n["r"], {"1": ["deny 10.0.2.0 0.0.0.255", "permit any"]}, {3: {"out": "1"}})
	gives(h, n["a"], "10.0.3.10", "OK", "the office")
	var said: Dictionary = gives(h, n["b"], "10.0.3.10", LabAcl.CODE, "the guests")
	equal(stopped_by(said), ["1", "out", "10 deny 10.0.2.0 0.0.0.255"], "by which line")
	check(str(said["plain"]).contains("10 deny 10.0.2.0 0.0.0.255") and str(said["text"]).contains("ping from 10.0.2.10 to 10.0.3.10"), "and it says so: " + str(said["text"]))
	gives(h, n["b"], "10.0.1.10", "OK", "the guests reach the office, which nobody has said no to")
	gives(h, n["c"], "10.0.2.10", "NO_RETURN_ROUTE", "the server asks the guests, and their answer is stopped: a list has no memory")
	finds(h, "LIST", "a list that refuses")
	equal(LabAnswer.of(h.sheet(), pinged(h, n["b"], "10.0.3.10")), "", "what Windows writes then is not known")


# 2. Wrong: permit ip any any stands first, so the line below it is never read.
func test_02_the_lines_in_the_wrong_order() -> void:
	var h: LabHost = lab()
	var n: Dictionary = _three(h)
	lists(h, n["r"], {"101": ["permit ip any any", "deny tcp 10.0.2.0 0.0.0.255 host 10.0.3.10 eq 22"]}, {2: {"in": "101"}})
	reaches(h, n["b"], "10.0.3.10", 22, "OK", "what was to be stopped gets through")
	lists(h, n["r"], {"101": ["20 permit ip any any", "10 deny tcp 10.0.2.0 0.0.0.255 host 10.0.3.10 eq 22"]}, {2: {"in": "101"}})
	equal(device(h, n["r"])["lists"]["lists"][0]["lines"], ["10 deny tcp 10.0.2.0 0.0.0.255 host 10.0.3.10 eq 22", "20 permit ip any any"], "by their numbers, however they are typed")
	equal(stopped_by(reaches(h, n["b"], "10.0.3.10", 22, LabAcl.CODE, "with the numbers the other way"))[2], "10 deny tcp 10.0.2.0 0.0.0.255 host 10.0.3.10 eq 22", "by that one")
	reaches(h, n["b"], "10.0.3.10", 80, "OK", "the web page is open")
	reaches(h, n["a"], "10.0.3.10", 22, "OK", "and the office is not on that port")


# 3. Wrong: only what the office asks for has a line, and nobody has thought of the last no. A ping and the name server are stopped with the rest.
func test_03_what_no_line_fits() -> void:
	var h: LabHost = lab()
	var n: Dictionary = _three(h)
	lists(h, n["r"], {"WEB": ["permit tcp 10.0.1.0 0.0.0.255 any eq www", "permit tcp any any eq domain"]}, {1: {"in": "WEB"}})
	reaches(h, n["a"], "10.0.3.10", 80, "OK", "the web page")
	equal(stopped_by(gives(h, n["a"], "10.0.3.10", LabAcl.CODE, "a ping")), ["WEB", "in", ""], "no line fits it")
	reaches(h, n["a"], "10.0.3.10", 53, LabAcl.CODE, "names are asked for over UDP", "udp")
	finds(h, "LIST_END", "the end of a list")
	lists(h, n["r"], {"WEB": ["permit tcp 10.0.1.0 0.0.0.255 any eq www", "permit udp any any eq domain", "permit icmp any any"]}, {1: {"in": "WEB"}})
	gives(h, n["a"], "10.0.3.10", "OK", "with a line for it")
	reaches(h, n["a"], "10.0.3.10", 53, "OK", "and for names", "udp")


# 4. Wrong at first: the server's side only lets out what it asks for itself. The questions get there, and the answers need a line too.
func test_04_the_answers_need_a_line() -> void:
	var h: LabHost = lab()
	var n: Dictionary = _three(h)
	lists(h, n["r"], {"110": ["permit tcp host 10.0.3.10 any eq 80"]}, {3: {"in": "110"}})
	var said: Dictionary = reaches(h, n["a"], "10.0.3.10", 80, "NO_RETURN_ROUTE", "it got there, and the answer did not get back")
	equal(stopped_by(said), ["110", "in", ""], "the answer comes from port 80, and is not for it")
	check(str(said["plain"]).contains("110"), "which list it was: " + str(said["plain"]))
	finds(h, "LIST_BACK", "an answer that is stopped")
	lists(h, n["r"], {"110": ["permit tcp host 10.0.3.10 any established", "permit icmp any any echo-reply"]}, {3: {"in": "110"}})
	reaches(h, n["a"], "10.0.3.10", 80, "OK", "with established")
	gives(h, n["a"], "10.0.3.10", "OK", "and a line for the answer to a ping")
	gives(h, n["c"], "10.0.1.10", LabAcl.CODE, "the server can start nothing itself")
	lists(h, n["r"], {"110": ["permit tcp host 10.0.3.10 eq 80 any"]}, {3: {"in": "110"}})
	reaches(h, n["a"], "10.0.3.10", 80, "OK", "a line for the port it comes from does it as well")
	reaches(h, n["a"], "10.0.3.10", 22, "NO_RETURN_ROUTE", "for that port only")


# 5. Wrong: whoever wrote the list had only the office's own addresses in mind. A computer that asks for one has none yet.
func test_05_asking_for_an_address() -> void:
	var h: LabHost = lab()
	var r: String = put(h, "r40", "R1")
	face(h, r, 1, "10.0.1.1")
	does(h, SetDhcpCommand.new(r, true, "10.0.1.100", "10.0.1.150", 1))
	var own: Array = ["permit ip 10.0.1.0 0.0.0.255 any"]
	lists(h, r, {"120": own}, {1: {"in": "120"}})
	var a: String = put(h, "pc")
	join(h, a + "/eth0", r + "/port1")
	var said: Dictionary = gives(h, a, "10.0.1.1", "NO_LEASE", "nobody gave it one")
	check(str(said["plain"]).contains("120") or str(said["text"]).contains("120"), "because of which list: " + str(said["text"]))
	finds(h, "NO_LEASE_barred", "a question kept out")
	lists(h, r, {"120": ["permit udp any eq bootpc any eq bootps"] + own}, {1: {"in": "120"}})
	does(h, RenewAddressCommand.new(a))
	equal(str(device(h, a)["ports"]["eth0"]["ip"]), "10.0.1.100", "with a line for it")
	gives(h, a, "10.0.1.1", "OK", "and then its own address fits")
	lists(h, r, {"120": own}, {1: {"in": "120"}})
	equal(str(device(h, a)["ports"]["eth0"]["ip"]), "10.0.1.100", "without it again it keeps what it was lent")
	finds(h, "LEASE_BARRED", "which is told of")


# 6. OSPF between two routers, with a list on the cable that only lets TCP, UDP and pings in.
func test_06_ospf_is_none_of_them() -> void:
	var h: LabHost = lab()
	var one: String = put(h, "r40", "R1")
	var two: String = put(h, "r40", "R2")
	face(h, one, 1, "10.0.12.1", M30)
	face(h, two, 1, "10.0.12.2", M30)
	face(h, two, 2, "10.0.2.1")
	join(h, one + "/port1", two + "/port1")
	for id: String in [one, two]:
		does(h, LabOspfCommand.new(id, LabOspf.blank().merged({"networks": [{"ip": "10.0.0.0", "wild": "0.0.255.255", "area": 0}]}, true)))
	equal((device(h, one)["ospf"]["neighbours"] as Array).size(), 1, "neighbours")
	var most: Array = ["permit tcp any any", "permit udp any any", "permit icmp any any"]
	lists(h, two, {"FROM-R1": most}, {1: {"in": "FROM-R1"}})
	equal((device(h, one)["ospf"]["neighbours"] as Array).size(), 0, "no more")
	var apart: Dictionary = device(h, one)["ospf"]["apart"][0]
	equal([apart["why"], apart["barred_by"], apart["list"]], ["filter", "R2", "FROM-R1"], "and why")
	finds(h, "OSPF_FILTER", "a list that OSPF does not get past")
	lists(h, two, {"FROM-R1": most + ["permit ospf any any"]}, {1: {"in": "FROM-R1"}})
	equal((device(h, one)["ospf"]["neighbours"] as Array).size(), 1, "with a line for it")
	lists(h, two, {"FROM-R1": most}, {1: {"out": "FROM-R1"}})
	equal((device(h, one)["ospf"]["neighbours"] as Array).size(), 1, "what a router says itself is not stopped on its way out")


## Two networks behind a small router, and the internet.
func _out(h: LabHost) -> Dictionary:
	var cloud: String = put(h, "internet")
	var r: String = put(h, "r8", "Edge")
	join(h, cloud + "/lan", r + "/wan")
	does(h, SetInternetCommand.new(r, "auto"))
	var guests: int = net(h, r, "192.168.20.1", "lan2")
	var a: String = at(h, "192.168.0.10", "192.168.0.1")
	var b: String = at(h, "192.168.20.10", "192.168.20.1")
	join(h, a + "/eth0", r + "/lan1")
	join(h, b + "/eth0", r + "/lan2")
	return {"cloud": cloud, "r": r, "a": a, "b": b, "guests": guests}


# 7. Wrong: the list for address translation has the office in it, and the network that came later was forgotten.
func test_07_a_network_left_out_of_nat() -> void:
	var h: LabHost = lab()
	var n: Dictionary = _out(h)
	gives(h, n["b"], PUBLIC, "OK", "without a list everybody is changed")
	lists(h, n["r"], {"7": ["permit 192.168.0.0 0.0.0.255"]}, {}, "7")
	gives(h, n["a"], PUBLIC, "OK", "the office")
	var said: Dictionary = pinged(h, n["b"], PUBLIC)
	check(str(said["code"]) in ["NO_NAT", "NO_RETURN_ROUTE"], "the guests go out as they are: " + str(said["code"]))
	filled(said, "the guests")
	check(str(said["plain"]).contains("list") and str(said["plain"]).contains("192.168.20.10"), "and it is the list that says so: " + str(said["plain"]))
	lists(h, n["r"], {"7": ["permit 192.168.0.0 0.0.0.255", "permit 192.168.20.0 0.0.0.255"]}, {}, "7")
	gives(h, n["b"], PUBLIC, "OK", "with a line for them")
	says_no(h, LabAclCommand.new(n["r"], _plain({}, {}, "7")), "LAB_ACL_NAT_NEEDS", "the list it uses")
	says_no(h, LabAclCommand.new(n["r"], _plain({}, {}, "8")), "LAB_ACL_NAT_NONE", "one that is not there")


# 8. What comes from the internet meets the list before its address is changed, so the line names the public one.
func test_08_the_public_address_in_a_list() -> void:
	var h: LabHost = lab()
	var n: Dictionary = _out(h)
	var d: String = serving(h, "192.168.0.20", "192.168.0.1", ["web"])
	join(h, d + "/eth0", n["r"] + "/lan3")
	does(h, AddRuleCommand.new(n["r"], {"action": "allow", "from": "any", "outside": 1, "proto": "tcp", "port": 80, "to_ip": "192.168.0.20", "to_port": 80}))
	var outside: String = str(device(h, n["r"])["wan"]["ip"])
	reaches(h, n["cloud"], outside, 80, "OK", "a visitor")
	lists(h, n["r"], {"102": ["permit tcp any host 192.168.0.20 eq 80"]}, {0: {"in": "102"}})
	equal(stopped_by(reaches(h, n["cloud"], outside, 80, LabAcl.CODE, "with the address inside"))[0], "102", "nothing fits")
	lists(h, n["r"], {"102": ["permit tcp any host %s eq 80" % outside]}, {0: {"in": "102"}})
	reaches(h, n["cloud"], outside, 80, "OK", "with the public one")
	gives(h, n["a"], PUBLIC, "NO_RETURN_ROUTE", "but no answer from the internet gets in")
	lists(h, n["r"], {"102": ["permit tcp any host %s eq 80" % outside, "permit icmp any any echo-reply"]}, {0: {"in": "102"}})
	gives(h, n["a"], PUBLIC, "OK", "without a line for it")


func test_a_list_that_is_not_there_and_a_network_that_goes() -> void:
	var h: LabHost = lab()
	var n: Dictionary = _three(h)
	lists(h, n["r"], {}, {1: {"in": "150"}})
	gives(h, n["a"], "10.0.3.10", "OK", "a name that no list has stops nothing")
	equal(device(h, n["r"])["lists"]["at"], {"1": {"in": "150"}}, "and is remembered")
	lists(h, n["r"], {"150": []}, {1: {"in": "150"}})
	equal(device(h, n["r"])["lists"]["lists"], [], "one with nothing in it is none")
	var out: Dictionary = _out(h)
	lists(h, out["r"], {"5": ["deny any"]}, {int(out["guests"]): {"in": "5"}})
	does(h, RemoveRouterNetCommand.new(out["r"], int(out["guests"])))
	equal(device(h, out["r"])["lists"]["at"], {}, "the place goes with its network")
	equal((device(h, out["r"])["lists"]["lists"] as Array).size(), 1, "the list stays")
	does(h, LabAclCommand.new(out["r"], {}))
	equal(device(h, out["r"])["lists"], LabAcl.blank(), "all of it away")


func test_kept_and_taken_back() -> void:
	var h: LabHost = lab()
	var n: Dictionary = _three(h)
	var bare: String = JSON.stringify(h.sheet().to_save())
	check(not bare.contains("\"lists\""), "a router without any has nothing of it in its file")
	lists(h, n["r"], {"GUESTS": ["deny ip 10.0.2.0 0.0.0.255 host 10.0.3.10", "permit ip any any"]}, {2: {"in": "GUESTS"}})
	var other: LabHost = lab()
	check(other.load_save(JSON.parse_string(JSON.stringify(h.sheet().to_save()))), "it can be saved and read")
	equal(device(other, n["r"])["lists"], device(h, n["r"])["lists"], "and is the same")
	gives(other, n["b"], "10.0.3.10", LabAcl.CODE, "and works")
	h.undo()
	equal(JSON.stringify(h.sheet().to_save()), bare, "taken back")
	h.redo()
	gives(h, n["b"], "10.0.3.10", LabAcl.CODE, "and done again")
	var strange: Dictionary = JSON.parse_string(JSON.stringify(h.sheet().to_save()))
	check(other.load_save(strange.duplicate(true)), "as it was")
	var text: String = JSON.stringify(strange).replace("deny ip 10.0.2.0", "deny ip 10.0.2.x")
	check(not other.load_save(JSON.parse_string(text)), "a line nobody can read is no sheet")


func test_what_is_refused() -> void:
	var h: LabHost = lab()
	var n: Dictionary = _three(h)
	var before: String = JSON.stringify(h.sheet().to_save())
	for name: String in ["0", "200", "007", "2nd", "TWO WORDS", ""]:
		says_no(h, LabAclCommand.new(n["r"], _plain({name: ["permit any"]})), "LAB_ACL_NAME", "a list called \"%s\"" % name)
	for text: String in ["permit", "allow any", "permit 10.0.0.0 0.0.0.255 any", "permit 10.0.0.300", "permit any log", "0 permit any"]:
		says_no(h, LabAclCommand.new(n["r"], _plain({"1": [text]})), "LAB_ACL_LINE", text)
	for text: String in ["permit any", "permit tcp any", "permit ip any any eq 80", "permit tcp any any gt 1023", "permit tcp any any eq 70000", "permit tcp any any range 90 80", "permit udp any any established", "permit icmp any any eq 80"]:
		says_no(h, LabAclCommand.new(n["r"], _plain({"101": [text]})), "LAB_ACL_LINE", text)
	says_no(h, LabAclCommand.new(n["r"], _plain({"1": ["10 permit any", "10 deny any"]})), "LAB_ACL_NUMBER", "the same number twice")
	says_no(h, LabAclCommand.new(n["r"], _plain({"101": ["permit tcp any any range 50000 60000"]})), "LAB_ACL_RANGE", "half of the ports that computers take")
	says_no(h, LabAclCommand.new(n["r"], _plain({}, {9: {"in": "1"}})), "UNKNOWN_NET", "a network it doesn't have")
	says_no(h, LabAclCommand.new(n["r"], _plain({}, {0: {"in": "1"}})), "UNKNOWN_NET", "the internet, on one without that side")
	says_no(h, LabAclCommand.new(n["r"], _plain({"1": ["permit any"]}, {}, "1")), "LAB_NO_INTERNET_SIDE", "nobody's address is changed there")
	says_no(h, LabAclCommand.new(n["a"], _plain({"1": ["permit any"]})), "LAB_ACL_NOT_HERE", "a computer")
	var many: Array = range(LabAcl.LINES_MOST + 1).map(func(number: int) -> String: return "permit 10.1.1.%d" % number)
	says_no(h, LabAclCommand.new(n["r"], _plain({"1": many})), "LAB_ACL_LONG", "too long")
	equal(JSON.stringify(h.sheet().to_save()), before, "nothing has changed")


func test_how_lines_are_read_and_written() -> void:
	for pair: Array in [
		["permit host 10.0.0.5", false, "permit 10.0.0.5"], ["permit 10.0.0.77 0.0.0.255", false, "permit 10.0.0.0 0.0.0.255"], ["deny 0.0.0.0 255.255.255.255", false, "deny any"],
		["permit tcp any any eq 80", true, "permit tcp any any eq www"], ["permit tcp any any eq 22", true, "permit tcp any any eq 22"], ["deny tcp any any range 22 23", true, "deny tcp any any range 22 telnet"],
		["permit udp any eq 68 any eq 67", true, "permit udp any eq bootpc any eq bootps"], ["permit ip 10.0.0.1 0.0.0.0 any", true, "permit ip host 10.0.0.1 any"],
		["permit tcp any eq 443 10.0.0.0 0.0.0.255 established", true, "permit tcp any eq 443 10.0.0.0 0.0.0.255 established"], ["permit icmp any any echo", true, "permit icmp any any echo"],
	]:
		var line: Dictionary = LabAclWords.read_kept(pair[0], pair[1])
		equal(line.get("text", ""), pair[2], pair[0])
		equal(LabAclWords.read_kept(pair[2], pair[1]).get("rule"), line.get("rule"), "the same again: " + str(pair[2]))
	equal(LabAclWords.mask_in(LabAclWords.read_kept("permit ip 10.0.1.0 255.255.255.0 any", true)["rule"]), [M, "0.0.0.255"], "an ordinary mask is noticed")
