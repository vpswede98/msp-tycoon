class_name RaceDay
extends RefCounted
## Race day: a Saturday in April in an old gravel pit, where Micke's club wants the time on a big screen while the car is still rolling.
##
## This class holds the state and the course of the day: when it comes, what works, the heats, the final and the evening. The cables over the field
## are in RaceRoads, what people say in RaceTalk, and what Jocke wants next in GuideRace. Nothing of it is left to chance, and nothing of it goes by
## the clock: the heats go on when the game says that one is over, and only while everything works. internal/RACE_DAY_BUILD.md is the contract.

const PATH := "res://data/race.json"
const WORDS := "res://data/race_words.json"
const SITES_PATH := "res://data/race_site.json"
## In "place" of the state while the player is there. It is on the map that day only.
const SITE := "track"

const NONE := "none"        ## nobody has said anything of it
const TOLD := "told"        ## the player has said yes, and the Saturday is agreed
const NO := "no"            ## the player said no, or never came
const READY := "ready"      ## it is that Saturday, and the player is not there yet
const MORNING := "morning"  ## the cables are laid, and nobody has begun
const HEATS := "heats"      ## see `beat`
const STORM := "storm"      ## something goes round and round, and the clock stands still
const MENDED := "mended"    ## and nothing does any more. The third heat is driven again
const BREAK := "break"
const FINAL := "final"
const EVENING := "evening"  ## it has been won. The cables are rolled up
const OVER := "over"        ## the player has gone home
const STATES: PackedStringArray = ["none", "told", "no", "ready", "morning", "heats", "storm", "mended", "break", "final", "evening", "over"]
const THERE: PackedStringArray = ["morning", "heats", "storm", "mended", "break", "final", "evening"]
## While these last a cable can be laid, moved and mended.
const WORKING: PackedStringArray = ["morning", "heats", "storm", "mended", "break", "final"]

const LINE := "t_line"
const ROUTER := "t_router"
const VAN := "t_van"
const BIG := "t_big"
const FINISH := "t_fin"
const KIOSK := "t_kio"
const LAPTOP := "t_laptop"
const SCREEN := "t_screen"
const TIMES := "t_times"
const CARDS := "t_cards"

## What has to work before anybody drives: the time gets to the laptop, the sheet shows it, the cards go through and the page is written.
const WORKS: PackedStringArray = ["times", "sheet", "page", "cards"]

## Where the start lamp is: "" on its nail in our office, or there never was one.
const TAKEN := "taken"
const BACK := "back"

## Whose cable it was.
const ORDERED := "order"
const UNUSED := "unused"  ## the drum that was never used at the sawmill
const MICKE := "micke"    ## nobody ordered any, and he drove off and bought it

## The switch with settings: the one from Gävle, or one that Jocke has at home.
const K24 := "k24"
const S24V := "s24v"

## In Firm.seen: what goes round has been read on a screen.
const RING_SEEN := "race_ring"

## For a test: 1 lets it come and 0 does not, whatever the data says. -1 asks the data.
static var forced: int = -1

var state: String = NONE
## The Saturday it is, and the evening Micke called about it.
var day: int = -1
var told_day: int = -1
## How far the heats have come, or the final: see RaceDay.next_heat().
var beat: int = 0
## The cables over the field: see RaceRoads.
var roads: Array = []
var next_road: int = 1
## The metres that are left on each drum.
var drums: Array = []
var cable_from: String = ""
## The road that Bengan plugged in, the last one that was driven over, and whether everything went on by another way when it was. -1 is none.
var loose: int = -1
var crushed: int = -1
var spare: bool = false
var storms: int = 0
## The switch with settings that Jocke has in the car, or "" before anybody has asked for it, and whether it stands in the caravan.
var big: String = ""
var big_in: bool = false
var lamp: String = ""
## What people have been asked: "micke/morning".
var said: Array = []
var paid: bool = false
## Metres rolled up in the evening.
var rolled: int = 0
## Whether the Monday after has been.
var monday: bool = false


## Whether it comes at all: "open_race" in data/site_work.json. Without rings there is nothing that can go round.
static func is_open() -> bool:
	return (forced == 1 if forced != -1 else bool(OutWork.read_file(OutWork.PATH).get("open_race", false))) and Rings.is_open()


static func value(key: String) -> Variant:
	return OutWork.read_file(PATH)[key]


