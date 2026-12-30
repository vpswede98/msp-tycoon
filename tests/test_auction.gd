extends "res://tests/case_auction.gd"
## The auction in Gävle: what the commands accept and refuse, who stops where, what it costs, what comes home, and that a save can be made at any
## moment of it. When it comes is in test_auction_days.gd.
##
## AUCTION_DUMP=<folder> writes the auction's part of the state at every stage to a file there.


func test_from_the_catalogue_to_home() -> void:
	for stage: String in STAGES:
		var h: GameHost = at(stage)
		var out: String = OS.get_environment("AUCTION_DUMP")
		if out != "":
			var file: FileAccess = FileAccess.open(out.path_join(stage + ".json"), FileAccess.WRITE)
			file.store_string(JSON.stringify({"day": firm(h)["day"], "clock": firm(h)["clock"], "money": firm(h)["money"], "place": h.get_state()["place"], "step": Guide.step(h.get_state()), "auction": auction(h)}, "\t", false) + "\n")
	var home: GameHost = at("over")
	equal(auction(home)["owns"], ["21", "23", "25"], "what came home")
	check(Auction.owns(home.get_state(), "25"), "the coffee machine is ours")
	check(not Auction.owns(home.get_state(), "22"), "the dishes are not")
	equal(home.get_state()["place"]["at"], "office", "home is our office when there is something to carry in")
	check(not (home.get_state()["place"]["known"] as Array).has("auction"), "and Gävle is off the map")
	check(int(firm(home)["clock"]) >= home._sim.firm.evening(), "it is evening")


func test_nothing_of_it_when_it_is_off() -> void:
	opened()
	Care.forced = 0
	Auction.forced = 0
	var h: GameHost = host()
	check(h.load_save(SaveFile.migrate(old_save())), "the old save loads")
	go(h, "garage")
	for _day: int in 60:
		does(h, EndDayCommand.new())
		check(not firm(h).has("auction"), "nothing on %s" % firm(h)["date"]["text"])
	check(not (h.to_save()["firm"] as Dictionary).has("auction"), "nor in the save")
	check(not (h.get_state()["devices"] as Dictionary).has(Auction.K24), "nor is there a switch for it")
	refused(h.submit(AnswerAuctionCommand.new(true)), "AUCTION_NOT_ASKED", "nobody has asked")


func test_no_is_an_answer() -> void:
	var h: GameHost = at("told")
	var day: int = int(auction(h)["day"])
	equal(Guide.step(h.get_state()), "auction_told", "he stands there with it")
	does(h, AnswerAuctionCommand.new(false))
	equal(auction(h)["state"], "no", "turned down")
	check(not GuideAuction.owns(Guide.step(h.get_state())), "and he says no more of it")
	refused(h.submit(AnswerAuctionCommand.new(true)), "AUCTION_NOT_ASKED", "it has been answered")
	refused(h.submit(GoToAuctionCommand.new()), "UNKNOWN_PLACE", "nobody goes there")
	while int(firm(h)["day"]) < day + 14:
		does(h, EndDayCommand.new(int(firm(h)["day"]) + 1))
		equal(auction(h)["state"], "no", "and it never comes again")


## Whoever never answers, and whoever says yes and stays at home, has said no.
func test_not_going() -> void:
	for answers: bool in [false, true]:
		var h: GameHost = at("told")
		var day: int = int(auction(h)["day"])
		if answers:
			to_going(h)
		while int(firm(h)["day"]) <= day:
			does(h, EndDayCommand.new(int(firm(h)["day"]) + 1))
		equal(auction(h)["state"], "no", "the day has passed")
		check(not (h.get_state()["place"]["known"] as Array).has("auction"), "it is off the map")


