extends "res://tests/case_sawmill.gd"
## Base for the tests of the day with three papers, the school and the first employee. It starts from a firm that has been played
## from the night without power until the storm at the sawmill is over.

static var _ready_save: String = ""
## Evenings that many tests begin from: {name: save}. Each of them takes a while to play to.
static var _kept: Dictionary = {}


## The runner keeps what a test has set for the files after it.
func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		WalkIn.forced = -1


## The evening before anything of it.
func firm_ready(money: Array = []) -> GameHost:
	if _ready_save == "":
		var h: GameHost = shown_round()
		fetch(h, "fibre_set")
		put_up(h, "fibre_set")
		does(h, DisconnectCableCommand.new(cable_in(h, "m_saw/eth0"), "m_saw/eth0"))
		does(h, YardPlugCommand.new("office", ""))
		for pair: Array in [["m_fo/fibre", "m_fs/fibre"], ["m_office/6", "m_fo/lan"], ["m_fs/lan", "m_saw/eth0"]]:
			join(h, pair[0], pair[1])
		to_the_money(h, "fibre")
		# The storm has nothing to follow, and Rolf only rings to say so.
		does(h, AnswerPhoneCommand.new(MillTalk.phone_says(h.get_state())[-1]))
		check(int(mill(h)["sent_on"]) >= 0, "he has given our number to the school")
		_ready_save = JSON.stringify(h.to_save())
	OutWork.forced = 1
	MillWork.forced = 1
	Errands.forced = 1
	Staff.forced = 0  # the way the game is. What has to do with the note in the window asks for it
	WalkIn.forced = 0  # Barbro comes the evening the school writes. She has tests of her own, and tests/test_thin_days.gd has them both
	var out: GameHost = host()
	check(out.load_save(JSON.parse_string(_ready_save) as Dictionary), "the start loads")
	if not money.is_empty():
		out._sim.firm.money = money[0]
		out._sim.firm.loan = money[1]
	return out


## The game `play` ends in, played once and loaded after that.
func _keep(name: String, play: Callable) -> GameHost:
	if not _kept.has(name):
		_kept[name] = JSON.stringify((play.call() as GameHost).to_save())
	var out: GameHost = host()
	check(out.load_save(JSON.parse_string(_kept[name]) as Dictionary), name + " loads")
	return out


## The three papers hang there.
func begun(money: Array = []) -> GameHost:
	var h: GameHost = firm_ready(money)
	home_until(h, func() -> bool: return firm(h).has("errands"))
	return h


func e(h: GameHost) -> Dictionary:
	return firm(h)["errands"]


func s(h: GameHost) -> Dictionary:
	return firm(h)["school"]


func staff(h: GameHost) -> Dictionary:
	return firm(h)["staff"]


func now(h: GameHost) -> String:
	return Guide.step(h.get_state())


func state_of(h: GameHost, id: String) -> String:
	for one: Dictionary in e(h)["papers"]:
		if str(one["id"]) == id:
			return str(one["state"])
	return ""


func go(h: GameHost, place: String) -> void:
	if str(h.get_state()["place"]["at"]) != place:
		does(h, GoCommand.new(place))


# What each of the three papers comes to.

func do_clinic(h: GameHost, by_phone: bool) -> void:
	if by_phone:
		go(h, "office")
		does(h, RingErrandCommand.new("clinic", "cable"))
	else:
		go(h, "clinic")
		does(h, ConnectCableCommand.new("k_card/eth0", h._sim.firm.errands.pulled[1]))


func do_mill(h: GameHost) -> void:
	go(h, "mill")
	does(h, SetPcAddressCommand.new("m_saw", "192.168.0.20", "255.255.255.0", "192.168.0.1", "198.51.100.53"))


func do_tomas(h: GameHost) -> void:
	go(h, "garage")
	does(h, RingErrandCommand.new("tomas", "number"))
	does(h, AddRuleCommand.new("router5", tomas_rule(h)))


func tomas_rule(h: GameHost) -> Dictionary:
	var rules: Array = device(h, "router5")["rules"]
	for rule: Dictionary in rules:
		if str(rule["from"]) == str(firm(h)["customers"]["tomas"]["home"]):
			var out: Dictionary = rule.duplicate()
			out.erase("id")
			out["port"] = 8730
			out["to_port"] = 0
			return out
	check(false, "Tomas has a rule")
	return {}


## All three are done, on as few days as it takes.
func papers_done(money: Array = []) -> GameHost:
	var h: GameHost = begun(money)
	go(h, "office")
	do_clinic(h, true)
	do_tomas(h)
	do_mill(h)
	go(h, "garage")
	return h


## Agneta has written.
func asked_by_school(money: Array = []) -> GameHost:
	if money.is_empty():
		firm_ready()
		return _keep("asked", func() -> GameHost: return _asked([]))
	return _asked(money)


func _asked(money: Array) -> GameHost:
	var h: GameHost = papers_done(money)
	home_until(h, func() -> bool: return firm(h).has("school"))
	return h


## What Zeb is told when he asks for work on the way. "" leaves his mail lying there.
var zeb_told: String = "not_now"


## The step, when Zeb has had his answer.
func now_with_zeb_told(h: GameHost) -> String:
	if now(h) == "zeb_asks" and zeb_told != "":
		does(h, SettleZebCommand.new(zeb_told))
	return now(h)


func home_until(h: GameHost, reached: Callable) -> Array[String]:
	var seen: Array[String] = []
	now_with_zeb_told(h)
	while not reached.call() and seen.size() < 60:
		go(h, "garage")
		rest(h)
		seen.append(now_with_zeb_told(h))
	check(reached.call(), "it comes: " + str(seen))
	return seen


## Agneta has shown the room and wants somebody at ten.
func daytime(money: Array = []) -> GameHost:
	var h: GameHost = asked_by_school(money)
	go(h, "school")
	for line: String in ["copier", "daytime"]:
		does(h, SayCommand.new("agneta", line))
	go(h, "garage")
	return h


## This one is hired.
func with(who: String, money: Array = []) -> GameHost:
	Staff.forced = 1
	if money.is_empty():
		daytime()
		Staff.forced = 1
		return _keep("with " + who, func() -> GameHost: return _with(who, []))
	return _with(who, money)


func _with(who: String, money: Array) -> GameHost:
	var h: GameHost = daytime(money)
	Staff.forced = 1
	does(h, SayCommand.new("jocke", "ask"))
	go(h, "office")
	does(h, HangNoteCommand.new())
	home_until(h, func() -> bool: return (staff(h)["letters"] as Dictionary).has(who))
	go(h, "office")
	does(h, MeetCommand.new(who))
	does(h, HireCommand.new(who))
	return h


## The paper is written, and the day they go there has come.
func sent(h: GameHost, lines: Array, way: String = "time", value: String = "1440") -> void:
	does(h, WritePaperCommand.new(lines, way, value))
	go(h, "garage")
	home_until(h, func() -> bool: return int(firm(h)["day"]) >= int(s(h)["go_day"]))


func told(h: GameHost) -> Array:
	return (staff(h)["tells"] as Array).map(func(one: Dictionary) -> String: return str(one["id"]))
