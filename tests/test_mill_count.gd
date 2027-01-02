extends "res://tests/case_sawmill.gd"
## ping -c, and what Rolf makes of it: he asks for a test before he believes that it is done, and a number is an answer to him.

const OFFICE_IP := "192.168.0.10"
const SAW_IP := "192.168.0.20"


## One question a second, and the link turns when its time has come, as in the room. Returns the replies as true and false.
func count_over(h: GameHost, count: int, from: String = "m_pc", stop_after: int = 0) -> Array[bool]:
	var out: Array[bool] = []
	var left: float = float(mill(h)["seconds_left"])
	for number: int in range(1, (stop_after if stop_after > 0 else count) + 1):
		var result: Dictionary = does(h, PingCommand.new(from, SAW_IP if from == "m_pc" else OFFICE_IP, number, count))["ping"]
		equal(str(result["code"]) == "OK", bool(mill(h)["list_now"]), "reply %d says what the list does" % number)
		out.append(str(result["code"]) == "OK")
		left -= 1.0
		while left <= 0.0 and int(mill(h)["turns_left"]) > 0:
			does(h, LineTurnCommand.new())
			left += float(mill(h)["seconds_left"])
	return out


func _ids(h: GameHost) -> Array:
	return PlaceTalk.choices(h.get_state(), "rolf").map(func(choice: Dictionary) -> String: return str(choice["id"]))


func _text(h: GameHost, id: String) -> String:
	for choice: Dictionary in PlaceTalk.choices(h.get_state(), "rolf"):
		if str(choice["id"]) == id:
			return str(choice["text"])
	return ""


func test_the_count_is_the_hosts() -> void:
	var h: GameHost = shown_round()
	for bad: Array in [[1, 0], [0, 4], [5, 4], [1, 1001], [-1, 4], [1, -4]]:
		refused(h.submit(PingCommand.new("m_pc", SAW_IP, bad[0], bad[1])), "BAD_COUNT", str(bad), "count")
	does(h, PingCommand.new("m_pc", SAW_IP, 1000, 1000))
	equal(PingCommand.new("m_pc", SAW_IP).to_dict().has("count"), false, "a plain ping is sent as before")
	var again: PingCommand = NetCommand.from_dict(PingCommand.new("m_pc", SAW_IP, 3, 50).to_dict()) as PingCommand
	equal([again.number, again.count], [3, 50], "and with a count it can be sent on")


## Fifty over the bad cable: some come back, and the lost ones are in bursts. Wherever in its round the link is when it starts.
func test_fifty_over_the_bad_cable() -> void:
	for begin: int in 6:
		var h: GameHost = shown_round()
		for turn: int in begin:
			does(h, LineTurnCommand.new())
		var replies: Array[bool] = count_over(h, 50, "m_pc" if begin % 2 == 0 else "m_saw")
		var back: int = replies.count(true)
		check(back >= 20 and back <= 40, "%d of 50 came back" % back)
		var bursts: int = 0
		for at: int in 50:
			if not replies[at] and (at == 0 or replies[at - 1]):
				bursts += 1
		check(bursts >= 1 and bursts <= 3 and (50 - back) / bursts >= 5, "%d lost in %d bursts" % [50 - back, bursts])
		equal(mill(h)["lost"], [50, back], "the host has counted the same")
		equal(mill(h)["counted"], [], "and nothing that is good news")
		check(MillGuide.has_seen_it_go(h.get_state()), "it is a clue")
		check(_ids(h).has("count_lost"), "Rolf can be told")
		equal(_text(h, "count_lost"), "I sent 50 pings between the office and the saw house. %d of them came back." % back, "line 62")
		does(h, TalkCommand.new("rolf", "count_lost"))
		check(PlaceTalk.lines(h.get_state(), "rolf", "say/count_lost")[0].begins_with("50 out and only %d home." % back), "and he can count")
		check(not _ids(h).has("count_lost"), "once")


