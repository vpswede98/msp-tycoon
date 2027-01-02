class_name MarchPaper
extends RefCounted
## All that March asks of the paper with how we do it, and of the homes that were set up with it: see Standard and StandardRun. Nothing else in March reads them.
## Which homes count is asked in places() alone. Barometerboden's machines are not set up with a paper yet, so whoever has the shop first has no such places.

const S := preload("res://sim/standard.gd")
const ALARM := "alarm"
## What somebody would do instead, for each line that does not hold.
const SUGGESTS: Dictionary = {"outside": "look", "inside": "look", "visitors": "look", "apart": "same", "alarm": "look", "lift": "look"}

## A line that is the same everywhere and is wrong here, one that is crossed out and is needed here, one that asks somebody who should not decide it, and one that
## is right and that nobody can say why it is there.
const WRONG := "wrong"
const CROSSED := "crossed"
const ASKS := "asks"
const WHY := "why"


## The homes that were set up with it and where the alarm centre got in on the day March began. The first is the one the paper was written from.
static func places(sim: NetworkSim) -> Array:
	if sim.firm.spring.first == "shop" or not sim.firm.standard.is_on():
		return []
	return S.order().filter(func(site: String) -> bool: return is_quiet(sim, site))


static func has_paper(firm: Firm) -> bool:
	return firm.standard.is_on() and firm.standard.version() > 0


## The paper is about to be written, or somebody is at one of the homes with it, and is not disturbed.
static func is_busy(firm: Firm) -> bool:
	if firm.standard.is_on() and firm.standard.at != "" or SpringDays.paper_day(firm, firm.day) >= 0:
		return true
	return StandardDay.is_on(firm) and not StandardDay.is_over(firm)


## Where the paper goes next: a home nobody has been to, or else the last one, where somebody goes through it line by line.
static func third(sim: NetworkSim) -> String:
	for site: String in S.order().slice(1):
		if not has_been(sim, site):
			return site
	return str(S.order()[-1])


static func has_been(sim: NetworkSim, site: String) -> bool:
	var its: Dictionary = sim.firm.standard.places[site]
	return int(its["version"]) > 0 or bool(its["hand"]) or S.works(sim, site)


static func is_quiet(sim: NetworkSim, site: String) -> bool:
	return way_in(sim, site).is_empty()


## How it goes when the alarm centre tries to get in there, for the page that shows why. {} when it gets in.
static func way_in(sim: NetworkSim, site: String) -> Dictionary:
	for check: Dictionary in S.checks(sim, site):
		if str(check["id"]) == ALARM:
			return {} if bool(check["ok"]) else check["result"]
	return {}


## The number the alarm centre had when the paper was written, whatever it has now.
static func old_number() -> String:
	for host: Dictionary in OutWork.read_file(NetworkSim.INTERNET_PATH)["hosts"]:
		if NetworkSim.HOST_PREFIX + str(host["id"]) == str(S.file()["outsiders"][ALARM]):
			return str(host["ip"])
	return ""


static func new_number() -> String:
	return str(S.file()["moves"][ALARM]["to"])


static func port() -> int:
	return int(S.file()["ports"][ALARM])


## Everybody outside is where they are from this day on. No setting of the player's is touched.
static func move_to(sim: NetworkSim, number: String) -> void:
	var host: NetworkSim.SimDevice = sim._outside.get(str(S.file()["outsiders"][ALARM]), null) as NetworkSim.SimDevice
	if host == null or SiteCheck._address(host) == Ip.parse(number):
		return
	(host.ports["eth0"] as NetworkSim.SimPort).ip = Ip.parse(number)
	sim._site_found = {}


## These numbers get in to the alarm box, and those that the paper let in before do not. Whatever else stands in the router stays there.
static func let_in(sim: NetworkSim, site: String, numbers: Array) -> void:
	var box: String = S.thing(sim, site, "box")
	var before: Array = S.rules_for(sim, site, ALARM)
	var to: String = str(before[0]["to_ip"]) if not before.is_empty() else Ip.to_text(S.address(sim, S.thing(sim, site, ALARM)))
	StandardRun._as_somebody(sim, site, func() -> void:
		for rule: Dictionary in before:
			StandardRun._act(sim, RemoveRuleCommand.new(box, int(rule["id"])))
		for number: String in numbers:
			StandardRun._act(sim, AddRuleCommand.new(box, {"action": FirewallRule.ALLOW, "from": number, "outside": 1, "proto": "tcp", "port": port(), "to_ip": to})))
	sim._site_found = {}


