class_name OwnPay
extends RefCounted
## The player's own pay, and the months that count. From the evening somebody big has said yes there is a line for it in the cash book. It goes out for the first time on the
## 25th that customer pays a month, last of everything, and the line can be changed on any day.
##
## A month counts when whoever works here and the player were both paid, and nothing was borrowed from Jocke since the month before. Three of them, in any order, and in the
## last one more has to come in than goes out. What is known of it is in SpringJob.pay:
## {"answer": "", "yes" or "no", "bought", "brought", "months": [{"day", "why", "lent", "alone"}], "third": day or -1}.
## It is empty until then, and then it is not in a save either.

const YES := "yes"
const NO := "no"
const SHORT := "short"
const LENT := "lent"
const NOT_PAID := "not_paid"
const WHY: PackedStringArray = ["", "short", "lent", "not_paid"]
## Seen, for the page of a month that says whether it counts.
const PAGE := "counts_"


static func blank() -> Dictionary:
	return {"answer": "", "bought": 0, "brought": 0, "months": [], "third": -1}


static func of(firm: Firm) -> Dictionary:
	return firm.spring.pay


## Ten hours a week, as for anybody here.
static func amount() -> int:
	return Staff.month_of(int(Staff.value("hours")))


static func can_choose(firm: Firm) -> bool:
	return firm.spring.stage == SpringJob.OVER and (firm.spring.first != "" or OtherOne.is_taken(firm))


static func check(sim: NetworkSim) -> Dictionary:
	if not Sites.is_ours(sim, sim.place):
		return SpringJob.refuse(sim, "AT_OUR_DESK")
	return NetCommand.accept() if can_choose(sim.firm) else SpringJob.refuse(sim, "OWN_PAY_NOBODY")


static func choose(sim: NetworkSim, wants: bool) -> Dictionary:
	_begin(sim.firm)
	of(sim.firm)["answer"] = YES if wants else NO
	return {}


static func _begin(firm: Firm) -> void:
	if of(firm).is_empty():
		firm.spring.pay = blank()


## The first time it can go out, for the line in the book.
static func first_day(firm: Firm) -> int:
	var from: int = firm.day + 1
	var at: int = SpringMoney.began(firm)
	if at < 0 and firm.spring.first != "":
		at = maxi(firm.day, SpringDays.start_day(firm.spring))
	if at < 0:
		at = OtherOne.done_day(firm)
	return OutWork._bill_day_from(firm, maxi(from, at + 1))


# ---------------------------------------------------------------------------
# The 25th

## Last of all that goes out. Jocke lends what is missing, as for everything else.
static func money(firm: Firm) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not can_choose(firm):
		return out
	_begin(firm)
	if SpringMoney.is_paying(firm) and str(of(firm)["answer"]) == YES:
		out.append({"type": "own_pay", "day": firm.day, "amount": amount(), "lent": firm._pay(amount(), _line(firm), Firm.OUT)})
	return out


static func _line(firm: Firm) -> String:
	return str(SpringMoney.words("book")["mine"]).format({"month": GameDate.of(firm.day)["month_name"]})


## When the month has been added up. Returns true when it was the one that was missing.
static func close(firm: Firm, happened: Array[Dictionary]) -> bool:
	if of(firm).is_empty() or not SpringMoney.is_paying(firm):
		return false
	var its: Dictionary = of(firm)
	var month: Dictionary = firm._months[-1]
	its["brought"] = _brought(happened)
	if int(its["third"]) >= 0:
		return false
	var lent: int = 0
	for line: Dictionary in month["lines"]:
		lent += maxi(0, int(line["amount"])) if str(line["kind"]) == Firm.JOCKE else 0
	var types: Array = happened.map(func(event: Dictionary) -> String: return str(event["type"]))
	var entry: Dictionary = {"day": firm.day, "why": "", "lent": lent, "alone": not types.has("salary")}
	if not types.has("own_pay"):
		entry["why"] = NOT_PAID
	elif lent > 0:
		entry["why"] = LENT
	elif counted(its) + 1 >= needed() and left_of(month) <= 0:
		entry["why"] = SHORT
	(its["months"] as Array).append(entry)
	if counted(its) < needed() or str(entry["why"]) != "":
		return false
	its["third"] = firm.day
	return true


