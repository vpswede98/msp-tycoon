extends "res://tests/case_zeb.gd"
## The flower shop in October: Zeb has no signal in the cellar, so the player writes down what he is to do, and he does just that. Whatever is on the
## paper and in whatever order, the shop works afterwards or can be mended on the phone. And the days he can go somewhere at all.
##
## LETTER_ALL=1 tries every order there is, also of the long ones.

static var _october: Dictionary = {}

const GOOD: Array = ["old_out", "new_in", "card_on", "pcs_on", "try_card", "back"]
const HOLES: Dictionary = {"h_fibre": "h_r5/wan", "h_card": "h_r5/lan1", "h_till": "h_r5/lan2", "h_back": "h_r5/lan4"}
const HOSTS: Array = ["h_card", "h_till", "h_back"]
## How many of the orders with more than three lines are tried when not all of them are.
const LONG_ONES := 60


func open_it() -> void:
	Zeb.autumn_forced = 1
	ZebDays.forced = 1
	ZebAlone.forced = 0  # the letter is the last one here: what follows it has its own suites
	ZebSame.forced = 0


func close_it() -> void:
	Zeb.autumn_forced = -1
	ZebDays.forced = -1
	ZebAlone.forced = -1
	ZebSame.forced = -1


## As the game was before "open_zeb_b": data/site_work.json has it on now, so off has to be said. close_it() hands it back.
func switch_off() -> void:
	close_it()
	ZebDays.forced = 0


## He has just been sent to Ros-Marie's, and calls from there.
func letter() -> GameHost:
	open_it()
	if _october.is_empty():
		var made: GameHost = on_phone("league")
		open_it()
		solve(made, WAYS["league"][0])
		does(made, HangUpZebCommand.new("done"))
		until(made, func() -> bool: return bool(z(made)["rings"]))
		_october = JSON.parse_string(JSON.stringify(made.to_save()))
	var h: GameHost = host()
	check(h.load_save(_october), "the day at the flower shop loads")
	does(h, AnswerZebCommand.new())
	return h


func again(h: GameHost) -> GameHost:
	var other: GameHost = host()
	check(other.load_save(JSON.parse_string(JSON.stringify(h.to_save())) as Dictionary), "it is in a save")
	return other


## He is given the paper, and calls when he has come up again.
func paper(h: GameHost, ids: Array) -> void:
	does(h, WriteSlipsCommand.new(ids))
	does(h, HangUpZebCommand.new("take"))
	until(h, func() -> bool: return bool(z(h)["rings"]))
	does(h, AnswerZebCommand.new())


func shop_works(h: GameHost) -> bool:
	return bool(call_of(h).get("works", false))


func needs(h: GameHost) -> Array:
	return net_state(h, "letter").filter(func(one: Dictionary) -> bool: return bool(one["ok"])).map(func(one: Dictionary) -> String: return str(one["id"]))


func said(h: GameHost) -> String:
	return "\n".join(PackedStringArray((call_of(h)["said"] as Array).map(func(one: Dictionary) -> String: return "%s: %s" % [one["who"], one["text"]])))


func has_said(h: GameHost, key: String) -> bool:
	return said(h).contains(str(Zeb.info("letter")["ran"][key]))


func writes(h: GameHost) -> bool:
	return not (call_of(h)["slips"] as Array).is_empty()


## What somebody does who looks at the drawing: a cable that hangs loose is put in, with both boxes in the new one goes back in the bag, and what has an
## address from the old box is turned off and on. When all is as it was he gets a good paper.
func mend(h: GameHost, label: String) -> void:
	for turn: int in 4:
		if shop_works(h):
			return
		if writes(h):
			paper(h, GOOD)
			continue
		if not h._sim.is_present("h_r5"):
			tell(h, ["box", "r5", "h_box"])
		elif ZebSlips.is_old_in_use(h._sim):
			tell(h, ["take_back", "h_r5", ""])
			continue
		for thing: String in HOLES:
			if h._sim.peer_of(str(ZebCall.ends(h._sim, "letter", thing)[0])) == "":
				tell(h, ["cable", thing, HOLES[thing]])
		for thing: String in HOSTS:
			if not shop_works(h):
				tell(h, ["restart", thing, ""])
	check(shop_works(h), "%s: it can be mended: %s, %s" % [label, needs(h), said(h).right(500)])


# ---------------------------------------------------------------------------
# Whether it is there

