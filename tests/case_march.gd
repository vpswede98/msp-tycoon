extends "res://tests/case_february.gd"
## Base for the tests of the two Mondays in March. begun(who, homes) gives a host on the morning of the first one: `homes` is how many of the three were set up with
## the paper before it, 0 for a firm that did not get them, and `lines` what the paper says. second() is there a week later.

const ONE := "sippbacken"
const OLD := "192.0.2.171"
const NEW := "198.51.100.77"
## A figure turned round.
const TURNED := "198.15.100.77"


func march(h: GameHost) -> Dictionary:
	return its(h).get("march", {})


func state_of(h: GameHost) -> Dictionary:
	return h._sim.firm.spring.march


## Whether anybody goes to Barometerboden on the days we are expected there.
var drives: bool = true


## The last evening before the first Monday, kept for each kind of firm.
func before(who: String, homes: int, lines: Dictionary, zeb: bool) -> GameHost:
	var key: String = "march_%s_%d_%s_%s" % [who, homes, JSON.stringify(lines), zeb] + ("" if drives else "_stays")
	spring_opened()
	Zeb.forced = 1
	Standard.forced = 1 if homes > 0 else 0
	if not _kept.has(key):
		var h: GameHost = on("over", who)
		Zeb.forced = 1
		var firm_now: Firm = h._sim.firm
		_is_with_us(h, zeb)
		firm_now.spring.first = "homes" if homes > 0 else "shop"
		if homes > 0:
			# The first home is done, and the paper has been where it has been.
			StandardRun.begin(h._sim, true)
			firm_now.standard.write(lines)
			for site: String in [TWO, THREE].slice(0, homes - 1):
				MarchPaper.do_it(h._sim, site)
				firm_now.standard.places[site]["version"] = 1
				firm_now.standard.places[site]["choices"] = lines.duplicate()
		else:
			firm_now.spring.envelope = SpringPrice.blank().merged({"result": SpringPrice.ABSENT}, true)
			firm_now.spring.letters["shop"]["answer"] = SpringJob.FIRST
			firm_now.spring.day_one = {}
			_shop_is_moved(h)
		firm_now.day = GameDate.day_of(2009, 2, 27)
		h._sim.place = NetworkSim.GARAGE
		h._sim.after_command("reset")
		_kept[key] = JSON.stringify(h.to_save())
	Zeb.forced = 1      # making a new firm turns him off
	var out: GameHost = host()
	check(out.load_save(JSON.parse_string(_kept[key]) as Dictionary), "%s loads" % key)
	return out


## Whoever took Barometerboden first has had that day behind them for a month. We are there and touch nothing, or stay away, and Jocke does it on the second day.
func _shop_is_moved(h: GameHost) -> void:
	for _day: int in 20:
		if ShopDay.is_over(h._sim.firm):
			break
		if drives and ShopDay.is_today(h._sim.firm) and not bool(ShopDay.of(h._sim.firm)["begun"]):
			does(h, ShopDriveCommand.new(ShopDay.TABLE))
			does(h, ShopWorkCommand.new("five", "", ShopWork.YOU))
		does(h, EndDayCommand.new())
	check(ShopDay.is_over(h._sim.firm), "Barometerboden has moved before March")


## The same evening, for a firm that has written its paper on 10 February, sent it to both homes and hung it on the wall. `way` is how the first home was done: see
## case_february.gd. `lines` are what the last paper says, when it is not the one that holds everywhere.
func after_february(who: String = "malin", way: String = "plain", lines: Dictionary = BEST, zeb: bool = true) -> GameHost:
	var key: String = "after_february_%s_%s_%s_%s" % [who, way, JSON.stringify(lines), zeb]
	spring_opened()  # also when the evening is kept: the test before this one has let go of what was shut
	Zeb.forced = 1
	if not _kept.has(key):
		var h: GameHost = paper_day(who, way)
		go(h, "office")
		writes(h, BEST)
		for _day: int in 5:
			for site: String in StandardDay.open_places(h._sim):
				if bool(StandardDay.check_time(h._sim, site, StandardDay.goes(h._sim.firm))["ok"]):
					sends(h, site)
			if StandardDay.is_over(h._sim.firm):
				break
			does(h, EndDayCommand.new())
		Zeb.forced = 1
		_is_with_us(h, zeb)
		if lines != BEST:
			h._sim.firm.standard.write(lines)
		h._sim.firm.day = GameDate.day_of(2009, 2, 27)
		h._sim.place = NetworkSim.GARAGE
		h._sim.after_command("reset")
		_kept[key] = JSON.stringify(h.to_save())
	Zeb.forced = 1
	var out: GameHost = host()
	check(out.load_save(JSON.parse_string(_kept[key]) as Dictionary), "%s loads" % key)
	return out


## Zeb is one of us, and none of his own customers calls this spring.
func _is_with_us(h: GameHost, zeb: bool) -> void:
	if zeb:
		var his: Zeb = h._sim.firm.zeb
		his.stage = Zeb.WORKS
		his.deal = "pay"
		his.since = GameDate.day_of(2008, 6, 9)
		his.ring_day = GameDate.day_of(2009, 9, 1)


## From there to the first Monday, at our desk.
func to_the_first(h: GameHost) -> GameHost:
	for _i: int in 6:
		if March.is_on(h._sim.firm):
			break
		does(h, EndDayCommand.new())
	at_our_desk(h)
	return h


func begun(who: String = "malin", homes: int = 2, lines: Dictionary = BEST, zeb: bool = true) -> GameHost:
	var h: GameHost = before(who, homes, lines, zeb)
	return to_the_first(h)


## In the office, without the quarter of an hour it takes to drive there: the times in the tests are those of the day itself.
func at_our_desk(h: GameHost) -> void:
	h._sim.place = OutWork.OFFICE
	h._sim.after_command("reset")


## Home until this stage has come.
func until_march(h: GameHost, wanted: String, evenings: int = 12) -> void:
	for _i: int in evenings:
		if March.stage(h._sim.firm) == wanted:
			break
		does(h, EndDayCommand.new())
	equal(March.stage(h._sim.firm), wanted, "it comes to %s on %s" % [wanted, firm(h)["date"]["text"]])
	at_our_desk(h)


func roll(h: GameHost, way: String, sites: Array = [], numbers: Array = [NEW], who: String = "player") -> Dictionary:
	return does(h, RollOutCommand.new(way, sites, numbers if way in ["hand", "all", "one_first"] else [], who if way == "hand" else ""))


func off(h: GameHost) -> Array:
	return (state_of(h)["off_since"] as Dictionary).keys()


func phones(h: GameHost, line: String = "") -> String:
	return str(does(h, SpringCallCommand.new((march(h)["rings"] if str(march(h)["rings"]) != "" else MarchTalk.asker(h._sim.firm)), line)).get("text", ""))
