extends "res://tests/case_care.gd"
## Base for the tests of what comes after the three papers. at("fix"), at("rest"), at("night") and at("monday") give a host on the evening that has
## just come, with what came before it done. at("night") is the Friday, before anybody has called. at(1) to at(5) are as before.

const LATER: PackedStringArray = ["fix", "rest", "night", "monday"]
const JOURNAL: Dictionary = {"proto": "tcp", "port": 8400, "from": "near"}
const SHARES: Dictionary = {"proto": "tcp", "port": 445, "from": "near"}
const ORDERS: Dictionary = {"proto": "tcp", "port": 5150, "from": "near"}


func opened(who: String = "nobody") -> void:
	super(who)
	Care.forced_c2 = 1
	Care.forced_c3 = 0
	ZebDays.forced = 0


func at(evening: Variant, who: String = "nobody") -> GameHost:
	if evening is int:
		return super(evening, who)
	opened(who)
	var key: String = "%s_%s" % [who, evening]
	if not _kept.has(key):
		var place: int = LATER.find(str(evening))
		var h: GameHost = at(5, who) if place == 0 else at(LATER[place - 1], who)
		call("finish_" + ("papers" if place == 0 else LATER[place - 1]), h)
		come_to(h, str(evening))
		_kept[key] = JSON.stringify(h.to_save())
	var out: GameHost = host()
	check(out.load_save(JSON.parse_string(_kept[key]) as Dictionary), "%s loads" % evening)
	return out


## A new day, from home: a day has only room for so many errands.
func _next_day(h: GameHost) -> void:
	go(h, "garage")
	end_day(h)


func paper_state(h: GameHost, id: String) -> String:
	for one: Dictionary in firm(h)["errands"]["papers"]:
		if str(one["id"]) == id:
			return str(one["state"])
	return ""


func finish_papers(h: GameHost) -> void:
	for one: Dictionary in (device(h, "router5")["rules"] as Array).duplicate():
		if int(one["port"]) == 22 and str(one["from"]) != "any":
			does(h, RemoveRuleCommand.new("router5", int(one["id"])))
	_next_day(h)
	go(h, "mill")
	does(h, InstallUpdateCommand.new("m_saw"))
	does(h, RestartPcCommand.new("m_saw"))
	_next_day(h)
	go(h, "school")
	var was: Dictionary = c(h)["school"]
	does(h, SetDhcpCommand.new("s_box", true, str(was["before_first"]), str(was["before_last"])))
	let_one_ask(h)
	does(h, SetPasswordCommand.new("s_box"))
	go(h, "garage")
	equal([paper_state(h, "care_school"), paper_state(h, "care_mill"), paper_state(h, "care_tomas")], ["done", "done", "done"], "the three papers")
	check(care_of(h).is_done("papers"), "and the evening with them")


## The update and its firewall, as they are after a restart, without going there.
func patch_up(h: GameHost, id: String, open: Array = []) -> void:
	var pc_now: NetworkSim.SimDevice = h._sim.dev(id)
	pc_now.patch = 2
	pc_now.restart = false
	pc_now.guard = {"on": true, "open": open.duplicate(true)}


func settled(h: GameHost) -> void:
	h._sim._settle()
	h._sim.after_command("set_guard")


func finish_fix(h: GameHost) -> void:
	patch_up(h, "k_rec", [JOURNAL])
	patch_up(h, "k_treat", [SHARES])
	settled(h)
	check(care_of(h).is_done("fix"), "both have the update and the records open: %s" % str(OutWork.works(h._sim)))


func finish_rest(h: GameHost) -> void:
	for place: String in ["mill", "school"]:
		for id: String in UpdatePlan.at_place(h._sim, place):
			patch_up(h, id, [ORDERS] if id == "m_pc" else [])
	settled(h)
	check(care_of(h).is_done("rest"), "all of them have the update")
	equal([paper_state(h, "rest_mill"), paper_state(h, "rest_school")], ["done", "done"], "and the papers are done")


func night(h: GameHost) -> Dictionary:
	return care_of(h).night


## The player goes home on the Friday, somebody calls, and the player drives there.
func called_out(h: GameHost) -> void:
	go(h, "garage")
	var out: Dictionary = end_day(h)
	check((out["events"] as Array).any(func(one: Dictionary) -> bool: return str(one["type"]) == "night_phone"), "somebody calls: %s" % str(out))
	drive_there(h)


func drive_there(h: GameHost) -> void:
	does(h, AnswerPhoneCommand.new("come"))
	does(h, NightDriveCommand.new("clinic"))


func ill(h: GameHost) -> Array:
	return Array(Care.CLINIC_PCS).filter(func(id: String) -> bool: return h._sim.dev(id).ill)


## Whoever has it reaches nobody.
func hold(h: GameHost, by_cable: bool = false) -> void:
	for id: String in ill(h):
		if by_cable and h._sim.peer_of(id + "/eth0") != "":
			check(bool(unplug(h, id + "/eth0")["ok"]), "the cable of %s" % id)
		elif not by_cable and not (night(h)["off"] as Array).has(id):
			does(h, PcPowerCommand.new(id, false))


## Goes home as soon as it is held, and lets the others do the rest.
func finish_night(h: GameHost) -> void:
	called_out(h)
	hold(h)
	for _day: int in 4:
		if not care_of(h).is_done("night"):
			end_day(h)
	check(care_of(h).is_done("night"), "the week-end is over: %s" % str(night(h).get("state", "")))
