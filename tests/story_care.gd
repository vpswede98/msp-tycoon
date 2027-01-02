extends "res://tests/case_care.gd"
## Somebody who does what the guide says through the five evenings of the clinic's autumn, and nothing else. `plan` is what they choose
## where there is something to choose, and `lines` is everything they read on the way. `problems` is what a player would stumble on: a
## step that does not lead on, words that are not filled in, an evening with nothing in it, a calendar that promised another day.
## tests/story_care_print.gd prints it and tests/test_guide_care.gd judges it.

## So many days may pass with nothing in them. More only where a test has closed what comes in between.
var most_days: int = 31
## What there is to choose, and what is chosen when nothing else is said.
var plan: Dictionary = {"stellan": "in", "copy": "copy_treat", "wall": "r5", "papers": ["care_school", "care_mill", "care_tomas"], "careless": false, "micke": "leave", "read": true, "until": 5}
## Every step is saved and loaded again, and has to be the same.
var reloads: bool = false

var h: GameHost
var lines: PackedStringArray = PackedStringArray()
var problems: PackedStringArray = PackedStringArray()
var steps: PackedStringArray = PackedStringArray()

var _on_card: String = ""
var _evening: Array[String] = []


func _write(text: String) -> void:
	lines.append(text)


func _problem(text: String) -> void:
	problems.append("%s, %s: %s" % [firm(h)["date"]["text"], Guide.step(h.get_state()), text])


func follow(from: GameHost) -> GameHost:
	h = from
	_day_begins({})
	var last: String = ""
	var same: int = 0
	for _time: int in 260:
		if reloads:
			_reload()
		var state: Dictionary = h.get_state()
		var step: String = Guide.step(state)
		if _is_over(state, step):
			_card(step, state)
			break
		var devices: Dictionary = state["devices"]
		var now: String = JSON.stringify([step, state["place"]["at"], state["firm"], devices["router5"]["rules"], devices["k_xray"], devices["s_box"]])
		same = same + 1 if now == last else 0
		last = now
		if problems.size() > 8:
			break
		if same > 1:
			_problem("doing what it says changes nothing")
			break
		_card(step, state)
		_act(step, state)
	check(_is_over(h.get_state(), Guide.step(h.get_state())), "the five evenings come to an end: at %s, %s" % [Guide.step(h.get_state()), firm(h)["date"]["text"]])
	return h


func _is_over(state: Dictionary, step: String) -> bool:
	var until: String = EVENINGS[int(plan["until"])]
	return care_of(h).is_done(until) and care_of(h).due.is_empty() and Guide.is_idle(step) and str(state["place"]["at"]) == "garage"


func _reload() -> void:
	var next: GameHost = host(7)
	if not next.load_save(JSON.parse_string(JSON.stringify(h.to_save())) as Dictionary):
		_problem("the save does not load")
		return
	if JSON.stringify(next.get_state()["firm"]) != JSON.stringify(h.get_state()["firm"]) or Guide.step(next.get_state()) != Guide.step(h.get_state()):
		_problem("it is not the same after loading")
	h = next


# ---------------------------------------------------------------------------
# What is read

func _card(step: String, state: Dictionary) -> void:
	var words: Dictionary = _words(step, state)
	var id: String = "%s %s" % [step, str(words["say"])]
	if id == _on_card:
		return
	_on_card = id
	steps.append(step)
	if not Guide.is_idle(step):
		_evening.append(step)
	_write("  [%s]  %s" % [words["task"], words["where"]])
	_write("  JOCKE   %s" % words["say"])
	var asked: Array = words["hints"]
	for at: int in asked.size():
		_write("  asked%s  %s" % [" " + str(at + 1) if asked.size() > 1 else "  ", asked[at]])
	if str(words["note"]) != "":
		_write("  NOTE    %s" % str(words["note"]).replace("\n", " / "))
	for key: String in ["say", "ask", "task", "where", "note"]:
		_look_at("%s of %s" % [key, step], str(words[key]))
	for hint: String in asked:
		_look_at("hint of " + step, hint)


func _words(step: String, state: Dictionary) -> Dictionary:
	if GuideCare.owns(step):
		return GuideCare.texts(state, step)
	var isp: Dictionary = OutWork.read_file("res://data/isp.json")
	# As on the screen: FriendLines fills in what waits somewhere else.
	var lines := FriendLines.new(state, OutWork.read_file("res://data/friend.json"), isp, OutWork.read_file("res://data/letters.json"))
	var out: Dictionary = {"note": ""}
	for key: String in ["say", "ask", "task", "where"]:
		out[key] = lines.step(step, key) if GuideSites.owns(step) else "(%s: %s)" % [step, key]
	out["hints"] = [out["ask"]]
	return out


