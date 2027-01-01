extends "res://tests/case_zeb.gd"
## The sewing machine shop in November: the printer that Zeb put in alone has an address that the router lends to somebody else as well. What mends it for
## good and what only mends it this evening, the two things he writes down from then on, and the evening his mother calls.

const CHRISTMAS := "2008-12-23"
const TEST := "2008-12-09"
const PRINTS: Array = ["print_till", "print_rose", "print_back"]

## The evening he calls from there, for each way the shop was built in the summer.
static var _november: Dictionary = {}


func open_it() -> void:
	Zeb.forced = 1
	Zeb.autumn_forced = 1
	ZebDays.forced = 1
	ZebAlone.forced = 1


func close_it() -> void:
	Zeb.forced = -1
	Zeb.autumn_forced = -1
	ZebDays.forced = -1
	ZebAlone.forced = -1


## He calls from Gun-Britt's. `summer` is which of the two ways the shop was built in: with the router in the shop, or in the vault.
func printer(summer: int = 0) -> GameHost:
	if not _november.has(summer):
		var made: GameHost = written()
		open_it()
		does(made, SettleZebCommand.new("both"))
		for earlier: String in Zeb.order():
			until(made, func() -> bool: return bool(z(made)["rings"]))
			if earlier == ZebAlone.ID:
				break
			does(made, AnswerZebCommand.new())
			solve(made, WAYS[earlier][summer if earlier == ZebAlone.BEFORE else 0])
			does(made, HangUpZebCommand.new("done"))
		_november[summer] = JSON.stringify(made.to_save())
	open_it()
	var h: GameHost = host()
	check(h.load_save(JSON.parse_string(_november[summer]) as Dictionary), "the evening he calls loads")
	does(h, AnswerZebCommand.new())
	equal(str(call_of(h).get("id", "")), ZebAlone.ID, "he is at the sewing machine shop")
	return h


## It works and he has gone home.
func gone_home(way: Array = WAYS["alone"][0]) -> GameHost:
	var h: GameHost = printer()
	solve(h, way)
	does(h, HangUpZebCommand.new("done"))
	return h


## Zeb's mother is on the phone. As when she has called once before, she does not wait for company here: what is looked at is what comes of the answer.
func mum_calls() -> GameHost:
	var h: GameHost = gone_home()
	h._sim.firm.note_seen(ZebAlone.HAS_CALLED)
	until(h, func() -> bool: return ZebAlone.is_calling(h._sim.firm))
	return h


func ip_of(h: GameHost, thing: String) -> String:
	return Ip.to_text(ZebCall.address(h._sim, ZebAlone.ID, thing))


func number_of(h: GameHost, thing: String) -> int:
	return int(ip_of(h, thing).get_slice(".", 3))


func lends(h: GameHost) -> Array:
	var net: RouterNet = h._sim.dev(ZebAlone.BOX).nets[0]
	return [Ip.to_text(net.dhcp_first), Ip.to_text(net.dhcp_last)]


func mended(h: GameHost) -> bool:
	return bool(h._sim.how_site(ZebAlone.ID)["mended"])


func off(h: GameHost) -> Array:
	return net_state(h, ZebAlone.ID).filter(func(one: Dictionary) -> bool: return not bool(one["ok"])).map(func(one: Dictionary) -> String: return str(one["id"]))


func said(h: GameHost) -> String:
	return "\n".join(PackedStringArray((call_of(h)["said"] as Array).map(func(one: Dictionary) -> String: return str(one["text"]))))


func step_of(h: GameHost) -> String:
	return GuideZeb.step(h.get_state())


func mum(h: GameHost) -> Dictionary:
	return h._sim.firm.zeb.mum


## It prints this evening, and the next new computer can take the printer's address again.
func only_for_now(h: GameHost, label: String) -> void:
	check(mended(h), "%s: it prints now: %s" % [label, off(h)])
	check(not ZebAlone.is_safe(h._sim), label + ": and it can happen again")
	var call: Dictionary = call_of(h)
	equal([call["works"], call["notes_pick"], call["hint"]["key"]], [false, false, "in_pool"], label + ": so it is not done")
	equal(step_of(h), "zeb_on_phone", label + ": and he is still on the phone about it")
	refused(h.submit(HangUpZebCommand.new("done")), "NOT_DONE", label + ": he does not go home yet", "how")
	refused(h.submit(PickNotesCommand.new(["cables", "typed"])), "NOT_NOW", label + ": nothing to write down yet")
	# What Jocke says then is about just this.
	var words: Dictionary = (JSON.parse_string(FileAccess.get_file_as_string("res://data/site_steps.json")) as Dictionary)["steps"]["zeb_on_phone"]["alone_now"]
	check(words.has(call["hint"]["key"]), label + ": Jocke has something to say about it")


