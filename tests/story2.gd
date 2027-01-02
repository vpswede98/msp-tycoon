extends "res://tests/story.gd"
## Somebody who follows the guide through chapter 2, stage (a): from the first call of the dentist to the
## 25th. `route` says what they choose, and _ways what they do with the cables. Everything goes through
## commands, and everything that is shown comes from the same functions as in the game.
## tests/story_transcript.gd prints it and tests/test_story2.gd judges it.

const ISP_GATE := "203.0.113.1"
const CLINIC_IP := "203.0.113.71"
const MASK := "255.255.255.0"

## What the player chooses. "mend" is A to D and "apart" P to S.
var route: Dictionary = {"mend": "A", "apart": "P", "contract": "month", "brings": [], "warned": true, "saves": true, "rents": "at_once", "plan": "foretag",
		"from": "us", "eva": "son", "zeb": "tell", "reply": "garage", "desk": "window", "sign": "Networks and servers", "hears_zeb": true, "reloads": false, "goes_ahead": false, "phones": true, "socket": "no", "zeb_deal": "both"}
var _todo: Array[Callable] = []
var _begun: String = ""


## Go on from a game where chapter 1 is over, until the stage is.
func play_on(garage: GameHost) -> void:
	h = garage
	if refusal(route) != "":
		_problem(refusal(route))
		return
	OutWork.forced = 1
	Zeb.autumn_forced = 0
	_begin({})
	# It starts on the last idle evening of chapter 1.
	problems.clear()
	evenings.clear()
	while evenings.size() < 60:
		var step: String = _settle()
		_say_remarks()
		if is_over():
			_write("\n=== THE STAGE IS OVER. %d evenings, %d of them began idle. %d kr, owed to Jocke %d kr." % [evenings.size(), idle_evenings().size(), firm(h)["money"], firm(h)["loan"]])
			break
		if bool(route["reloads"]):
			_reload()
		if str(route["rents"]) == "later" and step == "rent_later" and (firm(h)["office"]["pages"] as Array).has("no_office"):
			_go("office")
			_talk("gittan")
			_say("gittan", "yes")
			_go("garage")
			continue
		if _is_free(step) or step == "box_here":
			if GuideSites.is_away(h.get_state()):
				_go("garage")
				continue
			if not _go_home():
				break
			continue
		if save_to != "":
			SaveFile.write(h.to_save(), save_to.path_join("%03d_%s.json" % [int(firm(h)["day"]), step]))
		var tries_left: int = TRIES_AT_A_STEP
		var before: Dictionary = h.to_save()
		var evening: int = evenings.size()
		if evenings.is_empty():
			evenings.append({"day": int(firm(h)["day"]), "days": 0, "step": step, "idle": false})  # a save from the middle of an evening
		if not evenings[-1].has("acts"):
			evenings[-1]["acts"] = []
		(evenings[-1]["acts"] as Array).append(step)
		_act(step)
		while evenings.size() == evening and _step() == step and h.to_save() != before and tries_left > 0:
			before = h.to_save()
			tries_left -= 1
			_show(step)
			_act(step)
		if evenings.size() == evening and _step() == step:
			_problem("stuck at " + step)
			break
	if evenings.size() >= 60:
		_problem("the stage does not end")
	OutWork.forced = -1
	Zeb.autumn_forced = -1


## Which boxes a way of keeping the waiting room apart needs. {} for a way without a box.
const NEEDS: Dictionary = {"Q": ["r5_attic"], "R": ["r8"], "S": ["r8", "s24v"]}


