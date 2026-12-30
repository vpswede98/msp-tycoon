extends "res://tests/case_care.gd"
## What everything after the three papers stands on, and that "open_c2" and "open_zeb_b" are on in data/site_work.json: the saves, the clock past midnight,
## a computer's own firewall on the way of a connection, and the commands.


func _as_version_9(h: GameHost) -> Dictionary:
	var out: Dictionary = JSON.parse_string(JSON.stringify(h.to_save()))
	out["version"] = 9.0
	for id: String in out["devices"]:
		(out["devices"][id] as Dictionary).erase("guard")
		(out["devices"][id] as Dictionary).erase("ill")
	for key: String in ["night", "plan", "list"]:
		(out["firm"]["care"] as Dictionary).erase(key)
	for one: Dictionary in out["firm"]["care"]["copies"]:
		one.erase("bad")
	if (out["firm"] as Dictionary).has("zeb"):
		(out["firm"]["zeb"] as Dictionary).erase("papers")
	return out


func _night(h: GameHost, state: String = "there") -> void:
	care_of(h).night = NightGuest.SHAPE.duplicate(true).merged({"state": state, "day": h._sim.firm.day}, true)


func _saved(h: GameHost) -> Dictionary:
	return JSON.parse_string(JSON.stringify(h.to_save())) as Dictionary


func test_both_are_open() -> void:
	at(5)
	# The helpers hold the switches still; here the file decides.
	Care.forced_c2 = -1
	Zeb.forced = -1
	ZebDays.forced = -1
	check(Care.is_c2_open() and ZebDays.is_open(), "both autumn pieces are open")
	var facts: Dictionary = OutWork.read_file(OutWork.PATH)
	equal([facts["open_c"], facts["open_c2"], facts["open_zeb_b"]], [true, true, true], "in the file")


## One name, one step: whoever owns a step's name says its words and points at its things.
func test_no_step_has_the_name_of_another() -> void:
	var seen: Dictionary = {}
	for steps: PackedStringArray in [Guide.STEPS, GuideSites.STEPS, MillGuide.STEPS, GuideErrands.STEPS, GuideZeb.STEPS, GuideCare.STEPS, GuideCareC2.STEPS]:
		for step_id: String in steps:
			check(not seen.has(step_id), "used twice: " + step_id)
			seen[step_id] = true


func test_a_version_9_save_means_the_same() -> void:
	for evening: int in [1, 3, 5]:
		var h: GameHost = at(evening)
		var now: Dictionary = _saved(h)
		var old: Dictionary = _as_version_9(h)
		var kept: Dictionary = old.duplicate(true)
		var brought: Dictionary = JSON.parse_string(JSON.stringify(SaveFile.migrate(old)))
		same(brought, now, "evening %d" % evening)
		equal(old, kept, "the old one is not changed itself")
		var after: GameHost = host()
		check(after.load_save(old), "evening %d loads" % evening)
		same(_saved(after), now, "evening %d, saved again" % evening)


func test_only_the_night_at_the_clinic_goes_on_past_midnight() -> void:
	var h: GameHost = at(5)
	var firm_now: Firm = h._sim.firm
	firm_now.clock = 1560
	equal(firm_now.clock, 1439, "an evening ends before midnight")
	_night(h)
	firm_now.clock = 1560
	equal([firm_now.clock, GameDate.time_text(firm_now.clock)], [1560, "02:00"], "two in the morning")
	reloaded(h)
	firm_now.clock = 2500
	equal([firm_now.clock, GameDate.time_text(firm_now.clock)], [1919, "07:59"], "and not into the next day's work")
	reloaded(h)


