extends "res://tests/case_shop_day.gd"
## How long others remember where a name leads.


func _records() -> Array:
	var records: Array = [{"since": 0, "ip": 1, "minutes": 1440}]
	records = NameMemory.with_change(records, 5000, 1, 60)
	return NameMemory.with_change(records, 5100, 2, 60)


func test_who_asked_before_keeps_the_old_answer() -> void:
	var records: Array = _records()
	equal(records.size(), 3, "three times something was set")
	equal(NameMemory.known(records, 4900, 5200), 1, "asked while it said a day")
	equal(NameMemory.known(records, 4900, 6339), 1, "to the last minute of that day")
	equal(NameMemory.known(records, 4900, 6340), 2, "and not after it")
	equal(NameMemory.known(records, 5050, 5109), 1, "an hour from when it said an hour")
	equal(NameMemory.known(records, 5050, 5110), 2, "and not after it")
	equal(NameMemory.known(records, 5100, 5101), 2, "asked after the change")
	equal(NameMemory.known(records, -1, 5101), 2, "never asked before")
	equal(NameMemory.known(records, 9000, 5101), 2, "a question that has not been asked yet")


func test_a_regular_asks_again_when_it_runs_out() -> void:
	var records: Array = _records()
	equal(NameMemory.known_by_a_regular(records, 4320, 5200), 1, "asked at 4320, and keeps that to 5760")
	equal(NameMemory.known_by_a_regular(records, 4320, 5759), 1, "still")
	equal(NameMemory.known_by_a_regular(records, 4320, 5760), 2, "asks again")
	equal(NameMemory.known_by_a_regular(records, 0, 40000), 2, "long after")
	# The same as asking minute by minute.
	for start: int in [3700, 4319, 4999, 5000, 5050, 5099, 5100]:
		var asked: int = start
		for now: int in range(start, 6700):
			if asked + int(NameMemory.record_at(records, asked)["minutes"]) <= now:
				asked = now
			if NameMemory.known_by_a_regular(records, start, now) != int(NameMemory.record_at(records, asked)["ip"]):
				check(false, "from %d at %d" % [start, now])
				break


func test_when_everybody_knows() -> void:
	equal(NameMemory.all_know_by(_records()), 6440, "the last one asked just before it said an hour, for a day")
	equal(NameMemory.all_know_by([{"since": 0, "ip": 1, "minutes": 1440}]), 0, "nothing was changed")
	equal(NameMemory.all_know_by(NameMemory.with_change([{"since": 0, "ip": 1, "minutes": 60}], 100, 2, 60)), 160, "an hour after")


func test_the_same_minute_and_the_same_thing() -> void:
	var records: Array = [{"since": 0, "ip": 1, "minutes": 1440}]
	equal(NameMemory.with_change(records, 50, 1, 1440), records, "nothing changed")
	var twice: Array = NameMemory.with_change(NameMemory.with_change(records, 50, 2, 60), 50, 3, 60)
	equal(twice.size(), 2, "what was set in the same minute never counted")
	equal(NameMemory.known(twice, -1, 50), 3, "the last one")
	equal(NameMemory.with_change(records, 9000, 2, 60).size(), 2, "the one before is kept for as long as it can be remembered")
	equal(NameMemory.with_change(NameMemory.with_change(records, 9000, 2, 60), 20000, 3, 60).size(), 2, "and then let go of")


func test_save() -> void:
	var memory := NameMemory.new()
	memory.start({"a.example": 7, "b.example": -1}, 100)
	memory.change("a.example", 200, 9, 60)
	memory.change("c.example", 210, 11)
	equal(memory.address("b.example"), -1, "leads nowhere, and is not in the list")
	var other := NameMemory.new()
	check(other.load_save(JSON.parse_string(JSON.stringify(memory.to_save()))), "loads")
	equal(other.to_save(), memory.to_save(), "the same")
	for raw: Variant in [null, 5, {}, {"since": 1, "names": {"a": []}}, {"since": 1, "names": {"a": [{"since": 5, "ip": "0.0.0.1", "minutes": 0}]}}, {"since": 1, "names": {"a": [{"since": 5, "ip": "0.0.0.1", "minutes": 5}, {"since": 4, "ip": "0.0.0.1", "minutes": 5}]}}]:
		check(not NameMemory.new().load_save(raw), "refused: %s" % str(raw))


func test_off_until_that_day_and_the_same_for_everybody() -> void:
	var before: GameHost = on("over")
	check(not before._sim.name_memory.is_on, "off")
	check(not before.to_save().has("names"), "and not in the save")
	var h: GameHost = shop()
	check(h._sim.name_memory.is_on, "on from that morning")
	check(h.to_save().has("names"), "and in the save")
	var gittan: String = str(h._sim.firm.customers.info("host_name", "gittan"))
	var was: int = h._sim.name_memory.address(gittan)
	equal(was, int(h._sim.firm.customers.of("gittan")["name_ip"]), "her name leads where it did")
	var other: int = IspLines.own_addresses(h._sim).filter(func(one: int) -> bool: return one != was)[0]
	does(h, PointNameCommand.new("gittan", Ip.to_text(other)))
	equal(IspLines._address_of_name(h._sim, gittan), other, "who asks now is told the new one")
	equal(NameMemory.where_from(h._sim, "gittan"), was, "her own things remember the old one")
	var tried: Array = h._sim.ask_customer("gittan")
	equal(str(tried[-1]["code"]), "OK", "and get in there, because the rule for it is still there")
	h._sim.firm.day += 1
	equal(NameMemory.where_from(h._sim, "gittan"), other, "the day after they have asked again")
	var wrong: Dictionary = h._sim.ask_customer("gittan")[-1]
	check(str(wrong["code"]) != "OK" and not str(wrong["plain"]).contains("remembered"), "nothing is said of what was remembered: %s" % wrong["plain"])


func test_what_was_remembered_is_said() -> void:
	var h: GameHost = shop()
	var gittan: String = str(h._sim.firm.customers.info("host_name", "gittan"))
	var was: int = h._sim.name_memory.address(gittan)
	var other: int = IspLines.own_addresses(h._sim).filter(func(one: int) -> bool: return one != was)[0]
	does(h, PointNameCommand.new("gittan", Ip.to_text(other)))
	h._sim.dev(IspLines._gate(h._sim).id).rules = []
	var tried: Dictionary = h._sim.ask_customer("gittan")[-1]
	check(str(tried["plain"]).contains(Ip.to_text(was)) and str(tried["plain"]).contains("asked for again"), "it says why: %s" % tried["plain"])
