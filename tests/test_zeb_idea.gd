extends "res://tests/case_zeb.gd"
## The bowling hall in October: Zeb has drawn something himself. What his drawing lets the guests do is worked out by the network, and every way
## that keeps them out counts.

static var _october: Dictionary = {}

## Two more ways to leave the hall in the summer, both with every hole in the old box in use, no camera, and a switch that is not needed: by the
## kiosk, and at the shoe counter.
const LEFT: Array = [
	[["box", "s8", "b_kiosk"], ["take_out", "b_cam", ""], ["cable", "b_box/lan4", "b_wall/s2"], ["cable", "b_card", "b_wall/k2"]],
	[["box", "s8", "b_desk"], ["take_out", "b_cam", ""], ["cable", "b_box/lan4", "b_wall/s2"], ["cable", "b_card", "b_wall/k2"]],
]


## He is on the phone with his drawing. `way` is how the hall was left in the summer: those in WAYS, and then those in LEFT.
func idea(way: int = 0) -> GameHost:
	if not _october.has(way):
		var made: GameHost = written()
		Zeb.autumn_forced = 1
		does(made, SettleZebCommand.new("both"))
		for id: String in Zeb.summer():
			until(made, func() -> bool: return bool(z(made)["rings"]))
			does(made, AnswerZebCommand.new())
			solve(made, (WAYS[id] + LEFT)[way] if id == "bowling" else WAYS[id][0])
			does(made, HangUpZebCommand.new("done"))
		until(made, func() -> bool: return bool(z(made)["rings"]))
		_october[way] = JSON.parse_string(JSON.stringify(made.to_save()))
	var h: GameHost = written()
	Zeb.autumn_forced = 1
	check(h.load_save(_october[way] as Dictionary), "the evening of his idea loads")
	does(h, AnswerZebCommand.new())
	return h


func reaches(h: GameHost) -> Array:
	return (h._sim.how_site("league")["reaches"] as Array).filter(func(one: Dictionary) -> bool: return bool(one["arrives"])).map(func(one: Dictionary) -> String: return str(one["to"]))


func said(h: GameHost) -> String:
	return "\n".join(PackedStringArray((call_of(h)["said"] as Array).map(func(one: Dictionary) -> String: return "%s: %s" % [one["who"], one["text"]])))


## One click must not be all of it: that the two should change places is only offered to somebody who has seen why.
func test_the_questions_come_first() -> void:
	var h: GameHost = idea()
	var turns: Callable = func() -> bool: return (call_of(h)["can_suggest"] as Array).any(func(one: Dictionary) -> bool: return str(one["kind"]) == "turn")
	check(not bool(turns.call()), "not before anybody has asked")
	var hints: Array = []
	for one: Array in [[], ["customer", "private", ""], ["l_phone", "reach", "l_desk"]]:
		if not one.is_empty():
			does(h, AskZebCommand.new(one[0], one[1], one[2]))
		hints.append(call_of(h)["hint"]["skip"])
	equal(hints, [0, 1, 2], "Jocke goes on from what has been asked")
	check(bool(turns.call()), "now it is offered")
	tell(h, ["turn", "l_air", "l_box"])
	equal(str(call_of(h)["hint"]["key"]), "holds", "and Jocke says that it holds")


func test_it_is_the_hall_as_it_was_left() -> void:
	for way: int in 2:
		var h: GameHost = idea(way)
		equal(GameDate.short_text(h._sim.firm.day), GameDate.short_text(GameDate.day_of(2008, 10, 8)), "it is the 8th of October")
		check(h._sim.is_present("l_s8"), "the switch from the summer is there, or he needs one for his box")
		check((h._sim.how_site("league")["needs"] as Array).all(func(one: Dictionary) -> bool: return bool(one["ok"])), "everything would work with his drawing %d: %s" % [way, h._sim.how_site("league")["needs"]])
		equal(reaches(h), ["l_desk", "l_kiosk", "l_lanes", "l_card"], "and the league gets at everything")
		check((h._sim.how_site("bowling")["needs"] as Array).all(func(one: Dictionary) -> bool: return bool(one["ok"])), "the drawing from the summer is as it was")
		equal((call_of(h)["drawing"]["lines"] as Array).filter(func(line: Dictionary) -> bool: return bool(line.get("idea", false))).size(), 1 if way == 1 else 3, "his own lines")
		var again: GameHost = host()
		check(again.load_save(JSON.parse_string(JSON.stringify(h.to_save()))), "and it is in a save")
		equal(reaches(again), reaches(h), "with the same ways in")


