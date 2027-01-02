class_name DayCard
extends RefCounted
## The words on the dark card between two evenings, made from what happened. `words` is
## data/days.json. After more than one night a line says which day it was, unless it was today.

const MAILS: Array[String] = ["asked", "want", "net_asked", "trouble", "minded", "asked_eva", "asked_gittan", "asked_birgitta", "asked_rolf", "asked_micke", "meter", "clinic_off", "mill_off", "mill_off_internet"]

const NEW_MAIL: Dictionary[String, String] = {"asked_eva": "Eva", "asked_gittan": "Gittan", "asked_birgitta": "Birgitta", "asked_rolf": "Rolf", "asked_micke": "Micke", "asked_agneta": "Agneta", "agneta_wrote": "Agneta", "agneta_thanks": "Agneta", "zeb_mail": "Zeb", "asked_lars_ake": "Lars-Åke"}
const BOXES: Array[String] = ["boxes_one", "boxes_two"]  ## for the homes. When both were paid while nobody was here it is one line
const IN_THE_SUM: Array[String] = ["paid", "bill", "extra_bill", "line_bill", "line_extra_bill", "electricity", "rent", "errand_paid", "school_paid", "hours_paid", "zeb_paid"]  ## of a month


static func lines(state: Dictionary, reply: Dictionary, words: Dictionary, letters: Dictionary) -> Array[String]:
	var out: Array[String] = [str(state["firm"]["date"]["text"])]
	if not bool(reply.get("ok", true)):
		out.append(str(reply["text"]))
	var several: bool = int(reply.get("days", 1)) > 1
	var lent: int = 0
	var payers: Dictionary = _payers(reply)
	var today: int = int(state["firm"]["day"])
	var mails := PackedStringArray()
	var mail_at: int = -1
	# A month that was added up while nobody was here is one line, and so is every month once the clinic pays by
	# the month: the card would be too long. The cash book has the rest.
	var by_the_month: bool = (reply.get("events", []) as Array).any(func(one: Dictionary) -> bool: return str(one["type"]) == "care_unpaid" or (str(one["type"]) == "clinic_paid" and str(one["kind"]) == "month"))
	var summed: Array = (reply.get("events", []) as Array).filter(func(one: Dictionary) -> bool:
		return str(one["type"]) == "month_closed" and (int(one.get("day", today)) != today or by_the_month)).map(func(one: Dictionary) -> int: return int(one["day"]))
	var clinic_paid: int = 0
	var clinic_bills: int = 0
	for one: Dictionary in reply.get("events", []) as Array:
		if str(one["type"]) == "clinic_paid" and str(one["kind"]) != "month" and int(one.get("day", today)) == today:
			clinic_paid += int(one["amount"])
			clinic_bills += 1
	var boxes: int = (reply.get("events", []) as Array).reduce(func(kr: int, one: Dictionary) -> int: return kr + (int(one["amount"]) if str(one["type"]) in BOXES else 0), 0)
	for raw: Variant in reply.get("events", []) as Array:
		var event: Dictionary = raw as Dictionary
		lent += int(event.get("lent", 0))
		var key: String = str(event["type"])
		if summed.has(int(event.get("day", today))) and (key in IN_THE_SUM or (key == "clinic_paid" and str(event["kind"]) == "month")):
			continue
		if key == "rent_free":
			continue      # nothing was drawn, and he said so when the room was let. The cash book has it
		if key == "staff_rings":
			continue      # that was at ten, and has a card of its own
		var writer: String = str(NEW_MAIL.get(key, "")) if key != "care" else str({Care.COPY: "Birgitta", Care.ALONE: "Eva"}.get(str(event["evening"]), ""))
		if key == "care" and writer == "":
			var own: String = CareLines.card(str(event["evening"]))
			if own != "" and not out.has(own):
				out.append(own)
			continue
		if writer != "":
			if not mails.has(writer):
				mails.append(writer)
			if mail_at == -1:
				mail_at = out.size()
			continue
		# Those who pay on the same day are named in one line.
		var with: Array = payers.get(int(event.get("day", -1)), []) as Array if key == "paid" else []
		if with.size() > 1:
			if with[0] == event:
				var together: String = str(words.get("paid_many", "")).format({"who": _names(with, letters),
						"amount": PaperTheme.kr(with.reduce(func(sum: int, one: Dictionary) -> int: return sum + int(one["amount"]), 0))})
				if several and int(event.get("day", -1)) != int(state["firm"]["day"]):
					together = GameDate.short_text(int(event["day"])) + ".  " + together
				out.append(together)
			continue
		if key == "at_the_bench":
			continue  # it is said first, below
		if key == "phone_week" and (reply["events"] as Array).any(func(one: Dictionary) -> bool: return str(one["type"]) == "phone_night"):
			continue  # the night says so itself, in the next line
		if key in ["march_last", "march_last_shop"] and int(event.get("day", today)) != today:
			key += "_ago"  # nobody was here that day
		var of_care: String = CareWork.card(event)
		if of_care != "":
			if several and int(event.get("day", today)) != today and not (Care.words()["mails"] as Dictionary).has(key):
				of_care = GameDate.short_text(int(event["day"])) + ".  " + of_care
			if not out.has(of_care):
				out.append(of_care)
			continue
		# In the garage Jocke tells about the man at the new office.
		if key == "rolf_door" and str(state["place"]["at"]) == OutWork.OFFICE:
			key = "rolf_there"
		if key in ["barbro_door", "barbro_back"] and str(state["place"]["at"]) == OutWork.OFFICE:
			key = {"barbro_door": "barbro_there", "barbro_back": "barbro_back_there"}[key]
		if key in ["errand_warned", "errand_lost"] and (OutWork.read_file(OutWork.CARDS_PATH)["days"] as Dictionary).has("%s_%s" % [key, event["errand"]]):
			key = "%s_%s" % [key, event["errand"]]
		if key == "march_practice" and int(((state["firm"]["spring"] as Dictionary)["march"] as Dictionary)["change_day"]) < 0:
			key = "march_practice_no_post"
		if key == "rolf_phone" and bool(event["again"]):
			key = "rolf_phone_again"
		if is_late(event):
			key = "stop_late"
		elif key == "stop_done" and (event.get("what", []) as Array).has("network"):
			key = "stop_net"
		var sum: int = int(event.get("amount", 0))
		var is_for_all: bool = key in BOXES and boxes > sum
		if is_for_all:
			if key != BOXES[0]:
				continue      # it was told with those for the first home
			key = "boxes_all"
			sum = boxes
		if key == "clinic_paid" and clinic_bills > 1 and str(event["kind"]) != "month" and int(event.get("day", today)) == today:
			key = "clinic_paid_many"
			sum = clinic_paid
		var bills := PackedStringArray()
		if key == "bill":
			# Everything that was drawn that day stands in one line, with what each was for.
			sum = 0
			for other: Dictionary in reply["events"]:
				if int(other.get("day", -1)) == int(event.get("day", -1)) and words.has("bill_" + str(other["type"])):
					sum += int(other["amount"])
					bills.append(str(words["bill_" + str(other["type"])]).format({"amount": PaperTheme.kr(int(other["amount"]))}))
		var month: Dictionary = {}
		if key == "month_closed":
			for closed: Dictionary in state["firm"]["months"] as Array:
				if int(closed["day"]) == int(event["day"]):
					month = closed
			if int(month["out"]) > int(month["in"]):
				key = "month_short"
		elif key == "clinic_paid" and str(event["kind"]) == "month":
			key = "clinic_paid_month"
		elif key == "line_active":
			key = "office_line"
		if key == "errands_wait" and str((state["firm"].get("care", {}) as Dictionary).get("stage", "")) == Care.REST:
			if (reply["events"] as Array).any(func(one: Dictionary) -> bool: return str(one["type"]) == "updates_ran"):
				continue      # that line sends them to the same list
			key = "errands_wait_rest"
		var line: String = str(words.get(key, (OutWork.read_file(OutWork.CARDS_PATH)["days"] as Dictionary).get(key, ""))).format({
				"month": str(month.get("month", "")), "in": PaperTheme.kr(int(month.get("in", 0))), "out": PaperTheme.kr(int(month.get("out", 0))),
				"short": PaperTheme.kr(int(month.get("out", 0)) - int(month.get("in", 0))),
				"bills": " and ".join(bills) if bills.size() < 3 else "%s and %s" % [", ".join(bills.slice(0, -1)), bills[-1]],
				"amount": PaperTheme.kr(sum), "ip": str(event.get("ip", "")),
				"who": CareLines.called(str(event["who"])) if event.has("who") else FriendLines.customer_name(letters, str(event.get("customer", ""))), "said": one_after_another(str(event.get("said", ""))), "for": str(event.get("for", "")), "took": str(event.get("took", "")), "orders": str(event.get("orders", "")), "back": FirmMail.clock_text(int(event.get("back_at", 0)))})
		if key in ["month_closed", "month_short"]:
			var jobs: int = MonthSheet.paid_once(month)
			if jobs > 0:
				line += " " + str(words["month_once"]).format({"amount": PaperTheme.kr(jobs)})
		# A mail has its own date, and it is often from the evening before.
		if line != "" and several and not is_for_all and event.has("day") and int(event["day"]) != int(state["firm"]["day"]) and not key in MAILS:
			line = GameDate.short_text(int(event["day"])) + ".  " + line
		if line != "" and not out.has(line):
			out.append(line)
	var cards: Dictionary = OutWork.read_file(OutWork.CARDS_PATH)["days"]
	var who: String = "" if mails.is_empty() else mails[0] if mails.size() == 1 else ", ".join(mails.slice(0, -1)) + " and " + mails[-1]
	# The button named another day. Then the card says why it is not that day.
	var until: String = str(GameDate.of(int(reply["promised"]))["text"]) if reply.has("promised") else ""
	if mail_at != -1 and until == "":
		out.insert(mail_at, str(cards["mail_from" if mails.size() == 1 else "mails_from"]).format({"who": who}))
	var first: Array[String] = []
	if until != "":
		first.append(str(cards["early" if who == "" else "early_mail" if mails.size() == 1 else "early_mails"]).format({"date": until, "who": who}))
	if (reply.get("events", []) as Array).any(func(one: Dictionary) -> bool: return str(one["type"]) == "at_the_bench"):
		first.append(str(cards["at_the_bench_today" if SiteLines.is_daytime(state["firm"]) else "at_the_bench"]))
	for at: int in first.size():
		out.insert(1 + at, first[at])
	if lent > 0:
		out.append(str(words.get("lent", "")).format({"amount": PaperTheme.kr(lent)}))
	return out