# ---------------------------------------------------------------------------
# Whether it is there

func test_it_waits_for_its_switch() -> void:
	open_it()
	ZebSame.forced = 0
	equal(Zeb.order(), Zeb.all_order().filter(func(id: String) -> bool: return id != ZebSame.ID), "with the switch on all of them come, but for the one with a switch of its own")
	equal(str(Zeb.order()[-1]), ZebAlone.ID, "and this one is the last")
	ZebAlone.forced = 0
	check(not ZebAlone.is_open() and not Zeb.order().has(ZebAlone.ID) and Zeb.all_order().has(ZebAlone.ID), "off: nobody meets it, and a save can still hold it")
	ZebAlone.forced = 1
	ZebDays.forced = 0
	check(not ZebAlone.is_open() and not Zeb.order().has(ZebAlone.ID), "never without the one before it")
	ZebSame.forced = -1
	close_it()


## Whoever has come somewhere in it loads that game with the switch off again, and can go on from there.
func test_every_save_loads_with_the_switch_off() -> void:
	var h: GameHost = printer()
	var saves: Dictionary = {"he is on the phone": h.to_save().duplicate(true)}
	tell(h, WAYS["alone"][0][0])
	saves["only the paper is left"] = h.to_save().duplicate(true)
	tell(h, WAYS["alone"][0][1])
	does(h, HangUpZebCommand.new("done"))
	saves["he has gone home"] = h.to_save().duplicate(true)
	until(h, func() -> bool: return ZebAlone.is_calling(h._sim.firm))
	saves["his mother is on the phone"] = h.to_save().duplicate(true)
	does(h, AnswerMumCommand.new("two_days"))
	saves["she has her answer"] = h.to_save().duplicate(true)
	ZebAlone.forced = 0
	for label: String in saves:
		var other: GameHost = host()
		check(other.load_save(JSON.parse_string(JSON.stringify(saves[label])) as Dictionary), label + ": it loads")
		equal(z(other)["mum"], {}, label + ": and nothing is seen of her")
		if label == "he is on the phone":
			tell(other, WAYS["alone"][0][0])
		if not call_of(other).is_empty():
			check(bool(call_of(other)["works"]), label + ": with nothing to write down it is done when it works")
			does(other, HangUpZebCommand.new("done"))
		does(other, EndDayCommand.new(other._sim.firm.day + 1))
	close_it()


## A save from before any of this has neither the notes nor the mother in it.
func test_an_older_save_loads() -> void:
	var h: GameHost = printer()
	var save: Dictionary = JSON.parse_string(JSON.stringify(h.to_save()))
	check(_without_new_fields(save), "they were in it")
	var other: GameHost = host()
	check(other.load_save(save), "it loads without them")
	equal([other._sim.firm.zeb.notes, other._sim.firm.zeb.mum], [[], {}], "and has none")
	close_it()


## Takes "notes" and "mum" out of Zeb's part of a save, wherever that is. Returns whether they were there.
func _without_new_fields(part: Variant) -> bool:
	if not part is Dictionary:
		return false
	if (part as Dictionary).has("notes") and (part as Dictionary).has("mum"):
		(part as Dictionary).erase("notes")
		(part as Dictionary).erase("mum")
		return true
	return (part as Dictionary).values().any(_without_new_fields)


# ---------------------------------------------------------------------------
# What he finds there

