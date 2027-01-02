class_name HomeEnd
extends RefCounted
## What has to work when we go home from Sippbacken, and what comes after it: the things that take no time (a call, a cord, a password), Inger Stavling's round, the
## pad with the price from January on it, and the bill. What works is asked of the network and of nothing else, so any way that works is right.

## What is done in a moment: call the alarm centre, pull the cord, let her change the password, take hold of the alarm's own cable, cut it, and ask her to come and look.
const CALL := "call_alarm"
const CORD := "cord"
const PASSWORD := "password"
const CUT := "cut"
const CUT_IT := "cut_it"
const SHOW := "show"
const MOMENTS: PackedStringArray = ["call_alarm", "cord", "password", "cut", "cut_it", "show"]
## The computers she counts as hers, by what they need.
const COMPUTERS: Dictionary = {"office_net": "net_office", "day_net": "net_day", "medicine_net": "net_medicine"}
## The boxes that can stand between the home and the internet.
const DOORS: PackedStringArray = ["box", "air"]


# ---------------------------------------------------------------------------
# What she wants

## Her paper for today: {"head", "lines": [{"id", "text"}]}. What we wrote on ours in January stands on it, and nothing else that we had not promised.
static func asked(firm: Firm) -> Dictionary:
	var texts: Dictionary = HomeDay.words("asked")
	return {"head": HomeDay.words("asked_head"), "lines": asked_ids(firm).map(func(id: String) -> Dictionary: return {"id": id, "text": texts[id]})}


static func asked_ids(firm: Firm) -> Array:
	return (HomeDay.words("asked") as Dictionary).keys().filter(func(id: String) -> bool: return not id in ["lift", "password"] or HomeDay.has_promised(firm, id))


static func gets_through(sim: NetworkSim, need: String) -> bool:
	return str(SiteCheck.trace(sim, HomeDay.place(), need)["code"]) == "OK"


static func thing(device_id: String) -> String:
	return str(HomeDay.words("things")[device_id.trim_prefix("ha_")])


## What does not work, in their words: [{"id", "who", "text"}]. Empty when we can go home.
static func faults(sim: NetworkSim) -> Array:
	var its: Dictionary = HomeDay.of(sim.firm)
	var out: Array = []
	for need: String in COMPUTERS:
		if not gets_through(sim, need):
			out.append(_fault(COMPUTERS[need]))
	for need: String in ["medicine", "print"]:
		if not gets_through(sim, need):
			out.append(_fault(need))
	if str(its["at"]["air"]) == "" or not gets_through(sim, "phone_net"):
		out.append(_fault("phone"))
	var got: Array = Standard.reached(sim, HomeDay.place())
	if not got.is_empty():
		out.append(_fault("apart", {"thing": thing(str(got[0]))}))
	if str(its["alarm"]) == "":
		out.append(_fault("alarm_none"))
	elif not gets_through(sim, "alarm"):
		out.append(_fault("alarm"))
	for door: String in DOORS:
		var others: Array = Standard.intruders(sim, HomeDay.place(), door) if sim.is_present("ha_" + door) else []
		if not others.is_empty():
			out.append(_fault("nobody" if str(others[0]["from"]) == "" else "nobody_" + str(others[0]["from"]), {"thing": thing(str(others[0]["to"]))}))
			break
	if HomeDay.has_promised(sim.firm, "lift") and (not bool(its["lift"]) or not gets_through(sim, "lift")):
		out.append(_fault("lift"))
	if HomeDay.has_promised(sim.firm, "password") and not bool(its["password"]):
		out.append(_fault("password"))
	if HomeWork.has_floor_cable(sim):
		out.append(_fault("floor"))
	if str(its["at"]["air"]) == "low":
		out.append(_fault("low"))
	return out


static func _fault(id: String, values: Dictionary = {}) -> Dictionary:
	var line: Dictionary = HomeDay.words("faults")[id]
	return {"id": id, "who": line["who"], "text": str(line["text"]).format(values)}


# ---------------------------------------------------------------------------
# What is done in a moment