## The numbers a router lets in as the alarm centre, for whoever looks whether it says what the paper says.
static func lets_in(sim: NetworkSim, site: String) -> Array:
	return S.rules_for(sim, site, ALARM).map(func(rule: Dictionary) -> String: return str(rule["from"]))


## Whether the alarm centre would get in there from its new number, whoever wrote the rule and however. What stands in the router decides it, the first rule that fits.
static func is_ready(sim: NetworkSim, site: String) -> bool:
	var gate: NetworkSim.SimDevice = sim.dev(S.thing(sim, site, "box"))
	var rule: Dictionary = FirewallRule.deciding(gate.rules, new_number(), 1, "tcp", port())
	return not rule.is_empty() and str(rule["action"]) == FirewallRule.ALLOW and Ip.parse(str(rule["to_ip"])) == S.address(sim, S.thing(sim, site, ALARM))


# ---------------------------------------------------------------------------
# Whether a line holds

## Whether this line, done this way, is right in this home. What stands there decides it.
static func holds(sim: NetworkSim, site: String, line: String, how: String) -> bool:
	var with: Dictionary = S.values(sim)
	if line == "apart":
		return how == S.SAME or how == S.LOOK and str(S.file()["wishes"][site]) == "shut"
	if line == "lift" and (how == S.LEAVE or how == S.SAME and int(with["lift"]) == 0):
		return not sim.has_device(S.thing(sim, site, "lift"))
	if how != S.SAME:
		return how == S.LOOK
	match line:
		"outside":
			return str(sim.firm.lines[site]["ip"]) == str(with["wan"])
		"inside":
			return _in_the_way(sim, site, with) == ""
		"visitors":
			return _hole(sim, site) == str(int(with["hole"])) if str(with["port"]) == "" else _sits_in(sim, site, with) in ["", S.thing(sim, site, "air")]
	var there: int = S.address(sim, S.thing(sim, site, line))
	return there >= 0 and Ip.to_text(there) == "%s.%d" % [with["net"], int(with[line])]


## In all the homes the paper is taken to. The first one is where it was written.
static func holds_everywhere(sim: NetworkSim, line: String, how: String) -> bool:
	return S.order().slice(1).all(func(site: String) -> bool: return holds(sim, site, line, how))


## Whether what was asked about is right as the paper has it now. The number of the visitors' network is the same in every home, so when only that was asked,
## it is enough that the line is right where he stands: what he has not seen he does not judge.
static func is_right(sim: NetworkSim, asked: Dictionary, how: String) -> bool:
	if str(asked["kind"]) == WHY:
		return holds(sim, str(asked["place"]), str(asked["line"]), how)
	return holds_everywhere(sim, str(asked["line"]), how)


## The thing that has a number typed in which the router would lend to somebody else, or "".
static func _in_the_way(sim: NetworkSim, site: String, with: Dictionary) -> String:
	var found: Array = S.free_range(sim, site, with)["in_the_way"]
	return "" if found.is_empty() else str(found[0])


## The hole in the switch where the visitors' box sits, "" when the switch has no settings or the box sits somewhere else.
static func _hole(sim: NetworkSim, site: String) -> String:
	var switch: String = S.thing(sim, site, "switch")
	var where: String = sim.peer_of(S.thing(sim, site, "air") + "/lan1")
	return sim.port_name_of(where) if sim.dev(switch).managed and sim.device_of(where) == switch else ""


## What sits in the port of the router that the paper names for the visitors, or "".
static func _sits_in(sim: NetworkSim, site: String, with: Dictionary) -> String:
	return sim.device_of(str(Wires.far_end(sim, S.thing(sim, site, "box") + "/" + str(with["port"]))["port"]))


static func _with_number(sim: NetworkSim, site: String, number: String) -> String:
	for info: Dictionary in sim.site_info(site)["devices"]:
		if str(info["kind"]) == "pc" and not sim.dev(str(info["id"])).auto and Ip.to_text(S.address(sim, str(info["id"]))) == number:
			return S._named(str(info["id"]))
	return ""


# ---------------------------------------------------------------------------
# What somebody who has to do as it says would ask

