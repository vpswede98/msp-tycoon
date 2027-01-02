extends "res://tests/case_roofs.gd"
## The rules of the day on the roof: when it comes, what it waits for, the work up there, the shape of the signal, and what is judged as done.
## The copy at night and the two routers are in tests/test_roofs_way.gd, and what is said in tests/test_roofs_words.gd.


# ---------------------------------------------------------------------------
# When it comes

func test_he_calls_on_a_weekday_evening() -> void:
	var h: GameHost = at("rings")
	var its: Dictionary = roofs(h)
	equal(GameDate.of(int(its["told_day"]))["text"], "Wednesday 7 January", "the first evening he can")
	equal([its["date"], its["time"]], ["Saturday 10 January", "14:00"], "and the Saturday it is about")
	equal(its["needs"], ["dishes", "boxes", "r8"], "nobody has been to Gävle, so all of it is missing")
	no(h, GoUpCommand.new(), "ROOFS_NOT_ASKED")
	no(h, OrderItemCommand.new("antennas", "office"), "NOT_WANTED")


func test_no_is_an_answer() -> void:
	var h: GameHost = at("rings")
	does(h, AnswerRoofsCommand.new(false))
	no(h, AnswerRoofsCommand.new(true), "ROOFS_NOT_ASKED")
	for _evening: int in 6:
		does(h, EndDayCommand.new())
	equal(str(roofs(h)["state"]), "no", "and nobody comes back to it")
	no(h, GoUpCommand.new(), "ROOFS_NOT_ASKED")
	no(h, OrderItemCommand.new("antennas", "office"), "NOT_WANTED")
	check(host().load_save(h.to_save()), "that game loads")


func test_nobody_picks_up() -> void:
	var h: GameHost = at("rings")
	var rung: Array = []
	var saturday: int = h._sim.firm.roofs.day
	for _evening: int in 5:
		rung.append_array((does(h, EndDayCommand.new())["events"] as Array).filter(func(one: Dictionary) -> bool: return str(one["type"]) == "roofs_rings"))
		check(not int(firm(h)["day"]) in [saturday, saturday + 1], "nobody is brought in on %s, when he does not call" % firm(h)["date"]["text"])
	equal(rung.size(), 2, "he calls again on Thursday and on Friday")
	equal(str(roofs(h)["state"]), "no", "and then the Saturday has gone")


func test_what_nobody_orders_moves_the_saturday() -> void:
	var h: GameHost = at("agreed")
	var evenings: Array = []
	while int(firm(h)["day"]) < GameDate.day_of(2009, 1, 12):
		does(h, EndDayCommand.new())
		evenings.append(firm(h)["date"]["text"])
	equal(evenings, ["Thursday 8 January", "Wednesday 14 January"], "what was left is there once more the next evening, and then it is the last evening it can be ordered for the Saturday after")
	equal(str(roofs(h)["state"]), "ordered", "nothing was ordered, so nobody goes up on the 10th")
	equal(roofs(h)["date"], "Saturday 17 January", "and it is the next one instead")
	order_what_is_missing(h)
	no(h, OrderItemCommand.new("antennas", "office"), "ALREADY_OWNED_OTHER")
	until_saturday(h)
	equal([firm(h)["date"]["text"], int(firm(h)["clock"]), h._sim.place], ["Saturday 17 January", 14 * 60, "office"], "it begins there, whatever happened the evening before")


func test_only_what_is_missing_is_bought() -> void:
	var h: GameHost = at("agreed")
	h._sim.firm.auction.owns_lots = ["22"]
	equal(roofs(h)["needs"], ["boxes", "r8"], "the antennas came along from Gävle")
	var card: String = SiteLines.step(h.get_state(), OutWork.read_file("res://data/isp.json"), "roofs_order", "where")
	check(card.contains("the two power boxes for the antennas") and not card.contains("their"), "with no antennas on the list, the boxes say what they are for: " + card)
	no(h, OrderItemCommand.new("antennas", "office"), "ALREADY_OWNED_OTHER")
	no(h, OrderItemCommand.new("antenna_boxes"), "ORDER_ONLY_THERE")
	does(h, OrderItemCommand.new("antenna_boxes", "office"))
	equal([roofs(h)["needs"], roofs(h)["coming"]], [["r8"], ["boxes"]], "one is on its way")
	var marks: Array = ((load("res://ui/sheets/calendar_sheet.gd") as GDScript).call("notes_of", firm(h)) as Dictionary).values()
	check(marks.any(func(words: Variant) -> bool: return str(words).contains("two power boxes come")), "the calendar says what comes in words that fit: %s" % [marks])


## The whole way with what was bought in Gävle: he says so, only the router is ordered, and it ends as it does for everybody else.
func test_with_the_antennas_from_gavle() -> void:
	var h: GameHost = after_the_auction()
	equal(str(roofs(h)["state"]), "told", "he calls after the auction too")
	check(" ".join(RoofTalk.opening(h.get_state())).contains("Gävle"), "and he remembers what is on the floor: %s" % [RoofTalk.opening(h.get_state())])
	to_agreed(h)
	equal(roofs(h)["needs"], ["r8"], "only the router is missing")
	for stage: String in ROOF_STAGES.slice(2):
		call("to_" + stage, h)
	equal(str(roofs(h)["state"]), "over", "the office reaches the garage")


