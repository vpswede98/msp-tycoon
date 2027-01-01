class_name ClinicOutage
extends RefCounted
## When something the clinic had working is off and stays off after the player has gone home, whoever did it and
## from wherever. Birgitta writes about it the next morning, once for each thing, and Eva does not pay for a
## month in which it was off on the 25th. What works is always asked of SiteCheck. What has been said is
## kept in ClinicJob: "told" on a line in `cut`, and "over" on Eva's mail when all has worked again since.

const MAIL := "birgitta_off"
const UNPAID := "eva_not_paid"


## The ids in "needs" that ought to work and do not. The internet in the waiting room was off when the player
## was first called, and is theirs to look after from the second job on.
static func off(sim: NetworkSim) -> Array[String]:
	var clinic: ClinicJob = sim.firm.clinic
	var out: Array[String] = []
	if not clinic.has_come_to(ClinicJob.MENDED):
		return out
	for need: Dictionary in sim.how_site(OutWork.CLINIC)["needs"]:
		if not bool(need["ok"]) and (str(need["id"]) != "guest_out" or clinic.has_come_to(ClinicJob.APART)):
			out.append(str(need["id"]))
	return out


## What Eva does not pay for. A plug somebody else pulled out in the evening is nothing to blame us for, so while it is out only what
## she had been told about before counts.
static func unpaid(sim: NetworkSim) -> Array[String]:
	var gone: Array[String] = off(sim)
	if not Care.has_plug_out(sim.firm):
		return gone
	return gone.filter(func(thing: String) -> bool: return is_told(sim.firm.clinic, thing))


## The line in the list of what went off that is about this thing and is not over, or {}.
static func _open(clinic: ClinicJob, thing: String) -> Dictionary:
	for entry: Dictionary in clinic.cut:
		if str(entry["thing"]) == thing and not bool(entry.get("back", false)):
			return entry
	return {}


## True from when something went off until it works, as far as anybody has noticed. For what lies ahead,
## where there is nothing to try.
static func is_on(clinic: ClinicJob) -> bool:
	return clinic.has_come_to(ClinicJob.MENDED) and clinic.cut.any(func(entry: Dictionary) -> bool:
		return not bool(entry.get("back", false)) and (str(entry["thing"]) != "guest_out" or clinic.has_come_to(ClinicJob.APART)))


static func is_told(clinic: ClinicJob, thing: String) -> bool:
	return _open(clinic, thing).has("told") or (clinic.meter == "off" and clinic.meter_lost.has(thing))


## These work again, and she has seen it. It goes into the notebook with the time. Returns the ones that were off.
static func is_back(firm: Firm, now: Array) -> Array:
	var out: Array = []
	for entry: Dictionary in firm.clinic.cut:
		if not bool(entry.get("back", false)) and now.has(str(entry["thing"])):
			entry["back"] = true
			out.append(entry["thing"])
			firm.clinic.note("back", firm.day, firm.clock, str(entry["thing"]))
	return out


## Somebody at the clinic has written about these today.
static func tell(clinic: ClinicJob, things: Array, today: int) -> void:
	for thing: String in things:
		var entry: Dictionary = _open(clinic, thing)
		if entry.is_empty():
			# It went off without the player being there, so it is nobody's evening and nothing is taken off for it.
			entry = {"thing": thing, "day": today, "minutes": 0, "for": "later", "back": false}
			clinic.cut.append(entry)
		entry["told"] = today


## A new morning. Runs after the meter, which has a mail of its own.
static func new_day(sim: NetworkSim, out: Array[Dictionary]) -> void:
	var clinic: ClinicJob = sim.firm.clinic
	if not clinic.has_come_to(ClinicJob.MENDED):
		return
	var now: Array[String] = OutWork.works(sim)
	for entry: Dictionary in clinic.cut:
		if now.has(str(entry["thing"])):
			entry["back"] = true
	var gone: Array[String] = off(sim)
	if gone.is_empty():
		for mail: Dictionary in clinic.mails:
			if str(mail["id"]) == UNPAID:
				mail["over"] = true
	var news: Array = gone.filter(func(thing: String) -> bool: return not is_told(clinic, thing))
	# The morning after a plug has been out she calls instead: see Care.
	if news.is_empty() or not GameDate.is_working_day(sim.firm.day) or Care.has_plug_out(sim.firm):
		return
	tell(clinic, news, sim.firm.day)
	clinic.write(MAIL, sim.firm.day, -1, {"things": OutWork.things_text(news)})
	out.append({"type": "clinic_off", "day": sim.firm.day, "needs_player": true})


## The 25th, and something is off. Eva says why there is no money, once until it has worked again.
## Whoever has left the clinic's paper on its hook has read there that she does not pay on that day, and is not brought in for it.
static func not_paid(firm: Firm, gone: Array, month: String) -> Dictionary:
	var said: bool = firm.clinic.mails.any(func(mail: Dictionary) -> bool: return str(mail["id"]) == UNPAID and not bool(mail.get("over", false)))
	if not said:
		firm.clinic.write(UNPAID, firm.day, -1, {"month": month, "things": OutWork.things_text(gone)})
	return {"type": "clinic_not_paid", "day": firm.day, "needs_player": not said and not firm.errands.is_hanging(OutWork.CLINIC)}