func test_as_he_finds_it() -> void:
	for summer: int in 2:
		var label: String = "summer %d" % summer
		var h: GameHost = printer(summer)
		equal([ip_of(h, "a_print"), ip_of(h, "a_temp")], ["192.168.1.200", "192.168.1.200"], label + ": two have the same address")
		equal(lends(h), ["192.168.1.100", "192.168.1.250"], label + ": the router lends that one too")
		check(PRINTS.any(func(need: String) -> bool: return off(h).has(need)), label + ": it does not print: %s" % [off(h)])
		check(not off(h).has("card") and not off(h).has("till") and not off(h).has("rose") and not off(h).has("sales"), label + ": what worked in the summer works: %s" % [off(h)])
		check(h._sim.is_present("a_s8"), label + ": there is a switch")
		equal(str(h._sim.firm.zeb.call["told"].get("stands:a_s8", "")), "shop", label + ": in the shop, where the printer is")
		for thing: String in ["a_print", "a_temp"]:
			check(h._sim.peer_of(thing + "/eth0") != "", "%s: %s has its cable" % [label, thing])
		equal([call_of(h)["works"], call_of(h)["notes_pick"], step_of(h)], [false, false, "zeb_on_phone"], label + ": there is something to do")
		reloaded(h)
	close_it()


## The drawing from the summer is as it was then, and on it is what he did alone.
func test_the_folder() -> void:
	for summer: int in 2:
		var h: GameHost = printer(summer)
		var folder: Dictionary = call_of(h)["folder_drawing"]
		equal(str(folder.get("id", "")), ZebAlone.BEFORE, "it is the one from the summer")
		var ids: Array = (folder["things"] as Array).map(func(one: Dictionary) -> String: return str(one["id"]))
		check(not ids.is_empty() and ids.all(func(id: String) -> bool: return id.begins_with("sew_")), "with nothing on it that came later: %s" % [ids])
		var job: Dictionary = folder["september_job"]
		check(str(job.get("text", "")).contains("by himself") and str(job["text"]).contains("isn't on this drawing"), "the slip says what he did: %s" % job)
		check(str(job.get("date", "")).contains("September"), "and when: %s" % job)
		equal(z(h)["september_job"], job, "the same one as in the folder on the shelf")
	var before: GameHost = written()
	open_it()
	equal(z(before)["september_job"], {}, "nothing of it before he has been there in the summer")
	close_it()


## What the router lends can be asked for, and is on the drawing after that.
func test_what_the_router_lends() -> void:
	var h: GameHost = printer()
	var of_box: Callable = func() -> Dictionary:
		return (call_of(h)["drawing"]["things"] as Array).filter(func(one: Dictionary) -> bool: return one["id"] == "a_box")[0]["lends"]
	equal(of_box.call(), {"known": false, "text": ""}, "nobody has asked")
	does(h, AskZebCommand.new("a_box", "lends", ""))
	check(said(h).contains("192.168.1.100") and said(h).contains("192.168.1.250"), "he reads it out")
	equal(of_box.call(), {"known": true, "text": "192.168.1.100 to 192.168.1.250"}, "it is on the drawing")
	tell(h, ["pool_below", "a_box", ""])
	equal(of_box.call()["text"], "192.168.1.100 to 192.168.1.150", "and what it lends now")
	reloaded(h)
	close_it()


## The note that belongs to the call does not say what is wrong before he has told enough to see it.
func test_the_note_waits_for_what_he_tells() -> void:
	var note: Callable = func(h: GameHost) -> String: return GuideSites.note_of(h.get_state(), "zeb_on_phone")
	for asked: Array in [["a_box", "lends"], ["a_print", "address"]]:
		var h: GameHost = printer()
		equal(note.call(h), "by_phone", "%s: he has only just called" % [asked])
		does(h, AskZebCommand.new("customer", "days", ""))
		equal(note.call(h), "by_phone", "%s: the crosses in the calendar say nothing of it" % [asked])
		does(h, AskZebCommand.new(asked[0], asked[1], ""))
		if asked[1] == "address":
			does(h, AskZebCommand.new("place", "around", ""))
			does(h, AskZebCommand.new("a_temp", "address", ""))
		equal(note.call(h), "static_in_pool", "%s: now it can be seen" % [asked])
		equal(note.call(reloaded(h)), "static_in_pool", "%s: after loading too" % [asked])
	close_it()


