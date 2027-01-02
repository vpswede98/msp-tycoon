extends RefCounted
## Somebody who plays January to 25 April 2009 and does what Jocke says, for the tests that play a whole story: the two letters and the two home days, the shop's day, February's
## bills, the paper with how we do it, March, the weekend with the phone, the roofs, race day and the last 25th. `plan` is what they choose where there is something to choose.
##
## How a job is done is in the case files of each part, and is taken from there. Everything goes through the host, and only what the screen would let somebody do.

const FIRST_HOMES: Dictionary = {"homes": "wait", "shop": "wait", "shop_later": "april", "hire": "malin", "once": 14000, "monthly": 8000, "other": "price", "roofs": true, "race": true, "work": true,
		"own_pay": true, "rota": "staff", "bill": "bring", "post": "valves", "roll": "all", "letter": true}
const M := "255.255.255.0"
## Who it is, for whoever reads it.
## In what act() gives: the day is over, and whoever plays goes home the way they always do, so that the card is shown.
const HOME := "GO HOME"
const CALLED: Dictionary = {"homes": "Inger Stavling", "manager": "Inger Stavling", "shop": "Sixten Lagerlund", "sixten": "Sixten Lagerlund", "player": "you", "march_zeb": "Zeb", "man": "the man in the street", "": "(in the house)"}
const WHY := "The alarm centre has a new number from 9 March."
## What is said on the phone in the night, the first of these that can be said.
const NIGHT_LINES: PackedStringArray = ["swapped", "wrong", "ask", "find_out", "letter", "had_letter", "long", "drops", "coffee", "what", "half_past", "is_back", "write_no", "night", "bye", "dont_know"]
const LOOKS: PackedStringArray = ["ha_fibre", "ha_old", "outlet_panel", "pipe_through", "wall_concrete", "alarm_box", "ha_lift", "air_ceiling", "keyboard_note", "floor_times", "visitors_notice"]
const MANAGER_LINES: PackedStringArray = ["today", "alarm", "off", "visitors", "floor"]

static var plan: Dictionary = FIRST_HOMES.duplicate()
static var _me: RefCounted

var h: GameHost
var out: PackedStringArray = PackedStringArray()
var _homes: Homes = Homes.new()
var _shop: Shop = Shop.new()
var _march: Marching = Marching.new()
var _phone: Phoning = Phoning.new()
var _bill: Bills = Bills.new()
var _april: April = April.new()
var _roofs: OnRoofs = OnRoofs.new()
var _race: Racing = Racing.new()


## The case files, with each command told as it is done.
class Homes extends "res://tests/case_february.gd":
	var tell: Callable
	func does(host_of: GameHost, command: NetCommand) -> Dictionary:
		return tell.call(command)


class Shop extends "res://tests/case_shop_day.gd":
	var tell: Callable
	func does(host_of: GameHost, command: NetCommand) -> Dictionary:
		return tell.call(command)


class Marching extends "res://tests/case_march.gd":
	var tell: Callable
	func does(host_of: GameHost, command: NetCommand) -> Dictionary:
		return tell.call(command)


class Phoning extends "res://tests/case_phone.gd":
	var tell: Callable
	func does(host_of: GameHost, command: NetCommand) -> Dictionary:
		return tell.call(command)


class Bills extends "res://tests/case_bill.gd":
	var tell: Callable
	func does(host_of: GameHost, command: NetCommand) -> Dictionary:
		return tell.call(command)


class April extends "res://tests/case_april.gd":
	var tell: Callable
	func does(host_of: GameHost, command: NetCommand) -> Dictionary:
		return tell.call(command)


class OnRoofs extends "res://tests/case_roofs.gd":
	var tell: Callable
	func does(host_of: GameHost, command: NetCommand) -> Dictionary:
		return tell.call(command)


class Racing extends "res://tests/case_race.gd":
	var tell: Callable
	func does(host_of: GameHost, command: NetCommand) -> Dictionary:
		return tell.call(command)


func _init() -> void:
	for one: RefCounted in _all():
		one.set("tell", _do)