## What is wrong with this route, or "". What the offer brings has to be enough for what is built.
static func refusal(wanted: Dictionary) -> String:
	if not str(wanted["mend"]) in ["A", "B", "C", "D", "P"]:
		return "mend=%s is not a way. Take A, B, C, D or P." % wanted["mend"]
	if not str(wanted["apart"]) in ["P", "Q", "R", "S"]:
		return "apart=%s is not a way. Take P, Q, R or S." % wanted["apart"]
	var needs: Array = NEEDS.get(str(wanted["apart"]), [])
	if not needs.all(func(item: String) -> bool: return (wanted["brings"] as Array).has(item)):
		return "apart=%s cannot be built with brings=%s. It needs %s." % [wanted["apart"], ",".join(PackedStringArray(wanted["brings"] as Array)), ",".join(PackedStringArray(needs))]
	if not (OutWork.value(OutWork.CLINIC, "brings") as Array).has(wanted["brings"]):
		return "brings=%s cannot be offered. Take one of %s." % [",".join(PackedStringArray(wanted["brings"] as Array)), JSON.stringify(OutWork.value(OutWork.CLINIC, "brings"))]
	return ""


func is_over() -> bool:
	var office: Dictionary = firm(h)["office"]
	if (office["pages"] as Array).is_empty() or str(office["page"]) != "" or not Guide.is_idle(_step()):
		return false
	return bool(office["micke"]) and _step() == "stage_end" or str(route["rents"]) == "never" and _step() != "zeb_wait"


## Go on from the save, which has to be exactly the same game.
func _reload() -> void:
	var again := GameHost.new(7)
	check(again.load_save(JSON.parse_string(JSON.stringify(h.to_save())) as Dictionary), "the save loads at " + _step())
	var now: Dictionary = h.get_state()
	var then: Dictionary = again.get_state()
	for part: String in ["clinic", "office", "orders", "lines", "book", "months"]:
		equal(JSON.stringify(then["firm"][part]), JSON.stringify(now["firm"][part]), "%s after loading at %s" % [part, _step()])
	equal([Guide.step(then), then["place"], JSON.stringify(then["devices"])], [_step(), now["place"], JSON.stringify(now["devices"])], "the rest after loading")
	h = again


## The night with the phone is over, and the next day is another day.
func _home_from_bed() -> void:
	_go_home()


func _go_home() -> bool:
	var last: int = int(firm(h)["day"])
	var said: Dictionary = firm(h)["rest"]
	_write("  BUTTON  Go home until %s" % (said["text"] if bool(said["known"]) else "something happens  (%s)" % said["text"]))
	var reply: Dictionary = does(h, EndDayCommand.new())
	if int(firm(h)["day"]) != int(said["day"]) and not _is_surprise(reply) and not types(reply).any(func(type: String) -> bool: return type in ["meter", "office_ip_changed"]):
		_problem("the calendar said day %d and it was day %d" % [said["day"], firm(h)["day"]])
	if int(firm(h)["day"]) == last:
		return false
	reply["days"] = int(firm(h)["day"]) - last
	_begin(reply)
	return true


## Zeb writes on a day nobody can know.
func _is_surprise(reply: Dictionary) -> bool:
	return super(reply) or types(reply).has("zeb_mail")


func _say_remarks() -> void:
	for id: String in SiteLines.remarks(h.get_state()):
		_write("  JOCKE, in passing  " + SiteLines.remark(h.get_state(), _isp, id))
		_seen("remark_" + id)


func _go(place: String) -> void:
	_write("  DRIVE  %s" % str((OutWork.read_file(OutWork.CARDS_PATH)["drive"] as Dictionary)[place]))
	does(h, GoCommand.new(place))


## Everything somebody has to say, until they begin to say the same again.
func _talk(who: String) -> void:
	if not SiteTalk.present(h.get_state()).has(who):
		return
	for turn: int in 6:
		var topic: String = SiteTalk.topic(h.get_state(), who)
		if topic == "" or (turn > 0 and (topic.ends_with("nothing_yet") or topic.ends_with("_again") or SiteTalk.has_heard(h.get_state(), who + "/" + topic))):
			return
		_hear(who, str(does(h, TalkCommand.new(who))["topic"]))


func _hear(who: String, topic: String) -> void:
	var said: Array[String] = PlaceTalk.lines(h.get_state(), who, topic)
	if said.is_empty() and topic != "":
		_problem("%s has no words for %s" % [who, topic])
	for line: String in said:
		_write("  %s  %s" % [who.to_upper(), line])


