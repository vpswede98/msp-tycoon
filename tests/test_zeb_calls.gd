extends "res://tests/case_zeb.gd"
## What Zeb says and does on the phone.


## Every place is in the same simulation, so a name that two of them use would take a machine away from the other one.
func test_no_two_places_have_a_device_with_the_same_id() -> void:
	var h: GameHost = on_phone("two")
	var found: Dictionary = {}
	for device_id: String in h._sim._device_order:
		check(not found.has(device_id), device_id + " is there twice")
		found[device_id] = true
	var all: Dictionary = OutWork.read_file(NetworkSim.SITES_PATH).merged(OutWork.read_file(Zeb.SITES_PATH))
	var of: Dictionary = {}
	for site: String in all:
		if not all[site] is Dictionary:
			continue
		for device: Dictionary in (all[site] as Dictionary).get("devices", []) as Array:
			check(not of.has(device["id"]), "%s is at %s and at %s" % [device["id"], of.get(device["id"], ""), site])
			of[device["id"]] = site


func test_every_way_works() -> void:
	for id: String in WAYS:
		for way: Array in WAYS[id]:
			solve(on_phone(id), way)


## The three ways at the bowling hall cost what they cost, and the dearest one is worse.
func test_the_ways_at_the_bowling_hall() -> void:
	var h: GameHost = on_phone("bowling")
	var money: int = h._sim.firm.money
	does(h, AskZebCommand.new("place", "around", ""))
	tell(h, ["box", "r5", "b_kiosk"])
	tell(h, ["cable", "b_card", "b_r5"])
	equal(h._sim.firm.money, money - 695, "bought")
	equal(_ok(h, "card"), true, "the card machine works behind a second router")
	equal(_ok(h, "stock"), false, "but the shoe counter does not reach the kiosk")
	var reply: Dictionary = tell(h, ["take_back", "b_r5", ""])
	equal(h._sim.firm.money, money, "and back: " + str(reply["text"]))
	equal(_ok(h, "stock"), true, "as it was")
	tell(h, ["box", "s8", "b_kiosk"])
	tell(h, ["cable", "b_card", "b_s8"])
	var done: Dictionary = does(h, HangUpZebCommand.new("done"))
	equal(done["parts"], 249, "the customer pays for it")
	check(str(done["text"]).contains("free ports in the kiosk"), "and there is room for more")


func _ok(h: GameHost, need: String) -> bool:
	return net_state(h, str(call_of(h)["id"])).filter(func(one: Dictionary) -> bool: return one["id"] == need)[0]["ok"]


func test_half_a_mend_is_told_as_half() -> void:
	var h: GameHost = on_phone("driving")
	var reply: Dictionary = tell(h, ["address", "d_two", "itself"])
	check(not bool(reply["works"]) and str(reply["text"]).contains("theory computer 2 has internet") and str(reply["text"]).contains("now theory computer 2 cant print"), str(reply["text"]))


func test_he_asks_before_something_that_works_goes_off() -> void:
	var h: GameHost = on_phone("driving")
	var reply: Dictionary = does(h, SuggestZebCommand.new("take_out", "d_two", ""))
	check(bool(reply["asks"]), "he asks")
	equal(call_of(h)["asks"]["kind"], "take_out", "and it stands in the state")
	check(h._sim.peer_of("d_two/eth0") != "", "nothing is done yet")
	does(h, AskZebCommand.new("d_switch", "all"))
	equal(call_of(h)["asks"], {}, "anything else leaves it")
	does(h, SuggestZebCommand.new("take_out", "d_two", "", true))
	equal(h._sim.peer_of("d_two/eth0"), "", "now it is")


func test_a_ring_is_taken_out_again() -> void:
	var h: GameHost = on_phone("bowling")
	does(h, AskZebCommand.new("place", "around", ""))
	tell(h, ["take_out", "b_cam", ""])
	tell(h, ["box", "s8", "b_kiosk"])
	tell(h, ["cable", "b_box/lan4", "b_wall/s2"])
	var before: String = JSON.stringify(h._sim._cables.values().map(func(cable: Dictionary) -> Array: return [cable["a"], cable["b"]]))
	var reply: Dictionary = tell(h, ["cable", "b_wall/k2", "b_s8/7"])
	check(str(reply["text"]).contains("round and round"), str(reply["text"]))
	equal(h._sim.peer_of("b_s8/7"), "", "out again")
	equal(JSON.stringify(h._sim._cables.values().map(func(cable: Dictionary) -> Array: return [cable["a"], cable["b"]])), before, "everything else as it was")


func test_what_cannot_be_done_says_why() -> void:
	var h: GameHost = on_phone("bowling")
	does(h, AskZebCommand.new("place", "around", ""))
	for pair: Array in [[["cable", "b_card", "b_box"], "full"], [["cable", "b_card", "b_box/lan2"], "same room"], [["cable", "b_card", "b_kiosk"], "just those two"], [["take_out", "b_card", ""], "nothing in"],
			[["address", "b_desk", "itself"], "already asks"], [["cable", "b_box/lan1", "b_desk"], "already like that"]]:
		var reply: Dictionary = does(h, SuggestZebCommand.new(pair[0][0], pair[0][1], pair[0][2]))
		check(str(reply["text"]).contains(pair[1]), "%s: %s" % [pair[0], reply["text"]])


## A line may be drawn from the empty hole to the one with the cable. What is said and what is done are the same thing.
func test_a_line_from_the_empty_hole() -> void:
	var h: GameHost = on_phone("bowling")
	does(h, AskZebCommand.new("place", "around", ""))
	equal(ZebCall.suggestion_text(h._sim, "cable", "b_wall/s2", "b_wall/s1"), ZebCall.suggestion_text(h._sim, "cable", "b_wall/s1", "b_wall/s2"), "the same words both ways")
	var far: String = h._sim.peer_of("b_wall/s1")
	check(far != "" and h._sim.peer_of("b_wall/s2") == "", "a cable in the left one only")
	check(ZebCall.suggestion_text(h._sim, "cable", "b_wall/s2", "b_wall/s1").begins_with("Move the cable in the left"), "the one with a cable in it is moved")
	tell(h, ["cable", "b_wall/s2", "b_wall/s1"])
	equal([h._sim.peer_of("b_wall/s1"), h._sim.peer_of("b_wall/s2")], ["", far], "and that is what he does")


func test_the_same_question_twice_takes_no_time() -> void:
	var h: GameHost = on_phone("florist")
	does(h, AskZebCommand.new("f_till", "goes"))
	var clock: int = h._sim.firm.clock
	var reply: Dictionary = does(h, AskZebCommand.new("f_till", "goes"))
	equal(h._sim.firm.clock, clock, "no time")
	check(["like i said", "same as before", "still the same"].any(func(words: String) -> bool: return str(reply["text"]).begins_with(words)), str(reply["text"]))
	equal(h._sim.firm.zeb.knows, {"goes": 1}, "and teaches him nothing")


func test_he_learns_what_he_is_asked_for() -> void:
	var h: GameHost = on_phone("florist")
	for end: String in ["f_till", "f_card", "f_box/lan2", "f_box/lan4"]:
		does(h, AskZebCommand.new(end, "goes"))
	solve(h, WAYS["florist"][0])
	does(h, HangUpZebCommand.new("done"))
	until(h, func() -> bool: return bool(z(h)["rings"]))
	does(h, AnswerZebCommand.new())
	var drawing: Dictionary = call_of(h)["drawing"]
	equal((drawing["lines"] as Array).size(), 6, "all the cables are drawn")
	check(str(call_of(h)["said"][-1]["text"]).contains("followed all the cables"), "and he says so")
	check(not (drawing["things"] as Array).any(func(thing: Dictionary) -> bool: return bool(thing["address"]["known"])), "but not the addresses, nobody asked for them")
	for thing: String in ["d_desk", "d_two", "d_print"]:
		does(h, AskZebCommand.new(thing, "address"))
	solve(h, WAYS["driving"][0])
	does(h, HangUpZebCommand.new("done"))
	until(h, func() -> bool: return bool(z(h)["rings"]))
	does(h, AnswerZebCommand.new())
	check(str(call_of(h)["said"][-1]["text"]).contains("both") or str(call_of(h)["said"][-1]["text"]).contains("addresses"), "then he writes them down as well")
	check((call_of(h)["drawing"]["things"] as Array).any(func(thing: Dictionary) -> bool: return bool(thing["address"]["known"])), "they are there")


