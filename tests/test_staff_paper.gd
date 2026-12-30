extends "res://tests/case_errands.gd"
## A paper with what each of the three needs: what is on it is done, in every way that can be written on it.


## A paper with what each of them needs. All sixteen, no telephone call, and Agneta is pleased.
func test_a_good_paper_for_each() -> void:
	for pair: Array in [["kent_ove", ["page", "what", "try_all"]], ["malin", ["what", "copier", "try_all", "write_down"]], ["dragan", ["what", "vouch"]]]:
		for way: Array in [["time", "480"], ["range", "192.168.10.199"], ["typed", "192.168.10.201"]]:
			var h: GameHost = with(pair[0])
			var lines: Array = (pair[1] as Array) + (["ask_first"] if way[0] == "typed" else [])
			sent(h, lines, way[0], way[1])
			var label: String = "%s, %s" % [pair[0], way[0]]
			equal([staff(h)["stuck"], s(h)["stage"]], ["", "over"], label + ": done without a telephone call " + str(told(h)))
			check(bool(s(h)["mended"]) and (s(h)["later"] as Dictionary).is_empty(), label + ": and it holds")
			equal(h._sim.people, {NetworkSim.PLAYER: "garage"}, label + ": home again")
			home_until(h, func() -> bool: return str(s(h)["stage"]) == "over")
			equal([now(h), (s(h)["mails"] as Array)[-1]["id"]], ["answer_agneta", "agneta_thanks_staff"], label + ": sixteen")
			does(h, SayCommand.new("agneta", "month"))
			equal(now(h), "wait_salary", label + ": and the first payday is next")