static func is_offered(sim: NetworkSim, what: String) -> bool:
	var its: Dictionary = HomeDay.of(sim.firm)
	match what:
		CALL:
			return not bool(its["called"]) and HomeDay.knows(sim.firm, "alarm")
		CORD:
			return str(its["alarm"]) == "up"
		PASSWORD:
			return not bool(its["password"]) and HomeDay.knows(sim.firm, "password")
		CUT, CUT_IT:
			return str(its["line"]) == ""
		SHOW:
			return not bool(its["done"])
	return false


static func check_moment(sim: NetworkSim, what: String) -> Dictionary:
	var there: Dictionary = HomeDay.check_there(sim)
	if not bool(there["ok"]):
		return there
	if not MOMENTS.has(what) or not is_offered(sim, what):
		return HomeDay.refuse(sim, "HOME_NO_WORK", {}, "what")
	if what in [CUT, CUT_IT] and str(HomeDay.of(sim.firm)["alarm"]) == "net":
		return HomeDay.refuse(sim, "HOME_LINE_STAYS", {}, "what")
	return NetCommand.accept()


## The reply is that of HomeWork.work(), with "faults" from her round, and "ask" for the cable with a note on it: {"ask", "yes", "no"}.
static func moment(sim: NetworkSim, what: String) -> Dictionary:
	var out: Dictionary = HomeWork.reply(sim)
	var its: Dictionary = HomeDay.of(sim.firm)
	out["done"] = true
	match what:
		CALL:
			var call: Dictionary = HomeDay.words("call_alarm")
			its["called"] = true
			HomeClock.say(sim, out, {"who": NetworkSim.PLAYER, "text": call["you"]})
			HomeClock.say(sim, out, call)
		CORD:
			_pull_cord(sim, out)
		PASSWORD:
			its["password"] = true
			for line: Dictionary in HomeDay.words("password"):
				HomeClock.say(sim, out, line)
		CUT:
			out["ask"] = (HomeDay.words("cut") as Dictionary).duplicate()
			out["done"] = false
		CUT_IT:
			_cut(sim, out)
		SHOW:
			_round(sim, out)
	return HomeWork.closed(sim, out)


## He is pleased to. Over the new cable the voice is in the room, and otherwise it comes from the old telephone line: nobody is ever without the alarm.
static func _pull_cord(sim: NetworkSim, out: Dictionary) -> void:
	var works: bool = gets_through(sim, "alarm")
	if works:
		HomeDay.of(sim.firm)["alarm"] = "net"
	for line: Dictionary in HomeDay.words("cord")["ok" if works else "line"]:
		HomeClock.say(sim, out, line)


## A car comes when nobody has told them that we are here. Karl-Erik Ström joins the cable again either way.
static func _cut(sim: NetworkSim, out: Dictionary) -> void:
	var its: Dictionary = HomeDay.of(sim.firm)
	var texts: Dictionary = HomeDay.words("work_says")
	var were_told: bool = bool(its["called"])
	its["line"] = "cut"
	HomeClock.pass_by(sim, HomeWork.late_halves("cut"), {}, out, func() -> void:
		its["called"] = true
		HomeDay.learns(sim.firm, "alarm", HomeDay.TOLD)
		if not were_told:
			HomeClock.say(sim, out, texts["car"])
		HomeClock.say(sim, out, texts["joined_alone" if were_told else "joined"]))
	HomeWork.lose(sim, "cut", HomeWork.late_halves("cut"), out)


# ---------------------------------------------------------------------------
# Her round

## Whoever is with us finishes first. Nobody drives home from a ladder.
static func wait_for_ours(sim: NetworkSim, out: Dictionary) -> void:
	while not (HomeDay.of(sim.firm)["own"] as Dictionary).is_empty():
		HomeClock.pass_by(sim, 1, {}, out)