func test_it_waits_for_its_switch() -> void:
	switch_off()
	check(not ZebDays.is_open(), "it is off")
	check(not Zeb.order().has("letter") and Zeb.all_order().has("letter"), "nobody meets it, and a save can still hold it")
	Zeb.autumn_forced = 1
	check(not Zeb.order().has("letter"), "also when he calls in the autumn")
	open_it()
	equal(Zeb.order(), Zeb.all_order().slice(0, Zeb.all_order().find("letter") + 1), "with the switch on all of them come, as far as this one")
	ZebDays.forced = 1
	Zeb.autumn_forced = 0
	check(not Zeb.order().has("letter"), "never without the one before it")
	close_it()


func test_a_save_from_the_middle_loads_with_the_switch_off() -> void:
	var h: GameHost = letter()
	paper(h, ["old_out", "new_in"])
	var save: Dictionary = JSON.parse_string(JSON.stringify(h.to_save()))
	mend(h, "in the middle")
	does(h, HangUpZebCommand.new("done"))
	var finished: Dictionary = JSON.parse_string(JSON.stringify(h.to_save()))
	switch_off()
	for one: Dictionary in [save, finished]:
		var other: GameHost = host()
		check(other.load_save(one), "it loads")
		does(other, EndDayCommand.new(other._sim.firm.day + 1))
	close_it()


func test_when_she_calls() -> void:
	var h: GameHost = letter()
	equal(GameDate.short_text(h._sim.firm.day), GameDate.short_text(GameDate.day_of(2008, 10, 22)), "the 22nd of October")
	check((net_state(h, "letter") as Array).all(func(one: Dictionary) -> bool: return bool(one["ok"])), "everything works when he comes: %s" % [net_state(h, "letter")])
	check(not shop_works(h), "and still it is not done")
	check(not said(h).contains("{"), "no word is missing: " + said(h))
	equal((call_of(h)["slips"] as Array).size(), 6, "six lines can be written")
	equal(call_of(h)["can_suggest"], [], "nothing is done on the phone before that")
	equal((call_of(h)["can_end"] as Array).map(func(one: Dictionary) -> String: return str(one["how"])), ["tomorrow"], "there is no paper to give him yet")
	check(str(h._sim.device_name("h_box")).contains("R3"), "it is the box from the summer")
	close_it()


## All Saints' Day is over when somebody has waited that long.
func test_she_does_not_ask_for_what_has_been() -> void:
	open_it()
	var h: GameHost = letter()
	var zeb: Zeb = h._sim.firm.zeb
	zeb.call["state"] = Zeb.WANTS
	for one: Array in [["2008-10-22", "lines"], ["2008-10-31", "lines"], ["2008-11-03", "late_lines"]]:
		zeb.call["told"]["asked"] = str(Zeb.day_named(one[0]))
		equal(Zeb.wants(h._sim.firm)["lines"], Zeb.info("letter")["wants"][one[1]], str(one[0]))
	close_it()


# ---------------------------------------------------------------------------
# The paper

func test_a_good_paper() -> void:
	var h: GameHost = letter()
	var before: int = h._sim.firm.clock
	paper(h, GOOD)
	check(shop_works(h), "all of it works: " + said(h))
	check(has_said(h, "try_yes") and has_said(h, "back_unused"), "he tried, and nothing had to go back")
	equal(int(h._sim.firm.zeb.call["tries"]), 1, "once")
	check(h._sim.firm.clock - before >= 30, "and it took a while: %d" % (h._sim.firm.clock - before))
	check(not writes(h), "there is nothing more to write")
	var done: Dictionary = does(h, HangUpZebCommand.new("done"))
	check(str(done["text"]).contains(str(Zeb.file()["ends"]["first"][6])), "nobody has heard those words before: " + str(done["text"]))
	equal(int(h._sim.firm.zeb.done[-1]["parts"]), int(Zeb.item(h._sim.firm, "r5")["price"]), "she pays for the box")
	equal(h._sim.firm.zeb.ring_day, -1, "nothing more is on its way")
	close_it()


## The machines keep their addresses until they ask again, and that is what the paper forgot.
func test_without_a_restart_it_goes_back() -> void:
	var h: GameHost = letter()
	var money: int = h._sim.firm.money
	paper(h, ["old_out", "new_in", "try_card", "back"])
	check(not shop_works(h) and has_said(h, "try_no") and has_said(h, "back_done") and has_said(h, "again"), "he put it back: " + said(h))
	check(not h._sim.is_present("h_r5"), "the new one is in his bag")
	equal(h._sim.firm.money, money, "and nobody has paid for it")
	equal(needs(h), ["card", "till", "back"], "the shop is as it was")
	check(writes(h), "and there can be a new paper")
	equal((call_of(h)["slips"] as Array).filter(func(one: Dictionary) -> bool: return bool(one["picked"])).size(), 4, "the last one is still on it")
	check(not has_said(h, "write"), "he says that once")
	equal(str(call_of(h)["hint"]["key"]), "asks_again", "Jocke sees why")
	paper(h, GOOD)
	check(shop_works(h), "the next one is right")
	var bye: String = str(does(h, HangUpZebCommand.new("done"))["text"])
	check(bye.contains(str(Zeb.info("letter")["all_on_it"])) and not bye.contains(str(Zeb.file()["ends"]["few"][6])), "and he says so when he goes home: " + bye)
	close_it()


