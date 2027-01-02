class_name EndDayCommand
extends NetCommand
## Go home, and come back on the next evening there is something to do. Everything that
## falls on the days passed happens in order: installation, deliveries, bills.
##
## Days pass one at a time for as long as the player could only wait and something is on its
## way. Whatever needs the player ends it: a mail, a delivery, a visit, trouble. The reply has
## the day it is now in "day", how many passed in "days", what happened in "events", each with
## its own "day", and the months that were closed in "months".
##
## The evening after begins where this one ended, in the garage or in the office. When something new needs
## the bench in the garage it begins there, and the last event is {"type": "at_the_bench", "day"}.
##
## A box from the shop does not end it while the fibre is on its way: it is left inside the
## door, and there is nothing to plug it into before that.
##
## Once, the phone rings that same night: see NetworkSim.is_night_call_due(). Then no day has
## passed, "days" is 0 and the only event is {"type": "night_call", "day"}, whatever day was
## asked for. Going home again ends that night. It leads to the next evening and no further, and
## the first event is {"type": "night_over", "day"}.
##
## Another night somebody calls from the clinic: see NightGuest.is_due(). The reply is the same, with {"type": "night_phone", "day"}. Going home
## ends that night too, and leads to the next day. The night with the phone is the same, with {"type": "phone_night", "day"}, and leads to the next evening with something in it, from
## the Monday on: see PhoneNight.
## The paper about who has the phone brings nobody in and keeps nobody here: the way home is the same as without it. It is one of the things on the first evening that comes for
## another reason, and then the last event is {"type": "phone_rota", "day"}. Whoever goes home with the card on it has left the name that was there. See PhoneRota.
## When the way home leads to that very day and there is nothing to do on it, the call comes at once:
## then days have passed, and the event is the last one.

## What the player has to see on the evening it happens, whatever the step is.
const NEEDS_PLAYER: PackedStringArray = ["fibre_installed", "arrived", "server_arrived", "visit", "visit_again", "visit_over",
		"asked", "want", "net_asked", "note", "trouble", "minded", "chapter_closed", "month_closed", "mill_boxes"]

## What the player has to see only when it left something to do.
const MAY_NEED_PLAYER: PackedStringArray = ["office_ip_changed"]

## Something that happened can also say so itself, with "needs_player".

const LEFT_AT_CLINIC := Firm.LEFT + OutWork.CLINIC
## Jobs that are gone when their day is: somebody is on the phone, in the door or expects us today. Whether there is another day for it is in the calendar,
## so nobody is brought back the next evening to find that it is over.
const ONLY_TODAY: PackedStringArray = ["bill_wife", "bill_door"]

## The last day it may go on to. -1 leaves that to what is on its way.
var to_day: int = -1


func _init(day: int = -1) -> void:
	to_day = day


func type_name() -> String:
	return "end_day"


func to_dict() -> Dictionary:
	return {"type": type_name(), "to_day": to_day}


## Somebody has written and the answer is on our computer. The night with the phone leaves the evening before it alone then, so that it can be read.
const TO_READ: PackedStringArray = ["bill_after", "bill_left", "bill_no_copy", "bill_copy_back", "bill_heard"]


func read(data: Dictionary) -> void:
	to_day = int(data.get("to_day", -1))