static func words() -> Dictionary:
	return OutWork.read_file(WORDS)


## True from the evening the player has answered.
func is_on() -> bool:
	return state != NONE


func is_there() -> bool:
	return THERE.has(state)


# ---------------------------------------------------------------------------
# When it comes

static func first_day() -> int:
	var first: Dictionary = value("first")
	return GameDate.day_of(int(first["year"]), int(first["month"]), int(first["day"]))


static func is_its_day(at: int) -> bool:
	return at >= first_day() and GameDate.weekday_of(at) == 5


## The Saturday it is when Micke calls today: 18 April, or the first one after it that nobody else has, with time to order something before.
static func saturday(firm: Firm) -> int:
	if offered(firm) > firm.day:
		return offered(firm)
	var out: int = maxi(first_day(), firm.day + int(value("days_ahead")))
	out += posmod(5 - GameDate.weekday_of(out), 7)
	var taken: Array[int] = AuctionDays._taken_days(firm)
	for _week: int in int(value("weeks_ahead")):
		if AuctionDays._is_free_saturday(firm, out, firm.day, taken):
			break
		out += 7
	return out


## The Saturday Micke has named on the telephone and not had an answer about, or -1.
static func offered(firm: Firm) -> int:
	return int(OtherOne.of(firm).get("race_day", -1))


## True when it is not the first Saturday because we have something agreed that day or the evening before. Only what the calendar tells is known to anybody.
static func is_first_taken(firm: Firm) -> bool:
	var first: int = first_day()
	if saturday(firm) == first or first < firm.day + int(value("days_ahead")):
		return false
	var taken_days: Array[int] = AuctionDays._taken_days(firm)
	return (Care.waiting(firm) + Zeb.waiting(firm) + SpringDays.waiting(firm)).any(func(event: Dictionary) -> bool:
		var at: int = int(event["day"])
		return at in [first - 1, first] and taken_days.has(at) and bool(event.get("told", false)) and not bool(event.get("unforeseen", false)))


## "saturday the 25th", the way Micke says it, and "saturday the 2nd of may" when that is another month than it is `today`.
static func spoken(at: int, today: int = -1) -> String:
	var date: Dictionary = GameDate.of(at)
	var number: int = int(date["day"])
	var ending: String = "th" if number in [11, 12, 13] else str({1: "st", 2: "nd", 3: "rd"}.get(number % 10, "th"))
	var month: String = "" if today < 0 or int(GameDate.of(today)["month"]) == int(date["month"]) else " of " + str(date["month_name"]).to_lower()
	return "%s the %d%s%s" % [str(date["weekday_name"]).to_lower(), number, ending, month]


static func date_text(firm: Firm) -> String:
	return str(GameDate.of(firm.race.day if firm.race.is_on() else saturday(firm))["text"])


## The player has said yes or no to Micke on the telephone, or never picked up, which is a no. Called once, by whoever tells of the call.
static func told(sim: NetworkSim, yes: bool) -> void:
	var its: RaceDay = sim.firm.race
	if not is_open() or its.is_on():
		return
	its.day = saturday(sim.firm)
	its.told_day = sim.firm.day
	its.state = TOLD if yes else NO


## The day that is taken by it, for whoever looks for a free one, also while Micke waits for an answer. Below 0 when there is none.
static func taken(firm: Firm) -> int:
	if firm.race.state == NONE:
		return offered(firm)
	return firm.race.day if firm.race.state in [TOLD, READY] else -1


# ---------------------------------------------------------------------------
# What has to be bought

static func _order_of(firm: Firm, item: String) -> Dictionary:
	for order: Dictionary in firm._orders:
		if str(order["item"]) == item and not str(order["state"]) in ["returned", "broken", "cancelled"]:
			return order
	return {}


## Where the cable comes from: "" when nobody has any.
static func cable_source(firm: Firm) -> String:
	if firm.race.cable_from != "":
		return firm.race.cable_from
	if not _order_of(firm, str(value("item"))).is_empty():
		return ORDERED
	return UNUSED if str(_order_of(firm, str(value("unused"))).get("state", "")) == "arrived" else ""


## Not when it would come too late. Micke drives off and buys some then.
static func is_for_sale(firm: Firm) -> bool:
	return firm.race.state == TOLD and cable_source(firm) == "" and firm.delivery_day(str(value("item"))) < firm.race.day


