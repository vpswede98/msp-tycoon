extends "res://tests/case_care.gd"
## A paper with lines, done one after another: net/slip_runner.gd. The clinic in October is the place: the reception PC has the journal and stands in
## port 2 of the switch under the desk, and the treatment room PC opens it from wall socket 1.

const OURS_THERE := "dragan"
const REC := "k_rec/eth0"
const REC_IN := "k_desk/2"
const REC_NEW := "k_desk/6"
const TREAT := "k_treat/eth0"
const TREAT_IN := "k_panel/r1"


func _clinic() -> GameHost:
	var h: GameHost = at(5)
	equal([h._sim.peer_of(REC), h._sim.peer_of(TREAT), h._sim.peer_of(REC_NEW)], [REC_IN, TREAT_IN, ""], "the cables these tests count on")
	return h


func _out(id: String, port: String) -> Dictionary:
	return {"id": id, "op": "take_out", "port": port}


func _in(id: String, a: String, b: String) -> Dictionary:
	return {"id": id, "op": "put_in", "a": a, "b": b}


func _journal(id: String, if_not: String = "") -> Dictionary:
	return {"id": id, "op": "try", "site": "clinic", "need": "journal", "if_not": if_not}


## Nobody has this address, so it never works.
func _nowhere(id: String, if_not: String = "") -> Dictionary:
	return {"id": id, "op": "try", "from": "k_treat", "address": "192.168.1.250", "port": 80, "proto": "tcp", "if_not": if_not}


## Do the paper, and look at what has to be so whatever is on it.
func _run(h: GameHost, slips: Array, doer: Callable = Callable()) -> Dictionary:
	var sim: NetworkSim = h._sim
	var kept: Array = slips.duplicate(true)
	var chance: int = sim._rng.state
	var clock: int = sim.firm.clock
	var place: String = sim.place
	var out: Dictionary = SlipRunner.run(sim, OURS_THERE, "clinic", slips, doer)
	equal(out["problem"], {}, "the paper is done")
	equal(slips, kept, "the paper is as it was")
	equal([sim.who, sim.place, sim.people.has(OURS_THERE)], [NetworkSim.PLAYER, place, false], "they have gone home, and the player stands where they stood")
	equal(sim._rng.state, chance, "nothing is left to chance")
	equal(sim._links, CableLength.View.NOW, "links are looked at as before")
	equal(sim.firm.clock, mini(clock + int(out["minutes"]), sim.firm.latest_clock()), "the clock has gone on")
	return out


func _how(out: Dictionary) -> Array:
	return (out["said"] as Array).map(func(one: Dictionary) -> String: return "%s %s" % [one["id"], one["how"]])


func _result(out: Dictionary) -> Array:
	return [out["tried"], out["works"], out["went_back"], out["left"]]


# ---------------------------------------------------------------------------

func test_a_paper_that_works() -> void:
	var h: GameHost = _clinic()
	var out: Dictionary = _run(h, [_out("a", REC), _in("b", REC, REC_NEW), _journal("c", "undo")])
	equal(_how(out), ["a done", "b done", "c works"], "line by line")
	equal(_result(out), [true, true, false, false], "what came of it")
	equal(h._sim.peer_of(REC), REC_NEW, "the cable is in its new port")
	equal(int(out["minutes"]), 4, "1 minute to pull it out, 2 to put it in and 1 to try")
	reloaded(h)


func test_undo_puts_it_back_and_stops() -> void:
	var h: GameHost = _clinic()
	var mended: bool = SiteCheck.judge(h._sim, "clinic")["mended"]
	var out: Dictionary = _run(h, [_out("a", REC), _journal("b", "undo"), _out("c", TREAT), _journal("d")])
	equal(_how(out), ["a done", "b fails", "a back", "c not_reached", "d not_reached"], "line by line")
	equal(_result(out), [true, false, true, false], "what came of it")
	equal([h._sim.peer_of(REC), h._sim.peer_of(TREAT)], [REC_IN, TREAT_IN], "everything is where it was")
	check(str(out["said"][1]["text"]) != "", "they say why it did not work")
	equal(SiteCheck.judge(h._sim, "clinic")["mended"], mended, "the clinic can work as before")
	reloaded(h)