## He typed the printer's address in himself, and says so. What somebody else has typed in he only finds.
func test_he_knows_whose_address_it_is() -> void:
	var h: GameHost = printer()
	does(h, AskZebCommand.new("a_print", "address", ""))
	check(said(h).contains("192.168.1.200. i typed that in myself. the gateway is 192.168.1.1"), "it was him: " + said(h).right(300))
	check(not said(h).contains("somebody has typed it in"), "and not somebody")
	close_it()


# ---------------------------------------------------------------------------
# What mends it

## All three ways, in the shop as it was built in both ways, saved and loaded after each step.
func test_all_three_ways() -> void:
	for summer: int in 2:
		for number: int in 3:
			var way: Array = WAYS["alone"][number]
			var label: String = "summer %d, %s" % [summer, way[0]]
			var h: GameHost = reloaded(printer(summer))
			tell(h, way[0])
			h = reloaded(h)
			check(mended(h) and ZebAlone.is_safe(h._sim), "%s: it works and goes on working: %s" % [label, off(h)])
			match number:
				0:
					equal([ip_of(h, "a_print"), lends(h)[1]], ["192.168.1.200", "192.168.1.150"], label + ": the printer is above what is lent")
					check(number_of(h, "a_temp") >= 100 and number_of(h, "a_temp") <= 150, label + ": Jenny's has another one: " + ip_of(h, "a_temp"))
				1:
					check(number_of(h, "a_print") >= 50 and number_of(h, "a_print") < 100, label + ": the printer is below what is lent: " + ip_of(h, "a_print"))
				2:
					check(h._sim.dev("a_print").auto and ip_of(h, "a_print") != ip_of(h, "a_temp"), "%s: each has been lent its own: %s" % [label, ip_of(h, "a_print")])
			# All that is left is what he writes down.
			equal([call_of(h)["works"], call_of(h)["notes_pick"], call_of(h)["hint"]["key"], step_of(h)], [false, true, "notes", "zeb_notes"], label + ": only the paper is left")
			refused(h.submit(HangUpZebCommand.new("done")), "NOT_DONE", label + ": he asks first", "how")
			tell(h, way[1])
			h = reloaded(h)
			equal([call_of(h)["works"], call_of(h)["notes_pick"], step_of(h)], [true, false, "zeb_works"], label + ": now it is done")
			equal(h._sim.firm.zeb.notes, Array(str(way[1][1]).split(" ")), label + ": he remembers which")
			does(h, HangUpZebCommand.new("done"))
			h = reloaded(h)
			var done: Dictionary = h._sim.firm.zeb.done[-1]
			equal([done["id"], done["billed"], done["amount"], done["tries"]], ["alone", 2, 260, 1], label + ": an hour, as agreed")
			equal(z(h)["notes"], Array(str(way[1][1]).split(" ")), label + ": also when he has gone home")
			check((z(h)["drawings"] as Dictionary).has("alone"), label + ": the new drawing is in the folder")
			var kept: Dictionary = z(h)["drawings"]["alone"]
			check((kept["things"] as Array).all(func(thing: Dictionary) -> bool: return bool(thing["gone"]) or (thing["ends"] as Array).all(func(end: Dictionary) -> bool: return bool(end["known"]))), label + ": and no socket on it has a question mark")
			check((kept["lines"] as Array).any(func(one: Dictionary) -> bool: return str(one["known"]) == "told"), label + ": the cables are drawn")
	close_it()


## Turned off and on, the router has forgotten who had what, and Jenny's laptop gets another number. That lasts until somebody new comes.
func test_a_restart_is_only_for_now() -> void:
	for summer: int in 2:
		var h: GameHost = printer(summer)
		tell(h, ["restart", "a_box", ""])
		only_for_now(h, "restart, summer %d" % summer)
		check(said(h).contains("192.168.1.200 typed in by hand"), "he says what is left: " + said(h).right(300))
		h = reloaded(h)
		only_for_now(h, "restart and loaded, summer %d" % summer)
		solve(h, WAYS["alone"][0 if summer == 0 else 1])
	close_it()