func test_a_computers_own_firewall() -> void:
	var h: GameHost = at(5)
	var rec: NetworkSim.SimDevice = h._sim.dev("k_rec")
	var from: String = address(h, "k_treat")
	drive_to_clinic(h)
	equal(connects(h, "k_treat", address(h, "k_rec"), 8400)["code"], "OK", "off, it stops nothing")
	rec.patch = 2
	rec.guard = {"on": true, "open": []}
	var stopped: Dictionary = connects(h, "k_treat", address(h, "k_rec"), 8400)
	equal([stopped["code"], stopped["back"]], ["BLOCKED_BY_THE_COMPUTER", []], "on, with nothing let in")
	var last: Dictionary = (stopped["forward"] as Array)[-1]
	equal([last["device"], last["ok"]], ["k_rec", false], "it gets to the computer and no further")
	texts_filled(stopped, "stopped")
	equal(ping(h, "k_treat", address(h, "k_rec"))["code"], "OK", "a ping is answered")
	for one: Array in [["near", "tcp", 8400, "OK"], ["any", "tcp", 0, "OK"], [from, "tcp", 8400, "OK"], ["192.0.2.7", "tcp", 8400, "only from"], ["near", "tcp", 80, "shut"], ["near", "udp", 8400, "shut"]]:
		rec.guard = {"on": true, "open": [{"from": one[0], "proto": one[1], "port": one[2]}]}
		var tried: Dictionary = connects(h, "k_treat", address(h, "k_rec"), 8400)
		equal(tried["code"], "OK" if str(one[3]) == "OK" else "BLOCKED_BY_THE_COMPUTER", "with %s let in" % str(one))
		equal(str(tried["plain"]).contains("192.0.2.7"), str(one[3]) == "only from", "who is let in is said when it is somebody else: " + str(tried["plain"]))
		texts_filled(tried, str(one))
	# What nothing listens to is shut, whatever the firewall says.
	equal(connects(h, "k_treat", address(h, "k_rec"), 81)["code"], "PORT_CLOSED", "nothing answers there")
	reloaded(h)


func test_none_of_the_commands_does_anything_yet() -> void:
	var h: GameHost = at(5)
	for place: String in ["garage", "clinic"]:
		go(h, place)
		var before: Dictionary = _saved(h)
		for command: NetCommand in [WriteSlipsCommand.new(["a"]), SetGuardCommand.new("k_rec", true, []), UndoUpdateCommand.new("k_rec"), PlanUpdatesCommand.new(["clinic"], h._sim.firm.day + 1, "02:00"),
				PcPowerCommand.new("k_rec", false), NightDriveCommand.new("clinic"), WipePcCommand.new("k_rec"), PutBackCommand.new("k_rec", 1, h._sim.firm.day), PutCandleCommand.new("lamp")]:
			var again: NetCommand = NetCommand.from_dict(JSON.parse_string(JSON.stringify(command.to_dict())))
			check(again != null and JSON.stringify(again.to_dict()) == JSON.stringify(command.to_dict()), command.type_name() + " can be sent")
			var reply: Dictionary = h.submit(command)
			check(not bool(reply["ok"]) and str(reply["text"]).contains(" "), "%s is refused at the %s: %s" % [command.type_name(), place, reply["text"]])
		same(_saved(h), before, "at the %s" % place)


func test_what_cannot_be_is_not_loaded() -> void:
	var h: GameHost = at(5)
	var good: Dictionary = _saved(h)
	check(host().load_save(good.duplicate(true)), "as it is it loads")
	# [the device, what is set on it]
	for one: Array in [["k_rec", {"guard": {"on": true, "open": []}}], ["k_rec", {"guard": {"on": false}}], ["k_rec", {"guard": {"on": false, "open": [{"proto": "tcp", "port": 80, "from": "the moon"}]}}],
			["k_rec", {"guard": {"on": false, "open": [{"proto": "tcp", "port": 70000, "from": "any"}]}}], ["k_rec", {"ill": true}], ["k_rec", {"patch": 3}]]:
		var bad: Dictionary = good.duplicate(true)
		(bad["devices"][one[0]] as Dictionary).merge(one[1], true)
		check(not host().load_save(bad), "%s with %s" % one)
	for night: Dictionary in [{"state": "there"}, NightGuest.SHAPE.duplicate(true), NightGuest.SHAPE.merged({"state": "asleep"}, true), NightGuest.SHAPE.merged({"state": "there", "off": ["pc1"]}, true)]:
		var bad: Dictionary = good.duplicate(true)
		bad["firm"]["care"]["night"] = night
		check(not host().load_save(bad), "a night that is %s" % str(night))


## Whoever has come further is never shut out by a switch.
func test_loading_does_not_ask_the_switches() -> void:
	var h: GameHost = at(5)
	_night(h)
	var rec: NetworkSim.SimDevice = h._sim.dev("k_rec")
	rec.patch = 2
	rec.guard = {"on": true, "open": [{"proto": "tcp", "port": 8400, "from": "near"}]}
	rec.ill = true
	Care.forced_c2 = 0
	check(not Care.is_c2_open(), "it is off")
	var after: GameHost = reloaded(h)
	Care.forced_c2 = -1
	equal([after._sim.dev("k_rec").guard, after._sim.dev("k_rec").ill], [rec.guard, true], "it is all there")
