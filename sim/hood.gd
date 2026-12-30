class_name Hood
extends RefCounted
## The drying hood in the premises beside Gittan's shop. It draws 800 watts for as long as it is plugged
## in, whether anybody sits under it or not, and Gittan reads what it has used on the 25th.
##
## What is kept is in OfficeStep.hood: {"on", "since": when the counting began, in minutes since the first
## day, "minutes": what it had run before that this month, "told": Gittan has written about it}.

const ROOM := "office"
const MAIL := "gittan_hood"
## The same when it was Micke who sat under it all night.
const MAIL_MICKE := "gittan_hood_micke"
## What Micke writes when nobody woke him, with the hood on and with the plug out.
const MICKE_WARM := "micke_hood"
const MICKE_COLD := "micke_chair"


static func fresh() -> Dictionary:
	return {"on": false, "since": 0, "minutes": 0, "told": false}


## Takes a part of a save. {} when it is not one.
static func read(saved: Variant) -> Dictionary:
	if not saved is Dictionary:
		return {}
	var out: Dictionary = {}
	for key: String in fresh():
		out[key] = ClinicJob.whole((saved as Dictionary).get(key, null))
		if not ClinicJob.is_like(out[key], fresh()[key]):
			return {}
	return out if int(out["minutes"]) >= 0 else {}


static func now(firm: Firm) -> int:
	return firm.day * GameDate.DAY_MINUTES + firm.clock


static func plug(firm: Firm, on: bool) -> void:
	var hood: Dictionary = firm.office.hood
	hood["minutes"] = minutes(firm)
	hood["since"] = now(firm)
	hood["on"] = on


## How long it has run since the 25th.
static func minutes(firm: Firm) -> int:
	var hood: Dictionary = firm.office.hood
	return int(hood["minutes"]) + (maxi(0, now(firm) - int(hood["since"])) if bool(hood["on"]) else 0)


static func hours(firm: Firm) -> int:
	return roundi(minutes(firm) / 60.0)


## What that comes to, in whole kronor.
static func cost(firm: Firm) -> int:
	var facts: Dictionary = OutWork.value(ROOM, "hood")
	return roundi(hours(firm) * float(facts["watts"]) / 1000.0 * float(facts["kwh"]))


## For the state: {"on", "hours" and "cost" since the 25th, "told"}.
static func snapshot(firm: Firm) -> Dictionary:
	return {"on": bool(firm.office.hood["on"]), "hours": hours(firm), "cost": cost(firm), "told": bool(firm.office.hood["told"])}


## The 25th: what it has used goes on a row of its own, and the counting begins again. {} for nothing.
static func bill(firm: Firm, month: String) -> Dictionary:
	var used: int = hours(firm)
	var amount: int = cost(firm)
	firm.office.hood["minutes"] = 0
	firm.office.hood["since"] = now(firm)
	if amount <= 0:
		return {}
	var text: String = str(OutWork.read_file(OutWork.CARDS_PATH)["book"]["hood"]).format({"month": month, "hours": used})
	return {"type": "hood_bill", "day": firm.day, "amount": amount, "hours": used, "lent": firm._pay(amount, text, Firm.OUT)}


## Micke asked to be woken before the player went home, and was not.
static func has_micke_slept(firm: Firm) -> bool:
	return firm.office.micke and firm.office.micke_day == firm.day - 1 and not firm.clinic.heard.has(SiteTalk.WOKEN)


## The evening after, Gittan has heard it through the wall. She writes about it once. Micke writes too, when he was
## left there. Nobody has to come in for the sake of that.
static func new_day(firm: Firm, out: Array[Dictionary]) -> void:
	var hood: Dictionary = firm.office.hood
	var slept: bool = has_micke_slept(firm)
	if slept:
		firm.clinic.write(MICKE_WARM if bool(hood["on"]) else MICKE_COLD, firm.day)
		out.append({"type": "asked_micke", "day": firm.day})
	if not bool(hood["on"]) or bool(hood["told"]):
		return
	hood["told"] = true
	firm.clinic.write(MAIL_MICKE if slept else MAIL, firm.day)
	out.append({"type": "asked_gittan", "day": firm.day, "needs_player": true})