## True for the drums while they wait for the Saturday. They call nobody back.
static func is_for_race(firm: Firm, order: Dictionary) -> bool:
	return firm.race.state == TOLD and str(order["item"]) == str(value("item"))


# ---------------------------------------------------------------------------
# The calendar

## For Firm._waiting(). The Saturday is agreed, and before it there is an evening when the cable has to be ordered.
static func waiting(firm: Firm) -> Array[Dictionary]:
	var its: RaceDay = firm.race
	var texts: Dictionary = words()["calendar"]
	match its.state:
		TOLD:
			var out: Array[Dictionary] = []
			var last: int = _last_evening(firm)
			if cable_source(firm) == "" and last > firm.day:
				out.append({"day": last, "text": str(texts["order"]), "mark": str(texts["mark_order"]), "told": true})
			if firm.day < its.day:
				out.append({"day": its.day, "text": str(texts["race"]), "told": true})
			return out
		OVER, NO:
			if not its.monday and firm.day < _monday(its):
				return [{"day": _monday(its), "text": str(texts["monday"]), "told": its.state == OVER, "report": true}]
	return []


## The last evening the cable can be ordered and still be here in time.
static func _last_evening(firm: Firm) -> int:
	for evening: int in range(firm.race.day - 1, firm.day, -1):
		if GameDate.is_working_day(evening) and firm.delivery_day(str(value("item")), evening) < firm.race.day:
			return evening
	return -1


static func _monday(its: RaceDay) -> int:
	return its.day + 2


## The morning of the race. It begins in the garage, where the car is, wherever the evening before ended.
static func is_the_morning(firm: Firm) -> bool:
	return firm.race.state == READY and firm.day == firm.race.day


## What this day brings. Called after everybody else's.
static func new_day(sim: NetworkSim) -> Array[Dictionary]:
	var firm: Firm = sim.firm
	var its: RaceDay = firm.race
	var out: Array[Dictionary] = []
	for order: Dictionary in firm._orders:
		if str(order["item"]) == str(value("item")) and str(order["state"]) == "arrived":
			order["state"] = "placed"  # they stand by the garage door until the Saturday, and nobody unpacks them
			order["device"] = NetworkSim.SENDER
	if its.state == READY and firm.day > its.day:
		its.state = NO  # everybody else was there
		_pack_up(sim)
	if its.state == TOLD and firm.day >= its.day:
		_begin(sim)
		out.append({"type": "race_morning", "day": firm.day, "needs_player": true})
	elif its.state in [OVER, NO] and not its.monday and firm.day >= _monday(its):
		its.monday = true
		if its.lamp == TAKEN:
			its.lamp = BACK
		out.append({"type": "race_monday" if its.state == OVER else "race_without_us", "day": firm.day})
	return out


static func _begin(sim: NetworkSim) -> void:
	var its: RaceDay = sim.firm.race
	its.day = sim.firm.day
	its.cable_from = cable_source(sim.firm)
	var order: Dictionary = _order_of(sim.firm, str(value("item" if its.cable_from == ORDERED else "unused")))
	if its.cable_from == "" or str(order.get("state", "")) == "ordered":
		its.cable_from = MICKE
	else:
		order["state"] = "placed"
		order["device"] = NetworkSim.SENDER
	its.drums = (value("one_drum" if its.cable_from == UNUSED else "drums") as Array).map(func(metres: Variant) -> int: return int(metres))
	if its.lamp == "" and has_lamp(sim.firm):
		its.lamp = TAKEN  # nobody took it down, so Zeb did
	its.state = READY
	Sites.put_in_place(sim, SITE)
	sim.firm.clock = GameDate.minutes_of(str(value("clock")["opens"]))


# ---------------------------------------------------------------------------
# The start lamp from the window

static func has_lamp(firm: Firm) -> bool:
	return bool(firm.care.lamp.get("hangs", false))


static func check_lamp(sim: NetworkSim) -> Dictionary:
	var its: RaceDay = sim.firm.race
	if its.state != TOLD or its.lamp != "" or not has_lamp(sim.firm):
		return refuse(sim, "RACE_NO_LAMP")
	return NetCommand.accept() if sim.place == OutWork.OFFICE else refuse(sim, "RACE_LAMP_THERE")


static func take_lamp(sim: NetworkSim) -> Dictionary:
	sim.firm.race.lamp = TAKEN
	return {}