func test_the_way_there() -> void:
	var h: GameHost = at("going")
	refused(h.submit(GoToAuctionCommand.new()), "AUCTION_NOT_TODAY", "not today")
	refused(h.submit(GoCommand.new("auction")), "UNKNOWN_PLACE", "nor by the map", "place")
	while int(firm(h)["day"]) < int(auction(h)["day"]):
		does(h, EndDayCommand.new())
	equal([h.get_state()["place"]["at"], int(firm(h)["clock"]), GameDate.weekday_of(int(firm(h)["day"]))], ["garage", 600, 5], "a Saturday morning at home, at ten")
	check((h.get_state()["place"]["known"] as Array).has("auction"), "Gävle is on the map")
	equal(Guide.step(h.get_state()), "auction_go", "and that is what the day is about")
	does(h, GoToAuctionCommand.new())
	equal([h.get_state()["place"]["at"], int(firm(h)["clock"])], ["auction", 625], "25 minutes later")
	refused(h.submit(EndDayCommand.new()), "AUCTION_NOT_HOME", "the day does not end there")
	refused(h.submit(GoCommand.new("garage")), "AUCTION_NOT_HOME", "nor does the map lead home from there")
	refused(h.submit(BidCommand.new("21", 300)), "AUCTION_LOOKING", "she has not begun")
	refused(h.submit(PayAuctionCommand.new()), "AUCTION_LOOKING", "nothing to pay")
	refused(h.submit(CarryLotCommand.new("21")), "AUCTION_LOOKING", "nothing to carry")


## The day begins at home when the evening before ended in our office too.
func test_from_the_office() -> void:
	var h: GameHost = at("going")
	go(h, "office")
	while int(firm(h)["day"]) < int(auction(h)["day"]):
		does(h, EndDayCommand.new())
	equal(h.get_state()["place"]["at"], "garage", "at home")


func test_looking() -> void:
	var h: GameHost = at("looking")
	refused(h.submit(LookAtLotCommand.new("21/inside")), "AUCTION_NOTHING_THERE", "no such place", "spot")
	equal(does(h, LookAtLotCommand.new("23/box"))["first"], true, "the first time")
	var before: String = str(does(h, LookAtLotCommand.new("23/box"))["text"])
	equal(does(h, LookAtLotCommand.new("23/box"))["first"], false, "and not the second")
	check(not SiteTalk.says(h.get_state(), "harbour").has("power"), "nothing to tell her yet")
	does(h, LookAtLotCommand.new("22/cables"))
	check(bool(auction(h)["knows_boxes"]), "now it is known what two of the chargers are")
	check(str(does(h, LookAtLotCommand.new("23/box"))["text"]) != before, "and the line about the box says it")
	check(SiteTalk.says(h.get_state(), "harbour").has("power"), "and she can be told")
	equal(auction(h)["lots"][2]["found"].size(), 1, "written once")


func test_the_note() -> void:
	var h: GameHost = at("looking")
	equal(auction(h)["lots"][0]["limit"], -1, "nothing written")
	does(h, SetLimitCommand.new("21", 800))
	equal([auction(h)["lots"][0]["limit"], auction(h)["lots"][0]["with_fee"]], [800, 0], "nobody has read about the fee")
	does(h, LookAtLotCommand.new(Auction.FEE_LINE))
	equal(auction(h)["lots"][0]["with_fee"], 960, "with the fee, once it has been read")
	does(h, SetLimitCommand.new("21", 0))
	equal(auction(h)["lots"][0]["limit"], 0, "a line through it")
	does(h, SetLimitCommand.new("21", -1))
	check(not (auction(h)["limits"] as Dictionary).has("21"), "rubbed out")
	refused(h.submit(SetLimitCommand.new("21", 100000)), "AUCTION_BAD_PRICE", "too much", "kr")
	refused(h.submit(SetLimitCommand.new("26", 100)), "AUCTION_NO_LOT", "no such lot", "lot")
	does(h, StartSellingCommand.new())
	refused(h.submit(SetLimitCommand.new("21", 100)), "AUCTION_IS_UP", "it is being sold", "lot")
	does(h, SetLimitCommand.new("22", 100))
	let_go(h, "21")
	refused(h.submit(SetLimitCommand.new("21", 100)), "AUCTION_SOLD", "it is sold", "lot")


## Where nobody but the others wants it, it ends with whoever has the highest stop, one step over the next one's.
func test_the_others_stop_where_the_data_says() -> void:
	var h: GameHost = at("selling")
	var got: Array = []
	for lot: String in Auction.lot_ids():
		var gone: Dictionary = let_go(h, lot)
		got.append([gone["to"], gone["kr"]])
	equal(got, [["jacket", 300], ["harbour", 350], ["jacket", 50], ["jacket", 300], ["jacket", 200]], "who got what")
	equal(auction(h)["state"], "yard", "with nothing bought nobody comes to the table")
	equal(auction(h)["offer"], {"lot": "21", "kr": 950}, "he would sell the switch")