## What somebody wrote as several lines, in one. Zeb and Malin leave out the full stop, and without it two things run together.
static func one_after_another(said: String) -> String:
	var lines: PackedStringArray = said.split("\n", false)
	for i: int in lines.size() - 1:
		if not lines[i].right(1) in [".", "!", "?", "\"", ":"]:
			lines[i] += "."
	return " ".join(lines)


## No line ends with one or two short words by themselves: the last three stay together when it is broken.
static func kept_together(text: String) -> String:
	var out := PackedStringArray()
	for line: String in text.split("\n"):
		var words: PackedStringArray = line.split(" ")
		if words.size() > 6:
			line = " ".join(words.slice(0, -3)) + " " + "\u00a0".join(words.slice(-3))
		out.append(line)
	return "\n".join(out)


## How long the card stays, in seconds: long enough to read it all, and never longer than somebody would sit still for.
static func reading_time(lines_of_it: Array) -> float:
	var words: int = " ".join(PackedStringArray(lines_of_it)).split(" ", false).size()
	return clampf(maxf(1.1 + 0.9 * lines_of_it.size(), 1.5 + words * 0.27), 2.0, 16.0)


## Who has paid, by the day they did it: {day: [event, ...]}.
static func _payers(reply: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	for raw: Variant in reply.get("events", []) as Array:
		var event: Dictionary = raw as Dictionary
		if str(event["type"]) == "paid":
			var day: int = int(event.get("day", -1))
			if not out.has(day):
				out[day] = []
			(out[day] as Array).append(event)
	return out


static func _names(events: Array, letters: Dictionary) -> String:
	var names := PackedStringArray()
	for event: Dictionary in events:
		var who: String = FriendLines.customer_name(letters, str(event.get("customer", "")))
		if not names.has(who):
			names.append(who)
	if names.size() == 1:
		return names[0]
	return ", ".join(names.slice(0, -1)) + " and " + names[-1]


static func lent(reply: Dictionary) -> int:
	var sum: int = 0
	for raw: Variant in reply.get("events", []) as Array:
		sum += int((raw as Dictionary).get("lent", 0))
	return sum


## True when work took longer than was planned.
static func is_late(event: Dictionary) -> bool:
	return str(event["type"]) == "stop_done" and int(event.get("took", 0)) > int(event.get("planned", 0))
