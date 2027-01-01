class_name Standard
extends RefCounted
## "How we do it": one home works, a paper says how it was done, and somebody else does it at two more homes with nothing but the paper. What
## goes wrong there follows from what the paper says and from what stands there. Nothing is decided by chance, and no number is wrong in itself.
##
## This class holds the state and judges the homes. What is done with the paper, line by line, is in net/standard_run.gd, since it is done with
## the same commands as the player's. The words, the drawings and the hours are in data/standard.json, the homes in data/standard_sites.json.
##
## The player is told of "how we do it" and of "the paper", never of a standard.

const PATH := "res://data/standard.json"
const SITES_PATH := "res://data/standard_sites.json"
## What data/internet.json calls the ones outside that belong to this: the alarm centre and the lift firm.
const PART := "standard"

## The lines of the paper, in the order they are done.
const LINES: PackedStringArray = ["outside", "inside", "visitors", "apart", "alarm", "lift"]
## The same everywhere, look it up at each place, leave it out.
const SAME := "same"
const LOOK := "look"
const LEAVE := "leave"
const CHOICES: PackedStringArray = ["same", "look", "leave"]

## Who goes, when it is the player: there, and home again.
const SELF := "self"
const BACK := "back"

## This save may try it although "open_standard" is off.
var trial: bool = false
## Every paper that has been written out: {line: choice}. The last one counts, and its number is its place here.
var papers: Array = []
## How each home was done: see blank(). Empty before any of this has begun.
var places: Dictionary = {}
## The home the player is at to do it by hand, or "", and how it was when they came there.
var at: String = ""
var came_to: String = ""
## The day of it in the story: see StandardDay.blank(). Empty while the paper is only tried, and then not in a save either.
var story: Dictionary = {}


## Whether anything of this comes at all: "open_standard" in data/site_work.json. A test can say otherwise, as with OutWork.forced.
static var forced: int = -1


static func is_open() -> bool:
	return forced == 1 if forced != -1 else bool(OutWork.read_file(OutWork.PATH).get("open_standard", false))


static func file() -> Dictionary:
	return OutWork.read_file(PATH)


## The three homes. The first one works from the start, and is the one the paper is written from.
static func order() -> Array:
	return file()["order"] as Array


static func is_place(site: String) -> bool:
	return order().has(site)


## Who goes there with the paper.
static func who() -> String:
	return str(file()["who"])


func is_on() -> bool:
	return not places.is_empty()


## Something of it can be seen and done.
func is_shown() -> bool:
	return is_on() and (trial or is_open() or not story.is_empty() and SpringJob.is_open())


## "halves" is the time it has taken in half hours. "version" is the paper that was there last, 0 for none, and "choices" what it said. "refused"
## are the lines that did not go in, and "left" the ones there was no time for. "hand" is true when the player was the last one there. "tells" is
## what was told about it: [{"id", "values"}].
static func blank() -> Dictionary:
	return {"version": 0, "choices": {}, "refused": [], "left": [], "halves": 0, "hand": false, "tells": []}


func reset() -> void:
	var fresh := Standard.new()
	for key: String in to_save():
		set(key, fresh.get(key))
	story = {}


func to_save() -> Dictionary:
	var out: Dictionary = {"trial": trial, "papers": papers.duplicate(true), "places": places.duplicate(true), "at": at, "came_to": came_to}
	if not story.is_empty():
		out["story"] = story.duplicate(true)
	return out


## Take over what to_save() gave. Returns false, with nothing changed, when it cannot be used.
func load_save(data: Dictionary) -> bool:
	var shape: Dictionary = to_save()
	var usable: Dictionary = {}
	for key: String in shape:
		usable[key] = ClinicJob.whole(data.get(key, null))
		if not ClinicJob.is_like(usable[key], shape[key]):
			return false
	if not (usable["papers"] as Array).all(func(paper: Variant) -> bool: return is_paper(paper)):
		return false
	var homes: Dictionary = usable["places"]
	if homes.size() != order().size() or not order().all(func(site: Variant) -> bool: return homes.has(site)):
		return false
	for site: String in homes:
		if homes[site] is Dictionary and not (homes[site] as Dictionary).has("left"):
			homes[site]["left"] = []  # from before a visit had an end
		if not homes[site] is Dictionary or not _is_sound(homes[site] as Dictionary, (usable["papers"] as Array).size()):
			return false
	if str(usable["at"]) != "" and not order().slice(1).has(str(usable["at"])):
		return false
	var day_of_it: Variant = ClinicJob.whole(data.get("story", {}))
	if not StandardDay.is_sound(day_of_it, homes):
		return false
	for key: String in usable:
		set(key, usable[key])
	story = day_of_it
	return true