# ---------------------------------------------------------------------------
# There, and home again

static func refuse(sim: NetworkSim, code: String, values: Dictionary = {}, field: String = "") -> Dictionary:
	return NetCommand.refuse(code, sim.error_text(code, values), field)


static func check_go(sim: NetworkSim) -> Dictionary:
	if not is_the_morning(sim.firm):
		return refuse(sim, "RACE_NOT_TODAY")
	return NetCommand.accept() if Sites.is_ours(sim, sim.place) else refuse(sim, "RACE_NOT_TODAY")


static func go(sim: NetworkSim) -> Dictionary:
	OutWork.leave(sim)
	sim.place = SITE
	sim.firm.race.state = MORNING
	at_least(sim, "there")
	return {"place": SITE}


## The clock is never behind what has been done, and never ahead of it either: it stands while the player walks.
static func at_least(sim: NetworkSim, key: String) -> void:
	sim.firm.clock = maxi(sim.firm.clock, GameDate.minutes_of(str(value("clock")[key])))


static func pass_minutes(sim: NetworkSim, key: String) -> void:
	sim.firm.clock += int(value("clock")[key])


static func check_there(sim: NetworkSim, wanted: PackedStringArray) -> Dictionary:
	var its: RaceDay = sim.firm.race
	if sim.place != SITE or not its.is_there():
		return refuse(sim, "RACE_NOT_THERE")
	if wanted.has(its.state):
		return NetCommand.accept()
	return refuse(sim, "RACE_IS_OVER" if its.state == EVENING else "RACE_NOT_YET")


static func check_leave(sim: NetworkSim) -> Dictionary:
	return check_there(sim, [EVENING])


## Whatever is not rolled up yet Zeb takes, and Lasse never forgets to pay.
static func leave(sim: NetworkSim) -> Dictionary:
	var its: RaceDay = sim.firm.race
	if not its.paid:
		pay(sim)
	at_least(sim, "home")
	its.state = OVER
	_pack_up(sim)
	return {"place": sim.place}


static func check_pay(sim: NetworkSim) -> Dictionary:
	var there: Dictionary = check_there(sim, [EVENING])
	return refuse(sim, "RACE_PAID") if bool(there["ok"]) and sim.firm.race.paid else there


## When the club had to buy the cable itself, that much is gone from the tin.
static func pay_kr(its: RaceDay) -> int:
	return int(value("pay")) - (int(value("cable_costs")) if its.cable_from == MICKE else 0)


static func pay(sim: NetworkSim) -> Dictionary:
	sim.firm.race.paid = true
	sim.firm._write(pay_kr(sim.firm.race), str(words()["book_less" if sim.firm.race.cable_from == MICKE else "book"]).format({"cost": int(value("cable_costs"))}), Firm.ONCE, str(OutWork.read_file(OutWork.PATH)["work"]["visit"]))
	return {"kr": pay_kr(sim.firm.race)}


## The field is not there any more: its cables are out, and everything that stood on it has been driven home.
static func _pack_up(sim: NetworkSim) -> void:
	if sim.place == SITE:
		sim.place = NetworkSim.GARAGE
		OutWork.arrive(sim)
	sim.firm.race.roads = []
	if not Sites.is_known(sim, SITE):
		return
	for id: int in sim._cables.keys():
		if sim.site_of(sim.device_of(sim.cable_end(id))) == SITE:
			sim.disconnect_cable(id)
	for info: Dictionary in sim.site_info(SITE)["devices"] as Array:
		sim._devices.erase(str(info["id"]))
		sim._device_order.remove_at(sim._device_order.find(str(info["id"])))
	sim.known.erase(SITE)
	sim.firm.lines.erase(SITE)
	sim._settle()


# ---------------------------------------------------------------------------
# What works

## Something small from one to the other, and back.
static func _reaches(sim: NetworkSim, from: String, target: int) -> Dictionary:
	if target < 0:
		return {"ok": false, "code": "NO_IP"}
	var text: String = Ip.to_text(target)
	var sent: Dictionary = sim._exchange(sim._blank_result(from, text), sim._start_values(from, text), from, target, "ping", "reply")
	return {"ok": str(sent["code"]) == "OK", "code": str(sent["code"])}