## When only the seconds are over, whoever raises a hand then keeps the lot open, and the player can go over it. The coffee machine: the harbour stands
## at 150, and the man in the blue jacket goes to 200 with the hammer in the air.
func test_the_seconds_are_not_a_no() -> void:
	var h: GameHost = at("selling")
	for lot: String in ["21", "22", "23", "24"]:
		let_go(h, lot)
	var opened: Dictionary = does(h, PassLotCommand.new("25", true))
	equal(opened["sold"], {}, "one of them begins")
	equal(auction(h)["bid"]["by"], "harbour", "and the harbour stands highest")
	var last: Dictionary = does(h, PassLotCommand.new("25", true))
	equal(last["replies"], [{"by": "jacket", "kr": 200}], "the jacket goes over it")
	equal([last["sold"], auction(h)["lot"]], [{}, "25"], "and it is not sold yet")
	does(h, BidCommand.new("25", 250))
	equal(does(h, PassLotCommand.new("25", true))["sold"], {"lot": "25", "to": "you", "kr": 250}, "so the player can answer")
	h = at("selling")
	for lot: String in ["21", "22", "23", "24"]:
		let_go(h, lot)
	does(h, PassLotCommand.new("25", true))
	equal(does(h, PassLotCommand.new("25"))["sold"], {"lot": "25", "to": "jacket", "kr": 200}, "whoever lets it go hears how it ends at once")
	var sent: NetCommand = NetCommand.from_dict(PassLotCommand.new("25", true).to_dict())
	check(sent is PassLotCommand and (sent as PassLotCommand).still_in, "and it comes over whole")


func test_what_it_costs_to_win() -> void:
	var h: GameHost = at("selling")
	h._sim.firm.money = 100000
	var paid: Array = []
	for lot: String in Auction.lot_ids():
		var info: Dictionary = Auction.lot_info(lot)
		var most: int = maxi(int(info["stops"]["jacket"]), int(info["stops"]["harbour"]))
		var kr: int = win(h, lot)
		check(kr > most - Auction.step_over(most) and kr <= most + Auction.step_over(most), "lot %s goes for %d when the others stop at %d" % [lot, kr, most])
		paid.append(kr)
	var its: Dictionary = auction(h)["bill"]
	var sum: int = paid.reduce(func(all: int, one: int) -> int: return all + one, 0)
	equal([its["price"], its["fee"], its["sum"]], [sum, sum / 5, sum + sum / 5], "the bill, with a fifth on top")
	does(h, PayAuctionCommand.new())
	equal(h._sim.firm.money, 100000 - sum - sum / 5, "and that is what was paid")
	equal(auction(h)["offer"], {}, "the jacket has nothing of ours to sell")
	refused(h.submit(PayAuctionCommand.new()), "AUCTION_YARD", "once")


## Whoever tells the harbour's woman where the boxes lie has her against them for lot 23.
func test_telling_her_costs() -> void:
	var prices: Array = []
	for tells: bool in [false, true]:
		var h: GameHost = at("looking")
		for spot: String in ["22/cables", "23/box"]:
			does(h, LookAtLotCommand.new(spot))
		if tells:
			does(h, TalkCommand.new("harbour", "power"))
			equal(auction(h)["told_harbour"], true, "she knows")
		does(h, TalkCommand.new("auctioneer", "ready"))
		equal(auction(h)["state"], "selling", "she has begun")
		let_go(h, "21")
		let_go(h, "22")
		prices.append(win(h, "23"))
	check(int(prices[1]) > int(prices[0]) and int(prices[1]) > 250 - 50, "it costs more: %s" % str(prices))