static func _is_sound(its: Dictionary, papers_written: int) -> bool:
	var pattern: Dictionary = blank()
	for key: String in pattern:
		if not ClinicJob.is_like(its.get(key, null), pattern[key]):
			return false
	var with: int = int(its["version"])
	if int(its["halves"]) < 0 or with < 0 or with > papers_written or (with == 0) != (its["choices"] as Dictionary).is_empty():
		return false
	if with > 0 and not is_paper(its["choices"]) or with == 0 and not (its["left"] as Array).is_empty():
		return false
	if not ((its["refused"] as Array) + (its["left"] as Array)).all(func(line: Variant) -> bool: return line is String and LINES.has(line)):
		return false
	return (its["tells"] as Array).all(func(one: Variant) -> bool:
		return one is Dictionary and (one as Dictionary).get("id", null) is String and (file()["tells"] as Dictionary).has(one["id"]) and (one as Dictionary).get("values", null) is Dictionary)


## Every line has one of the three, and nothing else is on it.
static func is_paper(raw: Variant) -> bool:
	if not raw is Dictionary or (raw as Dictionary).size() != LINES.size():
		return false
	return Array(LINES).all(func(line: String) -> bool: return (raw as Dictionary).get(line, null) is String and CHOICES.has(str(raw[line])))


# ---------------------------------------------------------------------------
# What the paper says

## The number of the paper that counts now, or 0.
func version() -> int:
	return papers.size()


## A paper that nobody has taken anywhere can be written over. One that has been somewhere is followed by the next.
func next_version() -> int:
	return maxi(1, version()) if not _has_been_out() else version() + 1


func _has_been_out() -> bool:
	return places.values().any(func(its: Dictionary) -> bool: return version() > 0 and int(its["version"]) == version())


func write(lines: Dictionary) -> void:
	if version() > 0 and not _has_been_out():
		papers.pop_back()
	papers.append(lines.duplicate())


func due(site: String) -> Array:
	return due_with(places[site], papers[-1])


## What of a paper is done on the next visit to a home: all of it the first time, and after that what says something else now, what did not go
## in, what there was no time for, and what stands on something that is done again.
static func due_with(its: Dictionary, paper: Dictionary) -> Array:
	var out: Array = []
	for line: String in LINES:
		if int(its["version"]) == 0 or str(its["choices"][line]) != str(paper.get(line, "")) or (its["refused"] as Array).has(line) or (its["left"] as Array).has(line) \
				or (line == "apart" and out.has("visitors")):
			out.append(line)
	return out


## What a line takes at the place, in half hours. Only what is looked up there takes time that counts.
static func price(how: String) -> int:
	return int(file()["hours"]["look"]) if how == LOOK else 0


## What a visit with these lines of a paper takes, there and back and trying it included, when nobody wants the office back before that.
static func takes(paper: Dictionary, lines: Array) -> int:
	var out: int = int(file()["hours"]["visit"])
	for line: String in lines:
		out += price(str(paper.get(line, "")))
	return out


## They want their office back after so many half hours.
static func day() -> int:
	return int(file()["hours"]["day"])


## The id of a thing in a home, by what it is there for: "box", "switch", "alarm".
static func thing(sim: NetworkSim, site: String, what: String) -> String:
	return str(sim.site_info(site)["line"]["box"]).trim_suffix("fibre") + what


static func address(sim: NetworkSim, device_id: String) -> int:
	return SiteCheck._address(sim.dev(device_id)) if sim.has_device(device_id) else -1


## What the numbers on the paper are: the player's own, read off the first home as it stands, or those of data/standard.json when the player's way can't be written
## down. See StandardWay.read().
static func values(sim: NetworkSim) -> Dictionary:
	return StandardWay.read(sim, order()[0]) if str(sim.firm.standard.story.get("plain", "")) == "" else StandardWay.plain()


static func _last_part(ip: int) -> int:
	return ip & 255


## The address somebody outside has: the alarm centre's or the lift firm's.
static func outsider(sim: NetworkSim, what: String) -> int:
	return SiteCheck._address(sim._outside[str(file()["outsiders"][what])] as NetworkSim.SimDevice)


