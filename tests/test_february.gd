extends "res://tests/case_february.gd"
## February comes when it should: in both orders of January, with somebody employed and with nobody, and never when there is nothing for it.


func test_the_paper_comes_on_the_tenth() -> void:
	for who: String in ["malin", "nobody"]:
		var h: GameHost = done(who)
		equal(SpringDays.paper_day(h._sim.firm, h._sim.firm.day + 1), GameDate.day_of(2009, 2, 10) if h._sim.firm.day < GameDate.day_of(2009, 2, 9) else SpringDays.paper_day(h._sim.firm, h._sim.firm.day + 1), "it is known when")
		until_paper(h)
		check(h._sim.firm.day >= GameDate.day_of(2009, 2, 10) and GameDate.is_working_day(h._sim.firm.day), "%s: %s" % [who, firm(h)["date"]["text"]])
		equal(SpringDays.paper_day(h._sim.firm, h._sim.firm.day), -1, "once")
		equal(Guide.step(h.get_state()), "way_write", who + ": and that is what the day is about")
		reloaded(h)


func test_the_calendar_says_it() -> void:
	var h: GameHost = done("malin")
	var texts: Array = h._sim.firm._waiting().map(func(event: Dictionary) -> String: return str(event["text"]))
	check(texts.has("the other two homes, from nine in the morning"), "%s" % [texts])


## Whoever chose the shop, or lost the homes, has no home to write about.
func test_not_without_a_home() -> void:
	var h: GameHost = on("over", "malin")
	h._sim.firm.spring.envelope["result"] = "lost"
	h._sim.firm.spring.first = "shop"
	equal(SpringDays.paper_day(h._sim.firm, GameDate.day_of(2009, 2, 10)), -1, "not in February")
	h = on("sent", "malin")
	equal(SpringDays.paper_day(h._sim.firm, GameDate.day_of(2009, 2, 10)), -1, "nor before anybody has chosen")


func test_off_is_off() -> void:
	var h: GameHost = on("over", "malin")
	SpringJob.forced = 0
	equal(SpringDays.paper_day(h._sim.firm, h._sim.firm.day), -1, "no day")
	check(not firm(h).has("standard"), "and nothing in the state")
	check(not (h.to_save()["firm"].get("standard", {}) as Dictionary).has("story"), "or in the save")
	SpringJob.forced = 1


## The paper that has been tried with the switch of its own is what it was.
func test_a_trial_has_no_story() -> void:
	spring_opened()
	var h: GameHost = host()
	StandardRun.begin(h._sim, true)
	h._sim.after_command("reset")
	check(not how(h).has("story") and not (h.to_save()["firm"]["standard"] as Dictionary).has("story"), "nothing of the story")
	equal([how(h)["who"], how(h)["called"]], ["malin", "Malin"], "Malin goes")


func test_spoiled_saves_are_refused() -> void:
	var h: GameHost = paper_day("malin")
	writes(h, best())
	sends(h, TWO)
	var values: Dictionary = {"stage": "moon", "day": -4, "times": 0, "plain": "moon", "done": {"moon": 3}, "hangs": 3}
	for key: String in values:
		var data: Dictionary = JSON.parse_string(JSON.stringify(h.to_save()))
		data["firm"]["standard"]["story"][key] = values[key]
		check(not host().load_save(data), "%s: %s" % [key, values[key]])