## Nobody has been in touch with us about it, so nobody has to be sent, and there is no mail to answer.
func test_he_calls_first() -> void:
	var h: GameHost = idea()
	check(Zeb.calls_first("league") and not Zeb.summer().any(func(id: String) -> bool: return Zeb.calls_first(id)), "only this one is his own")
	var call: Dictionary = h._sim.firm.zeb.call
	equal([z(h)["wants"], Zeb.read_key("league"), h._sim.firm.zeb.can_reply("league"), (call["told"] as Dictionary).has("asked")], [{}, "", false, false], "no customer waits")
	equal((z(h)["mails"] as Array).map(func(one: Dictionary) -> String: return str(one["id"])), ["driving"], "and the mails are those from the summer")
	refused(h.submit(ReplyMailCommand.new("customer_league", "come")), "NO_MAIL", "there is none", "mail_id")
	refused(h.submit(SendZebCommand.new()), "NOBODY_WAITS", "he is there already")
	var waits: Dictionary = call.duplicate(true)
	waits["state"] = Zeb.WANTS
	waits["told"]["asked"] = "1"
	check(ZebCall.is_usable(call) and not ZebCall.is_usable(waits), "and no save says that a customer waits")


## The switch from the summer is where it was left, and one that does nothing is used before he buys another.
func test_the_switch_from_the_summer() -> void:
	for one: Array in [[1, "spare", "kiosk", 1], [2, "moved", "desk", 4], [3, "there", "desk", 1]]:
		var h: GameHost = idea(one[0])
		var call: Dictionary = h._sim.firm.zeb.call
		equal([call["told"]["drew"], call["told"]["stands:l_s8"]], [one[1], one[2]], "%s: where it is" % one[1])
		equal((call["bought"] as Array).map(func(box: Dictionary) -> String: return str(box["item"])), ["w4"], "%s: only his own box is new" % one[1])
		equal((call_of(h)["drawing"]["lines"] as Array).filter(func(line: Dictionary) -> bool: return bool(line.get("idea", false))).size(), one[3], "%s: his own lines" % one[1])
		check((h._sim.how_site("league")["needs"] as Array).all(func(need: Dictionary) -> bool: return bool(need["ok"])), "%s: everything would work: %s" % [one[1], h._sim.how_site("league")["needs"]])
		check(not said(h).contains("{"), "%s: no word is missing" % one[1])


## The day of it: not before it is October, and for somebody who comes once a month not sooner than that. The summer's last one stays the last.
func test_when_he_calls() -> void:
	Zeb.autumn_forced = 1
	var one := Zeb.new()
	one.stage = Zeb.WORKS
	var last: int = GameDate.day_of(2008, 9, 22)
	for id: String in Zeb.summer():
		one.done.append({"id": id, "day": last})
	for deal: Array in [["both", GameDate.day_of(2008, 10, 8)], ["pay", GameDate.day_of(2008, 10, 8)], ["free", GameDate.day_of(2008, 10, 20)]]:
		one.deal = deal[0]
		equal(GameDate.short_text(one.next_ring(last)), GameDate.short_text(deal[1]), str(deal[0]))
	check(not one.is_last_to_come(), "it is not the summer's last")
	one.done.pop_back()
	check(one.is_last_to_come(), "the two customers are, also with the autumn open")
	Zeb.autumn_forced = -1


func test_a_plain_yes_is_built_and_noticed() -> void:
	var h: GameHost = idea()
	equal(ZebCall.warning(h._sim), "", "nobody says anything")
	send(h)
	check(not bool(call_of(h)["works"]), "it is not done")
	check(said(h).contains("team grus"), "somebody in the league has opened the booking list")
	tell(h, ["turn", "l_air", "l_box"])
	check(bool(call_of(h)["works"]), "and it is mended by turning them round")
	equal(reaches(h), [], "nothing gets in")
	does(h, HangUpZebCommand.new("done"))
	equal(h._sim.firm.zeb.done.size(), 6, "the sixth is done")
	until(h, func() -> bool: return h._sim.firm.day >= GameDate.day_of(2008, 10, 25))
	check(JSON.stringify((firm(h)["months"] as Array)[-1]).contains("Tallnet W4"), "and the box is on the month's page by its name")


const RIGHT: Array = [
	[["turn", "l_air", "l_box"]],
	[["turn", "l_box", "l_air"]],
	# The switch he put between joins what is plugged into it, so the wireless has to be alone in its hole.
	[["box", "r8", "l_box"], ["cable", "l_lanes", "l_s8"], ["cable", "l_air/wan", "l_r8/lan2"], ["own_net", "l_r8/lan2", ""]],
	[["box", "r5", "desk"], ["take_out", "l_box/wan", ""], ["cable", "l_fibre", "l_r5/wan"], ["cable", "l_r5/lan1", "l_box/wan"], ["cable", "l_air/wan", "l_r5/lan2"]],
	[["cable", "l_fibre", "l_air/wan"], ["cable", "l_air/lan1", "l_box/wan"]],
]


