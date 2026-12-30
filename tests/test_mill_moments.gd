extends "res://tests/case_sawmill.gd"
## The order list, a ping each way, what the list itself asks for, and the lamps at both ends, asked at the same moment. They
## never disagree: not while the link comes and goes, not half way through the work, and not when it is put right.

const LONGEST := 60.0            ## seconds. Whoever stands there that long sees both


## Asks everything at once, twice, and says whether there is contact.
func _agree(h: GameHost, label: String) -> bool:
	var turn: int = int(mill(h)["turn"])
	var now: bool = bool(mill(h)["list_now"])
	for again: int in 2:
		for way: Array in [["m_saw", "192.168.0.10"], ["m_pc", "192.168.0.20"]]:
			var result: Dictionary = ping(h, way[0], way[1])
			equal(str(result["code"]) == "OK", now, "%s: ping from %s, %s" % [label, way[0], result["code"]])
			equal((result["forward"] as Array).is_empty(), false, label + ": there is a trace")
			equal(bool(mill(h)["list_now"]), now, label + ": a ping does not move the list")
		equal(str(connects(h, "m_saw", "192.168.0.10", 5150)["code"]) == "OK", now, label + ": what the list asks for")
	equal(int(mill(h)["turn"]), turn, label + ": asking changes nothing")
	equal(mill(h)["list_now"], h.get_state()["firm"]["mill"]["list_now"], label + ": told once")
	for cable: Dictionary in h.get_state()["cables"]:
		if str(cable["a"]).begins_with("m_"):
			equal(_lit(h, str(cable["a"])), _lit(h, str(cable["b"])), "%s: the lamps at both ends of %s" % [label, cable["a"]])
	if str(device(h, "m_saw")["ports"]["eth0"]["peer"]) == "m_office/5":
		equal([_lit(h, "m_saw/eth0"), _lit(h, "m_office/5")], [now, now], label + ": the lamps of the long cable")
	return now


func _lit(h: GameHost, port: String) -> bool:
	return bool(device(h, port.get_slice("/", 0))["ports"][port.get_slice("/", 1)]["lit"])


func test_a_whole_evening() -> void:
	var h: GameHost = shown_round()
	var before: bool = _agree(h, "at first")
	var lasted: float = float(mill(h)["seconds_left"])
	for turn: int in 40:
		does(h, LineTurnCommand.new())
		var now: bool = _agree(h, "turn %d" % turn)
		equal(now, not before, "it turns every time")
		var lasts: float = float(mill(h)["seconds_left"])
		check(lasts > 12.0 and lasts + lasted < LONGEST, "time enough to type, and both within a minute: %.1f and %.1f" % [lasted, lasts])
		if turn % 5 == 0:
			does(h, LookCommand.new(["m_saw", "mark_shed"][turn % 2]))
			equal(_agree(h, "after something else"), now, "looking does not move it")
		if turn % 7 == 0:
			h = reloaded(h)
			equal(_agree(h, "loaded"), now, "nor does loading")
		before = now
		lasted = lasts


## The evening gets later by what is done, and that has nothing to do with the link.
func test_the_clock_does_not_move_it() -> void:
	var h: GameHost = shown_round()
	for turn: int in 2:
		var now: bool = _agree(h, "at first")
		for minute: int in 25:
			h._sim.firm.clock += 1
			equal(_agree(h, "minute %d" % minute), now, "still the same")
		does(h, LineTurnCommand.new())


func test_the_same_again_from_the_same_save() -> void:
	var one: GameHost = shown_round()
	var other: GameHost = reloaded(one)
	for turn: int in 25:
		for h: GameHost in [one, other]:
			does(h, LineTurnCommand.new())
		equal([mill(one)["turn"], mill(one)["list_now"], mill(one)["seconds_left"]], [mill(other)["turn"], mill(other)["list_now"], mill(other)["seconds_left"]], "turn %d" % turn)
	var saved: Dictionary = shown_round().to_save()
	(saved["firm"]["mill"] as Dictionary).erase("turn")
	var old: GameHost = host()
	check(old.load_save(JSON.parse_string(JSON.stringify(saved)) as Dictionary), "a save from before loads")
	_agree(old, "and goes on")


## Every way of putting it right, one thing at a time. Then it never goes away again.
func test_before_and_after_each_way() -> void:
	var ways: Dictionary = {
		"half": ["box", "cut", ["m_office/5", "m_half/1"], ["m_half/2", "m_saw/eth0"]],
		"router": ["box", "cut", ["m_router/lan3", "m_half/4"], ["m_half/7", "m_saw/eth0"]],
		"fibre": ["fibre_set", ["m_fo/fibre", "m_fs/fibre"], ["m_office/6", "m_fo/lan"], "unplug", ["m_fs/lan", "m_saw/eth0"]],
	}
	for way: String in ways:
		var h: GameHost = shown_round()
		if way == "fibre":
			fetch(h, "fibre_set")
		var acts: Array = ways[way]
		for at: int in acts.size():
			if acts[at] is Array:
				join(h, acts[at][0], acts[at][1])
			elif str(acts[at]) == "cut":
				cut(h)
			elif str(acts[at]) == "unplug":
				unplug(h, "m_saw/eth0")
			else:
				put_up(h, "fibre_set" if way == "fibre" else "s8_rolf")
			for turn: int in 3:
				_agree(h, "%s, step %d" % [way, at])
				h.submit(LineTurnCommand.new())
		_stays(h, way)


func _stays(h: GameHost, label: String) -> void:
	works(h, label)
	refused(h.submit(LineTurnCommand.new()), "NOTHING_TURNS", label)
	for turn: int in 20:
		h._sim.firm.mill.turn += 1
		h._sim._site_found = {}
		equal(_agree(h, "%s, turn %d" % [label, turn]), true, label + ": it never goes away")
		equal(_lit(h, "m_saw/eth0"), true, label + ": lit")


## A new cable of the same kind is no better.
func test_a_new_cable_is_the_same() -> void:
	var h: GameHost = shown_round()
	fetch(h, "drum")
	put_up(h, "drum")
	var seen: Dictionary = {}
	for turn: int in 6:
		seen[_agree(h, "the drum, turn %d" % turn)] = true
		does(h, LineTurnCommand.new())
	equal(seen.size(), 2, "it comes and goes")


## Whoever sees that the list is gone, and pings then, has the proof. Rolf is offered something when both numbers are read.
func test_the_proof_is_there_when_the_list_is_gone() -> void:
	for start: int in 10:
		var h: GameHost = shown_round()
		h._sim.firm.mill.turn = start
		h._sim._site_found = {}
		does(h, LookCommand.new("mark_saw"))
		var waited: float = 0.0
		while bool(mill(h)["list_now"]):
			waited += float(mill(h)["seconds_left"])
			does(h, LineTurnCommand.new())
		check(waited < 30.0, "waited %.1f seconds" % waited)
		equal(SiteTalk.says(h.get_state(), "rolf").has("half"), false, "not yet")
		equal(ping(h, "m_saw", "192.168.0.10")["code"], "LINK_COMES_AND_GOES", "from turn %d" % start)
		equal(SiteTalk.says(h.get_state(), "rolf").has("half"), false, "nobody has counted the metres yet")
		does(h, LookCommand.new("mark_office"))
		check(SiteTalk.says(h.get_state(), "rolf").has("half"), "now")


func test_only_there() -> void:
	var h: GameHost = shown_round()
	does(h, GoCommand.new("garage"))
	refused(h.submit(LineTurnCommand.new()), "NOTHING_TURNS", "nobody stands there")