## The last thing done is undone first: the port has to be free again before the old cable can go back.
func test_undo_goes_backwards() -> void:
	var h: GameHost = _clinic()
	var out: Dictionary = _run(h, [_out("a", REC), _in("b", REC, REC_NEW), _out("c", TREAT), _in("d", TREAT, REC_IN), _nowhere("e", "undo")])
	equal(_how(out), ["a done", "b done", "c done", "d done", "e fails", "d back", "c back", "b back", "a back"], "line by line")
	equal([h._sim.peer_of(REC), h._sim.peer_of(TREAT), h._sim.peer_of(REC_NEW)], [REC_IN, TREAT_IN, ""], "everything is where it was")


func test_undo_goes_no_further_than_the_last_try_that_worked() -> void:
	var h: GameHost = _clinic()
	var out: Dictionary = _run(h, [_out("a", REC), _in("b", REC, REC_NEW), _journal("c", "undo"), _out("d", TREAT), _journal("e", "undo")])
	equal(_how(out), ["a done", "b done", "c works", "d done", "e fails", "d back"], "line by line")
	equal(_result(out), [true, false, true, false], "what came of it")
	equal([h._sim.peer_of(REC), h._sim.peer_of(TREAT)], [REC_NEW, TREAT_IN], "what had worked stays")


## A try that failed and said to go on is no place to go back to.
func test_undo_goes_past_a_try_that_did_not_work() -> void:
	var h: GameHost = _clinic()
	var out: Dictionary = _run(h, [_out("a", REC), _journal("b"), _out("c", TREAT), _journal("d", "undo")])
	equal(_how(out), ["a done", "b fails", "c done", "d fails", "c back", "a back"], "line by line")
	equal([h._sim.peer_of(REC), h._sim.peer_of(TREAT)], [REC_IN, TREAT_IN], "both are back")


func test_leave_stops_with_everything_as_it_is() -> void:
	var h: GameHost = _clinic()
	var out: Dictionary = _run(h, [_out("a", REC), _journal("b", "leave"), _in("c", REC, REC_NEW)])
	equal(_how(out), ["a done", "b fails", "c not_reached"], "line by line")
	equal(_result(out), [true, false, false, true], "what came of it")
	equal(h._sim.peer_of(REC), "", "the cable hangs loose")


func test_with_nothing_said_they_go_on() -> void:
	var h: GameHost = _clinic()
	var plain: Dictionary = _journal("b")
	plain.erase("if_not")
	var out: Dictionary = _run(h, [_out("a", REC), plain, _in("c", REC, REC_NEW), _journal("d")])
	equal(_how(out), ["a done", "b fails", "c done", "d works"], "line by line")
	equal(_result(out), [true, true, false, false], "the last try is what counts")


func test_nothing_tried() -> void:
	var h: GameHost = _clinic()
	var out: Dictionary = _run(h, [_out("a", REC)])
	equal([_how(out), _result(out)], [["a done"], [false, false, false, false]], "they cannot say whether it works")


func test_a_line_that_is_refused_changes_nothing_and_the_next_is_taken() -> void:
	var h: GameHost = _clinic()
	var out: Dictionary = _run(h, [_in("a", REC, REC_NEW), _out("b", REC_NEW), _in("c", "k_desk/9", "k_nobody/1"), _out("d", "k_nobody/1"), {"id": "e", "op": "restart", "device": "k_desk"},
			{"id": "f", "op": "restart", "device": "k_nobody"}, {"id": "g", "op": "update", "device": "k_nobody"}, _out("h", "switch/1"), _journal("i"), _nowhere("j", "undo")])
	equal(_how(out), ["a refused", "b refused", "c refused", "d refused", "e refused", "f refused", "g refused", "h refused", "i works", "j fails", "j nothing_back"], "line by line")
	equal(_result(out), [true, false, false, false], "there was nothing to put back")
	for one: Dictionary in (out["said"] as Array).slice(0, 8):
		check(str(one["text"]) != "" and not str(one["text"]).contains("{"), "%s is refused in words: %s" % [one["id"], one["text"]])
	equal(h._sim.peer_of(REC), REC_IN, "nothing was touched")