## She prints a page, opens the list, and asks somebody who visits. What does not work is said by whoever notices, and what lies on a floor is taken away.
static func _round(sim: NetworkSim, out: Dictionary) -> void:
	wait_for_ours(sim, out)
	var wrong: Array = faults(sim)
	out["faults"] = wrong
	if wrong.is_empty():
		finish(sim, out)
		return
	out["done"] = false
	for fault: Dictionary in wrong:
		HomeClock.say(sim, out, fault)
	HomeClock.say(sim, out, HomeDay.words("show")["not_yet"])
	if HomeWork.has_floor_cable(sim):
		HomeWork.take_up_floor(sim, out)
	if str(HomeDay.of(sim.firm)["at"]["air"]) == "low":
		HomeWork.take_down_low(sim, out)


## Everything works. She says one thing about it, and notices what she had not asked for.
static func finish(sim: NetworkSim, out: Dictionary) -> void:
	var firm: Firm = sim.firm
	var its: Dictionary = HomeDay.of(firm)
	var texts: Dictionary = HomeDay.words("show")
	if str(its["alarm"]) != "net":
		_pull_cord(sim, out)
	its["done"] = true
	for line: Dictionary in texts["ok"]:
		HomeClock.say(sim, out, line)
	if SpringJob.is_open():
		HomeClock.say(sim, out, StandardDay.value("inger"), {"date": GameDate.of(StandardDay.first_day(firm, firm.day + 1))["text"], "at": str(StandardDay.value("begins"))})
	if bool(its["lift"]) and not HomeDay.has_promised(firm, "lift") and gets_through(sim, "lift"):
		HomeClock.say(sim, out, texts["lift_too"])
	if bool(its["password"]) and not HomeDay.has_promised(firm, "password"):
		HomeClock.say(sim, out, texts["password_too"])
	var times: int = HomeClock.count(firm, "list_gone")
	if times > 0:
		HomeClock.say(sim, out, texts["list_once" if times == 1 else "list_more"], {"times": times})
	if HomeDay.has_promised(firm, "floor") and HomeWork.has_lost(firm, "floor"):
		HomeClock.say(sim, out, texts["floor_promised"])


# ---------------------------------------------------------------------------
# The pad

## "11½", from half hours.
static func figure(halves: int) -> String:
	@warning_ignore("integer_division")
	var whole: int = halves / 2
	return ("" if whole == 0 and halves > 0 else str(whole)) + ("½" if halves % 2 == 1 else "")


## "half an hour", "1 hour", "1½ hours".
static func time_text(halves: int) -> String:
	var texts: Dictionary = HomeDay.words("pad")
	return str(texts["half"]) if halves == 1 else str(texts["one"]) if halves == 2 else str(texts["hours"]).format({"count": figure(halves)})


static func lost_line(id: String, cost: int) -> String:
	var texts: Dictionary = HomeDay.words("pad")
	if cost == 0:
		return str(texts["lost"][id])
	return str(texts["line"]).format({"hours": _capital(time_text(cost)), "text": texts["lost"][id]})


static func _capital(text: String) -> String:
	return text.left(1).to_upper() + text.substr(1)


## Our own price for one house, in half hours, or -1 when no hours were written. It was for three of them.
static func price_halves(firm: Firm) -> int:
	var lines: Dictionary = firm.spring.envelope["lines"]
	return roundi(int(lines["hours"]) * 2.0 / Standard.order().size()) if lines.has("hours") else -1


## Line by line: the price from January and what it took, one line for each thing that made the difference, and what the price had left. No sum, and no word about it.
static func pad(sim: NetworkSim) -> Array:
	var firm: Firm = sim.firm
	var its: Dictionary = HomeDay.of(firm)
	if HomeDay.is_all_jockes(firm):
		return []      # nobody of ours has been there to write one
	var texts: Dictionary = HomeDay.words("pad")
	var price: int = price_halves(firm)
	var numbers: Dictionary = {"took": figure(int(its["took"])) if price >= 0 else time_text(int(its["took"])), "all": int((firm.spring.envelope["lines"] as Dictionary).get("hours", 0)), "each": figure(price)}
	var out: Array = [str(texts["price" if price >= 0 else "no_price"]).format(numbers)]
	var sums: Dictionary = {}
	for one: Dictionary in its["lost"]:
		sums[one["id"]] = int(sums.get(one["id"], 0)) + int(one["halves"])
	for id: String in sums:
		out.append(lost_line(id, sums[id]))
	var times: int = HomeClock.count(firm, "list_gone")
	if times > 0:
		out.append(str(texts["lost"]["list_once" if times == 1 else "list_more"]).format({"times": times}))
	if int(its["missed"]) > 0:
		out.append(str(texts["lost"]["missed"]))
	if not (its["left"] as Array).is_empty():
		out.append(str(texts["lost"]["jocke"]).format({"date": SpringJob._date(jocke_day(firm))}))
	if price > int(its["took"]):
		out.append(str(texts["more"]).format({"hours": time_text(price - int(its["took"]))}))
	return out


