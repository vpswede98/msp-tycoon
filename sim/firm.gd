class_name Firm
extends RefCounted
## The firm's side of the game: the calendar day, the account, the cash book and its months,
## what is owed to Jocke, the fibre order and the second address, the orders, the four jobs
## of getting online and the things the player has been shown. Its name, customers and
## invoices are in Customers, planned stops and the move to the wall in Upkeep.
##
## It knows nothing about cables or addresses. NetworkSim owns one Firm and tells it what
## the network proved. Every price and period comes from data/.

## The line in the cash book for the second server. The first one has its own in data/server.json.
const SECOND_ELECTRICITY := "Electricity for the new server, {month}"
const BALANCE_PATH := "res://data/balance.json"
const ISP_PATH := "res://data/isp.json"
const SHOP_PATH := "res://data/shop.json"
const STOP_PATH := "res://data/stop.json"
const SITES_PATH := "res://data/sites.json"

const ONLINE_COUNT := 4
const JOB_FIBRE := 0
const JOB_ROUTER := 1
const JOB_INTERNET := 2
const JOB_NAME := 3

const SEEN_KEY_MAX := 40

## What a line in the cash book is, when a month is added up. Only IN and OUT count in the
## month's result.
const IN := "in"  # from customers
const OUT := "out"  # what comes every month
const ONCE := "once"  # bought, sent back, or a fee paid one time
const JOCKE := "jocke"  # lent and paid back
const START := "start"

var day: int = 0
var money: int = 0
var loan: int = 0
## The time this evening, in minutes after midnight. What the player does makes it later.
var clock: int:
	get:
		return customers.clock
	set(value):
		customers.clock = clampi(value, 0, latest_clock())
var customers: Customers
var upkeep: Upkeep
var net: NetStep
var night_call: NightCall
## The dentist, and premises of our own. See OutWork.
var clinic: ClinicJob
var mill: MillJob
## What did not get there the last time the player tried: see LastTry.
var last_try: Dictionary = {}
var office: OfficeStep
## The school. It is in the state and in a save only once the school is on the map.
var school: SchoolJob
## What hangs on the hooks in the office, and who works here. In the state and in a save only once the first papers have come.
var errands: Errands
## The first who works for the firm, and rings from the customers. See Zeb.
var zeb: Zeb
var standard: Standard
## The clinic's autumn. In the state and in a save only once it has begun. See Care.
var care: Care
## Barbro, who comes in because of the letters on the window. See WalkIn.
var walk_in: WalkIn
## The Saturday in Gävle. In the state and in a save only once Jocke has come with the catalogue. See Auction.
var auction: Auction
## January and on: two letters, somebody at ten in the morning, and a price in an envelope. In the state and in a save only once the letters have come. See SpringJob.
var spring: SpringJob
## The antenna on the roof. In the state and in a save only once Jocke has called from up there. See Roofs.
var roofs: Roofs
## Race day. In the state and in a save only once Micke has had an answer. See RaceDay.
var race: RaceDay
var staff: Staff
## The ISP's lines to other places than the garage: place -> {"plan", "state", "day", "ip"}. See IspLines.
var lines: Dictionary = {}
## The places the firm pays rent for.
var rented: Array[String] = []

var _book: Array[Dictionary] = []
var _fibre_state: String = "none"
var _plan: String = ""
var _next_plan: String = ""
var _plan_day: int = -1
## The drawings the player has in a pocket: see WallSheets.
var pocket: Array[String] = []
var _install_day: int = -1
var _extra_state: String = "none"  # the second address: "none", "ordered" or "active"
var _extra_day: int = -1
var _month_lines: Array[Dictionary] = []  # since the last bill day
var _months: Array[Dictionary] = []
var _chapter_state: String = "open"
var _chapter_day: int = -1
var _chapter_seen: bool = false
var _orders: Array[Dictionary] = []
var _next_order_id: int = 1
var _online: Array[bool] = [false, false, false, false]
var _seen: Dictionary = {}
## Among the things seen: the last evening of the story has been.
const STORY_OVER := "story_over"
## Among the things seen: a job that could be done was left the evening before. What follows is its name.
const LEFT := "left_"
## When the player answered Micke's first mail and when he wrote back, in minutes after
## midnight that evening, or -1.
var _reply_at: int = -1
var _reply_back_at: int = -1

var _balance: Dictionary = {}
var _isp: Dictionary = {}
var _shop: Dictionary = {}
var _stop_items: Dictionary = {}
var _sites: Dictionary = {}


func _init() -> void:
	_balance = OutWork.read_file(BALANCE_PATH)
	_isp = OutWork.read_file(ISP_PATH)
	_shop = OutWork.read_file(SHOP_PATH)
	_stop_items = OutWork.read_file(STOP_PATH).get("items", {}) as Dictionary
	_sites = Sites.read_all()
	customers = Customers.new()
	upkeep = Upkeep.new()
	net = NetStep.new()
	night_call = NightCall.new()
	clinic = ClinicJob.new()
	mill = MillJob.new()
	office = OfficeStep.new()
	school = SchoolJob.new()
	errands = Errands.new()
	zeb = Zeb.new()
	standard = Standard.new()
	care = Care.new()
	walk_in = WalkIn.new()
	auction = Auction.new()
	spring = SpringJob.new()
	roofs = Roofs.new()
	race = RaceDay.new()
	staff = Staff.new()
	reset()


static func _read_json(path: String) -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if parsed is Dictionary:
		return parsed as Dictionary
	push_error("Firm: could not read " + path)
	return {}


## Back to day 0: the starting money, no orders, nothing ticked.
func reset() -> void:
	day = 0
	money = 0
	loan = 0
	_book = []
	_fibre_state = "none"
	_plan = ""
	_next_plan = ""
	_plan_day = -1
	_install_day = -1
	_extra_state = "none"
	_extra_day = -1
	lines = {}
	rented = []
	pocket = []
	_month_lines = []
	_months = []
	_chapter_state = "open"
	_chapter_day = -1
	_chapter_seen = false
	_orders = []
	_next_order_id = 1
	_online = [false, false, false, false]
	_seen = {}
	_reply_at = -1
	_reply_back_at = -1
	customers.reset()
	upkeep.reset()
	net.reset()
	night_call.reset()
	clinic.reset()
	office.reset()
	school.reset()
	errands.reset()
	zeb.reset()
	standard.reset()
	care.reset()
	walk_in.reset()
	auction.reset()
	spring.reset()
	roofs.reset()
	race.reset()
	staff.reset()
	mill.reset()
	last_try = {}
	clock = evening()
	_write(int(_money_value("start")), str((_balance.get("book", {}) as Dictionary).get("start", "")), START)


# ---------------------------------------------------------------------------
# Reading

## The "firm" part of the state.
func snapshot() -> Dictionary:
	var out: Dictionary = {
		"day": day,
		"date": GameDate.of(day),
		"clock": clock,
		"money": money,
		"loan": loan,
		"book": _book.duplicate(true),
		"fibre": snapshot_fibre(),
		"orders": _orders.duplicate(true), "price_list": price_list(),
		"next": next_event(),
		"online": _online.duplicate(),
		"seen": _seen.duplicate(),
		"reply": {"at": _reply_at, "back_at": _reply_back_at},
		"months": _months.duplicate(true),
		"chapter": {"state": _chapter_state, "day": _chapter_day, "seen": _chapter_seen},
	}
	out.merge(customers.snapshot())
	out.merge(upkeep.snapshot())
	out["net"] = net.snapshot()
	out["net"]["missing"] = []
	for item_id: String in net_items():
		if net.state == NetStep.ASKED and owned_order(str(item_info(item_id)["group"])) < 0:
			(out["net"]["missing"] as Array).append(str(item_info(item_id)["name"]))
	out["night"] = night_call.snapshot()
	out["clinic"] = clinic.snapshot()
	out["office"] = office.snapshot()
	out["office"]["hood"] = Hood.snapshot(self)
	out["mill"] = mill.snapshot()
	out["pocket"] = pocket.duplicate()
	return out


