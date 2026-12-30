extends "res://tests/case_care.gd"
## The school's own work from stage (b) goes on beside the evenings of the autumn: something can break there on any of them.

const WHO: Dictionary = {"daytime": "nobody", "note": "nobody"}


func school(h: GameHost) -> Dictionary:
	return firm(h)["school"]


func open_for_the_school(h: GameHost) -> Array:
	return (firm(h)["errands"]["papers"] as Array).filter(func(one: Dictionary) -> bool: return one["place"] == "school" and one["state"] == "open").map(func(one: Dictionary) -> String: return one["id"])


func goes_on(h: GameHost, what: String) -> GameHost:
	var out: GameHost = host(7)
	check(out.load_save(JSON.parse_string(JSON.stringify(h.to_save())) as Dictionary), what + ": the save loads")
	if str(out.get_state()["firm"].get("school", {}).get("stage", "")) == "rings":
		does(out, AnswerStaffCommand.new("come_home"))
	var day: int = int(firm(out)["day"])
	does(out, EndDayCommand.new(day + 1))
	equal(int(firm(out)["day"]), day + 1, what + ": and goes on")
	return out


## Every evening, and the morning after it, with the school in each stage it can be in.
func test_every_evening_loads_whatever_the_school_is_in() -> void:
	for evening: int in [1, 2, 3, 4, 5]:
		for stage: String in Care.SCHOOL_CAN_BE:
			var what: String = "evening %d, %s" % [evening, stage]
			var h: GameHost = at(evening, WHO.get(stage, "dragan"))
			var job: SchoolJob = h._sim.firm.school
			job.come_to(stage, int(firm(h)["day"]))
			if stage == "planned":
				job.go_day = SchoolDay.next_school_day(job.day)
				job.self_goes = false
			if stage == "rings":
				h._sim.firm.staff.stuck = "what"
			goes_on(goes_on(h, what), what + ", the morning after")
	for stage: String in ["none", "mail"]:
		var bad: Dictionary = at(5).to_save()
		bad["firm"]["school"]["stage"] = stage
		check(not host().load_save(bad), "the school can't be in %s in the autumn" % stage)


## The way there by commands: the box is pulled out, and Kent-Ove gets a paper with nothing on it.
func test_broken_on_an_evening_and_mended_again() -> void:
	var h: GameHost = at(2, "dragan")
	h._sim.firm.staff.hired = "kent_ove"
	var seen: Array = []
	go(h, "school")
	var end: String = h._sim.peer_of("s_box/wan")
	unplug(h, "s_box/wan")
	go(h, "garage")
	end_day(h)
	seen.append(school(h)["stage"])
	equal(open_for_the_school(h), ["school"], "one paper")
	h = goes_on(h, "again")
	does(h, WritePaperCommand.new([]))
	seen.append(school(h)["stage"])
	for _day: int in 4:
		if school(h)["stage"] == "planned":
			h = goes_on(h, "planned")
	seen.append(school(h)["stage"])
	h = goes_on(h, "rings")
	go(h, "school")
	cable(h, "s_box/wan", end)
	go(h, "garage")
	for _day: int in 4:
		h = goes_on(h, "mended")
	seen.append(school(h)["stage"])
	equal(seen, ["again", "planned", "rings", "over"], "what the school was in")
	equal(open_for_the_school(h), [], "and no paper is left")

	check(firm(h).has("care"), "the autumn is still there")


func test_the_joke_has_one_paper() -> void:
	var h: GameHost = at(5)
	var mails: int = (school(h)["mails"] as Array).size()
	for _day: int in 5:
		equal(open_for_the_school(h), ["care_school"], "one paper for one fault")
		equal([school(h)["stage"], (school(h)["mails"] as Array).size()], ["over", mails], "Agneta has rung, and doesn't write as well")
		h = goes_on(h, "with the joke left as it is")
	while not bool(Sites.opens(h._sim, "school")["open"]):
		h = goes_on(h, "over the weekend")
	go(h, "school")
	does(h, SetDhcpCommand.new("s_box", true, c(h)["school"]["before_first"], c(h)["school"]["before_last"]))
	check(let_one_ask(h), "the front row asks again")
	does(h, SetPasswordCommand.new("s_box"))
	go(h, "garage")
	for _day: int in 3:
		h = goes_on(h, "mended")
	equal([open_for_the_school(h), school(h)["stage"], (school(h)["mails"] as Array).size()], [[], "over", mails], "nothing more to write about")


## Addresses typed in all over the room mend the room. The box still has only a few to hand out, and the staff are without in the morning.
func test_what_is_left_is_not_forgotten() -> void:
	var h: GameHost = at(5)
	var mails: int = (school(h)["mails"] as Array).size()
	go(h, "school")
	for at_pc: int in 16:
		does(h, SetPcAddressCommand.new("s_pc%02d" % (at_pc + 1), "192.168.10.%d" % (210 + at_pc), "255.255.255.0", "192.168.10.1", "198.51.100.53"))
	does(h, SetDhcpCommand.new("s_box", true, "192.168.10.137", "192.168.10.138"))
	does(h, SetPasswordCommand.new("s_box"))
	equal(open_for_the_school(h), [], "the paper is done")
	go(h, "garage")
	var wrote: bool = false
	for _day: int in 4:
		h = goes_on(h, "the staff are without")
		wrote = wrote or school(h)["stage"] == "again"
	check(wrote and (school(h)["mails"] as Array)[mails]["id"] == "agneta_staff", "Agneta writes that the staff are without")
	equal(open_for_the_school(h), ["school"], "one paper for it")


## Without the autumn she writes the morning after, as she always has.
func test_stage_b_is_as_before() -> void:
	var h: GameHost = before_care()
	Care.forced = 0
	go(h, "school")
	unplug(h, "s_box/wan")
	go(h, "garage")
	end_day(h)
	equal([school(h)["stage"], (school(h)["mails"] as Array)[-1]["id"], open_for_the_school(h)], ["again", "agneta_none", ["school"]], "she writes the next morning")
	Care.forced = -1
