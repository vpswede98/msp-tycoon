class_name ZebDays
extends RefCounted
## The days Zeb can go somewhere with a paper: after school, the whole day in the holidays, and not when he has an exam. It knows nothing of the errands.
## The days and the times are in data/zeb.json.

## Whether he goes out with papers at all: "open_zeb_b" in data/site_work.json. A test can say otherwise.
static var forced: int = -1

## How far ahead a day is looked for.
const AHEAD := 60


static func is_open() -> bool:
	return Zeb.is_open() and (forced == 1 if forced != -1 else bool(OutWork.read_file(OutWork.PATH)["open_zeb_b"]))


## He works for us, has been talked through the summer's calls, and there is somewhere to send him.
static func can_go(sim: NetworkSim) -> bool:
	var zeb: Zeb = sim.firm.zeb
	return is_open() and zeb.stage == Zeb.WORKS and zeb.done.size() >= Zeb.summer().size() and Care.is_c2_open()


## In a holiday, and in the three weeks in March when he is with us instead of at school.
static func is_whole_day(day: int) -> bool:
	return is_holiday(day) or March.is_practice(day)


## The autumn holiday is week 44, and in the summer there is no school either.
static func is_holiday(day: int) -> bool:
	return week_of(day) == int(Zeb.value("autumn_week")) or Zeb.season(day) == "summer"


## The number of the week, as a Swedish calendar has it: week 1 is the one with the first Thursday of the year.
static func week_of(day: int) -> int:
	var thursday: int = day - GameDate.weekday_of(day) + 3
	@warning_ignore("integer_division")
	return (thursday - GameDate.day_of(int(GameDate.of(thursday)["year"]), 1, 1)) / 7 + 1


static func is_exam(day: int) -> bool:
	return (Zeb.value("exams") as Array).any(func(date: String) -> bool: return Zeb.day_named(date) == day)


## Whether he has an exam in the month of this day. Then he does fewer jobs by himself, and the book says why.
static func has_exams(day: int) -> bool:
	var month: Dictionary = GameDate.of(day)
	return is_open() and (Zeb.value("exams") as Array).any(func(date: String) -> bool: return date.begins_with("%d-%02d-" % [month["year"], month["month"]]))


## The time he can leave, in minutes after midnight: when school is over, or in the morning in a holiday. -1 on a day he does not work. Without
## a firm it says nothing of what has been agreed with his mother.
static func arrives(firm: Firm, day: int) -> int:
	if not GameDate.is_working_day(day) or is_exam(day) or (firm != null and ZebAlone.keeps_him_home(firm, day)):
		return -1
	return GameDate.minutes_of(str(Zeb.value("free_from" if is_whole_day(day) else "school_out")))


## The time he is there, after the ride, or -1 when he cannot come.
static func there_at(day: int) -> int:
	var leaves: int = arrives(null, day)
	return leaves + int((Zeb.value("minutes") as Dictionary)["ride"]) if leaves >= 0 else -1


## The time the saw is off, for whoever has been told to wait for it: when they stop for lunch if he is there in the morning, and otherwise in the evening.
static func saw_off_at(firm: Firm, day: int) -> int:
	return GameDate.minutes_of(str(Zeb.value("saw_lunch"))) if is_whole_day(day) else firm.evening()


## The first day from this one on that he works and has neither an exam nor one of his calls, or -1.
static func free_day(firm: Firm, from: int) -> int:
	for day: int in range(from, from + AHEAD + 1):
		if arrives(firm, day) >= 0 and not _has_call(firm, day):
			return day
	return -1


## The days he has been out on, with a paper or at a customer's, today when he is at one now, and those in `going`.
static func _days_out(firm: Firm, going: Array) -> Array:
	var out: Array = (firm.zeb.papers + firm.zeb.done).map(func(one: Dictionary) -> int: return int(one["day"])) + going
	return out if firm.zeb.call.is_empty() else out + [maxi(firm.zeb.ring_day, firm.day)]


