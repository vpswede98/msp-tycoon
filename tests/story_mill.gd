extends "res://tests/story2.gd"
## Somebody who follows the guide at the sawmill, from the evening Micke has sat down until the storm is over and paid.
## `goes` is how: "half" with Rolf's old switch, "half_new" with one that is bought, "fibre", "fibre_left" with the old
## cable still plugged in at the office, or "copper" first and then "half". After the storm "half" buys a new switch, or
## fibre when nothing is asked, and those who have Rolf's old one left use that. `asks` says whether everything is asked and read on the way. tests/story_mill_print.gd prints it.

var goes: String = "half"
var asks: bool = true
## Clicks Rolf before anything else, and says whatever there is to say to him, until it is put right.
var talks_first: bool = false
## Never sits down to see what the list does, and tells Rolf at once. What a save from before that was asked for does not have
## is taken out before every step.
var never_watches: bool = false


func is_over() -> bool:
	return str(firm(h)["mill"]["storm"]) == "over" and MillWork.is_settled(h._sim.firm)


func play_mill(from: GameHost) -> void:
	MillWork.forced = 1
	if str(from.get_state()["place"]["at"]) != "garage":
		does(from, GoCommand.new("garage"))
	play_on(from)
	MillWork.forced = -1


## The day after the storm is over is where this part ends, so what comes that evening is not here yet.
func _begin(reply: Dictionary) -> void:
	super(reply)
	if is_over() and not problems.is_empty() and problems[-1].contains("BEGINS IDLE"):
		problems.remove_at(problems.size() - 1)


func _reload() -> void:
	if never_watches:
		for note: String in ["list_gone", "list_stays"]:
			h._sim.firm.mill.looked.erase(note)
	var before: String = JSON.stringify(firm(h)["mill"])
	super()
	equal(JSON.stringify(firm(h)["mill"]), before, "the sawmill after loading at " + _step())


func _order_id(item: String) -> int:
	for order: Dictionary in firm(h)["orders"]:
		if str(order["item"]) == item and str(order.get("site", "")) == "mill" and str(order["state"]) in ["ordered", "arrived"]:
			return int(order["id"])
	return -1


func _place(item: String) -> void:
	_do(PlaceDeviceCommand.new(_order_id(item)))


func _post_box() -> String:
	return MillGuide._present(h.get_state(), MillWork.POST)


func _tell(line: String, answer: String = "") -> void:
	if not (firm(h)["mill"]["asked"] as Array).has(line):
		if not SiteTalk.says(h.get_state(), "rolf").has(line) and SiteTalk.says(h.get_state(), "rolf").has("other_way"):
			_say("rolf", "other_way")
		_say("rolf", line)
		if answer != "":
			_say("rolf", answer)


