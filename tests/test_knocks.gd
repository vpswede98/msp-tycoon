extends "res://tests/case_care.gd"
## The router's log: who is in it, what came of each line, and that the paper stays as it was printed. See sim/knocks.gd.

const STRANGER_IP := "192.0.2.213"
const MICKE_HOME := "192.0.2.44"
const MICKE_WORK := "192.0.2.46"


func paper(h: GameHost) -> Array:
	return c(h)["log"]["lines"]


func of_who(h: GameHost, who: Array) -> Array:
	return paper(h).filter(func(line: Dictionary) -> bool: return who.has(line["who"]))


func by(h: GameHost, wanted: Dictionary) -> Array:
	return paper(h).filter(func(line: Dictionary) -> bool: return wanted.keys().all(func(key: String) -> bool: return line[key] == wanted[key]))


func ring(h: GameHost, line: Dictionary) -> Dictionary:
	return does(h, MarkLogCommand.new(str(line["id"])))


func said(reply: Dictionary) -> String:
	return " ".join(PackedStringArray(reply["text"]))


## The evening before the log, with something changed in the router, and then the evening itself.
func printed_after(change: Callable) -> GameHost:
	var h: GameHost = at(1)
	finish_xray(h)
	go(h, "garage")
	change.call(h)
	come_to(h, "log")
	return h


func rule_no(h: GameHost, port: int, outside: int = 1) -> int:
	for one: Dictionary in device(h, "router5")["rules"]:
		if int(one["port"]) == port and int(one["outside"]) == outside:
			return int(one["id"])
	return -1


## Micke's rule only lets in his home.
func tighten(h: GameHost) -> void:
	var id: int = rule_no(h, 22)
	does(h, RemoveRuleCommand.new("router5", id))
	allow(h, 22, "192.168.10.6", {"from": MICKE_HOME})


# ---------------------------------------------------------------------------
# What is on it

func test_the_paper_has_three_days_and_forty_one_pages() -> void:
	var h: GameHost = at(2)
	var lines: Array = paper(h)
	var pages: int = ceili(float(lines.size()) / float(LogSheet.PER_PAGE))
	equal(pages, 41, "pages for %d lines" % lines.size())
	var ids: Dictionary = {}
	var days: Dictionary = {}
	for at_line: int in lines.size():
		var line: Dictionary = lines[at_line]
		ids[line["id"]] = true
		days[line["day"]] = int(days.get(line["day"], 0)) + 1
		check(at_line == 0 or [int(lines[at_line - 1]["day"]), int(lines[at_line - 1]["at"]), int(lines[at_line - 1]["sec"])] < [int(line["day"]), int(line["at"]), int(line["sec"])], "later than the one before: " + str(line))
		check(str(line["result"]) in ["let_in", "stopped", "nothing_there"], "one of the three words")
		check(int(line["at"]) in range(0, 1440) and int(line["sec"]) in range(0, 60), "a time of the day")
		check((str(line["result"]) != "let_in") == (str(line["machine"]) == ""), "a machine only where somebody got: " + str(line))
	equal(ids.size(), lines.size(), "every line has its own id")
	equal(days.size(), 3, "three days")
	equal(days.keys().map(func(day: int) -> int: return GameDate.weekday_of(day)), [0, 1, 2], "Monday to Wednesday")


func test_only_our_own_addresses_and_only_strangers_from_the_ranges_for_examples() -> void:
	var h: GameHost = at(2)
	var own: Array = h._sim.own_addresses().map(func(ip: int) -> String: return Ip.to_text(ip))
	equal(own, ["203.0.113.58", "203.0.113.59"], "ours")
	for line: Dictionary in paper(h):
		check(own.has(line["to"]), "a try at our own address: " + str(line["to"]))
		check(["192.0.2.", "198.51.100.", "203.0.113."].any(func(net: String) -> bool: return str(line["from"]).begins_with(net)), "from a range set aside: " + str(line["from"]))
	var places: Array = h._sim.firm.lines.values().map(func(line: Dictionary) -> String: return str(line["ip"]))
	var facts: Dictionary = Knocks.file()["readers"]
	var readers: Array = facts["micke"] + facts["gittan"] + facts["ingegerd"]
	for ip: String in readers:
		equal(readers.count(ip), 1, ip + " reads one page")
		check(IspLines._host_with(h._sim, Ip.parse(ip)) == null and not places.has(ip) and not own.has(ip), ip + " is nobody we know")
		check(not (ip.begins_with("203.0.113.") and ip.get_slice(".", 3).to_int() >= 100), ip + " could be handed out to us")