func test_a_try_of_something_that_is_not_there_fails() -> void:
	var h: GameHost = _clinic()
	var out: Dictionary = _run(h, [{"id": "a", "op": "try", "site": "clinic", "need": "tea"}, {"id": "b", "op": "try", "site": "the moon", "need": "journal"},
			{"id": "c", "op": "try", "from": "k_nobody", "address": "192.168.1.1", "port": 80, "proto": "tcp"}])
	equal(_how(out), ["a fails", "b fails", "c fails"], "line by line")


# ---------------------------------------------------------------------------

func _pc(h: GameHost) -> Array:
	return [h._sim.dev("k_rec").patch, h._sim.dev("k_rec").restart, h._sim.dev("k_rec").guard]


func test_an_update_and_its_restart() -> void:
	var update: Array = [{"id": "a", "op": "update", "device": "k_rec"}, {"id": "b", "op": "restart", "device": "k_rec"}]
	var h: GameHost = _clinic()
	var before: Array = _pc(h).duplicate(true)
	equal([before[0], before[1]], [0, false], "it has not had it")
	equal(_how(_run(h, update + [_journal("c", "undo")])), ["a done", "b done", "c works"], "line by line")
	equal([_pc(h)[0], _pc(h)[1]], [1, false], "it is in, and nothing waits")

	h = _clinic()
	equal(_how(_run(h, update + [_nowhere("c", "undo")])), ["a done", "b done", "c fails", "b back", "a back"], "line by line, undone")
	equal(_pc(h), before, "the computer is as it was")

	h = _clinic()
	equal(_how(_run(h, [update[0], _nowhere("c", "undo")])), ["a done", "c fails", "a back"], "undone before it was restarted")
	equal(_pc(h), before, "the computer is as it was then too")


## A restart cannot be undone. The update it finished can be taken off.
func test_the_restart_of_an_update_somebody_else_installed() -> void:
	var restart: Dictionary = {"id": "a", "op": "restart", "device": "k_rec"}
	for one: Array in [[true, 0], [false, 1]]:
		var h: GameHost = _clinic()
		h._sim.dev("k_rec").patch = 1
		h._sim.dev("k_rec").restart = one[0]
		equal(_how(_run(h, [restart, _nowhere("b", "undo")])), ["a done", "b fails", "a back"], "line by line")
		equal([_pc(h)[0], _pc(h)[1]], [one[1], false], "with an update waiting: %s" % str(one[0]))


## SetGuardCommand answers NOT_YET until the firewall's page is built, and then this line is refused like any other. When it is built, this asks for all of it.
func test_a_port_let_in() -> void:
	var line: Dictionary = {"id": "a", "op": "let_in", "device": "k_rec", "proto": "tcp", "port": 8400, "from": "near"}
	var h: GameHost = _clinic()
	h._sim.dev("k_rec").patch = 2
	h._sim.dev("k_rec").guard = {"on": true, "open": []}
	equal(_how(_run(h, [_journal("b")])), ["b fails"], "the firewall is shut")
	var out: Dictionary = _run(h, [line, _journal("b")])
	if str(out["said"][0]["how"]) == "refused":
		equal([_how(out), _pc(h)[2]], [["a refused", "b fails"], {"on": true, "open": []}], "nothing has changed")
		return
	var opened_up: Dictionary = {"on": true, "open": [{"proto": "tcp", "port": 8400, "from": "near"}]}
	equal([_how(out), _pc(h)[2]], [["a done", "b works"], opened_up], "it is let in")
	equal(_how(_run(h, [line, _nowhere("b", "undo")])), ["a done", "b fails", "a back"], "it was there already")
	equal(_pc(h)[2], opened_up, "so it is left there")
	h._sim.dev("k_rec").guard = {"on": true, "open": []}
	equal(_how(_run(h, [line, _nowhere("b", "undo")])), ["a done", "b fails", "a back"], "line by line")
	equal(_pc(h)[2], {"on": true, "open": []}, "the line is gone again")


# ---------------------------------------------------------------------------

