class_name PhoneWeek
extends RefCounted
## The week we have the phone at night. Somebody has been promised that a person answers, and the first night of it is the one to Saturday 21 March 2009. Nothing is mended in it.
##
## The state is the dictionary SpringJob.phone, {} until the letter about the street comes. This class has the dates, that letter and the one question only the network can answer: does
## anybody notice when the garage's own line is dark? The night is in PhoneNight, who has the phone after it in PhoneRota, and what comes next in GuidePhone. The figures are in
## data/phone_week.json and the words in data/phone_week_words.json. internal/PHONE_WEEK_BUILD.md is the contract.

const PATH := "res://data/phone_week.json"
const WORDS := "res://data/phone_week_words.json"
## The third letter on the desk, beside "homes" and "shop".
const LETTER := "street"
const BAROMETERS := "shop_barometers"
## In NetworkSim._tried_out: the cable in the street is cut.
const STREET := "street"

const WAITS := "waits"        ## the letter has come
const NIGHT := "night"
const MONDAY := "monday"      ## nobody has written on the paper yet
const AFTER := "after"
const STAGES: PackedStringArray = ["waits", "night", "monday", "after"]

const ROOFS := "roofs"        ## the server got out over the roofs
const ELSEWHERE := "elsewhere"
const RULE := "rule"          ## it did, and the home did not let it in
const LINE := "line"
const WHYS: PackedStringArray = ["", "roofs", "elsewhere", "rule", "line"]

const BLANK_TALK: Dictionary = {"call": "", "said": [], "last": []}


static func file() -> Dictionary:
	return OutWork.read_file(PATH)


static func value(key: String) -> Variant:
	return file()[key]


static func words() -> Dictionary:
	return OutWork.read_file(WORDS)


## "calls" is what has been answered or not, [{"who", "at", "said"}], with the call's own name in "who" and the last thing said in "said": "" when nobody answered. "found" and
## "told" are what the player has found out and said, "when" what they said about the time and "writes" whether she writes by hand. "rings" is the call that rings now, "talk" the one
## that is going on. "lets_in" is whose address the home lets in to the medicine list. "off" is the first month with nobody at night, "weeks" those somebody else is paid for.
static func blank() -> Dictionary:
	return {"stage": WAITS, "letter_day": -1, "night_day": -1, "letter_read": false, "opened": false, "who": "", "lets_in": [], "hit": false, "why": "", "at": PhoneNight.BED, "calls": [], "rings": "", "talk": {},
			"rune": "", "rune_next": -1, "found": [], "told": [], "when": "", "writes": "", "promised_at": -1, "again_at": -1, "coffee": false, "said_back": false, "over": false,
			"rota": "", "rota_day": -1, "weeks": 0, "turn": false, "mentioned": false}


static func of(firm: Firm) -> Dictionary:
	return firm.spring.phone


static func is_on(firm: Firm) -> bool:
	return not of(firm).is_empty()


static func date(part: Dictionary) -> int:
	return GameDate.day_of(int(part["year"]), int(part["month"]), int(part["day"]))


static func event(firm: Firm, type: String, more: Dictionary = {}) -> Dictionary:
	return {"type": type, "day": firm.day, "needs_player": true}.merged(more, true)


# ---------------------------------------------------------------------------
# The dates

## Whoever got us first has been promised that somebody answers. That begins when the first home is done, or when the two shops have moved to us.
static func is_ready(firm: Firm) -> bool:
	return SpringJob.is_open() and firm.spring.stage == SpringJob.OVER and not is_on(firm) and firm.spring.first != "" and (HomeDay.is_over(firm) if firm.spring.first == SpringJob.HOMES else ShopDay.is_over(firm))


## The first Friday from this day on that the letter can come, a day with post: two weeks before a Friday and a Monday that are working days.
static func letter_from(from: int) -> int:
	var at: int = maxi(from, date(value("letter")))
	while GameDate.weekday_of(at) != 4 or not GameDate.is_working_day(at) or not GameDate.is_working_day(at + int(value("night_after"))) or not GameDate.is_working_day(at + int(value("night_after")) + 3):
		at += 1
	return at


## Nobody else has the Friday or the Monday, as far as it is known two weeks before, and neither is the day the bills are paid: that evening has its own.
static func is_free(firm: Firm, night: int) -> bool:
	var others: Array[int] = SpringDays.taken(firm)
	var race: int = RaceDay.taken(firm)
	if race >= night and race <= night + 3:
		return false  # nobody is up half the night before race day
	for day: int in [night, night + 3]:
		if others.has(day) or March.is_on(firm) and March.takes(firm, day) or OutWork._bill_day_from(firm, day) == day:
			return false
	return true


## The night, the weekend and the Monday are taken by this: for whoever looks for an evening of their own.
static func holds(firm: Firm, day: int) -> bool:
	return taken(firm).has(day)


static func monday(firm: Firm) -> int:
	return int(of(firm)["night_day"]) + 3


static func taken(firm: Firm) -> Array[int]:
	if not is_on(firm) or str(of(firm)["stage"]) == AFTER:
		return []
	var night: int = int(of(firm)["night_day"])
	return [night, night + 1, night + 2, night + 3]


