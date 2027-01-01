extends "res://tests/case_auction.gd"
## Every line of the auction, as it is said at every stage of it: nothing left to fill in, every number the one in data/auction.json, and nobody
## says "ring". AUCTION_LINES=<file> writes all of them there, each in the place it is said, for whoever reads them.

const FILES: PackedStringArray = ["auction_words", "auction_talk"]

var _lines: PackedStringArray = PackedStringArray()


func _clean(text: String, label: String) -> void:
	check(text.strip_edges() != "", label + ": says nothing")
	check(not text.contains("{") and not text.contains("}"), "%s: something is not filled in: %s" % [label, text])
	check(not text.contains("!") and not text.contains("  "), "%s: is not clean: %s" % [label, text])
	_note(label, text)


## Each line once, where it is said first.
func _note(label: String, text: String) -> void:
	if not Array(_lines).any(func(line: String) -> bool: return line.ends_with("  " + text)):
		_lines.append("%-34s  %s" % [label, text])


func _isp() -> Dictionary:
	return OutWork.read_file("res://data/isp.json")


## What Jocke wants, at every stage and for every step.
func _steps_of(h: GameHost, label: String) -> String:
	var state: Dictionary = h.get_state()
	var step: String = Guide.step(state)
	check(GuideAuction.owns(step), "%s: the step is %s" % [label, step])
	for key: String in ["say", "ask", "task", "where"]:
		_clean(SiteLines.step(state, _isp(), step, key), "%s %s" % [step, key])
	for asked: int in 3:
		_clean(SiteLines.hint(state, _isp(), step, asked), "%s hint %d" % [step, asked + 1])
	check(SiteLines.note(state, _isp(), step).is_empty(), step + ": there is nothing to type in, so no note")
	check(str(GuideSites.targets(state, step)["kind"]) != "", step + ": says where")
	return step


func _talk_to_all(h: GameHost, label: String) -> void:
	var state: Dictionary = h.get_state()
	for who: String in SiteTalk.present(state):
		var talk: Dictionary = AuctionTalk.at(PackedStringArray([who]))
		_clean(str(talk["name"]), "%s %s name" % [label, who])
		var topic: String = SiteTalk.topic(state, who)
		if topic != "":
			for line: String in talk[topic]:
				_clean(AuctionTalk.fill(line, state), "%s %s/%s" % [label, who, topic])
		for id: String in SiteTalk.says(state, who):
			var one: Dictionary = AuctionTalk.at(PackedStringArray([who, "say", id]))
			_clean(AuctionTalk.fill(str(one["you"]), state), "%s %s YOU" % [label, who])
			_clean(AuctionTalk.fill(str(one["answer"]), state), "%s %s ANSWER" % [label, who])


func test_every_line_at_every_stage() -> void:
	var steps: PackedStringArray = PackedStringArray()
	for stage: String in STAGES:
		if stage == "going":
			var on_the_way: GameHost = at("going")
			while int(firm(on_the_way)["day"]) < int(auction(on_the_way)["day"]):
				does(on_the_way, EndDayCommand.new())
			steps.append(_steps_of(on_the_way, stage))
			continue
		var h: GameHost = at(stage)
		if stage == "over":
			# With the second-hand switch on the counter he speaks of that instead: tests/test_console_days.gd.
			equal(Guide.step(h.get_state()), "console_plug", "the switch comes first")
			h = yard_without_switch()
			to_over(h)
		steps.append(_steps_of(h, stage))
		if stage != "told" and stage != "over":
			_talk_to_all(h, stage)
	var looking: GameHost = at("looking")
	for spot: String in Auction.spots():
		_clean(str(does(looking, LookAtLotCommand.new(spot))["text"]), spot)
	steps.append(_steps_of(looking, "looked"))
	_talk_to_all(looking, "looked")
	does(looking, TalkCommand.new("harbour", "power"))
	does(looking, TalkCommand.new("po", ""))
	_talk_to_all(looking, "told")
	for lot: String in Auction.lot_ids():
		does(looking, SetLimitCommand.new(lot, 100))
	steps.append(_steps_of(looking, "written"))
	var yard: GameHost = yard_without_switch()
	steps.append(_steps_of(yard, "yard"))
	_talk_to_all(yard, "yard")
	does(yard, BuyFromJacketCommand.new(false))
	does(yard, CarryLotCommand.new("25"))
	steps.append(_steps_of(yard, "carried"))
	_talk_to_all(yard, "carried")
	for step: String in GuideAuction.STEPS:
		check(steps.has(step), step + " never comes")
	var out: String = OS.get_environment("AUCTION_LINES")
	if out != "":
		_the_rest()
		var file: FileAccess = FileAccess.open(out, FileAccess.WRITE)
		file.store_string("\n".join(_lines) + "\n")