func test_the_log_never_speaks_of_a_password() -> void:
	var h: GameHost = at(2)
	for line: Dictionary in paper(h):
		equal(line.keys(), ["id", "day", "at", "sec", "from", "who", "to", "proto", "port", "result", "rule", "machine", "name", "whose"], "what a line has")
	check(not JSON.stringify(c(h)["log"]).to_lower().contains("passw"), "nothing about passwords")
	# Each of Micke's six looks the same, although five of them were wrong.
	var six: Array = of_who(h, ["tries"])
	equal(six.size(), 6, "six")
	for line: Dictionary in six:
		equal([line["from"], line["port"], line["result"], line["rule"], line["machine"]], [six[0]["from"], six[0]["port"], six[0]["result"], six[0]["rule"], six[0]["machine"]], "they look the same")


func test_the_same_day_always_gives_the_same_lines() -> void:
	var h: GameHost = at(2)
	var dice: int = h._sim._rng.state
	var before: String = JSON.stringify(paper(h))
	Knocks._kept = []
	equal(JSON.stringify(paper(h)), before, "made once more")
	Knocks._kept = []
	equal(JSON.stringify(paper(reloaded(h))), before, "in another game with another seed")
	equal(h._sim._rng.state, dice, "without the game's dice")
	var day: int = int(paper(h)[0]["day"])
	check(JSON.stringify(Knocks.lines(h._sim, "garage", day)) != JSON.stringify(Knocks.lines(h._sim, "garage", day + 1)).replace(str(day + 1), str(day)), "and two days are not alike")
	equal(Knocks.lines(h._sim, "clinic", day), [] as Array[Dictionary], "only the garage has a log")


func test_the_four_that_are_worth_a_ring() -> void:
	var h: GameHost = at(2)
	equal(c(h)["log"]["to_find"], ["known", "tries", "stranger", "got"], "four things")
	var nights: Array = of_who(h, ["known"])
	equal(nights.map(func(line: Dictionary) -> Array: return [line["from"], line["at"], line["result"], line["port"]]), [["192.0.2.94", 120, "let_in", 8730], ["192.0.2.94", 120, "let_in", 8730], ["192.0.2.94", 120, "let_in", 8730]], "Tomas at two, each night")
	var lines: Array = paper(h)
	var six: Array = of_who(h, ["tries"])
	equal(lines.slice(lines.find(six[0]), lines.find(six[0]) + 6), six, "Micke comes six times and nobody in between")
	var strange: Array = of_who(h, ["stranger", "got"])
	equal(strange.size(), 18, "nine ports at two addresses")
	equal(lines.slice(lines.find(strange[0]), lines.find(strange[0]) + 18), strange, "all at once")
	equal(strange.map(func(line: Dictionary) -> int: return line["port"]).slice(0, 9), [21, 22, 23, 25, 80, 443, 445, 3389, 5900], "in order")
	for at_line: int in range(1, 18):
		equal(int(strange[at_line]["at"]) * 60 + int(strange[at_line]["sec"]) - int(strange[at_line - 1]["at"]) * 60 - int(strange[at_line - 1]["sec"]), 2, "two seconds for each")
	equal(by(h, {"from": STRANGER_IP}).size(), 18, "and it is there once")
	equal(of_who(h, ["got"]).map(func(line: Dictionary) -> Array: return [line["to"], line["port"], line["rule"], line["machine"]]),
			[["203.0.113.58", 22, 1, "vm1"], ["203.0.113.58", 80, 2, "vm1"], ["203.0.113.59", 80, 3, "vm3"]], "what let it in")


## Nobody else may look like what there is to find.
func test_nothing_else_looks_like_it() -> void:
	var h: GameHost = at(2)
	var lines: Array = paper(h)
	for at_line: int in range(1, lines.size()):
		if str(lines[at_line]["from"]) == str(lines[at_line - 1]["from"]):
			check(str(lines[at_line]["who"]) in ["tries", "stranger", "got"], "twice in a row: %s %s" % [str(lines[at_line - 1]), str(lines[at_line])])
	var asked: Dictionary = {}
	for line: Dictionary in lines:
		if not str(line["who"]) in ["stranger", "got"]:
			if not asked.has(line["from"]):
				asked[line["from"]] = {}
			asked[line["from"]]["%s:%s" % [line["to"], line["port"]]] = true
	for from: String in asked:
		check((asked[from] as Dictionary).size() <= 2, "%s asks for %s" % [from, str((asked[from] as Dictionary).keys())])
	var ours: int = lines.filter(func(line: Dictionary) -> bool: return str(line["name"]) != "").size()
	check(ours * 2 > lines.size(), "most of the lines are from people we know: %d of %d" % [ours, lines.size()])