## Whoever asks what matters is clearly best, in minutes and in what is left for us. Whoever guesses may be quicker than somebody who asks about
## everything there is, or leave us more, but never both. The customer never pays more for a guess.
func test_asking_pays() -> void:
	for id: String in Zeb.summer():
		var start: Dictionary = on_phone(id).to_save()
		var minutes: Array = []
		var paid: Array = []
		var left: Array = []
		for how: String in ["well", "all", "guess"]:
			var h: GameHost = _from(start)
			play(h, how)
			check(bool(call_of(h)["works"]), "%s, %s: it works" % [id, how])
			var sums: Array = _sums(h)
			minutes.append(sums[0])
			left.append(sums[1])
			paid.append(sums[2])
			equal(int(h._sim.firm.zeb.done[-1]["blind"]) > 0, how == "guess", "%s, %s: %d guesses" % [id, how, h._sim.firm.zeb.done[-1]["blind"]])
		print("  %s, asks well / asks everything / guesses: minutes %s, left for us %s" % [id, minutes, left])
		check(minutes[0] < minutes[1] and minutes[0] < minutes[2] and left[0] > left[1] and left[0] > left[2], "%s: asking well is best: minutes %s, left %s" % [id, minutes, left])
		check(not (minutes[2] < minutes[1] and left[2] > left[1]), "%s: a guess is not both quicker and cheaper than asking everything: minutes %s, left %s" % [id, minutes, left])
		equal(paid[0], paid[2], id + ": the customer pays what was agreed")


## One wrong guess is free of it. From the second he goes over everything again, says so, and it takes its time. Whoever has asked never pays.
func test_guessing_again_and_again_takes_time() -> void:
	var tries: Array = [["take_out", "f_card", ""], ["cable", "f_card", "f_box/lan3"]]
	var extra: int = int((Zeb.value("minutes") as Dictionary)["go_over"])
	for asks_first: bool in [false, true]:
		var h: GameHost = on_phone("florist")
		if asks_first:
			does(h, AskZebCommand.new("f_card", "goes"))
			does(h, AskZebCommand.new("f_box", "all"))
		var took: Array = []
		var said: Array = []
		for one: Array in tries:
			var before: int = int(call_of(h)["minutes"])
			said.append(str(does(h, SuggestZebCommand.new(one[0], one[1], one[2], true))["text"]).contains("minutes extra"))
			took.append(int(call_of(h)["minutes"]) - before)
		equal(said, [false, not asks_first], "he says why it takes longer, from the second and only to somebody who has not asked")
		equal([took[0] >= extra, took[1] >= extra], [false, not asks_first], "and it does: %s" % [took])


func _from(start: Dictionary) -> GameHost:
	var h: GameHost = host()
	check(h.load_save(JSON.parse_string(JSON.stringify(start))), "loads")
	return h


## He goes home: [minutes, what is left for us after his pay, what the customer pays for his time].
func _sums(h: GameHost) -> Array:
	var minutes: int = int(call_of(h)["minutes"])
	does(h, HangUpZebCommand.new("done"))
	var done: Dictionary = h._sim.firm.zeb.done[-1]
	return [minutes, int(done["amount"]) - Zeb.cost_of(int(done["halves"])), int(done["amount"])]


const GUESSERS := 24
## One guess in so many is right. 1 in 4 is more than anybody has who has not asked, with twenty things to try or more.
const LUCK := 0.25


## Many who never ask. Some are right at once, and that is life. None of the wrong tries does any lasting harm here, and nobody is told by the last
## customer what they are like, so this is kinder than the game. Still, over all the calls, guessing does not pay.
func test_luck_does_not_pay_in_the_long_run() -> void:
	var all_guess: Array = [0.0, 0.0]
	var all_well: Array = [0.0, 0.0]
	var all_asked: Array = [0.0, 0.0]
	for id: String in Zeb.summer():
		var start: Dictionary = on_phone(id).to_save()
		var sums: Dictionary = {}
		for how: String in ["well", "all"]:
			var asked: GameHost = _from(start)
			play(asked, how)
			sums[how] = _sums(asked)
		var paths: Array = [WAYS[id][0]]
		if id == "sewing":
			paths.append(GUESSES[id].slice(0, 9) + [["cable", "sew_box/wan", "sew_box/lan4"]])
		elif id == "two":
			paths.append(WAYS[id][1])
		elif id == "league":
			paths = [[["take", "", ""]] + WAYS[id][0]]
		var harmless: Array = paths.map(func(path: Array) -> Array: return _harmless(start, path))
		var mean: Array = [0.0, 0.0]
		var lucky: int = 0
		for seed_value: int in GUESSERS:
			var rng := RandomNumberGenerator.new()
			rng.seed = 104729 + seed_value * 31
			var number: int = rng.randi() % paths.size()
			var wrong: Array = []
			while rng.randf() >= LUCK and wrong.size() < 12:
				wrong.append(harmless[number][rng.randi() % (harmless[number] as Array).size()])
			# Two things that do no harm can do some together. Then he has others instead, as many.
			var h: GameHost = _from(start)
			for turn: int in 40:
				_guess(h, paths[number], wrong)
				if not call_of(h).is_empty() and bool(call_of(h)["works"]):
					break
				h = _from(start)
				for at: int in wrong.size():
					wrong[at] = harmless[number][rng.randi() % (harmless[number] as Array).size()]
			check(not call_of(h).is_empty() and bool(call_of(h)["works"]), "%s %d: it works" % [id, seed_value])
			var sum: Array = _sums(h)
			lucky += 1 if sum[0] <= sums["well"][0] else 0
			for part: int in 2:
				mean[part] += sum[part] / float(GUESSERS)
		for part: int in 2:
			all_guess[part] += mean[part]
			all_well[part] += sums["well"][part]
			all_asked[part] += sums["all"][part]
		print("  %s, %d who guess: %.0f minutes and %.0f kr left on average, %d of them as quick as asking well" % [id, GUESSERS, mean[0], mean[1], lucky])
	print("  all the calls together, minutes and kronor left: asks well %s, asks everything %s, guesses %s" % [all_well, all_asked, all_guess])
	check(all_guess[0] > all_well[0] and all_guess[1] < all_well[1], "asking well is quicker and leaves more")
	check(not (all_guess[0] < all_asked[0] and all_guess[1] > all_asked[1]), "and guessing does not beat asking everything in both")


## The way there, with wrong tries put in as soon as he has something in front of him.
func _guess(h: GameHost, path: Array, wrong: Array) -> void:
	look_around(h)
	var begun: bool = false
	for step: int in path.size() + 1:
		_back_on_the_phone(h)
		var ready_now: bool = not bool(call_of(h)["paper"]) and (str(call_of(h)["id"]) != "two" or str(call_of(h)["at"]) == "bakery")  # at the petrol station there is nothing left to try
		if ready_now and not begun:
			begun = true
			for one: Array in wrong:
				_try(h, one)
		if step < path.size():
			if path[step][0] == "take":
				send(h)
			else:
				_try(h, path[step])
	send(h)


## When it got late he went home. He rings again, and the time goes on from there.
func _back_on_the_phone(h: GameHost) -> void:
	if call_of(h).is_empty():
		until(h, func() -> bool: return bool(z(h)["rings"]))
		does(h, AnswerZebCommand.new())


func _try(h: GameHost, one: Array) -> void:
	_back_on_the_phone(h)
	if not bool(call_of(h)["works"]):
		h.submit(SuggestZebCommand.new(one[0], one[1], one[2], true))