## Say something that can be said now. Every other choice there is, is tried on a copy.
func _say(who: String, id: String) -> Dictionary:
	var chosen: Dictionary = {}
	var state: Dictionary = h.get_state()
	for choice: Dictionary in PlaceTalk.choices(state, who):
		if str(choice["id"]) == id:
			chosen = choice
	if chosen.is_empty():
		_problem("%s cannot be told \"%s\": %s" % [who, id, str(PlaceTalk.choices(state, who).map(func(choice: Dictionary) -> String: return str(choice["id"])))])
		return {}
	_write("  YOU  " + str(chosen["text"]))
	var reply: Dictionary = h.submit(NetCommand.from_dict(chosen["command"]))
	if not bool(reply["ok"]):
		_write("  %s  %s" % [who.to_upper(), reply["text"]])
	elif reply.has("topic"):
		_hear(who, str(reply["topic"]))
	elif reply.has("said"):
		for line: String in reply["said"]:
			_write("  ZEB  " + line)
	return reply


## A command in somebody's network, and what is said about it.
func _do(command: NetCommand) -> void:
	_write("  DOES  " + JSON.stringify(command.to_dict()).replace("{", "").replace("}", "").replace("\"", ""))
	var reply: Dictionary = does(h, command)
	var said: String = PlaceTalk.cut_line(h.get_state(), reply)
	if said != "":
		_write("  BIRGITTA  " + said)
	_say_remarks()


func _look(device_id: String) -> void:
	_write("  LOOKS AT  %s: %s" % [device(h, device_id)["name"], does(h, LookCommand.new(device_id))["ip"]])


func _try_button(mail_id: String, action: String, its_own: Dictionary = {}) -> void:
	if action == "zeb_answer":
		# It opens the answers. Each of them can be given.
		for offer: Dictionary in firm(h)["zeb"]["offers"]:
			var asked := GameHost.new(1)
			asked.load_save(h.to_save())
			if not bool(asked.submit(SettleZebCommand.new(str(offer["id"])))["ok"]):
				_problem("Zeb cannot be answered %s" % offer["id"])
		return
	if not action.begins_with("reply:"):
		super(mail_id, action, its_own)
		return
	var copy := GameHost.new(1)
	copy.load_save(h.to_save())
	var reply: Dictionary = copy.submit(ReplyMailCommand.new(mail_id, action.trim_prefix("reply:")) if its_own.is_empty() else NetCommand.from_dict(its_own))
	if not bool(reply["ok"]) and str(h.get_state()["place"]["at"]) != "clinic":
		_problem("the button %s under %s is refused: %s" % [action, mail_id, reply["text"]])


func _pull(port_id: String) -> void:
	_do(DisconnectCableCommand.new(cable_in(h, port_id), port_id))


func _plug(a: String, b: String) -> void:
	_do(ConnectCableCommand.new(a, b))


## One thing at a time, so that the advice in between is seen as well.
func _work(name: String) -> void:
	if _begun != name:
		_begun = name
		_todo = way(name)
	var before: Dictionary = h.to_save()
	while not _todo.is_empty() and h.to_save() == before:
		(_todo.pop_front() as Callable).call()