func _act(step: String) -> void:
	if step in ["errands_pick", "errands_left", "go_school"]:
		# Three papers have come before Rolf's last money, and perhaps Agneta's mail. They can wait, and this one goes home until he has paid.
		_go_home()
		return
	if not MillGuide.owns(step):
		super(step)
		return
	if talks_first and _say_everything():
		return
	var goal: Dictionary = GuideSites.targets(h.get_state(), step)
	if str(goal["kind"]) == "map":
		if step == "go_mill_parts" or step == "go_mill":
			_read_all_mail()
		_go(str(goal["place"]))
		return
	match step:
		"rolf_first", "mill_first", "storm_first":
			_talk("rolf")
		"rolf_ask":
			if asks:
				_tell("which")
				_tell("far")
			_say("rolf", "look")
		"look_saw" when never_watches:
			for what: String in ["m_saw", "mark_office", "mark_saw"]:
				does(h, LookCommand.new(what))
		"look_saw":
			does(h, LookCommand.new("m_saw"))
			for turn: int in 2:
				if not (firm(h)["mill"]["looked"] as Array).has("list_gone"):
					does(h, LineTurnCommand.new())
					does(h, LookCommand.new("m_saw"))
			_write("  LOOKS AT  the computer in the saw house: %s" % firm(h)["mill"]["list"])
		"look_cable":
			_write("  LOOKS AT  the cable: %d" % int(does(h, LookCommand.new(str(goal["mark"])))["metres"]))
		"mill_choose", "mill_same_again":
			for rung: int in 4 if step == "mill_choose" else 3:
				_write("  JOCKE, rung %d  %s" % [rung + 1, SiteLines.hint(h.get_state(), _isp, step, rung)])
			_choose(step)
		"mill_order":
			var item: String = MillGuide.to_buy(h.get_state())
			_buy(item)
		"mill_drum":
			_place("drum")
			_talk("rolf")
		"mill_cut":
			_do(CutCableCommand.new(cable_in(h, "m_saw/eth0")))
		"mill_box" when goes.begins_with("fibre") or (goes == "copper" and not (firm(h)["mill"]["asked"] as Array).has("copper")) or (goes == "half_new" and _order_id("s8") < 0):
			# Rolf was told about the switch first, and this one wants something else.
			_choose("mill_choose")
		"mill_box":
			_place("s8" if goes == "half_new" and _order_id("s8") >= 0 else "s8_rolf")
		"mill_join":
			_do(ConnectCableCommand.new(goal["from"][0], str(goal["to"][0]) if str(goal["to"][0]).contains("/") else _post_box() + "/1"))
		"mill_fibre_box":
			_place("fibre_set")
		"mill_fibre_walls":
			_hang_a_box()
		"mill_fibre_power":
			_do(BoxLeadCommand.new(MillGlass.BOX_OF[MillGlass.without(h.get_state(), "power")[0]]))
		"mill_fibre_run":
			_run_the_fibre()
		"mill_fibre_up":
			for hook: String in MillGlass.hooks():
				_do(LayFibreCommand.new(0, 0, hook))
		"mill_fibre_join":
			_join_fibre()
		"see_list" when never_watches:
			_act("storm_show" if str(firm(h)["mill"]["storm"]) == MillJob.SEEN else "show_mill")
		"see_list":
			does(h, LookCommand.new("m_saw"))
			_write("  LOOKS AT  the computer in the saw house: %s" % firm(h)["mill"]["list"])
		"count_mill":
			_write("  NOTE  %s" % " / ".join(SiteLines.note(h.get_state(), _isp, "count_mill")).replace("\n", " "))
			for number: int in range(1, 51):
				does(h, PingCommand.new("m_pc", "192.168.0.20", number, 50))
			_write("  PINGS  %d sent, %d came back" % [int(firm(h)["mill"]["counted"][0]), int(firm(h)["mill"]["counted"][1])])
		"show_mill" when asks and not SiteTalk.has_heard(h.get_state(), "rolf/mill/can_you_test") and not never_watches:
			_talk("rolf")
			_say("rolf", "will_test")
		"show_mill":
			if asks and MillTalk.has_count(h.get_state()):
				_talk("rolf")
				for line: String in SiteTalk.says(h.get_state(), "rolf"):
					_say("rolf", line)
			_say("rolf", "finished")
			if not asks:
				_say("rolf", "works_now")
			elif goes == "copper":
				_say("rolf", "too_long_new")
				_say("rolf", "counted")
			else:
				_say("rolf", "too_long")
			for line: String in SiteTalk.says(h.get_state(), "rolf"):
				_say("rolf", line)
			_talk("rolf")
		"phone_rolf":
			does(h, AnswerPhoneCommand.new())
			_write("  %s, on the phone" % PlaceTalk.caller(h.get_state())["who"])
			for line: String in PlaceTalk.opening(h.get_state()):
				_write("  ROLF, on the phone  " + line)
			while str(firm(h)["mill"]["storm"]) == "rang":
				var choice: Dictionary = PlaceTalk.choices(h.get_state(), "phone")[0]
				_write("  YOU  " + str(choice["text"]))
				does(h, NetCommand.from_dict(choice["command"]))
				for line: String in PlaceTalk.lines(h.get_state(), "phone", "say/" + str(choice["id"])):
					_write("  ROLF, on the phone  " + line)
		"storm_look":
			for id: String in firm(h)["mill"]["dead"]:
				_write("  LOOKS AT  %s: dead %s" % [device(h, id)["name"], does(h, LookCommand.new(id)).get("dead", false)])
		"storm_mend", "storm_mend_glass":
			for rung: int in 4 if step == "mill_choose" else 3:
				_write("  JOCKE, rung %d  %s" % [rung + 1, SiteLines.hint(h.get_state(), _isp, step, rung)])
			_tell(str(SiteTalk.says(h.get_state(), "rolf")[0]) if asks else "storm_fibre")
		"mill_pull_old":
			if goes == "fibre_left" and str(firm(h)["mill"]["storm"]) == "none":
				# They leave it in, whatever he says.
				if str(firm(h)["mill"]["state"]) != "seen":
					_go("garage")
				elif not (firm(h)["mill"]["looked"] as Array).has(MillWork.SEEN_STAY):
					_act("see_list")
				else:
					_act("show_mill")
			elif cable_in(h, "m_office/5") >= 0:
				_pull("m_office/5")
			else:
				_do(YardPlugCommand.new("office", ""))
		"storm_pull":
			_do(YardPlugCommand.new("office", ""))
		"storm_swap":
			_do(SwapDeviceCommand.new(_order_id((firm(h)["mill"]["swaps"] as Dictionary).keys()[0])))
		"storm_show":
			_say("rolf", "finished")
			_say("rolf", str(SiteTalk.says(h.get_state(), "rolf")[0]))
		"storm_invoice":
			does(h, InvoiceMillCommand.new())
			_write("  INVOICE  %s" % JSON.stringify(firm(h)["mill"]["invoices"][1]).replace("{", "").replace("}", ""))
		"mill_invoice":
			does(h, InvoiceMillCommand.new())
			_write("  INVOICE  %s" % JSON.stringify(firm(h)["mill"]["invoices"][0]).replace("{", "").replace("}", ""))
		_:
			_problem("the player does not know what to do at " + step)