## The openings in a home's router that are for them.
static func rules_for(sim: NetworkSim, site: String, what: String) -> Array:
	var theirs: Array = [outsider(sim, what)] + (March.known_numbers(sim.firm).map(Ip.parse) if what == MarchPaper.ALARM else [])
	return sim.dev(thing(sim, site, "box")).rules.filter(func(rule: Dictionary) -> bool: return theirs.has(Ip.parse(str(rule["from"]))))


## The numbers the paper has for them. Somebody outside can have moved since it was written.
static func on_paper(sim: NetworkSim, what: String) -> Array:
	var typed: Array = March.on_paper(sim.firm) if what == MarchPaper.ALARM else []
	return typed if not typed.is_empty() else [Ip.to_text(outsider(sim, what))]


## The longest run of numbers without anything typed in it, inside of what the first home lends: {"first", "last", "in_the_way": the things that were}.
static func free_range(sim: NetworkSim, site: String, network: Dictionary) -> Dictionary:
	var typed: Dictionary = {}
	for info: Dictionary in sim.site_info(site)["devices"]:
		var device: NetworkSim.SimDevice = sim.dev(str(info["id"]))
		var ip: int = SiteCheck._address(device)
		if device.kind == "pc" and not device.auto and ip >= 0 and Ip.to_text(ip).get_basename() == str(network["net"]):
			typed[_last_part(ip)] = device.id
	var out: Dictionary = {"first": 0, "last": -1, "in_the_way": []}
	var from: int = int(network["first"])
	for number: int in range(int(network["first"]), int(network["last"]) + 2):
		if number <= int(network["last"]) and not typed.has(number):
			continue
		if number - 1 - from > int(out["last"]) - int(out["first"]):
			out["first"] = from
			out["last"] = number - 1
		if typed.has(number):
			(out["in_the_way"] as Array).append(typed[number])
		from = number + 1
	return out


# ---------------------------------------------------------------------------
# Whether a home does what it should

## Everything a home has to do: [{"id", "ok", "result": the way it went when it does not}]. It is asked of the network each time something has
## changed, and nothing else decides it.
static func checks(sim: NetworkSim, site: String) -> Array:
	var key: String = "paper:" + site
	if not sim._site_found.has(key):
		sim._site_found[key] = _judge(sim, site)
	return sim._site_found[key] as Array


static func works(sim: NetworkSim, site: String) -> bool:
	return checks(sim, site).all(func(one: Dictionary) -> bool: return bool(one["ok"]))


static func _judge(sim: NetworkSim, site: String) -> Array:
	var out: Array = []
	var needs: Dictionary = {}
	for need: Dictionary in sim.site_info(site)["needs"]:
		needs[str(need["id"])] = need
	for check: Dictionary in file()["checks"]:
		var id: String = check["id"]
		var result: Dictionary = {}
		if id == "apart":
			result = _reached_by_visitors(sim, site)
		elif id == "nobody":
			var got_in: Array = intruders(sim, site)
			result = {} if got_in.is_empty() else _got_in(got_in[0]["result"], str(got_in[0]["from"]) if str(got_in[0]["from"]) != "" else "other", str(got_in[0]["to"]))
		elif not (check["needs"] as Array).any(func(need: String) -> bool: return needs.has(need)):
			continue  # there is no lift
		else:
			for need: String in check["needs"]:
				var tried: Dictionary = SiteCheck.trace(sim, site, need)
				# Somebody can get in with the right number for the thing and end up in another house.
				if str(tried["code"]) != "OK" or (needs[need] as Dictionary).has("to") and ended_at(tried) != str(needs[need]["to"]):
					result = _from_outside(sim, site, needs[need], tried).merged({"need": need})
					break
			if id == "lift" and not result.is_empty() and site == HomeDay.place() and HomeDay.is_on(sim.firm) and not HomeDay.has_promised(sim.firm, "lift"):
				continue  # nobody has asked for that there
		out.append({"id": id, "ok": result.is_empty(), "result": result})
	return out


## A way in for somebody it isn't for. That it is open is what is wrong, and "got_in" says who gets in where. See TraceSheet.
static func _got_in(result: Dictionary, how: String, to: String) -> Dictionary:
	return result.merged({"got_in": str(file()["got_in"][how]).format({"thing": _named(to)})})