## What is done for each of the ways, as a list. It begins from A.
func way(name: String) -> Array[Callable]:
	var air_on: Callable = func() -> void: _do(SetDhcpCommand.new("k_air", true, "192.168.0.100", "192.168.0.150"))
	var air_auto: Callable = func() -> void: _do(SetInternetCommand.new("k_air", "auto"))
	var router_auto: Callable = func() -> void: _do(SetInternetCommand.new("k_router", "auto"))
	match name:
		"A":
			return [func() -> void: _do(SetDhcpCommand.new("k_air", false))]
		"B":
			return [air_auto, _pull.bind("k_air/lan1")]
		"C":
			return [_pull.bind("k_desk/5")]
		"D":
			return [_seen.bind("typing_k_rec"), func() -> void: _do(SetPcAddressCommand.new("k_rec", "192.168.1.30", MASK, "192.168.1.1", "198.51.100.53")),
					func() -> void: _do(SetCardMachineCommand.new(false, "192.168.1.31", MASK, "192.168.1.1"))]
		"P":
			return [_pull.bind("k_fibre/lan"), _pull.bind("k_panel/c4"), _plug.bind("k_fibre/lan", "k_panel/c4"), _loose.bind("k_air"), _plug.bind("k_panel/r4", "k_air/wan"),
					func() -> void: _do(SetInternetCommand.new("k_air", "fixed", CLINIC_IP, MASK, ISP_GATE)), air_on,
					_plug.bind("k_air/lan2", "k_panel/r5"), _plug.bind("k_panel/c5", "k_router/wan"), router_auto]
		"Q":
			return [func() -> void: _do(SetRouterLanCommand.new("k_r5", GuideSites.free_network(h.get_state()), MASK)),
					func() -> void: _do(SetDhcpCommand.new("k_r5", true, "192.168.5.100", "192.168.5.150")),
					_pull.bind("k_fibre/lan"), _plug.bind("k_fibre/lan", "k_r5/wan"), func() -> void: _do(SetInternetCommand.new("k_r5", "auto")),
					_plug.bind("k_r5/lan1", "k_router/wan"), router_auto, _pull.bind("k_panel/c4"), _plug.bind("k_r5/lan2", "k_panel/c4"), _loose.bind("k_air"),
					_plug.bind("k_panel/r4", "k_air/wan"), air_auto, air_on]
		"R":
			return [func() -> void: _do(SetRouterNetCommand.new("k_router", 0, _waiting_room("lan2", 0))), _pull.bind("k_panel/c4"), _plug.bind("k_router/lan2", "k_panel/c4"),
					_loose.bind("k_air"), _plug.bind("k_panel/r4", "k_air/wan"), air_auto, air_on, _no_reach.bind(1, 2), _no_reach.bind(2, 1)]
		"S":
			return [func() -> void: _do(SetVlanCommand.new("k_switch", 30, "Waiting room")),
					func() -> void: _do(SetPortVlanCommand.new("k_switch", "20", "access", 30)),
					func() -> void: _do(SetPortVlanCommand.new("k_switch", "21", "access", 30)),
					_plug.bind("k_router/lan2", "k_switch/21"), func() -> void: _do(SetRouterNetCommand.new("k_router", 0, _waiting_room("lan2", 0))),
					_pull.bind("k_panel/c4"), _plug.bind("k_switch/20", "k_panel/c4"), _loose.bind("k_air"), _plug.bind("k_panel/r4", "k_air/wan"), air_auto, air_on,
					_no_reach.bind(2, 1), _no_reach.bind(1, 2)]
	return []


func _waiting_room(port: String, tag: int) -> Dictionary:
	var wanted: Dictionary = net_of("192.168.5.1", port, tag, "Waiting room")
	wanted["dhcp"] = {"on": true, "first": "192.168.5.100", "last": "192.168.5.150"}
	return wanted


func _no_reach(from: int, to: int) -> void:
	_do(SetReachCommand.new("k_router", from, to, false))


## Every cable out of the box.
func _loose(device_id: String) -> void:
	var ports: Dictionary = device(h, device_id)["ports"]
	for port: String in ports:
		if port != "air" and bool(ports[port]["link"]):
			_pull(device_id + "/" + port)


func _send_invoice(kind: String) -> void:
	var paper: Dictionary = SiteMail.invoice(h.get_state(), kind)
	for line: Dictionary in paper["lines"]:
		_write("  INVOICE  %s: %s" % [line["text"], PaperTheme.kr(int(line["amount"]))])
	_write("  INVOICE  in all " + PaperTheme.kr(int(paper["sum"])))
	does(h, InvoiceClinicCommand.new(kind))
	_write("  INVOICE  " + str(SiteMail.invoice(h.get_state(), kind)["posted"]))


