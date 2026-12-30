extends "res://tests/case_care_c2.gd"
## The night somebody calls from the clinic, for every way the player can have left it. What is expected is worked out here from the settings, and
## never asked of NightGuest.
##
## There are 1,944 nights: the update on two computers, a firewall, how the X-ray computer is shut in, whether the street gets to it, the kind of copy, and our
## server's page. Every eleventh of them is played, and all with MSP_FULL_NIGHT=1. NIGHT_PART=2/4 takes the second quarter of those that are to be played.

const YES := 1
const WAITS := 2
const OPEN_445 := 2
const HALF := 1
const NOT := 2
const COPIES: PackedStringArray = ["disk1", "disk2", "copy_one", "copy_many", "copy_treat", "viktor"]
const DIGITS: PackedInt32Array = [3, 3, 3, 3, 2, 6, 2]
const ORDERS_OF: Array = [["wipe", "update", "connect"], ["wipe", "connect", "update"], ["update", "wipe", "connect"], ["update", "connect", "wipe"], ["connect", "wipe", "update"], ["connect", "update", "wipe"]]
const CLINIC_IP := "203.0.113.71"
const STRANGER := "192.0.2.213"
const VM_IP := "192.168.10.20"

static var _bases: Dictionary = {}


## {"rec", "treat", "guard", "xray", "street", "copy", "page"} for this number.
func _night_of(index: int) -> Dictionary:
	var out: Dictionary = {}
	var names: PackedStringArray = ["rec", "treat", "guard", "xray", "street", "copy", "page"]
	for at_digit: int in DIGITS.size():
		out[names[at_digit]] = index % DIGITS[at_digit]
		@warning_ignore("integer_division")
		index = index / DIGITS[at_digit]
	return out


func _is_treat_ill(d: Dictionary) -> bool:
	return not (int(d["treat"]) == YES and int(d["guard"]) == 0)


func _is_xray_ill(d: Dictionary) -> bool:
	return int(d["street"]) == 1 or int(d["xray"]) == NOT or (int(d["xray"]) == HALF and _is_treat_ill(d))


func _expected(d: Dictionary) -> Array:
	var out: Array = ["k_rec"]
	if _is_treat_ill(d):
		out.append("k_treat")
	if _is_xray_ill(d):
		out.append("k_xray")
	return out


## Whether the copy can be opened before two o'clock.
func _is_good(d: Dictionary) -> bool:
	match COPIES[int(d["copy"])]:
		"disk2":
			return true
		"copy_treat":
			return not _is_treat_ill(d)
		"copy_one", "copy_many":
			return int(d["page"]) == 0
	return false


# ---------------------------------------------------------------------------
# The clinic as it was that Friday

## A rule as the router keeps it, without driving there.
func put_rule(h: GameHost, id: String, raw: Dictionary) -> void:
	var router_now: NetworkSim.SimDevice = h._sim.dev(id)
	var one: Dictionary = FirewallRule.tidy(raw)
	one["id"] = router_now.next_rule_id
	router_now.next_rule_id += 1
	router_now.rules.append(one)


## The server's own page, open to anybody or to nobody.
func _set_page(h: GameHost, is_open: bool) -> void:
	var gate: NetworkSim.SimDevice = h._sim.dev("router5")
	var page: int = h._sim.hosting.service_port("page")
	gate.rules = gate.rules.filter(func(one: Dictionary) -> bool: return not OutWork._is_for_the_page(h._sim, one, page))
	if is_open:
		put_rule(h, "router5", rule(page, Ip.to_text(h._sim.port_address(NetworkSim.SERVER_PORT))))