func test_every_way_that_keeps_them_out_counts() -> void:
	for state: int in 2:
		for way: Array in RIGHT:
			var h: GameHost = idea(state)
			does(h, AskZebCommand.new("l_phone", "reach", "l_desk"))
			for one: Array in way:
				if state == 1 and way[0][1] == "r8" and one[0] != "box":
					# The switch stands in the kiosk since the summer, and the wireless has a hole to itself already.
					if one[0] == "cable":
						continue
					one = ["own_net", h._sim.peer_of("l_air/wan"), ""]
				tell(h, one)
			equal(reaches(h), [], "%d %s: nothing gets in" % [state, way])
			equal(ZebCall.warning(h._sim), "", "%d %s: and nothing stops" % [state, way])
			send(h)
			check(bool(call_of(h)["works"]), "%d %s: it is done when it is built: %s" % [state, way, said(h).right(300)])


## What he answers when he is asked about his own drawing.
func test_he_follows_it_with_his_finger() -> void:
	var h: GameHost = idea()
	for one: Array in [["l_air", "who", ""], ["l_air", "costs", ""], ["l_phone", "reach", "l_desk"], ["l_phone", "reach", "l_kiosk"], ["l_phone", "reach", "internet"], ["l_desk", "reach", "l_phone"]]:
		var says: String = str(does(h, AskZebCommand.new(one[0], one[1], one[2]))["text"])
		check(one[1] != "reach" or says.begins_with("yes") == (one[0] != "l_desk"), "%s: %s" % [one, says])
	tell(h, ["turn", "l_air", "l_box"])
	for one: Array in [["l_phone", "reach", "l_desk"], ["l_desk", "reach", "l_phone"], ["l_desk", "reach", "internet"]]:
		var says: String = str(does(h, AskZebCommand.new(one[0], one[1], one[2]))["text"])
		check(says.begins_with("yes") == (one[0] == "l_desk"), "turned round, %s: %s" % [one, says])
		check(one[0] == "l_desk" or says.contains("INTERNET"), "and he says what stops it: " + says)
	h = idea()
	for one: Array in WAYS["league"][1]:
		tell(h, one)
	var apart: String = str(does(h, AskZebCommand.new("l_phone", "reach", "l_desk"))["text"])
	check(apart.contains("a network each"), "with one box: " + apart)
	ask_all(h)
	check(not said(h).contains("{"), "no word is missing")


## Every step and answer that Jocke's words can lead to gives him something to say, and it is about what is there.
func test_jocke_sees_what_is_missing() -> void:
	var h: GameHost = idea()
	does(h, AskZebCommand.new("l_phone", "reach", "l_desk"))
	tell(h, ["box", "r8", "l_box"])
	tell(h, ["own_net", "l_r8/lan2", ""])
	if not reaches(h).is_empty():
		equal(str(call_of(h)["hint"]["key"]), "shared", "the hole has a network of its own, and the wireless still hangs together with something")
	h = idea()
	tell(h, ["take_out", "l_box/wan", ""])
	equal(str(call_of(h)["hint"]["key"]), "stops", "no internet for anybody")


func sheet_for(h: GameHost) -> CallSheet:
	var sheet := CallSheet.new()
	sheet.set_anchors_preset(Control.PRESET_TOP_LEFT)
	sheet.size = Vector2(1920, 1080)
	sheet.show_call(call_of(h), Zeb.file()["you"], Zeb.info("league"), [], false)
	return sheet


## What stands on the slip when this is clicked.
func slip_at(sheet: CallSheet, spot: String) -> String:
	sheet._drop_everything()
	sheet._on_clicked(spot)
	return " ".join(PackedStringArray(sheet.scrap.rows.map(func(row: CallRow) -> String: return row.text)))