func _look_at(what: String, text: String) -> void:
	if text == "" and what.begins_with("note"):
		return
	for wrong: String in ["{", "}", "  ", "Null", "null", " .", " ,", "of of", ".0 ", ": .", "is  "]:
		if text.contains(wrong):
			_problem("%s has \"%s\" in it: %s" % [what, wrong, text])
	if text.strip_edges() != text:
		_problem("%s has an empty end" % what)
	if text.strip_edges() == "":
		_problem("%s is empty" % what)


func _says(who: String, texts: Variant) -> void:
	for text: Variant in (texts as Array if texts is Array else [texts]):
		_write("  %s  %s" % [who.to_upper(), str(text)])
		_look_at("what %s says" % who, str(text))


## Everything there is to say to them now, or only the ones that are named.
func _talk(who: String, line: String) -> void:
	var said: Dictionary = CareTalk._find(who, line)
	var filled: Dictionary = CareTalk.values(h._sim, who)
	var words: Variant = said.get("you", null)
	if words == null:
		var part: Dictionary = Care.words()[CareTalk.ROOT[who]][line.get_base_dir()]
		words = part.get(line.get_file(), "")
	var reply: Dictionary = say(h, who, line)
	_says("you", str(words).format(filled))
	_says(who, reply.get("text", []))


func _can(who: String) -> Array:
	return (c(h)["lines"] as Dictionary).get(who, [])


func _mail(id: String) -> void:
	if not bool(plan["read"]) or (firm(h)["seen"] as Dictionary).has("mail_" + id):
		return
	var mail: Dictionary = {}
	for one: Dictionary in care_of(h).mails:
		if str(one["id"]) == id:
			mail = one
	var words: Dictionary = Care.words()["mails"][id]
	_write("  MAIL    %s: %s" % [words["from"], words["subject"]])
	for line: String in words["lines"]:
		if id == "tomas_no_copy" and line.begins_with("You were") and not bool(mail["values"]["rung"]):
			line = str(words["not_rung"])
		_write("            " + line.format(mail["values"]))
	does(h, NoteSeenCommand.new("mail_" + id))


# ---------------------------------------------------------------------------
# The days

func _day_begins(reply: Dictionary) -> void:
	_evening = []
	_write("")
	_write("=== %s ===" % firm(h)["date"]["text"])
	for event: Dictionary in reply.get("events", []):
		var card: String = CareWork.card(event)
		if card != "":
			_write("  CARD    %s%s" % [GameDate.short_text(int(event["day"])) + ".  " if int(event["day"]) != int(firm(h)["day"]) else "", card])
			_look_at("the card", card)
	_on_card = ""
	for one: Dictionary in care_of(h).mails.duplicate():
		if int(one["day"]) >= 0 and not str(one["id"]) in ["birgitta_disk", "eva_alone"]:
			_mail(str(one["id"]))


func _go_home() -> void:
	if _evening.is_empty():
		_problem("an evening with nothing in it")
	var before: Dictionary = firm(h)["rest"]
	var next: Dictionary = firm(h)["next"]
	_write("  CALENDAR  %s: %s" % [GameDate.of(int(next["day"]))["text"], next["text"]] if not next.is_empty() else "  CALENDAR  nothing")
	_write("  HOME    Go home until %s" % (before["text"] if bool(before["known"]) else "something happens  (%s)" % before["text"]))
	var day: int = int(firm(h)["day"])
	var reply: Dictionary = rest(h)
	var surprise: bool = (reply["events"] as Array).any(func(one: Dictionary) -> bool: return bool(one.get("needs_player", false)) and str(one["type"]) in ["micke_shut", "tomas_no_copy", "staff_errand"] or str(one["type"]) == "trouble")
	if int(firm(h)["day"]) != int(before["day"]) and not surprise:
		_problem("the calendar said %s, and it was %s when they came back" % [before["text"], firm(h)["date"]["text"]])
	if int(firm(h)["day"]) - day > most_days:
		_problem("%d days with nothing in them" % (int(firm(h)["day"]) - day))
	_day_begins(reply)


# ---------------------------------------------------------------------------
# What is done

func _to(place: String) -> void:
	if str(h.get_state()["place"]["at"]) == place:
		return
	_write("  DRIVE   to %s" % place)
	go(h, place)
	_on_card = ""