## One of the twelve: how the X-ray computer is shut in, the street, and the page. There is a machine for the clinic on our server in all of them.
func _base(xray: int, street: int, page: int) -> GameHost:
	var key: String = "%d%d%d" % [xray, street, page]
	if not _bases.has(key):
		var h: GameHost = at("night")
		go(h, "garage")
		var vm: String = str(does(h, CreateMachineCommand.new("Tandkopior", 128, 20, "barkbat", VM_IP, "255.255.255.0", "192.168.10.1", "clinic"))["machine_id"])
		does(h, SetMachinePowerCommand.new(vm, true))
		put_rule(h, "router5", rule(2200, VM_IP, {"to_port": 22, "from": CLINIC_IP}))
		_set_page(h, page == 1)
		if xray == HALF:
			put_rule(h, "k_r5", rule(445, "192.168.77.20", {"from": address(h, "k_treat")}))
		elif xray == NOT:
			put_rule(h, "k_r5", rule(445, "192.168.77.20"))
		if street == 1:
			var path: Array[String] = way_in(h)
			path.erase("k_r5")
			path.append("k_r5")
			# Each router passes it on to the outside of the next one.
			for at_router: int in path.size() - 1:
				put_rule(h, path[at_router], rule(5900, Ip.to_text(h._sim.port_address(path[at_router + 1] + "/" + NetworkSim.WAN))))
			put_rule(h, "k_r5", rule(5900, "192.168.77.20", {"from": STRANGER}))
		settled(h)
		equal(not (Care.found(h._sim)["street"] as Array).is_empty(), street == 1, "the street in %s" % key)
		check(bool(CopyWork.knock(h._sim, vm)["ok"]), "the machine is reached: %s" % CopyWork.knock(h._sim, vm)["text"])
		_bases[key] = {"save": JSON.stringify(h.to_save()), "vm": vm}
	var out: GameHost = host()
	check(out.load_save(JSON.parse_string(_bases[key]["save"]) as Dictionary), "base %s loads" % key)
	return out


func _vm() -> String:
	return str((_bases.values()[0] as Dictionary)["vm"])


## One way to copy, as it has been for a while.
func give_copy(h: GameHost, kind: String, id: int = 1) -> void:
	var facts: Dictionary = Care.value("copies")[kind]
	var today: int = h._sim.firm.day
	var kept: Array = []
	for back: int in range(mini(5, int(facts["keeps"])) - 1, -1, -1):
		kept.append(today - back)
	var one: Dictionary = Care.blank_copy()
	one.merge({"id": id, "kind": kind, "from": "k_rec", "to": _vm() if str(facts["to"]) == "machine" else str(facts["to"]), "at": str(facts["at"]), "keeps": int(facts["keeps"]),
			"since": today - 10, "nights": kept, "tried_back": today - 4}, true)
	care_of(h).copies.append(one)
	care_of(h).next_copy = id + 1
	care_of(h).evenings = "night"
	if kind == "viktor":
		care_of(h).note_said(CopyWork.GONE.get_slice("/", 0), CopyWork.GONE.get_slice("/", 1))


func set_up(d: Dictionary) -> GameHost:
	var h: GameHost = _base(int(d["xray"]), int(d["street"]), int(d["page"]))
	for one: Array in [["k_rec", int(d["rec"])], ["k_treat", int(d["treat"])]]:
		var pc_now: NetworkSim.SimDevice = h._sim.dev(one[0])
		pc_now.patch = 0 if int(one[1]) == 0 else 2
		pc_now.restart = int(one[1]) == WAITS
	h._sim.dev("k_rec").guard = {"on": int(d["rec"]) == YES, "open": [JOURNAL]}
	# No command gives a firewall without the update. It changes nothing.
	h._sim.dev("k_treat").guard = {"on": int(d["guard"]) != 1, "open": [SHARES] if int(d["guard"]) == OPEN_445 else []}
	care_of(h).copies = []
	give_copy(h, COPIES[int(d["copy"])])
	settled(h)
	return h


## What the copy holds that can be opened, asked of the list itself.
func good(h: GameHost, at_copy: int = 0) -> Array:
	var one: Dictionary = care_of(h).copies[at_copy]
	return (one["nights"] as Array).filter(func(day: int) -> bool: return not (one["bad"] as Array).has(day))


func pass_two(h: GameHost) -> void:
	h._sim.firm.clock = maxi(h._sim.firm.clock, 1561)
	h._sim.after_command("ping")


# ---------------------------------------------------------------------------
# The matrix

func test_how_many_there_are() -> void:
	var treat: int = 0
	var xray: int = 0
	var seen: Dictionary = {}
	for index: int in 1944:
		var d: Dictionary = _night_of(index)
		seen[JSON.stringify(d)] = true
		treat += int(_is_treat_ill(d))
		xray += int(_is_xray_ill(d))
	equal([seen.size(), treat, xray], [1944, 1728, 1584], "all of them, the treatment room and the X-ray computer")