func _all() -> Array[RefCounted]:
	return [_homes, _shop, _march, _phone, _bill, _april, _roofs, _race]


## Whether this step is one of ours to do. The heats are only watched, and the yellow lamp, the own pay and the page of a month keep nobody there, so the guide calls
## them idle, but all of it is done.
static func owns(step: String) -> bool:
	return GuideRace.owns(step) or GuideSpring.IDLE.has(step) or ThirdMonth.STEPS.has(step) or not Guide.is_idle(step) and (GuideSpring.owns(step) or GuideRoofs.owns(step))


## Does what this step asks for. Returns what was done and heard, a line for each. A line that begins with "REFUSED" is a fault.
static func act(host: GameHost, step: String) -> PackedStringArray:
	if _me == null:
		_me = (load("res://tests/spring_player.gd") as GDScript).new()
	return _me.call("_play", host, step)


func _play(host: GameHost, step: String) -> PackedStringArray:
	h = host
	out = PackedStringArray()
	if GuideRoofs.owns(step):
		_on_the_roofs(step)
	elif GuideRace.owns(step):
		_at_the_race(step)
	else:
		_in_the_spring(step)
	for one: RefCounted in _all():
		for line: String in one.get("failures") as PackedStringArray:
			out.append("REFUSED " + line)
		one.set("failures", PackedStringArray())
	return out


# ---------------------------------------------------------------------------
# What is done, and what is heard

func _do(command: NetCommand) -> Dictionary:
	var told: String = _in_words(command)
	var said: int = int((_its().get("shop_day", {}) as Dictionary).get("said", 0))
	var reply: Dictionary = h.submit(command)
	if not bool(reply["ok"]):
		out.append("REFUSED %s: %s %s" % [JSON.stringify(command.to_dict()), reply["code"], reply["text"]])
		return reply
	out.append("DO      " + told)
	var heard: Variant = reply.get("says", reply.get("lines", []))
	if heard is Array:
		for one: Variant in heard as Array:
			out.append("HEARD   %s" % (one if one is String else "%s: %s" % [_called(str((one as Dictionary).get("who", (one as Dictionary).get("site", "")))), (one as Dictionary).get("text", "")]))
	if str(reply.get("text", "")) != "":
		out.append("HEARD   " + str(reply["text"]).replace("\n", " / "))
	for one: Dictionary in (_its().get("shop_day", {}) as Dictionary).get("says", []) as Array:
		if int(one["n"]) > said:
			out.append("HEARD   %s %s" % [GameDate.time_text(int(one["at"])), "%s: %s" % [_called(str(one["who"])), one["text"]] if str(one["who"]) != "" else str(one["text"])])
	if command is TalkCommand:
		_heard_there(command as TalkCommand, str(reply.get("topic", "")))
	return reply


## What the command is for whoever reads it: the player's own words on the phone, and otherwise its name and what was chosen.
func _in_words(command: NetCommand) -> String:
	var spring: Dictionary = GuideSpring.of(h.get_state())
	if command is SpringCallCommand or command is BillCallCommand:
		var what: Dictionary = command.to_dict()
		var all: Dictionary = spring.get("bill", {}) if command is BillCallCommand else spring
		var line: String = str(what["line"])
		return "on the phone with %s%s" % [_called(str(what["who"])), "" if line == "" else ": \"%s\"" % ((all.get("say", {}) as Dictionary).get(what["who"], {}) as Dictionary).get(line, line)]
	if command is PhoneSayCommand:
		for one: Dictionary in spring["phone"]["night"]["choices"]:
			if str(one["id"]) == (command as PhoneSayCommand).line:
				return "says \"%s\"" % one["say"]
	if command is SayCommand:
		var say: SayCommand = command as SayCommand
		return "to %s: \"%s\"" % [_called(say.who), SpringJob.person(say.who)["questions"][say.line]["say"]]
	if command is BillBagCommand and (command as BillBagCommand).what == "say":
		return "to Tomas: \"%s\"" % spring["bill"]["bag"]["say"].get((command as BillBagCommand).with, (command as BillBagCommand).with)
	if command is TalkCommand:
		var who: String = (command as TalkCommand).who
		var line: String = (command as TalkCommand).line
		return "talks to " + _called(who) if line == "" else "to %s: \"%s\"" % [_called(who), _can_say(who, line)]
	var given: PackedStringArray = []
	var fields: Dictionary = command.to_dict()
	for key: String in fields:
		if key != "type" and str(fields[key]) != "":
			given.append("%s %s" % [key, _plain(fields[key])])
	return "%s  %s" % [command.type_name().replace("_", " "), ", ".join(given)]


