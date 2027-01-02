extends "res://tests/story2.gd"
## Somebody who follows the guide from the day with three papers until the first payday. `who` is whom they choose, or "nobody"; `paper` is
## what they write; `careless` leaves off everything that has to be asked for. tests/story_school_print.gd prints it.

var who: String = "kent_ove"
var to_agneta: String = "care"  # what she gets for an answer when nobody works for us: "care" or "no"
var lines_on_paper: Array = ["page", "what", "try_all", "copier"]
var way_on_paper: Array = ["time", "480"]
var first: Array = ["clinic", "tomas", "mill", "ingegerd"]

var _asked_school: bool = false


func is_over() -> bool:
	return firm(h).has("school") and str(firm(h)["school"]["stage"]) == "over" and GuideErrands.step(h.get_state()) == "" and str(firm(h)["school"]["contract"]) != ""


func play_school(from: GameHost) -> void:
	Errands.forced = 1
	Zeb.forced = 0  # he has tests of his own, and test_school_order.gd plays him and the school together
	MillWork.forced = 1
	Staff.forced = 0 if who == "alone" else 1
	if str(from.get_state()["place"]["at"]) != "garage":
		does(from, GoCommand.new("garage"))
	play_on(from)
	MillWork.forced = -1
	Errands.forced = -1
	Zeb.forced = -1
	Staff.forced = -1


func _reload() -> void:
	var before: String = JSON.stringify([firm(h).get("errands"), firm(h).get("school"), firm(h).get("staff")])
	super()
	equal(JSON.stringify([firm(h).get("errands"), firm(h).get("school"), firm(h).get("staff")]), before, "the school after loading at " + _step())


## A telephone call, and a mail about what nobody saw coming.
func _is_surprise(reply: Dictionary) -> bool:
	return super(reply) or types(reply).has("staff_rings") or types(reply).has("staff_done") or types(reply).has("agneta_wrote")


## What is answered to Agneta is something said to her.
func _try_button(mail_id: String, action: String, its_own: Dictionary = {}) -> void:
	if not mail_id.begins_with("agneta_"):
		super(mail_id, action, its_own)
		return
	var copy := GameHost.new(1)
	copy.load_save(h.to_save())
	if not bool(copy.submit(SayCommand.new("agneta", action.trim_prefix("reply:")))["ok"]):
		_problem("the button %s under %s is refused" % [action, mail_id])


func _line(name: String, text: String) -> void:
	_write("  %s  %s" % [name.to_upper(), text])


func _ask(whom: String, line: String) -> void:
	var talk: Dictionary = Staff.info(whom)["questions"] if Staff.PEOPLE.has(whom) else SchoolWork.file()["talk"][whom]
	_line("you", str(talk[line]["say"]).format(SchoolWork.says(int(firm(h)["day"]))))
	_line(whom, str(does(h, SayCommand.new(whom, line)).get("text", "")))


func _mail(at: int) -> void:
	var mail: Dictionary = (firm(h)["school"]["mails"] as Array)[at]
	var words: Dictionary = SchoolWork.file()["mails"][str(mail["id"])]
	_line("mail", "%s: %s" % [words["from"], words["subject"]])
	for line: String in words["lines"]:
		_line("    ", line.format(mail["values"]))


func _tells(from: int) -> void:
	var staff: Dictionary = firm(h)["staff"]
	for one: Dictionary in (staff["tells"] as Array).slice(from):
		_line(str(staff["hired"]), str(Staff.file()["tells"][staff["hired"]][one["id"]]).format(one["values"]))


func _begin(reply: Dictionary) -> void:
	super(reply)
	if is_over() and not problems.is_empty() and problems[-1].contains("BEGINS IDLE"):
		problems.remove_at(problems.size() - 1)  # this part ends here
	if reply.has("events") and types(reply).has("staff_rings"):
		_line("at ten", str(OutWork.read_file("res://data/site_cards.json")["days"]["staff_rings"]).format({"who": Staff.info(who)["called"]}))
		_tells(0)


func _hooks() -> void:
	for one: Dictionary in firm(h)["errands"]["papers"]:
		if str(one["state"]) == "open":
			_line("hook %d" % one["hook"], "%s: %s  IF IT WAITS: %s" % [one["who"], one["text"], one["if_it_waits"]])
	_line("room", "%d of %d halves left" % [firm(h)["errands"]["left"], firm(h)["errands"]["room"]])


func _ring(id: String, line: String) -> void:
	_line("you, on the phone", str(Errands.info(id)["phone"]["lines"][line]["say"]))
	_line(str(Errands.info(id)["who"]), str(does(h, RingErrandCommand.new(id, line)).get("text", "")))