func test_the_nights() -> void:
	var full: bool = OS.get_environment("MSP_FULL_NIGHT") == "1"
	var part: PackedStringArray = OS.get_environment("NIGHT_PART").split("/")
	var place: int = part[0].to_int() - 1 if part.size() == 2 else 0
	var parts: int = maxi(1, part[1].to_int()) if part.size() == 2 else 1
	var played: int = 0
	var number: int = -1
	for index: int in 1944:
		if not full and index % 11 != 3:
			continue
		number += 1
		if number % parts != place:
			continue
		_play(index, _night_of(index), number % 8 == 0)
		played += 1
		if failures.size() > 12:
			break
	print("        %d nights" % played)


func _play(index: int, d: Dictionary, to_the_end: bool) -> void:
	var label: String = "night %d %s" % [index, str(d)]
	var h: GameHost = set_up(d)
	NightGuest.begin(h._sim)
	equal(ill(h), _expected(d), label + ": who has it")
	equal((night(h)["has"] as Array).size(), _expected(d).size(), label + ": each once")
	equal(not good(h).is_empty(), _is_good(d), label + ": the copy")
	refused(h.submit(EndDayCommand.new()), "SOMEBODY_WAITS", label)
	drive_there(h)
	var by_cable: bool = index % 2 == 0
	hold(h, by_cable)
	equal([night(h)["state"], ill(h)], [NightGuest.HELD, _expected(d)], label + ": held")
	check(bool(NightGuest.check_home(h._sim)["ok"]), label + ": the player can go home")
	pass_two(h)
	equal(not good(h).is_empty(), _is_good(d), label + ": the copy after two")
	for op: String in ORDERS_OF[index % 6]:
		_do_all(h, op)
		check(ill(h).all(func(id: String) -> bool: return (night(h)["has"] as Array).any(func(one: Dictionary) -> bool: return str(one["device"]) == id)), label + ": what has it is on the list after " + op)
	# Whatever was done first, this ends it.
	hold(h, by_cable)
	for op: String in ["wipe", "connect", "update"]:
		_do_all(h, op)
	equal(ill(h).filter(func(id: String) -> bool: return id != "k_xray"), [], label + ": nobody has it any more")
	_put_back(h, label)
	equal(night(h)["state"], NightGuest.OVER, label + ": it is over: %s, %s" % [str(night(h)["records"]), str(OutWork.works(h._sim))])
	if to_the_end:
		_monday(h, label)


## Each of the two that are the clinic's own. What cannot be done now is refused, and that is no fault.
func _do_all(h: GameHost, op: String) -> void:
	for id: String in ["k_rec", "k_treat"]:
		match op:
			"wipe":
				if h._sim.dev(id).ill:
					does(h, WipePcCommand.new(id))
			"update":
				if bool(h.submit(InstallUpdateCommand.new(id))["ok"]) or h._sim.dev(id).restart:
					h.submit(RestartPcCommand.new(id))
				if id == "k_rec":
					h.submit(SetGuardCommand.new(id, true, [JOURNAL]))
			"connect":
				if (night(h)["off"] as Array).has(id):
					does(h, PcPowerCommand.new(id, true))
				for ends: Array in night(h)["cables"]:
					if (ends as Array).has(id + "/eth0") and h._sim.peer_of(id + "/eth0") == "":
						cable(h, ends[0], ends[1])


func _put_back(h: GameHost, label: String) -> void:
	if str(night(h)["records"]) == NightGuest.BACK:
		return
	var best: Dictionary = {}
	for one: Dictionary in c(h)["night"]["nights"]:
		if bool(one["good"]) and (best.is_empty() or int(one["night"]) > int(best["night"])):
			best = one
	if not best.is_empty():
		var reply: Dictionary = h.submit(PutBackCommand.new("k_rec", int(best["copy_id"]), int(best["night"])))
		var guard: Dictionary = h._sim.dev("k_treat").guard
		# A firewall that lets nothing in also keeps a copy that lies there from being fetched: it says so, and the port is opened.
		if not bool(reply["ok"]) and str(best["kind"]) == "copy_treat" and bool(guard["on"]) and not (guard["open"] as Array).has(SHARES):
			does(h, SetGuardCommand.new("k_treat", true, [SHARES]))
			reply = h.submit(PutBackCommand.new("k_rec", int(best["copy_id"]), int(best["night"])))
		check(bool(reply["ok"]), "%s: put back %s: %s" % [label, str(best), reply["text"]])