## What is left of a month: what comes and goes every month, and what was paid once for a job. What was bought once is taken from those jobs and never from the
## rest, as the page says itself, so nobody waits a month longer for having bought something. What Jocke lent or got back does not count.
static func left_of(month: Dictionary) -> int:
	var once: int = 0
	for line: Dictionary in month["lines"]:
		once += int(line["amount"]) if str(line["kind"]) == Firm.ONCE else 0
	return int(month["in"]) - int(month["out"]) + maxi(0, once)


static func _brought(happened: Array[Dictionary]) -> int:
	var out: int = 0
	for event: Dictionary in happened:
		if str(event["type"]) in ["homes_paid", "shop_month_paid"]:
			out += int(event["amount"])
		elif str(event["type"]) == "own_pay":
			out -= int(event["amount"])
	return out


static func needed() -> int:
	return int(SpringMoney.value("own_pay")["months"])


## A month that only had too little left counts as one of them. It was not the last.
static func counted(its: Dictionary) -> int:
	return (its["months"] as Array).filter(func(one: Dictionary) -> bool: return str(one["why"]) in ["", SHORT]).size()


## The three are there, and nothing is asked of a month any more.
static func is_done(firm: Firm) -> bool:
	return int(of(firm).get("third", -1)) >= 0


# ---------------------------------------------------------------------------
# What is said

## Under the sums on the month's page, or "" when that month was before this.
static func said_of(its: Dictionary, day: int) -> String:
	var texts: Dictionary = SpringMoney.words("counts")
	var number: int = 0
	var was_short: bool = false
	for one: Dictionary in its.get("months", []) as Array:
		var why: String = str(one["why"])
		number += 1 if why in ["", SHORT] else 0
		if int(one["day"]) != day:
			was_short = was_short or why == SHORT
			continue
		if why in [LENT, NOT_PAID]:
			return str(texts[why]).format({"lent": SchoolWork.kr(int(one["lent"])) + " kr"})
		var last: String = SHORT if why == SHORT else "at_last" if was_short else ["first", "second", "third"][mini(number, needed()) - 1]
		return "%s %s" % [texts["alone" if bool(one["alone"]) else "both"], texts[last]]
	return ""


## For the state: the line in the book, and the page that has not been read.
static func snapshot(firm: Firm) -> Dictionary:
	var its: Dictionary = of(firm)
	var texts: Dictionary = SpringMoney.words("own_pay")
	var answer: String = str(its.get("answer", ""))
	var date: Dictionary = GameDate.of(first_day(firm))
	var how: String = "off" if answer == NO else "on" if not (its.get("months", []) as Array).is_empty() else "from"
	return {"answer": answer, "kr": amount(), "line": str(texts["line"]).format({"pay": SchoolWork.kr(amount()) + " kr"}), "how": str(texts[how]).format({"date": "%d %s" % [int(date["day"]), str(date["month_name"])]}),
			"yes": str(texts["yes"]), "no": str(texts["no"]), "months": (its.get("months", []) as Array).duplicate(true), "said": said_of(its, int(firm._months[-1]["day"])) if not firm._months.is_empty() else "", "third": int(its.get("third", -1))}


static func page_key(day: int) -> String:
	return PAGE + str(day)


## The newest month has something to say, and has not been read.
static func is_page_new(state: Dictionary) -> bool:
	var its: Dictionary = GuideSpring.of(state).get("pay", {})
	if its.is_empty() or str(its["said"]) == "":
		return false
	return not (state["firm"]["seen"] as Dictionary).has(page_key(int((state["firm"]["months"] as Array)[-1]["day"])))


## Whether this could be in a save.
static func is_sound(its: Variant) -> bool:
	if not its is Dictionary or not (its as Dictionary).is_empty() and not Care._same_shape(its, blank()):
		return false
	var pay: Dictionary = its
	if pay.is_empty():
		return true
	if not str(pay["answer"]) in ["", YES, NO] or not int(pay["bought"]) in [0, 1, 2] or int(pay["third"]) < -1:
		return false
	return (pay["months"] as Array).all(func(one: Variant) -> bool: return Care._same_shape(one, {"day": 0, "why": "", "lent": 0, "alone": false}) and WHY.has(str(one["why"])))