## For the calendar: the evening the player is back when nothing goes wrong before that. There is one way home, and this is where it leads.
## {"day", "text": "Thursday 17 April", "idle", "known", "waits", "why", "passes", "over", "hooks", "left"}. "idle" is true when there is nothing
## to do until then. "waits" is true when there is a job that can be done this evening. "known" is false when nobody has told the player that day, so it would
## give away that somebody writes or pays. With nothing on its way it is tomorrow. "why" is what comes that evening, when it has been agreed.
## "passes" is true when something the player knows of is done without them before that. "over" is true when the story goes no
## further, and then the way home leads to tomorrow and points at nothing. When all is done in the middle of a month, and when nothing comes until
## the player has done something, it leads to the next time the month is added up. The same when all that comes is money, or a report from somebody of ours.
## A job left tonight, or a paper on the hooks, is there on the first evening it can be done, and that is where it leads when that comes first.
## "left" says which job that is. Whoever has gone home from the same one the evening before has chosen to leave it, and goes on to what comes
## next: see Firm.note_left(). "hooks" is who has a paper left that can be done tomorrow, when that is why it leads there.
static func rest(sim: NetworkSim, state: Dictionary) -> Dictionary:
	if NightGuest.is_on(sim.firm):
		return {"day": sim.firm.day + 1, "text": str(GameDate.of(sim.firm.day + 1)["text"]), "idle": true, "known": true, "waits": false, "why": "", "passes": false, "over": false,
				"hooks": [], "left": ""}.merged(_marked(sim.firm))
	var has_paper: bool = GuidePhone.hangs(state) and Guide.step(state) == GuidePhone.PAPER
	state = GuidePhone.without(state)
	# Whoever ends the day in the office is told what one in the garage would be: the days are the same.
	if GuideSites.has_calendar(state):
		state = GuideSites.seen_from_garage(state)
	var step: String = Guide.step_after_page(state)
	var idle: bool = Guide.is_idle(step)
	# A box that may stay in its box keeps nobody here, so going home leads as far as without it.
	# After the first part of the story nothing is in a hurry either. What a customer has asked for
	# waits, and going home still leads to the next thing and not to the same evening again.
	var needed: Dictionary = sim.firm.needed() if idle or step == "box_here" or (_can_wait(sim, state) and not sim.firm.night_call.is_on()) else {"day": -1}
	var last: int = sim.firm.day + sim.firm.rest_max()
	var over: bool = idle and sim.firm.is_story_over()
	# The last month is still to be told. The same when all that is left waits for the player: a job on its hook is there tomorrow and next week.
	var can_hang: bool = not over and int(needed["day"]) < 0 and (sim.firm.is_at_the_end() or sim.firm.is_held_up() or (GuideSites.is_on(state) and sim.firm.is_only_told())) and not sim.firm.night_call.is_on()
	if over:
		needed = {"day": sim.firm.day + 1, "known": true}
	elif can_hang:
		needed = {"day": OutWork._bill_day_from(sim.firm, sim.firm.day + 1), "known": true, "why": sim.firm.customers.calendar_line("month")}
	if int(needed["day"]) < 0:
		needed = {"day": sim.firm.day + 1, "known": true}
	elif int(needed["day"]) > last:
		needed = {"day": last, "known": false}
	var left: String = ""
	if not over and not sim.firm.night_call.is_on():
		var job: Dictionary = _first_job(sim, state, "" if idle or step == "box_here" else step, int(needed["day"]))
		if int(job["day"]) >= 0:
			needed = {"day": job["day"], "known": true}
			left = str(job["left"])
	if PhoneNight.is_on(sim.firm) and int(needed["day"]) < PhoneWeek.monday(sim.firm):
		needed["day"] = PhoneWeek.monday(sim.firm)  # after that night the weekend is for sleeping
	var hooks: Array = GuideErrands.fitting(_as_if(sim, state, sim.firm.day + 1)) if idle and not over and not sim.firm.night_call.is_on() and int(needed["day"]) == sim.firm.day + 1 else []
	if not hooks.is_empty():
		needed["known"] = true  # there is a reason to come back tomorrow whatever else comes, so the date gives nothing away
	return {"day": needed["day"], "text": str(GameDate.of(int(needed["day"]))["text"]), "idle": idle and not has_paper, "known": needed["known"],
			"waits": has_paper or not idle and step != "box_here" and not sim.firm.night_call.is_on(),
			"why": needed.get("why", ""), "passes": bool(needed["known"]) and sim.firm.passes_something(int(needed["day"])), "over": over,
			"hooks": hooks, "left": left}.merged(_marked(sim.firm))