## The garage's fibre in the state.
func snapshot_fibre() -> Dictionary:
	var plan: Dictionary = plan_info(_plan)
	return {
		"state": _fibre_state, "plan": _plan, "next_plan": _next_plan, "plan_day": _plan_day,
		"install_day": _install_day, "fixed": bool(plan.get("fixed", false)), "price": int(plan.get("price", 0)),
		"extra": {"state": _extra_state, "day": _extra_day, "ip": extra_address()},
	}


## When every evening begins, in minutes after midnight.
func evening() -> int:
	return int(_clock_value("start"))


## How late it can get, in minutes after midnight. An evening ends before midnight. The night at the clinic goes on until the morning, and the
## day is still the one it began on: 02:00 is 1560.
func latest_clock() -> int:
	return int(_clock_value("last_in_the_night" if NightGuest.is_on(self) or PhoneNight.is_on(self) else "last"))


## When the work of a stop at night begins.
func night() -> int:
	return int(_clock_value("night"))


func _clock_value(key: String) -> Variant:
	return (_balance.get("clock", {}) as Dictionary).get(key, 0)


func invoice_note_max() -> int:
	return int(_balance.get("invoice_note_max", 0))


## The most days that pass in one go when nothing needs the player.
func rest_max() -> int:
	return int(_balance.get("rest_max", 1))


func isp_name() -> String:
	return str(_isp.get("name", ""))


func isp_value(key: String) -> Variant:
	return _isp.get(key, null)


## The plan with this id from data/isp.json, or {} when there is none.
func plan_info(plan_id: String) -> Dictionary:
	for raw: Variant in _isp.get("plans", []) as Array:
		if str((raw as Dictionary).get("id", "")) == plan_id:
			return raw as Dictionary
	return {}


func fibre_state() -> String:
	return _fibre_state


func fibre_installed() -> bool:
	return _fibre_state == "installed"


func current_plan() -> String:
	return _plan


## The plan that will be in use once any waiting change has started.
func coming_plan() -> String:
	return _next_plan if not _next_plan.is_empty() else _plan


## True when the plan in use gives one address that stays.
func plan_is_fixed() -> bool:
	return bool(plan_info(_plan).get("fixed", false))


func extra_state() -> String:
	return _extra_state


func extra_day() -> int:
	return _extra_day


## The second address as text, or "" while the ISP does not deliver one.
func extra_address() -> String:
	return str(_extra_value("address")) if _extra_state == "active" else ""


## The second address of a place's line: {"state": "none", "ordered" or "active", "day", "ip"}. The garage's is the
## firm's first one. "ip" is "" while the ISP does not deliver it.
func extra_at(site: String) -> Dictionary:
	if site == NetworkSim.GARAGE:
		return {"state": _extra_state, "day": _extra_day, "ip": extra_address()}
	var extra: Dictionary = (lines.get(site, {}) as Dictionary).get("extra", {"state": "none", "day": -1}) as Dictionary
	return {"state": extra["state"], "day": extra["day"], "ip": _line_value(site, "extra_address") if str(extra["state"]) == "active" else ""}


func _line_value(site: String, key: String) -> String:
	return str((((_sites.get(site, {}) as Dictionary).get("line", {})) as Dictionary).get(key, ""))


func _extra_value(key: String) -> Variant:
	return (_isp.get("extra", {}) as Dictionary).get(key, 0)


func months() -> Array[Dictionary]:
	return _months


func chapter_closed() -> bool:
	return _chapter_state == "closed"


## True once the page of the month that closed it has been read and put away.
func chapter_seen() -> bool:
	return chapter_closed() and _chapter_seen


## True when a box came today and is still in it.
func has_new_box() -> bool:
	return _orders.any(func(order: Dictionary) -> bool: return str(order["state"]) == "arrived" and int(order["arrive_day"]) == day and not order.has("site"))


## The item with this id from data/shop.json, or {} when there is none. One with
## "sold_by" is not the shop's: it is not on the price list and cannot be phoned in there.
func item_info(item_id: String) -> Dictionary:
	for raw: Variant in _shop.get("items", []) as Array:
		if str((raw as Dictionary).get("id", "")) == item_id:
			return raw as Dictionary
	return {}


## What stands on the shop's price list today, as item ids. The paper on the bench shows
## these and an order is taken for these, so the two always agree.
func price_list() -> Array[String]:
	var out: Array[String] = []
	for raw: Variant in _shop.get("items", []) as Array:
		var item: Dictionary = raw as Dictionary
		if not item.has("sold_by") and is_wanted(item):
			out.append(str(item["id"]))
	return out


## True when the shop has it on its price list today: some things only turn up once there
## is somebody who needs them.
func is_wanted(item: Dictionary) -> bool:
	match str(item.get("from", "")):
		"":
			return true
		"tyres":
			return upkeep.move_state != "none"
		"vlan":
			return net.is_known()
		"mill":
			return mill.wants_parts()
		"care":
			return care.stage in [Care.COPY, Care.ALONE]
		"care_c3":
			return Care.is_c3_open() and care.has_come_to(Care.LAMP)
		"auction":
			return Auction.is_for_sale(self)
		"roofs":
			return Roofs.is_for_sale(self)
		"race":
			return RaceDay.is_for_sale(self)
	return customers.has_written(str(item["from"]))


## The boxes that together keep two networks apart, as item ids.
func net_items() -> Array[String]:
	var out: Array[String] = []
	for raw: Variant in _shop.get("items", []) as Array:
		if str((raw as Dictionary).get("kind", "")) == "net":
			out.append(str((raw as Dictionary)["id"]))
	return out


func net_value(key: String) -> Variant:
	return customers.net_value(key)


## Follow the orders for those boxes: all bought, all here, or one sent back again.
func _follow_net() -> void:
	if not net.state in [NetStep.ASKED, NetStep.ORDERED, NetStep.HERE]:
		return
	var state: String = NetStep.HERE
	for item_id: String in net_items():
		match str(order_info(owned_order(str(item_info(item_id)["group"]))).get("state", "")):
			"":
				state = NetStep.ASKED
			"ordered":
				if state == NetStep.HERE:
					state = NetStep.ORDERED
	net.come_to(state, day)


## No customer's machine gets at the firm's own PCs any more, and every customer gets in.
func note_apart() -> void:
	net.come_to(NetStep.DONE, day)
	net.done_at = clock
	customers.let_go(day)


## What an item is called in the middle of a sentence.
func said(item_id: String) -> String:
	var item: Dictionary = item_info(item_id)
	return str(item.get("said", item.get("name", item_id)))


## The order with this id, or {} when there is none.
func order_info(order_id: int) -> Dictionary:
	for order: Dictionary in _orders:
		if int(order["id"]) == order_id:
			return order.duplicate()
	return {}