func test_the_bids_that_are_refused() -> void:
	var h: GameHost = at("selling")
	refused(h.submit(BidCommand.new("22", 300)), "AUCTION_OTHER_LOT", "not that one yet", "lot")
	refused(h.submit(BidCommand.new("21", 350)), "AUCTION_NEXT", "not that price", "kr")
	refused(h.submit(PassLotCommand.new("22")), "AUCTION_OTHER_LOT", "nor let go", "lot")
	refused(h.submit(LeaveAuctionCommand.new()), "AUCTION_SELLING", "nobody leaves in the middle")
	refused(h.submit(LookAtLotCommand.new("99/x")), "AUCTION_NOTHING_THERE", "nothing there", "spot")
	win(h, "21")
	equal(auction(h)["lot"], "22", "the next one is up")
	equal(auction(h)["bid"], {"by": "", "kr": 0, "next": 300}, "and nobody has answered")
	win_until_ours(h, "22")
	refused(h.submit(BidCommand.new("22", int(auction(h)["bid"]["next"]))), "AUCTION_YOURS", "it is theirs already", "lot")


func win_until_ours(h: GameHost, lot: String) -> void:
	while str(auction(h)["bid"]["by"]) != "you":
		does(h, BidCommand.new(lot, int(auction(h)["bid"]["next"])))


func test_no_more_than_there_is() -> void:
	var h: GameHost = at("selling")
	h._sim.firm.money = 300
	refused(h.submit(BidCommand.new("21", 300)), "AUCTION_NO_MONEY", "300 kr is 360 with the fee", "kr")
	h._sim.firm.money = 360
	equal(auction(h)["left"], 300, "the most there is money for")
	does(h, BidCommand.new("21", 300))
	equal(str(auction(h)["bid"]["by"]), "jacket", "he goes on")
	refused(h.submit(BidCommand.new("21", 400)), "AUCTION_NO_MONEY", "and the player cannot", "kr")
	h._sim.firm.money = 1100
	win(h, "21")
	refused(h.submit(BidCommand.new("22", 300)), "AUCTION_NO_MONEY_LEFT", "what has been bought counts", "kr")
	for lot: String in ["22", "23", "24", "25"]:
		let_go(h, lot)
	does(h, PayAuctionCommand.new())
	check(h._sim.firm.money >= 0 and h._sim.firm.loan == 0, "nobody lends anything there: %d" % h._sim.firm.money)


func test_over_the_note() -> void:
	var h: GameHost = at("looking")
	does(h, SetLimitCommand.new("21", 500))
	does(h, StartSellingCommand.new())
	var seen: Array = []
	while str(auction(h)["bid"]["by"]) != "you":
		var kr: int = int(auction(h)["bid"]["next"])
		if bool(does(h, BidCommand.new("21", kr))["past_note"]):
			seen.append(kr)
	equal(seen.size(), 1, "it is said once")
	check(int(seen[0]) > 500, "when it is over the note")
	equal(auction(h)["past"], ["21"], "and the note is struck through")


func test_the_yard() -> void:
	var h: GameHost = yard_without_switch()
	var money: int = h._sim.firm.money
	equal(auction(h)["offer"], {"lot": "21", "kr": 950}, "he has the switch")
	refused(h.submit(LeaveAuctionCommand.new()), "AUCTION_CARRY_FIRST", "something is still inside")
	refused(h.submit(CarryLotCommand.new("21")), "AUCTION_NOT_YOURS", "that is his", "lot")
	h._sim.firm.money = 900
	refused(h.submit(BuyFromJacketCommand.new(true)), "AUCTION_YARD_MONEY", "there is not enough", "yes")
	h._sim.firm.money = money
	does(h, TalkCommand.new("jacket", "yes"))
	equal(h._sim.firm.money, money - 950, "no fee in the yard")
	refused(h.submit(BuyFromJacketCommand.new(true)), "AUCTION_NO_OFFER", "once")
	equal(auction(h)["to_carry"], ["21", "25"], "both are to be carried")
	does(h, CarryLotCommand.new("25"))
	refused(h.submit(CarryLotCommand.new("25")), "AUCTION_CARRIED", "it is in the car", "lot")
	does(h, CarryLotCommand.new("21"))
	does(h, LeaveAuctionCommand.new())
	equal(auction(h)["owns"], ["21", "25"], "both came home")


func test_home_without_anything() -> void:
	for begins: bool in [false, true]:
		var h: GameHost = at("looking")
		if begins:
			does(h, StartSellingCommand.new())
			bids(h, [])
			does(h, BuyFromJacketCommand.new(false))
		var money: int = h._sim.firm.money
		does(h, LeaveAuctionCommand.new())
		equal([auction(h)["state"], auction(h)["owns"], h.get_state()["place"]["at"]], ["over", [], "garage"], "home with nothing")
		equal(h._sim.firm.money, money, "and it cost nothing")
		does(h, EndDayCommand.new())