static func _plain(value: Variant) -> String:
	if value is Dictionary:
		return "(%s)" % ", ".join(PackedStringArray((value as Dictionary).keys().map(func(key: Variant) -> String: return "%s %s" % [key, _plain(value[key])])))
	if value is Array:
		return ", ".join(PackedStringArray((value as Array).map(_plain)))
	return str(value)


func _heard_there(command: TalkCommand, topic: String) -> void:
	if topic == "":
		return
	for line: String in PlaceTalk.lines(h.get_state(), command.who, topic):
		out.append("HEARD   %s: %s" % [_called(command.who), line])


## At night it is the nurse who calls from the homes.
func _called(who: String) -> String:
	if GuideSpring.step(h.get_state()) == "phone_night":
		var at_night: Dictionary = PhoneWeek.words()["who_card"]
		if at_night.has(who):
			return str(at_night[who])
	return str(CALLED.get(who, Sites.called(h._sim, who) if h._sim.known.has(who) else who.capitalize()))


func _can_say(who: String, line: String) -> String:
	for choice: Dictionary in PlaceTalk.choices(h.get_state(), who):
		if str(choice["id"]) == line:
			return str(choice["text"])
	return line


func _its() -> Dictionary:
	return GuideSpring.of(h.get_state())


func _go(place: String) -> void:
	if str(h.get_state()["place"]["at"]) != place:
		_do(GoCommand.new(place))


func _call(who: String, line: String = "") -> void:
	_do(SpringCallCommand.new(who, line))


## Pick up or call, and say one thing after the other as long as there is something to say. The first of `wanted` that can be said is.
func _talk_on(who: String, wanted: Array) -> void:
	for _time: int in 6:
		var can: Array = (_its()["calls"] as Dictionary).get(who, [])
		if can.is_empty():
			return
		if can.has(""):
			_call(who)
			continue
		var says: Array = wanted.filter(func(line: String) -> bool: return can.has(line))
		if says.is_empty():
			return
		_call(who, says[0])


# ---------------------------------------------------------------------------
# January to April