## The id of the order the firm holds for this kind of thing ("router", "switch", "server"):
## ordered, on the bench or in use. -1 when there is none.
func owned_order(group: String, site: String = NetworkSim.GARAGE) -> int:
	for order: Dictionary in _orders:
		if str(order["state"]) in ["returned", "broken"] or str(order.get("site", NetworkSim.GARAGE)) != site:
			continue
		if str(item_info(str(order["item"])).get("group", "")) == group:
			return int(order["id"])
	return -1


## The order something of the firm's own was brought to another place as, or -1.
func brought_order(item_id: String) -> int:
	for order: Dictionary in _orders:
		if str(order["item"]) == item_id and order.has("site"):
			return int(order["id"])
	return -1


## What a place is called in the middle of a sentence.
func _place_name(site: String) -> String:
	return str((_sites[site] as Dictionary).get("address", (_sites[site] as Dictionary)["name"]))


## The earliest thing that is waiting to happen: {"day", "text"}, or {} when nothing is.
func next_event() -> Dictionary:
	var best: Dictionary = {}
	for event: Dictionary in on_its_way():
		if best.is_empty() or int(event["day"]) < int(best["day"]):
			best = {"day": event["day"], "text": event["text"]}
		elif int(event["day"]) == int(best["day"]):
			best["text"] = str(best["text"]) + ", " + str(event["text"])
	return best


## The evening the player is needed again when nothing goes wrong before that: {"day",
## "known"}. "day" is -1 when nothing is on its way, and "known" is true when somebody has
## told the player that day. Somebody who pays needs nothing done, but may be what the next
## one waits for.
func needed() -> Dictionary:
	var out: Dictionary = {"day": -1, "known": false, "why": ""}
	for event: Dictionary in on_its_way():
		var at: int = int(event.get("then", event["day"]))
		if at <= day or (int(out["day"]) >= 0 and at > int(out["day"])):
			continue
		var told: bool = bool(event.get("told", false))
		var same: bool = at == int(out["day"]) and bool(out["known"])
		out = {"day": at, "known": told or same, "why": str(out["why"]) if same and str(out["why"]) != "" else str(event.get("then_text", event["text"])) if told and not bool(event.get("unforeseen", false)) else ""}
	return out


## True when all that is on its way goes by itself: money, a report, a parcel that waits inside the door. None of it is a reason to come back.
func is_only_told() -> bool:
	var coming: Array[Dictionary] = on_its_way()
	return not coming.is_empty() and coming.all(func(event: Dictionary) -> bool: return int(event.get("then", event["day"])) <= day)


## True when nobody is going to write, ring or come any more, whatever the player does: the last customer has paid, and nothing is on its way.
func is_at_the_end() -> bool:
	return mill.sent_on >= 0 and office.has_come_to(OfficeStep.RENTED) and _waiting().is_empty()


## True from the evening the last month of the story has been added up. Whoever is done in the middle of a month goes on to that evening first,
## where what the month came to is told. `STORY_OVER` is kept for the evenings after it.
func is_story_over() -> bool:
	return is_at_the_end() and (_seen.has(STORY_OVER) or is_month_added_up_today())


func is_month_added_up_today() -> bool:
	return not _months.is_empty() and int(_months[-1]["day"]) == day


## Before the player goes home. `told` is whether that evening said that the story goes no further. Returns true when that is news.
func note_story_over(told: bool) -> bool:
	var is_news: bool = _seen.has(STORY_OVER) != told
	if told:
		_seen[STORY_OVER] = true
	else:
		_seen.erase(STORY_OVER)
	return is_news


## True when something the player knows of falls on a day between today and `until`, and is done without them.
func passes_something(until: int) -> bool:
	return _waiting().any(func(event: Dictionary) -> bool: return bool(event.get("told", false)) and int(event.get("then", event["day"])) == -1 and int(event["day"]) > day and int(event["day"]) < until)


## What waits for the player to mend something first has no day, so nobody is brought back for it.
func on_its_way() -> Array[Dictionary]:
	return _waiting().filter(func(event: Dictionary) -> bool: return not event.get("held", false))


## Something more comes, but not before the player has mended what is broken.
func is_held_up() -> bool:
	return not _waiting().is_empty() and on_its_way().is_empty()


## Everything that is on its way: [{"day", "text"}]. "then" is there when it needs nothing
## done itself: the day of what it leads to, or -1. "told" is there when the player has been
## told that day. "unforeseen" is there when the day is known and nobody could know what it brings: a call, or a mail. "held" is there when it
## cannot come before the player has mended what is broken. "report" is there when all it brings is how something went, that
## somebody of ours was sent out for or that a computer does by itself.
func _waiting() -> Array[Dictionary]:
	var waiting: Array[Dictionary] = []
	if _fibre_state == "ordered":
		waiting.append({"day": _install_day, "text": str((_isp.get("events", {}) as Dictionary).get("install", "")), "told": true})
	for order: Dictionary in _orders:
		if str(order["state"]) == "ordered":
			var text: String = str(item_info(str(order["item"])).get("arrives", "")).format({"shop": str(_shop.get("name", ""))})
			waiting.append({"day": int(order["arrive_day"]), "text": text, "told": true})
			if _fibre_state == "ordered" or (Care.is_open() and care.is_on() and str(order.get("site", "")) == OutWork.CLINIC):
				waiting[-1]["then"] = -1  # it stands inside the door until the fibre is in, or in the clinic's cupboard until they are open late
			if RoofDays.is_for_saturday(self, order) or RaceDay.is_for_race(self, order):
				waiting[-1]["then"] = -1
	if not _next_plan.is_empty():
		var text: String = str((_isp.get("events", {}) as Dictionary).get("plan", "")).format(
				{"plan": str(plan_info(_next_plan).get("name", _next_plan))})
		waiting.append({"day": _plan_day, "text": text, "told": true})
		if not _is_setting_up():
			waiting[-1]["then"] = -1
	if _extra_state == "ordered":
		waiting.append({"day": _extra_day, "text": str((_isp.get("events", {}) as Dictionary).get("extra", "")), "told": true})
	for site: String in lines:
		if str(lines[site]["state"]) == "ordered":
			waiting.append({"day": lines[site]["day"], "text": str((_isp["events"] as Dictionary)["line"]).format({"place": _place_name(site)}), "told": true})
	if not upkeep.stop.is_empty() and str(upkeep.stop["when"]) == Upkeep.TONIGHT:
		var line: String = "stop_net" if (upkeep.stop["what"] as Array).has(NetStep.STOP) else "stop"
		waiting.append({"day": day + 1, "text": customers.calendar_line(line), "told": true})
		if not _is_noticed(upkeep.stop):
			var moves: bool = (upkeep.stop["what"] as Array).has(Upkeep.MOVE)
			waiting[-1]["then"] = _next_bill_day() if moves or chapter_closed() else -1
	if _fibre_state == "installed" and _install_day < _next_bill_day() and clinic.state == ClinicJob.NONE:
		# There are bills, so there is a page to look at every month.
		waiting.append({"day": _next_bill_day(), "text": customers.calendar_line("month"), "told": true})
	if net.is_coming():
		waiting.append({"day": net.day, "text": customers.calendar_line("net")})
	if upkeep.note_is_coming():
		waiting.append({"day": upkeep.move_day, "text": customers.calendar_line("note")})
	for event: Dictionary in customers.waiting(day):
		if event.has("paid_by"):
			event["then"] = _after_payment(str(event["paid_by"]), int(event["day"]))
			event.erase("paid_by")
		waiting.append(event)
	waiting.append_array(OutWork.waiting(self))
	waiting.append_array(Errands.waiting(self))
	waiting.append_array(SchoolWork.waiting(self))
	waiting.append_array(Zeb.waiting(self))
	waiting.append_array(Care.waiting(self))
	waiting.append_array(WalkIn.waiting(self))
	waiting.append_array(AuctionDays.waiting(self))
	waiting.append_array(SpringDays.waiting(self))
	waiting.append_array(RoofDays.waiting(self))
	waiting.append_array(RaceDay.waiting(self))
	# Somebody of ours comes back and tells how it went. That is never an evening of its own. If it did not go as it should, that calls the player
	# back by itself.
	for event: Dictionary in waiting:
		if event.get("report", false):
			event["then"] = -1
	# The page of an ordinary month is no evening of its own when there soon is another.
	for event: Dictionary in waiting:
		if str(event["text"]) == customers.calendar_line("month") and _comes_soon(waiting, int(event["day"])):
			event["then"] = -1
	return waiting