## He asks, it is tested, and he gets his number.
func test_he_asks_and_gets_a_number() -> void:
	for before: bool in [false, true]:
		var h: GameHost = shown_round()
		var lost: int = count_over(h, 50).count(true) if before else 0
		half(h)
		see_it_stay(h)
		step(h, "show_mill")
		equal(does(h, TalkCommand.new("rolf"))["topic"], "mill/can_you_test", "line 76")
		equal(_ids(h), ["will_test", "finished"], "line 77")
		does(h, TalkCommand.new("rolf", "will_test"))
		step(h, "count_mill")
		equal(Array(SiteLines.note(h.get_state(), {}, "count_mill")), ["at the computer in\nRolf's office, type", "ping -c 50 " + SAW_IP], "line 80")
		equal(does(h, TalkCommand.new("rolf"))["topic"], "mill/tested_yet", "line 81")
		equal(_ids(h), ["finished"], "he need not be given a number")
		equal(count_over(h, 50).count(false), 0, "a mended cable loses nothing")
		equal(mill(h)["counted"], [50, 50], "line 84")
		step(h, "show_mill")
		check(SiteLines.step(h.get_state(), {}, "show_mill", "say").contains("You sent 50"), "Jocke has seen it too")
		equal(does(h, TalkCommand.new("rolf"))["topic"], "mill/how_did_it_go", "line 87")
		var told: String = "count_both" if before else "count_all"
		equal(_ids(h), [told, "finished"], "line 89")
		check(_text(h, told).contains("50 came back") and (not before or _text(h, told).contains("%d came back" % lost)), _text(h, told))
		does(h, TalkCommand.new("rolf", told))
		equal(_ids(h), ["finished"], "line 92")
		equal(does(h, TalkCommand.new("rolf"))["topic"], "mill/is_it_done", "line 93")
		equal(does(h, ShowWorkCommand.new("mill"))["topic"], "mill/mended", "line 94")
		step(h, "home_mill")


## Who has tested it already is not asked to.
func test_he_asks_less_of_somebody_who_has_counted() -> void:
	var h: GameHost = shown_round()
	half(h)
	count_over(h, 100, "m_saw", 23)
	equal(mill(h)["counted"], [23, 23], "stopped early, and it still counts")
	step(h, "show_mill", "a ping over the yard is as good as looking")
	equal(does(h, TalkCommand.new("rolf"))["topic"], "mill/is_it_done", "line 105")
	equal(_ids(h), ["count_all", "finished"], "line 106")


func test_what_is_no_answer() -> void:
	var h: GameHost = shown_round()
	half(h)
	count_over(h, 4)
	equal(mill(h)["counted"], [], "four say too little")
	for number: int in range(1, 51):
		does(h, PingCommand.new("m_pc", "192.168.0.1", number, 50))
	equal(mill(h)["counted"], [], "and the router is not over the yard")
	for number: int in range(1, 51):
		does(h, PingCommand.new("m_saw", SAW_IP, number, 50))
	equal(mill(h)["counted"], [], "nor is the computer itself")
	count_over(h, 50)
	equal(mill(h)["counted"], [50, 50], "line 121")
	does(h, DisconnectCableCommand.new(cable_in(h, "m_saw/eth0"), "m_saw/eth0"))
	equal(mill(h)["counted"], [], "what was counted before it broke again is worth nothing")


## Asking, testing, looking and telling in every order: there is always a step, and Rolf can always be told.
func test_in_any_order() -> void:
	for order: Array in _orders_of(["ask", "count", "look", "leave"]):
		var h: GameHost = shown_round()
		half(h)
		for act: String in order:
			match act:
				"ask":
					does(h, TalkCommand.new("rolf"))
				"count":
					count_over(h, 50)
				"look":
					does(h, LookCommand.new("m_saw"))
				"leave":
					does(h, GoCommand.new("garage"))
					does(h, GoCommand.new("mill"))
			check(Guide.step(h.get_state()) in ["see_list", "count_mill", "show_mill"], "%s after %s in %s" % [Guide.step(h.get_state()), act, order])
			check(_ids(h).has("finished"), "%s: he can be told after %s" % [order, act])
		step(h, "show_mill", str(order))
		does(h, ShowWorkCommand.new("mill"))
		step(h, "home_mill", str(order))


func _orders_of(items: Array) -> Array:
	if items.size() < 2:
		return [items]
	var out: Array = []
	for first: Variant in items:
		for rest_of_it: Array in _orders_of(items.filter(func(item: Variant) -> bool: return item != first)):
			out.append([first] + rest_of_it)
	return out


func test_it_is_saved() -> void:
	var h: GameHost = shown_round()
	count_over(h, 50)
	half(h)
	does(h, TalkCommand.new("rolf"))
	count_over(h, 50)
	var saved: Dictionary = JSON.parse_string(JSON.stringify(h.to_save()))
	var other: GameHost = host()
	check(other.load_save(saved), "it loads")
	equal([mill(other)["counted"], mill(other)["lost"]], [mill(h)["counted"], mill(h)["lost"]], "line 168")
	for field: String in ["run", "lost", "counted"]:
		(saved["firm"]["mill"] as Dictionary).erase(field)
	check(other.load_save(saved), "and so does one from before there was a count")
	step(other, "count_mill", "which goes on")
	saved["firm"]["mill"]["counted"] = [50]
	check(not host().load_save(saved), "half a number is no number")


