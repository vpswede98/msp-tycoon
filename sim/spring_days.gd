class_name SpringDays
extends RefCounted
## When the evenings of January come, and what each day brings. See SpringJob.
##
## The dates are the first they can be: the letters on 7 January, the chairs four working days after the note, the home on the Monday after that week and
## the envelopes on the Wednesday. In a save that gets here later all of it is later, with the same days of the week.


# ---------------------------------------------------------------------------
# The dates

static func _date(key: String) -> int:
	var at: Dictionary = SpringJob.value(key)
	return GameDate.day_of(int(at["year"]), int(at["month"]), int(at["day"]))


## Everybody else has had their autumn: the clinic, Zeb, and the auction when it has been told of.
static func is_ready(firm: Firm) -> bool:
	if not SpringJob.is_open() or firm.spring.is_on() or firm.office.state != OfficeStep.ONLINE or not firm.errands.is_on():
		return false
	if Care.is_open() and (not firm.care.is_on() or not firm.care.is_done(firm.care.stage) or Care.next_stage(firm) != ""):
		return false
	if firm.auction.is_on() and not firm.auction.is_past():
		return false
	if firm.staff.looking or firm.school.stage != SchoolJob.OVER and firm.school.stage != SchoolJob.NONE:
		return false
	return not Zeb.is_open() or firm.zeb.stage != Zeb.WORKS or not _is_zeb_busy(firm)


static func _is_zeb_busy(firm: Firm) -> bool:
	return firm.zeb.next_id() != "" or not firm.zeb.call.is_empty() or ZebAlone.mum_day(firm) >= 0 or not ZebAway.dated_days(firm).is_empty()


## The evening the two letters lie there, from this day on, or -1.
static func next(firm: Firm, from: int) -> int:
	return GameDate.working_day_from(maxi(from, _date("letters"))) if is_ready(firm) else -1


static func chairs_after(today: int) -> int:
	return GameDate.add_working_days(today, int(SpringJob.value("chairs_after")))


## The Monday the manager has eleven minutes, from the evening the letters came. The Wednesday after it has to be a working day too.
static func visit_after(today: int) -> int:
	var at: int = GameDate.add_working_days(today, int(SpringJob.value("visit_after")))
	while GameDate.weekday_of(at) != 0 or GameDate.is_holiday(at) or GameDate.is_holiday(at + int(SpringJob.value("opens_after"))):
		at += 1
	return at


## The day the work begins at whoever gets us first.
static func start_day(its: SpringJob) -> int:
	return GameDate.add_working_days(its.open_day, int(SpringJob.value("starts_after"))) if its.open_day >= 0 else -1


## Whoever does not answer the letters is not waited for longer than this.
static func _last_for_letters(its: SpringJob) -> int:
	return GameDate.add_working_days(its.letters_day, int(SpringJob.value("letters_wait")))


static func _last_for_chairs(its: SpringJob) -> int:
	return mini(GameDate.add_working_days(its.chairs_day, int(SpringJob.value("chairs_wait"))), its.visit_day)


## There is an evening left for one more chair before the home, or before the shop wants to know.
static func can_marita_come(firm: Firm) -> bool:
	return firm.spring.stage == SpringJob.CHAIRS and firm.spring.turn == 1 and GameDate.add_working_days(firm.day, int(SpringJob.value("marita_after"))) < firm.spring.visit_day


## The day we write down how a home is done, from this day on, or -1. This is the one place where it is asked. Whoever lost the homes in January has none to write about
## before April, and whatever brings them one then has to say its day here. See StandardDay.
static func paper_day(firm: Firm, from: int) -> int:
	return StandardDay.next(firm, from) if SpringJob.is_open() else -1


## The days that are taken by this, for whoever looks for a free one.
static func taken(firm: Firm) -> Array[int]:
	var its: SpringJob = firm.spring
	var out: Array[int] = []
	if its.stage == SpringJob.OVER:
		out.append_array(HomeDay.taken(firm))
		out.append_array(ShopDay.taken(firm))
		out.append_array(StandardDay.taken(firm))
		out.append_array(Bill.taken(firm))
		out.append_array(March.taken(firm))
		out.append_array(PhoneWeek.taken(firm))
		out.append_array(OtherOne.taken(firm))
		return out
	if not its.is_on():
		return out
	out.assign([its.day, its.chairs_day, its.visit_day, its.visit_day + 1, its.open_day])
	return out