## The day Jocke does what is left. When nobody has come for the second time it is that day itself which is kept: see HomeDay.new_day().
static func jocke_day(firm: Firm) -> int:
	var its: Dictionary = HomeDay.of(firm)
	if str(its["stage"]) in [HomeDay.WAITING, HomeDay.OVER] and int(its["missed"]) >= int(HomeDay.value("missed_most")):
		return int(its["day"])
	return GameDate.working_day_from(int(HomeDay.of(firm)["day"]) + 1)


## What is paid once goes out by itself with the month.
static func money(firm: Firm) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not HomeDay.is_over(firm) or int(HomeDay.of(firm)["billed"]) >= 0 or int(GameDate.of(firm.day)["day"]) != int(firm.isp_value("bill_day")):
		return out
	HomeDay.of(firm)["billed"] = firm.day
	var once: int = int(firm.spring.envelope["once"])
	if once > 0:
		firm._write(once, str(HomeDay.words("book")), Firm.ONCE, str((Staff.file()["book"] as Dictionary)["work"]))
		out.append({"type": "home_paid", "day": firm.day, "amount": once})
	return out


# ---------------------------------------------------------------------------

## How the first home is done, for whoever writes "how we do it": the router's address outside and number inside, what it lends, the visitors' network and where it
## goes, and the two doors. "" stands for what is done in some other way than with the router we brought.
static func how_it_is(sim: NetworkSim) -> Dictionary:
	var out: Dictionary = {"address": "", "number": "", "lends": "", "visitors": "", "alarm": "", "lift": ""}
	var box: NetworkSim.SimDevice = sim.dev(HomeWork.THINGS["box"])
	var outside: int = sim.port_address(box.id + "/" + NetworkSim.WAN)
	if not box.present or outside < 0:
		return out
	out["address"] = Ip.to_text(outside)
	out["number"] = Ip.to_text(box.nets[0].ip)
	if box.nets[0].dhcp_on:
		out["lends"] = {"first": Ip.to_text(box.nets[0].dhcp_first), "last": Ip.to_text(box.nets[0].dhcp_last)}
	var phone: int = SiteCheck._address(sim.dev(HomeWork.PHONE))
	for net: RouterNet in box.nets.slice(1):
		if phone >= 0 and (phone & net.mask) == (net.ip & net.mask):
			var peer: String = sim.peer_of(HomeWork.THINGS["air"] + "/lan1")
			out["visitors"] = {"number": Ip.to_text(net.ip), "tag": net.tag, "port": "" if peer == "" else sim.device_name(sim.device_of(peer)) + ", " + sim.port_label(sim.dev(sim.device_of(peer)), sim.port_name_of(peer)),
					"hole": sim.port_name_of(peer) if sim.device_of(peer) == HomeWork.NEW else net.port}
	for what: String in ["alarm", "lift"]:
		for rule: Dictionary in Standard.rules_for(sim, HomeDay.place(), what):
			out[what] = str(rule["to_ip"])
	return out


## What can be done in a moment now: [{"id", "why", "code"}].
static func moments(sim: NetworkSim) -> Array:
	var out: Array = []
	for what: String in MOMENTS:
		if is_offered(sim, what):
			var why: Dictionary = check_moment(sim, what)
			out.append({"id": what, "why": "" if bool(why["ok"]) else str(why["text"]), "code": str(why["code"])})
	return out