func test_somebody_with_a_way_of_their_own() -> void:
	var asked: Array = []
	var doer: Callable = func(_sim: NetworkSim, who: String, slip: Dictionary) -> Dictionary:
		asked.append("%s %s" % [who, slip["op"]])
		if str(slip["op"]) == "restart":
			return NetCommand.accept().merged({"minutes": 7, "undo": [{"op": "his_way_back"}]})
		return NetCommand.accept() if str(slip["op"]) == "his_way_back" else {}
	var h: GameHost = _clinic()
	var out: Dictionary = _run(h, [_out("a", REC), {"id": "b", "op": "restart", "device": "k_desk"}, _journal("c", "undo")], doer)
	equal(_how(out), ["a done", "b done", "c fails", "b back", "a back"], "line by line")
	equal(asked, ["dragan take_out", "dragan restart", "dragan his_way_back", "dragan put_in"], "what they were asked")
	equal(int(out["minutes"]), 1 + 7 + 1 + 2, "their minutes count")


func test_whoever_was_there_stays_there() -> void:
	var h: GameHost = _clinic()
	h._sim.add_person(OURS_THERE, "clinic")
	var out: Dictionary = SlipRunner.run(h._sim, OURS_THERE, "clinic", [_out("a", REC)])
	equal([out["problem"], _how(out), h._sim.people.get(OURS_THERE, "")], [{}, ["a done"], "clinic"], "nobody drives, and nobody goes home")


func test_a_place_nobody_can_go_to() -> void:
	var h: GameHost = _clinic()
	var before: String = JSON.stringify(h.to_save())
	var out: Dictionary = SlipRunner.run(h._sim, OURS_THERE, "the moon", [_out("a", REC)])
	refused(out["problem"], "UNKNOWN_PLACE", "the moon", "place")
	equal([out["said"], out["minutes"], h._sim.people.has(OURS_THERE), h._sim.who], [[], 0, false, NetworkSim.PLAYER], "nothing was done")
	equal(JSON.stringify(h.to_save()), before, "and nothing has changed")


func test_a_paper_that_cannot_be_read_is_not_begun() -> void:
	var papers: Dictionary = {
		"empty": [],
		"no line": ["take_out"],
		"no id": [{"op": "take_out", "port": REC}],
		"an empty id": [_out("", REC)],
		"twice the same id": [_out("a", REC), _journal("a")],
		"nothing we do": [{"id": "a", "op": "burn", "device": "k_rec"}],
		"no op": [{"id": "a", "port": REC}],
		"no port": [{"id": "a", "op": "take_out"}],
		"a port that is a number": [{"id": "a", "op": "take_out", "port": 4}],
		"half a cable": [{"id": "a", "op": "put_in", "a": REC}],
		"no device": [{"id": "a", "op": "update", "device": ""}],
		"a try of nothing": [{"id": "a", "op": "try", "if_not": "undo"}],
		"a try without its need": [{"id": "a", "op": "try", "site": "clinic"}],
		"both kinds of try": [_nowhere("a").merged({"site": "clinic", "need": "journal"})],
		"an address that is none": [_nowhere("a").merged({"address": "192.168.1"}, true)],
		"port 0 tried": [_nowhere("a").merged({"port": 0}, true)],
		"a port too high": [_nowhere("a").merged({"port": 65536}, true)],
		"an unknown proto": [_nowhere("a").merged({"proto": "icmp"}, true)],
		"an unknown if_not": [_journal("a", "panic")],
		"if_not that is no word": [_journal("a").merged({"if_not": 1}, true)],
		"if_not on what is no try": [_out("a", REC).merged({"if_not": "undo"})],
		"one good and one bad": [_out("a", REC), {"id": "b", "op": "burn"}],
	}
	var h: GameHost = _clinic()
	var before: String = JSON.stringify(h.to_save())
	for name: String in papers:
		refused(SlipRunner.check(papers[name]), "BAD_VALUE", name, "slips")
		var out: Dictionary = SlipRunner.run(h._sim, OURS_THERE, "clinic", papers[name])
		refused(out["problem"], "BAD_VALUE", name, "slips")
		equal([out["said"], out["minutes"], h._sim.people.has(OURS_THERE)], [[], 0, false], name + ": nobody went")
	equal(JSON.stringify(h.to_save()), before, "nothing has changed")
	for good: Array in [[_out("a", REC)], [_journal("a", "leave")], [_nowhere("a", "undo")], [{"id": "a", "op": "let_in", "device": "k_rec", "proto": "tcp", "port": 0, "from": "any"}]]:
		check(bool(SlipRunner.check(good)["ok"]), "it can be read: %s" % str(good))