## Whoever has put an R8 in the place of an old router at a customer's finds this one changed.
func test_jocke_has_changed_the_router() -> void:
	var h: GameHost = at("agreed")
	order_what_is_missing(h)
	var before: Dictionary = {}
	h._sim.firm._orders.append({"id": 9000, "item": "r8", "name": "Tallnet R8", "price": 1495, "state": "placed", "arrive_day": 100, "return_until": 114, "site": "clinic",
			"device": str(Sites.takes(h._sim, "clinic", "r8").get("instead_of", ""))})
	before = devices(h)["o_router"]
	until_saturday(h)
	equal(roofs(h)["r8_by"], "jocke", "nobody does the same change twice")
	var after: Dictionary = devices(h)["o_router"]
	equal([after["model"], after["lan"], after["wan"]["ip"]], ["r8", before["lan"], before["wan"]["ip"]], "with everything the old one knew")


# ---------------------------------------------------------------------------
# The work up there

func test_one_thing_at_a_time() -> void:
	var h: GameHost = at("saturday")
	no(h, MountDishCommand.new("band1"), "ROOFS_NOT_THERE")
	change_router(h)
	does(h, GoUpCommand.new())
	no(h, GoUpCommand.new(), "ROOFS_UP_ALREADY")
	no(h, MountDishCommand.new("dish"), "ROOFS_FIRST_BAND1")
	no(h, DropCableCommand.new(), "ROOFS_FIRST_BAND1")
	no(h, MountDishCommand.new("cat"), "ROOFS_NO_PART")
	does(h, MountDishCommand.new("band1"))
	no(h, MountDishCommand.new("band1"), "ROOFS_UP_THERE")
	no(h, AimDishCommand.new(0.0, 0.0), "ROOFS_FIRST_BAND2")
	does(h, MountDishCommand.new("band2"))
	no(h, ClampDishCommand.new(true), "ROOFS_FIRST_DISH")
	does(h, MountDishCommand.new("dish"))
	check(not bool(does(h, AimDishCommand.new(0.0, 0.0))["hears"]), "without the cable it has no power, and he hears nothing")
	does(h, DropCableCommand.new())
	no(h, DropCableCommand.new(), "ROOFS_CABLE_IN")
	equal(aim(h, 0.0, 0.0), 58, "straight at the garage")
	no(h, AimDishCommand.new(61.0, 0.0), "ROOFS_NO_FURTHER")
	no(h, AimDishCommand.new(0.0, -8.5), "ROOFS_NO_FURTHER")
	no(h, AimDishCommand.new(NAN, 0.0), "ROOFS_NO_FURTHER")
	does(h, ClampDishCommand.new(true))
	no(h, AimDishCommand.new(1.0, 0.0), "ROOFS_CLAMPED")
	no(h, ClampDishCommand.new(true), "ROOFS_TIGHT")
	does(h, ClampDishCommand.new(false))
	no(h, ClampDishCommand.new(false), "ROOFS_LOOSE")


## Down in the middle of it, home, another day: everything hangs as it was left.
func test_left_in_the_middle() -> void:
	var h: GameHost = at("on_roof")
	does(h, MountDishCommand.new("band1"))
	no(h, EndDayCommand.new(), "ROOFS_NOT_DOWN")
	no(h, GoCommand.new("garage"), "ROOFS_NOT_DOWN")
	var again: GameHost = host()
	check(again.load_save(JSON.parse_string(JSON.stringify(h.to_save())) as Dictionary), "it loads on the roof")
	equal([again._sim.place, roofs(again)["mounted"]], ["roof", 1], "with one band round the chimney")
	does(again, GoDownCommand.new())
	no(again, GoDownCommand.new(), "ROOFS_NOT_THERE")
	go(again, "garage")
	does(again, EndDayCommand.new())
	no(again, GoUpCommand.new(), "ROOFS_FROM_OFFICE")
	go(again, "office")
	var clock: int = int(firm(again)["clock"])
	does(again, GoUpCommand.new())
	for part: String in ["band2", "dish"]:
		does(again, MountDishCommand.new(part))
	equal(int(firm(again)["clock"]), clock, "on another evening the clock stands still, as it does everywhere")
	does(again, DropCableCommand.new())
	aim(again, -20.0, 2.0)
	var kept: Dictionary = JSON.parse_string(JSON.stringify(again.to_save())) as Dictionary
	check(host().load_save(kept), "it loads with the antenna loose")
	equal(roofs(again)["aim"], {"side": -20.0, "up": 2.0}, "it looks where it was left")