## For Firm._waiting(). Nobody knows of the letter before it has come, and nobody says that it has.
## The paper on Monday is a job that can be left, and then the way home leads past it: see EndDayCommand.rest().
static func waiting(firm: Firm) -> Array[Dictionary]:
	if not is_on(firm):
		return []
	var texts: Dictionary = words()["calendar"]
	match str(of(firm)["stage"]):
		WAITS:
			return [{"day": maxi(firm.day + 1, int(of(firm)["night_day"])), "text": str(texts["night"]), "told": true}]
		NIGHT:
			return [{"day": monday(firm), "text": str(texts["rota"]), "told": true}]
	return []


static func new_day(sim: NetworkSim, out: Array[Dictionary]) -> void:
	var firm: Firm = sim.firm
	if is_ready(firm) and firm.day == letter_from(firm.day) and is_free(firm, firm.day + int(value("night_after"))):
		_letter_comes(sim)
		return
	if not is_on(firm):
		return
	var its: Dictionary = of(firm)
	match str(its["stage"]):
		WAITS:
			if firm.day == int(its["night_day"]):
				out.append(event(firm, "phone_week"))
			elif firm.day > int(its["night_day"]):  # something else had that night
				its.merge({"stage": AFTER, "over": true, "rota": PhoneRota.PLAYER, "rota_day": firm.day}, true)
		MONDAY:
			if firm.day == monday(firm):
				out.append(event(firm, "phone_rota"))
			elif firm.day >= GameDate.add_working_days(monday(firm), int((value("rota") as Dictionary)["wait"])):
				PhoneRota.set_to(firm, PhoneRota.PLAYER)
	PhoneRota.new_day(firm, out)


static func _letter_comes(sim: NetworkSim) -> void:
	var firm: Firm = sim.firm
	var its: Dictionary = blank()
	its.merge({"letter_day": firm.day, "night_day": firm.day + int(value("night_after")), "who": firm.spring.first}, true)
	its["lets_in"] = [NetworkSim.GARAGE]
	if gets_out_without_the_line(sim):
		(its["lets_in"] as Array).append(OutWork.OFFICE)  # whoever writes the rule knows of both ways out
	firm.spring.phone = its


# ---------------------------------------------------------------------------
# The letter

static func letter(firm: Firm) -> Dictionary:
	var out: Dictionary = (words()["letter"] as Dictionary).duplicate(true)
	out["lines"] = (out["lines"] as Array).map(func(line: String) -> String: return fill(firm, line))
	return out


static func check_read(sim: NetworkSim) -> Dictionary:
	if not is_on(sim.firm):
		return SpringJob.refuse(sim, "SPRING_NO_LETTER", {}, "which")
	return NetCommand.accept() if sim.place == OutWork.OFFICE else SpringJob.refuse(sim, "SPRING_LETTER_AT_OFFICE")


## "opened" is what lies on the desk. Who reads it afterwards has not known of it that night, so only what is read before counts.
static func read_letter(sim: NetworkSim) -> Dictionary:
	of(sim.firm)["opened"] = true
	if str(of(sim.firm)["stage"]) == WAITS:
		of(sim.firm)["letter_read"] = true
	return letter(sim.firm)


# ---------------------------------------------------------------------------
# What the network says. It is asked of a copy with the cable in the street cut, so nothing of it is left behind.

static func _with_the_street_dark(sim: NetworkSim) -> NetworkSim:
	var other := NetworkSim.new(1)
	if not other.load_save(sim.to_save()):
		return null
	other._tried_out = STREET
	other._settle()
	return other


static func _gets_out(other: NetworkSim) -> bool:
	var there: Dictionary = value("out_there")
	return str(other.connect_port(str((value("copy") as Dictionary)["from"]), Ip.parse(str(there["address"])), int(there["port"]))["code"]) == "OK"


static func gets_out_without_the_line(sim: NetworkSim) -> bool:
	if sim.site_of(str((value("copy") as Dictionary)["from"])) != NetworkSim.GARAGE:
		return false
	var other: NetworkSim = _with_the_street_dark(sim)
	return other != null and _gets_out(other)


## Whether somebody has to call: {"hit", "why"}.
static func who_notices(sim: NetworkSim) -> Dictionary:
	var its: Dictionary = of(sim.firm)
	if str(its["who"]) != SpringJob.HOMES:
		# Whoever looks for the shop asks at the address its name leads to. When that is the garage's, no road out helps.
		var still_there: bool = _is_shop_found(_with_the_street_dark(sim))
		return {"hit": not still_there, "why": ELSEWHERE if still_there else LINE}
	var copy: Dictionary = value("copy")
	if sim.site_of(str(copy["from"])) != NetworkSim.GARAGE:
		return {"hit": false, "why": ELSEWHERE}
	var other: NetworkSim = _with_the_street_dark(sim)
	if other == null or not _gets_out(other):
		return {"hit": true, "why": LINE}
	return {"hit": false, "why": ROOFS} if _reaches_the_list(other, its["lets_in"], copy) else {"hit": true, "why": RULE}