## What he says about the paper when he goes home is true: something was missing on it, or nothing was.
func test_what_he_says_about_the_last_paper() -> void:
	var some: String = str(Zeb.file()["ends"]["few"][6])
	var h: GameHost = letter()
	paper(h, ["old_out", "new_in", "try_card", "back"])
	paper(h, ["old_out", "new_in", "card_on", "pcs_on"])
	check(shop_works(h), "it works, but he had to find out by luck")
	check(str(does(h, HangUpZebCommand.new("done"))["text"]).contains(some), "the last paper had no try and no way back")
	h = letter()
	paper(h, ["old_out", "new_in", "card_on", "try_card", "back"])
	tell(h, ["restart", "h_till", ""])
	tell(h, ["restart", "h_back", ""])
	check(shop_works(h), "mended on the phone")
	check(not str(does(h, HangUpZebCommand.new("done"))["text"]).contains(str(Zeb.info("letter")["all_on_it"])), "that was not all on the paper")
	for one: Array in [[GOOD, true], [["old_out", "new_in", "pcs_on", "card_on", "try_card", "back"], true], [["old_out", "new_in", "pcs_on", "try_card", "card_on", "back"], false], [["old_out", "new_in", "card_on", "pcs_on", "back", "try_card"], false], [GOOD.slice(0, 5), false]]:
		equal(ZebSlips.is_whole(letter()._sim, one[0]), one[1], str(one[0]))
	close_it()


## With the old box, with both of them and with the new one: every cable ends in its own hole, inside the house, and goes over no box and no word.
func test_the_cables_on_the_drawing() -> void:
	for ids: Array in [[], ["new_in"], ["old_out", "new_in"], GOOD]:
		var h: GameHost = letter()
		if not ids.is_empty():
			paper(h, ids)
		var layout := CallLayout.new()
		layout.words = CallSheet.words()
		layout.setup(Zeb.info("letter")["things"] as Dictionary)
		var marks: Array[PencilMark] = layout.marks(call_of(h)["drawing"])
		var house: Rect2 = (layout.rooms["shop"] as Rect2).merge(layout.rooms["cellar"])
		var seen: int = 0
		for line: Dictionary in call_of(h)["drawing"]["lines"]:
			var way: PackedVector2Array = layout.way_of(str(line["a"]), str(line["b"]))
			var what: String = "%s: %s" % [ids, CallLayout.key_of(line)]
			seen += 1
			for end: String in [str(line["a"]), str(line["b"])]:
				if str(layout.things[layout.thing_with(end)]["look"]) == "router":
					var under := Vector2((layout.holes[end] as Rect2).get_center().x, (layout.bodies[layout.thing_with(end)] as Rect2).end.y)
					check(minf(way[0].distance_to(under), way[-1].distance_to(under)) < 1.0, "%s comes up under %s" % [what, end])
			check(Array(way).all(func(at: Vector2) -> bool: return house.has_point(at)), what + " stays in the house")
			for id: String in layout.bodies:
				check(not CallLayout._is_hit(way, (layout.bodies[id] as Rect2).grow(-2.0)), "%s goes over %s" % [what, id])
			for mark: PencilMark in marks:
				for rect: Rect2 in mark.written():
					check(mark.key.begins_with("hole:") or not CallLayout._is_hit(way, rect.grow(-3.0)), "%s goes through %s" % [what, mark.key])
		check(seen >= 4, "%s: %d cables" % [ids, seen])
		if h._sim.is_present("h_r5"):
			equal(layout.things["h_r5"]["name"], "the Tallnet R5", "written as it is in his bag")
	close_it()