func _act(step: String) -> void:
	if not GuideErrands.STEPS.has(step):
		super(step)
		return
	var goal: Dictionary = GuideSites.targets(h.get_state(), step)
	if str(goal["kind"]) == "map":
		if step in ["go_school", "school_back"]:
			_mail(-1)
		_go(str(goal["place"]))
		return
	match step:
		"errands_pick", "errands_left":
			_hooks()
			_pick()
		"errand_clinic":
			does(h, ConnectCableCommand.new("k_card/eth0", h._sim.firm.errands.pulled[1]))
			_line("does", "plugs the card machine in")
		"errand_mill":
			does(h, SetPcAddressCommand.new("m_saw", "192.168.0.20", "255.255.255.0", "192.168.0.1", "198.51.100.53"))
			_line("does", "types 192.168.0.20 into the saw house computer")
		"errand_ingegerd":
			_do(AddRuleCommand.new("router5", {"action": "allow", "proto": "tcp", "port": PerDoor.free_port(h.get_state()), "outside": 1, "from": str(PerDoor.door()["home"]),
					"to_ip": str(Guide.machine_of(h.get_state(), Customers.INGEGERD)["ip"]), "to_port": int(PerDoor.door()["inside"])}))
		"errand_tomas":
			var rule: Dictionary = {}
			for one: Dictionary in device(h, "router5")["rules"]:
				if str(one["from"]) == str(firm(h)["customers"]["tomas"]["home"]):
					rule = one.duplicate()
			rule.erase("id")
			rule["port"] = 8730
			_do(AddRuleCommand.new("router5", rule))
		"school_look":
			for machine: String in ["v_16", "v_20", "v_22"]:
				_line("you", "whose is %s?" % SchoolDay.visitor_name(machine))
				_line("agneta", str(does(h, SayCommand.new("agneta", machine)).get("text", "")))
		"school_ask":
			for line: String in ["same", "before", "copier", "daytime"]:
				_ask("agneta", line)
		"ask_jocke":
			_ask("jocke", "ask")
		"hang_note":
			_line("the note", str(Staff.file()["note"]["text"]))
			_line("what it costs", str(firm(h)["staff"]["costs"]["somebody"]))
			does(h, HangNoteCommand.new())
		"meet":
			_meet()
		"choose":
			var said: String = str(does(h, HireCommand.new(who)).get("text", ""))
			_line("you", "chooses " + who)
			_line(who, said)
		"school_come":
			_ask("agneta", "come")
		"school_come_mail":
			_mail(-1)
			_ask("agneta", "come")
		"write_paper":
			does(h, WritePaperCommand.new(lines_on_paper, str(way_on_paper[0]), str(way_on_paper[1])))
			for line: String in lines_on_paper:
				_line("on the paper", str(Staff.file()["paper"]["lines"][line]["text"]).format({"who": Staff.info(who)["called"], "what": "" if way_on_paper[0] == "" else str(Staff.file()["paper"]["ways"][way_on_paper[0]]["text"]).format({"value": StaffErrand.how_long(int(way_on_paper[1])) if way_on_paper[0] == "time" else way_on_paper[1]})}))
		"staff_rings":
			var answer: String = (firm(h)["staff"]["answers"] as Array)[0]
			var before: int = (firm(h)["staff"]["tells"] as Array).size()
			_line("you", str(Staff.file()["answers"][answer]).format({"what": "lend each address for eight hours"}))
			_line(who, str(does(h, AnswerStaffCommand.new(answer, "time", "480")).get("text", "")))
			_tells(before)
		"school_again":
			_mail(-1)
			_go("school")
		"answer_school":
			_mail(-1)
			_ask("agneta", to_agneta)
		"school_renew":
			var asks: String = str((firm(h)["school"]["can_ask"] as Array)[0])
			_line("does", "lets %s ask again" % device(h, asks)["name"])
			does(h, RenewAddressCommand.new(asks))
		"school_all":
			_ask("teacher", "all")
		"school_mend", "school_copier", "school_others":
			does(h, SetDhcpCommand.new("s_box", true, "192.168.10.100", "192.168.10.149", 1, 480))
			_line("does", "lends each address for eight hours, from .100 to .149")
			_say_remarks()
		"answer_agneta":
			_mail(-1)
			_ask("agneta", "each" if who == "nobody" else "month")
		_:
			_problem("the player does not know what to do at " + step)


func _pick() -> void:
	for id: String in first:
		var sheet: Dictionary = GuideErrands.paper(h.get_state(), id)
		if sheet.is_empty():
			continue
		var left: int = int(firm(h)["errands"]["left"])
		if id == "clinic" and left >= 1:
			return _ring(id, "cable")
		if id == "tomas" and left >= 1:
			return _ring(id, "number")
		if id == "mill" and left >= 2:
			return _go("mill")
		if id == PerDoor.ID and left >= int(sheet["phone_size"]):
			return _ring(id, "how")


func _meet() -> void:
	var staff: Dictionary = firm(h)["staff"]
	for one: String in staff["letters"]:
		if (staff["met"] as Dictionary).has(one):
			continue
		_line("letter", str(staff["people"][one]["how"]))
		for line: String in staff["people"][one]["letter"]:
			_line("    ", line)
		does(h, MeetCommand.new(one))
		for question: String in (Staff.info(one)["questions"] as Dictionary).keys().slice(0, 2):
			_ask(one, question)
		return
