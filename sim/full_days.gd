class_name FullDays
extends RefCounted
## What can be done on the same day. A day at work holds three or four things of different kinds, and then a good many days go by. So whatever comes
## in the autumn waits a little for whatever comes soon after it, and when the first is done and the player is back at a phone the next one begins.
##
## Nothing here has a state of its own. Each part still says for itself from which day it can come: Care.next_day() for the clinic, Zeb.ring_day for
## Zeb's customers, and ZebAlone, ZebAway and AuctionDays for the small calls. Those are never a reason to come back when there is another within
## `small_waits` days, and neither is Zeb who tells how it went with what he has built. A set-piece keeps its day: the night at the clinic, the auction
## and the night the power goes.

const PATH := "res://data/full_days.json"
## Commands that never lead on to something new on the same day.
const NOT_AFTER: PackedStringArray = ["end_day", "reset", "ping", "lookup", "connect"]


static func value(key: String) -> int:
	return int(OutWork.read_file(PATH)[key])


# ---------------------------------------------------------------------------
# Which day

## The day Zeb's next customer comes who could come from `from` on: the evening the clinic has soon after that, or `from` itself. Nobody comes on the
## night at the clinic. Whoever would have, comes on the Monday after it. `with_today` is for the morning itself.
static func zeb_day(firm: Firm, from: int, with_today: bool = false) -> int:
	var next: String = Care.next_stage(firm) if Care.is_open() and from >= 0 else ""
	if next == "" or (next == Care.PAPERS and not firm.errands.open_papers().is_empty()):
		return from
	var at: int = firm.day if with_today and Care.is_day_for(firm, next) else Care.next_day(firm)
	var out: int = from
	if next == Care.NIGHT:
		out = at + 3 if from >= at - 2 and from <= at + 3 else from
	elif at >= from and at - from <= value("waits") and ZebDays.arrives(firm, at) >= 0:
		out = at
	return from if firm.zeb.deal == "free" and ZebDays.out_this_month(firm, out, ZebDays.planned(firm)) else out


## The day an evening for the clinic begins that could come from `from` on: the first day somebody else has within `waits` days, or `from` itself.
static func care_from(firm: Firm, evening: String, from: int) -> int:
	if evening in [Care.NIGHT, Care.MONDAY] or not Zeb.is_open():
		return from
	var out: int = from + value("waits") + 1
	for at: int in _others(firm, evening):
		if at == from:
			return from
		if at > from and at < out:
			out = at
	return out if out <= from + value("waits") else from


static func _others(firm: Firm, evening: String) -> Array[int]:
	var out: Array[int] = []
	var zeb: Zeb = firm.zeb
	if zeb.stage == Zeb.WORKS and zeb.next_id() != "" and zeb.done.size() >= Zeb.summer().size():
		var at: int = zeb.ring_day if zeb.ring_day >= 0 else zeb.next_ring(firm.day, firm)
		out.append(ZebSame.fitting_day(firm, at) if zeb.next_id() == ZebSame.ID and at >= 0 else at)
	if evening == Care.LAMP:
		out.append(ZebAway.boy_day(firm))
	return out


## Zeb has built what was drawn, and calls when they have used it for a while: together with the clinic when that has an evening soon.
static func plan_report(firm: Firm) -> void:
	var soon: int = GameDate.add_working_days(firm.day, 1)
	firm.zeb.ring_day = soon
	var next: String = Care.next_stage(firm) if Care.is_open() else ""
	var at: int = Care.next_day(firm) if next != "" and not next in [Care.NIGHT, Care.MONDAY] else -1
	firm.zeb.ring_day = at if at > soon and at <= firm.day + value("small_waits") else soon


## He has gone home with a drawing and builds it, so nobody waits for the player.
static func is_building(firm: Firm) -> bool:
	return str(firm.zeb.call.get("state", "")) == Zeb.WAITS and int(firm.zeb.call.get("paper", ZebCall.BUILT)) == ZebCall.TAKEN and firm.zeb.ring_day > firm.day