## The morning we are expected at the home, with the tape or to do it. It begins in the garage, where the car is.
static func is_the_morning(firm: Firm) -> bool:
	return HomeDay.is_the_morning(firm) or firm.spring.stage == SpringJob.MORNING and firm.day == firm.spring.visit_day


# ---------------------------------------------------------------------------
# What comes after what

## The letters have been answered and the note is decided. The rest has a date from here.
static func go_on(sim: NetworkSim) -> void:
	var its: SpringJob = sim.firm.spring
	if its.stage != SpringJob.LETTERS or not _all_answered(its):
		return
	if its.note == "":
		if Array(SpringJob.BOTH).any(func(who: String) -> bool: return str(its.letters[who]["answer"]) != SpringJob.NO):
			return
		its.note = SpringJob.NO_NOTE  # both have been told no, so nobody is needed at ten
		its.hired = SpringJob.NOBODY
	if its.note == SpringJob.UP:
		its.come_to(SpringJob.NOTE, sim.firm.day)
	else:
		after_chairs(sim)


static func _all_answered(its: SpringJob) -> bool:
	return Array(SpringJob.BOTH).all(func(who: String) -> bool: return str(its.letters[who]["answer"]) != "")


static func after_chairs(sim: NetworkSim) -> void:
	var its: SpringJob = sim.firm.spring
	var wait: bool = Array(SpringJob.BOTH).any(func(who: String) -> bool: return str(its.letters[who]["answer"]) == SpringJob.WAIT)
	its.come_to(SpringJob.BEFORE if wait else SpringJob.OVER, sim.firm.day)


## She has said who gets it. The other letter is still to be answered.
static func after_answer(sim: NetworkSim) -> void:
	var its: SpringJob = sim.firm.spring
	if SpringPrice.is_won(its):
		its.first = SpringJob.HOMES
	its.come_to(SpringJob.SHOP if str(its.letters["shop"]["answer"]) == SpringJob.WAIT else SpringJob.OVER, sim.firm.day)


# ---------------------------------------------------------------------------
# The calendar

## For Firm._waiting(). Nobody knows that two letters come. After that every day has been said by somebody.
static func waiting(firm: Firm) -> Array[Dictionary]:
	var its: SpringJob = firm.spring
	var words: Dictionary = SpringJob.words("calendar")
	var again: int = GameDate.working_day_from(firm.day + 1)
	match its.stage:
		SpringJob.NONE:
			var at: int = next(firm, firm.day + 1)
			if at >= 0:
				return [{"day": at, "text": str(words["letters"]), "unforeseen": true}]
		SpringJob.LETTERS:
			var letters: Dictionary = {"day": again, "text": str(words["again"]), "told": true}
			return [letters if again < _last_for_letters(its) else _given_up(its, letters, its.note == SpringJob.UP)]
		SpringJob.NOTE:
			return [{"day": maxi(again, its.chairs_day), "text": str(words["chairs" if its.turn == 1 else "one_more"]), "mark": str(words["mark_chairs"]), "told": true}]
		SpringJob.CHAIRS:
			var chairs: Dictionary = {"day": again, "text": str(words["chairs_again"]), "told": true}
			return [chairs if again < _last_for_chairs(its) else _given_up(its, chairs)]
		SpringJob.BEFORE:
			var to_homes: bool = str(its.letters["homes"]["answer"]) == SpringJob.WAIT
			return [{"day": maxi(again, its.visit_day), "text": str(words["visit" if to_homes else "shop"]).format({"at": str(SpringJob.value("visit")["at"])}), "mark": str(words["mark_visit" if to_homes else "mark_shop"]), "told": true}]
		SpringJob.MORNING, SpringJob.LOOKING, SpringJob.SENT:
			return [{"day": maxi(again, its.open_day), "text": str(words["open"]), "mark": str(words["mark_open"]), "told": true}]
		SpringJob.PAD:
			return [{"day": again, "text": str(words["pad"]), "told": true}]
		SpringJob.ANSWER:
			return [{"day": again, "text": str(words["open"]), "told": true}]
		SpringJob.SHOP:
			var shop: Dictionary = {"day": again, "text": str(words["shop"]), "told": true}
			if its.tries + 1 >= int(SpringJob.value("calls_most")):
				shop["then"] = -1  # he has given up by then
			return [shop]
		SpringJob.OVER:
			var later: Array[Dictionary] = HomeDay.waiting(firm)
			later.append_array(ShopDay.waiting(firm))
			later.append_array(StandardDay.waiting(firm))
			later.append_array(Bill.waiting(firm))
			later.append_array(March.waiting(firm))
			later.append_array(PhoneWeek.waiting(firm))
			later.append_array(OtherOne.waiting(firm))
			later.append_array(ThirdMonth.waiting(firm))
			return later
	return []