## True when the month that is added up that day can be read on an evening with something else in
## it. The one that may end the first part of the story, and all after it, are evenings themselves.
func month_can_wait() -> bool:
	return clinic.state != ClinicJob.NONE or _comes_soon(_waiting(), day)


func _comes_soon(waiting: Array[Dictionary], month_day: int) -> bool:
	if chapter_closed() or upkeep.move_state == "done":
		return false
	return waiting.any(func(event: Dictionary) -> bool:
		var at: int = int(event.get("then", event["day"]))
		return str(event["text"]) != customers.calendar_line("month") and at > month_day and at <= month_day + Guide.PAGE_DAYS)


## How long the work of a stop takes: {"planned", "took"}, in minutes. Several things done in
## one stop take as long as the longest. The move takes far longer at night than was thought.
func stop_minutes(what: Array, when: String) -> Dictionary:
	var out: Dictionary = {"planned": 0, "took": 0}
	for item: Variant in what:
		var planned: int = int((_stop_items.get(str(item), {}) as Dictionary).get("minutes", item_info(str(item)).get("minutes", 0)))
		var took: int = planned
		if str(item) == Upkeep.MOVE:
			planned = int(customers.value("move_minutes"))
			took = int(customers.value("move_took_at_night")) if when == Upkeep.TONIGHT else planned
		out["planned"] = maxi(int(out["planned"]), planned)
		out["took"] = maxi(int(out["took"]), took)
	return out


## True when somebody has asked for a machine and does not get in yet.
func _is_setting_up() -> bool:
	var who: String = customers.current()
	return who != "" and not customers.has_come_to("reached", who)


## True when there is something for the player the evening after this stop.
func _is_noticed(stop: Dictionary) -> bool:
	var minutes: Dictionary = stop_minutes(stop["what"] as Array, str(stop["when"]))
	var took: int = int(minutes["took"])
	return _is_setting_up() or (stop["what"] as Array).has(NetStep.STOP) \
			or (not bool(stop["told"]) and not customers.who_minds(str(stop["when"]), night(), night() + took).is_empty())


## Write down a stop that is over: how long it was meant to take and did, when everything was
## back, who minded and, when it was in the evening, the time they wrote about it. "late_told"
## is who had been told, and lost by it all the same because it took longer than was said.
func note_stop(what: Array, when: String, told: bool) -> Dictionary:
	var minutes: Dictionary = stop_minutes(what, when)
	var from: int = night() if when == Upkeep.TONIGHT else clock
	var until: int = from + int(minutes["took"])
	var minded: Array[String] = []
	var late_told: Array[String] = []
	if not told:
		minded = customers.mind(when, from, until)
	elif int(minutes["took"]) > int(minutes["planned"]):
		late_told = customers.who_minds(when, from, until)
	if when == Upkeep.NOW:
		clock = until
	var done: Dictionary = {"day": day, "what": what.duplicate(), "when": when, "told": told, "minded": minded, "late_told": late_told, "minutes": int(minutes["took"]),
			"planned": int(minutes["planned"]), "took": int(minutes["took"]), "back_at": posmod(until, GameDate.DAY_MINUTES),
			"minded_at": clock if when == Upkeep.NOW else -1}
	upkeep.stop = {}
	upkeep.stops.append(done)
	return done.duplicate(true)


## Moving the networks apart shuts the customers out as surely as switching them off does. Who had
## no mail before the boxes went in minds it the same way, once.
func note_cut_off(who: Array) -> void:
	if who.is_empty():
		return
	for stop: Dictionary in upkeep.stops:
		if (stop["what"] as Array).has(NetStep.STOP) and (bool(stop["told"]) or not (stop["minded"] as Array).is_empty()):
			return
	var minded: Array[String] = []
	for customer: String in customers.who_minds(Upkeep.NOW, clock, clock):
		if who.has(customer):
			minded.append(customer)
	if minded.is_empty():
		return
	upkeep.stops.append({"day": day, "what": [NetStep.STOP], "when": Upkeep.NOW, "told": false, "minded": minded, "late_told": [] as Array[String],
			"minutes": 0, "planned": 0, "took": 0, "back_at": clock, "minded_at": clock})


func _next_bill_day() -> int:
	var at: int = day + 1
	while int(GameDate.of(at)["day"]) != int(_isp.get("bill_day", 0)):
		at += 1
	return at


## The day of what comes after this customer's first payment, or -1.
func _after_payment(customer: String, paid: int) -> int:
	if customer == str(net_value("after")) and not net.is_known():
		return paid + int(net_value("days"))
	if customer == str(customers.order()[-1]):
		return _note_day(paid)
	return customers.next_ask_day(customer, paid)


## The note lies there on a day the shop is open: what it asks for comes the same evening.
func _note_day(paid: int) -> int:
	return GameDate.working_day_from(paid + int(customers.value("note_days")))


## The day something ordered today, or on another day, is here. The shop drives nothing out on a day it is closed.
## What is bought from somebody else comes the day they said.
func delivery_day(item_id: String, ordered: int = -1) -> int:
	var item: Dictionary = item_info(item_id)
	var at: int = (day if ordered < 0 else ordered) + int(item.get("days", _shop.get("arrive_days", 1)))
	return at if item.has("sold_by") else GameDate.working_day_from(at)


func online_done(index: int) -> bool:
	return _online[index]


func has_seen(key: String) -> bool:
	return _seen.has(key)


## The player goes home from a job that could have been done. `what` is the one it was, or "" when the way home leads past it because it was left the
## evening before too. `there` is all that can still be left: what is done, or gone, is left no more. See EndDayCommand.rest().
func note_left(what: String, there: PackedStringArray) -> void:
	for key: String in _seen.keys():
		if key.begins_with(LEFT) and not there.has(key):
			_seen.erase(key)
	if what != "":
		_seen[what] = true


## True for a key that NoteSeenCommand accepts: 1 to 40 of a-z, 0-9 and "_".
static func is_seen_key(key: String) -> bool:
	if key.is_empty() or key.length() > SEEN_KEY_MAX:
		return false
	for i: int in key.length():
		var code: int = key.unicode_at(i)
		var letter: bool = code >= 97 and code <= 122
		var digit: bool = code >= 48 and code <= 57
		if not letter and not digit and code != 95:
			return false
	return true