func _today() -> int:
	return int(firm(h)["day"])


func _act(step: String, state: Dictionary) -> void:
	if preload("res://tests/spring_player.gd").owns(step):
		for done: String in preload("res://tests/spring_player.gd").act(h, step):
			if done == preload("res://tests/spring_player.gd").HOME:
				does(h, EndDayCommand.new())
				continue
			_write("  " + done)
			if done.begins_with("REFUSED"):
				_problem(done)
		return
	if GuideAuction.owns(step) and not Guide.is_idle(step):
		for done: String in preload("res://tests/auction_player.gd").act(h, step):
			_write("  " + done)
			if done.begins_with("REFUSED"):
				_problem(done)
		return
	if GuideConsole.owns(step) and not Guide.is_idle(step):
		for done: String in preload("res://tests/console_player.gd").act(h, step):
			_write("  " + done)
			if done.begins_with("REFUSED"):
				_problem(done)
		return
	var goal: Dictionary = Guide.targets(state)
	if str(goal["kind"]) == "none" and step != "save_air":
		_problem("it points nowhere")
	if str(goal["kind"]) == "map":
		_to(str(goal["place"]))
		if str(goal["place"]) == "clinic":
			_arrive_at_clinic()
		return
	if Guide.is_idle(step) and step != "alone_parts" and step != "log_do":
		_go_home() if str(state["place"]["at"]) == "garage" else _to("garage")
		return
	match step:
		"save_air":
			_write("  DO      Save, on the wireless box")
			does(h, SaveSettingsCommand.new("k_air"))
		"care_phone":
			var words: Dictionary = Care.words()["phone_eva"]
			_says("eva", words["opening"])
			for one: Dictionary in words["say"]:
				_says("you", one["you"])
				_says("eva", does(h, AnswerPhoneCommand.new(str(one["id"]))).get("text", []))
		"xray_rule":
			if str(plan["stellan"]) == "drive":
				_ask_stellan("drive")
				_ask_stellan("drive/yes")
			elif str(goal["kind"]) == "person":
				_ask_stellan("address")
			else:
				_rule_for_stellan(str(goal["device"]))
		"xray_try":
			_ask_stellan("try")
		"xray_port":
			_ask_stellan("port")
		"xray_no_way_back":
			give_gateway(h, str(GuideCare.values(h.get_state(), step)["gateway"]) if GuideCare.variants(h.get_state(), step).is_empty() else _inside())
			_write("  DO      the X-ray computer's gateway: %s" % device(h, "k_xray")["gateway"])
		"xray_served":
			_talk("eva", "xray/you_served")
		"xray_drives":
			_talk("eva", "xray/you_drives")
		"xray_bill", "copy_bill", "alone_bill":
			var kind: String = {"xray_bill": "visit", "copy_bill": "copy", "alone_bill": "alone"}[step]
			var sent: Dictionary = does(h, InvoiceCareCommand.new(kind))
			_write("  BILL    no. %d, %d kr, paid on %s" % [sent["number"], sent["amount"], GameDate.of(int(sent["due_day"]))["text"]])
		"log_read":
			_read_log()
		"log_do":
			_do_about_log()
			_go_home()
		"log_micke_shut":
			_open_for_micke()
		"copy_mail":
			_mail("birgitta_disk")
			does(h, NoteSeenCommand.new("mail_birgitta_disk"))
		"alone_ask":
			_mail("eva_alone")
			for line: String in Care.words()["mails"]["eva_alone"]["reply"]:
				_write("            > " + line.format({"price": CareTalk.values(h._sim)["price"], "firm": CareTalk.values(h._sim)["firm"], "date": GameDate.of(OutWork.job_day(h._sim.firm))["text"]}))
			does(h, ReplyMailCommand.new("eva_alone", "yes"))
		"alone_parts":
			if str(plan["wall"]) == "r5":
				does(h, OrderItemCommand.new("r5w", "clinic"))
				_write("  BUY     a Tallnet R5 to the clinic")
			_go_home()
		_:
			_act_later(step)


func _inside() -> String:
	return GuideCare._inside_address(h.get_state(), GuideCare.followed(h.get_state(), int(c(h)["door"]["port"]))[-1])


func _arrive_at_clinic() -> void:
	var part: String = care_of(h).stage
	var birgitta: Dictionary = Care.words()["birgitta"].get(part, {})
	if birgitta.has("first") and not care_of(h).has_said("test", part):
		care_of(h).note_said("test", part)
		_says("birgitta", (birgitta["first"] as Array).map(func(one: String) -> String: return one.format(CareTalk.values(h._sim))))
		if part == "xray":
			_says("stellan", Care.words()["stellan"]["opening"])


