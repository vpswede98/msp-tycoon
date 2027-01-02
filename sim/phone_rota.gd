class_name PhoneRota
extends RefCounted
## Who has the phone at night: a paper on the wall in our office, with a name for each of the seven days. Each answer says what it costs before it is chosen, and holds until
## another name is written there. It waits for the next evening that has something else in it, three days after the night or twelve. Whoever goes home with the card on it has let the
## player's own name stand. See PhoneWeek and EndDayCommand.

const PLAYER := "player"
const STAFF := "staff"
const ZEB := "zeb"
const JOCKE := "jocke"
const NOBODY := "nobody"
## In the order they are on the paper. Zeb offers, and can't.
const WHO: PackedStringArray = ["player", "staff", "jocke", "nobody"]
const ON_PAPER: PackedStringArray = ["player", "staff", "zeb", "jocke", "nobody"]


static func _value(key: String) -> Variant:
	return (PhoneWeek.value("rota") as Dictionary)[key]


static func options(firm: Firm) -> Array:
	return Array(ON_PAPER).filter(func(who: String) -> bool:
		return who != STAFF and who != ZEB or who == STAFF and firm.staff.works_here() or who == ZEB and Zeb.is_open() and firm.zeb.stage == Zeb.WORKS)


static func check(sim: NetworkSim, who: String) -> Dictionary:
	var firm: Firm = sim.firm
	if not PhoneWeek.is_on(firm) or not str(PhoneWeek.of(firm)["stage"]) in [PhoneWeek.MONDAY, PhoneWeek.AFTER]:
		return SpringJob.refuse(sim, "PHONE_NO_PAPER")
	if sim.place != OutWork.OFFICE:
		return SpringJob.refuse(sim, "PHONE_PAPER_AT_OFFICE")
	if who == ZEB:
		return SpringJob.refuse(sim, "PHONE_NOT_ZEB", {}, "who")
	if not options(firm).has(who):
		return SpringJob.refuse(sim, "PHONE_NO_SUCH_NAME", {}, "who")
	return NetCommand.accept() if str(PhoneWeek.of(firm)["rota"]) != who else SpringJob.refuse(sim, "PHONE_SAME_NAME", {}, "who")


## The reply has "text": what comes of it at once.
static func write(sim: NetworkSim, who: String) -> Dictionary:
	set_to(sim.firm, who)
	var texts: Dictionary = PhoneWeek.words()["rota"]["took"]
	return {"text": PhoneWeek.fill(sim.firm, str(texts[who if who != NOBODY else "nobody_" + str(PhoneWeek.of(sim.firm)["who"])]))}


static func set_to(firm: Firm, who: String) -> void:
	PhoneWeek.of(firm).merge({"stage": PhoneWeek.AFTER, "rota": who, "rota_day": firm.day, "turn": false}, true)


# ---------------------------------------------------------------------------
# The days

static func new_day(firm: Firm, out: Array[Dictionary]) -> void:
	var its: Dictionary = PhoneWeek.of(firm)
	if str(its["stage"]) != PhoneWeek.AFTER:
		return
	if str(its["rota"]) == STAFF and not firm.staff.works_here():
		set_to(firm, PLAYER)
	if str(its["rota"]) == STAFF and GameDate.weekday_of(firm.day) == 0 and firm.day > int(its["rota_day"]):
		its["turn"] = not bool(its["turn"])
		its["weeks"] += 1 if bool(its["turn"]) else 0
	if str(its["rota"]) == JOCKE and not bool(its["mentioned"]) and firm.day >= maxi(PhoneWeek.date(_value("jocke_day")), int(its["rota_day"]) + 7) and GameDate.is_working_day(firm.day):
		its["mentioned"] = true
		out.append({"type": "phone_jocke_" + str(its["who"]), "day": firm.day})