# ---------------------------------------------------------------------------
# Changing. Only commands call these (through NetworkSim), after validation.

## Post the order slip. The connection fee is charged on the installation day. With `extra` the second address
## starts with the line.
func order_fibre(plan_id: String, extra: bool = false) -> void:
	_fibre_state = "ordered"
	_plan = plan_id
	_install_day = GameDate.add_working_days(day, int(_isp.get("install_working_days", 0)))
	if extra:
		_extra_state = "ordered"
		_extra_day = _install_day


## Ask for a line to another place, where a fibre box hangs on the wall already.
func order_line(site: String, plan_id: String, extra: bool = false) -> void:
	var address: String = str((_sites[site]["line"] as Dictionary)["fixed_address"]) if bool(plan_info(plan_id).get("fixed", false)) else ""
	lines[site] = {"plan": plan_id, "state": "ordered", "day": day + int(_isp.get("line_days", 1)), "ip": address}
	if extra:
		lines[site]["extra"] = {"state": "ordered", "day": int(lines[site]["day"])}


## Ask for another plan. The fee is charged now. Returns what Jocke had to lend. With `extra` the second address
## starts with the new plan. One that waits for a plan that will not come after all is called off.
func change_plan(plan_id: String, extra: bool = false) -> int:
	var name: String = str(plan_info(plan_id).get("name", plan_id))
	var lent: int = _pay(int(_isp.get("plan_change_fee", 0)), _isp_book("plan_change", {"plan": name}), ONCE)
	if plan_id == _plan:
		# Changed back before the new plan had started.
		_next_plan = ""
		_plan_day = -1
	else:
		_next_plan = plan_id
		_plan_day = day + int(_isp.get("plan_change_days", 1))
	if extra:
		_extra_state = "ordered"
		_extra_day = _plan_day if _plan_day > day else day + 1
	elif _extra_state == "ordered" and not bool(plan_info(plan_id).get("fixed", false)):
		_extra_state = "none"
		_extra_day = -1
	return lent


## Ask the ISP for a second address. It is in use as many days later as data/isp.json says,
## at once when that is 0, and is paid every month.
func order_extra(site: String = NetworkSim.GARAGE) -> void:
	if site != NetworkSim.GARAGE:
		var from: int = maxi(day + int(_extra_value("days")), int(lines[site]["day"]))
		lines[site]["extra"] = {"state": "ordered" if from > day else "active", "day": from}
		return
	_extra_day = day + int(_extra_value("days"))
	_extra_state = "ordered" if _extra_day > day else "active"


## Something the player did took its time. `type` is the name of the command. The night the
## power is out does not get later than the morning.
func spend_time(type: String, share: int = 1) -> void:
	if HomeDay.is_there(self) or StandardDay.is_on(self) and standard.at != "":
		return  # there it goes with the work: see HomeClock
	var minutes: int = (minutes_for(type) + night_call.minutes_for(type)) * share
	clock = mini(clock + minutes, night_call.latest()) if night_call.is_on() else clock + minutes


func minutes_for(type: String) -> int:
	return int((_clock_value("minutes") as Dictionary).get(type, 0))


## The power goes out in the night after today. See NightCall for what day it is.
func begin_night(present: Array, led_in: Dictionary) -> void:
	night_call.begin(day, present, led_in)
	clock = night_call.wakes_at()


func note_chapter_seen() -> void:
	_chapter_seen = true


## Phone in an order. It is paid for now. What the shop drives out the same evening is here at
## once. With a `site` it is driven there. Returns {"order_id", "lent", "arrive_day"}.
func order_item(item_id: String, site: String = NetworkSim.GARAGE) -> Dictionary:
	var item: Dictionary = item_info(item_id)
	var order_id: int = _next_order_id
	_next_order_id += 1
	var text: String = _shop_book("bought", str(item.get("name", item_id)))
	if item.has("book"):
		text = str(item["book"]).format({"item": str(item.get("name", item_id))})
	var lent: int = _pay(int(item.get("price", 0)), text, ONCE)
	_orders.append({
		"id": order_id, "item": item_id, "name": str(item.get("name", item_id)), "price": int(item.get("price", 0)),
		"state": "ordered", "arrive_day": delivery_day(item_id), "return_until": -1,
	})
	if site != NetworkSim.GARAGE:
		_orders[-1].merge({"site": site, "device": ""})
	if delivery_day(item_id) == day:
		_deliver(_orders[-1])
	_follow_net()
	return {"order_id": order_id, "lent": lent, "arrive_day": delivery_day(item_id)}


## Something the firm has already goes along to another place. It costs nothing. Returns the order's id.
func bring(item_id: String, site: String) -> int:
	_orders.append({"id": _next_order_id, "item": item_id, "name": str(item_info(item_id)["name"]), "price": 0, "state": "arrived", "arrive_day": day, "return_until": -1,
			"site": site, "device": ""})
	_next_order_id += 1
	return _next_order_id - 1


func _deliver(order: Dictionary) -> void:
	order["state"] = "arrived"
	if not bool(item_info(str(order["item"])).get("no_return", false)):
		order["return_until"] = day + int(_shop.get("return_days", 0))


## `device` is what it became, for an order that went to another place.
func mark_placed(order_id: int, device: String = "") -> void:
	_order(order_id)["state"] = "placed"
	if _order(order_id).has("site"):
		_order(order_id)["device"] = device


## Back in its box, in the place it was brought to.
func mark_unplaced(order_id: int) -> void:
	_order(order_id)["state"] = "arrived"
	_order(order_id)["device"] = ""


## Send it back and get the whole price again.
func return_order(order_id: int) -> void:
	var order: Dictionary = _order(order_id)
	order["state"] = "returned"
	if order.has("site"):
		order["device"] = ""
	_write(int(order["price"]), _shop_book("returned", str(order["name"])), ONCE)
	_follow_net()