func _in_the_spring(step: String) -> void:
	if step.begins_with("shop_"):
		_at_the_shop(step)
		return
	if step.begins_with("way_"):
		_with_the_paper(step)
		return
	if step.begins_with("march_"):
		_in_march(step)
		return
	if step.begins_with("bill_"):
		_with_the_bills(step)
		return
	if step.begins_with("last_"):
		_the_last_day(step)
		return
	match step:
		"spring_read":
			_go("office")
			for which: String in GuideSpring._unread(_its()):
				_do(ReadLetterCommand.new(which))
		"spring_call":
			for who: String in GuideSpring.unanswered(_its()):
				_talk_on(who, [plan[who]])
		"spring_note":
			_go("office")
			_do(HangNoteCommand.new() if str(plan["hire"]) != "nobody" else SkipNoteCommand.new())
		"spring_meet":
			_go("office")
			var came: Array = _its()["applicants"]
			for who: String in came:
				_meet(who)
			_do(HireCommand.new(str(plan["hire"]) if came.has(plan["hire"]) else "nobody"))
		"spring_desk", "spring_desk_wire", "spring_desk_numbers", "spring_desk_nothing":
			_the_desk(step)
		"spring_go", "home_go":
			_do(VisitHomeCommand.new())
		"spring_look":
			_look_around()
		"spring_pad", "spring_shut":
			_go("office")
			var room: int = int(_its()["pad"]["room"])
			_do(WritePadCommand.new("hours", 27))
			_homes.price(h, int(plan["once"]), int(plan["monthly"]), (_its()["pad"]["offer"] as Array).map(func(one: Dictionary) -> String: return str(one["id"])).slice(0, room))
		"spring_answer":
			_talk_on("homes", [])
		"spring_shop_rings", "spring_shop":
			_talk_on("shop", [plan["shop_later"], "april"])
		"home_work":
			if (_its()["day_one"]["runs"] as Array).is_empty():
				_homes._way_plain(h)
			elif _homes.wrong(h).is_empty():
				_do(HomeMomentCommand.new("show"))
			else:
				out.append("REFUSED the home is wired and still not as she wants it: %s" % str(_homes.wrong(h)))
		"home_leave":
			_do(LeaveHomeCommand.new())
		"phone_night":
			_one_thing_in_the_night()
		"phone_rota":
			_go("office")
			_do(PhoneRotaCommand.new(str(plan["rota"])))
		"other_read":
			_go("office")
			_do(ReadLetterCommand.new(str(_its()["other"]["who"])))
		"other_price":
			_april.figures(h, int(_april.RIGHT[_its()["other"]["who"]][0]), int(_april.RIGHT[_its()["other"]["who"]][1]))
		"other_call":
			_talk_on(str(_its()["other"]["who"]), [plan["other"]])
		"race_call":
			_talk_on(Customers.MICKE, ["race_yes" if bool(plan["race"]) else "race_no"])
		"work_call":
			_talk_on(str(_its()["third"]["calls"][-1]["who"]), ["work_yes" if bool(plan["work"]) else "work_no"])
		"own_pay":
			_go("garage")
			_do(SetOwnPayCommand.new(bool(plan["own_pay"])))
		"own_month":
			_read_the_month()
		_:
			out.append("REFUSED nobody knows what to do at " + step)


## Their letter, and the two questions there is time for.
func _meet(who: String) -> void:
	var people: Dictionary = h.get_state()["firm"]["staff"]["people"]
	for line: String in people[who]["letter"]:
		out.append("LETTER  %s: %s" % [people[who]["name"], line])
	_do(MeetCommand.new(who))
	for question: String in ((h.get_state()["firm"]["staff"]["questions"] as Dictionary).get(who, []) as Array).slice(0, 2):
		_do(SayCommand.new(who, question))


func _read_the_month() -> void:
	_go("garage")
	out.append("READ    the month's page: " + str(_its()["pay"]["said"]))
	_do(NoteSeenCommand.new(OwnPay.page_key(int((h.get_state()["firm"]["months"] as Array)[-1]["day"]))))


func _the_desk(step: String) -> void:
	_go("office")
	if step == "spring_desk":
		for _part: int in 12:
			var left: Array = _its()["desk"]["left"]
			if left.is_empty() or SecondDesk.next_part(left) == "":
				return
			_do(BuildTableCommand.new(SecondDesk.next_part(left)))
	elif step == "spring_desk_wire":
		_do(ConnectCableCommand.new("o_pc2/eth0", str((Guide.free_ports(h.get_state(), OutWork.OFFICE_ROUTER, NetworkSim.WAN) as Array)[0])))
	else:
		_do(SetPcAutoCommand.new("o_pc2"))


## The morning with eleven minutes: what there is to see, the tape, and the questions.
func _look_around() -> void:
	_do(TalkCommand.new("manager"))
	for spot: String in LOOKS:
		_do(LookAtHomeCommand.new(spot))
	_do(MeasureHomeCommand.new("ceiling_lift", "ceiling_office"))
	for who: String in ["manager", "nurse", "electrician", "aunt"]:
		if who != "manager":
			_do(TalkCommand.new(who))
		for _question: int in 6:
			var can: Array = SpringTalk.says(h.get_state(), who)
			if who == "manager":
				can = Array(MANAGER_LINES).filter(func(line: String) -> bool: return can.has(line))
			if can.is_empty():
				break
			_do(TalkCommand.new(who, can[0]))
	_do(LeaveHomeCommand.new())