# ---------------------------------------------------------------------------
# What a day brings

## The day somebody stops waiting for an answer brings nothing by itself, so nobody is brought in for it. What it leads to has a day of its own: the
## three who sit down when the note hangs, or the home that is looked at, or the shop that wants to know. Nothing at all when all have been told no.
static func _given_up(its: SpringJob, event: Dictionary, has_note: bool = false) -> Dictionary:
	var words: Dictionary = SpringJob.words("calendar")
	event["then"] = -1
	if has_note and its.chairs_day > 0:
		event.merge({"then": maxi(int(event["day"]), its.chairs_day), "then_text": str(words["chairs"])}, true)
	elif Array(SpringJob.BOTH).any(func(who: String) -> bool: return str(its.letters[who]["answer"]) == SpringJob.WAIT):
		var to_homes: bool = str(its.letters["homes"]["answer"]) == SpringJob.WAIT
		event.merge({"then": maxi(int(event["day"]), its.visit_day), "then_text": str(words["visit" if to_homes else "shop"]).format({"at": str(SpringJob.value("visit")["at"])})}, true)
	return event


static func new_day(sim: NetworkSim) -> Array[Dictionary]:
	var firm: Firm = sim.firm
	var its: SpringJob = firm.spring
	var out: Array[Dictionary] = []
	var is_work: bool = GameDate.is_working_day(firm.day)
	match its.stage:
		SpringJob.NONE:
			if next(firm, firm.day) == firm.day and AuctionDays._is_quiet(sim):
				_begin(firm)
				out.append(_event(firm, "spring_letters"))
		SpringJob.LETTERS:
			if is_work and firm.day >= _last_for_letters(its):
				_too_late(sim)
			elif is_work:
				out.append(_event(firm, "spring_note_again" if _all_answered(its) else "spring_letters_again"))
		SpringJob.NOTE:
			if firm.day >= its.chairs_day:
				for who: String in its.applicants():
					firm.staff.letters[who] = firm.day
				its.come_to(SpringJob.CHAIRS, firm.day)
				out.append(_event(firm, "spring_chairs" if its.turn == 1 else "spring_marita"))
		SpringJob.CHAIRS:
			if is_work and firm.day >= _last_for_chairs(its):
				firm.staff.looking = false
				its.hired = SpringJob.NOBODY
				after_chairs(sim)
			elif is_work:
				out.append(_event(firm, "spring_chairs_again"))
		SpringJob.MORNING:
			# Nobody came. She has given her eleven minutes to somebody else.
			SpringPrice.stay_away(its)
			_off_the_map(sim, NetworkSim.GARAGE)
			its.come_to(SpringJob.SENT, firm.day)
		SpringJob.PAD:
			if firm.day < its.open_day:
				out.append(_event(firm, "spring_pad_again"))
		SpringJob.SHOP:
			if is_work and its.tries + 1 >= int(SpringJob.value("calls_most")):
				its.letters["shop"]["answer"] = SpringJob.NO
				its.come_to(SpringJob.OVER, firm.day)
			elif is_work:
				its.tries += 1
				out.append(_event(firm, "spring_shop_again"))
		SpringJob.ANSWER:
			if is_work and its.tries + 1 >= int(SpringJob.value("calls_most")):
				after_answer(sim)  # she has written it on a card instead
				_writes(its, "manager_card", firm.day)
				if its.stage == SpringJob.SHOP:
					out.append(_event(firm, "spring_shop"))
			elif is_work:
				its.tries += 1
				out.append(_event(firm, "spring_answer_again"))
	_arrive_at_dates(sim, out)
	HomeDay.new_day(sim, out)
	SecondDesk.new_day(sim)
	ShopDay.new_day(sim, out)
	StandardDay.new_day(sim, out)
	Bill.new_day(sim, out)
	March.new_day(sim, out)
	PhoneWeek.new_day(sim, out)
	OtherOne.new_day(sim, out)
	ThirdMonth.new_day(sim, out)
	return out


