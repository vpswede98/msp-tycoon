extends "res://tests/case_care.gd"
## Base for the tests of January. on("letters"), on("note"), on("chairs"), on("before"), on("morning"), on("looking"), on("pad"), on("sent"), on("answer"),
## on("shop") and on("over") give a host at that point, played there through the host from a real save (tests/saves/v7_nobody.json) with January switched on.
##
## `who` is who gets the job: one of the three, or "nobody", who never hangs the note. In the home everything is looked at only when a test does it. At
## "sent" the price is one that wins with all four answered.

const POINTS: PackedStringArray = ["letters", "note", "chairs", "before", "morning", "looking", "pad", "sent", "answer", "shop", "over"]
const DEMANDS: Array = ["day", "same", "alarm", "one"]
const ONCE := 14000
const MONTHLY := 8000


## Every other story is off, so that every evening before January is free.
func spring_opened() -> void:
	opened()
	Care.forced = 0
	Auction.forced = 0
	SpringJob.forced = 1


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		SpringJob.forced = -1
		Auction.forced = -1
		Care.forced = -1


func its(h: GameHost) -> Dictionary:
	return firm(h).get("spring", {})


func rules(h: GameHost) -> SpringJob:
	return h._sim.firm.spring


func on(point: String, who: String = "malin") -> GameHost:
	spring_opened()
	var key: String = "spring_%s_%s" % [who, point]
	if not _kept.has(key):
		var h: GameHost
		if point == "letters":
			h = host()
			check(h.load_save(SaveFile.migrate(old_save())), "the old save loads")
			until_letters(h)
		else:
			var from: String = POINTS[POINTS.find(point) - 1]
			if who == "nobody" and point == "before":
				from = "letters"
			h = on(from, who)
			call("to_" + point, h, who)
		equal(its(h).get("stage", "nothing"), point, "January has come to it")
		_kept[key] = JSON.stringify(h.to_save())
	var out: GameHost = host()
	check(out.load_save(JSON.parse_string(_kept[key]) as Dictionary), "%s loads" % point)
	return out


## Home every evening until the two letters are there.
func until_letters(h: GameHost, days: int = 250) -> void:
	go(h, "garage")
	for _day: int in days:
		if rules(h).is_on():
			return
		does(h, EndDayCommand.new())
	check(false, "the letters never come: %s" % firm(h)["date"]["text"])


## Home until this stage has come, at most this many evenings.
func until(h: GameHost, stage: String, days: int = 14) -> void:
	go(h, "garage")
	for _day: int in days:
		if rules(h).stage == stage:
			return
		does(h, EndDayCommand.new())
	check(false, "%s never comes, it is %s on %s" % [stage, rules(h).stage, firm(h)["date"]["text"]])


func calls_up(h: GameHost, who: String, line: String = "") -> String:
	return str(does(h, SpringCallCommand.new(who, line)).get("text", ""))


func answers_letters(h: GameHost, homes: String = "wait", shop: String = "wait") -> void:
	go(h, "office")
	for which: String in SpringJob.BOTH:
		does(h, ReadLetterCommand.new(which))
	calls_up(h, "homes")
	calls_up(h, "homes", homes)
	calls_up(h, "shop")
	calls_up(h, "shop", shop)


func to_note(h: GameHost, _who: String = "") -> void:
	answers_letters(h)
	does(h, HangNoteCommand.new())


func to_chairs(h: GameHost, _who: String = "") -> void:
	until(h, "chairs")


func to_before(h: GameHost, who: String) -> void:
	if who == "nobody":
		answers_letters(h)
		does(h, SkipNoteCommand.new())
		return
	go(h, "office")
	does(h, MeetCommand.new(who))
	does(h, HireCommand.new(who))


func to_morning(h: GameHost, _who: String = "") -> void:
	until(h, "morning")


func to_looking(h: GameHost, _who: String = "") -> void:
	does(h, VisitHomeCommand.new())


func to_pad(h: GameHost, _who: String = "") -> void:
	does(h, LeaveHomeCommand.new())


func to_sent(h: GameHost, _who: String = "") -> void:
	price(h, ONCE, MONTHLY)


func price(h: GameHost, once: int, monthly: int, says: Array = DEMANDS) -> void:
	does(h, WriteOfferCommand.new(says))
	does(h, WritePadCommand.new("once", once))
	does(h, WritePadCommand.new("monthly", monthly))
	does(h, ShutEnvelopeCommand.new())


func to_answer(h: GameHost, _who: String = "") -> void:
	until(h, "answer")


func to_shop(h: GameHost, _who: String = "") -> void:
	calls_up(h, "homes")


func to_over(h: GameHost, _who: String = "") -> void:
	calls_up(h, "shop")
	calls_up(h, "shop", "april")