## One of two cables that cross goes over the other in a bow. It is one line from end to end, also when it turns right beside the crossing.
func test_a_cable_hops_over_another() -> void:
	var straight := PackedVector2Array([Vector2(100, 100), Vector2(300, 300)])
	for way: PackedVector2Array in [PackedVector2Array([Vector2(100, 290), Vector2(310, 104)]), PackedVector2Array([Vector2(200, 60), Vector2(200, 206), Vector2(150, 340)]),
			PackedVector2Array([Vector2(214, 60), Vector2(212, 200), Vector2(190, 225), Vector2(260, 400)])]:
		var layout := CallLayout.new()
		layout._ways = {"a|b": straight, "c|d": way}
		var over: int = 0
		for key: String in layout._ways:
			var its: PackedVector2Array = layout._ways[key]
			var line: PackedVector2Array = layout._with_hops(its, key)
			equal([line[0], line[-1]], [its[0], its[-1]], "it still ends where it did")
			if line == its:
				continue
			over += 1
			var off: float = 0.0
			for at: Vector2 in line:
				var near: float = INF
				for i: int in its.size() - 1:
					near = minf(near, at.distance_to(Geometry2D.get_closest_point_to_segment(at, its[i], its[i + 1])))
				off = maxf(off, near)
			check(off > 5.0 and off < CallLayout.HOP * 2.0, "the bow can be seen and is small: %.1f" % off)
			var under: PackedVector2Array = layout._ways["a|b" if key == "c|d" else "c|d"]
			var meets: int = 0
			for i: int in line.size() - 1:
				for j: int in under.size() - 1:
					meets += int(Geometry2D.segment_intersects_segment(line[i], line[i + 1], under[j], under[j + 1]) != null)
			equal(meets, 1, "it goes over the other once")
		equal(over, 1, "one of them, and not both")


func test_without_a_way_back_it_is_mended_on_the_phone() -> void:
	var h: GameHost = letter()
	paper(h, ["old_out", "new_in", "try_card"])
	check(has_said(h, "try_no") and has_said(h, "only_cash") and not writes(h), "she only takes cash: " + said(h))
	equal(needs(h), [], "nothing gets out")
	equal(str(call_of(h)["hint"]["key"]), "keeps", "an old address is what is wrong")
	var says: String = str(does(h, AskZebCommand.new("h_till", "address", ""))["text"])
	check(says.contains("192.168.1.") and says.contains("hasnt asked again"), "and he reads it out: " + says)
	for thing: String in HOSTS:
		tell(h, ["restart", thing, ""])
	check(shop_works(h), "off and on, and it works: " + said(h).right(400))
	close_it()


func test_only_the_card_machine_was_thought_of() -> void:
	var h: GameHost = letter()
	paper(h, ["old_out", "new_in", "card_on", "try_card", "back"])
	equal(needs(h), ["card"], "the computers have their old addresses")
	check(has_said(h, "try_yes") and has_said(h, "mend") and not shop_works(h), "he says what does not work: " + said(h))
	tell(h, ["address", "h_till", "itself"])
	tell(h, ["restart", "h_back", ""])
	check(shop_works(h), "either way makes it ask again: " + said(h).right(400))
	close_it()


## Both boxes in: two of them lend addresses on the same cables, and only the old one has the internet.
func test_both_boxes_at_once() -> void:
	var h: GameHost = letter()
	paper(h, ["new_in"])
	check(has_said(h, "new_in_beside") and not shop_works(h), "the old one still does the work: " + said(h))
	equal(needs(h), ["card", "till", "back"], "nobody has asked again, so nobody has noticed")
	equal(str(call_of(h)["hint"]["key"]), "both", "Jocke has")
	h = letter()
	paper(h, ["new_in", "card_on", "pcs_on"])
	equal(needs(h), [], "whoever asks gets the address of the wrong box")
	check(has_said(h, "found_out"), "and she finds out by herself: " + said(h))
	mend(h, "both of them")
	h = letter()
	paper(h, ["new_in", "old_out", "card_on", "pcs_on"])
	check(has_said(h, "old_out_after") and str(call_of(h)["hint"]["key"]) == "loose", "the other way round the cables hang loose: " + said(h))
	mend(h, "the wrong way round")
	close_it()


## Every machine hangs on the new box, and the cable from the street on nothing.
func test_only_the_cable_from_the_street_is_loose() -> void:
	var h: GameHost = letter()
	paper(h, ["old_out", "new_in"])
	h._sim.disconnect_cable(int((h._sim.dev("h_r5").ports["wan"] as NetworkSim.SimPort).cable_id))
	var hint: Dictionary = ZebSlips.hint(h._sim, {"key": "", "skip": 0, "thing": "", "box": ""})
	equal([hint["key"], hint["thing"]], ["loose", Zeb.info("letter")["things"]["h_fibre"]["name"]], "Jocke talks about that cable")
	close_it()


func test_words_for_what_was_left_out() -> void:
	for one: Array in [[["old_out", "new_in", "card_on", "pcs_on", "back"], "back_no_try"], [["old_out", "new_in", "card_on", "pcs_on"], "lucky"], [["card_on"], "unchanged"], [["back"], "back_no_try"],
			[["try_card", "back"], "back_unused"], [["old_out", "try_card", "back", "new_in"], "rest"]]:
		var h: GameHost = letter()
		paper(h, one[0])
		check(has_said(h, one[1]), "%s: %s" % one)
		mend(h, str(one[0]))
	close_it()