## Tight and deaf is allowed. There is no light, and it can be loosened and turned.
func test_tight_and_deaf() -> void:
	var h: GameHost = at("hung")
	does(h, ClampDishCommand.new(true))
	equal([roofs(h)["quality"], roofs(h)["holds"], h._sim.air_up], ["", false, false], "it looks past the garage")
	does(h, GoDownCommand.new())
	equal(str(roofs(h)["state"]), "up", "so it is not done")
	does(h, GoUpCommand.new())
	does(h, ClampDishCommand.new(false))
	aim(h, 1.0, 0.0)
	check(not h._sim.air_up, "while the bolts are loose the wind turns it")
	does(h, ClampDishCommand.new(true))
	equal([roofs(h)["quality"], h._sim.air_up], ["good", true], "and then they hear each other")


func test_the_shape_of_the_signal() -> void:
	var its: Dictionary = Roofs.value("signal")
	var hangs: Dictionary = Roofs.value("hangs")
	equal(Roofs.signal_at(float(hangs["side"]), float(hangs["up"])), int(its["none"]), "nothing is heard the way it comes to hang")
	var best: int = 100
	var at_best := Vector2.ZERO
	for side: int in range(-600, 601, 5):
		for up: int in range(-80, 81, 5):
			var now: int = Roofs.signal_at(side / 10.0, up / 10.0)
			if now < best:
				best = now
				at_best = Vector2(side / 10.0, up / 10.0)
			if now <= int(its["good"]):
				check(Vector2(side / 10.0, up / 10.0).length() < 9.0, "good is only near the garage, not at %.1f/%.1f" % [side / 10.0, up / 10.0])
	equal([best, Roofs.signal_at(0.0, 0.0), at_best.length() < 2.5], [58, 58, true], "and best straight at it, or so near that nobody could tell: %s" % at_best)
	# Whoever only sweeps sideways, as it hangs, meets something on the way that is better than its neighbours and not good.
	var low: float = float(hangs["up"])
	check(Roofs.signal_at(-23.0, low) < Roofs.signal_at(-30.0, low) and Roofs.signal_at(-23.0, low) < Roofs.signal_at(-14.0, low), "a false top to the left")
	check(Roofs.signal_at(-23.0, 1.0) > int(its["good"]) and Roofs.signal_at(19.0, -2.0) > int(its["good"]), "neither of them is good")
	check(Roofs.signal_at(-23.0, 1.0) <= int(its["works"]) and Roofs.signal_at(19.0, -2.0) <= int(its["works"]), "and both of them work, slowly")
	var heard: int = range(-300, 0).filter(func(side: int) -> bool: return Roofs.signal_at(side / 10.0, low) < int(its["none"])).size()
	check(heard > 150, "from the left there is something to hear most of the way")


# ---------------------------------------------------------------------------
# Off, and what a save may say

## With the switch off there is not a word of it, in a save, in the state or in the shop, however long somebody plays.
func test_off_it_is_not_there() -> void:
	roofs_opened()
	Roofs.forced = 0
	var h: GameHost = host()
	check(h.load_save(SaveFile.migrate(old_save())), "the old save loads")
	go(h, "garage")
	while h._sim.firm.day < RoofDays.first_day() + 12:
		does(h, EndDayCommand.new())
	var all: String = JSON.stringify(h.to_save()) + JSON.stringify(h.get_state())
	for word: String in ["roof", "antenna", "\"dishes\""]:
		check(not all.to_lower().contains(word), "nothing says \"%s\"" % word)
	no(h, OrderItemCommand.new("antennas", "office"), "NOT_WANTED")
	no(h, AnswerRoofsCommand.new(true), "ROOFS_NOT_ASKED")


func test_a_save_that_cannot_be() -> void:
	var h: GameHost = at("tight")
	var good: Dictionary = JSON.parse_string(JSON.stringify(h.to_save())) as Dictionary
	check(host().load_save(good.duplicate(true)), "the real one loads")
	for wrong: Dictionary in [{"state": "none"}, {"state": "ordered"}, {"day": 347}, {"told_day": 400}, {"mounted": 2}, {"mounted": 4}, {"aim": {"side": 61.0, "up": 0.0}}, {"aim": {"side": 0.0}}, {"aim": "left"},
			{"r8_by": "cat"}, {"seen": ["nothing"]}, {"asked": [4]}, {"nights": [{"day": 1}]}, {"over_day": 350}, {"clamped": 3}]:
		var bad: Dictionary = good.duplicate(true)
		(bad["firm"]["roofs"] as Dictionary).merge(wrong, true)
		check(not host().load_save(bad), "a save with %s is refused" % [wrong])
	for gone: String in ["aim", "nights", "clamped"]:
		var bad: Dictionary = good.duplicate(true)
		(bad["firm"]["roofs"] as Dictionary).erase(gone)
		check(not host().load_save(bad), "and one without %s" % gone)
	var nobody: Dictionary = good.duplicate(true)
	(nobody["firm"] as Dictionary).erase("roofs")
	check(not host().load_save(nobody), "nobody stands on a roof that was never spoken of")