## Another typed number high up is still one that the router lends.
func test_201_is_only_for_now() -> void:
	var h: GameHost = printer()
	# "Like the till" says that it is like it already, and nothing is changed by that.
	tell(h, ["address", "a_print", "a_till"])
	equal(ip_of(h, "a_print"), "192.168.1.200", "it has one of the same kind")
	check(not mended(h) and not bool(call_of(h)["works"]), "and that mends nothing")
	# Typed in all the same.
	ZebHands._do(h._sim, SetPcAddressCommand.new("a_print", "192.168.1.201", "255.255.255.0", "192.168.1.1", "198.51.100.53"))
	h = reloaded(h)
	equal(ip_of(h, "a_print"), "192.168.1.201", "the next number")
	only_for_now(h, ".201")
	tell(h, ["address", "a_print", "outside"])
	check(number_of(h, "a_print") < 100, "it can still be given one that is not lent: " + ip_of(h, "a_print"))
	equal(call_of(h)["notes_pick"], true, "and then it is mended for good")
	close_it()


## Restarting the switch does nothing at all.
func test_the_switch_has_nothing_to_do_with_it() -> void:
	var h: GameHost = printer()
	tell(h, ["restart", "a_s8", ""])
	check(not mended(h) and not bool(call_of(h)["works"]), "it is as before")
	equal([ip_of(h, "a_print"), ip_of(h, "a_temp")], ["192.168.1.200", "192.168.1.200"], "with the same addresses")
	close_it()


## Whoever changes the addresses without having asked what is lent is guessing.
func test_who_asks_first_does_not_guess() -> void:
	var h: GameHost = printer()
	check(ZebCall.is_blind(h._sim, "pool_below", "a_box", "") and ZebCall.is_blind(h._sim, "address", "a_print", "outside"), "nobody knows what it lends")
	for one: Array in WELL["alone"]:
		does(h, AskZebCommand.new(one[0], one[1], one[2]))
	check(not ZebCall.is_blind(h._sim, "pool_below", "a_box", "") and not ZebCall.is_blind(h._sim, "address", "a_print", "outside"), "now it is known")
	equal(call_of(h)["hint"]["skip"], 2, "and Jocke does not say what is found out already")
	close_it()


# ---------------------------------------------------------------------------
# What he writes down

func test_two_of_four() -> void:
	var h: GameHost = printer()
	refused(h.submit(PickNotesCommand.new(["cables", "typed"])), "NOT_NOW", "before it works")
	tell(h, WAYS["alone"][0][0])
	var choices: Array = (call_of(h)["notes_choices"] as Array).map(func(one: Dictionary) -> String: return str(one["id"]))
	equal(choices, Array(ZebAlone.NOTES), "four to choose from")
	check((call_of(h)["notes_choices"] as Array).all(func(one: Dictionary) -> bool: return str(one["text"]).length() > 10), "each with its words")
	for wrong: Array in [[], ["cables"], ["cables", "typed", "done"], ["cables", "cables"], ["cables", "passwords"], [1, 2]]:
		refused(h.submit(PickNotesCommand.new(wrong)), "BAD_VALUE", str(wrong), "picks")
		equal(h._sim.firm.zeb.notes, [], "%s: nothing is kept of it" % [wrong])
	var save: String = JSON.stringify(h.to_save())
	for first: int in choices.size():
		for second: int in range(first + 1, choices.size()):
			var other: GameHost = host()
			check(other.load_save(JSON.parse_string(save) as Dictionary), "it loads")
			var two: Array = [choices[second], choices[first]]
			does(other, PickNotesCommand.new(two))
			equal([other._sim.firm.zeb.notes, call_of(other)["works"], call_of(other)["notes_choices"]], [two, true, []], "%s will do" % [two])
			check(said(other).contains(str(Zeb.info("alone")["noted"])), "he says that he will")
			refused(other.submit(PickNotesCommand.new(["typed", "done"])), "NOT_NOW", "once is enough")
	close_it()


## A save where somebody has changed what he writes down, or when she calls, cannot be used.
func test_a_broken_save_is_not_loaded() -> void:
	for picks: Variant in [["cables"], ["cables", "cables"], ["cables", "x"], "cables"]:
		check(not ZebAlone.are_notes(picks), "not %s" % [picks])
	var rings: Dictionary = {"state": "rings", "day": 300, "choice": "", "until": -1, "test_day": -1, "passed": false}
	check(ZebAlone.is_mum({}) and ZebAlone.is_mum(rings), "these can be")
	for change: Dictionary in [{"state": "gone"}, {"day": -3}, {"choice": "two_days"}, {"state": "done"}, {"passed": "yes"}]:
		check(not ZebAlone.is_mum(rings.merged(change, true)), "not with %s" % change)