## Every order of up to three lines, and some of the longer ones. No paper ends where nothing can be done.
func test_no_paper_is_a_dead_end() -> void:
	var orders: Array = []
	var long_ones: Array = []
	_orders([], orders, long_ones)
	check(orders.size() == 156 and long_ones.size() == 1800, "that many: %d and %d" % [orders.size(), long_ones.size()])
	if OS.has_environment("LETTER_ALL"):
		orders += long_ones
	else:
		@warning_ignore("integer_division")
		var step: int = long_ones.size() / LONG_ONES
		for at: int in LONG_ONES:
			orders.append(long_ones[at * step + at % step])
	for at: int in orders.size():
		var ids: Array = orders[at]
		var h: GameHost = letter()
		paper(h, ids)
		check(not said(h).contains("{"), "%s: no word is missing" % [ids])
		check(shop_works(h) or writes(h) or not (call_of(h)["can_suggest"] as Array).is_empty(), "%s: there is something to do" % [ids])
		if writes(h):
			equal(needs(h), ["card", "till", "back"], "%s: a new paper is only for a shop that works" % [ids])
		if at % 4 == 0:
			var other: GameHost = again(h)
			equal([needs(other), call_of(other)["slips"], call_of(other)["drawing"]], [needs(h), call_of(h)["slips"], call_of(h)["drawing"]], "%s: a save is the same" % [ids])
			h = other
		mend(h, str(ids))
		does(h, HangUpZebCommand.new("done"))
	close_it()


func _orders(so_far: Array, short_ones: Array, long_ones: Array) -> void:
	for id: String in GOOD:
		if so_far.has(id):
			continue
		var now: Array = so_far + [id]
		(short_ones if now.size() <= 3 else long_ones).append(now)
		_orders(now, short_ones, long_ones)


## A night in between: everything is turned off in the evening, and asks again in the morning.
func test_nobody_answers_until_the_next_day() -> void:
	var h: GameHost = letter()
	does(h, WriteSlipsCommand.new(["old_out", "new_in"]))
	does(h, HangUpZebCommand.new("take"))
	check(call_of(h).is_empty() and bool(z(h)["rings"]), "he calls the same day")
	check(not (z(h)["drawings"] as Dictionary).has("letter"), "and before that nobody knows how it went")
	does(h, EndDayCommand.new(h._sim.firm.day + 1))
	until(h, func() -> bool: return bool(z(h)["rings"]))
	does(h, AnswerZebCommand.new())
	check(shop_works(h) and has_said(h, "overnight"), "in the morning it works, and he says why: " + said(h))
	close_it()


func test_too_late_for_the_cellar() -> void:
	var h: GameHost = letter()
	h._sim.firm.clock = GameDate.minutes_of(str(Zeb.value("rings_until"))) - 5
	does(h, WriteSlipsCommand.new(["old_out", "new_in"]))
	var reply: Dictionary = does(h, HangUpZebCommand.new("take"))
	check(not bool(reply["today"]) and not str(reply["text"]).contains("{"), "another day: " + str(reply["text"]))
	until(h, func() -> bool: return bool(z(h)["rings"]))
	does(h, AnswerZebCommand.new())
	check(not shop_works(h) and not has_said(h, "overnight"), "he did it when he came back, so no night has been between: " + said(h))
	mend(h, "the day after")
	close_it()


## She has typed in an address herself since the summer. The new box has other numbers, and a restart changes nothing.
func test_an_address_that_was_typed_in() -> void:
	var h: GameHost = letter()
	h._sim.set_pc_address("h_till", Ip.parse("192.168.1.50"), Ip.parse("255.255.255.0"), Ip.parse("192.168.1.1"), Ip.parse("198.51.100.53"))
	paper(h, GOOD)
	equal(needs(h), ["card", "back"], "that one stays outside")
	equal(str(call_of(h)["hint"]["key"]), "typed", "Jocke sees which")
	tell(h, ["restart", "h_till", ""])
	check(not shop_works(h), "off and on does not help")
	tell(h, ["address", "h_till", "itself"])
	check(shop_works(h), "it has to ask by itself: " + said(h).right(300))
	close_it()