## Whoever comes from outside knows nothing but the home's own number on the internet. That is the way to look at, also when nothing is open.
static func _from_outside(sim: NetworkSim, site: String, need: Dictionary, tried: Dictionary) -> Dictionary:
	var outside: int = sim.port_address(thing(sim, site, "box") + "/" + NetworkSim.WAN)
	if not str(need["from"]).begins_with(NetworkSim.HOST_PREFIX) or outside < 0:
		return tried
	return sim.connect_port(str(need["from"]), outside, int(need["port"]))


static func ended_at(result: Dictionary) -> String:
	var way: Array = result.get("forward", []) as Array
	return "" if way.is_empty() else str(way[-1]["device"])


## What visitors get hold of, and shouldn't: the ids, the worst one first.
static func reached(sim: NetworkSim, site: String) -> Array:
	var got: Array = (sim.how_site(site)["reaches"] as Array).filter(func(one: Dictionary) -> bool: return bool(one["arrives"])).map(func(one: Dictionary) -> String: return str(one["to"]))
	return (sim.site_info(site)["own"] as Array).filter(func(id: Variant) -> bool: return got.has(id))


static func _reached_by_visitors(sim: NetworkSim, site: String) -> Dictionary:
	var got: Array = reached(sim, site)
	if got.is_empty():
		return {}
	var to: NetworkSim.SimDevice = sim.dev(str(got[0]))
	var phone: String = thing(sim, site, "phone")
	var result: Dictionary = sim.ping(phone, SiteCheck._address(to)) if to.listens.is_empty() else sim.connect_port(phone, SiteCheck._address(to), int(to.listens[0]["port"]))
	if str(result["code"]) == "OK":
		return _got_in(result, "apart", to.id)
	# They have other numbers and the same cables, or only the answer is lost. This try stopped, and it is open all the same.
	var reach: Dictionary = (sim.how_site(site)["reaches"] as Array).filter(func(one: Dictionary) -> bool: return str(one["to"]) == to.id)[0]
	return _got_in(result, str({"SAME_CABLES_AS_GUEST": "cables", "ARRIVES_WITHOUT_ANSWER": "no_answer"}.get(str(reach["code"]), "apart")), to.id)


## Whoever gets in from outside to something that is not for them: [{"from", "to", "result"}]. The alarm centre is for the alarm box and the
## lift firm for the lift. `door` is the router they come to.
static func intruders(sim: NetworkSim, site: String, door: String = "box") -> Array:
	var out: Array = []
	var box: NetworkSim.SimDevice = sim.dev(thing(sim, site, door))
	var outside: int = sim.port_address(box.id + "/" + NetworkSim.WAN)
	if outside < 0:
		return out
	var hosts: Dictionary = {"": NetworkSim.HOST_PREFIX + "unknown"}
	hosts.merge(file()["outsiders"] as Dictionary)
	var asked: Dictionary = {}
	for rule: Dictionary in box.rules:
		var ports: Array = [int(rule["port"])] if int(rule["port"]) > 0 else _ports_there(sim, site)
		for port: int in ports:
			var proto: String = "tcp" if str(rule["proto"]) == NetworkSim.ANY else str(rule["proto"])
			for what: String in hosts:
				var key: String = "%s %s %d" % [what, proto, port]
				if asked.has(key):
					continue
				asked[key] = true
				var result: Dictionary = sim.connect_port(str(hosts[what]), outside, port, proto)
				var to: String = ended_at(result)
				if str(result["code"]) == "OK" and sim.site_of(to) == site and (what == "" or to != thing(sim, site, what)):
					out.append({"from": what, "to": to, "result": result})
	return out


static func _ports_there(sim: NetworkSim, site: String) -> Array:
	var out: Array = []
	for info: Dictionary in sim.site_info(site)["devices"]:
		for service: Dictionary in info.get("listens", []) as Array:
			if not out.has(int(service["port"])):
				out.append(int(service["port"]))
	return out


# ---------------------------------------------------------------------------
# What was seen