func _one_thing_in_the_night() -> void:
	var its: Dictionary = _its()["phone"]
	var night: Dictionary = its["night"]
	var can: Array = (night["choices"] as Array).map(func(one: Dictionary) -> String: return str(one["id"]))
	if not can.is_empty():
		var says: Array = Array(NIGHT_LINES).filter(func(line: String) -> bool: return can.has(line))
		_do(PhoneSayCommand.new(says[0]))
	elif str(its["rings"]) != "":
		_do(PhoneNightCommand.new("answer"))
	elif bool(night["over"]):
		out.append(HOME)
	elif int(its["promised_at"]) >= 0 and (its["told"] as Array).is_empty():
		var knows: bool = (its["found"] as Array).has("when")
		_do(PhoneNightCommand.new("back" if knows else {"bed": "rise", "up": "street", "street": "man"}[its["at"]]))
	else:
		_do(PhoneNightCommand.new("wait"))


# ---------------------------------------------------------------------------
# The shop's day

func _at_the_shop(step: String) -> void:
	var its: Dictionary = _its()["shop_day"]
	var is_alone: bool = str(its["with"]) == ""
	if step == "shop_leave":
		_shop.works(h, "five")
	elif int(its["copy"]) >= 0:
		_shop_is_cleared(is_alone)
	elif is_alone:
		_shop_alone()
	else:
		_shop_with_help()


func _shop_with_help() -> void:
	_shop.copied(h)
	for _quarter: int in 12:
		if int(h.get_state()["firm"]["clock"]) >= GameDate.minutes_of("13:00"):
			break
		_shop.works(h, "wait", "you", "quarter")
	_shop.keeps(h, 60)
	_shop.works(h, "shut")
	_shop.works(h, "last")
	_shop.works(h, "open", "ours")
	_shop.name_all(h)
	_shop.works(h, "printer")
	_shop.works(h, "test", "you", "shop_clocks")
	_shop.works(h, "five")


func _shop_alone() -> void:
	_do(ShopDriveCommand.new("table"))
	_shop.works(h, "out")
	_do(ShopDriveCommand.new("ours"))
	_shop.by_hand(h)
	_shop.works(h, "in")
	_shop.works(h, "shut", "sixten")
	_shop.works(h, "last", "sixten")
	_shop.works(h, "open")
	_shop.name_all(h)
	_shop.works(h, "printer", "sixten")
	_do(ShopDriveCommand.new("table"))
	for what: String in ["empty", "carry"]:
		_shop.works(h, what)
	_do(ShopDriveCommand.new("ours"))
	_shop.works(h, "test", "you", "shop_clocks")


## The second day: the last orders, and the old computer out from under the table.
func _shop_is_cleared(is_alone: bool) -> void:
	_do(ShopDriveCommand.new("table"))
	for what: String in ["last", "empty", "carry", "tall"]:
		if (_its()["shop_day"]["works"] as Array).any(func(one: Dictionary) -> bool: return str(one["what"]) == what and str(one["by"]) == "you" and bool(one["ok"])):
			_shop.works(h, what)
	if is_alone and not (_its()["shop_day"]["faults"] as Array).is_empty():
		_do(ShopDriveCommand.new("ours"))
		_shop.works(h, "test", "you", "shop_clocks")


# ---------------------------------------------------------------------------
# The paper, March and the bills

func _with_the_paper(step: String) -> void:
	_go("office")
	var how: Dictionary = h.get_state()["firm"]["standard"]
	match step:
		"way_write":
			_do(MakeStandardCommand.new(_homes.BEST))
		"way_send":
			var site: Dictionary = GuideStandard.open_places(how).filter(func(home: Dictionary) -> bool: return GuideStandard.needs_paper(how, home))[0]
			_homes.sends(h, str(site["id"]))
		"way_change":
			_do(ChangeStandardCommand.new(_homes.BEST))
		"way_there":
			_do(UseStandardCommand.new(str(how["at"]), "back"))
		"way_hang":
			_do(HangStandardCommand.new())