func test_what_is_refused() -> void:
	var h: GameHost = letter()
	refused(h.submit(HangUpZebCommand.new("take")), "NOT_DONE", "there is no paper", "how")
	refused(h.submit(WriteSlipsCommand.new([])), "BAD_VALUE", "nothing on it", "slips")
	for bad: Array in [["everything"], ["old_out", "old_out"], [1], [{"op": "take_out"}]]:
		check(not bool(h.submit(WriteSlipsCommand.new(bad))["ok"]), "%s is no paper" % [bad])
	check(not h._sim.firm.zeb.call["told"].has(ZebSlips.CHOSEN), "and none of it is kept")
	refused(h.submit(HangUpZebCommand.new("done")), "NOT_DONE", "she has no new box", "how")
	paper(h, ["old_out", "new_in"])
	refused(h.submit(WriteSlipsCommand.new(GOOD)), "NO_CALL", "it is mended on the phone now")
	close_it()


## What is clicked on the paper, and what he gets.
func test_the_paper_on_the_desk() -> void:
	var pad := SlipPad.new()
	pad.words = CallSheet.words()["slips"]
	var got: Array = []
	pad.changed.connect(func(slips: Array) -> void: got.append(slips))
	var h: GameHost = letter()
	pad.show_slips(call_of(h)["slips"], true)
	equal([pad.ids(), pad.rows.size()], [[], 6], "it is empty, with six to choose from")
	for id: String in ["old_out", "try_card", "pcs_on", "back"]:
		pad._click(id)
	equal(pad.ids(), ["old_out", "try_card", "pcs_on", "back"], "in the order they were written")
	equal(pad._as_read().map(func(one: Dictionary) -> String: return str(one["slip"]["id"])), ["old_out", "try_card", "back", "pcs_on"], "what is done when it fails stands under the try")
	pad._click("try_card")
	equal([pad.ids(), got.size(), (got[-1] as Array).size()], [["old_out", "pcs_on", "back"], 5, 6], "one is rubbed out again")
	equal(pad.rows.map(func(row: CallRow) -> String: return str(row.get_meta("slip"))).slice(3), ["new_in", "card_on", "try_card"], "and is back where it was")
	for id: String in ["new_in", "card_on", "try_card"]:
		pad._click(id)
	check(pad.rows.all(func(row: CallRow) -> bool: return row.position.y + row.size.y <= pad.size.y - 8.0 and row.position.x + row.size.x <= pad.size.x + 1.0), "all of it has room")
	pad.show_slips(got[-1], false)
	pad._click("back")
	check(pad.ids().size() == 6, "one that is only read stays as it is")
	pad.free()
	var sheet := CallSheet.new()
	sheet.pace = 100.0
	sheet.show_call(call_of(h), Zeb.file()["you"], Zeb.info("letter"), ["hi"], true)
	check(sheet.slips.visible and sheet.note.is_slips, "it lies on the drawing")
	var given: Array = []
	sheet.gave_paper.connect(func(ids: Array) -> void: given.append(ids))
	check(not sheet.pad.rows.any(func(row: CallRow) -> bool: return row.text == str(Zeb.info("letter")["take"])), "with nothing on it there is no row to give it with")
	for id: String in GOOD:
		sheet.slips._click(id)
	check(sheet.pad.rows.any(func(row: CallRow) -> bool: return row.text == str(Zeb.info("letter")["take"])), "now he can be given it")
	sheet._clicked_at = -100000
	sheet._on_ended("take")
	equal(given, [GOOD], "and gets these lines")
	var how: Dictionary = CallSheet.words()["how"]
	sheet.last_words(call_of(h)["drawing"], "", ["ok"])
	equal(Array(sheet.note.lines()), how["goes_down"], "the note says to put the phone down")
	check(not sheet.slips.visible, "and he has the paper")
	sheet.show_call(call_of(h), Zeb.file()["you"], Zeb.info("letter"), ["hi"], true)
	equal(Array(sheet.note.lines()), how["slips"], "in the next call it is about the lines again")
	for id: String in GOOD:
		sheet.slips._click(id)
	for turn: int in 2:
		sheet._on_pulled("h_till/eth0", "h_box/lan3")  # the first only makes him come to the point
	check(sheet.scrap.visible and not sheet.scrap.lies_on([CallSheet.SLIPS]), "a cable is not pulled now, and that is said beside the paper")
	paper(h, ["old_out", "new_in"])
	sheet.show_call(call_of(h), Zeb.file()["you"], Zeb.info("letter"), ["hi"], true)
	check(not sheet.slips.visible and not sheet.note.is_slips, "it is gone when he needs to be told on the phone")
	sheet.free()
	close_it()