# ---------------------------------------------------------------------------
# What came of it is asked of the network

func test_the_six_in_a_row_stand_alone() -> void:
	var h: GameHost = at(2)
	var six: Array = of_who(h, ["tries"])
	equal(six.size(), 6, "six in a row")
	var from: int = int(six[0]["at"]) - 4
	var to: int = int(six[5]["at"]) + 4
	var near: Array = paper(h).filter(func(line: Dictionary) -> bool:
		return line["day"] == six[0]["day"] and int(line["at"]) >= from and int(line["at"]) <= to and line["who"] != "tries")
	equal(near, [], "nobody else close to them, or Micke's own page would look like a seventh")


func test_every_line_says_what_the_network_does() -> void:
	var h: GameHost = at(2)
	for line: Dictionary in paper(h):
		if str(line["who"]) == "" and str(line["name"]) == "":
			continue
		var host_id: String = {STRANGER_IP: "net:stranger", MICKE_HOME: "net:micke", MICKE_WORK: "net:micke_work", "192.0.2.94": "net:tomas_new", "192.0.2.77": "net:zeb",
				"192.0.2.61": "net:gittan", "192.0.2.118": "net:ingegerd"}.get(line["from"], "")
		if host_id == "":
			continue
		var asked: Dictionary = h._sim.connect_port(host_id, Ip.parse(str(line["to"])), int(line["port"]), str(line["proto"]))
		equal(str(asked["code"]) == "OK", str(line["result"]) == "let_in", "%s to %s:%d says %s and the network %s" % [line["from"], line["to"], line["port"], line["result"], asked["code"]])


func test_a_closed_door_is_on_the_paper_and_leaves_less_to_find() -> void:
	var h: GameHost = printed_after(func(g: GameHost) -> void: tighten(g))
	check(by(h, {"from": STRANGER_IP, "port": 22}).all(func(line: Dictionary) -> bool: return str(line["result"]) == "stopped" and int(line["rule"]) == 0), "the stranger is stopped at 22")
	equal(by(h, {"from": MICKE_HOME, "port": 22, "result": "let_in"}).size(), 7, "Micke gets in from home")
	equal(by(h, {"from": MICKE_WORK, "port": 22, "result": "stopped"}).size(), 2, "and not from work")
	h = at(2)
	care_of(h).log["came"]["%s>203.0.113.58:tcp:22" % MICKE_HOME] = "stopped 0 -"
	equal(c(h)["log"]["to_find"], ["known", "stranger", "got"], "Micke did not get in, so there is nothing to see of his tries")
	equal(said(ring(h, by(h, {"from": MICKE_HOME, "port": 22})[0])), "That's Micke, and the router said no. Look at the rule for port 22 when you have the time.", "and he is answered for")


func test_a_rule_that_leads_to_nothing() -> void:
	var h: GameHost = printed_after(func(g: GameHost) -> void:
		allow(g, 3389, "192.168.1.10")
		allow(g, 23, "192.168.10.240")
		does(g, AddRuleCommand.new("router5", rule(21, "", {"action": "block"}))))
	for port: int in [3389, 23]:
		var line: Dictionary = by(h, {"from": STRANGER_IP, "port": port, "to": "203.0.113.58"})[0]
		equal([line["result"], line["machine"], int(line["rule"]) > 0], ["nothing_there", "", true], "port %d is open and nobody is behind it" % port)
	var blocked: Dictionary = by(h, {"from": STRANGER_IP, "port": 21, "to": "203.0.113.58"})[0]
	equal([blocked["result"], blocked["rule"]], ["stopped", (device(h, "router5")["rules"] as Array).size()], "a rule that says no has a number too")


# ---------------------------------------------------------------------------
# It stays as it was printed