func _in_march(step: String) -> void:
	_go("office")
	var its: Dictionary = _its()["march"]
	match step:
		"march_form":
			if bool(its["has_letter"]) and not bool(its["letter_read"]):
				_do(ReadLetterCommand.new("march"))
			_do(SignFormCommand.new("player"))
		"march_friday", "march_last":
			_do(SignFormCommand.new("player"))
		"march_send":
			_do(SendPaperCommand.new(""))
		"march_call", "march_line":
			_talk_on(MarchTalk.ZEB if str(its["finder"]) == Zeb.WHO else MarchTalk.OURS, ["me", "his"])
		"march_answer":
			_call(str(its["rings"]))
		"march_before":
			if not bool(plan["letter"]):
				out.append(HOME)
				return
			if not bool(its["letter_read"]):
				_do(ReadLetterCommand.new("march"))
			_march.roll(h, "all", its["sites"], ["192.0.2.171", "198.51.100.77"])
		"march_mend", "march_tidy":
			_march.roll(h, "all", its["sites"])
		"march_wait":
			_march.roll(h, "wait")
		"march_why":
			_do(WriteWhyCommand.new(WHY))


func _with_the_bills(step: String) -> void:
	match step:
		"bill_decide":
			match str(plan["bill"]):
				"bring":
					_bill.calls_him(h, ["came", "bring"])
				"off":
					_go("garage")
					if Bill.machine(h._sim).on:
						_do(SetMachinePowerCommand.new(Bill.machine(h._sim).id, false))
					else:
						_do(BillMailCommand.new())
				_:
					_do(BillWayCommand.new(str(plan["bill"])))
		"bill_bag":
			_go("office")
			_bill.sorts(h, _bill.PLAIN, str(plan["post"]))
			if bool(_its()["bill"]["bag"]["can_invoice"]):
				var right: Dictionary = Bill.value("invoice")
				_do(BillInvoiceCommand.new(str(right["to"]), "Valves in the culvert", int(right["hours"]), int(right["each"]), int(right["days"][0])))
			_bill.bag(h, "say", "hat")
			_bill.bag(h, "owe", "nothing")
		"bill_wife":
			_do(BillCallCommand.new(Bill.WIFE))
			_do(BillCallCommand.new(Bill.WIFE, str((_its()["bill"]["calls"][Bill.WIFE] as Array)[0])))
		"bill_door":
			_go("office")
			_do(BillDoorCommand.new(""))
			_do(BillDoorCommand.new("take"))
		"bill_on":
			_go("garage")
			_do(SetMachinePowerCommand.new(Bill.machine(h._sim).id, true))


## The third month, and the one who came in with the first cable.
func _the_last_day(step: String) -> void:
	match step:
		"last_page":
			_read_the_month()
		"last_door":
			_go("office")
		"last_here":
			_do(TalkCommand.new("barbro"))
			_do(TalkCommand.new("barbro", "last_yes"))
		"last_cable":
			_do(ConnectCableCommand.new("b_pc/eth0", str((Guide.free_ports(h.get_state(), OutWork.OFFICE_ROUTER, NetworkSim.WAN) as Array)[0])))
		"last_pull", "last_no":
			_do(TalkCommand.new("barbro"))
			_do(DisconnectCableCommand.new(h._sim.port_at("b_pc/eth0").cable_id))
		"last_give":
			_do(TalkCommand.new("barbro"))
			_do(TalkCommand.new("barbro", "last_nothing"))


# ---------------------------------------------------------------------------
# The roofs and race day