## The game drives to where home is before the host has said so. Both have to mean the same place.
func test_where_home_is() -> void:
	for rented: bool in [true, false]:
		for wanted: Array in [["25"], []] as Array[Array]:
			var h: GameHost = at("selling")
			bids(h, wanted)
			if not wanted.is_empty():
				to_yard(h)
			if not (auction(h)["offer"] as Dictionary).is_empty():
				does(h, BuyFromJacketCommand.new(false))
			for lot: String in auction(h)["to_carry"]:
				does(h, CarryLotCommand.new(lot))
			if not rented:
				h._sim.firm.office.state = "none"
				h._sim.firm.rented.erase(OutWork.OFFICE)
			var home: String = Auction.home_of(h.get_state())
			equal(home, "office" if rented and not wanted.is_empty() else "garage", "home, rented %s, bought %s" % [rented, wanted])
			does(h, LeaveAuctionCommand.new())
			equal(str(h.get_state()["place"]["at"]), home, "and that is where they come")


func test_every_moment_can_be_saved() -> void:
	for stage: String in STAGES:
		var h: GameHost = at(stage)
		var again: GameHost = reloaded(h)
		same(again.get_state()["firm"]["auction"], auction(h), stage)
	var h: GameHost = at("selling")
	does(h, BidCommand.new("21", 300))
	same(reloaded(h).get_state()["firm"]["auction"], auction(h), "in the middle of a lot")


func test_spoiled_saves_are_refused() -> void:
	var good: Dictionary = at("selling").to_save()
	var spoils: Array[Callable] = [
		func(a: Dictionary) -> void: a["state"] = "sleeping",
		func(a: Dictionary) -> void: a["state"] = "none",
		func(a: Dictionary) -> void: a["state"] = "over",  # and the player is still there
		func(a: Dictionary) -> void: a["day"] = int(a["day"]) + 1,
		func(a: Dictionary) -> void: a["limits"]["21"] = -5,
		func(a: Dictionary) -> void: a["limits"]["77"] = 5,
		func(a: Dictionary) -> void: a["bid"]["next"] = 0,
		func(a: Dictionary) -> void: a["bid"].erase("by"),
		func(a: Dictionary) -> void: a["lot"] = "",
		func(a: Dictionary) -> void: a["seen"].append("21/inside"),
		func(a: Dictionary) -> void: a["sold"]["22"] = {"to": "zeb", "kr": 1},
		func(a: Dictionary) -> void: a["sold"]["22"] = {"to": "you", "kr": -5000},  # money for taking it
		func(a: Dictionary) -> void: a.erase("owns"),
	]
	for at_index: int in spoils.size():
		var bad: Dictionary = good.duplicate(true)
		spoils[at_index].call(bad["firm"]["auction"])
		check(not host().load_save(bad), "spoiled in way %d" % at_index)
	check(host().load_save(good), "the one they were made from loads")