func test_what_is_printed_stays_when_a_rule_changes() -> void:
	var h: GameHost = at(2)
	var before: String = JSON.stringify(paper(h))
	tighten(h)
	equal(h._sim.connect_port("net:stranger", Ip.parse("203.0.113.58"), 22)["code"], "BLOCKED_BY_FIREWALL", "the door is shut now")
	equal(c(h)["micke"]["stranger"], false, "what is asked after the change is the network")
	equal(JSON.stringify(paper(h)), before, "and the paper says what it said")
	check(by(h, {"from": STRANGER_IP, "port": 22, "to": "203.0.113.58"})[0]["result"] == "let_in", "let in")
	equal(c(h)["log"]["to_find"], ["known", "tries", "stranger", "got"], "all four can still be found")
	h = reloaded(h)
	Knocks._kept = []
	equal(JSON.stringify(paper(h)), before, "after a save made before it was read")
	for who: String in ["known", "tries", "got"]:
		ring(h, of_who(h, [who])[0])
	equal((c(h)["done"] as Dictionary).has("log"), true, "and it can be read to the end")
	# Tomas's own rule goes in October, and an address can be given back.
	does(h, RemoveRuleCommand.new("router5", rule_no(h, 8730, 2)))
	equal(JSON.stringify(paper(h)), before, "also without the way in he used")
	equal(c(h)["log"]["printed"], {"day": int(firm(h)["day"]), "at": 760}, "it says when it was printed")


func test_a_save_without_the_print_still_loads() -> void:
	var saved: Dictionary = at(2).to_save()
	(saved["firm"]["care"]["log"] as Dictionary).erase("own")
	(saved["firm"]["care"]["log"] as Dictionary).erase("came")
	var h: GameHost = host()
	check(h.load_save(saved), "it loads")
	equal(paper(h).size(), 528, "and has its lines")
	tighten(h)
	equal(by(h, {"from": STRANGER_IP, "port": 22})[0]["result"], "stopped", "which are asked of the network as it is")
	for one: String in ["own", "came"]:
		saved = at(2).to_save()
		(saved["firm"]["care"]["log"] as Dictionary).erase(one)
		check(not host().load_save(saved), "not taken: half a print, without " + one)


func test_a_spoiled_print_is_not_taken() -> void:
	var good: Dictionary = at(2).to_save()
	var a_key: String = (good["firm"]["care"]["log"]["came"] as Dictionary).keys()[0]
	for own: Variant in [[], ["203.0.113.58"], ["here"], ["203.0.113.58", "203.0.113.58"], ["203.0.113.58", "203.0.113.59", "203.0.113.60"], [4], "203.0.113.58", {}]:
		var bad: Dictionary = good.duplicate(true)
		bad["firm"]["care"]["log"]["own"] = own
		check(not host().load_save(bad), "not taken, own: " + str(own))
	for came: Array in [[a_key, "let in"], [a_key, 3], [a_key, "let_in 1 vm1 vm2"], [a_key, "open 1 vm1"], [a_key, "let_in x vm1"], [a_key, "let_in 1 ../../user"], ["nobody", "stopped 0 -"], ["192.0.2.44>203.0.113.60:tcp:22", "stopped 0 -"],
			["192.0.2.44>203.0.113.58:tcp:99999", "stopped 0 -"], ["192.0.2.444>203.0.113.58:tcp:22", "stopped 0 -"], ["192.0.2.44>203.0.113.58:icmp:22", "stopped 0 -"]]:
		var bad: Dictionary = good.duplicate(true)
		bad["firm"]["care"]["log"]["came"][came[0]] = came[1]
		check(not host().load_save(bad), "not taken, came: " + str(came))
	var bad: Dictionary = good.duplicate(true)
	bad["firm"]["care"]["log"]["came"] = {}
	check(not host().load_save(bad), "not taken: addresses without what came of them")
	check(host().load_save(good), "the good one is")
	check(not host().load_save(bad), "and the bad one is still bad")


# ---------------------------------------------------------------------------
# The rings