## On the day bills are paid: the weeks somebody has had it, and what nobody at night costs. For Firm.
static func money(firm: Firm) -> Array[Dictionary]:
	if not PhoneWeek.is_on(firm) or int(GameDate.of(firm.day)["day"]) != int(firm.isp_value("bill_day")):
		return []
	var its: Dictionary = PhoneWeek.of(firm)
	var texts: Dictionary = PhoneWeek.words()["book"]
	var weeks: int = int(its["weeks"])
	if weeks > 0:
		firm._pay(weeks * int(_value("staff_week")), PhoneWeek.fill(firm, str(texts["staff" if firm.staff.works_here() else "staff_gone"]), {"weeks": str(texts["week" if weeks == 1 else "weeks"]).format({"n": weeks})}), Firm.OUT)
		its["weeks"] = 0
	if str(its["rota"]) == NOBODY and firm.day > int(its["rota_day"]):
		firm._write(-int(_value("off")), PhoneWeek.fill(firm, str(texts["off"])), Firm.OUT)
	return []


# ---------------------------------------------------------------------------
# What Jocke says about that night when the paper waits. It can be twelve days ago, so he names the night and no day

## How it went, in the name of what is said about it.
static func how_it_went(its: Dictionary) -> String:
	if not bool(its["hit"]):
		return "slept" if str(its["why"]) == PhoneWeek.ROOFS else ""
	var heard: bool = (its["calls"] as Array).any(func(one: Dictionary) -> bool: return PhoneNight.ABOUT_IT.has(str(one["who"])) and str(one["said"]) != "")
	if not heard:
		return "nobody"
	# Somebody who was told that it is over has stopped writing.
	if str(its["writes"]) == "yes" and str(its["when"]) != "is_back":
		return "all_" + str(its["who"])
	if str(its["when"]) in ["half_past", "knew", "is_back"]:
		return "right" if int(its["promised_at"]) >= 0 else "at_once"
	return "some"


static func said_on_monday(firm: Firm) -> String:
	var its: Dictionary = PhoneWeek.of(firm)
	var texts: Dictionary = PhoneWeek.words()["jocke_monday"]
	var parts: PackedStringArray = []
	if how_it_went(its) != "":
		parts.append(str(texts[how_it_went(its)]))
	if str(its["why"]) == PhoneWeek.RULE:
		parts.append(str(texts["rule"]))
	parts.append(str(texts["rota"]).strip_edges())
	return PhoneWeek.fill(firm, " ".join(parts))


static func snapshot(firm: Firm) -> Dictionary:
	var its: Dictionary = PhoneWeek.of(firm)
	var texts: Dictionary = PhoneWeek.words()["rota"]
	return {"title": texts["title"], "head": texts["head"], "asks": str(its["stage"]) == PhoneWeek.MONDAY, "monday": said_on_monday(firm), "days": _names(firm, its, texts), "struck": str(texts["player"]) if not str(its["rota"]) in ["", PLAYER] else "", "now": str(its["rota"]) if str(its["rota"]) != "" else PLAYER,
			"options": options(firm).map(func(who: String) -> Dictionary:
				var one: Dictionary = texts["who"][who]
				return {"id": who, "name": PhoneWeek.fill(firm, str(one["name"])), "says": PhoneWeek.fill(firm, str(one["says"])), "cost": PhoneWeek.fill(firm, str(one["cost"])), "writes": _name_of(firm, who, texts), "can": who != ZEB, "calls": PhoneWeek.fill(firm, str(texts["call"])) if who == NOBODY else ""})}


## Whose name stands at each of the seven days.
static func _names(firm: Firm, its: Dictionary, texts: Dictionary) -> Array:
	var name: String = _name_of(firm, str(its["rota"]), texts)
	return (texts["days"] as Array).map(func(day: String) -> Dictionary: return {"day": day, "name": name})


static func _name_of(firm: Firm, who: String, texts: Dictionary) -> String:
	match who:
		STAFF:
			return PhoneWeek.fill(firm, "{staff}")
		ZEB:
			return "Zeb"
		JOCKE:
			return "Jocke"
		NOBODY:
			return str(texts["nobody"])
	return str(texts["player"])