## What is written on paper and what she calls out.
func _the_rest() -> void:
	var words: Dictionary = Auction.words()
	for part: String in ["calendar", "catalogue", "lots", "answer", "home", "bill", "book", "selling"]:
		_all_in(part, words[part])
	for id: String in ["yes", "no"]:
		_note("jacket " + id, str(AuctionTalk.at(PackedStringArray(["jacket", "say", id]))["answer"]))
	_note("clerk paid", str(AuctionTalk.at(PackedStringArray(["clerk", "paid"]))[0]))
	_note("jocke yard_empty", str(AuctionTalk.at(PackedStringArray(["jocke", "yard_empty"]))[0]))
	for lot: String in ["21", "23", "25"]:
		_note("jacket offer " + lot, str(AuctionTalk.at(PackedStringArray(["jacket", "offer_" + lot]))[0]))
	var cards: Dictionary = OutWork.read_file(OutWork.CARDS_PATH)["days"]
	for key: String in ["auction_told", "auction_morning", "office_k24"]:
		_note("day card " + key, str(cards[key]))
	_note("on the map", str(OutWork.read_file("res://data/map.json")["words"]["auction"]))
	_note("on the way there", str(OutWork.read_file(OutWork.CARDS_PATH)["drive"]["auction"]))
	var errors: Dictionary = OutWork.read_file("res://data/command_errors.json")
	for key: String in errors:
		if key.begins_with("AUCTION_"):
			_note(key, str(errors[key]))
	_note("shop k24", str(OutWork.read_file("res://data/shop.json")["words"]["items"]["k24"]))


func _all_in(label: String, part: Variant) -> void:
	if part is Dictionary:
		for key: String in part:
			_all_in(label + " " + key, part[key])
	elif part is Array:
		for one: Variant in part:
			_all_in(label, one)
	else:
		_note(label, str(part))


## The eight who only came to look or to wait have a name and one thing to say before it, and those who are still there one afterwards.
func test_the_crowd_has_something_to_say() -> void:
	for number: int in range(1, AuctionPlay.CROWD + 1):
		var one: Dictionary = AuctionTalk.at(PackedStringArray(["crowd", str(number)]))
		_clean(str(one["name"]), "crowd %d" % number)
		_clean(str(one["before"]), "crowd %d before" % number)
		equal(one.has("after"), AuctionPlay.STAY.has(number), "crowd %d is there afterwards" % number)
		if one.has("after"):
			_clean(str(one["after"]), "crowd %d after" % number)
		check(PlaceMix.voice_of(AuctionPlay.OF_THE_CROWD + str(number)) != "", "crowd %d has a voice" % number)


## Ann-Christine tells how it went for her, and that is what happened.
func test_how_it_went_for_ann_christine() -> void:
	var state: Dictionary = at("paying").get_state().duplicate(true)
	var its: Dictionary = state["firm"]["auction"]
	var sold: Dictionary = its["sold"]
	for way: Array in [["harbour", "harbour", "after_both"], ["harbour", "you", "after_dishes"], ["you", "harbour", "after_lost"], ["jacket", "you", "after_lost"]]:
		sold[Auction.DISHES] = {"to": way[0], "kr": 900}
		sold[Auction.POWER_BOXES] = {"to": way[1], "kr": 100}
		for stage: String in [Auction.PAYING, Auction.YARD]:
			its["state"] = stage
			equal(SiteTalk.topic(state, "harbour"), way[2], "%s got the antennas and %s the boxes, %s" % [way[0], way[1], stage])
		_clean(AuctionTalk.fill(str((AuctionTalk.at(PackedStringArray(["harbour", way[2]])) as Array)[0]), state), "harbour " + str(way[2]))


func test_what_she_calls_out() -> void:
	for pair: Array in [[50, "fifty"], [300, "three hundred"], [350, "three hundred and fifty"], [1000, "one thousand"], [1100, "eleven hundred"], [1250, "twelve hundred and fifty"], [2300, "two thousand three hundred"], [12000, "twelve thousand"]]:
		equal(AuctionTalk.spoken(int(pair[0])), pair[1], str(pair[0]))
	for lot: String in Auction.lot_ids():
		_clean(AuctionTalk.calls(lot), "calls " + lot)
		var start: String = AuctionTalk.spoken(int(Auction.lot_info(lot)["start"]))
		check(AuctionTalk.calls(lot).ends_with(" " + start + "?"), "%s asks for the price in the data, %s: %s" % [lot, start, AuctionTalk.calls(lot)])
	for who: String in ["you", "jacket", "harbour"]:
		for at_index: int in 4:
			_clean(AuctionTalk.calls_bid(who, 450, at_index), "bid " + who)
	for who: String in ["you", "jacket", "harbour", "nobody"]:
		_clean(AuctionTalk.calls_sold(who, 450), "sold " + who)