## Move to the next day and let everything that falls on it happen, in this order:
## the fibre installation, deliveries, a plan change, the second address, Micke coming or
## going, what customers pay, on the bill day the bills, the repayment to Jocke and the
## month's page, and then what has been written: letters, wishes and the note on the tyres.
## `server_on` says whether the server draws electricity, and `second_on` the same of the second one. Returns what happened, one
## {"type", ...} for each.
func advance_day(server_on: bool = false, clinic_off: Array = [], second_on: bool = false) -> Array[Dictionary]:
	day += 1
	clock = evening()
	var happened: Array[Dictionary] = []
	if _fibre_state == "ordered" and _install_day == day:
		_fibre_state = "installed"
		var lent: int = _pay(int(_isp.get("connection_fee", 0)), _isp_book("connection", {}), ONCE)
		happened.append({"type": "fibre_installed", "day": day, "amount": int(_isp.get("connection_fee", 0)), "lent": lent})
	for order: Dictionary in _orders:
		if str(order["state"]) == "ordered" and int(order["arrive_day"]) == day:
			_deliver(order)
			var event: String = str(item_info(str(order["item"])).get("event", OutWork.DELIVERED[str(order["site"])] if order.has("site") else "arrived"))
			event = "roofs_box" if RoofDays.is_for_saturday(self, order) else event
			happened.append({"type": event, "day": day, "order_id": int(order["id"]), "item": str(order["item"])})
	_follow_net()
	if not _next_plan.is_empty() and _plan_day == day:
		_plan = _next_plan
		_next_plan = ""
		_plan_day = -1
		happened.append({"type": "plan_changed", "day": day, "plan": _plan})
		if _extra_state != "none" and not plan_is_fixed():
			_extra_state = "none"
			_extra_day = -1
			happened.append({"type": "extra_over", "day": day})
	for site: String in lines:
		if str(lines[site]["state"]) == "ordered" and day >= int(lines[site]["day"]):
			lines[site]["state"] = "active"
			var lent: int = _pay(int(_isp.get("line_fee", 0)), _isp_book("line", {"place": _place_name(site)}), ONCE)
			happened.append({"type": "line_active", "day": day, "site": site, "lent": lent})
		if str(extra_at(site)["state"]) == "ordered" and day >= int(lines[site]["extra"]["day"]):
			lines[site]["extra"]["state"] = "active"
			happened.append({"type": "line_extra_active", "day": day, "site": site, "ip": extra_at(site)["ip"]})
	if _extra_state == "ordered" and day >= _extra_day:
		_extra_state = "active"
		_extra_day = day
		happened.append({"type": "extra_active", "day": day, "ip": extra_address()})
	happened.append_array(customers.move_visit(day))
	var late: String = Bill.late(self)
	for paid: Dictionary in customers.payments(day, int(_isp.get("bill_day", 0)), Zeb.WHO if zeb.has_free_server() else "", late):
		var event: Dictionary = paid["event"] as Dictionary
		if int(paid["amount"]) > 0:
			_write(int(paid["amount"]), str(paid["text"]), IN)
		happened.append(event)
		if event.has("invoice") and str(event["customer"]) == str(customers.order()[-1]):
			upkeep.move_day = _note_day(day)
		if event.has("invoice") and str(event["customer"]) == str(net_value("after")) and not net.is_known():
			net.day = day + int(net_value("days"))
	var date: Dictionary = GameDate.of(day)
	if int(date["day"]) == int(_isp.get("bill_day", 0)) and _fibre_state == "installed" and _install_day < day:
		var plan: Dictionary = plan_info(_plan)
		var text: String = _isp_book("monthly", {"plan": str(plan.get("name", _plan)), "month": str(date["month_name"])})
		var lent: int = _pay(int(plan.get("price", 0)), text, OUT)
		happened.append({"type": "bill", "day": day, "amount": int(plan.get("price", 0)), "lent": lent})
	if int(date["day"]) == int(_isp.get("bill_day", 0)) and _extra_state == "active" and _extra_day < day:
		var amount: int = int(_extra_value("price"))
		var lent: int = _pay(amount, _isp_book("extra", {"month": str(date["month_name"])}), OUT)
		happened.append({"type": "extra_bill", "day": day, "amount": amount, "lent": lent})
	for site: String in lines:
		if int(date["day"]) == int(_isp.get("bill_day", 0)) and rented.has(site) and str(lines[site]["state"]) == "active" and int(lines[site]["day"]) < day:
			var plan: Dictionary = plan_info(str(lines[site]["plan"]))
			var text: String = _isp_book("line_monthly", {"plan": str(plan["name"]), "place": _place_name(site), "month": str(date["month_name"])})
			var lent: int = _pay(int(plan["price"]), text, OUT)
			happened.append({"type": "line_bill", "day": day, "site": site, "amount": int(plan["price"]), "lent": lent})
			if str(extra_at(site)["state"]) == "active" and int(lines[site]["extra"]["day"]) < day:
				var amount: int = int(_extra_value("price"))
				var owed: int = _pay(amount, _isp_book("line_extra", {"place": _place_name(site), "month": str(date["month_name"])}), OUT)
				happened.append({"type": "line_extra_bill", "day": day, "site": site, "amount": amount, "lent": owed})
	if int(date["day"]) == int(_isp.get("bill_day", 0)) and server_on:
		var amount: int = customers.electricity()
		var lent: int = _pay(amount, customers.electricity_line(str(date["month_name"])), OUT)
		happened.append({"type": "electricity", "day": day, "amount": amount, "lent": lent})
	if int(date["day"]) == int(_isp.get("bill_day", 0)) and second_on:
		var amount: int = int((customers._server[Hosting.SECOND_DATA] as Dictionary)["electricity"])
		var lent: int = _pay(amount, SECOND_ELECTRICITY.format({"month": date["month_name"]}), OUT)
		happened.append({"type": "electricity", "day": day, "amount": amount, "lent": lent, "device": Hosting.SECOND})
	happened.append_array(OutWork.money(self, clinic_off))
	happened.append_array(Errands.money(self))
	happened.append_array(Zeb.money(self))  # what his calls brought is there when somebody else is paid
	happened.append_array(CareWork.money(self))
	happened.append_array(StandardDay.money(self))
	happened.append_array(Bill.money(self, late))
	happened.append_array(ShopEnd.money(self))  # what the shop pays comes in before anybody gets a salary
	happened.append_array(SpringMoney.money(self))
	happened.append_array(HomeEnd.money(self))
	happened.append_array(Staff.money(self))
	happened.append_array(PhoneRota.money(self))
	happened.append_array(OwnPay.money(self))
	if int(date["day"]) == int(_money_value("repay_day")):
		var back: int = mini(loan, money - int(_money_value("keep_on_repay_day")))
		if back > 0:
			loan -= back
			_write(-back, str((_balance.get("book", {}) as Dictionary).get("repaid", "")), JOCKE)
			happened.append({"type": "repaid", "day": day, "amount": back})
	if int(date["day"]) == int(_isp.get("bill_day", 0)):
		if _close_month(str(date["month_name"])):
			happened.append({"type": "chapter_closed", "day": day})
		elif int(_months[-1]["in"]) + int(_months[-1]["out"]) > 0:
			happened.append({"type": "month_closed", "day": day})
		var unpaid: Array = happened.filter(func(event: Dictionary) -> bool: return str(event["type"]) == "not_paid")
		if not unpaid.is_empty():
			_months[-1]["not_paid"] = unpaid.map(func(event: Dictionary) -> String: return str(event["customer"]))
		OwnPay.close(self, happened)
	happened.append_array(customers.letters(day))
	if net.is_coming() and day >= net.day:
		net.come_to(NetStep.ASKED, day)
		_follow_net()
		happened.append({"type": "net_asked", "day": day, "customer": str(net_value("after"))})
	if upkeep.note_is_coming() and day >= upkeep.move_day:
		upkeep.come_to("note", day)
		happened.append({"type": "note", "day": day})
	return happened


## Add up what has come in and gone out since the last bill day. Returns true when this
## is the month that closes the chapter: every customer pays and gets in, the server hangs
## on the wall, and more came in than went out.
func _close_month(month_name: String) -> bool:
	var sums: Dictionary = {IN: 0, OUT: 0}
	for line: Dictionary in _month_lines:
		if sums.has(line["kind"]):
			sums[line["kind"]] += absi(int(line["amount"]))
	_months.append({"day": day, "month": month_name, "in": sums[IN], "out": sums[OUT], "lines": _month_lines})
	_month_lines = []
	if chapter_closed() or upkeep.move_state != "done" or not customers.all_paid_and_reached() or int(sums[IN]) <= int(sums[OUT]):
		return false
	_chapter_state = "closed"
	_chapter_day = day
	customers.plan_want(Customers.MICKE, day)
	return true


## Tick one of the four jobs. A ticked job stays ticked.
func tick_online(index: int) -> void:
	_online[index] = true