func test_rings() -> void:
	var h: GameHost = at(2)
	var tomas: Dictionary = of_who(h, ["known"])[1]
	equal(ring(h, tomas)["found"], ["known"], "one of four")
	equal(c(h)["log"]["marks"], [tomas["id"]], "the ring is there")
	check(not bool(c(h)["log"]["read"]), "not read yet")
	var off: Dictionary = ring(h, tomas)
	equal([off["on"], off["found"], off["text"]], [false, [], ""], "once more takes it away, and nobody says anything")
	ring(h, tomas)
	ring(h, of_who(h, ["known"])[2])
	equal(c(h)["log"]["found"], ["known"], "two rings round the same thing are one thing")
	ring(h, of_who(h, ["tries"])[3])
	var shut: Dictionary = ring(h, of_who(h, ["stranger"])[0])
	equal(shut["found"], ["known", "tries", "stranger"], "a line that did not let it in")
	check(not (c(h)["done"] as Dictionary).has("log"), "what it got is still to be found")
	ring(h, of_who(h, ["got"])[0])
	equal((c(h)["done"] as Dictionary)["log"], firm(h)["day"], "all four")
	ring(h, of_who(h, ["got"])[0])
	check((c(h)["done"] as Dictionary).has("log"), "read is read, also when a ring is taken away")
	reloaded(h)


func test_a_ring_round_what_let_it_in_is_round_the_stranger_too() -> void:
	var h: GameHost = at(2)
	equal(ring(h, of_who(h, ["got"])[0])["found"], ["stranger", "got"], "one ring for both")


func test_when_nothing_let_it_in_one_ring_is_enough() -> void:
	var h: GameHost = at(2)
	var came: Dictionary = care_of(h).log["came"]
	for key: String in came:
		if key.begins_with(STRANGER_IP + ">"):
			came[key] = "stopped 0 -"
	equal(of_who(h, ["got"]).size(), 1, "the last of its lines")
	var reply: Dictionary = ring(h, of_who(h, ["stranger"])[2])
	equal(reply["found"], ["stranger", "got"], "every line says that it got nothing")
	check(said(reply).contains("Not one of its lines says let in"), "and Jocke says so: " + said(reply))


func test_wrong_rings_are_answered_and_find_nothing() -> void:
	var h: GameHost = at(2)
	var reader: Dictionary = by(h, {"name": "", "who": "", "port": 80, "to": "203.0.113.58"})[0]
	var said_here: Dictionary = {
		"That's just somebody reading Micke's page. You can leave that one.": reader,
		"That's just somebody reading Ingegerd's page. You can leave that one.": by(h, {"name": "", "who": "", "port": 8080})[0],
		"That's Gittan. No need for a ring round that one.": by(h, {"name": "gittan"})[0],
		"That's Per. No need for a ring round that one.": by(h, {"name": "ingegerd"})[0],
		"That's Zeb. No need for a ring round that one.": by(h, {"name": "zeb"})[0],
		"That's us, from our own office. No need for a ring round that one.": by(h, {"name": "office"})[0],
		"That's Micke. No need for a ring round that one.": by(h, {"from": MICKE_HOME, "port": 80})[0],
		"192.0.2.46. I don't know whose that is, but it only wants to get to Micke's machine. Call him and ask.": by(h, {"from": MICKE_WORK, "port": 22})[0],
	}
	for text: String in said_here:
		var reply: Dictionary = ring(h, said_here[text])
		equal([said(reply), reply["on"], reply["found"]], [text, true, []], "a wrong ring")
	say(h, "micke", "up")
	say(h, "micke", "from")
	say(h, "micke", "work_address")
	equal(said(ring(h, by(h, {"from": MICKE_WORK, "port": 22})[1])), "That's Micke. No need for a ring round that one.", "now we know")
	check((c(h)["log"]["people"] as Array).has({"name": "Micke at work", "ip": MICKE_WORK}), "and it is on the slip")


func test_what_jocke_says_of_the_right_ones() -> void:
	var h: GameHost = at(2)
	check(said(ring(h, of_who(h, ["known"])[0])).begins_with("Tomas. Two o'clock"), "Tomas")
	check(said(ring(h, of_who(h, ["tries"])[0])).contains("6 times close together"), "Micke")
	var strange: Array = of_who(h, ["stranger", "got"])
	var first: String = said(ring(h, strange[0]))
	check(first.begins_with("192.0.2.213. I don't know that one") and first.contains("Look at the rest of its lines"), "the first ring: " + first)
	equal(said(ring(h, strange[1])), "Port 22, let in. That's rule 1, and it's for anybody. This one leads to Micke's machine. From there it can try as many passwords as it likes.", "let in at 22")
	equal(said(ring(h, strange[4])), "Port 80, let in. That's a page anybody may read, so that's how it should be.", "let in at 80")
	check(said(ring(h, strange[10])).begins_with("First it tries 203.0.113.58, and then 203.0.113.59."), "the second address")
	h = printed_after(func(g: GameHost) -> void:
		does(g, RemoveRuleCommand.new("router5", rule_no(g, 443)))
		allow(g, 443, "192.168.10.2"))
	var page: Dictionary = by(h, {"from": STRANGER_IP, "port": 443, "to": "203.0.113.58"})[0]
	equal([page["result"], page["machine"]], ["let_in", "server"], "the server's page is open to all")
	ring(h, of_who(h, ["stranger"])[0])
	var text: String = said(ring(h, page))
	check(text.begins_with("Port 443, let in.") and text.ends_with("is for anybody."), "Jocke has not said it before: " + text)


