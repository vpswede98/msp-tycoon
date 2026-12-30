extends "res://tests/case_sawmill.gd"
## The first evening with Rolf, from the door in Storgatan until he has been told what will be done. Jocke leads on to
## the sawmill and round in it, nothing is offered before it has been looked into, and nobody is sent home before that.

const OFFERS: PackedStringArray = ["half", "fibre", "copper"]
const HOMEWARDS: PackedStringArray = ["home_mill", "home_mill_order", "home_mill_parts", "quiet_mill", "waits_elsewhere", "quiet_office"]


func _offers(h: GameHost) -> Array:
	return SiteTalk.says(h.get_state(), "rolf").filter(func(line: String) -> bool: return OFFERS.has(line))


func _line(h: GameHost, key: String) -> String:
	return SiteLines.step(h.get_state(), Firm._read_json("res://data/isp.json"), Guide.step(h.get_state()), key)


## Ping over the yard until the cable stops one.
func _ping_over(h: GameHost) -> void:
	for turn: int in 2:
		if str(ping(h, "m_saw", "192.168.0.10")["code"]) != "OK":
			return
		does(h, LineTurnCommand.new())
	check(false, "the cable never stopped a ping")


func test_from_the_office_to_the_sawmill() -> void:
	var h: GameHost = in_the_door()
	does(h, GoCommand.new("office"))
	does(h, TalkCommand.new("rolf"))
	does(h, TalkCommand.new("rolf", "look"))
	check(not Guide.step(h.get_state()) in HOMEWARDS, "the evening is not over: " + Guide.step(h.get_state()))
	equal(Guide.targets(h.get_state()), {"kind": "map", "place": "mill"}, "straight there")
	for key: String in ["say", "ask", "task", "where"]:
		check(_line(h, key).contains("sawmill"), key + " says where: " + _line(h, key))
		check(not _line(h, key).contains("nothing more"), key + " does not say that it is over")
	does(h, GoCommand.new("mill"))
	step(h, "mill_first")


func test_nothing_is_offered_before_it_is_looked_into() -> void:
	var h: GameHost = shown_round()
	for line: String in OFFERS:
		refused(h.submit(TalkCommand.new("rolf", line)), "UNKNOWN_LINE", line, "line")
	for line: String in SiteTalk.says(h.get_state(), "rolf"):
		does(h, TalkCommand.new("rolf", line))
		check(PlaceTalk.lines(h.get_state(), "rolf", "say/" + line).size() > 0, line + " is answered")
		step(h, "look_saw", "asking changes nothing")
	equal(SiteTalk.says(h.get_state(), "rolf"), [], "each question once")
	check(SiteTalk.topic(h.get_state(), "rolf") != "", "and he still has something to say")
	see_it_go(h)
	does(h, LookCommand.new("mark_office"))
	equal(_offers(h), [], "one number says nothing")
	var other: GameHost = reloaded(h)
	does(other, LookCommand.new("mark_saw"))
	equal(_offers(other), Array(OFFERS), "both numbers are read")
	_ping_over(h)
	equal(_offers(h), [], "the cable stopped a ping, and nobody knows how long it is")
	step(h, "look_cable", "and Jocke still wants the other number")


## Looking, pinging and offering in every order, with one of the three offers in turn.
func test_every_order_of_the_first_evening() -> void:
	var base: Dictionary = shown_round().to_save()
	var acts: Array = ["m_saw", "mark_office", "mark_saw", "ping", "offer"]
	var story: RefCounted = (load("res://tests/test_mill_done.gd") as GDScript).new()
	var played: int = 0
	for order: Array in story.call("_orders_of", acts):
		var offer: String = OFFERS[played % OFFERS.size()]
		played += 1
		var h: GameHost = host()
		check(h.load_save(base.duplicate(true)), "loads")
		var done: Array = []
		for act: String in order + ["offer"]:
			match act:
				"ping":
					_ping_over(h)
				"offer":
					if _offers(h).has(offer):
						does(h, TalkCommand.new("rolf", offer))
				_:
					does(h, LookCommand.new(act))
			done.append(act)
			var now: String = Guide.step(h.get_state())
			var marks: int = int(done.has("mark_office")) + int(done.has("mark_saw"))
			# He asks something back about both of the good ways, and that comes first.
			var expected: String = "mill_answer" if (mill(h)["asked"] as Array).has(offer) and offer != "copper" else "look_saw" if not (done.has("ping") or (done.has("m_saw") and marks == 2)) else "look_cable" if marks < 2 \
					else "mill_choose" if not (mill(h)["asked"] as Array).has(offer) else "home_mill_order"
			equal(now, expected, "%s after %s" % [offer, done])
			if not (mill(h)["asked"] as Array).has(offer):
				equal(_offers(h).is_empty(), marks < 2, "offers after %s" % [done])
		check((mill(h)["asked"] as Array).has(offer), "it could be said in the end")
	equal(played, 120, "orders")