func _monday(h: GameHost, label: String) -> void:
	end_day(h)
	check(care_of(h).is_done("night"), label + ": it has been")
	equal(ill(h), [], label + ": Corvane has been there")
	come_to(h, "monday")
	equal(GameDate.weekday_of(h._sim.firm.day), 0, label + ": a Monday")
	for one: Dictionary in care_of(h).copies:
		check((one["bad"] as Array).is_empty() and (one["nights"] as Array).all(func(day: int) -> bool: return (one["nights"] as Array).count(day) == 1), label + ": the copies are sound")
	reloaded(h)


# ---------------------------------------------------------------------------
# The copy at two o'clock

func _plain(copy: String, more: Dictionary = {}) -> Dictionary:
	return {"rec": YES, "treat": YES, "guard": 0, "xray": 0, "street": 0, "copy": COPIES.find(copy), "page": 0}.merged(more, true)


func called(d: Dictionary) -> GameHost:
	var h: GameHost = set_up(d)
	called_out(h)
	return h


func test_two_o_clock_with_the_computer_still_on() -> void:
	for one: Array in [["copy_one", false], ["copy_many", true]]:
		var h: GameHost = called(_plain(one[0]))
		check(not good(h).is_empty(), "%s before two" % one[0])
		pass_two(h)
		equal(not good(h).is_empty(), one[1], "%s after two" % one[0])
		var kept: Array = (care_of(h).copies[0]["nights"] as Array).duplicate()
		pass_two(h)
		equal(care_of(h).copies[0]["nights"], kept, "it runs once")
		hold(h)
		end_day(h)
		equal(care_of(h).copies[0]["nights"], kept, "and not again in the morning")


## Whoever goes home at ten to two has it run all the same, and a cable that was out then saves the copy.
func test_leaving_before_two() -> void:
	for by_cable: bool in [true, false]:
		var h: GameHost = called(_plain("copy_one"))
		hold(h, by_cable)
		h._sim.firm.clock = 1550
		end_day(h)
		check(not good(h).is_empty(), "the copy is still good: %s" % str(care_of(h).copies[0]))
		equal(int(night(h)["copy_day"]), h._sim.firm.day, "its hour has been")


func test_no_copy_at_all() -> void:
	var h: GameHost = set_up(_plain("disk1"))
	care_of(h).copies = []
	called_out(h)
	hold(h)
	does(h, WipePcCommand.new("k_rec"))
	equal(c(h)["night"]["nights"], [{"copy_id": 0, "kind": "old", "night": CopyWork.old_day(), "good": true}], "there is the disk from 2006")
	equal(night(h)["state"], NightGuest.CLEAN, "and it is not over without it")
	does(h, PutBackCommand.new("k_rec", 0, CopyWork.old_day()))
	equal(c(h)["night"]["outcome"], "old", "two years are gone")


## Whoever takes the disk from the drawer although there is something newer is told, and can still change it or go home.
func test_the_old_disk_by_mistake() -> void:
	var h: GameHost = called(_plain("copy_many"))
	hold(h)
	does(h, WipePcCommand.new("k_rec"))
	does(h, PutBackCommand.new("k_rec", 0, CopyWork.old_day()))
	var told: Dictionary = GuideCareC2._newer_copy(h.get_state())
	check(not told.is_empty(), "there is a newer one to tell about")
	check(bool(c(h)["night"]["home"]["ok"]), "nobody is kept there for it")
	does(h, PutBackCommand.new("k_rec", int(told["copy_id"]), int(told["night"])))
	check(str(c(h)["night"]["outcome"]) != "old", "the newer one can go back on top of it")
	equal(GuideCareC2._newer_copy(h.get_state()), {}, "and nothing more is said")


