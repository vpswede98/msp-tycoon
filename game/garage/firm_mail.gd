class_name FirmMail
extends RefCounted
## The mails the firm's customers send, made from the state and data/letters.json. It
## keeps nothing: a mail is there because of what has happened, so a loaded game has the
## same ones.

const ROUTER := "router5"
## When the player comes to the garage, in minutes after midnight: 16:10.
const COMES_IN := 970
const OLD := 30  ## days after which nobody goes on about a mail that was never read


## Whether a letter about this customer's trouble is among the mails. Somebody who waits for something else writes about that.
static func writes_of_trouble(customer: Dictionary) -> bool:
	return not (customer.get("trouble", {}) as Dictionary).is_empty() and str(customer.get("want", "")) == "" and str(customer["state"]) != "asked"


## Every mail up to today, oldest first. `last_try` is the code of each customer's latest
## failed try: {"gittan": "WRONG_MACHINE"}.
static func mails(state: Dictionary, letters: Dictionary, last_try: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var firm: Dictionary = state["firm"]
	var customers: Dictionary = firm["customers"]
	for who: String in letters:
		if who == "words" or not customers.has(who):
			continue
		var words: Dictionary = letters[who]
		var customer: Dictionary = customers[who]
		var asked: bool = str(customer["state"]) == "asked"
		var trouble: Dictionary = customer.get("trouble", {})
		var want: String = str(customer.get("want", ""))
		if words.has("ask") and int(customer.get("ask_day", -1)) >= 0 and str(customer["state"]) != "none":
			out.append(_mail(who, who, words, "ask", int(customer["ask_day"]), -1))
			var answered: bool = int(customer.get("answered_day", -1)) >= 0
			var price: Dictionary = {"price": int(customer.get("price", 0))}
			if asked and not answered:
				out[-1]["actions"] = [{"id": "answer", "text": str(letters["words"]["answer"]), "words": _reply(words, price)}]
			if answered:
				out[-1]["answered"] = true  # an old save does not know when
				var at: int = int(customer.get("answered_at", -1))
				if at >= 0:
					out[-1]["sent"] = {"text": _reply(words, price), "time": clock_text(at)}
					out.append(_mail(who + "_answered", who, words, "answered", int(customer["answered_day"]), int(customer.get("reply_at", at))))
				if asked:
					out[-1]["actions"] = _actions(state, letters, who, last_try)
			if words.has("named") and int(customer.get("named_day", -1)) >= 0:
				out.append(_mail(who + "_named", who, words, "named", int(customer["named_day"]), int(customer["named_at"])))
				out[-1]["lines"] = (out[-1]["lines"] as Array).map(func(line: String) -> String: return line.format({"ip": customer["name_ip"]}))
				if asked:
					out[-1]["actions"] = _actions(state, letters, who, last_try)
		if words.has("works") and int(customer.get("reached_day", -1)) >= 0:
			var beside: bool = str(customer.get("beside", "")) != "" and words.has("works_beside")
			out.append(_mail(who + "_works", who, words, "works_beside" if beside else "works", int(customer["reached_day"]), int(customer.get("reached_at", -1))))
			# Whoever is shut out while the networks are being moved can be asked to try.
			if trouble.is_empty() and _is_cut_off(firm, who):
				out[-1]["actions"] = _actions(state, letters, who, last_try)
			# From in here the name ends at the router, so it is opened at the machine's own address.
			var page_at: String = str(Guide.machine_of(state, who).get("ip", ""))
			if words.has("page") and page_at != "" and not out[-1].has("actions"):
				out[-1]["actions"] = [{"id": "page", "text": str(words["page"]).format({"ip": page_at})}]
		var bill: Dictionary = _first_invoice(firm, who)
		if words.has("note_yes") and int(bill.get("paid_day", -1)) >= 0 and str(bill.get("noted", "")) != "":
			out.append(_mail(who + "_note", who, words, "note_" + str(bill["noted"]), int(bill["paid_day"])))
		var net: Dictionary = firm.get("net", {})
		if words.has("net") and int(net.get("asked_day", -1)) >= 0:
			out.append(_mail(who + "_net", who, words, "net", int(net["asked_day"])))
			if Guide.can_look_before(state):
				out[-1]["actions"] = [{"id": "reach", "text": str(letters["words"]["reach"])}]
			if str(net["state"]) == "done":
				out.append(_mail(who + "_net_done", who, words, "net_done", int(net["day"]), int(net.get("done_at", -1))))
				if not Guide.machine_of(state, who).is_empty():
					out[-1]["actions"] = [{"id": "reach", "text": str(letters["words"]["reach"])}]
		var night: Dictionary = firm.get("night", {})
		if words.has("night") and str(night.get("state", "")) == NightCall.DONE:
			out.append(_mail(who + "_night", who, words, "night", int(night["day"]) + 1))
		var granted: Dictionary = customer.get("granted", {})
		if not granted.is_empty():
			var wish: String = str(granted["want"])
			out.append(_mail("%s_%s" % [who, wish], who, words, wish, int(granted["asked_day"])))
			if words.has(wish + "_done"):
				out.append(_mail("%s_%s_done" % [who, wish], who, words, wish + "_done", int(granted["day"]), int(granted["at"])))
		var eased: Dictionary = customer.get("eased", {})
		if not eased.is_empty():
			var told: String = "%s_trouble_%d" % [who, int(eased["asked_day"])]
			out.append(_mail(told, who, words, _about(eased, words), int(eased["asked_day"])))
			out.append(_mail(told + "_over", who, words, "trouble_over", int(eased["day"]), int(eased["at"])))
		if want != "":
			var key: String = "more" if want == "more" else "moved"
			out.append(_mail("%s_%s" % [who, key], who, words, key, int(customer.get("want_day", firm["day"]))))
			out[-1]["actions"] = _actions(state, letters, who, last_try)
		elif writes_of_trouble(customer):
			var better: Dictionary = CareWork.instead_of(firm, who)
			out.append(_mail("%s_trouble_%d" % [who, int(trouble["day"])], who, words, _about(trouble, words), int(trouble["day"])) if better.is_empty() else CareLines.mail(state, better)[0])
			out[-1]["actions"] = _actions(state, letters, who, last_try)
	out.append_array(_thanks(firm, letters))
	for raw: Variant in firm.get("stops", []) as Array:
		var stop: Dictionary = raw as Dictionary
		for who: Variant in stop["minded"] as Array:
			var words: Dictionary = letters.get(str(who), {})
			if words.has("minded"):
				var again: bool = words.has("minded_again") and out.any(func(mail: Dictionary) -> bool: return str(mail["id"]).begins_with(str(who) + "_minded"))
				# What was done after 23 is noticed in the night and written about the day after.
				var at_night: bool = str(stop["when"]) == "tonight"
				out.append(_mail("%s_minded_%d" % [str(who), int(stop["day"])], str(who), words, "minded_again" if again else "minded",
						int(stop["day"]) + (1 if at_night else 0), -1 if at_night else int(stop.get("back_at", -1))))
		for who: Variant in stop.get("late_told", []) as Array:
			out.append(_mail("%s_late_%d" % [str(who), int(stop["day"])], str(who), letters[str(who)], "late", int(stop["day"]) + 1))
	out.append_array(SiteMail.mails(state))
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var one: Array = [int(a["day"]), int(a["minutes"]), str(a["id"])]
		return one < [int(b["day"]), int(b["minutes"]), str(b["id"])])
	for mail: Dictionary in out:
		mail["unread"] = is_unread(firm, mail)
	return out


