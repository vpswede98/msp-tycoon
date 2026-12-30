extends SceneTree
## The money from the day with three papers and half a year on, with every choice, from a poor start and from a rich one.
##
##   godot --headless --path . --script res://tools/sim/stage_b2_money.gd
##
## Everything is played through the host by the same steps as in tests/case_errands.gd. A line is one choice: what is in the account less what is
## owed to Jocke, on each 25th after the school was mended, and the lowest it has been. "=" is what the last month changed.

const MONTHS := 7
const STARTS: Dictionary = {"poor": [320, 0], "in debt": [120, 5000], "rich": [25000, 0]}


func _init() -> void:
	for start: String in STARTS:
		print("\n%s: %d kr, owed %d kr" % [start.to_upper(), STARTS[start][0], STARTS[start][1]])
		for who: String in ["nobody", "malin", "kent_ove", "dragan"]:
			for contract: String in (["each"] if who == "nobody" else ["month", "each"]):
				_play(start, who, contract, 10, -1)
		_play(start, "kent_ove", "month", 5, -1)
		_play(start, "dragan", "month", 10, 2)
	quit()


func _play(start: String, who: String, contract: String, hours: int, notice_after: int) -> void:
	var t: RefCounted = (load("res://tests/case_errands.gd") as GDScript).new()
	var h: GameHost
	var money: Array = (STARTS[start] as Array).duplicate()
	if who == "nobody":
		h = t.call("daytime", money)
		t.call("does", h, SayCommand.new("agneta", "come"))
		t.call("home_until", h, func() -> bool: return int(h._sim.firm.day) == h._sim.firm.school.go_day)
		t.call("go", h, "school")
		t.call("does", h, SetDhcpCommand.new("s_box", true, "192.168.10.100", "192.168.10.199"))
	else:
		h = t.call("with", who, money)
		t.call("sent", h, ["page", "what", "try_all", "vouch", "copier"], "time", "480")
	t.call("home_until", h, func() -> bool: return h._sim.firm.school.stage == SchoolJob.OVER)
	t.call("does", h, SayCommand.new("agneta", contract))
	if hours != 10:
		t.call("does", h, SetHoursCommand.new(hours))
	var have: Array = []
	var warned: int = 0
	var lowest: int = 1 << 30
	while have.size() < MONTHS:
		for event: Dictionary in h._sim.end_day(h._sim.firm.day + 1):
			if str(event["type"]) == "pay_is_short":
				warned += 1
		var now: int = h._sim.firm.money - h._sim.firm.loan
		lowest = mini(lowest, now)
		if int(GameDate.of(h._sim.firm.day)["day"]) == 25:
			have.append(now)
			if have.size() == notice_after:
				t.call("does", h, GiveNoticeCommand.new())
	var label: String = "%s, %s%s%s" % [who, contract, ", %d hours" % hours if hours != 10 else "", ", notice after %d" % notice_after if notice_after > 0 else ""]
	print("  %-34s %s   = %+d   lowest %d, owed %d, warned %d" % [label, " ".join(PackedStringArray(have.map(func(sum: int) -> String: return "%7d" % sum))), have[-1] - have[-2], lowest, h._sim.firm.loan, warned])
	var problems: Array = t.get("_problems") as Array if t.get("_problems") is Array else []
	for problem: Variant in problems:
		print("    PROBLEM ", problem)