## While he tells how it went, the paper he had with him is only read. When he has told it, it can be changed.
func test_the_paper_he_had_with_him() -> void:
	var h: GameHost = letter()
	does(h, AskZebCommand.new("customer", "need", ""))
	paper(h, ["old_out", "new_in", "try_card", "back"])
	var how: Dictionary = CallSheet.words()["how"]
	var take: String = str(Zeb.info("letter")["take"])
	var sheet := CallSheet.new()
	sheet.show_call(call_of(h), Zeb.file()["you"], Zeb.info("letter"), ["its zeb", "it said no contact"], true)
	equal([sheet.slips.visible, sheet.slips.rows.size()], [true, 4], "only what was on it")
	equal(Array(sheet.note.lines()), how["tells"], "the note says what it is")
	check(not sheet.pad.rows.any(func(row: CallRow) -> bool: return row.text == take), "he cannot be given it yet")
	var needs_shown: Array = sheet.pad._entries.filter(func(one: Dictionary) -> bool: return str(one["kind"]) == "need")
	check(needs_shown.size() == 3 and needs_shown.all(func(one: Dictionary) -> bool: return bool(one["open"])), "nothing is ticked off while she has the old box")
	while sheet.strip.has_more():
		sheet.strip.go_further()
	equal(sheet.slips.rows.size(), 6, "now all six lines are there")
	equal(Array(sheet.note.lines()), how["slips"], "and the note says what to do with them")
	check(sheet.pad.rows.any(func(row: CallRow) -> bool: return row.text == take), "and he can have it")
	paper(h, GOOD)
	sheet.show_call(call_of(h), Zeb.file()["you"], Zeb.info("letter"), ["its zeb"], true)
	needs_shown = sheet.pad._entries.filter(func(one: Dictionary) -> bool: return str(one["kind"]) == "need")
	check(needs_shown.size() == 3 and needs_shown.all(func(one: Dictionary) -> bool: return not bool(one["open"]) and bool(one["ok"])), "they are ticked off when the new box does it")
	sheet.free()
	close_it()


# ---------------------------------------------------------------------------
# His days

func test_the_days_he_has() -> void:
	open_it()
	var its: Firm = letter()._sim.firm
	for day: int in range(27, 32):
		equal(ZebDays.arrives(its, GameDate.day_of(2008, 10, day)), GameDate.minutes_of("09:45"), "%d October is in the autumn holiday" % day)
	for date: Array in [[2008, 10, 24], [2008, 11, 3], [2008, 12, 8], [2008, 12, 10]]:
		equal(ZebDays.arrives(its, GameDate.day_of(date[0], date[1], date[2])), GameDate.minutes_of("14:30"), "%s after school" % [date])
	for date: Array in [[2008, 12, 9], [2008, 11, 1], [2008, 11, 2]]:
		equal(ZebDays.arrives(its, GameDate.day_of(date[0], date[1], date[2])), -1, "%s not at all" % [date])
	equal([ZebDays.week_of(GameDate.day_of(2008, 10, 27)), ZebDays.week_of(GameDate.day_of(2008, 12, 29)), ZebDays.week_of(GameDate.day_of(2009, 1, 5))], [44, 1, 2], "the weeks of a Swedish calendar")
	its.zeb.ring_day = -1
	equal(ZebDays.free_day(its, GameDate.day_of(2008, 12, 9)), GameDate.day_of(2008, 12, 10), "the day after the exam")
	equal(ZebDays.free_day(its, GameDate.day_of(2008, 11, 4)), GameDate.day_of(2008, 11, 4), "the same day when he can")
	its.zeb.ring_day = GameDate.day_of(2008, 11, 4)
	equal(ZebDays.free_day(its, GameDate.day_of(2008, 11, 4)), GameDate.day_of(2008, 11, 5), "not when he is at a customer's")
	close_it()


func test_a_paper_a_month_for_his_server() -> void:
	var h: GameHost = letter()
	var zeb: Zeb = h._sim.firm.zeb
	zeb.ring_day = -1
	var from: int = GameDate.day_of(2008, 11, 3)
	zeb.papers = [{"id": "x", "day": from, "halves": 2}]
	zeb.deal = "both"
	equal(ZebDays.next_day(h._sim, from, []), from + 1, "by the hour he comes the next day")
	equal(ZebDays.next_day(h._sim, from, [from + 1]), from + 2, "and not twice in one")
	zeb.deal = "free"
	equal(ZebDays.next_day(h._sim, from, []), GameDate.day_of(2008, 12, 1), "for his server not before the next month")
	close_it()


func test_what_he_is_paid_for() -> void:
	var h: GameHost = letter()
	var zeb: Zeb = h._sim.firm.zeb
	for deal: Array in [["both", 3], ["pay", 3], ["free", 0]]:
		zeb.deal = deal[0]
		zeb.worked = 0
		var owed: int = zeb.owed.size()
		ZebDays.note_paper(h._sim, "x", 61)
		equal([zeb.worked, zeb.papers[-1]["halves"], zeb.owed.size()], [deal[1], 3, owed], "%s: an hour and a minute is three halves" % deal[0])
	zeb.deal = "both"
	zeb.worked = 0
	ZebDays.note_hours(h._sim.firm, -4)
	equal(zeb.worked, 0, "nothing is taken from him")
	close_it()


