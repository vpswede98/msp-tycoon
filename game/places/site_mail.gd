class_name SiteMail
extends RefCounted
## What Eva, Birgitta, Gittan and Rolf have written in chapter 2, and the papers that go with it, made from the
## state and data/site_mails.json. It keeps nothing.

static func _data() -> Dictionary:
	return OutWork.read_file("res://data/site_mails.json")


## The mails in the shape FirmMail.inbox() gives. An action here also has the command it leads to: {"id", "text",
## "command", "words": our answer}.
static func mails(state: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var firm: Dictionary = state["firm"]
	for raw: Dictionary in ((firm.get("clinic", {}) as Dictionary).get("mails", []) as Array) + ((firm.get("mill", {}) as Dictionary).get("mails", []) as Array):
		var id: String = str(raw["id"])
		var words: Dictionary = _data()["mails"][id]
		if int(raw["day"]) == int(state["firm"]["day"]) and int(raw["at"]) > int(state["firm"]["clock"]):
			continue  # she writes it when the player has gone
		# Some of them can be written again another month. Each has been read or not by itself.
		var shown: String = id if not out.any(func(one: Dictionary) -> bool: return str(one["id"]) == id) else "%s_%d" % [id, int(raw["day"])]
		var mail: Dictionary = _mail(state, shown, str(words["from"]), words, int(raw["day"]), int(raw["at"]), raw["values"])
		out.append(mail)
		var replies: Array = _replies(words)
		if replies.is_empty():
			continue
		if str(raw["reply"]) == "":
			if id == "gittan_keep" and str(state["firm"]["office"]["state"]) != "offered":
				continue  # the room is rented, and that is an answer too
			mail["actions"] = replies.map(func(reply: Dictionary) -> Dictionary:
				return {"id": "reply:" + str(reply["id"]), "text": str(reply["button"]), "words": "\n".join(PackedStringArray(reply["lines"])),
						"command": ReplyMailCommand.new(id, str(reply["id"])).to_dict()})
			continue
		for reply: Dictionary in replies:
			if str(reply["id"]) == str(raw["reply"]):
				mail["sent"] = {"text": "\n".join(PackedStringArray(reply["lines"])), "time": FirmMail.clock_text(int(raw["reply_at"]))}
		var answer: Dictionary = words.get("answered_" + str(raw["reply"]), words.get("answered", {}))
		if not answer.is_empty():
			out.append(_mail(state, id + "_answered", str(words["from"]), answer, int(raw["reply_day"]), int(raw["answered_at"]), {}))
	out.append_array(CareLines.mails(state))
	out.append_array(_school_mails(state))
	out.append_array(_zeb_mails(state))
	out.append_array(_spring_mails(state))
	var raced: Dictionary = RaceTalk.mail(state)
	if not raced.is_empty() and (int(raced["day"]) < int(state["firm"]["day"]) or int(raced["at"]) <= int(state["firm"]["clock"])):
		out.append(_mail(state, str(raced["id"]), str(raced["from"]), raced, int(raced["day"]), int(raced["at"]), {}))
	for mail: Dictionary in out:
		mail["unread"] = FirmMail.is_unread(state["firm"], mail)
	return out


## What Inger Stavling writes when nobody answers the phone.
static func _spring_mails(state: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for raw: Dictionary in GuideSpring.of(state).get("mails", []):
		if int(raw["day"]) < int(state["firm"]["day"]) or int(raw["at"]) <= int(state["firm"]["clock"]):
			out.append(_mail(state, str(raw["id"]), str(raw["from"]), raw, int(raw["day"]), int(raw["at"]), {}))
			if raw.has("actions"):
				out[-1]["actions"] = raw["actions"]
	for raw: Dictionary in GuideBill.of(state).get("mails", []):
		if int(raw["day"]) < int(state["firm"]["day"]) or int(raw["at"]) <= int(state["firm"]["clock"]):
			out.append(_mail(state, "bill_" + str(raw["id"]), str(raw["from"]), raw, int(raw["day"]), int(raw["at"]), {}))
			if raw.has("reply"):
				out[-1]["actions"] = [{"id": "reply:tell", "text": str(raw["reply"]["button"]), "words": str(raw["reply"]["text"]), "command": BillMailCommand.new().to_dict()}]
			elif raw.has("sent"):
				out[-1]["sent"] = {"text": str(raw["sent"]["text"]), "time": FirmMail.clock_text(int(raw["sent"]["at"]))}
	return out


## What Agneta has written, and what the one who works for us has written about the day at the school.
static func _school_mails(state: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var firm: Dictionary = state["firm"]
	var school: Dictionary = firm.get("school", {}) as Dictionary
	for raw: Dictionary in school.get("mails", []):
		var id: String = str(raw["id"])
		var words: Dictionary = SchoolWork.file()["mails"][id]
		out.append(_mail(state, "%s_%d" % [id, int(raw["day"])], str(words["from"]), words, int(raw["day"]), GameDate.minutes_of(str(words["time"])), raw["values"]))
		if (id.begins_with("agneta_thanks") or id == "agneta_asks") and not str(school["contract"]) in ["", "no"]:
			out[-1]["answered"] = true
		elif id.begins_with("agneta_thanks") or id == "agneta_asks":
			var actions: Array = []
			for line: String in school["lines"]:
				if line in ["each", "month", "care", "no"]:
					var say: String = str(SchoolWork.file()["talk"]["agneta"][line]["say"])
					actions.append({"id": "reply:" + line, "text": str(SchoolWork.file()["answers"][line]).format(raw["values"]), "words": say, "command": SayCommand.new("agneta", line).to_dict()})
			out[-1]["actions"] = actions
	if not out.is_empty() and str(school["stage"]) in [SchoolJob.DAYTIME, SchoolJob.NOTE]:
		# Whoever drove home without having said when, says so here.
		var values: Dictionary = SchoolWork.says(int(firm["day"]))
		# After a day that was promised and missed, the answer begins with sorry.
		var missed: bool = (school["said"] as Array).has(SchoolWork.MISSED)
		out[-1]["actions"] = [{"id": "reply:come", "text": str(SchoolWork.file()["answers"]["sorry" if missed else "come"]).format(values),
				"words": str(SchoolWork.file()["talk"]["agneta"]["come"]["sorry" if missed else "say"]).format(values), "command": SayCommand.new("agneta", "come").to_dict()}]
	var staff: Dictionary = firm.get("staff", {}) as Dictionary
	var who: String = str(staff.get("hired", ""))
	if who == "":
		return out
	var from: String = str(Staff.info(who)["name"])
	var tells: Array = staff["tells"]
	if not tells.is_empty() and str(school["stage"]) != SchoolJob.RINGS and int(school["go_day"]) >= 0:
		var day: int = mini(int(school["go_day"]), int(firm["day"]))
		out.append(_mail(state, "%s_school_%d" % [who, day], from, {"subject": str(Staff.file()["mail"]["school"]), "lines": tells.map(func(one: Dictionary) -> String:
			return str(Staff.file()["tells"][who][str(one["id"])]).format(one["values"]))}, day, 14 * 60 + 5, {}))
	for line: Dictionary in firm["book"]:
		if str(line["text"]).begins_with("Pay for " + str(Staff.info(who)["called"])):
			out.append(_mail(state, who + "_first_pay", from, {"subject": str(Staff.file()["mail"]["pay"]), "lines": [Staff.file()["first_pay"][who]]}, int(line["day"]), 12 * 60 + 10, {}))
			break
	return out


## Zeb asks for work, in the middle of the night, and it is there the day after. It can be answered once: there is no button under what he says to the answer.
static func _zeb_mails(state: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var zeb: Dictionary = GuideZeb.of(state)
	if zeb.is_empty():
		return out
	for one: Dictionary in zeb.get("mails", []):
		var words: Dictionary = Zeb.info(str(one["id"]))["wants"]
		var mail: Dictionary = _mail(state, "customer_" + str(one["id"]), str(Zeb.info(str(one["id"]))["customer"]), words, int(one["day"]), GameDate.minutes_of("13:20"), {})
		if words.has("reply"):
			_answer_customer(state, mail, one, words["reply"])
		out.append(mail)
	if (zeb["mail"] as Dictionary).is_empty():
		return out
	var asks: Dictionary = zeb["mail"]
	var id: String = str(asks["id"])
	out.append(_mail(state, id, str(asks["from"]), asks, int(asks["day"]) - 1, GameDate.minutes_of(str(asks["time"])), {}))
	if not (zeb["said"] as Array).is_empty():
		out[-1]["answered"] = true
		out.append(_mail(state, id + "_said", str(asks["from"]), {"subject": "Re: " + str(asks["subject"]).trim_prefix("Re: "), "lines": zeb["said"]}, int(zeb["said_at"][0]), int(zeb["said_at"][1]), {}))
	if not (zeb["offers"] as Array).is_empty():
		out[-1]["actions"] = [{"id": "zeb_answer", "text": str(CallSheet.words()["play"]["answer"])}]
	return out


## A customer who wrote gets a line that somebody comes: the button under their mail, and then what was sent.
static func _answer_customer(state: Dictionary, mail: Dictionary, one: Dictionary, reply: Dictionary) -> void:
	var values: Dictionary = {"firm": str(state["firm"].get("name", ""))}
	var text: String = "\n".join(PackedStringArray((reply["lines"] as Array).map(func(line: String) -> String: return line.format(values))))
	if int(one["replied"]) >= 0:
		mail["sent"] = {"text": text, "time": FirmMail.clock_text(int(one["replied"]))}
	elif bool(one["open"]):
		mail["actions"] = [{"id": "reply:" + str(reply["id"]), "text": str(reply["button"]), "words": text,
				"command": ReplyMailCommand.new("customer_" + str(one["id"]), str(reply["id"])).to_dict()}]


static func _replies(words: Dictionary) -> Array:
	if words.has("replies"):
		return words["replies"]
	return [{"id": "tell", "button": str(words["button"]), "lines": words["reply"]}] if words.has("reply") else []


static func _mail(state: Dictionary, id: String, from: String, words: Dictionary, day: int, at: int, values: Dictionary) -> Dictionary:
	var text: Dictionary = words.duplicate(true)
	var filled: Dictionary = values.duplicate()
	filled["firm"] = str(state["firm"].get("name", ""))
	text["subject"] = str(text["subject"]).format(filled)
	text["lines"] = (text["lines"] as Array).map(func(line: String) -> String: return line.format(filled))
	return FirmMail._mail(id, id.get_slice("_", 0), {"from": from, "it": text}, "it", day, at)


## The letters that lie somewhere: [{"id", "day", "place"}].
static func letters(state: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for letter: Dictionary in state["firm"]["clinic"]["letters"]:
		out.append({"id": str(letter["id"]), "day": int(letter["day"]), "place": OutWork.OFFICE if str(letter["id"]) == "isp_office" else NetworkSim.GARAGE})
	if str(state["firm"]["office"]["state"]) != "none":
		out.append({"id": "gittan_terms", "day": int(state["firm"]["office"]["day"]), "place": OutWork.OFFICE})
	return out


## A letter or paper with everything filled in: {"heading", "to", "date", "lines"}.
static func letter(state: Dictionary, isp: Dictionary, id: String) -> Dictionary:
	var words: Dictionary = (_data()["letters"][id] as Dictionary).duplicate(true)
	var firm: Dictionary = state["firm"]
	var values: Dictionary = SiteLines.values(state, isp, "")
	for one: Dictionary in letters(state):
		if str(one["id"]) == id:
			# "day" is when it came. Eva wrote hers the working day before.
			var written: int = GameDate.working_day_before(int(one["day"])) if id.begins_with("eva_contract_") else int(one["day"])
			values["date"] = str(GameDate.of(written)["text"])
	var text: Array = words["lines"]
	if id == "isp_office":
		var details: Array = words["lines_fixed"] if bool(firm["office"]["fixed"]) else words["lines_auto"]
		# The letter is from the day the line was opened. A second address that was phoned in later is not in it.
		var line: Dictionary = (firm["lines"] as Dictionary).get(OutWork.OFFICE, {})
		var extra: Dictionary = line.get("extra", {})
		if str(extra.get("state", "")) == "active" and int(extra["day"]) == int(line["day"]):
			details = words["lines_two"]
			values["extra_ip"] = str(extra["ip"])
		text = text + details
		for plan: Dictionary in isp.get("plans", []):
			if str(plan["id"]) == str(((firm["lines"] as Dictionary).get(OutWork.OFFICE, {}) as Dictionary).get("plan", "")):
				values["plan"] = str(plan["name"])
	elif id == "gittan_terms":
		var own: Dictionary = words["own"]
		var office: Dictionary = firm["office"]
		var costs: Dictionary = office["costs"]
		values.merge({"month_in": PaperTheme.kr(int(office["month_in"])), "month_out": PaperTheme.kr(int(office["month_out"])), "clinic": PaperTheme.kr(int(costs["clinic"])),
				"rent": PaperTheme.kr(int(costs["rent"])), "line": PaperTheme.kr(int(costs["line"])), "second": PaperTheme.kr(int(costs["second"]))})
		var ordered: bool = (firm["lines"] as Dictionary).has(OutWork.OFFICE)
		# Everything that is in the sum has a row of its own, and what is not in it stands under it.
		var rows: Array[String] = ["heading", "every", "month_in", "month_out"]
		if int(costs["clinic"]) > 0:
			rows.append("clinic_month")
		rows.append_array(["rent", "line_fixed" if bool(costs["fixed"]) else "line_auto"])
		if int(costs["second"]) > 0:
			rows.append("second")
		rows.append("left" if int(office["each_month"]) >= 0 else "short")
		if int(costs["clinic"]) == 0:
			rows.append("clinic_visit")
		if not ordered:
			rows.append("plans")
		words["own_lines"] = rows.map(func(key: String) -> String: return str(own[key]).format(values))
	return {"heading": str(words["heading"]), "to": str(words.get("to", "")).format(values), "date": str(words.get("date", "")).format(values),
			"lines": text.map(func(line: String) -> String: return line.format(values)), "own": words.get("own_lines", [])}


## The clinic's invoice as it will be, or was: {"address", "lines": [{"text", "amount"}], "sum", "posted"}.
static func invoice(state: Dictionary, kind: String) -> Dictionary:
	var words: Dictionary = _data()["invoices"]
	var clinic: Dictionary = state["firm"]["clinic"]
	var sum: int = 0
	var cut: int = 0
	var posted: String = ""
	for one: Dictionary in (clinic["due"] as Array) + (clinic["invoices"] as Array):
		if str(one["kind"]) == kind:
			sum = int(one["amount"])
			cut = int(one["cut"])
			if one.has("due_day"):
				posted = str(words["posted"]).format({"date": GameDate.of(int(one["day"]))["text"], "due": GameDate.of(int(one["due_day"]))["text"]})
	var values: Dictionary = {"date": ""}
	for line: Dictionary in clinic["notebook"]:
		if str(line["key"]) == ("tick_apart" if kind == "job" else "mended"):
			values["date"] = str(GameDate.of(int(line["day"]))["text"])
			break
	var lines: Array = [{"text": str(words[kind + "_line"]).format(values), "amount": sum + cut}]
	if cut > 0:
		for entry: Dictionary in clinic["cut"]:
			if str(entry["for"]) == kind and str(entry["thing"]) != "guest_out":
				values["date"] = str(GameDate.of(int(entry["day"]))["text"])
				break
		lines.append({"text": str(words["cut_line"]).format(values), "amount": -cut})
	return {"address": words["address"], "lines": lines, "sum": sum, "posted": posted}


## Birgitta's notebook, day by day: [{"day", "date", "lines": [{"time", "text", "tick"}]}]. First the morning after
## the power cut, then what came after. A day with nothing written on it is not there.
static func notebook(state: Dictionary) -> Array[Dictionary]:
	var words: Dictionary = SiteTalk.at("birgitta/notebook")
	var clinic: Dictionary = state["firm"]["clinic"]
	var days: Dictionary = {}
	var morning: int = int(clinic.get("called_day", -1))
	for said: String in (words["morning"] as Array) + (words["morning_closed" if PlaceTalk.is_closed_all_day(morning) else "morning_open"] as Array):
		_note(days, morning, said.get_slice(" ", 0), said.substr(said.find(" ") + 1))
	if str(clinic.get("meter", "")) != "" and int(clinic["meter_day"]) >= 0:
		_note(days, int(clinic["meter_day"]), "", str(words["meter"]))
	for line: Dictionary in clinic["notebook"]:
		var day: int = int(line["day"])
		var time: String = GameDate.time_text(int(line["minutes"])).replace(":", ".")
		if str(line["key"]) == "tick_apart":
			# She tries one thing at a time, and ticks it when it works.
			for tick: String in ["tick_rec_out", "tick_card_out", "tick_journal", "tick_pictures", "tick_guest_out", "tick_apart"]:
				_note(days, day, time if tick == "tick_rec_out" else "", str(words[tick]), true)
			continue
		_note(days, day, time, str(words[str(line["key"])]).format({"firm": str(state["firm"].get("name", "")), "thing": str((words["things"] as Dictionary).get(str(line["thing"]), ""))}))
	var out: Array[Dictionary] = []
	var dates: Array = days.keys()
	dates.sort()
	for day: int in dates:
		out.append({"day": day, "date": str(GameDate.of(day)["text"]) if day >= 0 else "", "lines": days[day]})
	return out


static func _note(days: Dictionary, day: int, time: String, text: String, tick: bool = false) -> void:
	if not days.has(day):
		days[day] = []
	(days[day] as Array).append({"time": time, "text": text, "tick": tick})