## What somebody tells about a check that failed: {"id", "values"}. Every word of it can be seen on the spot.
static func saw(sim: NetworkSim, site: String, check: Dictionary, net_is_down: bool) -> Dictionary:
	var office: int = address(sim, thing(sim, site, "office"))
	match str(check["id"]):
		"net":
			var wan: int = sim.port_address(thing(sim, site, "box") + "/" + NetworkSim.WAN)
			if wan < 0:
				return _tell("saw_net_empty")
			if Ip.to_text(wan) == str(values(sim)["wan"]):
				return _tell("saw_net_wrong", {"value": Ip.to_text(wan)})
			return _tell("saw_net", {"thing": _what("office" if str(check["result"]["need"]) == "office_net" else "day")})
		"medicine", "print":
			var to: String = thing(sim, site, str(check["id"]))
			var twin: String = _twin(sim, site, to)
			if twin != "":
				return _tell("saw_%s_two" % check["id"], {"thing": twin, "value": Ip.to_text(address(sim, to))})
			if office >= 0 and Ip.to_text(office).get_basename() != Ip.to_text(address(sim, to)).get_basename():
				return _tell("saw_%s_apart" % check["id"], {"from": Ip.to_text(office), "to": Ip.to_text(address(sim, to))})
		"alarm":
			var open: Array = rules_for(sim, site, "alarm")
			if open.is_empty():
				return _tell("saw_alarm_none")
			if not open.any(func(rule: Dictionary) -> bool: return Ip.parse(str(rule["from"])) == outsider(sim, "alarm")):
				return _tell("saw_alarm_moved", {"value": " and ".join(PackedStringArray(open.map(func(rule: Dictionary) -> String: return str(rule["from"]))))})
			for info: Dictionary in sim.site_info(site)["devices"]:
				if str(info["id"]) != thing(sim, site, "alarm") and address(sim, str(info["id"])) == Ip.parse(str(open[0]["to_ip"])):
					return _tell("saw_alarm_other", {"thing": _named(info["id"])})
		"phone":
			return _tell("saw_phone_either" if net_is_down else "saw_phone")
		"apart":
			return _tell("saw_apart", {"thing": _named(reached(sim, site)[0])})
		"nobody":
			var got_in: Dictionary = intruders(sim, site)[0]
			return _tell({"alarm": "saw_nobody_alarm", "lift": "saw_nobody"}.get(str(got_in["from"]), "saw_nobody_other"), {"thing": _named(got_in["to"])})
	return _tell("saw_" + str(check["id"]))


static func _tell(id: String, with: Dictionary = {}) -> Dictionary:
	return {"id": id, "values": with}


static func _what(what: String) -> String:
	return str(file()["things"][what])


## "alarm box" for "hb_alarm".
static func _named(device_id: String) -> String:
	return str(file()["things"][device_id.get_slice("_", 1)])


## Another thing in the same home that has the same number, or "".
static func _twin(sim: NetworkSim, site: String, device_id: String) -> String:
	for info: Dictionary in sim.site_info(site)["devices"]:
		if str(info["id"]) != device_id and str(info["kind"]) == "pc" and address(sim, str(info["id"])) == address(sim, device_id):
			return _named(str(info["id"]))
	return ""


# ---------------------------------------------------------------------------

## For a save: the homes are there when this has begun, and only then. The first of them is there before that when we have done it with our own hands: see HomeDay.
static func fits(sim: NetworkSim) -> bool:
	if not order().all(func(site: String) -> bool: return Sites.is_known(sim, site) == (sim.firm.standard.is_on() or site == HomeDay.place() and HomeDay.is_on(sim.firm))):
		return false
	if sim.firm.standard.is_on():
		IspLines.add_more(sim, PART)
	return not sim.firm.standard.is_on() or order().all(func(site: String) -> bool: return sim.firm.lines.has(site))


## How a home is set, in one word: whether somebody has changed anything there.
static func how_set(sim: NetworkSim, site: String) -> String:
	var switch: NetworkSim.SimDevice = sim.dev(thing(sim, site, "switch"))
	var all: Array = [Sites.settings(sim.dev(thing(sim, site, "box"))), Sites.settings(sim.dev(thing(sim, site, "air"))), switch.vlans]
	for port_name: String in switch.port_order:
		all.append(sim._port_vlans(switch.ports[port_name] as NetworkSim.SimPort))
	for pair: String in cables_at(sim, site):
		all.append(pair)
	return JSON.stringify(all).md5_text()


## The cables of a home: ["a b"], in the same order whichever was put in first.
static func cables_at(sim: NetworkSim, site: String) -> Array:
	var out: Array = []
	for cable: Dictionary in sim._cables.values():
		if sim.site_of(sim.device_of(str(cable["a"]))) == site:
			var pair: Array = [str(cable["a"]), str(cable["b"])]
			pair.sort()
			out.append(" ".join(PackedStringArray(pair)))
	out.sort()
	return out