## Somebody who wants a VLAN for the wireless finds it where they look: at the wireless, at the old box and in his bag. What is offered there works.
func test_a_vlan_is_found_at_the_wireless() -> void:
	for state: int in 2:
		var h: GameHost = idea(state)
		var sheet: CallSheet = sheet_for(h)
		for spot: String in ["l_air", "l_box"]:
			check(slip_at(sheet, spot).contains("VLAN"), "%d, %s: which box can do it: %s" % [state, spot, slip_at(sheet, spot)])
		check(not slip_at(sheet, "l_desk").contains("VLAN"), "%d: and not at the shoe counter" % state)
		var first: Dictionary = sheet._apart_choices("l_air")[0]["suggests"]
		equal(first, {"kind": "box", "from": "r8", "to": "l_box"}, "%d: the R8 instead of the old box" % state)
		sheet.free()
		tell(h, [first["kind"], first["from"], first["to"]])
		sheet = sheet_for(h)
		if state == 0:
			equal(sheet._apart_choices("l_air"), [], "it hangs in a switch, so there is no hole to give it")
			var holes: Array = (sheet.paper.layout.things["l_r8"]["ends"] as Array).filter(func(end: Dictionary) -> bool: return not str(end["id"]).ends_with("/wan"))
			check(sheet._shares_a_hole("l_air").contains("they're all in use"), "with none free it says to make room first: " + sheet._shares_a_hole("l_air"))
			holes[0]["to"] = ""
			check(sheet._shares_a_hole("l_air").contains("For a VLAN, move it"), "and with a free hole that is said: " + sheet._shares_a_hole("l_air"))
			sheet.free()
			tell(h, ["cable", "l_lanes", "l_s8"])
			tell(h, ["cable", "l_air/wan", "l_r8/lan2"])
			sheet = sheet_for(h)
		equal(sheet._shares_a_hole("l_air"), "", "%d: it has a hole to itself" % state)
		check(slip_at(sheet, "l_air").contains("(VLAN)"), "%d: at the wireless itself: %s" % [state, slip_at(sheet, "l_air")])
		check(slip_at(sheet, h._sim.peer_of("l_air/wan")).contains("(VLAN)"), "%d: and at the hole" % state)
		var second: Dictionary = sheet._apart_choices("l_air")[0]["suggests"]
		sheet.free()
		tell(h, [second["kind"], second["from"], second["to"]])
		equal(reaches(h), [], "%d: nothing gets in" % state)
		sheet = sheet_for(h)
		equal(sheet._apart_choices("l_air").map(func(one: Dictionary) -> String: return str(one["suggests"]["kind"])), ["one_net"], "%d: and it can be taken back there" % state)
		sheet.free()


## What is written beside the R8 in his bag has room, on both shapes of screen.
func test_his_bag_says_which_box_can_do_it() -> void:
	var h: GameHost = idea()
	for room: Vector2 in [Vector2(1920, 1080), Vector2(2580, 1080)]:
		var pad := CallPad.new()
		pad.words = CallSheet.words()["pad"]
		pad.fit((CallSheet.places_for(room)["pad"] as Rect2).size)
		pad.show_call(call_of(h))
		var bag: Array = pad._entries.filter(func(one: Dictionary) -> bool: return str(one["kind"]) == "bag" and not (one["says"] as Array).is_empty())
		equal(bag.map(func(one: Dictionary) -> String: return str(one["item"])), ["r8"], "%s: only that one" % room)
		var left: float = float(bag[0]["room"]) - CallPad.bag_box_end(5, bool(bag[0]["compact"])) - 10.0
		var letters: int = CallPad.beside_letters(bag[0]["says"], left)
		for line: String in bag[0]["says"]:
			check(Pen.width_of(line, letters) <= left, "%s: '%s' takes %d of %d" % [room, line, Pen.width_of(line, letters), left])
		check(" ".join(PackedStringArray(bag[0]["says"])).contains("VLAN"), "in a word that people know")
		pad.free()


## A game in which all five were done before there was a sixth. The last one, so that nothing after it finds the switch on.
func test_a_game_from_before() -> void:
	var made: GameHost = written()
	Zeb.autumn_forced = 0
	does(made, SettleZebCommand.new("both"))
	for id: String in Zeb.summer():
		until(made, func() -> bool: return bool(z(made)["rings"]))
		does(made, AnswerZebCommand.new())
		solve(made, WAYS[id][0])
		does(made, HangUpZebCommand.new("done"))
	equal([made._sim.firm.zeb.ring_day, made._sim.firm.zeb.done.size()], [-1, 5], "with the switch off he does not call again")
	check(not Zeb.waiting(made._sim.firm).any(func(one: Dictionary) -> bool: return str(one["text"]) == str(Zeb.file()["calendar"]["rings"])), "and nothing is on its way")
	var save: Dictionary = JSON.parse_string(JSON.stringify(made.to_save()))
	check(not JSON.stringify(save).contains("league"), "nothing of October is in it")
	Zeb.autumn_forced = 1
	var h: GameHost = host()
	check(h.load_save(save), "it loads with the switch on")
	until(h, func() -> bool: return bool(z(h)["rings"]))
	equal(GameDate.short_text(h._sim.firm.day), GameDate.short_text(GameDate.day_of(2008, 10, 8)), "and he calls on the 8th of October")
	Zeb.autumn_forced = -1
