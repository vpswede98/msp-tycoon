class_name Customers
extends RefCounted
## The firm's name, Micke's visit to the garage, every customer and how far each has come,
## what is wrong for them at the moment, the four jobs that lead to the first one, and the
## invoices.
##
## Firm owns one of these and moves the money, and keeps the time in "clock". NetworkSim tells it what the network
## proved. Names, prices, sizes and periods come from data/customers.json.

const DATA_PATH := "res://data/customers.json"
const SERVER_PATH := "res://data/server.json"
const BALANCE_PATH := "res://data/balance.json"

const FIRST_COUNT := 4
const JOB_SERVER := 0
const JOB_LEASE := 1
const JOB_INSIDE := 2
const JOB_REACHED := 3

const MICKE := "micke"
const TOMAS := "tomas"
const INGEGERD := "ingegerd"
## How far a customer has come. It only goes forward.
const STATES: PackedStringArray = ["none", "talked", "inside", "reached", "invoiced", "paid"]  # Micke
const LATER_STATES: PackedStringArray = ["none", "asked", "reached", "invoiced", "paid"]  # everyone after him
const VISITS: PackedStringArray = ["none", "coming", "here", "gone"]
## What a customer asks for once the firm runs: a bigger machine, or access from a new place.
const WANT_MORE := "more"
const WANT_MOVED := "moved"
const WANTS: PackedStringArray = ["", WANT_MORE, WANT_MOVED]
const NAME_SIGNS: PackedStringArray = [" ", "-", "&", ".", "'"]
const NAME_LETTERS := "åäöéüÅÄÖÉÜ"

var firm_name: String = ""
var visit: String = "none"
var visit_day: int = -1
var clock: int = 0  # the time this evening, in minutes after midnight

var _people: Dictionary = {}  # id -> what _blank() makes, in the order they come
var _first: Array[bool] = [false, false, false, false]
var _invoices: Array[Dictionary] = []
var _data: Dictionary = {}
var _server: Dictionary = {}
var _name_limits: Dictionary = {}


func _init() -> void:
	_data = OutWork.read_file(DATA_PATH)
	_server = OutWork.read_file(SERVER_PATH)
	_name_limits = OutWork.read_file(BALANCE_PATH).get("firm_name", {}) as Dictionary
	reset()


func reset() -> void:
	firm_name = ""
	visit = "none"
	visit_day = -1
	_first = [false, false, false, false]
	_invoices = []
	_people = {}
	for customer: String in [MICKE] + order():
		_people[customer] = _blank(customer)


## A customer before anything has happened. "ask_day" is the day they write, once it is
## known. "memory" is what their machine has to hold. "wish_day" is the day the next wish
## will come, "want_day" the day the one in "want" came. "answered_day" is the day the firm
## said yes to them. "named_day" and "named_at" are when they were told the right address for a name
## they had set up wrong themselves. "beside" is whose machine a stranger ends up at who tries their
## address, as it was when they first got in. "answered_at", "reply_at" when they wrote back and "reached_at" are the time that evening, in minutes
## after midnight, and -1 also when it was before the game kept the time.
func _blank(customer: String) -> Dictionary:
	var out: Dictionary = {
		"state": "none", "ask_day": -1, "answered_day": -1, "answered_at": -1, "reply_at": -1, "reached_day": -1, "reached_at": -1, "name_ip": -1, "memory": int(info("memory", customer)),
		"home": str(info("home", customer)), "trouble": {}, "free_months": 0, "want": "", "want_day": -1, "wish_day": -1, "granted": {}, "eased": {},
		"named_day": -1, "named_at": -1, "beside": "",
	}
	if customer == MICKE:
		# What he could reach from home the last time he tried.
		out["ssh"] = false
		out["web"] = false
	return out


## The doors of somebody who does not use the first ones any more: {customer: [{"proto", "port", "inside"}]}. Worked out by Care and never saved.
var moved: Dictionary = {}


# ---------------------------------------------------------------------------
# Reading

## The customers after Micke, in the order they write.
func order() -> Array:
	return _data.get("order", []) as Array