## The first line that is the same everywhere and wrong here. After that the first that is crossed out and needed, then one that asks somebody who should not
## decide it, and when every line holds, one that is right and that nobody can say why it is there: {"line", "kind", "says": key of the words, "values"}.
static func question(sim: NetworkSim, site: String, paper: Dictionary) -> Dictionary:
	for line: String in S.LINES:
		if str(paper[line]) == S.SAME and not holds(sim, site, line, S.SAME):
			return _asked(sim, site, line, WRONG)
	for line: String in S.LINES:
		if str(paper[line]) == S.LEAVE and not holds(sim, site, line, S.LEAVE):
			return _asked(sim, site, line, CROSSED)
	if not holds(sim, site, "apart", str(paper["apart"])):
		return _asked(sim, site, "apart", ASKS)
	return _asked(sim, site, "visitors" if int(S.values(sim)["tag"]) > 0 else "apart", WHY)


static func _asked(sim: NetworkSim, site: String, line: String, kind: String) -> Dictionary:
	var with: Dictionary = S.values(sim)
	var values: Dictionary = {"n": S.LINES.find(line) + 1, "tag": with["tag"], "place": Sites.called(sim, site)}
	var says: String = "why_apart" if kind == WHY and line == "apart" else kind
	var sits: String = sim.peer_of(S.thing(sim, site, "air") + "/lan1")
	if kind == WHY and line == "visitors" and str(with["port"]) == "":
		# The line is about a switch. An old one has no settings, and then the cable goes in the router, or is there already.
		if sits != "" and sim.device_of(sits) == S.thing(sim, site, "box"):
			says = "why_moved"
			values["port"] = "LAN " + sim.port_name_of(sits).trim_prefix("lan")
		elif not sim.dev(S.thing(sim, site, "switch")).managed:
			says = "why_plain"
	if kind == WRONG:
		says = line
		match line:
			"outside":
				values.merge({"value": with["wan"], "there": sim.firm.lines[site]["ip"]})
			"inside":
				var thing: String = _in_the_way(sim, site, with)
				values.merge({"value": "%d to %d" % [with["first"], with["last"]], "thing": S._named(thing), "there": Ip.to_text(S.address(sim, thing))})
			"visitors":
				values.merge({"value": with["hole"], "there": sim.port_name_of(sim.peer_of(S.thing(sim, site, "air") + "/lan1"))})
				if str(with["port"]) != "":
					says = "visitors_port"
					values.merge({"value": "LAN " + str(with["port"]).trim_prefix("lan"), "there": S._named(_sits_in(sim, site, with))}, true)
				elif not sim.dev(S.thing(sim, site, "switch")).managed:
					says = "visitors_plain"
			_:
				var number: String = "%s.%d" % [with["net"], int(with[line])]
				var there: int = S.address(sim, S.thing(sim, site, line)) if sim.has_device(S.thing(sim, site, line)) else -1
				values.merge({"value": number, "there": Ip.to_text(there) if there >= 0 else "", "thing": _with_number(sim, site, number)})
				if there < 0:
					says += "_none"
				if str(values["thing"]) != "":
					says += "_other"
	return {"line": line, "kind": kind, "says": says, "values": values}


# ---------------------------------------------------------------------------
# What becomes of it

static func now(firm: Firm, line: String) -> String:
	return str(firm.standard.papers[-1][line])


## The line says something else from now on, or the same with a word beside it. Returns the number of the paper.
static func change(firm: Firm, line: String, how: String) -> int:
	var paper: Dictionary = (firm.standard.papers[-1] as Dictionary).duplicate()
	paper[line] = how
	firm.standard.write(paper)
	return firm.standard.version()


## The same lines on a new paper, when something that is no choice has been changed on it.
static func write_again(firm: Firm) -> int:
	if has_paper(firm):
		firm.standard.write(firm.standard.papers[-1])
	return firm.standard.version()


## It is done there as the paper says. What does not hold is looked up on the spot, and the reply says whether anything had to be.
static func do_it(sim: NetworkSim, site: String) -> bool:
	var went_well: bool = true
	if not S.works(sim, site):
		StandardRun.visit(sim, site)
		went_well = S.works(sim, site)
	if not went_well:
		var with: Dictionary = S.values(sim)
		StandardRun._as_somebody(sim, site, func() -> void:
			for line: String in S.LINES:
				StandardRun._do(sim, site, line, str(SUGGESTS[line]), with))
		sim._site_found = {}
		var its: Dictionary = sim.firm.standard.places[site]
		its["refused"] = []
		its["left"] = []
	return went_well