func test_two_copies() -> void:
	var h: GameHost = set_up(_plain("disk1"))
	give_copy(h, "disk2", 2)
	called_out(h)
	hold(h)
	does(h, WipePcCommand.new("k_rec"))
	var locked: Dictionary = h.submit(PutBackCommand.new("k_rec", 1, int(care_of(h).copies[0]["nights"][-1])))
	refused(locked, "BAD_COPY", "the one that sat in the computer", "night")
	does(h, PutBackCommand.new("k_rec", 2, int(good(h, 1)[-1])))
	equal([night(h)["state"], c(h)["night"]["outcome"]], [NightGuest.OVER, "friday"], "only the Friday is missing")
	refused(h.submit(PutBackCommand.new("k_rec", 2, int(good(h, 1)[-1]))), "ALREADY", "the same again")


# ---------------------------------------------------------------------------
# What the player does

func test_the_cable_and_the_switch_are_the_same() -> void:
	for id: String in Care.CLINIC_PCS:
		var found: Array = []
		for by_cable: bool in [true, false]:
			var h: GameHost = called(_plain("copy_treat", {"treat": 0, "xray": NOT}))
			if by_cable:
				unplug(h, id + "/eth0")
			else:
				does(h, PcPowerCommand.new(id, false))
			var state: Dictionary = c(h)["night"]
			found.append([ill(h), state["pairs"], state["busy"], good(h), state["state"]])
		equal(found[0], found[1], id)


func test_connected_again_it_has_it_again() -> void:
	var h: GameHost = called(_plain("disk2", {"treat": 0}))
	equal(ill(h), ["k_rec", "k_treat"], "both")
	does(h, WipePcCommand.new("k_rec"))
	equal(ill(h), ["k_rec", "k_treat"], "the other one was still there")
	does(h, PcPowerCommand.new("k_treat", false))
	does(h, WipePcCommand.new("k_rec"))
	equal(ill(h), ["k_treat"], "now it stays clean")
	does(h, PcPowerCommand.new("k_treat", true))
	equal([ill(h), night(h)["state"]], [["k_rec", "k_treat"], NightGuest.THERE], "until that one is on again")


func test_what_is_refused() -> void:
	var h: GameHost = called(_plain("disk2", {"treat": 0, "xray": NOT}))
	var home: Dictionary = h.submit(EndDayCommand.new())
	refused(home, "STILL_REACHES", "while it goes on")
	check(str(home["text"]).begins_with("The ") and not str(home["text"]).contains("{"), str(home["text"]))
	refused(h.submit(WipePcCommand.new("k_xray")), "NOT_ALLOWED", "Corvane's", "device_id")
	refused(h.submit(PcPowerCommand.new("k_switch", false)), "NOT_HERE", "no computer", "device_id")
	refused(h.submit(PcPowerCommand.new("k_rec", true)), "ALREADY", "it is on")
	refused(h.submit(PutBackCommand.new("k_rec", 1, h._sim.firm.day - 1)), "STILL_ILL", "it would be locked at once")
	refused(h.submit(NightDriveCommand.new("churchyard")), "NOT_NOW", "nothing is done yet", "to")
	hold(h)
	refused(h.submit(PcPowerCommand.new("k_rec", false)), "ALREADY", "it is off")
	refused(h.submit(PutBackCommand.new("k_rec", 1, h._sim.firm.day - 1)), "NO_POWER", "it is off")
	refused(h.submit(PutCandleCommand.new("low")), "NOT_YET", "there is no candle here")
	does(h, WipePcCommand.new("k_rec"))
	refused(h.submit(WipePcCommand.new("k_rec")), "NOTHING_WRONG", "it is clean", "device_id")
	refused(h.submit(PutBackCommand.new("k_rec", 1, 3)), "NO_SUCH_COPY", "no such night", "night")


func test_the_morning_at_the_churchyard() -> void:
	var h: GameHost = called(_plain("disk2"))
	hold(h)
	does(h, WipePcCommand.new("k_rec"))
	_put_back(h, "the disk in the bag")
	_do_all(h, "connect")
	equal(night(h)["state"], NightGuest.OVER, "all is in order")
	does(h, NightDriveCommand.new("churchyard"))
	equal([c(h)["night"]["state"], firm(h)["clock"]], [NightGuest.DAWN, 1860], "seven in the morning")
	refused(h.submit(PutCandleCommand.new("roof")), "BAD_VALUE", "no such place", "spot")
	does(h, PutCandleCommand.new("low"))
	refused(h.submit(PutCandleCommand.new("iron")), "ALREADY", "there is one candle")
	h = reloaded(h)
	end_day(h)
	var after: Dictionary = c(h)["night"]
	equal([after["state"], after["outcome"], after["has"]], ["", "friday", []], "it has been")