## "1, 2 and 5".
static func listed(numbers: Array) -> String:
	var words: PackedStringArray = PackedStringArray(numbers.map(func(one: int) -> String: return str(one)))
	if words.size() < 2:
		return "".join(words)
	return "%s %s %s" % [", ".join(words.slice(0, -1)), str(file()["sheet"]["and"]), words[-1]]


static func hours_text(halves: int) -> String:
	var words: Dictionary = file()["sheet"]
	@warning_ignore("integer_division")
	var whole: int = halves / 2
	if halves == 1:
		return str(words["half"])
	if halves % 2 == 1:
		return str(words["hours_half"]).format({"count": whole})
	return str(words["hours_one"]) if whole == 1 else str(words["hours"]).format({"count": whole})


## For the state, in words that can be shown as they are:
## {"who", "called", "version", "next", "paper": {line: choice}, "lines": [{"id", "before", "value", "after", "same", "look", "leave"}],
##  "places": [{"id", "name", "version", "choices", "refused", "left", "hand", "been", "works", "faults", "hours", "checks": [{"id", "text", "ok", "result"}], "tells": [text],
##       "drawing", "says": {thing: text}}],
##  "at", "hours", "over", "by_hand", "given": see given()}. A line has a "fact" when somebody who does it by hand has to know more than the line says.
static func snapshot(sim: NetworkSim) -> Dictionary:
	var standard: Standard = sim.firm.standard
	var called: String = StandardDay.called(sim.firm)
	var with: Dictionary = values(sim).merged({"who": called}).merged(given(sim))
	with["port"] = "LAN " + str(with["port"]).trim_prefix("lan")
	var texts_of: Dictionary = StandardDay.lines(sim)
	var out: Dictionary = {"who": StandardDay.goes(sim.firm), "called": called, "version": standard.version(), "next": standard.next_version(), "paper": {} if standard.papers.is_empty() else (standard.papers[-1] as Dictionary).duplicate(),
			"lines": [], "places": [], "at": standard.at, "hours": "", "over": true}
	for id: String in LINES:
		var line: Dictionary = {"id": id}
		for key: String in texts_of[id]:
			line[key] = str(texts_of[id][key]).format(with)
		(out["lines"] as Array).append(line)
	var halves: int = 0
	for site: String in order():
		var its: Dictionary = standard.places[site]
		var found: Array = checks(sim, site)
		var texts: Dictionary = {}
		for check: Dictionary in file()["checks"]:
			texts[str(check["id"])] = str(check["text"])
		var faults: int = found.filter(func(one: Dictionary) -> bool: return not bool(one["ok"])).size()
		var is_known: bool = site == order()[0] or int(its["version"]) > 0 or bool(its["hand"]) or standard.at == site
		(out["places"] as Array).append({"id": site, "name": Sites.called(sim, site), "version": its["version"], "choices": (its["choices"] as Dictionary).duplicate(), "refused": (its["refused"] as Array).duplicate(), "left": (its["left"] as Array).duplicate(),
				"hand": its["hand"], "been": is_known, "works": faults == 0, "faults": faults, "hours": hours_text(int(its["halves"])) if int(its["halves"]) > 0 else "",
				"checks": found.map(func(one: Dictionary) -> Dictionary: return {"id": one["id"], "text": texts[str(one["id"])], "ok": one["ok"], "result": (one["result"] as Dictionary).duplicate(true)}) if is_known else [],
				"tells": _told(its["tells"] as Array),
				"drawing": drawing(sim, site, is_known), "says": _says(sim, site)})
		halves += int(its["halves"])
		out["over"] = bool(out["over"]) and faults == 0
	out["hours"] = hours_text(halves) if halves > 0 else ""
	out["by_hand"] = hours_text(int(file()["hours"]["by_hand"]) * (order().size() - 1))
	out["given"] = given(sim)
	if March.is_asked(sim.firm):
		out["asked"] = March.asked_about(sim)
	if not standard.story.is_empty():
		out["story"] = StandardDay.snapshot(sim)
		out["places"][0]["plan"] = StandardWay.plan(sim, order()[0])["things"]  # where the player put them
		out["places"][0]["jockes"] = HomeDay.is_all_jockes(sim.firm)
		out["places"][0]["hours"] = hours_text(int(HomeDay.of(sim.firm)["took"])) if int(HomeDay.of(sim.firm)["took"]) > 0 else ""
	return out