func _ask_stellan(line: String) -> void:
	var words: Dictionary = CareTalk._find("stellan", line)
	_says("you", str(words.get("you", "Try now.")).format(CareTalk.values(h._sim, "stellan")))
	var reply: Dictionary = does(h, AskStellanCommand.new(line))
	_says("stellan", reply["text"])
	if reply.has("connect") and str(reply["tried"]) != "in" and str(reply["tried"]) != "in_first_time":
		_write("  WHY     %s" % reply["connect"]["plain"])


func _rule_for_stellan(router: String) -> void:
	var state: Dictionary = h.get_state()
	var way: Array[String] = GuideCare.way_in(state)
	var at: int = way.find(router)
	var to: String = GuideCare.xray_ip(state) if at == way.size() - 1 else str(state["devices"][way[at + 1]]["wan"]["ip"])
	for one: Dictionary in (device(h, router)["rules"] as Array).duplicate():
		if int(one["port"]) == int(c(h)["door"]["port"]):
			does(h, RemoveRuleCommand.new(router, int(one["id"])))
	_write("  DO      on %s: allow TCP 5900 to %s" % [router, to])
	does(h, AddRuleCommand.new(router, rule(5900, to, {"from": "192.0.2.150"} if not bool(plan["careless"]) else {})))


func _read_log() -> void:
	var find: Array = c(h)["log"]["to_find"]
	for id: String in find:
		if (c(h)["log"]["found"] as Array).has(id):
			continue
		var line: String = id
		for one: Dictionary in c(h)["log"]["lines"]:
			if str(one["who"]) == id:
				line = str(one["id"])
		_write("  RING    round one that is \"%s\"" % id)
		if not does_or(h, MarkLogCommand.new(line), func() -> void: care_of(h).log["marks"] = ["1", "2", "3", "4"]):
			care_of(h).done["log"] = _today()
		return


func _micke_rules() -> Array:
	return (device(h, "router5")["rules"] as Array).filter(func(one: Dictionary) -> bool: return int(one["port"]) == 22 and int(one["outside"]) == 1)


func _do_about_log() -> void:
	if str(plan["micke"]) == "leave" or _micke_rules().is_empty():
		return
	for line: String in ["up", "tries", "password", "change", "from", "work_address"]:
		if _can("micke").has(line):
			_talk("micke", line)
	if str(plan["micke"]) == "ring":
		return
	var to: String = str(_micke_rules()[0]["to_ip"])
	does(h, RemoveRuleCommand.new("router5", int(_micke_rules()[0]["id"])))
	for source: String in ["192.0.2.44"] if str(plan["micke"]) == "home" else ["192.0.2.44", "192.0.2.46"]:
		does(h, AddRuleCommand.new("router5", rule(22, to, {"from": source})))
		_write("  DO      on router5: allow TCP 22 from %s to %s" % [source, to])


func _open_for_micke() -> void:
	does(h, AddRuleCommand.new("router5", rule(22, str(_micke_rules()[0]["to_ip"]), {"from": "192.0.2.46"})))
	_write("  DO      on router5: allow TCP 22 from 192.0.2.46 as well")