## All three are offered to him, in every order. What was said last is what the next step is about.
func test_everything_is_offered() -> void:
	var base: Dictionary = shown_round().to_save()
	var story: RefCounted = (load("res://tests/test_mill_done.gd") as GDScript).new()
	for order: Array in story.call("_orders_of", Array(OFFERS)):
		var h: GameHost = host()
		check(h.load_save(base.duplicate(true)), "loads")
		for what: String in ["m_saw", "mark_office", "mark_saw"]:
			does(h, LookCommand.new(what))
		for offer: String in order:
			if offer != order[0] and SiteTalk.says(h.get_state(), "rolf").has("other_way"):
				equal(_offers(h), [], "he has said yes, so nothing else is offered before the player has thought again")
				does(h, TalkCommand.new("rolf", "other_way"))
			does(h, TalkCommand.new("rolf", offer))
			if offer != "copper":
				does(h, TalkCommand.new("rolf", {"half": "worse_box", "fibre": "gain_length"}[offer]))
		# The last one is what he has agreed to.
		step(h, "mill_box" if order[-1] == "half" else "home_mill_order", str(order))


## The player bought something without looking, and comes back before it has been delivered.
func test_a_parcel_on_its_way_is_no_reason_to_go_home() -> void:
	var h: GameHost = shown_round()
	does(h, GoCommand.new("garage"))
	does(h, OrderItemCommand.new("drum", "mill"))
	does(h, GoCommand.new("mill"))
	step(h, "look_saw")
	see_it_go(h)
	step(h, "look_cable")
	does(h, LookCommand.new("mark_office"))
	does(h, LookCommand.new("mark_saw"))
	step(h, "home_mill_parts", "now there is nothing left to look at")


func test_what_he_says_when_going_home_is_next() -> void:
	var h: GameHost = shown_round()
	for what: String in ["m_saw", "mark_office", "mark_saw"]:
		does(h, LookCommand.new(what))
	does(h, TalkCommand.new("rolf", "copper"))
	step(h, "home_mill_order")
	for key: String in ["say", "ask"]:
		check(_line(h, key).contains("drum of cable") and _line(h, key).contains("sawmill") and _line(h, key).contains("again"), "what for, and back again: " + _line(h, key))


## A game from before, in which Rolf was offered a new cable at once.
func test_an_offer_made_too_early_in_an_older_save() -> void:
	var saved: Dictionary = shown_round().to_save()
	(saved["firm"]["mill"]["asked"] as Array).append("copper")
	var h: GameHost = host()
	check(h.load_save(JSON.parse_string(JSON.stringify(saved)) as Dictionary), "it loads")
	equal((mill(h)["asked"] as Array).has("copper"), false, "forgotten")
	step(h, "look_saw")
	does(h, GoCommand.new("garage"))
	step(h, "go_mill_again", "and nobody asks for the drum")
	does(h, GoCommand.new("mill"))
	for what: String in ["m_saw", "mark_office", "mark_saw"]:
		does(h, LookCommand.new(what))
	step(h, "mill_choose")
	equal(_offers(h), Array(OFFERS), "all three can be said")
	# With the drum on its way the word stands.
	saved["firm"]["mill"]["asked"].erase("copper")
	var other: GameHost = host()
	check(other.load_save(JSON.parse_string(JSON.stringify(saved)) as Dictionary), "it loads")
	does(other, GoCommand.new("garage"))
	does(other, OrderItemCommand.new("drum", "mill"))
	other._sim.firm.mill.asked.append("copper")
	check((firm(reloaded(other))["mill"]["asked"] as Array).has("copper"), "it has been ordered")