# ---------------------------------------------------------------------------
# His mother

func test_she_calls_the_day_after() -> void:
	var h: GameHost = gone_home()
	var firm_of: Firm = h._sim.firm
	var today: int = firm_of.day
	equal([mum(h)["state"], int(mum(h)["day"])], ["waits", GameDate.add_working_days(today, 1)], "on the next working day")
	equal(z(h)["mum"]["who"], "", "nobody knows who it will be")
	refused(h.submit(AnswerMumCommand.new("two_days")), "NOT_RINGING", "she has not called")
	h = reloaded(h)
	until(h, func() -> bool: return ZebAlone.is_calling(h._sim.firm))
	# She calls when something else has been done that day. Here nobody does anything, so she calls by herself when she has waited long enough.
	var first: int = GameDate.add_working_days(today, 1)
	check(h._sim.firm.day >= first and h._sim.firm.day <= GameDate.working_day_from(first + FullDays.value("small_waits")), "then she does: %s" % GameDate.of(h._sim.firm.day)["text"])
	h = reloaded(h)
	var its: Dictionary = z(h)["mum"]
	equal([its["who"], (its["lines"] as Array).size(), (its["choices"] as Array).map(func(one: Dictionary) -> String: return str(one["id"]))], ["Karin, Zeb's mother", 4, Array(ZebAlone.CHOICES)], "with what she says")
	equal(step_of(h), "zeb_mum", "and Jocke says to answer")
	refused(h.submit(AnswerMumCommand.new("never")), "BAD_VALUE", "not an answer", "choice")
	check(ZebAlone.is_calling(h._sim.firm), "she is still there")
	close_it()


func test_nobody_answers_her() -> void:
	var h: GameHost = mum_calls()
	for turn: int in 3:
		var day: int = h._sim.firm.day
		equal(ZebAlone.mum_day(h._sim.firm), GameDate.add_working_days(day, 1), "the calendar has her on the next working day")
		does(h, EndDayCommand.new(day + 1))
		h = reloaded(h)
		until(h, func() -> bool: return ZebAlone.is_calling(h._sim.firm))
		equal(h._sim.firm.day, GameDate.add_working_days(day, 1), "and she calls again then")
	does(h, AnswerMumCommand.new("as_now"))
	equal(mum(h)["state"], "done", "until somebody answers")
	close_it()


## Two afternoons a week until Christmas, and then as before.
func test_two_afternoons() -> void:
	var h: GameHost = mum_calls()
	var reply: Dictionary = does(h, AnswerMumCommand.new("two_days"))
	check(str(reply["text"]).contains("fridge"), "she has something to say to that: " + str(reply["text"]))
	h = reloaded(h)
	var last: int = Zeb.day_named(CHRISTMAS)
	equal([mum(h)["state"], mum(h)["choice"], int(mum(h)["until"])], ["done", "two_days", last], "until Christmas")
	refused(h.submit(AnswerMumCommand.new("as_now")), "NOT_RINGING", "she has hung up")
	var firm_of: Firm = h._sim.firm
	var fewer: int = 0
	for day: int in range(firm_of.day + 1, last + 15):
		var comes: bool = ZebDays.arrives(firm_of, day) >= 0
		var would: bool = ZebDays.arrives(null, day) >= 0
		var agreed: bool = day > last or ZebDays.is_whole_day(day) or GameDate.weekday_of(day) in [1, 3]
		equal(comes, would and agreed, str(GameDate.of(day)["text"]))
		fewer += int(would and not comes)
	check(fewer > 10, "he is at home more: %d days" % fewer)
	close_it()


## Nothing is changed, and he passes.
func test_as_now() -> void:
	var h: GameHost = mum_calls()
	does(h, AnswerMumCommand.new("as_now"))
	h = reloaded(h)
	var test_day: int = Zeb.day_named(TEST)
	equal([mum(h)["choice"], int(mum(h)["test_day"]), mum(h)["passed"]], ["as_now", test_day, false], "it is about his test")
	for day: int in range(h._sim.firm.day + 1, test_day + 30):
		equal(ZebDays.arrives(h._sim.firm, day), ZebDays.arrives(null, day), "%s: as before" % GameDate.of(day)["text"])
	until(h, func() -> bool: return h._sim.firm.day >= test_day)
	equal(mum(h)["passed"], false, "nobody knows on the day itself")
	does(h, EndDayCommand.new(test_day + 1))
	equal(mum(h)["passed"], true, "he has passed")
	reloaded(h)
	close_it()