func _act_later(step: String) -> void:
	var agreed: String = str(c(h)["agreed"])
	var made: Dictionary = GuideCare.made_copy(h.get_state())
	match step:
		"copy_look":
			for line: String in ["copy/disk", "copy/drawer"]:
				_talk("birgitta", line)
			does_or(h, TryCopyBackCommand.new(0), func() -> void: care_of(h).old_page = _today())
		"copy_old":
			for line: String in ["copy/you_page", "copy/viktor", "copy/account", "copy/stopped"]:
				if _can("birgitta").has(line):
					_talk("birgitta", line)
		"copy_make", "copy_tell":
			if agreed == "" or step == "copy_tell":
				if _can("eva").has("copy/change/yes"):
					_talk("eva", "copy/change/yes")
				var kind: String = str(made["kind"]) if step == "copy_tell" else str(plan["copy"])
				if _can("eva").has("copy/" + kind):
					_talk("eva", "copy/" + kind)
				_talk("eva", str(_can("eva")[0]))
				return
			var facts: Dictionary = Care.value("copies")[agreed]
			var to: String = str(Guide.machine_of(h.get_state(), "clinic").get("id", "")) if str(facts["to"]) == "machine" else str(facts["to"])
			_write("  DO      Copies: from the reception to %s, %d night%s" % [to, facts["keeps"], "" if int(facts["keeps"]) == 1 else "s"])
			does_or(h, SetCopyCommand.new("k_rec", to, int(facts["keeps"])), func() -> void:
				var one: Dictionary = Care.blank_copy()
				one.merge({"id": care_of(h).next_copy, "kind": agreed, "from": "k_rec", "to": to, "at": facts["at"], "keeps": int(facts["keeps"]), "since": _today()}, true)
				care_of(h).copies.append(one)
				care_of(h).next_copy += 1)
		"copy_parts":
			_write("  BUY     %s to the clinic" % Care.value("copies")[agreed]["item"])
			does(h, OrderItemCommand.new(str(Care.value("copies")[agreed]["item"]), "clinic"))
		"copy_machine":
			_make_machine(int(Care.value("copies")[agreed]["disk"]))
		"copy_door":
			var values: Dictionary = GuideCare.values(h.get_state(), step)
			_write("  DO      on router5: allow TCP %s from %s to %s, port 22" % [values["port"], values["clinic_ip"], values["machine"]])
			does(h, AddRuleCommand.new("router5", rule(int(values["port"]), str(values["machine"]), {"from": values["clinic_ip"], "to_port": 22})))
		"copy_on":
			_talk("birgitta", "copy/evenings")
			_talk("birgitta", "copy/evenings/night" if _can("birgitta").has("copy/evenings/night") else "copy/evenings/day")
		"copy_bag":
			_talk("birgitta", "copy/bag")
		"copy_first":
			_write("  DO      Copy now")
			does_or(h, CopyNowCommand.new(int(made["id"])), func() -> void: care_of(h).copies[-1]["nights"] = [_today()])
		"copy_back":
			_write("  DO      put one page back")
			does_or(h, TryCopyBackCommand.new(int(made["id"])), func() -> void: care_of(h).copies[-1]["tried_back"] = _today())
		"copy_label":
			does(h, PutLabelCommand.new("Karlssons Data", OURS))
			if _can("birgitta").has("copy/done_you"):
				_talk("birgitta", "copy/done_you")
		"alone_make", "alone_too_much", "alone_too_little", "alone_street", "alone_left":
			_shut_in(step)
		"alone_show":
			_talk("birgitta", "alone/you_finished")
		_:
			_act_papers(step)


func _make_machine(disk: int) -> void:
	var used: Array = (device(h, "server")["machines"] as Array).map(func(one: Dictionary) -> String: return str(one["ip"]))
	var like: Dictionary = (device(h, "server")["machines"] as Array)[-1]
	var base: String = str(like["ip"]).get_basename()
	var last: int = 10
	while used.has("%s.%d" % [base, last]):
		last += 1
	_write("  DO      a new machine for the clinic, %d GB, %s.%d" % [disk, base, last])
	var made: Dictionary = does(h, CreateMachineCommand.new("clinic", 256, disk, "barkbat", "%s.%d" % [base, last], str(like["mask"]), str(like["gateway"]), "clinic", int(like.get("vlan", 0))))
	if made.has("machine_id") and not bool(Guide.machine_of(h.get_state(), "clinic").get("on", true)):
		does(h, SetMachinePowerCommand.new(str(made["machine_id"]), true))


func _shut_in(step: String) -> void:
	match step:
		"alone_make":
			for order: Dictionary in firm(h)["orders"]:
				if str(order.get("site", "")) == "clinic" and str(order["state"]) == "arrived":
					does(h, PlaceDeviceCommand.new(int(order["id"])))
			var socket: String = h._sim.peer_of("k_xray/eth0")
			unplug(h, "k_xray/eth0")
			cable(h, socket, "k_r5/wan")
			cable(h, "k_r5/lan1", "k_xray/eth0")
			does(h, SetRouterLanCommand.new("k_r5", "192.168.77.1", "255.255.255.0"))
			does(h, SetInternetCommand.new("k_r5", "fixed", "192.168.1.21", "255.255.255.0", str(device(h, "k_treat")["gateway"])))
			does(h, SetPcAddressCommand.new("k_xray", "192.168.77.20", "255.255.255.0", "192.168.77.1"))
			var more: Dictionary = {"to_port": 0} if not bool(plan["careless"]) else {"port": 0, "proto": "any"}
			does(h, AddRuleCommand.new("k_r5", rule(104, "192.168.77.20", more)))
			_write("  DO      an R5 in front of the X-ray computer, with one opening")
		"alone_too_much":
			does(h, SetPictureAddressCommand.new(str(GuideCare.values(h.get_state(), step)["new_ip"])))
			_write("  DO      the picture program asks %s" % c(h)["pictures"])
		"alone_too_little":
			for one: Dictionary in (device(h, "k_r5")["rules"] as Array).duplicate():
				does(h, RemoveRuleCommand.new("k_r5", int(one["id"])))
			does(h, AddRuleCommand.new("k_r5", rule(104, "192.168.77.20")))
			_write("  DO      only TCP 104 on the R5")
		"alone_street":
			for id: String in GuideCare.way_in(h.get_state()):
				for one: Dictionary in (device(h, id)["rules"] as Array).duplicate():
					if int(one["port"]) == 5900:
						does(h, RemoveRuleCommand.new(id, int(one["id"])))
						_write("  DO      away with the rule for TCP 5900 on %s" % id)