## Things to try that change nothing for the better or the worse in the end: whoever does them still gets there the same way.
func _harmless(start: Dictionary, path: Array) -> Array:
	if _begins(path) == path.size():
		return [[]]  # he drew it right, and there is nothing left to try
	var out: Array = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for turn: int in 60:
		if out.size() >= 6:
			break
		var h: GameHost = _from(start)
		_guess(h, path.slice(0, _begins(path)), [])
		var can: Array = (call_of(h)["can_suggest"] as Array).filter(func(one: Dictionary) -> bool: return one["kind"] in ["cable", "take_out", "address", "restart"])
		var pick: Dictionary = can[rng.randi() % can.size()]
		var one: Array = [pick["kind"], pick["from"], "" if (pick["to"] as Array).is_empty() else pick["to"][rng.randi() % (pick["to"] as Array).size()]]
		if one[0] in ["cable", "address"] and one[2] == "":
			continue
		tell(h, one)
		var worked: bool = not call_of(h).is_empty() and bool(call_of(h)["works"])
		if worked:
			continue
		var again: GameHost = _from(start)
		_guess_quietly(again, path, one)
		if not call_of(again).is_empty() and bool(call_of(again)["works"]):
			out.append(one)
	check(not out.is_empty(), "there is something to try")
	return out


func _begins(path: Array) -> int:
	for step: int in path.size():
		if path[step][0] == "take" or path[step].slice(0, 2) == ["go", "bakery"]:
			return step + 1
	return path.size() if path[0][0] == "stand" else 0


## As _guess(), when nobody knows yet whether each step can still be done.
func _guess_quietly(h: GameHost, path: Array, wrong: Array) -> void:
	look_around(h)
	var at: int = _begins(path)
	for step: int in path.size() + 1:
		if step == at:
			send(h)
			h.submit(SuggestZebCommand.new(wrong[0], wrong[1], wrong[2], true))
		if step < path.size() and path[step][0] != "take":
			h.submit(SuggestZebCommand.new(path[step][0], path[step][1], path[step][2], true))


func test_the_next_customer_has_heard() -> void:
	var h: GameHost = on_phone("florist")
	play(h, "guess")
	var all: String = JSON.stringify(call_of(h)["said"])
	check(all.contains("sign on the door") and all.contains("if we just try things"), "she notices")
	does(h, HangUpZebCommand.new("done"))
	until(h, func() -> bool: return bool(z(h)["rings"]))
	does(h, AnswerZebCommand.new())
	equal(call_of(h)["agreed"], "1", "half an hour less")
	check(JSON.stringify(call_of(h)["said"]).contains("one thing after another"), "and he says why")
	play(h, "well")
	equal(does(h, HangUpZebCommand.new("done"))["amount"], 260, "that is what he pays")
	until(h, func() -> bool: return bool(z(h)["rings"]))
	does(h, AnswerZebCommand.new())
	equal(call_of(h)["agreed"], "1.5", "and then it is as before")


## A wrong try with a reason is nobody's shame: somebody has asked first.
func test_a_mistake_with_a_reason() -> void:
	var h: GameHost = on_phone("florist")
	does(h, AskZebCommand.new("f_box", "all", ""))
	for one: Array in [["cable", "f_box/lan1", "f_box/lan3"], ["restart", "f_box", ""], ["cable", "f_box/lan3", "f_box/lan1"], ["take_out", "f_card", ""], ["cable", "f_card", "f_box/lan3"]]:
		tell(h, one)
	equal(h._sim.firm.zeb.call["blind"], 0, "nobody minds")


func test_what_lies_beside_comes_along() -> void:
	var h: GameHost = on_phone("driving")
	var reply: Dictionary = does(h, AskZebCommand.new("d_print", "address"))
	check(str(reply["text"]).contains("192.168.0.30") and str(reply["text"]).contains("lars-åkes computer 192.168.1."), str(reply["text"]))
	check(not str(reply["text"]).contains("theory"), "not from the other room")
	reply = does(h, AskZebCommand.new("d_two", "reach", "d_print"))
	check(str(reply["text"]).begins_with("yes") and str(reply["text"]).contains("it doesnt reach"), str(reply["text"]))
	check((call_of(h)["can_ask"] as Array).filter(func(one: Dictionary) -> bool: return one["about"] == "d_two" and one["what"] == "reach").all(func(one: Dictionary) -> bool: return bool(one["asked"])), "nothing more to try from there")


## What is drawn before anything is there is only a drawing: nobody sees whether it holds before he has built it.
func test_a_drawing_is_only_a_drawing() -> void:
	var h: GameHost = on_phone("sewing")
	var money: int = h._sim.firm.money
	check(bool(call_of(h)["paper"]), "it is on paper")
	check((call_of(h)["can_ask"] as Array).all(func(one: Dictionary) -> bool: return one["what"] in ["says", "goes", "around"] or one["about"] == "customer"), "no lamps and no addresses yet")
	check(not (call_of(h)["can_suggest"] as Array).any(func(one: Dictionary) -> bool: return str(one["from"]).begins_with("sew_box/")), "the box has no cables before it stands somewhere")
	equal((call_of(h)["can_end"] as Array).size(), 1, "there is nothing to take with him yet")
	for one: Array in WAYS["sewing"][1]:
		var reply: Dictionary = does(h, SuggestZebCommand.new(one[0], one[1], one[2]))
		check(not bool(reply["asks"]) and not bool(reply["works"]), "%s: %s" % [one, reply["text"]])
	check(not bool(call_of(h)["works"]) and not (call_of(h)["needs"] as Array).any(func(need: Dictionary) -> bool: return bool(need["ok"])), "nobody says that it holds")
	equal(h._sim.firm.money, money, "nothing is bought yet")
	var there: Dictionary = (call_of(h)["drawing"]["things"] as Array).filter(func(thing: Dictionary) -> bool: return thing["id"] == "sew_box")[0]
	equal(there["room"], "vault", "the box stands where he was told")
	check((call_of(h)["drawing"]["things"] as Array).all(func(thing: Dictionary) -> bool: return (thing["ends"] as Array).all(func(end: Dictionary) -> bool: return bool(end["known"]))), "nobody has to ask what is in a hole on paper")
	does(h, HangUpZebCommand.new("tomorrow"))
	until(h, func() -> bool: return bool(z(h)["rings"]))
	does(h, AnswerZebCommand.new())
	check(bool(call_of(h)["paper"]) and (call_of(h)["drawing"]["lines"] as Array).size() == 7, "and the drawing is as we left it")
	send(h)
	check(bool(call_of(h)["works"]), "it was right")
	equal(h._sim.firm.money, money - 249, "and the box is bought")
	equal(does(h, HangUpZebCommand.new("done"))["parts"], 249, "for the customer")


func _warns(h: GameHost) -> String:
	return str((call_of(h)["can_end"] as Array)[0]["warns"])


## What does not hold and can be seen on the paper is said before he takes it. What nobody can see is not.
func test_what_can_be_seen_on_the_paper() -> void:
	var h: GameHost = on_phone("sewing")
	tell(h, ["stand", "sew_box", "vault"])
	tell(h, ["cable", "sew_back", "sew_box/lan1"])
	check(_warns(h).contains("fibre box has no cable"), _warns(h))
	tell(h, ["cable", "sew_fibre", "sew_box/lan2"])
	check(_warns(h).contains("INTERNET"), _warns(h))
	h = on_phone("sewing")
	for one: Array in GUESSES["sewing"].slice(0, 8):
		tell(h, one)
	equal(_warns(h), "", "1 is 1 for all that anybody can see")
	does(h, AskZebCommand.new("sew_wall/v1", "goes"))
	check(_warns(h).contains("INTERNET"), "now it can be seen: " + _warns(h))
	tell(h, ["cable", "sew_box/wan", "sew_box/lan4"])
	equal(_warns(h), "", "and put right")
	tell(h, ["take_out", "sew_card", ""])
	equal(_warns(h), "There is no cable from the card machine.", "the first that fails")