## {"marks": [{"day", "mark"}]}: what somebody has said the date of, in the few words one writes in a calendar. {} when nobody has.
static func _marked(firm: Firm) -> Dictionary:
	var out: Array[Dictionary] = []
	for event: Dictionary in firm._waiting():
		if str(event.get("mark", "")) != "" and int(event["day"]) > firm.day:
			out.append({"day": int(event["day"]), "mark": str(event["mark"])})
	return {} if out.is_empty() else {"marks": out}


## The first evening before `until` on which something that is there now can be done: {"day", "left"}, with -1 when there is none. Nobody opens
## at the dentist's on a Friday, or at the school on a Saturday. `step` is what can be done tonight, or "". A paper on the hooks counts too, and so
## does something that is off at the dentist's, on the next evening she is open late. What was left the evening before counts no more. A paper that
## somebody else will do instead has its last evening in what is on its way.
static func _first_job(sim: NetworkSim, state: Dictionary, step: String, until: int) -> Dictionary:
	var firm: Firm = sim.firm
	var out: Dictionary = {"day": -1, "left": ""}
	for what: String in _what_is_left(sim, step):
		if firm.has_seen(what):
			continue
		# The papers count when something else comes tomorrow as well: they keep the player here only once.
		var end: int = maxi(until, firm.day + 2) if what == Errands.left_key(firm) else until
		var at: int = OutWork.open_day_from(firm, firm.day + 1) if what == LEFT_AT_CLINIC else _day_for_a_job(sim, state, end)
		if at >= 0 and at < end and (int(out["day"]) < 0 or at < int(out["day"])):
			out = {"day": at, "left": what}
	return out


## What can be left tonight, each by a name that fits among the things that have been seen: the job, or the papers on the hooks, and the dentist's.
static func _what_is_left(sim: NetworkSim, step: String) -> PackedStringArray:
	var out: PackedStringArray = []
	var is_papers: bool = step == "" or step.begins_with("paper") or step.begins_with("errand")  # that is what the guide calls them
	if is_papers and not sim.firm.errands.open_papers().is_empty():
		out.append(Errands.left_key(sim.firm))
	elif step != "" and not _is_only_today(step):
		out.append((Firm.LEFT + step).left(Firm.SEEN_KEY_MAX))
	if not sim.firm.errands.is_hanging(OutWork.CLINIC) and _is_dentist_waiting(sim):
		out.append(LEFT_AT_CLINIC)
	return out


static func _is_only_today(step: String) -> bool:
	return ONLY_TODAY.has(step) or GuideShop.STEPS.has(step) or GuideMarch.STEPS.has(step) or GuideStandard.STEPS.has(step)


## The first evening before `until` with something to do when nothing happens until then, or -1. The guide is asked as if it were that evening:
## who is open and what fits in the day is taken from there, and all the rest is as now.
static func _day_for_a_job(sim: NetworkSim, state: Dictionary, until: int) -> int:
	for day: int in range(sim.firm.day + 1, until):
		var then: Dictionary = _as_if(sim, state, day)
		if not Guide.is_idle(Guide.step_after_page(then)) or not GuideErrands.fitting(then).is_empty():
			return day
	return -1


## The state as it would be on that day if nothing happened until then.
static func _as_if(sim: NetworkSim, state: Dictionary, day: int) -> Dictionary:
	var then: Dictionary = state.duplicate()
	var firm: Dictionary = (state["firm"] as Dictionary).duplicate()
	then["firm"] = firm
	firm["day"] = day
	if firm.has("clinic"):
		firm["clinic"] = (firm["clinic"] as Dictionary).duplicate()
		firm["clinic"]["open_tonight"] = OutWork.is_late_open(sim.firm, day)
	if firm.has("errands"):
		firm["errands"] = (firm["errands"] as Dictionary).duplicate()
		firm["errands"]["left"] = sim.firm.errands.room()
		# What somebody else has done by then does not hang there any more.
		firm["errands"]["papers"] = (firm["errands"]["papers"] as Array).filter(func(one: Dictionary) -> bool:
			return str(one["state"]) != Errands.OPEN or not Errands.info(str(one["id"])).has("lost_after") or Errands.lost_day(one) > day).map(func(one: Dictionary) -> Dictionary:
				# A new day: nobody has been driven to or called yet.
				return one.merged({"size": 0 if Sites.is_ours(sim, str(one["place"])) else int(Errands.file()["going"]), "phone_size": int(Errands.file()["desk"])}, true))
	return then