## The jobs he does by himself: fewer while he works less, and an exam then takes nothing more.
func test_his_own_hours() -> void:
	var h: GameHost = mum_calls()
	var save: String = JSON.stringify(h.to_save())
	for choice: String in ZebAlone.CHOICES:
		var other: GameHost = host()
		check(other.load_save(JSON.parse_string(save) as Dictionary), "it loads")
		does(other, AnswerMumCommand.new(choice))
		var zeb: Zeb = other._sim.firm.zeb
		var less: bool = choice == "two_days"
		for deal: String in ["both", "pay", "free"]:
			var full: int = 2 if deal == "free" else 8
			var few: int = 1 if deal == "free" else 4
			var got: Array = ["2008-10-25", "2008-11-25", "2008-12-25", "2009-01-25"].map(func(date: String) -> int: return Zeb.own_hours(deal, Zeb.day_named(date), zeb))
			equal(got, [full, few if less else full, few, full], "%s, %s" % [choice, deal])
	close_it()


## On the 25th of November the book has his hour at Gun-Britt's and what he did by himself, and says why that was less.
func test_the_book() -> void:
	for one: Array in [["two_days", 4, "4 h in November. Two afternoons a week until Christmas"], ["as_now", 8, "8 h in November"]]:
		var h: GameHost = mum_calls()
		does(h, AnswerMumCommand.new(one[0]))
		var bill: int = Zeb.day_named("2008-11-25")
		check(h._sim.firm.day < bill, "she has called before it is added up")
		until(h, func() -> bool: return h._sim.firm.day >= bill)
		h = reloaded(h)
		var book: Array = (firm(h)["book"] as Array).filter(func(line: Dictionary) -> bool: return int(line.get("day", bill)) == bill)
		var own: Array = book.filter(func(line: Dictionary) -> bool: return str(line["text"]).begins_with("Small jobs that Zeb does by himself, ") and str(line["text"]).contains("in November"))
		equal(own.map(func(line: Dictionary) -> Array: return [str(line["text"]).ends_with(one[2]), int(line["amount"])]), [[true, int(one[1]) * int(Zeb.value("sold"))]], "%s: %s" % [one[0], own])
		var there: Array = book.filter(func(line: Dictionary) -> bool: return str(line["text"]).begins_with("Tingvalls Symaskiner, Zeb, 1 h"))
		equal(there.map(func(line: Dictionary) -> int: return int(line["amount"])), [int(Zeb.value("sold"))], "%s: Gun-Britt pays for one hour" % one[0])
	close_it()


## She never calls in the middle of something at the clinic, and nothing there begins while she is on the phone.
func test_the_clinic_and_his_mother() -> void:
	var h: GameHost = gone_home()
	var firm_of: Firm = h._sim.firm
	var hers: Dictionary = mum(h).duplicate()
	# The player is busy with one of them on her day, so she calls on the next working day.
	firm_of.zeb.mum = hers.merged({"day": firm_of.day}, true)
	var before: Array = [firm_of.care.began, firm_of.care.stage]
	firm_of.care.began = firm_of.day
	firm_of.care.stage = Care.XRAY
	equal(ZebAlone.new_day(h._sim), [] as Array[Dictionary], "she does not call into it")
	equal([mum(h)["state"], int(mum(h)["day"])], ["waits", GameDate.add_working_days(firm_of.day, 1)], "she waits a day")
	firm_of.care.began = before[0]
	firm_of.care.stage = before[1]
	# And while she is on the phone none of them begins.
	h = mum_calls()
	check(ZebAlone.mum_takes_evening(h._sim.firm) and not Care.is_quiet_for(h._sim, Care.PAPERS), "nothing else begins that evening")
	does(h, AnswerMumCommand.new("two_days"))
	check(not ZebAlone.mum_takes_evening(h._sim.firm), "and then the evening is free")
	close_it()