func test_fewer_jobs_when_he_has_exams() -> void:
	open_it()
	var december: int = GameDate.day_of(2008, 12, 25)
	for deal: String in ["both", "pay", "free"]:
		check(Zeb.own_hours(deal, december) < Zeb.own_hours(deal, GameDate.day_of(2008, 11, 25)), deal + ": fewer in December")
		equal(Zeb.own_hours(deal, GameDate.day_of(2009, 1, 25)), Zeb.own_hours(deal), deal + ": and as usual in January")
	var book: Dictionary = Zeb.file()["book"]
	check(str(book["own_exams"]).begins_with(str(book["own"]).get_slice("{", 0)), "it counts as his work on the page of the month")
	var h: GameHost = letter()
	paper(h, GOOD)
	does(h, HangUpZebCommand.new("done"))
	until(h, func() -> bool: return h._sim.firm.day > december)
	var lines: Array = (firm(h)["book"] as Array).map(func(line: Dictionary) -> String: return str(line["text"]))
	check(lines.any(func(line: String) -> bool: return line.contains("exams") and line.contains("December")), "the book says why: %s" % [lines.slice(-12)])
	check(not lines.any(func(line: String) -> bool: return line.contains("exams") and line.contains("November")), "only that month")
	switch_off()
	equal(Zeb.own_hours("both", december), Zeb.own_hours("both"), "nothing of it with the switch off")
	close_it()


## What he says has room on both shapes of screen, on as many pages as it takes.
func test_his_words_have_room() -> void:
	var texts: Array = (Zeb.info("letter")["ran"] as Dictionary).values() + Zeb.info("letter")["intro"] + Zeb.info("letter")["works"] + Zeb.info("letter")["thanks"]
	for room: Vector2 in [Vector2(1920, 1080), Vector2(2580, 1080), Vector2(1920, 1200)]:
		var strip := CallStrip.new()
		strip.fit((CallSheet.places_for(room)["strip"] as Rect2).size)
		for text: String in texts:
			var line: String = text.format({"r5": 695})
			var pages: Array[Array] = strip._in_pages([line])
			equal(" ".join(PackedStringArray(pages.map(func(page: Array) -> String: return " ".join(PackedStringArray(page))))), line, "%s: no word is lost" % room)
		strip.free()


## The box stays in his bag until he is in the cellar. It says so beside it, and whoever takes hold of it is told what to do instead.
func test_the_box_in_his_bag_is_for_the_paper() -> void:
	var h: GameHost = letter()
	for room: Vector2 in [Vector2(1920, 1080), Vector2(2580, 1080)]:
		var places: Dictionary = CallSheet.places_for(room)
		var pad := CallPad.new()
		pad.words = CallSheet.words()["pad"]
		pad.fit((places["pad"] as Rect2).size)
		pad.show_call(call_of(h))
		var bag: Array = pad._entries.filter(func(one: Dictionary) -> bool: return str(one["kind"]) == "bag")
		equal(bag.map(func(one: Dictionary) -> Array: return [str(one["item"]), one["says"]]), [["r5", CallSheet.words()["pad"]["by_himself"]]], "%s: it is said beside the box" % room)
		var left: float = float(bag[0]["room"]) - CallPad.bag_box_end(5, bool(bag[0]["compact"])) - 10.0
		for line: String in bag[0]["says"]:
			var letters: int = CallPad.beside_letters(bag[0]["says"], left)
			check(Pen.width_of(line, letters) <= left, "%s: '%s' has room" % [room, line])
		pad.free()
		for line: String in CallSheet.words()["how"]["slips"]:
			check(Pen.width_of(line, 27) <= (places["note"] as Rect2).size.x - 20.0, "%s: '%s' has room on the yellow note" % [room, line])
	var sheet := CallSheet.new()
	sheet.pace = 100.0
	sheet.show_call(call_of(h), Zeb.file()["you"], Zeb.info("letter"), ["hi"], true)
	for turn: int in 2:
		sheet._on_bag_taken("r5")  # the first only makes him come to the point
	check(sheet.scrap.visible and sheet.scrap._head.contains("Tallnet R5") and sheet.scrap._head.contains("the paper to the right"), "he is not silent about it: " + sheet.scrap._head)
	check(not sheet.scrap.lies_on([CallSheet.SLIPS]), "and it does not lie on the paper")
	sheet.free()
	close_it()