func test_a_line_that_is_not_there_and_a_place_that_is_not_the_garage() -> void:
	var h: GameHost = at(2)
	var id: String = of_who(h, ["known"])[0]["id"]
	for wrong: String in ["", "1", "known", id + "0"]:
		refused(h.submit(MarkLogCommand.new(wrong)), "NO_SUCH_LINE", "no line " + wrong, "line_id")
	go(h, "office")
	refused(h.submit(MarkLogCommand.new(id)), "NO_SUCH_LINE", "the paper is in the garage", "line_id")
	h = at(1)
	refused(h.submit(MarkLogCommand.new(id)), "NO_SUCH_LINE", "nothing is printed yet", "line_id")


func test_micke_is_told_how_many() -> void:
	var h: GameHost = at(2)
	say(h, "micke", "up")
	check((c(h)["lines"]["micke"] as Array).has("tries"), "it can be said")
	say(h, "micke", "tries")
	equal(CareTalk.values(h._sim)["n"], 6, "six times")
	ring(h, of_who(h, ["got"])[0])


func test_nothing_of_it_while_it_has_not_come() -> void:
	var h: GameHost = at(1)
	equal([paper(h), c(h)["log"]["found"], c(h)["log"]["to_find"]], [[], [], []], "no paper before its evening")
	equal(care_of(h).log["came"], {}, "and nothing printed")


# ---------------------------------------------------------------------------
# Finding one's way in it: lines that are hidden, the list, and what is said of a thing that has its ring already

func on_the_desk(h: GameHost) -> LogSheet:
	var sheet := LogSheet.new()
	sheet.show_log(h.get_state())
	return sheet


func ids(lines: Array) -> Array:
	return lines.map(func(line: Dictionary) -> String: return str(line["id"]))


func test_hidden_lines_are_the_right_ones_and_the_rest_keep_their_ids() -> void:
	var h: GameHost = at(2)
	var all: Array = paper(h)
	var known: Array = (c(h)["log"]["people"] as Array).map(func(one: Dictionary) -> String: return str(one["ip"]))
	check(known.has(MICKE_HOME) and not known.has(MICKE_WORK), "his work is not on the slip yet: " + str(known))
	var is_known: Callable = func(line: Dictionary) -> bool: return known.has(line["from"])
	var is_web: Callable = func(line: Dictionary) -> bool: return int(line["port"]) in [80, 8080]
	var sheet: LogSheet = on_the_desk(h)
	equal(ids(sheet.shown()), ids(all), "to begin with nothing is hidden")
	for way: Array in [[true, false], [false, true], [true, true], [false, false]]:
		sheet.hide_lines(way[0], way[1])
		equal(ids(sheet.shown()), ids(all.filter(func(line: Dictionary) -> bool: return not (way[0] and is_known.call(line)) and not (way[1] and is_web.call(line)))), "%s: the lines that are left" % str(way))
		equal(sheet.shown().filter(func(line: Dictionary) -> bool: return line["from"] == STRANGER_IP).size(), 16 if way[1] else 18, "%s: the one nobody knows" % str(way))
		check(sheet._far >= 0.0 and sheet._far <= sheet._longest(), "%s: the paper is not pulled past its end" % str(way))
	sheet.free()