static func works(sim: NetworkSim) -> Dictionary:
	var laptop: int = sim.port_address(LAPTOP + "/eth0")
	var internet: int = Ip.parse(str(value("internet")))
	return {"times": bool(_reaches(sim, TIMES, laptop)["ok"]), "sheet": bool(_reaches(sim, SCREEN, laptop)["ok"]),
			"page": bool(_reaches(sim, LAPTOP, internet)["ok"]), "cards": bool(_reaches(sim, CARDS, internet)["ok"])}


static func all_works(sim: NetworkSim) -> bool:
	return works(sim).values().all(func(one: bool) -> bool: return one)


## The rings on the field. What goes round in the garage is another matter.
static func rings_here(sim: NetworkSim) -> Array:
	return Rings.storms(sim).filter(func(ring: Dictionary) -> bool: return sim.site_of(str((ring["devices"] as Array)[0])) == SITE)


static func _ring_ports(sim: NetworkSim) -> Array:
	var out: Array = []
	for ring: Dictionary in rings_here(sim):
		for port: String in ring["ports"]:
			if not out.has(port):
				out.append(port)
	return out


## "the clock has stopped and the big screen shows nothing new", for whoever saw a car go over a cable.
static func gone_text(now: Dictionary) -> String:
	var texts: Dictionary = words()["gone"]
	return GuideAuction._together(Array(WORKS).filter(func(one: String) -> bool: return not bool(now.get(one, true))).map(func(one: String) -> String: return str(texts[one])))


## "the clock at the finish line and the card machine", for whoever wants to begin and cannot.
static func missing_text(now: Dictionary) -> String:
	var names: Dictionary = words()["works"]
	return GuideAuction._together(Array(WORKS).filter(func(one: String) -> bool: return not bool(now[one])).map(func(one: String) -> String: return str(names[one])))


# ---------------------------------------------------------------------------
# The course of the day

static func check_start(sim: NetworkSim) -> Dictionary:
	var there: Dictionary = check_there(sim, [MORNING, BREAK])
	if not bool(there["ok"]):
		return there
	return check_works(sim)


static func check_works(sim: NetworkSim) -> Dictionary:
	if not rings_here(sim).is_empty():
		return refuse(sim, "RACE_ALL_STOPPED")
	var now: Dictionary = works(sim)
	return NetCommand.accept() if now.values().all(func(one: bool) -> bool: return one) else refuse(sim, "RACE_NOT_WORKING", {"missing": missing_text(now)})


## The player has said that they can begin: in the morning the heats, and after the break the final.
static func start(sim: NetworkSim) -> Dictionary:
	var its: RaceDay = sim.firm.race
	var is_morning: bool = its.state == MORNING
	its.state = HEATS if is_morning else FINAL
	its.beat = 0
	at_least(sim, "heats" if is_morning else "final")
	return {"state": its.state}


## They drive on only while everything works. Nobody wins with a clock that stands still.
static func check_next(sim: NetworkSim) -> Dictionary:
	var there: Dictionary = check_there(sim, [HEATS, MENDED, FINAL])
	return check_works(sim) if bool(there["ok"]) else there


## The next thing that happens while they drive. In the heats: 0 the cars come out over the crossing, 1 and 2 a heat is over, 3 the third one, where
## the clock stops. In the final: 0 one of them goes off the track, 1 it is over.
static func next_heat(sim: NetworkSim) -> Dictionary:
	var its: RaceDay = sim.firm.race
	match its.state:
		HEATS:
			return _heat(sim)
		MENDED:
			_go_to_break(sim)
			return {"events": [_heat_over(3)]}
	if its.beat == 0:
		its.beat = 1
		var hit: int = RaceRoads.in_its_way(sim)
		its.spare = false
		return {"events": [] if hit < 0 else [RaceRoads.crush(sim, hit)]}
	its.state = EVENING
	at_least(sim, "evening")
	return {"events": [{"type": "race_over", "winner": str((words()["heats"] as Array)[-1]["winner"])}]}


static func _heat(sim: NetworkSim) -> Dictionary:
	var its: RaceDay = sim.firm.race
	its.beat += 1
	match its.beat:
		1:
			var in_the_open: Array = RaceRoads.in_the_open(sim)
			return {"events": in_the_open.map(func(id: int) -> Dictionary: return RaceRoads.crush(sim, id))}
		2, 3:
			pass_minutes(sim, "heat")
			return {"events": [_heat_over(its.beat - 1)]}
	var ends: Dictionary = RaceRoads.loose_end(sim)
	if ends.is_empty():
		_go_to_break(sim)
		return {"events": [_heat_over(3)]}
	RaceRoads.plug_loose(sim, ends)
	its.state = STORM
	its.storms += 1
	at_least(sim, "storm")
	return {"events": [{"type": "race_storm", "ports": _ring_ports(sim)}]}