# ---------------------------------------------------------------------------
# When it comes

func test_it_waits_until_the_clinic_works() -> void:
	var h: GameHost = at("night")
	equal(GameDate.weekday_of(h._sim.firm.day), 4, "a Friday")
	check(NightGuest.is_due(h._sim), "it comes tonight")
	h._sim.dev("k_rec").guard = {"on": true, "open": []}
	settled(h)
	check(not NightGuest.is_due(h._sim), "not when the records do not open")
	h._sim.dev("k_rec").guard = {"on": true, "open": [JOURNAL]}
	settled(h)
	h._sim.firm.day += 1
	check(not NightGuest.is_due(h._sim), "and not on a Saturday")


func test_the_same_night_twice() -> void:
	var saves: Array = []
	for _time: int in 2:
		var h: GameHost = called(_plain("copy_many", {"treat": WAITS, "xray": HALF}))
		pass_two(h)
		saves.append(JSON.stringify(h.to_save()))
	equal(saves[0], saves[1], "nothing is drawn by chance")


## Every visit on the list that is not on or before the day of the copy.
func _too_late(rows: Array, copied: int) -> Array:
	return rows.filter(func(row: Array) -> bool: return SickListWindow.day_of(str(row[2])) > copied)


## The disk from 2006 cannot know who came in 2007. A copy from this autumn does.
func test_the_list_is_as_old_as_the_copy() -> void:
	var words: Dictionary = OutWork.read_file("res://data/night_words.json")["sick_list"]
	var all: Array = words["rows"]
	var h: GameHost = set_up(_plain("disk1"))
	care_of(h).copies = []
	called_out(h)
	hold(h)
	does(h, WipePcCommand.new("k_rec"))
	equal(LampsPlay.copied_on(c(h)["night"]), SickListWindow.TODAY, "nothing has come back yet")
	does(h, PutBackCommand.new("k_rec", 0, CopyWork.old_day()))
	var copied: int = LampsPlay.copied_on(c(h)["night"])
	equal(copied, CopyWork.old_day(), "the disk from 2006")
	var old: Array = SickListWindow.rows_at(all, copied, SickListWindow.known_visits(words, c(h)))
	equal([old.size(), _too_late(old, copied)], [all.size(), []], "nobody has been there after it")
	for i: int in old.size():
		equal([old[i][0], old[i][1]], [all[i][0], all[i][1]], "the same people")
		check(GameDate.is_working_day(SickListWindow.day_of(old[i][2])), "%s was there on a working day: %s" % [old[i][0], old[i][2]])
		if str(old[i][0]) == "Norrby, Elin":
			check(" ".join(PackedStringArray(Care.words()["pages"]["patient"]["lines_old"])).contains(str(old[i][2])), "her page says the same day")
	check(SickListWindow.foot_at(str(words["foot"]), old.size(), copied).contains("1 688 patients"), "and there were fewer of them")


func test_a_copy_from_this_autumn_has_everybody() -> void:
	var words: Dictionary = OutWork.read_file("res://data/night_words.json")["sick_list"]
	var h: GameHost = set_up(_plain("disk1"))
	give_copy(h, "disk2", 2)
	called_out(h)
	hold(h)
	does(h, WipePcCommand.new("k_rec"))
	var day: int = int(good(h, 1)[-1])
	does(h, PutBackCommand.new("k_rec", 2, day))
	equal(LampsPlay.copied_on(c(h)["night"]), day, "the day of the copy")
	equal(SickListWindow.rows_at(words["rows"], day, SickListWindow.known_visits(words, c(h))), words["rows"], "every visit is as it was")
	check(SickListWindow.foot_at(str(words["foot"]), 68, day).contains("1 914 patients"), "and everybody is in it")


func _elin(words: Dictionary, copied: int, care: Dictionary) -> String:
	for row: Array in SickListWindow.rows_at(words["rows"], copied, SickListWindow.known_visits(words, care)):
		if str(row[0]) == "Norrby, Elin":
			return str(row[2])
	return ""