func _read_notebook() -> void:
	for day: Dictionary in SiteMail.notebook(h.get_state()):
		_write("  NOTEBOOK  " + str(day["date"]))
		for line: Dictionary in day["lines"]:
			_write("  NOTEBOOK    %s %s" % [line["time"], line["text"]])


func _paper(id: String) -> void:
	var paper: Dictionary = SiteMail.letter(h.get_state(), _isp, id)
	for line: String in [str(paper["heading"]), str(paper["to"]), str(paper["date"])] + (paper["lines"] as Array) + (paper["own"] as Array):
		if line != "":
			_write("  PAPER  " + line)


func _read_all_mail() -> void:
	for mail: Dictionary in FirmMail.inbox(h.get_state(), _papers, _letters, _tries, "OK"):
		if bool(mail["unread"]):
			_seen("mail_" + str(mail["id"]))


func _on_the_doorstep() -> void:
	if not (firm(h)["seen"] as Dictionary).has("read_isp_office") and (firm(h)["clinic"]["letters"] as Array).any(func(letter: Dictionary) -> bool: return str(letter["id"]) == "isp_office"):
		_paper("isp_office")
		_seen("read_isp_office")


func _act(step: String) -> void:
	if SpringPlayer.owns(step):
		for done: String in SpringPlayer.act(h, step):
			if done == SpringPlayer.HOME:
				_home_from_bed()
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
	if step == "micke_more":
		var forum: String = machine_id(h, "micke")
		var machine_now: Dictionary = (device(h, "server")["machines"] as Array).filter(func(made: Dictionary) -> bool: return str(made["id"]) == forum)[0]
		does(h, SetMachinePowerCommand.new(forum, false))
		does(h, SetMachineCommand.new(forum, int(person(h, "micke")["memory"]), int(machine_now["disk"]), str(machine_now["ip"]), str(machine_now["mask"]), str(machine_now["gateway"])))
		does(h, SetMachinePowerCommand.new(forum, true))
		_ask_to_try("micke")
		return
	if step == "tomas_moved":
		for no: int in (device(h, "router5")["rules"] as Array).size():
			var found: Dictionary = (device(h, "router5")["rules"][no] as Dictionary).duplicate(true)
			if str(found["to_ip"]) == str(HOME["tomas"]):
				found["from"] = str(person(h, "tomas")["only_from"])
				does(h, ChangeRuleCommand.new("router5", int(found["id"]), found))
		_ask_to_try("tomas")
		return
	if step.begins_with("zeb_") and GuideZeb.step(h.get_state()) == step:
		_with_zeb(step)
		return
	if not GuideSites.owns(step):
		super(step)
		return
	var goal: Dictionary = GuideSites.targets(h.get_state(), step)
	if str(goal["kind"]) == "map":
		if step in ["go_office", "meter", "sign"]:
			_read_all_mail()
		_go(str(goal["place"]))
		return
	if str(goal["kind"]) == "cable":
		_do(ConnectCableCommand.new(goal["from"][0], goal["to"][0]))
		return
	if step.begins_with("keep_apart"):
		if not bool(firm(h)["clinic"]["touched"]):
			_talk("birgitta")
			_talk("zeb")
			_say("zeb", "try")
		_ask_first()
		_work(str(route["apart"]))
		return
	match step:
		"phone_eva":
			does(h, AnswerPhoneCommand.new())
			for line: String in PlaceTalk.opening(h.get_state()):
				_write("  EVA, on the phone  " + line)
			for id: String in SiteTalk.phone_lines(h.get_state()):
				var choice: Dictionary = PlaceTalk.choices(h.get_state(), "phone").filter(func(one: Dictionary) -> bool: return str(one["id"]) == id)[0]
				_write("  YOU  " + str(choice["text"]))
				does(h, NetCommand.from_dict(choice["command"]))
				_write("  EVA, on the phone  " + PlaceTalk.lines(h.get_state(), "phone", "say/" + id)[0])
		"ask_birgitta":
			if bool(route["hears_zeb"]):
				_talk("zeb")
			_talk("birgitta")
			_read_notebook()
		"look_rec":
			_look("k_rec")
			_say_remarks()
			_talk("birgitta")
			_talk("eva")
		"look_treat", "look_treat_shut":
			_talk("eva")
			_look("k_treat")
			_talk("birgitta")
		"find_air":
			_look("k_air")
			_talk("birgitta")
			_talk("eva")
		"mend", "mend_left":
			_ask_first()
			_work(str(route["mend"]))
		"show_mended":
			_say("birgitta", "mended")
			_say_remarks()
			_talk("eva")
			_say("eva", str(route["eva"]))
			_talk("eva")
			if bool(route["hears_zeb"]):
				_talk("zeb")
			if SiteTalk.says(h.get_state(), "zeb").has(str(route["zeb"])):
				_say("zeb", str(route["zeb"]))
			_talk("birgitta")
		"visit_invoice", "visit_invoice_cut":
			_read_all_mail()
			_send_invoice("visit")
		"job_invoice", "job_invoice_cut":
			_read_all_mail()
			_send_invoice("job")
		"offer_ask_first":
			does(h, ReplyMailCommand.new("eva_quiet", "tell"))
		"offer":
			_read_all_mail()
			does(h, SendOfferCommand.new(str(route["contract"]), route["brings"]))
		"boxes", "boxes_r5":
			_talk("birgitta")
			_ask_first()
			for order: Dictionary in GuideSites._orders(h.get_state(), "clinic", "arrived"):
				_do(PlaceDeviceCommand.new(int(order["id"])) if str(order["item"]) == "r5_attic" else SwapDeviceCommand.new(int(order["id"])))
		"show_apart":
			_talk("zeb")
			_say("zeb", "try")
			_say("birgitta", "finished")
			_say_remarks()
			_talk("eva")
			_talk("birgitta")
			_talk("zeb")
		"clinic_back":
			_say("birgitta", "mended" if str(firm(h)["clinic"]["meter"]) == "off" else "back")
			_talk("eva")
		"save_air":
			if bool(route["saves"]):
				_do(SaveSettingsCommand.new("k_air"))
			else:
				_go("garage")
		"meter_there":
			_talk("birgitta")
			_talk("eva")
			_talk("zeb")
			_ask_first()
			var again: String = "meter_" + str(route["apart"])
			if _begun != again:
				_begun = again
				_todo = after_meter(str(route["apart"]))
			(_todo.pop_front() as Callable).call()
		"address_eva":
			_read_all_mail()
			does(h, ReplyMailCommand.new("eva_paid", str(route["reply"])))
		"ask_again_eva":
			_read_all_mail()
			does(h, ReplyMailCommand.new("eva_ask_again", "month"))
		"answer_birgitta":
			_read_all_mail()
			does(h, ReplyMailCommand.new("birgitta_socket", str(route["socket"])))
		"answer_gittan":
			_read_all_mail()
			does(h, ReplyMailCommand.new("gittan_keep", "keep" if str(route["rents"]) == "later" else "not_now"))
		"read_contract":
			var letter: String = GuideSites.unread_letter(h.get_state())
			_paper(letter)
			_seen("read_" + letter)
		"office_server", "office_server_stopped", "office_server_moved":
			_the_rule(step)
		"rent":
			_talk("gittan")
			for id: String in ["mirrors", "hood", "internet"]:
				_say("gittan", id)
			_paper("gittan_terms")
			_seen("paper_gittan")
			_say("gittan", "yes" if str(route["rents"]) == "at_once" else "count")
			_talk("gittan")
		"office_line":
			does(h, OrderFibreCommand.new(str(route["plan"]), "office"))
			_write("  BUY  the plan %s for the premises" % route["plan"])
		"desk":
			_on_the_doorstep()
			does(h, SetDeskCommand.new(str(route["desk"])))
			_say_remarks()
			_talk("jocke")
		"office_wire_order":
			does(h, OrderItemCommand.new("r5", "office"))
			_write("  BUY  a Tallnet R5 for the premises")
		"office_wire_r5", "office_wire_new":
			_on_the_doorstep()
			_do(PlaceDeviceCommand.new(int(GuideSites._orders(h.get_state(), "office", "arrived")[0]["id"])))
		"office_online", "office_online_fixed":
			_office_online()
		"office_online_try":
			_do(PingCommand.new("o_pc", "stadsnat.example"))
			_write("  OFFICE PC  ping stadsnat.example")
			_talk("jocke")
		"office_server_here":
			_do(AddRuleCommand.new("router5", _server_rule()))
		"office_server_there":
			var seen: Dictionary = connects(h, "o_pc", str(firm(h)["office"]["wan"]), 443)
			_write("  SERVER WINDOW  " + str(seen["title"]))
		"sign_there":
			_read_all_mail()
			does(h, SetSignCommand.new(str(route["sign"])))
			_write("  WINDOW  " + str(route["sign"]))
		"stage_month", "stage_month_red", "stage_month_no_office", "stage_month_no_office_red", "stage_month_rent", "stage_month_soon":
			var month: Dictionary = (firm(h)["months"] as Array)[-1]
			for line: Dictionary in month["lines"]:
				_write("  CASH BOOK  %s   %d" % [line["text"], line["amount"]])
			_write("  CASH BOOK  in %d, out %d, left %d" % [month["in"], month["out"], int(month["in"]) - int(month["out"])])
			does(h, ReadPageCommand.new())
		"window_there":
			_talk("gittan")
		"micke_here":
			_talk("micke")
			_talk("gittan")
		"barbro_here", "barbro_here_again", "barbro_here_last", "barbro_here_again_last":
			_talk("barbro")
			_say("barbro", "yes")
		"barbro_cable":
			for port: String in ["lan2", "lan3", "lan4", "lan1"]:
				if cable_in(h, "o_router/" + port) == -1:
					_do(ConnectCableCommand.new("b_pc/eth0", "o_router/" + port))
					break
		"barbro_address", "barbro_no_address", "barbro_numbers":
			_do(SetPcAutoCommand.new("b_pc"))
		"barbro_done", "barbro_home":
			_talk("barbro")
			_say("barbro", "done")
		_:
			_problem("the player does not know what to do at " + step)