## Whoever has asked where the sockets come out is told the truth, whatever is drawn: a warning when it will not work, and none when it will.
func test_the_warning_is_what_happens() -> void:
	var start: Dictionary = on_phone("sewing").to_save()
	var held: int = 0
	for seed_value: int in 40:
		var rng := RandomNumberGenerator.new()
		rng.seed = 4241 + seed_value * 17
		var h: GameHost = _from(start)
		does(h, AskZebCommand.new("sew_wall/v1", "goes"))
		does(h, AskZebCommand.new("sew_wall/v2", "goes"))
		# A drawing that holds, with some of it drawn in another way.
		for one: Array in WAYS["sewing"][seed_value % 2]:
			tell(h, one)
		for turn: int in rng.randi() % 4:
			var can: Array = (call_of(h)["can_suggest"] as Array).filter(func(one: Dictionary) -> bool: return one["kind"] in ["cable", "take_out"] and (one["kind"] == "take_out" or not (one["to"] as Array).is_empty()))
			var pick: Dictionary = can[rng.randi() % can.size()]
			tell(h, [pick["kind"], pick["from"], "" if (pick["to"] as Array).is_empty() else pick["to"][rng.randi() % (pick["to"] as Array).size()]])
		var warned: String = _warns(h)
		send(h)
		held += 1 if warned == "" else 0
		equal(bool(call_of(h)["works"]), warned == "", "%d: it said \"%s\"" % [seed_value, warned])
	check(held > 5 and held < 35, "%d of 40 held" % held)


## What was on the paper can be told from what was found out or moved afterwards.
func test_what_was_planned() -> void:
	var h: GameHost = on_phone("sewing")
	for one: Array in GUESSES["sewing"].slice(0, 8):
		tell(h, one)
	check((call_of(h)["drawing"]["lines"] as Array).all(func(line: Dictionary) -> bool: return bool(line["planned"])), "all of it is a plan")
	send(h)
	equal((call_of(h)["drawing"]["lines"] as Array).filter(func(line: Dictionary) -> bool: return bool(line["planned"])).size(), 7, "seven as drawn")
	tell(h, ["cable", "sew_box/wan", "sew_box/lan4"])
	does(h, AskZebCommand.new("sew_wall/v1", "goes"))
	var lines: Array = call_of(h)["drawing"]["lines"]
	equal(lines.filter(func(line: Dictionary) -> bool: return bool(line["planned"])).size(), 5, "two are moved")
	check(lines.any(func(line: Dictionary) -> bool: return line["known"] == "wall" and not bool(line["planned"])), "what is in the wall nobody planned")
	does(h, HangUpZebCommand.new("done"))
	equal((z(h)["drawings"]["sewing"]["lines"] as Array).filter(func(line: Dictionary) -> bool: return bool(line["planned"])).size(), 5, "and so it is kept")


func test_two_sockets_that_say_the_wrong_thing() -> void:
	var h: GameHost = on_phone("sewing")
	for one: Array in GUESSES["sewing"].slice(0, 8):
		tell(h, one)
	send(h)
	check(not bool(call_of(h)["works"]) and JSON.stringify(call_of(h)["said"]).contains("isnt like here"), "built like the drawing, and it does not hold")
	check(bool(tell(h, ["cable", "sew_box/wan", "sew_box/lan4"])["works"]), "one change puts it right")


func test_what_cannot_be_drawn_says_why() -> void:
	var h: GameHost = on_phone("sewing")
	tell(h, ["stand", "sew_box", "shop"])
	for pair: Array in [[["cable", "sew_fibre", "sew_box/wan"], "same room"], [["cable", "sew_till", "sew_card"], "just those two"]]:
		check(str(tell(h, pair[0])["text"]).contains(pair[1]), str(pair))
	tell(h, ["cable", "sew_till", "sew_box/lan1"])
	check(str(tell(h, ["stand", "sew_box", "vault"])["text"]).contains("rubbed out"), "its lines do not follow")
	equal(call_of(h)["drawing"]["lines"], [], "gone")


## Saved and loaded after every single step of the two calls that have more than one evening or place.
func test_the_new_calls_can_be_saved_anywhere() -> void:
	for id: String in ["sewing", "two"]:
		for path: Array in WAYS[id]:
			var h: GameHost = on_phone(id)
			for one: Array in path + [["take", "", ""]]:
				h = _loaded(h, "%s before %s" % [id, one])
				if one[0] != "take":
					tell(h, one)
				elif bool(call_of(h)["paper"]):
					does(h, HangUpZebCommand.new("take"))
					h = _loaded(h, "gone home with the drawing")
					until(h, func() -> bool: return bool(z(h)["rings"]))
					h = _loaded(h, "ringing")
					does(h, AnswerZebCommand.new())
			h = _loaded(h, id + " when it works")
			check(bool(call_of(h)["works"]), id + ": it works")
			does(h, HangUpZebCommand.new("done"))
			_loaded(h, id + " afterwards")


func _loaded(h: GameHost, label: String) -> GameHost:
	var again: GameHost = host()
	if not check_loads(again, h, label):
		return h
	equal(JSON.stringify(Zeb.snapshot(again._sim)), JSON.stringify(Zeb.snapshot(h._sim)), label + ": the same after loading")
	return again


## A computer goes from the router to the hole where the cable between the router and the switch was. That cable cannot take its place.
func test_a_cable_that_has_nowhere_to_go() -> void:
	var h: GameHost = on_phone("sewing")
	for one: Array in [["stand", "sew_box", "shop"], ["box", "s8", "shop"], ["cable", "sew_till", "sew_box/lan1"], ["cable", "sew_box/lan2", "sew_s8/1"], ["cable", "sew_till", "sew_s8/1"]]:
		tell(h, one)
	equal([h._sim.peer_of("sew_till/eth0"), h._sim.peer_of("sew_box/lan1"), h._sim.peer_of("sew_box/lan2")], ["sew_s8/1", "", ""], "the computer is moved, and the other cable is out")


## Two customers, one Zeb and room for one box.
func test_where_he_goes_first() -> void:
	var h: GameHost = on_phone("two")
	check((call_of(h)["can_ask"] as Array).all(func(one: Dictionary) -> bool: return one["about"] == "customer"), "he is nowhere yet, so he sees nothing")
	tell(h, ["pack", "r5", ""])
	tell(h, ["pack", "s8", ""])
	equal((call_of(h)["bag"] as Array).filter(func(one: Dictionary) -> bool: return bool(one["carried"])).map(func(one: Dictionary) -> String: return one["item"]), ["s8"], "one of them")
	h._sim.firm.zeb.knows = {}
	var reply: Dictionary = tell(h, ["go", "petrol", ""])
	check(["flower shop", "trailer", "only the bakery left"].all(func(words: String) -> bool: return str(reply["text"]).contains(words)) and not str(reply["text"]).contains("wrong before"), str(reply["text"]))
	equal([call_of(h)["at"], call_of(h)["tries"]], ["petrol", 0], "he is there, and nobody told him")
	var lines: Array = call_of(h)["drawing"]["lines"]
	equal([lines.size(), lines.filter(func(line: Dictionary) -> bool: return bool(line["alone"])).size()], [3, 2], "all three cables, and two of them he moved by himself")
	check((call_of(h)["can_ask"] as Array).all(func(one: Dictionary) -> bool: return one["about"] == "customer"), "nothing left to ask about there")
	equal((call_of(h)["can_suggest"] as Array).map(func(one: Dictionary) -> String: return one["kind"]), ["pack", "go"], "and nothing left to do")
	h = reloaded(h)
	reply = tell(h, ["go", "bakery", ""])
	check(not (call_of(h)["can_suggest"] as Array).any(func(one: Dictionary) -> bool: return one["kind"] == "go"), "no way back to what is finished")
	reply = tell(h, ["box", "s8", "bun_old"])
	check(not bool(reply["works"]) and str(reply["text"]).contains("have no address now"), "the cheap one joins the cables and does nothing else: " + str(reply["text"]))
	check((call_of(h)["drawing"]["things"] as Array).filter(func(thing: Dictionary) -> bool: return bool(thing["address"]["known"]) and str(thing["address"]["text"]) == "").size() == 2, "both stand without an address on the sheet")
	check(str(tell(h, ["address", "bun_shop", "bun_print"])["text"]).contains("cinnamon buns"), "the list comes")
	check(bool(tell(h, ["address", "bun_oven", "bun_print"])["works"]), "and then the recipes")
	equal((call_of(h)["drawing"]["things"] as Array).size(), 9, "both are on the sheet")
	does(h, HangUpZebCommand.new("done"))
	equal((z(h)["drawings"]["two"]["lines"] as Array).filter(func(line: Dictionary) -> bool: return bool(line["alone"])).size(), 2, "and in the folder")