## Whether he goes out in the calendar month of this day. A paper and a customer count the same: for his server alone he goes out once a month.
static func out_this_month(firm: Firm, day: int, going: Array = []) -> bool:
	return _days_out(firm, going).any(func(other: int) -> bool: return _same_month(other, day))


## The same for the days that are added up on a 25th: from the last one to the evening before this one.
static func out_since_last_bill(firm: Firm) -> bool:
	var from: int = CareWork._last_bill_day(firm)
	return _days_out(firm, []).any(func(day: int) -> bool: return day >= from and day < firm.day)


## The days of the papers he has been given and has not gone out with yet.
static func planned(firm: Firm) -> Array:
	return firm.errands.papers.map(func(paper: Dictionary) -> Dictionary: return CareWork.taken(firm, paper)) \
			.filter(func(one: Dictionary) -> bool: return str(one.get("who", "")) == Zeb.WHO).map(func(one: Dictionary) -> int: return int(one["day"]))


## This day, or the first working day of the next month he does not go out in.
static func in_a_free_month(firm: Firm, day: int) -> int:
	var going: Array = planned(firm)
	while out_this_month(firm, day, going):
		var date: Dictionary = GameDate.of(day)
		var is_december: bool = int(date["month"]) == 12
		day = GameDate.working_day_from(GameDate.day_of(int(date["year"]) + int(is_december), 1 if is_december else int(date["month"]) + 1, 1))
	return day


## For his server alone a customer who has not been in touch yet waits for another month when he goes out with a paper in this one.
static func make_room(firm: Firm) -> void:
	var zeb: Zeb = firm.zeb
	if zeb.stage == Zeb.WORKS and zeb.deal == "free" and zeb.call.is_empty() and zeb.ring_day >= 0 and zeb.done.size() >= Zeb.summer().size() and zeb.next_id() != "" \
			and out_this_month(firm, zeb.ring_day, planned(firm)):
		zeb.ring_day = zeb.next_ring(firm.day, firm)


## The first day after `from` that he can go and that is not in `taken`, or -1. For his server alone he goes once in a calendar month.
static func next_day(sim: NetworkSim, from: int, taken: Array) -> int:
	for day: int in range(from + 1, from + AHEAD + 1):
		if arrives(sim.firm, day) < 0 or taken.has(day) or is_taken(sim, day):
			continue
		if sim.firm.zeb.deal == "free" and out_this_month(sim.firm, day, taken):
			continue
		return day
	return -1


static func _same_month(one: int, other: int) -> bool:
	var a: Dictionary = GameDate.of(one)
	var b: Dictionary = GameDate.of(other)
	return [a["year"], a["month"]] == [b["year"], b["month"]]


static func _calls_on(firm: Firm) -> int:
	return Zeb.next_evening(firm) if firm.zeb.call.is_empty() else firm.zeb.ring_day


## He is at one of his own customers that day. A call that is held back moves on by a day every day, and takes none of them.
static func is_taken(sim: NetworkSim, day: int) -> bool:
	return _calls_on(sim.firm) == day and not Zeb.is_held_back(sim)


## The same for whoever only has the firm. One of the evenings of the clinic's autumn holds his calls back.
static func _has_call(firm: Firm, day: int) -> bool:
	return _calls_on(firm) == day and not (firm.care.is_on() and not firm.care.is_done(firm.care.stage))


## So many half hours are added to what he is paid for on the 25th. For his server alone he is not paid by the hour. What the customer pays for them is written where
## that work is kept, and never here.
static func note_hours(firm: Firm, halves: int) -> void:
	if firm.zeb.stage == Zeb.WORKS and firm.zeb.deal != "free":
		firm.zeb.worked += maxi(0, halves)


## Write down that he has been out with this paper: see Zeb.papers.
static func note_paper(sim: NetworkSim, id: String, minutes: int) -> void:
	var halves: int = ceili(maxi(0, minutes) / 30.0)
	sim.firm.zeb.papers.append({"id": id, "day": sim.firm.day, "halves": halves})
	note_hours(sim.firm, halves)
