extends "res://tests/case_march.gd"
## A save from the middle of either Monday is the same game when it is loaded, and one that could not have come to be is refused.


func _again(h: GameHost, label: String) -> GameHost:
	var other: GameHost = host()
	check(other.load_save(JSON.parse_string(JSON.stringify(h.to_save())) as Dictionary), "%s loads" % label)
	same(other.get_state()["firm"]["spring"], h.get_state()["firm"]["spring"], label)
	return other


func test_at_every_point() -> void:
	var h: GameHost = _again(begun("malin", 2, BEST.merged({"visitors": "same"}, true)), "the morning")
	does(h, SignFormCommand.new("malin"))
	does(h, ReadLetterCommand.new("march"))
	does(h, SendPaperCommand.new("malin"))
	h = _again(h, "on his way")
	phones(h)
	h = _again(h, "on the phone")
	phones(h, "me")
	phones(h, "own")
	h = _again(h, "waiting for the paper")
	phones(h, "his")
	h = _again(h, "home again")
	until_march(h, "change")
	h = _again(h, "one minute past twelve")
	equal(off(h).size(), 3, "it beeps after it was loaded too")
	while str(march(h)["rings"]) != "":
		phones(h)
	roll(h, "one_first", [ONE])
	h = _again(h, "waiting for an answer")
	roll(h, "wait")
	roll(h, "rest")
	h = _again(h, "all quiet")
	does(h, WriteWhyCommand.new("They moved."))
	until_march(h, "over", 1)
	h = _again(h, "afterwards")
	equal(MarchPaper.is_quiet(h._sim, ONE), true, "the one outside is still where they are now")


func test_not_this() -> void:
	var h: GameHost = begun()
	var good: Dictionary = h.to_save()
	for wrong: Array in [["stage", "later"], ["day", 3], ["finder", "bosse"], ["form", "bosse"], ["sites", ["clinic"]], ["numbers", ["hello"]], ["off_since", {"clinic": 3}], ["notes", [{"version": 99, "day": 1, "by": "player", "line": "alarm", "why": ""}]], ["jobs", [{"site": "clinic"}]], ["nights", -1], ["way", "by_post"]]:
		var save: Dictionary = JSON.parse_string(JSON.stringify(good))
		save["firm"]["spring"]["march"][wrong[0]] = wrong[1]
		check(not host().load_save(save), "%s as %s is refused" % wrong)


## A save that is far behind goes on from where it is, and no date is skipped to.
func test_far_behind() -> void:
	var h: GameHost = before("kent_ove", 2, BEST, true)
	h._sim.firm.day = GameDate.day_of(2009, 5, 6)
	h._sim.after_command("reset")
	does(h, EndDayCommand.new())
	go(h, "office")
	check(March.is_on(h._sim.firm), "it comes the day after")
	equal(march(h)["finder"], "kent_ove", "Zeb is at school, so somebody of ours goes")
	check(not bool(march(h)["to_sign"]), "and there is no form")
	equal(int(march(h)["change_day"]) - int(march(h)["day"]) >= 7, true, "the address changes a week later")