## Every day that has a line left has its name beside the folds, and none lies on top of another.
func test_every_day_is_named_beside_the_folds() -> void:
	var h: GameHost = at(2)
	var sheet: LogSheet = on_the_desk(h)
	for way: Array in [[false, false], [true, false], [false, true], [true, true]]:
		sheet.hide_lines(way[0], way[1])
		var days: Array = []
		for line: Dictionary in sheet.shown():
			if not days.has(line["day"]):
				days.append(line["day"])
		var tags: Array[Dictionary] = LogSheet.day_tags(sheet.shown(), sheet._fold_high(), sheet._fold_top(), LogSheet.SIZE.y - 20.0)
		equal(tags.map(func(tag: Dictionary) -> int: return tag["day"]), days, "%s: every day has its name" % str(way))
		for i: int in tags.size():
			equal(sheet.shown()[tags[i]["number"]]["day"], tags[i]["day"], "%s: the name leads to a line of that day" % str(way))
			check(float(tags[i]["y"]) >= 0.0 and float(tags[i]["y"]) + LogSheet.TAG.y <= LogSheet.SIZE.y, "%s: on the paper" % str(way))
			check(i == 0 or float(tags[i]["y"]) - float(tags[i - 1]["y"]) > LogSheet.TAG.y, "%s: they can be told apart" % str(way))
	# One line from Monday and seventeen from Wednesday, as it was when only Wednesday had a name.
	var few: Array = [{"day": 10}]
	for _i: int in 17:
		few.append({"day": 12})
	var two: Array[Dictionary] = LogSheet.day_tags(few, 24.0, 20.0, 870.0)
	equal(two.map(func(tag: Dictionary) -> Array: return [tag["day"], tag["number"]]), [[10, 0], [12, 1]], "Monday is named too")
	check(float(two[1]["y"]) - float(two[0]["y"]) > LogSheet.TAG.y, "under each other")
	equal(LogSheet.day_tags([], 24.0, 20.0, 870.0).size(), 0, "no lines, no days")
	# At the end of the paper there is no room below, so the names above give way.
	var late: Array = []
	for i: int in 40 * LogSheet.PER_PAGE:
		late.append({"day": 1 if i < 39 * LogSheet.PER_PAGE else 2 if i < 40 * LogSheet.PER_PAGE - 1 else 3})
	var low: Array[Dictionary] = LogSheet.day_tags(late, 850.0 / 40.0, 20.0, 870.0)
	check(float(low[2]["y"]) + LogSheet.TAG.y <= 870.0 and float(low[2]["y"]) - float(low[1]["y"]) > LogSheet.TAG.y, "the last names stay on the paper: " + str(low))
	sheet.free()


## When he says something out loud, his slip does not say something else beside it.
func test_only_one_of_his_boxes_stands_there() -> void:
	var sheet: LogSheet = on_the_desk(at(2))
	sheet._say("Jocke", "That one is Micke.")
	equal(sheet.said(), "That one is Micke.", "the slip")
	sheet.hush()
	equal(sheet.said(), "", "and it is gone")
	sheet.free()


func test_a_ring_goes_round_the_line_that_is_seen() -> void:
	var h: GameHost = at(2)
	var sheet: LogSheet = on_the_desk(h)
	var asked: Array = []
	sheet.mark_requested.connect(func(id: String) -> void: asked.append(id))
	sheet.go_to(paper(h).size() - 1)
	sheet.hide_lines(true, true)
	check(sheet._at < sheet.shown().size() and sheet.text_on_it() != "", "the pen is on the paper that is left")
	var number: int = ids(sheet.shown()).find(str(of_who(h, ["got"])[0]["id"]))
	sheet.go_to(number)
	equal(sheet._line_at(sheet._top_of(number) - sheet._far + 5.0), number, "it is where it is drawn")
	sheet._ask(number)
	equal(asked, [of_who(h, ["got"])[0]["id"]], "and it is that one that gets the ring")
	sheet.hide_lines(false, false)
	equal(str(sheet.shown()[sheet._at]["id"]), asked[0], "with everything back the pen is still at it")
	sheet.free()


func test_the_list_says_what_is_left() -> void:
	var h: GameHost = at(2)
	var sheet: LogSheet = on_the_desk(h)
	var strange: Array = of_who(h, ["stranger", "got"])
	check(sheet._list.text().begins_with("Look for (0 of 3)") and not sheet._list.text().contains("[x]"), sheet._list.text())
	for one: Array in [[strange[0], "(0 of 3)"], [strange[1], "(1 of 3)"], [of_who(h, ["tries"])[0], "(2 of 3)"], [of_who(h, ["known"])[0], "(3 of 3)"]]:
		sheet._marking = str(one[0]["id"])
		sheet.show_result(ring(h, one[0]))
		check(sheet._list.text().contains(str(one[1])), "%s: %s" % [one[1], sheet._list.text()])
		sheet.show_log(h.get_state())
		check(sheet._list.text().contains(str(one[1])), "the same from the state: " + sheet._list.text())
	check(sheet._list.text().contains("All found"), "and says that it is done: " + sheet._list.text())
	check(sheet.said().ends_with(str(Knocks.file()["words"]["found_all"])), "so does Jocke: " + sheet.said())
	sheet.free()