func test_the_wrong_one_first() -> void:
	var h: GameHost = on_phone("two")
	h._sim.firm.zeb.done[0]["tries"] = 9
	tell(h, ["unpack", "s8", ""])
	tell(h, ["go", "bakery", ""])
	check(not (call_of(h)["can_suggest"] as Array).any(func(one: Dictionary) -> bool: return one["kind"] == "box"), "he has nothing with him")
	var reply: Dictionary = does(h, AskZebCommand.new("bun_old", "all"))
	check(str(reply["text"]).contains("lamp lit"), "the lamps come along with the holes: " + str(reply["text"]))
	check(not (call_of(h)["can_ask"] as Array).any(func(one: Dictionary) -> bool: return one["what"] == "lamps"), "so they are no question of their own")
	check(str(does(h, AskZebCommand.new("bun_shop", "address"))["text"]).contains("cable is unplugged"), "a box without power is like no cable at all")
	var clock: int = h._sim.firm.clock
	tell(h, ["pack", "r5", ""])
	equal(h._sim.firm.clock - clock, 30, "so he goes back for it")
	reply = tell(h, ["box", "r5", "bun_old"])
	check(str(reply["text"]).contains("only the petrol station left") and not str(reply["text"]).contains("no address"), "the dear one gives out addresses: " + str(reply["text"]))
	clock = h._sim.firm.clock
	reply = tell(h, ["go", "petrol", ""])
	check(str(reply["text"]).contains("eleven cars") and str(reply["text"]).contains("wrong before"), "the other one has waited, and he remembers the flower shop: " + str(reply["text"]))
	equal(h._sim.firm.clock - clock, 15 + 10 + 4 + 6, "Kent has to tell somebody about the cars first")
	check(bool(call_of(h)["works"]), "both work")


## The grey box is away when another one has come instead: nothing more to ask or do with it, and room for a new one.
func test_the_grey_box_is_gone() -> void:
	var h: GameHost = on_phone("two")
	tell(h, ["go", "bakery", ""])
	var old: Callable = func() -> Dictionary: return (call_of(h)["drawing"]["things"] as Array).filter(func(thing: Dictionary) -> bool: return thing["id"] == "bun_old")[0]
	check(not bool(old.call()["gone"]), "it hangs there")
	tell(h, ["box", "s8", "bun_old"])
	check(bool(old.call()["gone"]), "it is out")
	h = reloaded(h)
	check(bool(old.call()["gone"]), "and it is out after loading")
	var spoken_of: Callable = func() -> Array: return ((call_of(h)["can_ask"] as Array) + (call_of(h)["can_suggest"] as Array).filter(func(one: Dictionary) -> bool: return str(one["kind"]) != "box")).filter(func(one: Dictionary) -> bool: return str(one).contains("bun_old"))
	equal(spoken_of.call(), [], "nothing to ask about it or to put in it")
	tell(h, ["take_back", "bun_s8", ""])
	check(bool(old.call()["gone"]), "the new one is out as well, and the old one does not come back")
	equal(spoken_of.call(), [], "still nothing")
	tell(h, ["pack", "r5", ""])
	var reply: Dictionary = tell(h, ["box", "r5", "bun_old"])
	check(str(reply["text"]).contains("hung loose") and not str(reply["text"]).contains("warm"), str(reply["text"]))
	check((call_of(h)["can_suggest"] as Array).size() > 0 and ZebCall.room_works(h._sim, "bakery"), "the three cables are in the new box, and the bakery works")
	tell(h, ["go", "petrol", ""])
	check(bool(call_of(h)["works"]), "both work")
	does(h, HangUpZebCommand.new("done"))
	check((z(h)["drawings"]["two"]["things"] as Array).any(func(thing: Dictionary) -> bool: return thing["id"] == "bun_old" and bool(thing["gone"])), "and crossed out in the folder")


## A save from when the two computers had numbers of their own, and he had to be told what to do at the petrol station.
func test_an_old_save_in_the_fifth_call() -> void:
	var h: GameHost = on_phone("two")
	for id: String in ["bun_shop", "bun_oven"]:
		var device: NetworkSim.SimDevice = h._sim.dev(id)
		device.auto = false
		device.ports["eth0"].ip = Ip.parse("192.168.5.10" if id == "bun_shop" else "192.168.5.20")
		device.ports["eth0"].mask = Ip.parse("255.255.255.0")
	h._sim.firm.zeb.call["told"].merge({"at": "petrol", "been:petrol": "", "thing:pump_fibre": "", "thing:pump_box": "", "thing:pump_pump": "", "thing:pump_till": ""})
	h._sim._settle()
	h = reloaded(h)
	check((call_of(h)["can_suggest"] as Array).any(func(one: Dictionary) -> bool: return one["from"] == "pump_fibre"), "what does not work there can still be done")
	tell(h, ["go", "bakery", ""])
	tell(h, ["box", "s8", "bun_old"])
	check(bool(tell(h, ["go", "petrol", ""])["works"]), "and he does it by himself when he comes back")


## From the second guess he goes over everything, and then all of it is on the drawing.
func test_what_he_goes_over_is_drawn() -> void:
	var h: GameHost = on_phone("florist")
	tell(h, ["take_out", "f_card", ""])
	check((call_of(h)["drawing"]["lines"] as Array).size() < 3, "hardly anything yet")
	tell(h, ["cable", "f_card", "f_box/lan3"])
	equal((call_of(h)["drawing"]["lines"] as Array).size(), (h._sim._cables.values() as Array).filter(func(cable: Dictionary) -> bool: return h._sim.site_of(h._sim.device_of(str(cable["a"]))) == "florist").size(), "every cable in the shop")


## What he draws when he goes over everything nobody has asked for, so it is still a guess to change it. Asking makes it something else.
func test_seen_is_not_asked() -> void:
	for asks: bool in [false, true]:
		var h: GameHost = on_phone("florist")
		tell(h, ["take_out", "f_card", ""])
		tell(h, ["cable", "f_card", "f_box/lan3"])
		equal(h._sim.firm.zeb.call["blind"], 2, "two guesses")
		h = reloaded(h)
		if asks:
			does(h, AskZebCommand.new("f_box", "all"))
		tell(h, ["cable", "f_box/lan2", "f_box/lan1"])
		equal(h._sim.firm.zeb.call["blind"], 2 if asks else 3, "asked first: %s" % asks)


## Jocke says what he goes by when he believes the sockets.
func test_the_warning_says_what_it_goes_by() -> void:
	var h: GameHost = on_phone("sewing")
	for one: Array in WAYS["sewing"][0].slice(0, 8):
		tell(h, one)
	check(_warns(h).begins_with("It says ") and _warns(h).contains("on both sides"), "right, but nobody could know: " + _warns(h))
	does(h, AskZebCommand.new("sew_wall/v1", "goes"))
	equal(_warns(h), "", "now somebody has asked")


## How many different players for each call. Another first number gives others.
const ROUNDS := 6
const FIRST_SEED := 0