func has(customer: String) -> bool:
	return _people.has(customer)


## The customer as it is now. Only this class and NetworkSim change what is in it.
func of(customer: String) -> Dictionary:
	return _people[customer] as Dictionary


func ids() -> Array:
	return _people.keys()


## Added to the "firm" part of the state. NetworkSim fills in
## the addresses in "home" and "only_from".
func snapshot() -> Dictionary:
	var out: Dictionary = to_save()
	for customer: String in _people:
		var entry: Dictionary = out["customers"][customer] as Dictionary
		entry.erase("wish_day")
		entry["price"] = int(info("price", customer))
		entry["memory"] = wished_memory(customer)
		entry["disk"] = int(info("disk", customer))
		entry["doors"] = doors(customer)
		entry["needs"] = needs(customer)
		entry["called"] = called(customer)
		entry["host_name"] = str(info("host_name", customer))
		entry["size_why"] = str(info("size_why", customer))
		entry["home"] = ""
		entry["only_from"] = ""
	out["current"] = current()
	return out


## A fixed value about a customer: "name", "host_name", "disk", "price" and so on.
func info(key: String, customer: String = MICKE) -> Variant:
	return ((_data.get("customers", {}) as Dictionary).get(customer, {}) as Dictionary).get(key, 0)


func value(key: String) -> Variant:
	return _data.get(key, null)


## What they are called when they are talked about. Somebody who has a machine on the server without being one of these customers has a name too, and nothing else here: no doors, months or mails.
func called(customer: String) -> String:
	return str(info("called", customer)) if has(customer) else str((_data["others"] as Dictionary).get(customer, ""))


## Who sits at the other end and tries. For most of them it is the customer.
func who_tries(customer: String) -> String:
	var other: Variant = info("tries", customer)
	return other as String if other is String else called(customer)


## What has to be open: [{"proto", "port", "inside"}], where inside is the port on the machine.
## Somebody who has gone over to another way in only needs that one: see `moved`. `all` gives the first ones as well.
func doors(customer: String, all: bool = false) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not has(customer):
		# The clinic can have a machine on the server, and nobody of theirs ever knocks on it from outside.
		return out
	for raw: Variant in (info("doors", customer) if all or not moved.has(customer) else moved[customer]) as Array:
		var door: Dictionary = raw as Dictionary
		out.append({"proto": str(door["proto"]), "port": int(door["port"]), "inside": int(door["inside"])})
	return out


## What the customer's machine has to have. `wish` counts what they have asked for as well.
func size_of(customer: String, wish: bool = false) -> Dictionary:
	return {"memory": wished_memory(customer) if wish else int(of(customer)["memory"]), "disk": int(info("disk", customer))}


func wished_memory(customer: String) -> int:
	if str(of(customer)["want"]) == WANT_MORE:
		return int((info("more", customer) as Dictionary)["memory"])
	return int(of(customer)["memory"])


## What to give this customer's machine, from the day they have said what they want:
## {"memory", "disk", "system", "system_name", "systems", "doors"}. "system" is the smallest
## one that will do, and "systems" are the ids of all that fit in that size. {} before.
func needs(customer: String) -> Dictionary:
	if not has_written(customer):
		return {}
	var size: Dictionary = size_of(customer, true)
	var smallest: Dictionary = {}
	var fitting: Array[String] = []
	for raw: Variant in _server.get("systems", []) as Array:
		var system: Dictionary = raw as Dictionary
		if int(system["min_memory"]) > int(size["memory"]) or int(system["min_disk"]) > int(size["disk"]):
			continue
		fitting.append(str(system["id"]))
		if smallest.is_empty() or int(system["min_memory"]) < int(smallest["min_memory"]):
			smallest = system
	return {"memory": size["memory"], "disk": size["disk"], "system": str(smallest.get("id", "")), "system_name": str(smallest.get("name", "")),
			"systems": fitting, "doors": doors(customer)}


func has_come_to(wanted: String, customer: String = MICKE) -> bool:
	var states: PackedStringArray = _states(customer)
	return states.find(str(of(customer)["state"])) >= states.find(wanted)