## With the boxes ticked the rest of the list can be out of sight. That is said when nothing that is left can be seen, and not before.
func test_it_is_said_when_the_rest_is_hidden() -> void:
	var h: GameHost = at(2)
	var note: String = str(Knocks.file()["words"]["find_hidden"])
	var sheet: LogSheet = on_the_desk(h)
	sheet.hide_lines(true, true)
	check(not sheet._list.text().contains(note), "the one nobody knows is still there: " + sheet._list.text())
	for who: String in ["got", "tries"]:
		ring(h, of_who(h, [who])[0])
	sheet.show_log(h.get_state())
	var known: Array = (c(h)["log"]["people"] as Array).map(func(one: Dictionary) -> String: return str(one["ip"]))
	check(known.has(of_who(h, ["known"])[0]["from"]), "Tomas is on the slip")
	check(sheet._list.text().ends_with(note), "only his lines are left, and they are hidden: " + sheet._list.text())
	check(sheet._list.position.y + sheet._list.size.y < sheet._said.position.y, "it is above what Jocke says")
	sheet.hide_lines(false, false)
	check(not sheet._list.text().contains(note), "with all of it back there is nothing to say")
	ring(h, of_who(h, ["known"])[0])
	sheet.show_log(h.get_state())
	sheet.hide_lines(true, true)
	check(not sheet._list.text().contains(note), "and not when all is found")
	sheet.free()


## Somebody put a ring round all eighteen lines of the one nobody knows, and was sent back to the rest of its lines each time.
func test_a_thing_that_has_its_ring_is_said_to_have_it() -> void:
	var h: GameHost = at(2)
	var words: Dictionary = Knocks.file()["words"]
	var strange: Array = of_who(h, ["stranger", "got"])
	equal(ring(h, strange[0])["then"], "", "the first ring")
	equal(ring(h, strange[2])["then"], "", "what it got is not found yet, so there is a reason to go on")
	equal(ring(h, strange[1])["then"], "", "now it is")
	for number: int in range(3, 18):
		var reply: Dictionary = ring(h, strange[number])
		equal(reply["then"], words["found_already"], "line %d of it" % (number + 1))
		check(not said(reply).contains("Look at the rest of its lines"), "nobody is sent back to it: " + said(reply))
	equal(ring(h, of_who(h, ["tries"])[0])["then"], "", "Micke is new")
	equal(ring(h, of_who(h, ["tries"])[1])["then"], words["found_already"], "and then he is not")
	equal(ring(h, by(h, {"name": "gittan"})[0])["then"], "", "she was never looked for")
	var last: Dictionary = ring(h, of_who(h, ["known"])[0])
	equal([last["then"], last["found"], c(h)["log"]["read"]], [words["found_all"], ["known", "tries", "stranger", "got"], true], "that was all of it")
	equal(ring(h, of_who(h, ["known"])[1])["then"], words["found_all"], "and it stays so")


## With seven addresses on the slip everything on the left still has room, also under the longest answer.
func test_the_left_side_has_room() -> void:
	var h: GameHost = at(2)
	for line: String in ["up", "from", "work_address"]:
		say(h, "micke", line)
	var sheet: LogSheet = on_the_desk(h)
	var people: Array = sheet._people.duplicate()
	while people.size() < 7:
		people.append(people[0])
	sheet._people = people
	sheet._marking = str(of_who(h, ["got"])[0]["id"])
	sheet.show_result(ring(h, of_who(h, ["got"])[0]))
	var tops: Array = [sheet._slip.position.y + sheet._slip.size.y, sheet._hides.position.y, sheet._list.position.y, sheet._said.position.y]
	for i: int in 3:
		check(tops[i] < tops[i + 1], "one under the other: " + str(tops))
	check(sheet._said.position.y < LogSheet.SIZE.y - 250.0, "room for what Jocke says: " + str(tops))
	sheet.free()
