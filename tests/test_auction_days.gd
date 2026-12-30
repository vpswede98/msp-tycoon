extends "res://tests/case_auction.gd"
## When the auction comes, what it waits for, and that it holds nobody else up. The first two start from tests/saves/v7_nobody.json with the clinic's
## autumn and Zeb as the game has them, and the last from games that were played: one from November 2008 and one from an older version, in May 2009.

const REAL := "res://tests/saves/v10_november.json"
const MAY := "res://tests/saves/v5_may.json"


## As the game is, with the auction on or off.
func as_it_is(on: bool) -> void:
	Staff.forced = -1
	Care.forced = -1
	Care.forced_c2 = -1
	Care.forced_c3 = -1
	Zeb.forced = -1
	ZebDays.forced = -1
	Auction.forced = 1 if on else 0
	Auction.forced_console = 1


func from(path: String, on: bool) -> GameHost:
	as_it_is(on)
	var h: GameHost = host()
	check(h.load_save(SaveFile.migrate(JSON.parse_string(FileAccess.get_file_as_string(path)) as Dictionary)), "the save loads")
	return h


## Home by the calendar, up to `until`. What stands in the calendar each evening is written down, but not that of the auction.
func evenings(h: GameHost, until: int, answer: bool) -> Array:
	var out: Array = []
	for _evening: int in 80:
		if h._sim.firm.day >= until:
			break
		go(h, "garage")
		if str(auction(h).get("state", "")) == "told":
			does(h, AnswerAuctionCommand.new(answer))
		var care: Care = h._sim.firm.care
		out.append([h._sim.firm.day, care.stage, care.day, h._sim.firm.zeb.ring_day])
		does(h, EndDayCommand.new())
	return out


func test_the_first_saturday() -> void:
	equal(GameDate.of(AuctionDays.first_saturday())["text"], "Saturday 29 November", "where the calendar begins")
	var h: GameHost = at("told")
	equal([auction(h)["day"], auction(h)["told_day"]], [AuctionDays.first_saturday(), AuctionDays.first_saturday() - 4], "told on the Tuesday before")
	check(int(firm(h)["clock"]) == h._sim.firm.evening(), "in the evening")


## Everybody who is told of it hears of it on a weekday with nothing else that begins, and no night at the clinic comes the evening before.
func test_nobody_else_has_that_day() -> void:
	for answer: bool in [true, false]:
		var h: GameHost = from("res://tests/saves/v7_nobody.json", true)
		var told: int = -1
		for _evening: int in 160:
			if auction(h).has("told_day") or h._sim.firm.day > 420:
				break
			go(h, "garage")
			does(h, EndDayCommand.new())
		check(auction(h).has("told_day"), "also somebody who never does what the clinic wants hears of it")
		if not auction(h).has("told_day"):
			return
		told = int(auction(h)["told_day"])
		var day: int = int(auction(h)["day"])
		check(GameDate.is_working_day(told) and told < day and GameDate.weekday_of(day) == 5, "told on a weekday, and it is a Saturday")
		for taken: int in [Care.next_day(h._sim.firm), ZebAlone.mum_day(h._sim.firm)] + ZebAway.dated_days(h._sim.firm):
			check(not taken in [told, day, day - 1], "day %d is somebody else's" % taken)
		does(h, AnswerAuctionCommand.new(answer))
		while h._sim.firm.day < day:
			var before: int = h._sim.firm.day
			go(h, "garage")
			does(h, EndDayCommand.new())
			check(h._sim.firm.day <= day or not answer, "going home does not pass it by")
			if h._sim.firm.day == before:
				check(false, "the day never ends")
				return


## The auction moves nothing else: the same evenings come on the same days, with it and without.
func test_nothing_else_moves() -> void:
	var without: Array = evenings(from(REAL, false), 345, true)
	for answer: bool in [true, false]:
		var with: Array = evenings(from(REAL, true), 345, answer)
		var days: Array = with.map(func(one: Array) -> int: return int(one[0]))
		for evening: Array in without:
			check(days.has(evening[0]), "%s is an evening with it as well, when the answer is %s" % [GameDate.of(int(evening[0]))["text"], answer])
			for one: Array in with:
				if one[0] == evening[0]:
					equal(one, evening, "the same evening")


func test_from_the_game_being_played() -> void:
	var h: GameHost = from(REAL, true)
	until_told(h, 10)
	equal([GameDate.of(int(auction(h)["told_day"]))["text"], str(auction(h)["date"])], ["Tuesday 25 November", "Saturday 29 November"], "when it comes")
	equal(Guide.step(h.get_state()), "auction_told", "before the papers on the hooks")
	does(h, AnswerAuctionCommand.new(true))
	check(not Guide.step(h.get_state()).begins_with("auction_"), "and then the evening goes on: %s" % Guide.step(h.get_state()))
	to_looking(h)
	does(h, StartSellingCommand.new())
	bids(h, ["21", "22", "23", "25"])
	to_yard(h)
	to_over(h)
	equal(auction(h)["owns"], ["21", "22", "23", "25"], "everything they wanted")
	check(h._sim.firm.money > 0, "with money left: %d" % h._sim.firm.money)
	reloaded(h)
	does(h, EndDayCommand.new())
	check(not Guide.step(h.get_state()).begins_with("auction_"), "and the next evening is another one")


## A game that is far past that November when the auction is first there: it is the next free Saturday, played to the end of it.
func test_in_the_spring_after() -> void:
	auction_opened()
	Auction.forced = 0
	var h: GameHost = host()
	check(h.load_save(SaveFile.migrate(old_save())), "the save loads")
	go(h, "garage")
	while h._sim.firm.day < 480:
		does(h, EndDayCommand.new())
	Auction.forced = 1
	h = reloaded(h)
	var from_day: int = h._sim.firm.day
	until_told(h, 30)
	check(int(auction(h)["day"]) > from_day and int(auction(h)["day"]) < from_day + 21, "soon after: %s" % str(auction(h).get("date", "")))
	check(str(SiteLines.step(h.get_state(), OutWork.read_file("res://data/isp.json"), "auction_told", "say")).contains(str(auction(h)["date"])), "and he says which day")
	to_going(h)
	to_looking(h)
	to_selling(h)
	to_paying(h)
	to_yard(h)
	to_over(h)
	equal(auction(h)["owns"], ["21", "23", "25"], "what came home")
	reloaded(h)
	does(h, EndDayCommand.new())


## An older version's save from the spring after it: it comes on the next free Saturday, or never when the firm has not got that far.
func test_from_a_save_in_may() -> void:
	var h: GameHost = from(MAY, true)
	var from_day: int = h._sim.firm.day
	for _evening: int in 40:
		if auction(h).has("told_day"):
			break
		go(h, "garage")
		does(h, EndDayCommand.new())
	if auction(h).has("told_day"):
		check(int(auction(h)["day"]) > from_day and GameDate.weekday_of(int(auction(h)["day"])) == 5, "a Saturday that has not been")
		does(h, AnswerAuctionCommand.new(true))
		to_looking(h)
		does(h, LeaveAuctionCommand.new())
	reloaded(h)
