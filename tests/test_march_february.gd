extends "res://tests/case_march.gd"
## March after a February that was played: every way of having done the first home, and every one who can work for us.


## The whole of both Mondays, the change sent out in time or not.
func _both(h: GameHost, with: String, in_time: bool) -> void:
	to_the_first(h)
	equal([March.stage(h._sim.firm), firm(h)["date"]["text"]], ["practice", "Monday 2 March"], with + ": the first Monday")
	equal((march(h)["sites"] as Array).size(), 3, with + ": all three were set up with the paper")
	equal(march(h)["been"], true, with + ": the third had the paper in February")
	check(str(GuideMarch.values(h.get_state())["march_next"]).contains("February"), with + ": and nobody says that it is next")
	equal(Guide.step(h.get_state()), "march_form" if str(march(h)["finder"]) == Zeb.WHO else "march_send", with + ": what is first")
	if str(march(h)["finder"]) == Zeb.WHO:
		does(h, SignFormCommand.new("player"))
	does(h, SendPaperCommand.new(""))
	var asks: String = phones(h)
	check(asks.length() > 40 and not asks.contains("{") and not asks.contains("number 0") and not asks.contains("LAN ?"), "%s: what is asked: %s" % [with, asks])
	phones(h, "me")
	check(not phones(h, "his").contains("{"), with + ": and answered")
	equal(march(h)["zeb"]["right"], true, with + ": the line holds afterwards")
	equal(off(h), [], with + ": nothing beeps yet")
	if in_time:
		does(h, ReadLetterCommand.new("march"))
		roll(h, "all", [ONE, TWO, THREE], [OLD, NEW])
	until_march(h, "change")
	equal([off(h).size(), firm(h)["date"]["text"]], [0 if in_time else 3, "Monday 9 March"], with + ": the second Monday")
	if not in_time:
		check(str(GuideMarch.values(h.get_state())["march_stopped"]).begins_with("Three houses"), with + ": Jocke counts them")
		roll(h, "all", [ONE, TWO, THREE], [NEW])
	equal(off(h), [], with + ": it is quiet")
	var again: GameHost = host()
	check(again.load_save(JSON.parse_string(JSON.stringify(h.to_save())) as Dictionary), with + ": and it loads")


func test_after_every_way_of_doing_the_first_home() -> void:
	for way: String in WAYS:
		_both(after_february("malin", way), way, WAYS.keys().find(way) % 2 == 0)


func test_with_everybody_who_can_work_here() -> void:
	for who: String in WHO:
		_both(after_february(who), who, false)


func test_without_him() -> void:
	_both(after_february("dragan", "plain", BEST, false), "no Zeb", false)


## The paper is not finished before the last home is done, and nobody comes with a form in the middle of it.
func test_not_while_the_paper_is_being_written() -> void:
	var h: GameHost = paper_day()
	Zeb.forced = 1
	_is_with_us(h, true)
	h._sim.firm.day = GameDate.day_of(2009, 3, 1)
	does(h, EndDayCommand.new())
	equal(March.is_on(h._sim.firm), false, "the paper comes first")


## Tomas has his own evening for the bag.
func test_he_and_the_bag_come_on_different_days() -> void:
	var h: GameHost = after_february()
	h._sim.firm.spring.bill = Bill.blank().merged({"stage": Bill.COMES, "comes": GameDate.day_of(2009, 3, 2), "months": [{"month": "January", "amount": 200}], "day": GameDate.day_of(2009, 2, 26)}, true)
	does(h, EndDayCommand.new())
	equal([March.is_on(h._sim.firm), firm(h)["date"]["text"]], [false, "Monday 2 March"], "his evening is his")
	h._sim.firm.spring.bill.merge({"stage": Bill.OVER, "way": Bill.BAG, "comes": -1, "settled": h._sim.firm.day}, true)      # they went through the bag
	does(h, EndDayCommand.new())
	equal(March.stage(h._sim.firm), "practice", "and Zeb begins the day after")