func _server_rule() -> Dictionary:
	return rule(443, str(device(h, "server")["ports"]["eth0"]["ip"]), {"from": str(firm(h)["office"]["ip"]) if str(route["from"]) == "us" else "any"})


## At the desk in the premises it is tried first. Then Jocke is told on the phone what to type in, or the player
## drives and does it.
func _the_rule(step: String) -> void:
	if step == "office_server" and str(firm(h)["office"]["tried"]) == "":
		var stopped: Dictionary = h.submit(ConnectCommand.new("o_pc", str(firm(h)["office"]["wan"]), 443))
		_write("  SERVER WINDOW  " + str(stopped.get("title", stopped.get("text", ""))))
		return
	var id: int = -1
	if step == "office_server_moved":
		id = int(device(h, "router5")["rules"][int(GuideSites.server_rule(h.get_state())["no"]) - 1]["id"])
	if GuideSites.can_dictate(h.get_state()) and bool(route["phones"]):
		_write("  YOU, on the phone  " + " ".join(PackedStringArray(_server_rule().values().map(func(part: Variant) -> String: return str(part)))))
		_write("  JOCKE, on the phone  " + SiteLines.read_back(h.get_state(), does(h, DictateRuleCommand.new(_server_rule(), id))))
	elif GuideSites.is_away(h.get_state()):
		_go("garage")
	else:
		_do(ChangeRuleCommand.new("router5", id, _server_rule()))