## It has not been opened. Whoever has answered it has read it, also when the answer was sent without the letter being opened first.
static func is_unread(firm: Dictionary, mail: Dictionary) -> bool:
	return not mail.has("sent") and not bool(mail.get("answered", false)) and not (firm["seen"] as Dictionary).has("mail_" + str(mail["id"]))


## Who was told before a stop says something back, one of them each time, and nobody twice.
## When it took longer than was said there is another mail about that.
static func _thanks(firm: Dictionary, letters: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var left: Array = ["micke", "zeb", "gittan"].filter(func(who: String) -> bool: return (letters.get(who, {}) as Dictionary).has("told"))
	for raw: Variant in firm.get("stops", []) as Array:
		var stop: Dictionary = raw as Dictionary
		if not bool(stop.get("told", false)) or not (stop.get("late_told", []) as Array).is_empty():
			continue
		for who: String in left:
			var since: int = int(((firm["customers"] as Dictionary).get(who, {}) as Dictionary).get("reached_day", -1))
			if since >= 0 and since <= int(stop["day"]):
				var at_night: bool = str(stop["when"]) == "tonight"
				out.append(_mail("%s_told_%d" % [who, int(stop["day"])], who, letters[who], "told",
						int(stop["day"]) + (1 if at_night else 0), -1 if at_night else int(stop.get("back_at", -1))))
				left.erase(who)
				break
	return out


## They describe it differently when it is the name that leads somewhere else.
static func _about(trouble: Dictionary, words: Dictionary) -> String:
	return "trouble_name" if str(trouble["code"]) == "NAME_POINTS_ELSEWHERE" and words.has("trouble_name") else "trouble"


static func _is_cut_off(firm: Dictionary, who: String) -> bool:
	return ((firm.get("net", {}) as Dictionary).get("cut_off", []) as Array).any(func(line: Dictionary) -> bool: return str(line["customer"]) == who)


## Everything in the mail window, oldest first: Micke's first mails from data/papers.json,
## and after them what the firm's customers have written.
static func inbox(state: Dictionary, papers: Dictionary, letters: Dictionary, tries: Dictionary, micke_try: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var firm: Dictionary = state["firm"]
	if not bool(firm["online"][3]):
		return out  # there is no Mail on the PC before the garage is online, so nothing waits there
	var micke: Dictionary = firm["customers"]["micke"]
	var answered: int = Guide.reply_day(state)
	var gone: bool = str(firm["visit"]["state"]) == "gone"
	var reached: bool = bool(firm["first"][3])
	for raw: Variant in papers.get("mails", []) as Array:
		var mail: Dictionary = (raw as Dictionary).duplicate(true)
		var when: String = str(mail.get("when", ""))
		if bool(mail.get("after_reply", false)):
			if answered < 0:
				continue
			var back_at: int = int(Guide.reply_times(state)["back_at"])
			_stamp(mail, answered, back_at if back_at >= 0 else COMES_IN)
		elif when == "gone":
			if not gone:
				continue
			_stamp(mail, int(firm["visit"]["day"]), COMES_IN - 6)
			if not reached:
				mail["actions"] = _first_actions(state, papers["words"], micke_try)
		elif when == "reached":
			if not gone or not reached:
				continue
			var at: int = int(micke.get("reached_at", -1))
			_stamp(mail, int(micke.get("reached_day", firm["day"])), at if at >= 0 else COMES_IN)
		elif when == "paid":
			var bill: Dictionary = _first_invoice(firm, "micke")
			if int(bill.get("paid_day", -1)) < 0:
				continue
			_stamp(mail, int(bill["paid_day"]), int(mail["at"]))
			mail["lines"] = (mail["lines"] as Array).map(func(line: String) -> String: return line.format({"firm": str(firm.get("name", ""))}))
		elif answered >= 0:
			mail.erase("reply")
		out.append(mail)
	for mail: Dictionary in out:
		if not mail.has("minutes"):
			_stamp(mail, int(mail["day"]), int(mail["at"]))
		# In bold until it is opened. When the next customer has written these are old news.
		var next: String = str(((firm["customers"] as Dictionary).get("gittan", {}) as Dictionary).get("state", "none"))
		mail["unread"] = next == "none" and is_unread(firm, mail) and (answered < 0 or str(mail["id"]) != "any_news")
	out.append_array(mails(state, letters, tries))
	# Our address is a new one that stays. Whoever has not noticed yet can be told under the
	# last thing they wrote.
	var left: String = Guide.name_left_behind(state)
	for place: int in range(out.size() - 1, -1, -1):
		if left != "" and sender(str(out[place]["id"])) == left:
			if not out[place].has("actions"):
				out[place]["actions"] = _actions(state, letters, left, tries)
			break
	return out


## The newest mail that waits to be read, or {}. When something from a later day has been read,
## whoever left it did so on purpose, and nobody goes on about it. The same with a mail that is more than a month old `today`.
static func waiting(all: Array, today: int = -1) -> Dictionary:
	var out: Dictionary = {}
	var read_day: int = -1
	for raw: Variant in all:
		var mail: Dictionary = raw as Dictionary
		if not bool(mail.get("unread", false)):
			read_day = maxi(read_day, int(mail["day"]))
	for raw: Variant in all:
		var mail: Dictionary = raw as Dictionary
		if bool(mail.get("unread", false)) and int(mail["day"]) >= read_day and (today < 0 or int(mail["day"]) >= today - OLD):
			out = mail
	return out


static func _first_actions(state: Dictionary, words: Dictionary, micke_try: String) -> Array:
	var actions: Array = [{"id": "try", "text": words["try"]}]
	if micke_try != "OK":
		actions.append({"id": "why", "text": words["why"]})
	var name_ip: String = str(state["firm"]["customers"]["micke"]["name_ip"])
	if name_ip != "" and name_ip != str(state["devices"][ROUTER]["wan"]["ip"]):
		actions.append({"id": "point", "text": words["point"]})
	return actions


static func _stamp(mail: Dictionary, day: int, minutes: int) -> void:
	var date: Dictionary = GameDate.of(day)
	mail["day"] = day
	mail["minutes"] = minutes
	mail["time"] = clock_text(minutes)
	mail["date"] = "%s %d %s %s" % [str(date["weekday_name"]).left(3), int(date["day"]), str(date["month_name"]).left(3), clock_text(minutes)]


static func _first_invoice(firm: Dictionary, who: String) -> Dictionary:
	for raw: Variant in firm.get("invoices", []) as Array:
		if str((raw as Dictionary)["customer"]) == who:
			return raw as Dictionary
	return {}


## Whose mail this is, from its id.
static func sender(mail_id: String) -> String:
	return mail_id.get_slice("_", 0)


## A mail with the time it was written. `at` is minutes after midnight for what was written
## this evening. Without it the time is in the letter, and a time later than when the
## player comes in belongs to the evening before.
static func _mail(id: String, who: String, words: Dictionary, key: String, day: int, at: int = -1) -> Dictionary:
	var text: Dictionary = words[key]
	var time: String = str(text.get("time", ""))
	if at >= 0:
		time = clock_text(at)
	var minutes: int = int(time.get_slice(":", 0)) * 60 + int(time.get_slice(":", 1))
	if at < 0 and minutes > COMES_IN:
		day -= 1
	var date: Dictionary = GameDate.of(day)
	return {"id": id, "from": str(words["from"]), "subject": str(text["subject"]), "lines": (text["lines"] as Array).duplicate(),
			"date": "%s %d %s %s" % [str(date["weekday_name"]).left(3), int(date["day"]), str(date["month_name"]).left(3), time],
			"day": day, "minutes": minutes, "time": time, "customer": who}


static func clock_text(minutes: int) -> String:
	return "%02d:%02d" % [posmod(minutes, 1440) / 60, posmod(minutes, 60)]


## Our own answer to them, with the price they pay.
static func _reply(words: Dictionary, values: Dictionary) -> String:
	return "\n".join(PackedStringArray(words["reply"]["lines"])).format(values)


static func _actions(state: Dictionary, letters: Dictionary, who: String, last_try: Dictionary) -> Array:
	var shared: Dictionary = letters["words"]
	var actions: Array = [{"id": "try", "text": str(letters[who]["try"])}]
	if str(last_try.get(who, "OK")) != "OK":
		actions.append({"id": "why", "text": str(shared["why"])})
	# Only an address of ours where what they need can lead to them.
	for ip: String in Guide.name_choices(state, who):
		actions.append({"id": "point:" + ip, "text": str(shared["name"]).format({"name": str(state["firm"]["customers"][who]["host_name"]), "ip": ip}),
				"place": Guide.own_addresses(state).find(ip)})
	return actions
