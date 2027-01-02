class_name SpringMoney
extends RefCounted
## What the big customers of the spring bring and cost, month by month. The boxes are bought when the work begins, and the petrol goes every month. The hours a big customer
## takes are not there to be sold to others. The values are in data/april.json, data/envelope.json and data/spring.json, and nothing is left to chance.
##
## What is paid once is written by HomeEnd and ShopEnd, and the homes' month by StandardDay, which counts the homes that are done. It all comes in before anybody
## is paid: see Firm.advance_day.

const PATH := "res://data/april.json"
const WORDS := "res://data/april_words.json"
const SHOP := "shop"


static func value(key: String) -> Variant:
	return OutWork.read_file(PATH)[key]


static func words(part: String) -> Dictionary:
	return OutWork.read_file(WORDS)[part]


static func _is_bill_day(firm: Firm) -> bool:
	return int(GameDate.of(firm.day)["day"]) == int(firm.isp_value("bill_day"))


## The day the work was done at the one who got us first, or -1.
static func began(firm: Firm) -> int:
	var its: SpringJob = firm.spring
	if its.stage != SpringJob.OVER or its.first == "":
		return -1
	if its.first == SpringJob.HOMES:
		return int(HomeDay.of(firm)["day"]) if HomeDay.is_over(firm) else -1
	return begins(firm) if begins(firm) <= firm.day else -1


## The same day, also when it is still to come and nobody is needed for it. Where the day at Barometerboden is played it has to be over. Where it is not, the work is
## done on the day that was promised.
static func begins(firm: Firm) -> int:
	var its: SpringJob = firm.spring
	if its.first != SHOP:
		return began(firm)
	var there: Dictionary = its.get("shop_day") if "shop_day" in its else {"stage": "over", "day": SpringDays.start_day(its)}
	return int(there["day"]) if str(there.get("stage", "")) == "over" else -1


## True on a 25th when somebody big pays for a month.
static func is_paying(firm: Firm) -> bool:
	return _is_bill_day(firm) and (began(firm) >= 0 and began(firm) < firm.day or OtherOne.is_paying(firm))


## What the one who got us first pays on that 25th.
static func monthly(firm: Firm, bill: int) -> int:
	return StandardDay.month_sum(firm, bill) if firm.spring.first == SpringJob.HOMES else int(SpringJob.value(SHOP)["month"])


## Which month this is for a customer whose work was done that day: "first" or "then".
static func _which(firm: Firm, from: int) -> String:
	return "first" if firm.day - from < 32 else "then"


## The hours the big ones take in the month that ends with the next 25th.
static func hours_taken(firm: Firm) -> int:
	var at: int = began(firm)
	var out: int = int(value("hours")[firm.spring.first][_which(firm, at)]) if at >= 0 else 0
	return out + OtherOne.hours_taken(firm)


## The hours others buy: more every month, and never more than what is left.
static func hours_sold(firm: Firm) -> int:
	var hours: Dictionary = value("hours")
	var steps: Array = hours["sold"]
	var wanted: int = int(steps[mini(firm.staff.months, steps.size() - 1)])
	@warning_ignore("integer_division")
	var there: int = int(hours["to_sell"]) * firm.staff.hours / int(Staff.value("hours"))
	return clampi(there - hours_taken(firm), 0, wanted)


## Before the pay.
static func money(firm: Firm) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if firm.spring.stage != SpringJob.OVER:
		return out
	if OwnPay.can_choose(firm):
		OwnPay._begin(firm)
	out.append_array(HomeEnd.money(firm))
	_buy(firm, out)
	if _is_bill_day(firm):
		var at: int = began(firm)
		if at >= 0 and at < firm.day:
			_month_of(firm, at, out)
		OtherOne.month(firm, out)
	OtherOne.once(firm, out)
	return out


## The month from the shop, or the petrol to the homes, who have paid already.
static func _month_of(firm: Firm, from: int, out: Array[Dictionary]) -> void:
	var month: Dictionary = {"month": str(GameDate.of(firm.day)["month_name"])}
	if firm.spring.first == SpringJob.HOMES:
		drive(firm, int(value("driving")[SpringJob.HOMES][_which(firm, from)]), month)
		return
	var kr: int = monthly(firm, firm.day)
	firm._write(kr, str(words("book")[SHOP]).format(month), Firm.IN)
	out.append({"type": "shop_month_paid", "day": firm.day, "amount": kr})


static func drive(firm: Firm, trips: int, month: Dictionary) -> void:
	var kr: int = trips * int(SpringPrice.value("km_round")) * int(SpringPrice.value("km_kr"))
	if kr > 0:
		firm._pay(kr, str(words("book")["driving"]).format(month.merged({"trips": trips})), Firm.OUT)


## The boxes for the first home come with the car that day, and those for the other two when somebody goes there, or some days later. The disks for the shop are bought once.
static func _buy(firm: Firm, out: Array[Dictionary]) -> void:
	var its: Dictionary = firm.spring.pay
	var at: int = began(firm)
	if at < 0:
		return
	var bought: int = int(its.get("bought", 0))
	if firm.spring.first == SpringJob.HOMES:
		if bought == 0:
			buy_boxes(firm, 1, "boxes_one", out)
			bought = 1
		if bought == 1 and (StandardDay.is_on(firm) or firm.day >= GameDate.add_working_days(at, int(value("boxes")["after"]))):
			buy_boxes(firm, 2, "boxes_two", out)
			bought = 2
	elif bought == 0:
		firm._pay(int(value("disks")), str(words("book")["disks"]), Firm.ONCE)
		bought = 2
	its["bought"] = bought


## It is more than anything else that is bought without the player buying it, so the card between the evenings tells it.
static func buy_boxes(firm: Firm, homes: int, which: String, out: Array[Dictionary]) -> void:
	var kr: int = int(SpringPrice.value("boxes_home")) * homes
	out.append({"type": which, "day": firm.day, "amount": kr, "lent": firm._pay(kr, str(words("book")[which]), Firm.ONCE)})


## What the big ones and the own pay come to on the 25th, for whoever counts the days before it.
static func coming(firm: Firm, bill: int) -> int:
	var out: int = 0
	var at: int = began(firm)
	if at >= 0 and at < bill:
		out += monthly(firm, bill) + (int(firm.spring.envelope["once"]) if firm.spring.first == SpringJob.HOMES and int(HomeDay.of(firm)["billed"]) < 0 else 0)
	return out + OtherOne.coming(firm, bill) - int(firm.spring.pay.get("brought", 0))