func _ask_first() -> void:
	if bool(route["warned"]) and not bool(firm(h)["clinic"]["pause"]):
		_say("birgitta", "pause")


func _office_online() -> void:
	var wan: Dictionary = device(h, "o_router")["wan"]
	if str(wan.get("ip", "")) == "":
		if bool(firm(h)["office"]["fixed"]) and not route.get("asks_the_isp", false):
			_do(SetInternetCommand.new("o_router", "fixed", str(firm(h)["office"]["ip"]), MASK, ISP_GATE))
		else:
			_do(SetInternetCommand.new("o_router", "auto"))
	else:
		_do(SetDhcpCommand.new("o_router", true, "192.168.0.100", "192.168.0.150") if str(device(h, "o_router")["lan"]["ip"]).begins_with("192.168.0")
				else SetDhcpCommand.new("o_router", true, "192.168.1.100", "192.168.1.150"))


## The same settings once more on the wireless box, and this time they are saved.
func after_meter(name: String) -> Array[Callable]:
	var out: Array[Callable] = []
	if name == "P":
		out.append(func() -> void: _do(SetInternetCommand.new("k_air", "fixed", CLINIC_IP, MASK, ISP_GATE)))
	else:
		out.append(func() -> void: _do(SetInternetCommand.new("k_air", "auto")))
	out.append(func() -> void: _do(SetDhcpCommand.new("k_air", true, "192.168.0.100", "192.168.0.150")))
	return out