## The card says where he goes, and not what time it is.
func test_no_clock_on_the_card() -> void:
	for words: String in ["walks", "walks_short"]:
		check(not SiteTalk.words("rolf/mill/" + words).contains("{"), SiteTalk.words("rolf/mill/" + words))
	var h: GameHost = shown_round()
	half(h)
	var clock: int = int(firm(h)["clock"])
	does(h, ShowWorkCommand.new("mill"))
	check(int(firm(h)["clock"]) - clock >= 20, "it still takes its time")


func test_how_it_is_typed() -> void:
	for typed: Array in [["ping 1.2.3.4", "1.2.3.4", -1], ["ping -c 50 1.2.3.4", "1.2.3.4", 50], ["ping -c50 1.2.3.4", "1.2.3.4", 50], ["ping 1.2.3.4 -c 7", "1.2.3.4", 7],
			["ping -c 0 1.2.3.4", "1.2.3.4", 0], ["ping -c 5 name.example", "name.example", 5],
			["ping -n 4 1.2.3.4", "1.2.3.4", 4], ["ping -n50 1.2.3.4", "1.2.3.4", 50], ["ping 1.2.3.4 -n 7", "1.2.3.4", 7], ["ping 1.2.3.4 -n7", "1.2.3.4", 7], ["ping -n 0 1.2.3.4", "1.2.3.4", 0],
			["ping /n 4 1.2.3.4", "1.2.3.4", 4], ["ping /n50 1.2.3.4", "1.2.3.4", 50], ["ping 1.2.3.4 /n 7", "1.2.3.4", 7], ["ping 1.2.3.4 /n7", "1.2.3.4", 7], ["ping /n 0 1.2.3.4", "1.2.3.4", 0]]:
		equal(PcScreen.read_ping((typed[0] as String).split(" ", false)), {"target": typed[1], "count": typed[2]}, str(typed[0]))
	for wrong: String in ["ping", "ping -c 50", "ping -c x 1.2.3.4", "ping -c", "ping -t 1.2.3.4", "ping 1.2.3.4 1.2.3.5", "ping -c 1.2.3.4",
			"ping -n 50", "ping -n x 1.2.3.4", "ping -nx 1.2.3.4", "ping -n", "ping -n 1.2.3.4", "ping 1.2.3.4 -n",
			"ping /n 50", "ping /n x 1.2.3.4", "ping /nx 1.2.3.4", "ping /n", "ping /n 1.2.3.4", "ping 1.2.3.4 /n"]:
		equal(PcScreen.read_ping(wrong.split(" ", false)), {}, wrong)
	equal([PcScreen.lost_percent(50, 50), PcScreen.lost_percent(50, 31), PcScreen.lost_percent(1000, 999), PcScreen.lost_percent(1000, 1), PcScreen.lost_percent(4, 0)], [0, 38, 1, 99, 100], "line 194")
	check(PcScreen.count_step(50) * 50 <= 13.0 and PcScreen.count_step(4) == PcScreen.PING_STEP, "fifty are no wait")


## What help and the refusal show can be typed as it stands there.
func test_what_is_shown_can_be_typed() -> void:
	var reply: Dictionary = host().submit(PingCommand.new("pc1", "192.168.1.20", 1, 0))
	refused(reply, "BAD_COUNT", "none at all", "count")
	var example: String = str(reply["text"]).trim_prefix("Type it like ").get_slice(",", 0)
	check(example.begins_with("ping -n "), "the refusal names -n: " + example)
	equal(PcScreen.read_ping(example.split(" ", false)), {"target": "192.168.1.20", "count": 50}, example)
	for dns: bool in [false, true]:
		# Only the parts that the command prompt writes to, since there is no window here.
		var screen := PcScreen.new()
		screen._output = RichTextLabel.new()
		screen._input = LineEdit.new()
		screen._why = Button.new()
		for part: Control in [screen._output, screen._input, screen._why]:
			screen.add_child(part)
		screen._features["dns"] = dns
		screen._on_command("help")
		var shown: Array = Array(screen._lines).filter(func(line: String) -> bool: return line.contains("ping -n "))
		equal(shown.size(), 1, "help names -n once, with dns %s" % dns)
		for line: String in shown:
			var typed: String = line.strip_edges().get_slice("  ", 0).replace("<ip>", "192.168.1.20")
			equal(PcScreen.read_ping(typed.split(" ", false)), {"target": "192.168.1.20", "count": 50}, typed)
		screen.free()
