extends "res://tests/case_sawmill.gd"
## Somebody who mends it at once and never looks at what the list does, in both jobs: Rolf can be told, he pays, and the player
## can go home. Nothing here looks at the computer in the saw house or at the cable.

const WAYS: PackedStringArray = ["s8_rolf", "s8", "r5", "fibre_set", "router_port"]


## Told at the desk, and home. The guide says what comes next in between.
func _tell_him(h: GameHost, label: String) -> void:
	step(h, "see_list", label + ", advised")
	check(not (mill(h)["looked"] as Array).has("list_stays"), label + ": not watched")
	check(PlaceTalk.choices(h.get_state(), "rolf").any(func(choice: Dictionary) -> bool: return str(choice["id"]) == "finished"), label + ": he can be told")
	does(h, ShowWorkCommand.new("mill"))


func _mend(h: GameHost, way: String) -> void:
	match way:
		"fibre_set":
			glass(h)
		"router_port":
			# The first half goes straight into the router in the office, and his old switch joins it to the other.
			put_up(h, "s8_rolf")
			cut(h)
			join(h, "m_half/1", "m_router/lan3")
			join(h, "m_half/2", "m_saw/eth0")
		_:
			if way != "s8_rolf":
				fetch(h, way)
			put_up(h, way)
			cut(h)
			var box: String = {"s8_rolf": "m_half/", "s8": "m_new/", "r5": "m_r5/lan"}[way]
			halves(h, box + "1", box + "2")
			if way == "r5":
				does(h, SetRouterLanCommand.new("m_r5", "192.168.0.2", "255.255.255.0"))


func test_the_first_job() -> void:
	for way: String in WAYS:
		var h: GameHost = shown_round()
		_mend(h, way)
		_tell_him(h, way)
		step(h, "home_mill", way)
		does(h, GoCommand.new("garage"))
		does(h, InvoiceMillCommand.new())
		for day: int in 14:
			if str(mill(h)["state"]) != "paid":
				rest(h)
		equal(mill(h)["state"], "paid", way + ": he pays")


## Not even told: they drive home, and he sees it in the morning.
func test_home_without_a_word() -> void:
	var h: GameHost = shown_round()
	_mend(h, "s8_rolf")
	does(h, GoCommand.new("garage"))
	rest(h)
	equal(mill(h)["state"], "mended", "he saw it himself")
	step(h, "mill_invoice")


func test_the_job_after_the_storm() -> void:
	var h: GameHost = struck(half)
	pick_up(h)
	does(h, GoCommand.new("mill"))
	does(h, TalkCommand.new("rolf"))
	fetch(h, "s8")
	does(h, SwapDeviceCommand.new(order_of(h, "s8")))
	equal(mill(h)["mended"], true, "a new one where the dead one was")
	_tell_him(h, "the storm")
	step(h, "home_storm")
	does(h, GoCommand.new("garage"))
	check(MillWork.due(h._sim.firm).is_empty() or bool(does(h, InvoiceMillCommand.new())["ok"]), "the bill can be written")
	for day: int in 20:
		if str(mill(h)["storm"]) != "over":
			rest(h)
	equal(mill(h)["storm"], "over", "and it is done with")


## What Jocke says when the phone rings: the day, and what came in, whatever the first bill was.
func test_the_day_the_phone_rings() -> void:
	for way: String in ["s8_rolf", "s8"]:
		var h: GameHost = shown_round()
		_mend(h, way)
		does(h, ShowWorkCommand.new("mill"))
		does(h, GoCommand.new("garage"))
		var amount: int = int(does(h, InvoiceMillCommand.new())["amount"])
		for day: int in 14:
			if str(mill(h)["storm"]) != "rang":
				rest(h)
		step(h, "phone_rolf")
		var line: String = SiteLines.step(h.get_state(), Firm._read_json("res://data/isp.json"), "phone_rolf", "say")
		check(line.contains(PaperTheme.kr(amount)) and line.contains(str(GameDate.of(int(firm(h)["day"]))["text"])) and not line.contains("{"), line)