func note_seen(key: String) -> void:
	if key.begins_with(Guide.REPLY_KEY) and _reply_at < 0 and not _seen.has(key):
		clock += int(_clock_value("reply"))
		_reply_at = clock
		clock += customers.answers_in(Customers.MICKE)
		_reply_back_at = clock
	_seen[key] = true


## Say yes to a customer. The evening goes on when they have written back.
func answer(customer: String) -> void:
	customers.answer(customer, day)
	clock += customers.answers_in(customer)
	customers.of(customer)["reply_at"] = clock


# ---------------------------------------------------------------------------
# Saving

func to_save() -> Dictionary:
	var out: Dictionary = {
		"day": day, "clock": clock, "money": money, "loan": loan, "book": _book.duplicate(true),
		"fibre": {"state": _fibre_state, "plan": _plan, "next_plan": _next_plan, "plan_day": _plan_day, "install_day": _install_day,
				"extra": {"state": _extra_state, "day": _extra_day}},
		"orders": _orders.duplicate(true), "next_order_id": _next_order_id,
		"online": _online.duplicate(), "seen": _seen.keys(), "reply": {"at": _reply_at, "back_at": _reply_back_at},
		"month_lines": _month_lines.duplicate(true), "months": _months.duplicate(true),
		"chapter": {"state": _chapter_state, "day": _chapter_day, "seen": _chapter_seen},
	}
	out.merge(customers.to_save())
	out.merge(upkeep.snapshot())
	out["net"] = net.snapshot()
	out["night"] = night_call.to_save()
	out["lines"] = lines.duplicate(true)
	out["rented"] = rented.duplicate()
	out["clinic"] = clinic.to_save()
	out["office"] = office.to_save()
	out["walk_in"] = walk_in.to_save()
	out["mill"] = mill.to_save()
	out["pocket"] = pocket.duplicate()
	out["last_try"] = last_try.duplicate()
	if auction.is_on():
		out["auction"] = auction.to_save()
	if spring.is_on():
		out["spring"] = spring.to_save()
	if roofs.is_on():
		out["roofs"] = roofs.to_save()
	if race.is_on():
		out["race"] = race.to_save()
	return out


## Take over what to_save() wrote. Returns false, with nothing changed, when it cannot
## be used.
func load_save(data: Dictionary) -> bool:
	for key: String in ["day", "clock", "money", "loan", "next_order_id"]:
		if not _is_number(data.get(key, null)):
			return false
	if not (data.get("book", null) is Array and data.get("orders", null) is Array and data.get("fibre", null) is Dictionary
			and data.get("online", null) is Array and data.get("seen", null) is Array):
		return false
	var book: Array[Dictionary] = []
	for raw: Variant in data["book"] as Array:
		if not raw is Dictionary:
			return false
		var line: Dictionary = raw as Dictionary
		if not (_is_number(line.get("day", null)) and _is_number(line.get("amount", null)) and _is_number(line.get("balance", null))):
			return false
		book.append({"day": int(line["day"]), "date": GameDate.short_text(int(line["day"])), "text": str(line.get("text", "")),
				"amount": int(line["amount"]), "balance": int(line["balance"])})
		if line.has("work"):
			book[-1]["work"] = str(line["work"])
	var orders: Array[Dictionary] = []
	for raw: Variant in data["orders"] as Array:
		if not raw is Dictionary:
			return false
		var order: Dictionary = raw as Dictionary
		var item: Dictionary = item_info(str(order.get("item", "")))
		if item.is_empty() or not str(order.get("state", "")) in ["ordered", "arrived", "placed", "returned", "broken"]:
			return false
		for key: String in ["id", "price", "arrive_day", "return_until"]:
			if not _is_number(order.get(key, null)):
				return false
		orders.append({
			"id": int(order["id"]), "item": str(order["item"]), "name": str(item["name"] if item.has("sold_by") else order.get("name", item.get("name", ""))),  # what no shop sold is called what we call it
			"price": int(order["price"]), "state": str(order["state"]), "arrive_day": int(order["arrive_day"]),
			"return_until": int(order["return_until"]),
		})
		if order.has("site"):
			var takes: Variant = ((_sites.get(str(order["site"]), {}) as Dictionary).get("takes", {}) as Dictionary).get(str(order["item"]), null)
			# An older save can still say what a returned one had become.
			var became: String = str(order.get("device", "")) if str(order["state"]) != "returned" else ""
			if not takes is Dictionary or (became.is_empty() == (str(order["state"]) == "placed")) \
					or not became in ["", str(takes["device"]), str((takes as Dictionary).get("instead_of", ""))] + (Array(MillStorm.TAKES_PLACE_OF.get(str(order["item"]), PackedStringArray())) if str(order["site"]) == MillWork.MILL else []):
				return false
			orders[-1].merge({"site": str(order["site"]), "device": became})
	var fibre: Dictionary = data["fibre"] as Dictionary
	var state: String = str(fibre.get("state", ""))
	if not state in ["none", "ordered", "installed"]:
		return false
	var plan: String = str(fibre.get("plan", ""))
	var next_plan: String = str(fibre.get("next_plan", ""))
	if state != "none" and plan_info(plan).is_empty():
		return false
	if not next_plan.is_empty() and plan_info(next_plan).is_empty():
		return false
	var online: Array = data["online"] as Array
	if data.get("reply", null) is Dictionary and not _is_number((data["reply"] as Dictionary).get("at", -1)):
		return false
	if online.size() != ONLINE_COUNT or online.any(func(one: Variant) -> bool: return not one is bool):
		return false
	var seen: Dictionary = {}
	for key: Variant in data["seen"] as Array:
		if not is_seen_key(str(key)):
			return false
		seen[str(key)] = true
	var extra: Dictionary = {}
	if fibre.get("extra", null) is Dictionary:
		extra = fibre["extra"] as Dictionary
	if not str(extra.get("state", "")) in ["none", "ordered", "active"]:
		return false
	if not (_are_lines(data.get("month_lines", null)) and data.get("months", null) is Array and data.get("chapter", null) is Dictionary):
		return false
	var chapter: Dictionary = data["chapter"] as Dictionary
	if int(data["day"]) < 0:
		return false
	if not str(chapter.get("state", "")) in ["open", "closed"] or not chapter.get("seen", false) is bool:
		return false
	var month_list: Array[Dictionary] = []
	for raw: Variant in data["months"] as Array:
		if not raw is Dictionary or not _are_lines((raw as Dictionary).get("lines", null)):
			return false
		var month: Dictionary = raw as Dictionary
		month_list.append({"day": int(month.get("day", 0)), "month": str(month.get("month", "")), "in": int(month.get("in", 0)),
				"out": int(month.get("out", 0)), "lines": _lines(month["lines"] as Array)})
		if month.get("not_paid", null) is Array:
			month_list[-1]["not_paid"] = (month["not_paid"] as Array).map(func(who: Variant) -> String: return str(who))
	if not data.get("net", null) is Dictionary or not customers.load_save(data) or not upkeep.load_save(data) or not net.load_save(data["net"] as Dictionary):
		return false
	if not data.get("night", null) is Dictionary or not night_call.load_save(data["night"] as Dictionary, int(data["day"])):
		return false
	if night_call.state != NightCall.NONE and not (str(chapter["state"]) == "closed" and bool(chapter.get("seen", false))):
		return false

	if not data.get("lines", null) is Dictionary or not data.get("rented", null) is Array:
		return false
	var ours: Array[String] = []
	for site: Variant in data["rented"] as Array:
		if not bool((_sites.get(str(site), {}) as Dictionary).get("rented", false)) or ours.has(str(site)):
			return false
		ours.append(str(site))
	var line_list: Dictionary = {}
	for site: Variant in data["lines"] as Dictionary:
		var line: Variant = data["lines"][site]
		if str(site) == NetworkSim.GARAGE or not (_sites.get(str(site), {}) as Dictionary).has("line"):
			return false
		if not line is Dictionary or not str((line as Dictionary).get("state", "")) in ["ordered", "active"] or plan_info(str((line as Dictionary).get("plan", ""))).is_empty() \
				or not _is_number((line as Dictionary).get("day", null)):
			return false
		line_list[str(site)] = {"plan": str(line["plan"]), "state": str(line["state"]), "day": int(line["day"]), "ip": Ip.to_text(Ip.parse(str(line.get("ip", ""))))}
		if (line as Dictionary).has("extra"):
			var second: Variant = line["extra"]
			if not second is Dictionary or not str((second as Dictionary).get("state", "")) in ["ordered", "active"] or not _is_number((second as Dictionary).get("day", null)):
				return false
			line_list[str(site)]["extra"] = {"state": str(second["state"]), "day": int(second["day"])}

	# A save from before the dentist has neither of them.
	if data.has("clinic") or data.has("office"):
		if not data.get("clinic", null) is Dictionary or not clinic.load_save(data["clinic"] as Dictionary) \
				or not data.get("office", null) is Dictionary or not office.load_save(data["office"] as Dictionary):
			return false
	if data.has("school") and (not data["school"] is Dictionary or not school.load_save(data["school"] as Dictionary)):
		return false
	var in_pocket: Variant = WallSheets.read(data.get("pocket", null))
	if in_pocket == null:
		return false
	if not data.get("mill", null) is Dictionary or not mill.load_save(data["mill"] as Dictionary):
		return false
	if data.has("errands") != data.has("staff") or (data.has("errands") and not (data["errands"] is Dictionary and data["staff"] is Dictionary and errands.load_save(data["errands"] as Dictionary) and staff.load_save(data["staff"] as Dictionary))):
		return false
	if data.has("zeb") and (not data["zeb"] is Dictionary or not zeb.load_save(data["zeb"] as Dictionary)):
		return false
	if data.has("standard") and (not data["standard"] is Dictionary or not standard.load_save(data["standard"] as Dictionary)):
		return false
	if data.has("care") and (not data["care"] is Dictionary or not data.has("errands") or not care.load_save(data["care"] as Dictionary)):
		return false
	# A save from before her has nothing of her. Whoever is past her last day never hears of her.
	if data.has("walk_in") and (not data["walk_in"] is Dictionary or not walk_in.load_save(data["walk_in"] as Dictionary)):
		return false
	# The same for the auction, which is only there once it has been told of.
	if data.has("auction") and (not data["auction"] is Dictionary or not auction.load_save(data["auction"] as Dictionary)):
		return false
	# And for January.
	if data.has("spring") and (not data["spring"] is Dictionary or not data.has("staff") or not spring.load_save(data["spring"] as Dictionary)):
		return false
	if data.has("roofs") and (not data["roofs"] is Dictionary or not roofs.load_save(data["roofs"] as Dictionary)):
		return false
	if data.has("race") and (not data["race"] is Dictionary or not race.load_save(data["race"] as Dictionary)):
		return false
	if office.has_come_to(OfficeStep.RENTED) != ours.has(OutWork.OFFICE) and data.has("office"):
		return false

	last_try = LastTry.read(data.get("last_try", {}))
	lines = line_list
	rented = ours
	pocket = in_pocket as Array[String]
	day = int(data["day"])
	clock = int(data["clock"])
	money = int(data["money"])
	loan = int(data["loan"])
	_book = book
	_orders = orders
	_next_order_id = int(data["next_order_id"])
	_fibre_state = state
	_plan = plan
	_next_plan = next_plan
	_plan_day = int(fibre.get("plan_day", -1))
	_install_day = int(fibre.get("install_day", -1))
	_extra_state = str(extra["state"])
	_extra_day = int(extra.get("day", -1))
	_month_lines = _lines(data["month_lines"] as Array)
	_months = month_list
	_chapter_state = str(chapter["state"])
	_chapter_day = int(chapter.get("day", -1))
	_chapter_seen = bool(chapter.get("seen", false))
	_online = [bool(online[0]), bool(online[1]), bool(online[2]), bool(online[3])]
	_seen = seen
	var reply: Dictionary = data["reply"] as Dictionary if data.get("reply", null) is Dictionary else {}
	_reply_at = int(reply.get("at", -1))
	_reply_back_at = int(reply.get("back_at", -1))
	Staff.put_away(self)
	SchoolWork.give_back(self)
	return true