## Something does not work there. That a box has not been told to remember it is no reason to come back for.
static func _is_dentist_waiting(sim: NetworkSim) -> bool:
	return Sites.is_known(sim, OutWork.CLINIC) and (sim.how_site(OutWork.CLINIC)["needs"] as Array).any(func(need: Dictionary) -> bool: return not bool(need["ok"]))


func validate(sim: NetworkSim) -> Dictionary:
	if sim.firm.auction.is_there():
		return refuse("AUCTION_NOT_HOME", sim.error_text("AUCTION_NOT_HOME"))
	if sim.firm.spring.is_there() or HomeDay.is_there(sim.firm):
		return refuse("SPRING_STILL_THERE", sim.error_text("SPRING_STILL_THERE"))
	if sim.place == ShopDay.SITE:
		return refuse("SHOP_STILL_THERE", sim.error_text("SHOP_STILL_THERE"))
	if sim.firm.standard.is_on() and sim.firm.standard.at != "":
		return refuse("AWAY", sim.error_text("PAPER_STILL_THERE", {"place": Sites.called(sim, sim.firm.standard.at)}))
	if sim.place == Roofs.SITE:
		return refuse("ROOFS_NOT_DOWN", sim.error_text("ROOFS_NOT_DOWN"))
	if sim.place == RaceDay.SITE:
		return refuse("RACE_NOT_HOME", sim.error_text("RACE_NOT_HOME"))
	if sim.firm.night_call.is_on():
		var home: Dictionary = NightRules.check_home(sim)
		if not bool(home["ok"]):
			return home
	var from_clinic: Dictionary = NightGuest.check_home(sim)
	if not bool(from_clinic["ok"]):
		return from_clinic
	if sim.firm.upkeep.is_in_hand():
		var why: String = "STOP_GO_HOME" if str(sim.firm.upkeep.stop["hands"]) == Upkeep.OPEN else ("STOP_GO_HOME_CABLE" if sim.hosting.power else "STOP_GO_HOME_IN")
		return refuse("STOP_OPEN", sim.error_text(why))
	if to_day == -1 or (to_day > sim.firm.day and to_day <= sim.firm.day + sim.firm.rest_max()):
		return accept()
	return refuse("BAD_DAY", sim.error_text("BAD_DAY", {"max": sim.firm.rest_max()}))


## After the first part of the story what somebody has asked for can wait. Somebody who is cut off cannot.
static func _can_wait(sim: NetworkSim, state: Dictionary) -> bool:
	return sim.firm.chapter_seen() and Guide.in_trouble(state) == ""


## The first invoice that is paid. Every one after it is a line on the card and in the book.
static func _is_first_money(event: Dictionary) -> bool:
	return str(event["type"]) == "paid" and int(event.get("invoice", 0)) == 1


## Nothing waits, no page has come and no paper on the hooks can be done. The one about who has the phone is no evening by itself.
static func _is_free(state: Dictionary) -> bool:
	return Guide.is_idle(Guide.step(GuidePhone.without(state))) and GuideErrands.fitting(state).is_empty()


## Nobody else picks up the phone in the garage.
static func _rings(state: Dictionary) -> bool:
	return str(Guide.targets(state).get("thing", "")) == "phone"