## Zeb is answered with `zeb_deal` when he asks for work, and talked through what he rings about in the shortest way.
func _with_zeb(step: String) -> void:
	match step:
		"zeb_asks":
			_read_all_mail()
			var said: Array = does(h, SettleZebCommand.new(str(route["zeb_deal"])))["said"]
			_write("  YOU  %s%s" % [route["zeb_deal"], "".join(PackedStringArray(said.map(func(line: String) -> String: return "\n  ZEB  " + line)))])
		"zeb_customer":
			_write("  ON THE PHONE  " + str(does(h, HearCustomerCommand.new())["text"]))
		"zeb_read_mail":
			_read_all_mail()
			does(h, NoteSeenCommand.new(Zeb.read_key(str(firm(h)["zeb"]["wants"]["id"]))))
		"zeb_read_note":
			var note: Dictionary = firm(h)["zeb"]["wants"]
			_write("  THE NOTE  " + "\n".join(PackedStringArray(note["lines"])))
			does(h, NoteSeenCommand.new(Zeb.read_key(str(note["id"]))))
		"zeb_send":
			var sent: Dictionary = does(h, SendZebCommand.new())
			_write("  YOU  %s\n  ZEB  %s" % [sent["you"], sent["text"]])
		"zeb_rings":
			does(h, AnswerZebCommand.new())
		"zeb_mum":
			does(h, AnswerMumCommand.new("two_days"))
		"zeb_boy_rings":
			does(h, BoyAnswerCommand.new())
		"zeb_boy_box", "zeb_boy_lamp", "zeb_boy_label", "zeb_boy_him", "zeb_boy_other", "zeb_boy_neighbour", "zeb_boy_city":
			var by_boy: RefCounted = (load("res://tests/test_zeb_away.gd") as GDScript).new()
			by_boy.call("do_step", h, step.trim_prefix("zeb_boy_"))
			for line: String in by_boy.get("failures") as PackedStringArray:
				_problem("Zeb: " + line)
		"zeb_boy_tell":
			does(h, BoyTellCommand.new())
		"zeb_form":
			does(h, BoyFormCommand.new())
		"zeb_boy_left":
			_go("garage")
		"zeb_on_phone", "zeb_on_paper", "zeb_his_drawing", "zeb_on_road":
			var id: String = str(firm(h)["zeb"]["call"]["id"])
			_write("  ZEB, on the phone  " + id)
			var by_phone: RefCounted = (load("res://tests/case_zeb.gd") as GDScript).new()
			by_phone.call("solve", h, ((by_phone.get("WAYS") as Dictionary)[id] as Array)[0])
			for line: String in by_phone.get("failures") as PackedStringArray:
				_problem("Zeb: " + line)
		"zeb_works":
			does(h, HangUpZebCommand.new("done"))
		"zeb_left":
			_go("garage")
		_:
			_problem("the player does not know what to do at " + step)