## There is another evening within `small_waits` days, before `until`, so a small call can wait for it.
static func has_company(firm: Firm, until: int = 1 << 30) -> bool:
	var days: Array[int] = []
	if Care.is_open() and Care.next_stage(firm) != "":
		# Nobody calls on the night at the clinic. On the Monday after it they do.
		days.append(Care.next_day(firm) + (3 if Care.next_stage(firm) == Care.NIGHT else 0))
	if Zeb.is_open() and firm.zeb.stage == Zeb.WORKS:
		days.append(Zeb.next_evening(firm))
		days.append(ZebAway.boy_day(firm))
	return days.any(func(at: int) -> bool: return at > firm.day and at < until and at <= firm.day + value("small_waits"))


# ---------------------------------------------------------------------------
# The same day

## How much has been finished today.
static func count(firm: Firm) -> int:
	var today: int = firm.day
	var out: int = int(firm.school.stage == SchoolJob.OVER and firm.school.day == today) + int(str(firm.zeb.boy.get("state", "")) == ZebAway.DONE and int(firm.zeb.boy["day"]) == today)
	out += int(is_building(firm))
	for evening: String in firm.care.done:
		out += int(int(firm.care.done[evening]) == today and evening != Care.PAPERS)
	for one: Dictionary in firm.zeb.done:
		out += int(int(one["day"]) == today)
	for one: Dictionary in firm.errands.papers:
		out += int(str(one["state"]) == Errands.DONE and int(one.get("done_day", -1)) == today)
	return out


## Asked after everything the player does. When there is nothing left to do and somebody else is due, that begins now.
static func after(sim: NetworkSim, type: String) -> void:
	if NOT_AFTER.has(type) or sim.who != NetworkSim.PLAYER or not sim.place in [NetworkSim.GARAGE, OutWork.OFFICE] or not Care.is_open() or not Zeb.is_open():
		return
	if is_building(sim.firm):
		plan_report(sim.firm)  # what the clinic has next may have changed since he went
	var next: Callable = _what_is_due(sim)
	if not next.is_valid() or not _is_free(sim):
		return
	# After a morning somewhere there is a day at work, and then it is evening.
	sim.firm.clock = maxi(sim.firm.clock, sim.firm.evening())
	next.call()
	sim._settle()


static func _is_free(sim: NetworkSim) -> bool:
	var state: Dictionary = sim.get_state()
	if GuideSites.has_calendar(state):
		state = GuideSites.seen_from_garage(state)
	var step: String = Guide.step_after_page(state)
	return Guide.is_idle(step) or step == "box_here"


## What can begin now, or an empty Callable. The day is not made longer than `most`, but a small call always has room.
static func _what_is_due(sim: NetworkSim) -> Callable:
	var firm: Firm = sim.firm
	if firm.night_call.is_on() or NightGuest.is_on(firm) or firm.auction.is_there() or firm.spring.is_on() or not GameDate.is_working_day(firm.day):
		return Callable()
	var done: int = count(firm)
	if done == 0:
		return Callable()
	var next: String = Care.next_stage(firm)
	if done < value("most") and Zeb.is_due(sim, true) and not Zeb.is_held_back(sim) and firm.clock < GameDate.minutes_of(str(Zeb.value("rings_until"))):
		return func() -> void: Zeb.ring(sim)
	if ZebAlone.is_due(sim):
		return func() -> void: ZebAlone.ring(firm)
	if next != "" and done + Care.size_of(next) <= value("most") and Care.is_day_for(firm, next, true) and Care.is_quiet_for(sim, next):
		return func() -> void: Care.come(sim, next)
	if AuctionDays.can_tell_now(sim) >= 0:
		return func() -> void: AuctionDays.tell(sim, AuctionDays.can_tell_now(sim))
	if ZebAway.is_form_due(sim) and not (str(firm.zeb.mum.get("state", "")) == "done" and int(firm.zeb.mum["day"]) == firm.day):  # one of that family a day
		return func() -> void: ZebAway.ring_form(firm)
	return Callable()