## The switch from lot 21 is nowhere until there is something to type to it on. Then it stands in the office, or the shop has it second-hand.
func test_the_switch_afterwards() -> void:
	Auction.forced_console = 0
	var before: GameHost = at("over")
	check(not (before.get_state()["devices"] as Dictionary).has(Auction.K24), "not to be seen yet")
	check(not (before._sim.firm.price_list() as Array).has("k24"), "nor for sale")
	Auction.forced_console = 1
	var since: GameHost = host()
	check(since.load_save(before.to_save()), "a game from before there was one loads")
	check((since._sim.firm.price_list() as Array).has("k24"), "and the shop has it for whoever never could bid for it")
	var later: GameHost = reloaded(at("over"))
	equal(later.get_state()["devices"].get(Auction.K24, {}).get("present", false), true, "it is on the counter once there is")
	equal((later.get_state()["devices"][Auction.K24]["ports"] as Dictionary).size(), 24, "with its 24 ports")
	check(not (later._sim.firm.price_list() as Array).has("k24"), "whoever has one is not sold another")
	var told: GameHost = at("told")
	check(not (told._sim.firm.price_list() as Array).has("k24"), "nor whoever may still go there")
	does(told, AnswerAuctionCommand.new(false))
	check((told._sim.firm.price_list() as Array).has("k24"), "the shop has it for whoever stayed at home")
	refused(told.submit(OrderItemCommand.new("k24")), "NO_USE", "not to the garage", "item")
	var money: int = told._sim.firm.money
	does(told, OrderItemCommand.new("k24", "office"))
	equal(told._sim.firm.money, money - 990, "second-hand")
	var came: Array = does(told, EndDayCommand.new())["events"]
	for _day: int in 5:
		if came.any(func(event: Dictionary) -> bool: return str(event["type"]) == "office_k24"):
			break
		came = does(told, EndDayCommand.new())["events"]
	check(came.any(func(event: Dictionary) -> bool: return str(event["type"]) == "office_k24"), "it comes to the office: %s" % str(came))
	go(told, "office")
	var order: Dictionary = (firm(told)["orders"] as Array).filter(func(one: Dictionary) -> bool: return str(one["item"]) == "k24")[0]
	does(told, PlaceDeviceCommand.new(int(order["id"])))
	equal(told.get_state()["devices"].get(Auction.K24, {}).get("present", false), true, "and stands there")
	check(reloaded(told).get_state()["devices"].has(Auction.K24), "also after a save")


func test_the_dishes_and_the_boxes() -> void:
	var h: GameHost = at("selling")
	h._sim.firm.money = 20000
	bids(h, ["22", "23"])
	to_yard(h)
	to_over(h)
	check(Auction.owns(h.get_state(), "22") and Auction.owns(h.get_state(), "23"), "both for January")
	equal(firm(h)["book"].filter(func(line: Dictionary) -> bool: return str(line["text"]).contains("auction in Gävle")).size(), 3, "two lots and the fee in the cash book")


## What only the player does, and only there.
func test_the_senders() -> void:
	var h: GameHost = at("looking")
	h._sim.add_person("siv", "auction")
	for command: NetCommand in [StartSellingCommand.new(), LookAtLotCommand.new("21/front"), SetLimitCommand.new("21", 100), LeaveAuctionCommand.new()]:
		refused(h.submit(command, GameHost.OWNER_ID, "siv"), "ONLY_PLAYER", command.type_name())
	var home: GameHost = at("over")
	for command: NetCommand in [StartSellingCommand.new(), LookAtLotCommand.new("21/front"), BidCommand.new("21", 300), PassLotCommand.new("21"), PayAuctionCommand.new(), CarryLotCommand.new("21"), BuyFromJacketCommand.new(true), LeaveAuctionCommand.new()]:
		refused(home.submit(command), "AUCTION_NOT_THERE", command.type_name())


## While there is nothing to type to the switch on it is not for sale: it went at nine, and stands on the first page of the catalogue as sold.
func test_without_a_command_line_the_switch_went_at_nine() -> void:
	Auction.forced_console = 0
	var h: GameHost = at("told")
	equal(Auction.lot_ids(), ["22", "23", "24", "25"] as Array[String], "what is left")
	var page: Dictionary = Auction.catalogue_page("Saturday 29 November")
	check(str(page["when"]).contains("Lots 1 to 21 at nine, lots 22 to 25 at eleven"), str(page["when"]))
	equal([(page["before"] as Array).size(), (page["before"] as Array)[-1]["id"]], [21, "21"], "the last of those that were sold at nine")
	h = at("looking")
	refused(h.submit(LookAtLotCommand.new("21/front")), "AUCTION_NOTHING_THERE", "nobody looks at it any more", "spot")
	refused(h.submit(SetLimitCommand.new("21", 500)), "AUCTION_NO_LOT", "and it has no price", "lot")
	does(h, StartSellingCommand.new())
	equal(auction(h)["lot"], "22", "she begins with the antennas")
	Auction.forced_console = 1
	h = reloaded(h)
	equal(auction(h)["lot"], "22", "a game that was left there goes on when there is one")
	page = Auction.catalogue_page("Saturday 29 November")
	check(str(page["when"]).contains("Lots 1 to 20 at nine, lots 21 to 25 at eleven") and (page["before"] as Array).size() == 20, str(page["when"]))