## True once the customer has said what they want.
func has_written(customer: String) -> bool:
	return has(customer) and str(of(customer)["state"]) != "none"


## True once they have been told yes. Micke was told so in the garage.
func is_answered(customer: String) -> bool:
	return has_written(customer) and (customer == MICKE or int(of(customer)["answered_day"]) >= 0)


static func _states(customer: String) -> PackedStringArray:
	return STATES if customer == MICKE else LATER_STATES


## Who is being set up: has asked and has not paid yet. "" for nobody.
func current() -> String:
	for customer: String in _people:
		if has_written(customer) and not has_come_to("paid", customer):
			return customer
	return ""


func all_paid_and_reached() -> bool:
	for customer: String in _people:
		if not has_come_to("paid", customer) or not (of(customer)["trouble"] as Dictionary).is_empty():
			return false
	return true


## The first invoice to a customer, or {} before it is sent.
func invoice(customer: String = MICKE) -> Dictionary:
	for sent: Dictionary in _invoices:
		if str(sent["customer"]) == customer:
			return sent.duplicate()
	return {}


## The day the first invoice was paid, or -1.
func first_paid_day() -> int:
	var first: int = -1
	for sent: Dictionary in _invoices:
		var paid: int = int(sent["paid_day"])
		if paid >= 0 and (first < 0 or paid < first):
			first = paid
	return first