func apply(sim: NetworkSim) -> Dictionary:
	var from: int = sim.firm.day
	var here: Dictionary = sim.get_state()
	var until: Dictionary = rest(sim, here)
	if sim.firm.note_story_over(bool(until["over"])):
		here = sim.get_state()
		until = rest(sim, here)
	if GuidePhone.hangs(here) and Guide.step(here) == GuidePhone.PAPER:
		PhoneRota.set_to(sim.firm, PhoneRota.PLAYER)  # the card said so, and the player went home
		here = sim.get_state()
	# A customer who has written about a stop is read first.
	if sim.is_night_call_due() and Guide.minded_by(here) == "" and Guide.late_for(here) == "":
		sim.begin_night()
		return {"day": from, "days": 0, "events": [{"type": "night_call", "day": from}], "months": []}
	if NightGuest.is_due(sim):
		NightGuest.begin(sim)
		return {"day": from, "days": 0, "events": [{"type": "night_phone", "day": from}], "months": []}
	if PhoneNight.is_due(sim):
		PhoneNight.begin(sim)
		return {"day": from, "days": 0, "events": [{"type": "phone_night", "day": from}], "months": []}
	var ends_phone: bool = PhoneNight.is_on(sim.firm)
	if ends_phone:
		PhoneNight.leave(sim)
		here = sim.get_state()
	here = GuidePhone.without(here)
	if to_day == -1 and not sim.firm.night_call.is_on() and not NightGuest.is_on(sim.firm):
		var step: String = Guide.step_after_page(GuideSites.seen_from_garage(here) if GuideSites.has_calendar(here) else here)
		var there: PackedStringArray = _what_is_left(sim, "" if Guide.is_idle(step) or step == "box_here" else step)
		var left: String = str(until["left"])
		# Something else comes tomorrow, and the job is left tonight all the same.
		if left == "" and not Guide.is_idle(step) and step != "box_here" and not there.is_empty() and there[0] != LEFT_AT_CLINIC:
			left = there[0]
		sim.firm.note_left(left, there)
	var ends_guest: bool = NightGuest.is_on(sim.firm)
	if ends_guest:
		NightGuest.leave(sim)
		here = GuidePhone.without(sim.get_state())
	var ends_night: bool = sim.firm.night_call.is_on()
	var in_office: bool = sim.place == OutWork.OFFICE and GuideSites.has_calendar(here)
	var left_on_bench: String = GuideSites.waiting_elsewhere(here) if in_office else ""
	if in_office:
		here = GuideSites.seen_from_garage(here)
	var closed: int = sim.firm.months().size()
	var last: int = to_day if to_day != -1 else from + sim.firm.rest_max()
	if ends_night:
		sim.end_night()
	if ends_night or ends_guest:
		last = from + 1
	# One day is one day, whatever the guide says.
	var before: String = Guide.step_after_page(here) if last > from + 1 else ""
	# From the dentist's first call on the evening the calendar names is the evening the player is back. Only what
	# nobody could foresee comes before it, and that says so itself. A letter to read is not that: it lies there.
	var by_calendar: bool = to_day == -1 and not ends_night and not ends_guest and GuideSites.is_on(here)
	var promised: int = -1   ## the day the button named, when it named one
	if by_calendar or to_day == -1 and str(until["left"]) != "" and not ends_night and not ends_guest:
		last = int(until["day"])
	if by_calendar:
		promised = last if bool(until["known"]) else -1
	var events: Array[Dictionary] = []
	if ends_night:
		events.append({"type": "night_over", "day": from + 1})
	var out: Dictionary = {}
	while sim.firm.day < last:
		var today: Array[Dictionary] = sim.end_day(sim.firm.day + 1)
		today.append_array(StaffErrand.new_day(sim))
		events.append_array(today)
		if sim.after_command(type_name()):
			out["net_done"] = true
		if sim.firm.fibre_state() == "ordered":
			today = today.filter(func(event: Dictionary) -> bool: return str(event["type"]) != "arrived")
		if sim.firm.month_can_wait():
			today = today.filter(func(event: Dictionary) -> bool: return str(event["type"]) != "month_closed")
		if today.any(func(event: Dictionary) -> bool: return NEEDS_PLAYER.has(str(event["type"])) or bool(event.get("needs_player", false)) or _is_first_money(event)):
			break
		# The night at the clinic is over, and nothing there waits for anybody. Then the player is not brought back to a Saturday with nothing in it.
		if ends_guest and to_day == -1 and sim.firm.day == from + 1 and not NightGuest.is_on(sim.firm) and _is_free(sim.get_state()):
			by_calendar = GuideSites.is_on(sim.get_state())
			last = int(rest(sim, sim.get_state())["day"]) if by_calendar else last
			continue
		# The same with the Monday after the night with the phone: whoever wanted something that day keeps off it, and the paper alone is no evening.
		if ends_phone and by_calendar and sim.firm.day == last and last == PhoneWeek.monday(sim.firm) and _is_free(sim.get_state()):
			last = int(rest(sim, sim.get_state())["day"])
			promised = -1
			continue
		if sim.firm.day == last:
			break
		if by_calendar and not today.any(func(event: Dictionary) -> bool: return MAY_NEED_PLAYER.has(str(event["type"]))):
			continue
		var now: Dictionary = GuidePhone.without(sim.get_state())
		var step: String = Guide.step_on_the_way(now)
		# Eva's letter is no evening of its own: it lies on the bench until there is one.
		if Guide.is_idle(step) or step == "read_contract" and Guide.is_idle(before):
			if to_day == -1 and sim.firm.next_event().is_empty():
				break
		elif (to_day == -1 and not _can_wait(sim, now)) or step != before:
			break
	# Somebody calls from the clinic in the night of that day. When there is nothing to do before that, the evening is not spent looking for it.
	if by_calendar and sim.firm.day > from and NightGuest.is_due(sim) and _is_free(sim.get_state()):
		NightGuest.begin(sim)
		events.append({"type": "night_phone", "day": sim.firm.day})
	elif by_calendar and sim.firm.day > from and PhoneNight.is_due(sim) and _is_free(sim.get_state()) and not events.any(func(one: Dictionary) -> bool: return TO_READ.has(str(one["type"]))):
		PhoneNight.begin(sim)
		events.append({"type": "phone_night", "day": sim.firm.day})
	elif in_office and not AuctionDays.is_the_morning(sim.firm) and not SpringDays.is_the_morning(sim.firm) and not ThirdMonth.is_today(sim.firm) and not RoofDays.is_the_day(sim.firm) and not ShopDay.is_today(sim.firm) and not RaceDay.is_the_morning(sim.firm):  # those days say themselves where they begin
		var now: Dictionary = sim.get_state()
		# What was left lying yesterday calls nobody away from where he chose to be. What came tonight does.
		if GuideSites.is_at_the_bench(now) and (_rings(now) or Guide.step(now) != left_on_bench):
			events.append({"type": "at_the_bench", "day": sim.firm.day})
		else:
			sim.place = OutWork.OFFICE
			OutWork.arrive(sim)
			# From the garage Jocke says who stands there. Here nobody would have.
			if SiteTalk.is_micke_due(sim.get_state()):
				events.append({"type": "micke_there", "day": sim.firm.day})
	if Standard.is_open() and not SpringJob.is_open() and sim.firm.rented.has(OutWork.OFFICE) and not HomeDay.is_awaited(sim.firm):
		StandardRun.begin(sim)
	if sim.firm.day > from and not NightGuest.is_on(sim.firm) and GuidePhone.is_for_today(sim.get_state()):
		events.append({"type": GuidePhone.PAPER, "day": sim.firm.day})
	if promised > sim.firm.day:
		out["promised"] = promised
	out.merge({"day": sim.firm.day, "days": sim.firm.day - from, "events": events, "months": sim.firm.months().slice(closed).duplicate(true)})
	return out