## The numbers that stand in words are those of the data.
func test_the_numbers_are_the_datas() -> void:
	var words: Dictionary = Auction.words()
	var ids: Array[String] = Auction.lot_ids()
	var page: Dictionary = Auction.catalogue_page("Saturday")
	check(str(page["when"]).contains("lots %s to %s at eleven" % [ids[0], ids[-1]]) and not str(page["when"]).contains("{") and str(Auction.value("begins")) == "11:00", "when it begins")
	check((page["before"] as Array).size() == int(ids[0]) - 1, "the lots before ours, one for each number")
	for line: String in [str(OutWork.read_file(OutWork.CARDS_PATH)["days"]["auction_morning"]), str(words["answer"]["said_yes"])]:
		check(line.contains("at eleven"), "ours are sold at eleven")
	check(str(words["answer"]["said_yes"]).contains("from ten") and str(Auction.value("opens")) == "10:00", "and can be looked at from ten")
	var state: Dictionary = at("looking").get_state()
	check(AuctionTalk.fill(str(AuctionTalk.at(PackedStringArray(["harbour", "say", "what"]))["answer"]), state).contains(SchoolWork.kr(int(Auction.lot_info("22")["stops"]["harbour"]))), "her board's highest price")
	for lot: String in ids:
		var info: Dictionary = Auction.lot_info(lot)
		for spot: String in info["looks"]:
			check((words["found"] as Dictionary).has(lot + "/" + spot), "%s/%s has a line" % [lot, spot])
	for one: Dictionary in Auction.value("in_the_yard"):
		check(AuctionTalk.at(PackedStringArray(["jacket", "offer_" + str(one["lot"])])) != null, "he says something about lot %s" % one["lot"])


## P-O makes no excuses: six lines and no more.
func test_po_says_little() -> void:
	var talk: Dictionary = AuctionTalk.at(PackedStringArray(["po"]))
	equal((talk["first"] as Array).size() + (talk["coffee"] as Array).size() + (talk["say"] as Array).size(), 6, "his lines")
	var h: GameHost = at("looking")
	equal(SiteTalk.topic(h.get_state(), "po"), "first", "who he is")
	does(h, TalkCommand.new("po", ""))
	equal(SiteTalk.topic(h.get_state(), "po"), "coffee", "whoever says nothing hears of the coffee machine")
	does(h, TalkCommand.new("po", ""))
	equal(SiteTalk.topic(h.get_state(), "po"), "", "and then he looks out of the window")
	check(not SiteTalk.says(h.get_state(), "po").has("switch"), "nobody asks about a tape nobody has seen")
	does(h, LookAtLotCommand.new("21/top"))
	does(h, TalkCommand.new("po", "switch"))
	equal(auction(h)["password_text"], str(Auction.value("password")), "the password is on the catalogue")
	var later: GameHost = at("paying")
	equal(SiteTalk.topic(later.get_state(), "po"), "after", "afterwards he says why he stays")
	does(later, TalkCommand.new("po", ""))
	equal(SiteTalk.topic(later.get_state(), "po"), "", "once")


## On the phone from another room he is "I", and on the card he is Jocke.
func test_jocke_does_not_speak_of_himself_by_name() -> void:
	var said: Dictionary = OutWork.read_file("res://data/site_steps.json")["waits_said"]
	for id: String in said:
		check(not str(said[id]).contains("Jocke"), id + ": " + str(said[id]))
	for waits: Dictionary in [OutWork.read_file("res://data/site_steps.json")["waits"], GuideCare.file()["waits"], GuideCareC2.file()["waits"], GuideCareC3.file()["waits"]]:
		for id: String in waits:
			equal(str(waits[id]).contains("Jocke"), said.has(id), id + " has words of his own")
	var words: Dictionary = OutWork.read_file("res://data/site_steps.json")["steps"]["waits_elsewhere"]
	for key: String in words:
		equal(str(words[key]).contains("{waits_said}"), key != "where" and key != "task", key)


func test_nobody_says_ring() -> void:
	var ring: RegEx = RegEx.create_from_string("(?i)\\b(ring|rings|ringing|rang|rung)\\b")
	for file: String in FILES:
		var text: String = FileAccess.get_file_as_string("res://data/%s.json" % file)
		check(ring.search(text) == null, "%s says ring" % file)