## True when there was something to say.
func _say_everything() -> bool:
	if str(firm(h)["mill"]["state"]) != "seen" or not SiteTalk.present(h.get_state()).has("rolf") or bool(firm(h)["mill"]["mended"]):
		return false
	var said: bool = false
	while true:
		var left: Array = Array(SiteTalk.says(h.get_state(), "rolf")).filter(func(line: String) -> bool: return line != "other_way")
		if left.is_empty():
			break
		_say("rolf", left[0])
		said = true
	return said


func _choose(step: String) -> void:
	if goes == "copper" and step == "mill_choose":
		_tell("copper")
	elif goes.begins_with("fibre"):
		_tell("fibre", "gain_lightning")
	elif goes == "half_new" and _order_id("s8") < 0:
		_tell("half", "worse_box")
		_go("garage")
		_buy("s8")
	else:
		if asks:
			_tell("half", "worse_lightning")
		_place("s8_rolf")


func _buy(item: String) -> void:
	_write("  BUY  %s, %d kr, to the sawmill" % [item, SiteLines.price(item)])
	does(h, OrderItemCommand.new(item, "mill"))


func _hang_a_box() -> void:
	var usual: Dictionary = MillGlass.facts_of()["usual"][MillGlass.without(h.get_state(), "box")[0]]
	_do(WallBoxCommand.new(str(usual["wall"]), int(usual["along"]), int(usual["up"])))


func _run_the_fibre() -> void:
	for side: String in MillGlass.SIDES:
		if not MillGlass.has_come_in(h._sim, side):
			var hole: Array = MillGlass.facts_of()["holes"][side]
			_do(LayFibreCommand.new(int(hole[0]) + 400, int(hole[1]) + 900))
			_do(FibreEndCommand.new(side, "in"))
			return


func _join_fibre() -> void:
	for pair: Array in [["m_fo/fibre", "m_fs/fibre"], ["m_office/6", "m_fo/lan"], ["m_fs/lan", "m_saw/eth0"]]:
		if h._sim.peer_of(pair[0]) == pair[1]:
			continue
		if h._sim.port_in_use(str(pair[1])):
			_pull(pair[1])
		_plug(pair[0], pair[1])
		if goes == "fibre" and str(firm(h)["mill"]["yard"]["office"]) != "":
			_do(YardPlugCommand.new("office", ""))
		return