static func _heat_over(number: int) -> Dictionary:
	return {"type": "race_heat", "no": number, "winner": str((words()["heats"] as Array)[number - 1]["winner"])}


static func _go_to_break(sim: NetworkSim) -> void:
	var its: RaceDay = sim.firm.race
	its.state = BREAK
	its.beat = 0
	its.big = big_kind(sim)
	at_least(sim, "break")


## What follows by itself. Runs after every command that changes something.
static func look(sim: NetworkSim) -> void:
	var its: RaceDay = sim.firm.race
	if not its.is_there():
		return
	RaceRoads.tidy(sim)
	if its.state == STORM and rings_here(sim).is_empty() and all_works(sim):
		its.state = MENDED
	if its.state in [BREAK, FINAL] and its.big_in and not rings_here(sim).is_empty():
		its.storms = maxi(its.storms, 2)  # this switch lets it go round as well, and nobody has to try that again


## A ping that has come to the ring has shown where it is, so nobody has to guess any more.
static func note_ping(sim: NetworkSim, result: Dictionary) -> void:
	if sim.firm.race.is_there() and str(result["code"]) == Rings.CODE and sim.site_of(str(result["from"])) == SITE:
		sim.firm.note_seen(RING_SEEN)


# ---------------------------------------------------------------------------
# The switch with settings

## The one from the auction, when it is ours and nobody uses it. Else Jocke has another one at home.
static func big_kind(sim: NetworkSim) -> String:
	if not Auction.is_console_open() or not sim.firm.auction.owns_lots.has(Auction.SWITCH_LOT) or not sim.has_device(Auction.K24) or not sim.is_present(Auction.K24):
		return S24V
	return S24V if sim.dev(Auction.K24).ports.values().any(func(port: NetworkSim.SimPort) -> bool: return port.cable_id >= 0) else K24


static func check_switch(sim: NetworkSim, on: bool) -> Dictionary:
	var there: Dictionary = check_there(sim, [BREAK, FINAL])
	if not bool(there["ok"]):
		return there
	return NetCommand.accept() if sim.firm.race.big_in != on else refuse(sim, "RACE_SWITCH_IN" if on else "RACE_SWITCH_OUT")


## The big one goes where the small one stood, or the other way round, and every plug is moved over. On the big one they go in the holes that
## belong to no VLAN of their own.
static func change_switch(sim: NetworkSim, on: bool) -> Dictionary:
	var its: RaceDay = sim.firm.race
	if on and sim.dev(BIG).name != str(words()["big"][its.big]):
		_unpack_big(sim)
	var from: NetworkSim.SimDevice = sim.dev(VAN if on else BIG)
	var to: NetworkSim.SimDevice = sim.dev(BIG if on else VAN)
	to.present = true
	var holes: Array = _plain_holes(to)
	for name: String in from.port_order:
		var old: String = from.id + "/" + name
		var id: int = (from.ports[name] as NetworkSim.SimPort).cable_id
		var road: Dictionary = RaceRoads.with_plug(sim, old)
		if id < 0 and road.is_empty():
			continue
		var new_port: String = to.id + "/" + str(holes.pop_front())
		if id >= 0:
			var other: String = sim.peer_of(old)
			sim.disconnect_cable(id)
			if other.get_slice("/", 0) == from.id:  # a cable back into the same box: its other end moves too
				other = to.id + "/" + str(holes.pop_front())
			var made: int = sim._join(new_port, other)
			if not road.is_empty():
				road["cable"] = made
				if RaceRoads.is_end(road, "a", old):
					road.merge({"a": new_port, "b": other}, true)
				else:
					road.merge({"a": other, "b": new_port}, true)
		else:
			road["a" if RaceRoads.is_end(road, "a", old) else "b"] = new_port
	from.present = false
	its.big_in = on
	sim._settle()
	return {"kind": its.big}