func _act_papers(step: String) -> void:
	match step:
		"papers", "papers_left":
			# The player chooses, and the first of their own order that is left is where they go.
			for id: String in plan["papers"]:
				if GuideCare.open_papers(h.get_state()).has(id):
					if step == "papers_left" and not _hooks_read:
						_hooks_read = true
						for one: Dictionary in firm(h)["errands"]["papers"]:
							if str(one["id"]).begins_with("care_"):
								_write("  HOOK    %s: %s  IF IT WAITS: %s" % [one["who"], one["text"], one["if_it_waits"]])
					if id == "care_tomas":
						_ring_tomas()
					else:
						_to("school" if id == "care_school" else "mill")
					return
		"paper_tomas":
			if not GuideCare._has_rung_tomas(h.get_state()):
				_ring_tomas()
				return
			for one: Dictionary in (device(h, "router5")["rules"] as Array).duplicate():
				if int(one["port"]) == int(CareTalk.values(h._sim)["old_port"]) and str(one["to_ip"]) == str(Guide.machine_of(h.get_state(), "tomas")["ip"]):
					does(h, RemoveRuleCommand.new("router5", int(one["id"])))
					_write("  DO      away with rule for TCP %d" % one["port"])
		"paper_school":
			if let_one_ask(h):
				_write("  DO      one of the computers in the front row asks again")
				return
			var was: Dictionary = c(h)["school"]
			if not bool(firm(h)["school"]["mended"]):
				if str(was["how"]) == "range":
					does(h, SetDhcpCommand.new(str(was["router"]), true, str(was["before_first"]), str(was["before_last"])))
				_write("  DO      the box hands out %s to %s again" % [was["before_first"], was["before_last"]])
			else:
				does(h, SetPasswordCommand.new("s_box"))
				_write("  DO      a password of its own on the box")
				if _can("agneta").has("prison/you_done"):
					_talk("agneta", "prison/you_done")
		"paper_mill":
			for line: String in ["yellow/since", "yellow/says", "yellow/planks"]:
				if _can("rolf").has(line):
					_talk("rolf", line)
			if int(device(h, "m_saw")["patch"]) == 0:
				_write("  DO      Install")
				does_or(h, InstallUpdateCommand.new("m_saw"), func() -> void:
					h._sim.dev("m_saw").patch = 1
					h._sim.dev("m_saw").restart = true)
			else:
				_write("  DO      Restart")
				does_or(h, RestartPcCommand.new("m_saw"), func() -> void: h._sim.dev("m_saw").restart = false)
				if _can("rolf").has("yellow/you_done"):
					_talk("rolf", "yellow/you_done")
		_:
			_problem("nobody knows how to do %s" % step)

var _hooks_read: bool = false


func _ring_tomas() -> void:
	for line: String in ["new", "old", "take", "gone"]:
		if _can("tomas").has(line):
			_talk("tomas", line)


## Somebody else who begins on evening `from` and chooses what `changes` says. Everything they stumble on is a fault of this test.
func _story(from: int, changes: Dictionary, until: int = 5) -> RefCounted:
	var story: RefCounted = (load("res://tests/story_care.gd") as GDScript).new()
	(story.plan as Dictionary).merge(changes, true)
	story.plan["until"] = until
	var begins: GameHost = at(from)
	if bool(changes.get("visit", false)):
		begins._sim.firm.clinic.contract = "visit"
	story.follow(begins)
	for problem: String in story.problems + story.failures:
		check(false, "%s: %s" % [str(changes), problem])
	return story