func _on_the_roofs(step: String) -> void:
	match step:
		"roofs_call":
			var state: Dictionary = h.get_state()
			for line: String in RoofTalk.opening(state):
				out.append("HEARD   Jocke: " + line)
			for id: String in RoofTalk.asks(state):
				out.append("DO      asks \"%s\"" % RoofTalk.question(id))
				_do(AskRoofsCommand.new(id))
			out.append("DO      says \"%s\"" % RoofTalk.says(bool(plan["roofs"])))
			_do(AnswerRoofsCommand.new(bool(plan["roofs"])))
			for line: String in RoofTalk.after_answer(h.get_state(), bool(plan["roofs"]), str(state["firm"]["roofs"]["date"])):
				out.append("HEARD   Jocke: " + line)
		"roofs_order":
			_roofs.order_what_is_missing(h)
		"roofs_swap":
			_roofs.change_router(h)
		"roofs_up":
			_do(GoUpCommand.new())
		"roofs_band1", "roofs_band2", "roofs_hang":
			_do(MountDishCommand.new(str((Roofs.value("mount") as Array)[int(_roofs.roofs(h)["mounted"])])))
		"roofs_plug":
			_do(DropCableCommand.new())
		"roofs_aim":
			_roofs.to_tight(h)
		"roofs_loosen":
			_do(ClampDishCommand.new(false))
		"roofs_down":
			_do(GoDownCommand.new())
		"roofs_link":
			_do(ConnectCableCommand.new("o_router/lan4", "o_dish/lan"))
		"roofs_net":
			_do(SetRouterNetCommand.new("o_router", 0, {"name": "Antenna", "port": "lan4", "tag": 0, "ip": _roofs.roofs(h)["our_ip"], "mask": M}))
		"roofs_ping", "roofs_ping_again":
			_do(PingCommand.new("o_pc", _roofs.roofs(h)["server_ip"]))
		"roofs_route_office":
			_roofs.office_route(h)
		"roofs_numbers":
			_do(SetRouterLanCommand.new("o_router", _roofs.roofs(h)["new_ip"], M))
		"roofs_lend":
			_do(SetDhcpCommand.new("o_router", true, _roofs.roofs(h)["lends"]["first"], _roofs.roofs(h)["lends"]["last"]))
		"roofs_to_garage":
			_go("garage")
		"roofs_to_office":
			_go("office")
		"roofs_route_garage":
			_roofs.garage_route(h)
		_:
			out.append("REFUSED nobody knows what to do at " + step)


func _at_the_race(step: String) -> void:
	match step:
		"race_yellow":
			_do(NoteSeenCommand.new(GuideRace.YELLOW))
		"race_order":
			_do(OrderItemCommand.new("race_drums"))
		"race_lamp":
			_do(TakeLampCommand.new())
		"race_go":
			_do(GoToRaceCommand.new())
		"race_meet":
			_do(RaceTalkCommand.new("micke"))
		"race_hut":
			_race.lay(h, _race.HUT, _race.VAN1, "pipe", 0)
		"race_finish":
			_race.lay(h, _race.VAN2, "t_fin/1", "pipe", 1)
		"race_kiosk":
			_race.lay(h, _race.VAN3, "t_kio/1", "ramp", 1)
		"race_laptop", "race_sheet", "race_times", "race_cards":
			var ends: Array = _race.SHORTS[["race_laptop", "race_sheet", "race_times", "race_cards"].find(step)]
			_do(ConnectCableCommand.new(ends[0], ends[1]))
		"race_heats", "race_again", "race_last":
			_do(NextHeatCommand.new())
		"race_start", "race_final", "race_both":
			_do(StartRaceCommand.new())
		"race_storm", "race_storm_known":
			_race.to_race_mended(h)
		"race_stopped", "race_plug_back", "race_spare":
			var road: Dictionary = GuideRace.plug_of_step(h.get_state()["firm"]["race"], step)
			_do(PlugRoadCommand.new(int(road["road"]), str(road["end"]), "t_kio/8"))
		"race_roll":
			for road: Dictionary in h.get_state()["firm"]["race"]["roads"]:
				_do(RollUpCommand.new(int(road["id"])))
		"race_pay":
			_do(RacePayCommand.new())
		"race_home":
			_do(LeaveRaceCommand.new())
		_:
			out.append("REFUSED nobody knows what to do at " + step)