## What is waiting to happen, for the calendar: [{"day", "text"}], with who pays in "paid_by"
## and "told" when somebody has said the day.
func waiting(today: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if visit == "here":
		# He goes home when the player does, and the next evening is about him.
		out.append({"day": today + 1, "text": _words("visit_over", MICKE, {}), "told": true})
	if visit == "coming":
		out.append({"day": visit_day, "text": _words("visit", MICKE, {}), "told": true})
	for sent: Dictionary in _invoices:
		if int(sent["paid_day"]) < 0:
			out.append({"day": int(sent["due_day"]), "text": _words("payment", str(sent["customer"]), {"number": sent["id"]}),
					"paid_by": str(sent["customer"])})
			if int(sent["id"]) == 1:
				out[-1].erase("paid_by")  # the first one is an evening of its own, whoever writes after it
	for customer: String in _people:
		var person: Dictionary = of(customer)
		if str(person["state"]) == "none" and int(person["ask_day"]) >= 0:
			out.append({"day": int(person["ask_day"]), "text": str(info("next", customer))})
		if int(person["wish_day"]) >= 0:
			out.append({"day": int(person["wish_day"]), "text": _words(_next_want(customer), customer, {})})
	return out


func electricity() -> int:
	return int(_server.get("electricity", 0))


func electricity_line(month: String) -> String:
	return str((_server.get("book", {}) as Dictionary).get("electricity", "")).format({"month": month})


func book_line(key: String, values: Dictionary, customer: String = MICKE) -> String:
	var all: Dictionary = {"customer": str(info("name", customer))}
	all.merge(values)
	return str((_data.get("book", {}) as Dictionary).get(key, "")).format(all)


## A line for the calendar that is about nobody in particular.
func calendar_line(key: String) -> String:
	return _words(key, MICKE, {})


## A line for the calendar.
func _words(key: String, customer: String, values: Dictionary) -> String:
	var all: Dictionary = {"customer": called(customer)}
	all.merge(values)
	return str((_data.get("events", {}) as Dictionary).get(key, "")).format(all)


static func is_digit(sign_text: String) -> bool:
	return sign_text >= "0" and sign_text <= "9"


static func is_letter(sign_text: String) -> bool:
	return (sign_text >= "a" and sign_text <= "z") or (sign_text >= "A" and sign_text <= "Z") or NAME_LETTERS.contains(sign_text)


## Check a firm name that is already trimmed. Returns {} when it is fine, or {"key",
## "values"}: the key names a sentence in data/command_errors.json.
func check_firm_name(name: String) -> Dictionary:
	var least: int = int(_name_limits.get("min", 2))
	var most: int = int(_name_limits.get("max", 24))
	if name.length() < least:
		return {"key": "FIRM_NAME_SHORT", "values": {"min": least}}
	if name.length() > most:
		return {"key": "FIRM_NAME_LONG", "values": {"max": most, "count": name.length()}}
	var letters: int = 0
	for sign_text: String in name:
		if is_letter(sign_text):
			letters += 1
		elif not is_digit(sign_text) and not NAME_SIGNS.has(sign_text):
			return {"key": "FIRM_NAME_SIGNS", "values": {"sign": sign_text}}
	if letters == 0:
		return {"key": "FIRM_NAME_NO_LETTER", "values": {}}
	return {}


# ---------------------------------------------------------------------------
# Changing. Only Firm and NetworkSim call these, after validation.

## Tick one of the four jobs. A ticked job stays ticked. The first one brings Micke to
## the garage the next evening.
func tick(index: int, today: int) -> void:
	if _first[index]:
		return
	_first[index] = true
	if index == JOB_SERVER and visit == "none":
		visit = "coming"
		visit_day = today + 1


func come_to(wanted: String, customer: String = MICKE, today: int = -1) -> void:
	if has_come_to(wanted, customer):
		return
	of(customer)["state"] = wanted
	if wanted == "reached":
		of(customer)["reached_day"] = today
		of(customer)["reached_at"] = clock


## Say yes to a customer who has written.
func answer(customer: String, today: int) -> void:
	of(customer)["answered_day"] = today
	of(customer)["answered_at"] = clock


## How many minutes this customer takes to write back.
func answers_in(customer: String) -> int:
	return int(info("answers_in", customer))


## The day an invoice sent today is paid: no money moves on a day the banks are closed.
## An invoice that comes by post lies in the box until the first working day.
func pay_day(customer: String, today: int) -> int:
	var from: int = GameDate.working_day_from(today) if info("by_post", customer) else today
	return GameDate.working_day_from(from + int(info("pay_days", customer)))


## Returns the invoice's number. The customer pays it their own number of days later. `note`
## is what the player wrote on it. "noted" is "yes" or "no" when the customer had asked for
## a word there, and "" when they had not.
## `machine` is the one they pay for, {"memory", "disk"}: its size is printed on the paper and stays.
func send_invoice(today: int, customer: String = MICKE, note: String = "", machine: Dictionary = {}) -> int:
	var wish: Variant = info("note_word", customer)
	var noted: String = ""
	if wish is String:
		noted = "yes" if note.to_lower().contains((wish as String).to_lower()) else "no"
	var number: int = _invoices.size() + 1
	_invoices.append({
		"id": number, "customer": customer, "amount": int(info("price", customer)), "sent_day": today,
		"due_day": pay_day(customer, today), "paid_day": -1, "note": note, "noted": noted,
	})
	if not machine.is_empty():
		_invoices[-1].merge({"memory": int(machine["memory"]), "disk": int(machine["disk"])})
	come_to("invoiced", customer)
	return number


## Micke comes the evening he said. He goes home for good once his forum is on the
## machine, otherwise he is there again the next evening.
func move_visit(today: int) -> Array[Dictionary]:
	var type: String = ""
	if visit == "coming" and today >= visit_day:
		type = "visit"
		visit = "here"
		visit_day = today
	elif visit == "here" and _first[JOB_INSIDE]:
		type = "visit_over"
		visit = "gone"
		visit_day = today
	elif visit == "here":
		type = "visit_again"
	return [] as Array[Dictionary] if type.is_empty() else [{"type": type, "day": today, "customer": MICKE}] as Array[Dictionary]


## Money that comes in on this day: [{"event", "amount", "text"}]. An invoice on its due
## day, and on the bill day the monthly price from the month after the invoice. Nobody pays
## for a month that ends while they are cut off, or for one they were given for free: those
## have the amount 0 and only an event.
## `free` is somebody whose server is part of their pay, and `late` somebody who does not pay although nothing is wrong: see Bill.
func payments(today: int, bill_day: int, free: String = "", late: String = "") -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var date: Dictionary = GameDate.of(today)
	for sent: Dictionary in _invoices:
		var amount: int = int(sent["amount"])
		var customer: String = str(sent["customer"])
		if int(sent["paid_day"]) < 0 and today >= int(sent["due_day"]):
			sent["paid_day"] = today
			come_to("paid", customer)
			_plan_next(customer, today)
			out.append({
				"event": {"type": "paid", "day": today, "customer": customer, "invoice": int(sent["id"]), "amount": amount},
				"amount": amount, "text": book_line("invoice", {"number": sent["id"]}, customer),
			})
		var sent_date: Dictionary = GameDate.of(int(sent["sent_day"]))
		var later_month: bool = int(date["year"]) * 12 + int(date["month"]) > int(sent_date["year"]) * 12 + int(sent_date["month"])
		if int(date["day"]) != bill_day or not later_month or customer in [free, late] or bool(of(customer).get("left", false)):
			continue
		var person: Dictionary = of(customer)
		var kept: String = ""
		if not (person["trouble"] as Dictionary).is_empty():
			kept = "not_paid"
		elif int(person["free_months"]) > 0:
			person["free_months"] = int(person["free_months"]) - 1
			kept = "free_month"
		if not kept.is_empty():
			out.append({"event": {"type": kept, "day": today, "customer": customer}, "amount": 0, "text": ""})
			continue
		out.append({
			"event": {"type": "paid", "day": today, "customer": customer, "amount": amount},
			"amount": amount, "text": book_line("monthly", {"month": str(date["month_name"])}, customer),
		})
	return out


## Somebody has paid their first invoice, so the next one in line writes some days later.
## The one that "net" holds waits until the customers' machines are kept apart from the
## firm's own: see let_go().
func _plan_next(customer: String, today: int) -> void:
	var asks: int = next_ask_day(customer, today)
	if asks >= 0:
		of(str(order()[order().find(customer) + 1]))["ask_day"] = asks


## The day the next one in line writes when this customer pays on `paid`, or -1.
func next_ask_day(customer: String, paid: int) -> int:
	var at: int = order().find(customer) + 1  # Micke is not in the list, so he gives 0
	if at >= order().size() or has_written(str(order()[at])) or str(order()[at]) == str(net_value("holds")):
		return -1
	return paid + int(info("after_days", str(order()[at])))


## What data/customers.json says about keeping the customers' machines apart.
func net_value(key: String) -> Variant:
	return (_data.get("net", {}) as Dictionary).get(key, 0)


## The one who waited may write now: as many days after the last payment as always, but not
## before a few days have passed.
func let_go(today: int) -> void:
	var held: String = str(net_value("holds"))
	if not has(held) or has_written(held) or int(of(held)["ask_day"]) >= 0:
		return
	var paid: int = int(invoice(str(net_value("after"))).get("paid_day", today))
	of(held)["ask_day"] = maxi(paid + int(info("after_days", held)), today + int(net_value("then_days")))


## Letters that come on this day, and the wishes of those who are customers already.
func letters(today: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for customer: String in _people:
		var person: Dictionary = of(customer)
		if str(person["state"]) == "none" and int(person["ask_day"]) >= 0 and today >= int(person["ask_day"]):
			person["ask_day"] = today
			come_to("asked", customer)
			var pointed: Variant = info("name_first", customer)
			if pointed is String:
				person["name_ip"] = Ip.parse(pointed as String)
			out.append({"type": "asked", "day": today, "customer": customer})
		if int(person["wish_day"]) >= 0 and today >= int(person["wish_day"]):
			person["wish_day"] = -1
			person["want"] = _next_want(customer)
			person["want_day"] = today
			if str(person["want"]) == WANT_MOVED:
				person["home"] = str((info("moved", customer) as Dictionary)["home"])
			out.append({"type": "want", "day": today, "customer": customer, "want": person["want"]})
	return out


func _next_want(customer: String) -> String:
	return WANT_MORE if info("more", customer) is Dictionary else WANT_MOVED


## Let a customer come back with a wish some days from now.
func plan_want(customer: String, today: int) -> void:
	of(customer)["wish_day"] = today + int((info(_next_want(customer), customer) as Dictionary)["days"])


## A customer got in everywhere. Whatever was wrong is over, and a wish that this try
## proved is granted. `asked` is true when the player asked for the try.
func note_worked(customer: String, today: int, asked: bool) -> Array[Dictionary]:
	var person: Dictionary = of(customer)
	var out: Array[Dictionary] = []
	if not (person["trouble"] as Dictionary).is_empty():
		# What they wrote stays in the mail, with a word after it that they are in again.
		var was: Dictionary = person["trouble"]
		person["eased"] = {"code": str(was["code"]), "asked_day": int(was["day"]), "day": today, "at": clock if asked else -1}
		person["trouble"] = {}
		out.append({"type": "trouble_over", "day": today, "customer": customer})
	var want: String = str(person["want"])
	if want == WANT_MOVED or (want == WANT_MORE and asked):
		person["memory"] = wished_memory(customer)
		# What they wrote stays in the mail, with their thanks after it.
		person["granted"] = {"want": want, "asked_day": int(person["want_day"]), "day": today, "at": clock if asked else -1}
		person["want"] = ""
		person["want_day"] = -1
		if want == WANT_MORE:
			plan_want(TOMAS, today)
	return out


## A customer who had got in before could not today. They write about it the first time,
## and again when it is something else.
func note_failed(customer: String, code: String, today: int) -> Array[Dictionary]:
	var trouble: Dictionary = of(customer)["trouble"] as Dictionary
	if str(trouble.get("code", "")) == code:
		return []
	of(customer)["trouble"] = {"code": code, "day": today if trouble.is_empty() else int(trouble["day"])}
	return [{"type": "trouble", "day": today, "customer": customer, "code": code}]


## Who minds when the server is stopped without a word. Only those who use it already, and
## at night only those who need it while it is off: from `from` to `until`, in minutes after
## the midnight before. Returns their ids.
func who_minds(when: String, from: int, until: int) -> Array[String]:
	var out: Array[String] = []
	for customer: String in _people:
		if has_come_to("reached", customer) and not bool(of(customer).get("left", false)) and str(info("minds", customer)) == when and _is_off_at(customer, from, until):
			out.append(customer)
	return out


## They mind. A night's copy that failed costs the firm that customer's next month.
func mind(when: String, from: int = 0, until: int = 0) -> Array[String]:
	var out: Array[String] = who_minds(when, from, until)
	for customer: String in out:
		of(customer)["free_months"] = int(of(customer)["free_months"]) + int(info("free_months", customer))
	return out


## True when it is off at the time this customer uses it. Who has no such time always minds.
func _is_off_at(customer: String, from: int, until: int) -> bool:
	var uses: Variant = info("uses_at", customer)
	if not uses is String:
		return true
	var at: int = GameDate.minutes_of(uses as String)
	return (from <= at and at <= until) or (from <= at + GameDate.DAY_MINUTES and at + GameDate.DAY_MINUTES <= until)


# ---------------------------------------------------------------------------
# Saving

func to_save() -> Dictionary:
	var people: Dictionary = {}
	for customer: String in _people:
		var entry: Dictionary = of(customer).duplicate(true)
		entry["name_ip"] = Ip.to_text(int(entry["name_ip"]))
		people[customer] = entry
	return {
		"name": firm_name, "visit": {"state": visit, "day": visit_day}, "first": _first.duplicate(),
		"customers": people, "invoices": _invoices.duplicate(true),
	}


## Returns false, with nothing changed, when it cannot be used.
func load_save(data: Dictionary) -> bool:
	if not (data.get("visit", null) is Dictionary and data.get("first", null) is Array and data.get("invoices", null) is Array
			and data.get("customers", null) is Dictionary):
		return false
	var saved_visit: Dictionary = data["visit"] as Dictionary
	var first: Array = data["first"] as Array
	if not VISITS.has(str(saved_visit.get("state", ""))) or first.size() != FIRST_COUNT or first.any(func(one: Variant) -> bool: return not one is bool):
		return false
	var people: Dictionary = {}
	for customer: String in _people:
		var saved: Variant = (data["customers"] as Dictionary).get(customer, null)
		if not saved is Dictionary:
			return false
		var person: Dictionary = _load_person(customer, saved as Dictionary)
		if person.is_empty():
			return false
		people[customer] = person
	var name: String = str(data.get("name", ""))
	if not name.is_empty() and not check_firm_name(name).is_empty():
		return false
	var invoices: Array[Dictionary] = []
	for raw: Variant in data["invoices"] as Array:
		if not raw is Dictionary or not has(str((raw as Dictionary).get("customer", ""))):
			return false
		var line: Dictionary = {"id": 0, "customer": str((raw as Dictionary)["customer"]), "amount": 0, "sent_day": 0, "due_day": 0, "paid_day": 0}
		# One from before there was a line to write on has neither, and nobody misses a word on it.
		for key: String in ["note", "noted"]:
			if (raw as Dictionary).has(key):
				line[key] = str((raw as Dictionary)[key])
		# Nor does an older one say how big the machine was.
		for key: String in ["memory", "disk"]:
			if Firm._is_number((raw as Dictionary).get(key, null)):
				line[key] = int((raw as Dictionary)[key])
		for key: String in ["id", "amount", "sent_day", "due_day", "paid_day"]:
			if not Firm._is_number((raw as Dictionary).get(key, null)):
				return false
			line[key] = int((raw as Dictionary)[key])
		invoices.append(line)
	firm_name = name
	visit = str(saved_visit["state"])
	visit_day = int(saved_visit.get("day", -1))
	_people = people
	_first = [bool(first[0]), bool(first[1]), bool(first[2]), bool(first[3])]
	_invoices = invoices
	return true


## One customer from a save, or {} when it cannot be used.
func _load_person(customer: String, saved: Dictionary) -> Dictionary:
	var out: Dictionary = _blank(customer)
	if not _states(customer).has(str(saved.get("state", ""))) or not WANTS.has(str(saved.get("want", ""))) \
			or not saved.get("trouble", null) is Dictionary:
		return {}
	for key: String in ["ask_day", "answered_day", "answered_at", "reached_day", "reached_at", "memory", "free_months", "want_day", "wish_day"]:
		if not Firm._is_number(saved.get(key, null)):
			return {}
		out[key] = int(saved[key])
	for key: String in ["state", "want", "home"]:
		out[key] = str(saved.get(key, out[key]))
	for key: String in ["reply_at", "named_day", "named_at"]:
		out[key] = int(saved.get(key, -1)) if Firm._is_number(saved.get(key, -1)) else -1
	out["beside"] = str(saved.get("beside", ""))
	if saved.get("left", false) == true:
		out["left"] = true
	out["name_ip"] = Ip.parse(str(saved.get("name_ip", "")))
	var trouble: Dictionary = saved["trouble"] as Dictionary
	if not trouble.is_empty() and not trouble.has("code"):
		return {}
	if not trouble.is_empty():
		out["trouble"] = {"code": str(trouble.get("code", "")), "day": int(trouble.get("day", 0))}
	for moment: String in ["granted", "eased"]:
		if saved.get(moment, null) is Dictionary and not Firm._is_number((saved[moment] as Dictionary).get("at", -1)):
			return {}
	# Not in saves from before it was kept.
	var granted: Dictionary = saved.get("granted", {}) as Dictionary if saved.get("granted", {}) is Dictionary else {}
	if str(granted.get("want", "")) in [WANT_MORE, WANT_MOVED]:
		out["granted"] = {"want": str(granted["want"]), "asked_day": int(granted.get("asked_day", 0)), "day": int(granted.get("day", 0)), "at": int(granted.get("at", -1))}
	var eased: Dictionary = saved.get("eased", {}) as Dictionary if saved.get("eased", {}) is Dictionary else {}
	if not eased.is_empty() and not eased.has("code"):
		return {}
	if not eased.is_empty():
		out["eased"] = {"code": str(eased.get("code", "")), "asked_day": int(eased.get("asked_day", 0)), "day": int(eased.get("day", 0)), "at": int(eased.get("at", -1))}
	if customer == MICKE:
		out["ssh"] = bool(saved.get("ssh", false))
		out["web"] = bool(saved.get("web", false))
	return out
