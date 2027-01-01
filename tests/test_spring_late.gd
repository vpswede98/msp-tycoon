extends "res://tests/case_care_c3.gd"
## The two letters after the clinic's last evening. Whoever has taken their time over the autumn gets them later in the year, and then nothing that is
## said may count on a month.


func _notification(what: int) -> void:
	super(what)
	if what == NOTIFICATION_PREDELETE:
		SpringJob.forced = -1
		Auction.forced = -1


func _rests(h: GameHost, until: Callable, evenings: int) -> void:
	go(h, "garage")
	for _evening: int in evenings:
		if until.call():
			return
		does(h, EndDayCommand.new())


func _last_evening(h: GameHost) -> void:
	go(h, "office")
	for line: String in ["right", "cupboard", "plug"]:
		does_or(h, CallClinicCommand.new(line), func() -> void: CareTalk.call_clinic(h._sim, line))
	check(care_of(h).is_done("watched"), "the clinic has had its last evening")


func test_the_letters_come_after_the_clinics_last_evening() -> void:
	Auction.forced = 0
	SpringJob.forced = 1
	var quick: GameHost = at("watched")
	check(not SpringDays.is_ready(quick._sim.firm), "not while the clinic waits")
	_last_evening(quick)
	_rests(quick, func() -> bool: return quick._sim.firm.spring.is_on(), 20)
	equal(str(firm(quick)["date"]["text"]), "Wednesday 7 January", "the first day it can be, for whoever did not wait")


func test_whoever_takes_their_time() -> void:
	Auction.forced = 0
	SpringJob.forced = 1
	var h: GameHost = at("lamp")
	_rests(h, func() -> bool: return h._sim.firm.day >= GameDate.day_of(2009, 2, 3), 60)
	check(not h._sim.firm.spring.is_on(), "the letters wait for the clinic")
	finish_lamp(h)
	come_to(h, "watched")
	_last_evening(h)
	var last: int = h._sim.firm.day
	_rests(h, func() -> bool: return h._sim.firm.spring.is_on(), 12)
	var its: SpringJob = h._sim.firm.spring
	check(its.is_on() and its.day - last <= 7, "within a week: %s after %s" % [str(firm(h)["date"]["text"]), str(GameDate.of(last)["text"])])
	if not its.is_on():
		return
	equal(GameDate.weekday_of(its.visit_day), 0, "she is seen on a Monday")
	go(h, "office")
	var said: PackedStringArray = []
	for which: String in SpringJob.BOTH:
		said.append_array(PackedStringArray(does(h, ReadLetterCommand.new(which))["lines"] as Array))
		for line: String in ["", "what", "wait"]:
			said.append(str(does(h, SpringCallCommand.new(which, line))["text"]))
	does(h, SkipNoteCommand.new())
	_rests(h, func() -> bool: return its.stage == SpringJob.MORNING, 20)
	does(h, VisitHomeCommand.new())
	for spot: String in SpringPrice.spots():
		said.append(str(does(h, LookAtHomeCommand.new(spot))["text"]))
	does(h, LeaveHomeCommand.new())
	_rests(h, func() -> bool: return its.stage == SpringJob.ANSWER, 5)
	said.append(str(does(h, SpringCallCommand.new("homes", ""))["text"]))
	said.append(str(does(h, SpringCallCommand.new("shop", ""))["text"]))
	said.append(str(does(h, SpringCallCommand.new("shop", "first"))["text"]))
	check(said.size() > 40, "all of it was heard: %d" % said.size())
	for line: String in said:
		check(not line.contains("January"), "it is not January any more: " + line)