## What was told, in as few pieces as it can be: how it went and what went the way the paper had it, then one for each thing that was different
## there, and last what came out of trying it all.
static func _told(tells: Array) -> Array:
	var first := PackedStringArray()
	var different: Array = []
	var last := PackedStringArray()
	var by: String = str(tells[0]["values"].get("by", "")) if not tells.is_empty() else ""
	for one: Dictionary in tells:
		var id: String = one["id"]
		var text: String = StandardDay.voice(by, StandardDay.told(by, id).format(one["values"]))
		if id.begins_with("saw_") or id.begins_with("tried") or id == "time":
			last.append(text)
		elif id.begins_with("look_") or id.begins_with("refused") or id == "no_visitors":
			different.append(text)
		else:
			first.append(text)
	return ([" ".join(first)] if not first.is_empty() else []) + different + ([" ".join(last)] if not last.is_empty() else [])


## What nobody has to find out: the same at every home, and written small on the paper.
static func given(sim: NetworkSim) -> Dictionary:
	return {"mask": str(file()["network"]["mask"]), "gateway": str(file()["network"]["gateway"]),
			"alarm_centre": " and ".join(PackedStringArray(on_paper(sim, "alarm"))), "alarm_port": int(file()["ports"]["alarm"]),
			"lift_firm": Ip.to_text(outsider(sim, "lift")), "lift_port": int(file()["ports"]["lift"])}


static func _says(sim: NetworkSim, site: String) -> Dictionary:
	var out: Dictionary = {}
	var things: Dictionary = StandardWay.plan(sim, site)["things"]
	for id: String in things:
		out[id] = str(things[id]["says"])
	return out


## The drawing of a home, in the shape CallLayout draws: see ZebCall.drawing(). Before anybody has been there it has the cables and no numbers.
static func drawing(sim: NetworkSim, site: String, is_known: bool) -> Dictionary:
	var plan: Dictionary = StandardWay.plan(sim, site)
	var out: Dictionary = {"id": site, "title": "%s, %s" % [Sites.called(sim, site), plan["door"]], "rooms": (plan["rooms"] as Array).duplicate(true), "things": [], "lines": [], "tried": []}
	for id: String in plan["things"]:
		var facts: Dictionary = plan["things"][id]
		var device: NetworkSim.SimDevice = sim.dev(id)
		var look: String = facts["look"]
		var ip: int = -1 if look == "switch" else SiteCheck._address(device)
		if look == "router":
			ip = device.nets[0].ip
		elif device.kind == "fibrebox":
			ip = -1
		# The visitors' box has a number of its own that nobody uses, and the fibre box has none.
		var says_number: bool = is_known and device.kind != "fibrebox" and not device.info.has("wireless_name") and look != "switch"
		var entry: Dictionary = {"id": id, "look": look, "gone": false, "room": facts["room"], "name": facts["name"], "at": facts["at"], "says": "", "ends": [], "air": device.info.has("wireless_name"), "his": false, "there": true,
				"address": {"known": says_number, "text": Ip.to_text(ip), "how": "typed" if device.kind == "pc" and not device.auto else "itself"}}
		if look == "router" and says_number:
			var net: RouterNet = device.nets[0]
			entry["lends"] = {"known": true, "text": "%s to %s" % [Ip.to_text(net.dhcp_first), Ip.to_text(net.dhcp_last)] if net.dhcp_on else ""}
		for port_name: String in device.port_order:
			var port_id: String = id + "/" + port_name
			if sim.is_wireless(port_id):
				continue
			var port: NetworkSim.SimPort = device.ports[port_name] as NetworkSim.SimPort
			var is_own: bool = is_known and (not port.trunk and port.vlan > 1 if look == "switch" else device.net_limit > 1 and ZebCall._net_at(device, port_id) >= 0)
			var other: String = StandardWay.peer(sim, port_id)
			(entry["ends"] as Array).append({"id": port_id, "name": port.label, "known": true, "to": other, "own": is_own, "lamp": ""})
			if other != "" and port_id < other:
				(out["lines"] as Array).append({"a": port_id, "b": other, "known": "told", "idea": false, "planned": false, "alone": false})
		(out["things"] as Array).append(entry)
	return out