## Her page says that she was there in September. A copy from after that knows of it, and one from before it does not.
func test_elins_visit_in_september_is_in_the_copies_after_it() -> void:
	var words: Dictionary = OutWork.read_file("res://data/night_words.json")["sick_list"]
	var care: Dictionary = {"old_page": GameDate.day_of(2008, 9, 22), "day": 0}
	var visit: int = CopyWork.last_visit(care)
	equal(SickListWindow.date_text(visit), "17 September 2008", "what her page says")
	for one: Array in [[visit - 1, "9 August 2006"], [visit, "17 September 2008"], [GameDate.day_of(2008, 10, 1), "17 September 2008"], [GameDate.day_of(2008, 10, 13), "17 September 2008"],
			[GameDate.day_of(2008, 10, 14), "14 October 2008"], [SickListWindow.TODAY, "14 October 2008"], [CopyWork.old_day(), "9 August 2006"]]:
		equal(_elin(words, one[0], care), one[1], "a copy from day %d" % one[0])
	equal(_elin(words, GameDate.day_of(2008, 10, 1), {}), "9 August 2006", "with nothing known of the page")


## Copies counts the same patients as the list does, in its window and when a copy is made, that night and after it.
func test_copies_counts_the_patients_that_are_there() -> void:
	for one: Array in [["disk1", CopyWork.OLD, 1688, "1 688"], ["disk2", 2, 1914, "1 914"]]:
		var h: GameHost = set_up(_plain("disk1"))
		check(CareWindow.records_line(c(h)["night"]).contains("1 914 patients, 3.6 GB"), "before the night: " + CareWindow.records_line(c(h)["night"]))
		care_of(h).copies = []
		give_copy(h, one[0], 2)
		called_out(h)
		hold(h)
		var from: int = int(good(h)[-1]) if int(one[1]) != CopyWork.OLD else CopyWork.old_day()
		does(h, WipePcCommand.new("k_rec"))
		check(not CopyWork.is_from_old(c(h)["night"]), "nothing is back yet")
		does(h, PutBackCommand.new("k_rec", one[1], from))
		var line: String = CareWindow.records_line(c(h)["night"])
		check(line.contains(str(one[3]) + " patients") and not line.contains("{"), "the window: " + line)
		equal(line.contains("GB"), int(one[1]) != CopyWork.OLD, "a size is only given for the records of today")
		equal(does(h, CopyNowCommand.new(2))["patients"], one[2], "a new copy")
		h = reloaded(h)
		equal(CopyWork.patients(c(h)["night"]), one[2], "after loading")
		care_of(h).night["state"] = NightGuest.PAST
		equal([c(h)["night"]["state"], CopyWork.patients(c(h)["night"])], ["", one[2]], "and when the night is over")


## Elin Norrby's page in use is as old as the records it is a part of, and so is a page from a copy that was made of them.
func test_elins_page_is_as_old_as_the_records() -> void:
	for one: Array in [["disk1", CopyWork.OLD, true], ["disk2", 2, false]]:
		var h: GameHost = set_up(_plain("disk1"))
		check(not PatientWindow.is_old_page(c(h), {}), "before the night she is thirteen")
		care_of(h).copies = []
		give_copy(h, one[0], 2)
		called_out(h)
		hold(h)
		var from: int = int(good(h)[-1]) if int(one[1]) != CopyWork.OLD else CopyWork.old_day()
		does(h, WipePcCommand.new("k_rec"))
		does(h, PutBackCommand.new("k_rec", one[1], from))
		h = reloaded(h)
		var today: int = int(firm(h)["day"])
		equal(PatientWindow.is_old_page(c(h), {}), one[2], "%s: the page in use" % one[0])
		equal(PatientWindow.is_old_page(c(h), {}), CopyWork.patients(c(h)["night"]) == 1688, "%s: the same as Copies counts" % one[0])
		equal(PatientWindow.is_old_page(c(h), {"night": today + 3, "old": false}), one[2], "%s: a copy made after it" % one[0])
		check(not PatientWindow.is_old_page(c(h), {"night": int(c(h)["night"]["day"]) - 3, "old": false}), "%s: one from before that night" % one[0])
		check(PatientWindow.is_old_page(c(h), {"night": CopyWork.old_day(), "old": true}), "%s: the disk from the drawer" % one[0])