## What has a date of its own: the morning at the home, the Wednesday, and the evening Barometerboden is answered when there was no home to look at.
static func _arrive_at_dates(sim: NetworkSim, out: Array[Dictionary]) -> void:
	var firm: Firm = sim.firm
	var its: SpringJob = firm.spring
	if its.stage == SpringJob.BEFORE and firm.day >= its.visit_day:
		if str(its.letters["homes"]["answer"]) != SpringJob.WAIT:
			its.come_to(SpringJob.SHOP, firm.day)
			out.append(_event(firm, "spring_shop"))
			return
		its.come_to(SpringJob.MORNING, firm.day)
		Sites.put_in_place(sim, SpringJob.SITE)
		firm.clock = GameDate.minutes_of(str(SpringJob.value("visit")["leaves"]))
		out.append(_event(firm, "spring_morning"))
	if its.stage in [SpringJob.PAD, SpringJob.SENT] and firm.day >= its.open_day:
		SpringPrice.open_both(its)
		if has_more(firm):
			its.come_to(SpringJob.ANSWER, firm.day)
			out.append(_event(firm, "spring_answer"))
		else:
			_writes(its, "manager_wrote", firm.day)
			after_answer(sim)


## Her call begins a day that has something else in it: Barometerboden is waiting for its answer, or a customer's paper hangs on a hook. A call is never the
## whole day. On a Wednesday without either she writes instead, and it is read when there is something to come in for.
static func has_more(firm: Firm) -> bool:
	return str(firm.spring.letters["shop"]["answer"]) == SpringJob.WAIT or not firm.errands.open_papers().is_empty()


static func _writes(its: SpringJob, id: String, day: int) -> void:
	its.mails.append({"id": id, "day": day, "at": GameDate.minutes_of(str(SpringJob.words("mails")[id]["time"]))})


static func _event(firm: Firm, type: String) -> Dictionary:
	return {"type": type, "day": firm.day, "needs_player": true}


static func _begin(firm: Firm) -> void:
	var its: SpringJob = firm.spring
	its.come_to(SpringJob.LETTERS, firm.day)
	its.letters_day = firm.day
	its.desk = SecondDesk.blank()
	its.visit_day = visit_after(firm.day)
	its.open_day = its.visit_day + int(SpringJob.value("opens_after"))
	if firm.staff.works_here():
		its.note = SpringJob.HAS
		its.hired = firm.staff.hired


## Nobody answered. Both of them take it as a no, and so does whoever would have hung up the note.
static func _too_late(sim: NetworkSim) -> void:
	var its: SpringJob = sim.firm.spring
	for who: String in SpringJob.BOTH:
		if str(its.letters[who]["answer"]) == "":
			its.letters[who]["answer"] = SpringJob.NO
	if its.note == "":
		its.note = SpringJob.NO_NOTE
		its.hired = SpringJob.NOBODY
	go_on(sim)


static func _off_the_map(sim: NetworkSim, home: String) -> void:
	if sim.place == SpringJob.SITE:
		sim.place = home
		OutWork.arrive(sim)
	sim.known.erase(SpringJob.SITE)


## The dates in a save are such that this could have come to them.
static func are_days(data: Dictionary) -> bool:
	var at: int = int(data["letters_day"])
	if at < _date("letters") or not GameDate.is_working_day(at) or int(data["day"]) < at or int(data["visit_day"]) != visit_after(at) or int(data["open_day"]) != int(data["visit_day"]) + int(SpringJob.value("opens_after")):
		return false
	return int(data["chairs_day"]) == -1 if int(data["turn"]) == 0 else int(data["chairs_day"]) > at