## The one from Gävle comes as it is: what is set on it, and the password nobody has given it.
static func _unpack_big(sim: NetworkSim) -> void:
	var its: RaceDay = sim.firm.race
	var big_one: NetworkSim.SimDevice = sim.dev(BIG)
	sim._become(big_one, its.big)
	big_one.name = str(words()["big"][its.big])
	if its.big != K24:
		return
	var ours: NetworkSim.SimDevice = sim.dev(Auction.K24)
	Sites.take_settings(sim, big_one, Sites.after_restart(sim, ours).duplicate(true))
	big_one.kept = Sites.settings(big_one)
	big_one.locked = ours.locked
	big_one.plugged = true


static func _plain_holes(device: NetworkSim.SimDevice) -> Array:
	var plain: Array = []
	var rest: Array = []
	for name: String in device.port_order:
		var port: NetworkSim.SimPort = device.ports[name] as NetworkSim.SimPort
		(plain if not port.trunk and port.vlan == 1 and not port.shut else rest).append(name)
	return plain + rest


# ---------------------------------------------------------------------------
# In the state and in a save

func to_save() -> Dictionary:
	return {"state": state, "day": day, "told_day": told_day, "beat": beat, "roads": roads.duplicate(true), "next_road": next_road, "drums": drums.duplicate(), "cable_from": cable_from,
			"loose": loose, "crushed": crushed, "spare": spare, "storms": storms, "big": big, "big_in": big_in, "lamp": lamp, "said": said.duplicate(), "paid": paid, "rolled": rolled, "monday": monday}


func reset() -> void:
	_take(RaceDay.new().to_save())


func _take(data: Dictionary) -> void:
	for key: String in data:
		set(key, data[key])


## What the game shows of it, and everything GuideRace and RaceTalk ask about.
static func snapshot(sim: NetworkSim) -> Dictionary:
	var its: RaceDay = sim.firm.race
	var out: Dictionary = its.to_save()
	out.merge({"date": str(GameDate.of(its.day)["text"]), "source": cable_source(sim.firm), "can_order": is_for_sale(sim.firm), "has_lamp": has_lamp(sim.firm), "kr": pay_kr(its)})
	if not its.is_there():
		return out
	var now: Dictionary = works(sim)
	out.merge({"works": now, "all": now.values().all(func(one: bool) -> bool: return one), "ring": _ring_ports(sim), "missing": missing_text(now), "at": RaceRoads.joined(sim),
			"waits": waiting_ports(sim)})
	return out


## The ports on the field that have a cable in and are kept shut because there is another way.
static func waiting_ports(sim: NetworkSim) -> Array:
	var marks: Dictionary = Rings.marks(sim)
	return marks.keys().filter(func(port: String) -> bool: return sim.site_of(sim.device_of(port)) == SITE and bool((marks[port] as Dictionary).get("waits", false)))


## Take over what to_save() gave. Returns false, with nothing changed, when it cannot be used.
func load_save(data: Dictionary) -> bool:
	var shape: Dictionary = RaceDay.new().to_save()
	var usable: Dictionary = {}
	for key: String in shape:
		usable[key] = ClinicJob.whole(data.get(key, null))
		if not ClinicJob.is_like(usable[key], shape[key]):
			return false
	var now: String = str(usable["state"])
	if not STATES.has(now) or now == NONE or not is_its_day(int(usable["day"])) or int(usable["told_day"]) < 0 or int(usable["told_day"]) >= int(usable["day"]):
		return false
	if not str(usable["lamp"]) in ["", TAKEN, BACK] or not str(usable["big"]) in ["", K24, S24V] or not str(usable["cable_from"]) in ["", ORDERED, UNUSED, MICKE] or int(usable["beat"]) < 0 or int(usable["beat"]) > 4:
		return false
	if bool(usable["big_in"]) and str(usable["big"]) == "" or not Care._all_text(usable["said"]) or not RaceRoads.are_roads(usable):
		return false
	_take(usable)
	return true


## Whether the rest of a save agrees with it. Asked when the cables have been read.
static func fits(sim: NetworkSim) -> bool:
	var its: RaceDay = sim.firm.race
	if its.is_there() != (sim.place == SITE) or Sites.is_known(sim, SITE) != (its.is_there() or its.state == READY):
		return false
	if its.is_there() and sim.firm.day != its.day or its.state == READY and sim.firm.day != its.day:
		return false
	return RaceRoads.fits(sim) if its.is_there() else its.roads.is_empty()