## The man in Bergen looks for a barometer.
static func _is_shop_found(other: NetworkSim) -> bool:
	return other != null and str(ShopClock.where(other, BAROMETERS, other.name_memory.address(ShopDay.host_name(BAROMETERS)))["where"]) == "new"


## The home's router lets in those that were written in it, and nobody else, to the list on the medicine computer.
static func _reaches_the_list(other: NetworkSim, lets_in: Array, copy: Dictionary) -> bool:
	var list: String = str(copy["to"])
	if not other.is_present(list):
		return false
	var gate: String = str(copy["gate"])
	for site: String in lets_in:
		var from: int = IspLines.address_of(other, site)
		if site == NetworkSim.GARAGE and from < 0:
			continue
		other.add_rule(gate, {"action": FirewallRule.ALLOW, "from": Ip.to_text(from), "outside": 1, "proto": "tcp", "port": int(copy["port"]), "to_ip": SiteCheck._address(other.dev(list)), "to_port": int(copy["list_port"])})
		other.dev(gate).rules.push_front(other.dev(gate).rules.pop_back())
	other._settle()
	return str(other.connect_port(str(copy["from"]), other.port_address(gate + "/" + NetworkSim.WAN), int(copy["port"]))["code"]) == "OK"


# ---------------------------------------------------------------------------
# The words

static func fill(firm: Firm, text: String, more: Dictionary = {}) -> String:
	var its: Dictionary = of(firm)
	var all: Dictionary = words()
	var out: Dictionary = {"ours": str(value("number")), "staff": str(Staff.info(firm.staff.hired)["called"]) if firm.staff.hired != "" else "", "staff_week": SchoolWork.kr(int((value("rota") as Dictionary)["staff_week"])),
			"down": str(value("down")), "up": str(value("up")), "off": SchoolWork.kr(int((value("rota") as Dictionary)["off"]))}
	if not its.is_empty():
		var who: String = str(all["who_card"][its["who"]])
		out.merge({"date": GameDate.short_text(int(its["night_day"]) + 1), "who": who, "Who": who.left(1).to_upper() + who.substr(1), "customer": str(all["customer"][its["who"]]),
				"manager": str(all["rota"]["managers"][its["who"]])})
	out.merge(more, true)
	return text.format(out)


# ---------------------------------------------------------------------------
# In the state and in a save

static func snapshot(sim: NetworkSim) -> Dictionary:
	var firm: Firm = sim.firm
	if not is_on(firm):
		return {}
	var out: Dictionary = of(firm).duplicate(true)
	out["letter"] = letter(firm)
	out["number"] = str(value("number"))
	if str(out["stage"]) == NIGHT:
		out["night"] = PhoneNight.snapshot(sim)
	if str(out["stage"]) in [MONDAY, AFTER]:
		out["paper"] = PhoneRota.snapshot(firm)
	if str(out["why"]) == ROOFS and str(out["stage"]) in [MONDAY, AFTER]:
		out["lamp_line"] = fill(firm, str(words()["lamp"]["text"]))
	return out


## Whether this could have come to be, for a save.
static func is_sound(raw: Dictionary) -> bool:
	if raw.is_empty():
		return true
	if not Care._same_shape(raw, blank()) or not STAGES.has(str(raw["stage"])) or not SpringJob.BOTH.has(str(raw["who"])) or not WHYS.has(str(raw["why"])) or not str(raw["at"]) in PhoneNight.PLACES:
		return false
	if int(raw["letter_day"]) < 0 or int(raw["night_day"]) != int(raw["letter_day"]) + int(value("night_after")) or not Care._all_text(raw["lets_in"]) or not Care._all_text(raw["found"]) or not Care._all_text(raw["told"]):
		return false
	if not Care._each_like(raw["calls"], {"who": "", "at": 0, "said": ""}) or not (raw["calls"] as Array).all(func(one: Dictionary) -> bool: return PhoneNight.CALLS.has(str(one["who"]))):
		return false
	if str(raw["rings"]) != "" and not PhoneNight.CALLS.has(str(raw["rings"])) or not str(raw["rota"]) in ([""] + Array(PhoneRota.WHO)) or not str(raw["writes"]) in ["", "yes", "no"] or int(raw["weeks"]) < 0:
		return false
	var talk: Dictionary = raw["talk"]
	if not talk.is_empty() and (not Care._same_shape(talk, BLANK_TALK) or not (PhoneNight.CALLS.has(str(talk["call"])) or str(talk["call"]) == PhoneNight.MAN) or not Care._all_text(talk["said"]) or not Care._all_text(talk["last"])):
		return false
	return (str(raw["stage"]) == NIGHT or talk.is_empty() and str(raw["rings"]) == "") and (str(raw["stage"]) in [MONDAY, AFTER]) == bool(raw["over"])


static func fits(sim: NetworkSim) -> bool:
	if not is_on(sim.firm):
		return true
	var its: Dictionary = of(sim.firm)
	return int(its["letter_day"]) <= sim.firm.day and (str(its["stage"]) != NIGHT or int(its["night_day"]) == sim.firm.day) and sim.firm.spring.first == str(its["who"])