static func _are_lines(saved: Variant) -> bool:
	return saved is Array and (saved as Array).all(func(line: Variant) -> bool: return line is Dictionary and _is_number((line as Dictionary).get("amount", null)) \
			and (line as Dictionary).get("text", "") is String and (line as Dictionary).get("kind", "") is String and (line as Dictionary).get("work", "") is String)


## Lines of a month from a save.
static func _lines(saved: Array) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for raw: Variant in saved:
		if raw is Dictionary:
			var line: Dictionary = raw as Dictionary
			out.append({"text": str(line.get("text", "")), "amount": int(line.get("amount", 0)), "kind": str(line.get("kind", ONCE))})
			if line.has("work"):
				out[-1]["work"] = str(line["work"])
	return out


static func _is_number(value: Variant) -> bool:
	return value is int or value is float


# ---------------------------------------------------------------------------

func _order(order_id: int) -> Dictionary:
	for order: Dictionary in _orders:
		if int(order["id"]) == order_id:
			return order
	return {}


func _money_value(key: String) -> Variant:
	return (_balance.get("money", {}) as Dictionary).get(key, 0)


func _isp_book(key: String, values: Dictionary) -> String:
	var all: Dictionary = {"isp": isp_name()}
	all.merge(values)
	return str((_isp.get("book", {}) as Dictionary).get(key, "")).format(all)


func _shop_book(key: String, item_name: String) -> String:
	return str((_shop.get("book", {}) as Dictionary).get(key, "")).format({"shop": str(_shop.get("name", "")), "item": item_name})


## Pay a bill or a purchase. When the account holds too little, Jocke lends what is
## missing, rounded up to the next loan step. Returns what he lent.
func _pay(amount: int, text: String, kind: String) -> int:
	var lent: int = 0
	if amount > money:
		var step: int = maxi(1, int(_money_value("loan_step")))
		var missing: int = amount - money
		@warning_ignore("integer_division")
		lent = ((missing + step - 1) / step) * step
		loan += lent
		_write(lent, str((_balance.get("book", {}) as Dictionary).get("lent", "")), JOCKE)
	_write(-amount, text, kind)
	return lent


## One line in the cash book. Every movement of money goes through here. `work` is there for what is
## earned away from the garage: "on site" or "by the hour".
func _write(amount: int, text: String, kind: String, work: String = "") -> void:
	money += amount
	_month_lines.append({"text": text, "amount": amount, "kind": kind})
	_book.append({"day": day, "date": GameDate.short_text(day), "text": text, "amount": amount, "balance": money})
	if work != "":
		_month_lines[-1]["work"] = work
		_book[-1]["work"] = work