## Somebody who asks and suggests whatever there is, in any order. After every single thing: an answer that says something, a drawing that
## is true, a save that comes back the same, and a way on. Then the shortest way still leads to a network that works.
func test_any_order_leads_on() -> void:
	for id: String in Zeb.all_order():
		var at: GameHost = on_phone(id)
		var start: Dictionary = at.to_save()
		if id == "sewing":
			# Once more from a drawing that did not hold, when it has been built.
			for one: Array in GUESSES[id].slice(0, 8):
				tell(at, one)
			send(at)
			check(not bool(call_of(at)["works"]), "the sockets are not what it says on them")
			for seed_value: int in ROUNDS:
				_wander(id, at.to_save(), seed_value + FIRST_SEED + 50)
		for seed_value: int in (ROUNDS if OS.get_environment("ZEB_ROUNDS") == "" else int(OS.get_environment("ZEB_ROUNDS"))):
			_wander(id, start, seed_value + FIRST_SEED)
	Zeb.autumn_forced = -1
	ZebDays.forced = -1
	ZebAlone.forced = -1
	ZebSame.forced = -1


func _wander(id: String, start: Dictionary, seed_value: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value * 7919 + id.length()
	var h: GameHost = host()
	check(h.load_save(JSON.parse_string(JSON.stringify(start))), "loads")
	for turn: int in 20:
		if call_of(h).is_empty():
			until(h, func() -> bool: return bool(z(h)["rings"]))
			does(h, AnswerZebCommand.new())
		var call: Dictionary = call_of(h)
		var label: String = "%s %d.%d" % [id, seed_value, turn]
		check(not (call["can_ask"] as Array).is_empty() and not (call["can_end"] as Array).is_empty(), label + ": there is a way on")
		if not (call["slips"] as Array).is_empty() and rng.randf() < 0.4:
			# Any lines, in any order.
			send(h, " ".join(PackedStringArray(_some_of(rng, (call["slips"] as Array).map(func(one: Dictionary) -> String: return str(one["id"])), rng.randi_range(1, 6)))))
			_is_true(h, id, label + " with a paper")
			continue
		if bool(call.get("notes_pick", false)) and rng.randf() < 0.4:
			does(h, PickNotesCommand.new(_some_of(rng, (call["notes_choices"] as Array).map(func(one: Dictionary) -> String: return str(one["id"])), 2)))
			continue
		var command: NetCommand
		if rng.randf() < 0.4 or (call["can_suggest"] as Array).is_empty():
			var one: Dictionary = call["can_ask"][rng.randi() % (call["can_ask"] as Array).size()]
			command = AskZebCommand.new(one["about"], one["what"], one["to"])
		else:
			var one: Dictionary = call["can_suggest"][rng.randi() % (call["can_suggest"] as Array).size()]
			var to: Array = one["to"]
			if to.is_empty() and one["kind"] in ["cable", "address", "box", "stand"]:
				continue
			command = SuggestZebCommand.new(one["kind"], one["from"], "" if to.is_empty() else to[rng.randi() % to.size()], rng.randf() < 0.7)
		label += " " + JSON.stringify(command.to_dict())
		var reply: Dictionary = h.submit(command)
		check(bool(reply["ok"]), "%s: %s" % [label, reply["text"]])
		check(str(reply["text"]).strip_edges() != "" and not str(reply["text"]).contains("{") and not str(reply["text"]).contains("<null>"), "%s: says something: %s" % [label, reply["text"]])
		_is_true(h, id, label)
		var again: GameHost = host()
		if turn % 4 == seed_value % 4 and check_loads(again, h, label):
			check(JSON.stringify(Zeb.snapshot(again._sim)) == JSON.stringify(Zeb.snapshot(h._sim)), label + ": the same after loading")
	_finish(h, id, "%s %d" % [id, seed_value])


func _some_of(rng: RandomNumberGenerator, from: Array, count: int) -> Array:
	var left: Array = from.duplicate()
	var out: Array = []
	while out.size() < count and not left.is_empty():
		out.append(left.pop_at(rng.randi() % left.size()))
	return out


func check_loads(again: GameHost, h: GameHost, label: String) -> bool:
	var ok: bool = again.load_save(JSON.parse_string(JSON.stringify(h.to_save())))
	check(ok, label + ": loads")
	return ok


## Every line, lamp and address on the drawing is what is really so.
func _is_true(h: GameHost, id: String, label: String) -> void:
	var drawing: Dictionary = call_of(h).get("drawing", (z(h)["drawings"] as Dictionary).get(id, {}))
	for thing: Dictionary in drawing["things"]:
		if bool(thing["address"]["known"]):
			equal(thing["address"]["text"], Ip.to_text(ZebCall.address(h._sim, id, thing["id"])), label + ": address")
		for end: Dictionary in thing["ends"]:
			if bool(end["known"]):
				equal(end["to"], h._sim.peer_of(end["id"]), label + ": cable")
	for tried: Dictionary in drawing["tried"]:
		equal(tried["ok"], ZebCall.reach(h._sim, id, tried["from"], tried["to"])["ok"], "%s: %s reaches %s" % [label, tried["from"], tried["to"]])


## However it was left, it can be put right with what is offered.
func _finish(h: GameHost, id: String, label: String) -> void:
	if call_of(h).is_empty():
		until(h, func() -> bool: return bool(z(h)["rings"]))
		does(h, AnswerZebCommand.new())
	h._sim.firm.clock = GameDate.minutes_of("16:10")
	look_around(h)
	for one: Array in FROM_ANYTHING[id]:
		if bool(call_of(h)["works"]) or bool(call_of(h).get("notes_pick", false)):
			break
		if one[0] == "take":
			# A new paper can be written when all of it is as it was before.
			if not (call_of(h)["slips"] as Array).is_empty():
				tell(h, one)
			continue
		var offered: bool = (call_of(h)["can_suggest"] as Array).any(func(other: Dictionary) -> bool: return other["kind"] == one[0] and other["from"] == one[1] and ((other["to"] as Array).has(one[2]) or one[2] == ""))
		if offered:
			tell(h, one)
		if call_of(h).is_empty():
			until(h, func() -> bool: return bool(z(h)["rings"]))
			does(h, AnswerZebCommand.new())
	send(h)
	if bool(call_of(h).get("notes_pick", false)):
		tell(h, ["notes", "cables typed", ""])
	check(bool(call_of(h)["works"]), "%s: it can still be put right: %s" % [label, call_of(h)["said"][-1]["text"]])
	does(h, HangUpZebCommand.new("done"))


const FROM_ANYTHING: Dictionary = {
	"florist": [["take_out", "f_till", ""], ["take_out", "f_card", ""], ["take_out", "f_back", ""], ["cable", "f_fibre", "f_box/wan"], ["address", "f_till", "itself"], ["address", "f_back", "itself"],
			["cable", "f_till", "f_box/lan1"], ["cable", "f_card", "f_box/lan2"], ["take_out", "f_box/lan4", ""], ["cable", "f_box/lan3", "f_back"], ["cable", "f_back", "f_box/lan4"], ["cable", "f_back", "f_box/lan3"], ["restart", "f_box", ""]],
	"driving": [["take_out", "d_switch/8", ""], ["cable", "d_fibre", "d_box/wan"], ["take_out", "d_desk", ""], ["take_out", "d_print", ""], ["cable", "d_box/lan1", "d_switch/1"], ["address", "d_desk", "itself"], ["address", "d_one", "itself"], ["address", "d_two", "itself"],
			["cable", "d_desk", "d_switch"], ["cable", "d_print", "d_switch"], ["cable", "d_one", "d_switch"], ["cable", "d_two", "d_switch"], ["address", "d_print", "d_desk"], ["restart", "d_box", ""]],
	"bowling": [["take_back", "b_s8", ""], ["take_back", "b_r5", ""], ["take_out", "b_cam", ""], ["take_out", "b_desk", ""], ["take_out", "b_lanes", ""], ["take_out", "b_wall/s1", ""], ["take_out", "b_wall/s2", ""], ["take_out", "b_wall/k1", ""], ["take_out", "b_wall/k2", ""],
			["cable", "b_fibre", "b_box/wan"], ["address", "b_desk", "itself"], ["address", "b_lanes", "itself"], ["address", "b_kiosk", "itself"], ["cable", "b_desk", "b_box"], ["cable", "b_lanes", "b_box"], ["cable", "b_box/lan3", "b_wall/s1"], ["cable", "b_box/lan4", "b_wall/s2"],
			["cable", "b_kiosk", "b_wall/k1"], ["cable", "b_card", "b_wall/k2"], ["restart", "b_box", ""]],
	"sewing": [["take_back", "sew_s8", ""], ["take_out", "sew_fibre", ""], ["take_out", "sew_till", ""], ["take_out", "sew_card", ""], ["take_out", "sew_rose", ""], ["take_out", "sew_back", ""], ["take_out", "sew_wall/v1", ""], ["take_out", "sew_wall/v2", ""],
			["take_out", "sew_wall/s1", ""], ["take_out", "sew_wall/s2", ""], ["stand", "sew_box", "shop"], ["cable", "sew_fibre", "sew_wall/v1"], ["cable", "sew_wall/s2", "sew_box/wan"], ["cable", "sew_till", "sew_box/lan1"], ["cable", "sew_card", "sew_box/lan2"],
			["cable", "sew_rose", "sew_box/lan3"], ["cable", "sew_box/lan4", "sew_wall/s1"], ["cable", "sew_wall/v2", "sew_back"], ["address", "sew_till", "itself"], ["address", "sew_rose", "itself"], ["address", "sew_back", "itself"], ["restart", "sew_box", ""]],
	"two": [["go", "petrol", ""], ["take_out", "pump_fibre", ""], ["take_out", "pump_pump", ""], ["take_out", "pump_till", ""], ["cable", "pump_fibre", "pump_box/wan"], ["cable", "pump_pump", "pump_box/lan1"], ["cable", "pump_till", "pump_box/lan2"], ["address", "pump_till", "itself"],
			["restart", "pump_box", ""], ["go", "bakery", ""], ["take_back", "bun_s8", ""], ["take_back", "bun_r5", ""], ["take_out", "bun_shop", ""], ["take_out", "bun_oven", ""], ["take_out", "bun_print", ""], ["cable", "bun_shop", "bun_old"], ["cable", "bun_oven", "bun_old"],
			["cable", "bun_print", "bun_old"], ["address", "bun_shop", "itself"], ["address", "bun_oven", "itself"], ["address", "bun_print", "itself"], ["pack", "r5", ""], ["box", "r5", "bun_old"], ["restart", "bun_r5", ""]],
	"league": [["take_back", "l_r8", ""], ["take_back", "l_r5", ""], ["take_back", "l_s8", ""], ["take_out", "l_fibre", ""], ["take_out", "l_air/wan", ""], ["take_out", "l_air/lan1", ""], ["take_out", "l_air/lan2", ""], ["take_out", "l_air/lan3", ""], ["take_out", "l_air/lan4", ""],
			["take_out", "l_box/wan", ""], ["take_out", "l_box/lan1", ""], ["take_out", "l_box/lan2", ""], ["take_out", "l_box/lan3", ""], ["take_out", "l_box/lan4", ""],
			["take_out", "l_desk", ""], ["take_out", "l_lanes", ""], ["take_out", "l_cam", ""], ["take_out", "l_wall/s1", ""], ["take_out", "l_wall/s2", ""], ["take_out", "l_wall/k1", ""], ["take_out", "l_wall/k2", ""], ["take_out", "l_kiosk", ""], ["take_out", "l_card", ""],
			["stand", "l_air", "desk"], ["stand", "l_box", "desk"], ["cable", "l_fibre", "l_air/wan"], ["cable", "l_air/lan1", "l_box/wan"], ["cable", "l_desk", "l_box/lan1"], ["cable", "l_lanes", "l_box/lan2"],
			["cable", "l_box/lan3", "l_wall/s1"], ["cable", "l_box/lan4", "l_wall/s2"], ["cable", "l_kiosk", "l_wall/k1"], ["cable", "l_card", "l_wall/k2"],
			["address", "l_desk", "itself"], ["address", "l_lanes", "itself"], ["address", "l_kiosk", "itself"], ["lend", "l_air", ""], ["lend", "l_box", ""], ["restart", "l_air", ""], ["restart", "l_box", ""]],
	"letter": [["take", "old_out new_in card_on pcs_on try_card back", ""], ["take_back", "h_r5", ""], ["take_out", "h_fibre", ""], ["take_out", "h_card", ""], ["take_out", "h_till", ""], ["take_out", "h_back", ""], ["cable", "h_fibre", "h_box/wan"], ["cable", "h_card", "h_box/lan1"],
			["cable", "h_till", "h_box/lan2"], ["cable", "h_back", "h_box/lan4"], ["address", "h_till", "itself"], ["address", "h_back", "itself"], ["restart", "h_card", ""], ["restart", "h_till", ""], ["restart", "h_back", ""], ["take", "old_out new_in card_on pcs_on try_card back", ""],
			["box", "r5", "h_box"], ["cable", "h_fibre", "h_r5/wan"], ["cable", "h_card", "h_r5/lan1"], ["cable", "h_till", "h_r5/lan2"], ["cable", "h_back", "h_r5/lan4"], ["restart", "h_card", ""], ["restart", "h_till", ""], ["restart", "h_back", ""], ["address", "h_till", "itself"], ["address", "h_back", "itself"]],
	"alone": [["take_out", "a_fibre", ""], ["take_out", "a_till", ""], ["take_out", "a_card", ""], ["take_out", "a_rose", ""], ["take_out", "a_back", ""], ["take_out", "a_print", ""], ["take_out", "a_temp", ""],
			["take_out", "a_wall/v1", ""], ["take_out", "a_wall/v2", ""], ["take_out", "a_wall/s1", ""], ["take_out", "a_wall/s2", ""], ["take_out", "a_box/wan", ""], ["take_out", "a_box/lan1", ""], ["take_out", "a_box/lan2", ""], ["take_out", "a_box/lan3", ""], ["take_out", "a_box/lan4", ""],
			["stand", "a_box", "shop"], ["stand", "a_s8", "shop"], ["cable", "a_fibre", "a_wall/v1"], ["cable", "a_wall/s2", "a_box/wan"], ["cable", "a_box/lan4", "a_wall/s1"], ["cable", "a_wall/v2", "a_back"], ["cable", "a_box/lan1", "a_s8/1"],
			["cable", "a_till", "a_box/lan2"], ["cable", "a_card", "a_box/lan3"], ["cable", "a_rose", "a_s8/2"], ["cable", "a_print", "a_s8/3"], ["cable", "a_temp", "a_s8/4"],
			["address", "a_till", "itself"], ["address", "a_rose", "itself"], ["address", "a_back", "itself"], ["address", "a_temp", "itself"], ["address", "a_print", "itself"], ["restart", "a_box", ""]],
	"mack": [["take_back", "mk_s8", ""], ["take_out", "mk_fibre", ""], ["take_out", "mk_pump", ""], ["take_out", "mk_kent", ""], ["take_out", "mk_till", ""], ["take_out", "mk_wash_card", ""], ["take_out", "mk_yard/p1", ""], ["take_out", "mk_yard/w1", ""],
			["take_out", "mk_r/wan", ""], ["take_out", "mk_r/lan1", ""], ["take_out", "mk_r/lan2", ""], ["take_out", "mk_r/lan3", ""], ["take_out", "mk_r/lan4", ""],
			["take_out", "mk_wash_r/wan", ""], ["take_out", "mk_wash_r/lan1", ""], ["take_out", "mk_wash_r/lan2", ""], ["take_out", "mk_wash_r/lan3", ""], ["take_out", "mk_wash_r/lan4", ""],
			["cable", "mk_fibre", "mk_r/wan"], ["cable", "mk_pump", "mk_r/lan1"], ["cable", "mk_kent", "mk_r/lan2"], ["cable", "mk_r/lan3", "mk_yard/p1"],
			["cable", "mk_yard/w1", "mk_wash_r/wan"], ["cable", "mk_till", "mk_wash_r/lan1"], ["cable", "mk_wash_card", "mk_wash_r/lan2"], ["lend", "mk_r", ""],
			["box", "s8", "mk_wash_r"], ["address", "mk_kent", "itself"], ["address", "mk_till", "itself"], ["restart", "mk_r", ""]],
}


## At the bowling hall somebody puts the R5 in as a box with more holes. That works when it lends no addresses, and Jocke says so.
func test_the_r5_as_a_box_with_holes() -> void:
	var h: GameHost = on_phone("bowling")
	ask_all(h)
	var jocke: Callable = func() -> String: return SiteLines.hint(h.get_state(), {}, GuideZeb.step(h.get_state()), 0)
	check(not (jocke.call() as String).contains("Ask what is in the wall"), "that has been asked: " + str(jocke.call()))
	tell(h, ["box", "r5", "b_kiosk"])
	check((jocke.call() as String).contains("a network of its own"), str(jocke.call()))
	tell(h, ["cable", "b_r5/wan", "b_r5/lan2"])
	tell(h, ["address", "b_kiosk", "b_desk"])
	tell(h, ["cable", "b_r5/lan3", "b_card"])
	equal([_ok(h, "stock"), _ok(h, "card")], [true, false], "the card machine asks the wrong one")
	check((jocke.call() as String).contains("stop it from lending"), str(jocke.call()))
	tell(h, ["stop_lending", "b_r5", ""])
	check(bool(call_of(h)["works"]), "and now everything works")
	tell(h, ["lend", "b_r5", ""])
	equal(_ok(h, "card"), false, "and not when it lends again")


## At the bakery Jocke goes by what is wrong now, and what he says there leads to the end, whichever box it is.
func test_jocke_leads_on_at_the_bakery() -> void:
	for box: String in ["s8", "r5"]:
		var h: GameHost = on_phone("two")
		var jocke: Callable = func() -> String: return SiteLines.hint(h.get_state(), {}, GuideZeb.step(h.get_state()), 0)
		tell(h, ["pack", box, ""])
		tell(h, ["go", "petrol", ""])
		check((jocke.call() as String).begins_with("It works at the petrol station now"), "on to the other one: " + str(jocke.call()))
		tell(h, ["go", "bakery", ""])
		check((jocke.call() as String).begins_with("Ask Zeb what is plugged into"), "nothing about the place that is mended: " + str(jocke.call()))
		ask_all(h)
		check((jocke.call() as String).begins_with("The grey box is dead"), "that has been asked: " + str(jocke.call()))
		tell(h, ["box", box, "bun_old"])
		if box == "r5":
			check(bool(call_of(h)["works"]), "the R5 does both")
			for wrong: Array in [[["cable", "bun_r5/lan1", "bun_r5/wan"], "INTERNET on the R5"], [["take_out", "bun_print", ""], "has no cable now"], [["stop_lending", "bun_r5", ""], "lend addresses again"]]:
				var before: Dictionary = h.to_save()
				tell(h, wrong[0])
				if not bool(call_of(h)["works"]):
					check((jocke.call() as String).contains(wrong[1]), "%s: %s" % [wrong[0], jocke.call()])
				h.load_save(JSON.parse_string(JSON.stringify(before)) as Dictionary)
			continue
		for thing: String in ["bun_shop", "bun_oven"]:
			check((jocke.call() as String).contains("point at the printer") and (jocke.call() as String).contains(ZebCall.called(h._sim, "two", {}, thing)), str(jocke.call()))
			tell(h, ["address", thing, "bun_print"])
		check(bool(call_of(h)["works"]), "and it works when he has been listened to")


## Wherever two changes at the bakery lead, doing what Jocke says there ends in a bakery that works.
func test_jocke_leads_on_from_anywhere() -> void:
	var steps: Array = [["address", "bun_print", "itself"], ["address", "bun_shop", "bun_print"], ["address", "bun_oven", "bun_print"], ["take_out", "bun_print", ""], ["stop_lending", "bun_r5", ""], ["cable", "bun_oven", "bun_r5/wan"]]
	for box: String in ["s8", "r5"]:
		var h: GameHost = on_phone("two")
		tell(h, ["pack", box, ""])
		tell(h, ["go", "bakery", ""])
		tell(h, ["box", box, "bun_old"])
		var start: String = JSON.stringify(h.to_save())
		for first: Array in steps:
			for second: Array in steps:
				if box == "s8" and (str(first).contains("bun_r5") or str(second).contains("bun_r5")):
					continue
				h.load_save(JSON.parse_string(start) as Dictionary)
				for one: Array in [first, second]:
					h.submit(SuggestZebCommand.new(one[0], one[1], one[2], true))
				var keys: Array[String] = []
				while not ZebCall.room_works(h._sim, "bakery") and keys.size() < 8:
					keys.append(str(call_of(h)["hint"]["key"]))
					_do_as_jocke_says(h, box)
				check(ZebCall.room_works(h._sim, "bakery"), "%s, %s, %s: he said %s" % [box, first, second, keys])


func _do_as_jocke_says(h: GameHost, box: String) -> void:
	var hint: Dictionary = call_of(h)["hint"]
	var thing: String = ""
	for one: String in ["bun_shop", "bun_oven", "bun_print"]:
		if ZebCall.called(h._sim, "two", {}, one) == str(hint["thing"]):
			thing = one
	match str(hint["key"]):
		"bare":
			tell(h, ["cable", thing, "bun_" + box])
		"outside":
			tell(h, ["cable", thing, ["bun_r5/lan1", "bun_r5/lan2", "bun_r5/lan3", "bun_r5/lan4"].filter(func(hole: String) -> bool: return h._sim.peer_of(hole) == "")[0]])
		"no_address":
			tell(h, ["address", thing, "bun_print"])
		"printer_none":
			tell(h, ["address", "bun_print", thing])
		"lends_not":
			tell(h, ["lend", "bun_r5", ""])
		"nobody":
			for step: Array in [["take_back", "bun_s8", ""], ["pack", "r5", ""], ["box", "r5", "bun_old"]]:
				tell(h, step)


## Taken out again, everything goes as it went before the box came, whichever holes the cables were moved to since.
func test_out_again_as_it_was() -> void:
	for moved: Array in [[], [["cable", "b_r5/wan", "b_r5/lan2"]], [["cable", "b_r5/wan", "b_r5/lan2"], ["address", "b_kiosk", "b_desk"], ["cable", "b_r5/lan3", "b_card"]], [["cable", "b_r5/lan1", "b_r5/lan4"]], [["cable", "b_r5/wan", "b_r5/lan1"]]]:
		for is_old: bool in [false, true]:
			var h: GameHost = on_phone("bowling")
			ask_all(h)
			tell(h, ["box", "r5", "b_kiosk"])
			for step: Array in moved:
				tell(h, step)
			if is_old:
				# A game saved before it was written down how the cables went.
				(h._sim.firm.zeb.call["told"] as Dictionary).erase("before:b_r5")
			var text: String = str(tell(h, ["take_back", "b_r5", ""])["text"])
			equal(h._sim.peer_of("b_kiosk/eth0"), "b_wall/k1", "%s: the kiosk computer has its cable again: %s" % [moved, text])
			equal([_ok(h, "list"), _ok(h, "stock"), _ok(h, "card")], [true, true, false], "%s: as it was" % [moved])


## A cable that crosses another one goes under it, and does not look as if it was joined to it.
func test_a_crossing_is_no_joint() -> void:
	var h: GameHost = on_phone("florist")
	ask_all(h)
	var layout := CallLayout.new()
	layout.setup(Zeb.info("florist")["things"] as Dictionary)
	var hopped: int = 0
	for one: PencilMark in layout.marks(call_of(h)["drawing"]):
		if one.key.begins_with("line:"):
			var line_key: String = one.key.trim_prefix("line:")
			var raw: PackedVector2Array = layout._ways.get(line_key, PackedVector2Array())
			if layout._with_hops(raw, line_key).size() > raw.size():
				hopped += 1
				equal(one.parts.size(), 1, "a bow hop keeps the line unbroken: " + line_key)
	check(hopped >= 1, "there are bow hops where the cables cross")
