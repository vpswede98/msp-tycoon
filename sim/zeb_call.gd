class_name ZebCall
extends RefCounted
## Zeb on the phone from a customer. The player asks about what is on the drawing, and he looks, tries, and says what he sees. The
## player says what he should do, and he does it. What the drawing shows is only what he has told.
##
## Everything he answers is read from the network there. He knows no more than somebody who stands in front of it: a cable he
## has followed, a lamp, what a computer says about its address, whether something answers. What he does goes through ZebHands
## (net/zeb_hands.gd), with the same commands as the player's. All of this works on Zeb.call.
##
## A thing is what is drawn as one: a box, a computer, or the sockets in one room. An end is where a cable can go: a port, such as
## "f_box/lan2". Most things with one end can be named instead of it.

const INTERNET := "internet"
const CUSTOMER := "customer"
const PLACE := "place"
const YOU := "you"
const HIM := "zeb"
## Whether the network is there, or only a drawing of what it will be ("on_paper" in data/zeb_calls.json), or a drawing that he has
## taken with him and builds before he rings the next time. What is drawn is drawn in the network itself, and nobody can try it yet.
const BUILT := 0
const DRAWN := 1
const TAKEN := 2
## Everything that has one cable and is not a box.
const ENDS_THERE: PackedStringArray = ["pc", "card", "printer", "camera", "box", "phone"]

## {call: {device: [the things it is drawn as]}}. It stands in the file, so it is the same in every game.
static var _drawn_as: Dictionary[String, Dictionary] = {}


## The words of this call, with everything about the place.
static func about(sim: NetworkSim) -> Dictionary:
	return Zeb.info(str(sim.firm.zeb.call["id"]))


static func is_open(sim: NetworkSim) -> bool:
	return str(sim.firm.zeb.call.get("state", "")) == Zeb.OPEN


static func begin(sim: NetworkSim, id: String) -> void:
	var is_new: bool = not Sites.is_known(sim, id)
	sim.put_in_place(id)
	if is_new and sim.site_info(id).has("follows"):
		_carry_on(sim, id)
	# A customer has been in touch and waits, or Zeb is there already and calls about something of his own.
	var calls_first: bool = Zeb.calls_first(id)
	sim.firm.zeb.call = {"id": id, "state": Zeb.RINGS if calls_first else Zeb.WANTS, "minutes": 0, "told": {} if calls_first else {"asked": str(sim.firm.day)}, "said": [], "asks": {}, "tries": 0, "blind": 0, "missed": 0, "days": 0, "ok": [], "bought": [], "paper": DRAWN if Zeb.info(id).has("on_paper") or Zeb.info(id).has("slips") else BUILT}
	if is_new and id == ZebAlone.ID:
		ZebAlone.setup_site(sim)
	if is_new and id == ZebSame.ID:
		ZebSame.setup_site(sim)


## He has been there before, and it hangs together as it was left: the same boxes, the same cables and the same addresses. The drawing from the
## first time is kept as it was, so this is a place of its own, with things of its own. Only what begins with "from" comes along: that evening can have been
## at two customers. "names" are those that are called something else now.
static func _carry_on(sim: NetworkSim, id: String) -> void:
	var follows: Dictionary = sim.site_info(id)["follows"]
	var names: Dictionary = follows.get("names", {})
	var is_his: Callable = func(name: String) -> bool: return name.begins_with(str(follows["from"]))
	var now: Callable = func(name: String) -> String:
		var device_name: String = name.get_slice("/", 0)
		return str(names.get(device_name, str(follows["to"]) + device_name.trim_prefix(str(follows["from"])))) + name.substr(device_name.length())
	for device_id: String in sim._device_order.duplicate():
		var old: NetworkSim.SimDevice = sim.dev(device_id)
		if old.site != str(follows["site"]) or not bool(is_his.call(device_id)):
			continue
		var device: NetworkSim.SimDevice = sim.dev(now.call(device_id))
		device.present = old.present
		device.auto = old.auto
		if not old.present:
			continue
		if device.kind == "nat_router":
			Sites.take_settings(sim, device, Sites.settings(old))
		elif not old.auto:
			device.gateway = old.gateway
			device.dns = old.dns
			for port_name: String in old.port_order:
				(device.ports[port_name] as NetworkSim.SimPort).ip = (old.ports[port_name] as NetworkSim.SimPort).ip
				(device.ports[port_name] as NetworkSim.SimPort).mask = (old.ports[port_name] as NetworkSim.SimPort).mask
	for cable: Dictionary in sim._cables.values():
		if sim.site_of(sim.device_of(str(cable["a"]))) == str(follows["site"]) and bool(is_his.call(str(cable["a"]))) and bool(is_his.call(str(cable["b"]))):
			sim._join(now.call(str(cable["a"])), now.call(str(cable["b"])))
	sim._settle()


## The room where one of our boxes was left the last time. In a game from before that was kept, it is where most of its cables go.
static func stood_before(sim: NetworkSim, id: String, thing: String) -> String:
	var follows: Dictionary = sim.site_info(id)["follows"]
	var key: String = "stands:" + str(follows["from"]) + thing.trim_prefix(str(follows["to"]))
	for one: Dictionary in sim.firm.zeb.done:
		if str(one["id"]) == str(follows["site"]) and (one["told"] as Dictionary).has(key):
			return str(one["told"][key])
	var rooms: Array = ends(sim, id, thing).filter(func(port_id: String) -> bool: return sim.peer_of(port_id) != "").map(func(port_id: String) -> String: return room_of(sim, id, sim.peer_of(port_id)))
	var its: String = str(things(id)[thing]["room"])
	for room: String in rooms:
		if rooms.count(room) > rooms.count(its):
			its = room
	return its


## Whether a call from a save can be used.
static func is_usable(call: Dictionary) -> bool:
	var shape: Dictionary = {"id": "", "state": "", "minutes": 0, "told": {}, "said": [], "asks": {}, "tries": 0, "blind": 0, "missed": 0, "days": 0, "ok": [], "bought": [], "paper": 0}
	for key: String in shape:
		if not ClinicJob.is_like(call.get(key, null), shape[key]):
			return false
	if not Zeb.all_order().has(str(call["id"])) or not str(call["state"]) in [Zeb.WANTS, Zeb.RINGS, Zeb.OPEN, Zeb.WAITS]:
		return false
	if str(call["state"]) == Zeb.WANTS and (Zeb.calls_first(str(call["id"])) or not (call["told"] as Dictionary).has("asked")):
		return false
	if not is_told(str(call["id"]), call["told"]) or not are_parts(call["bought"]):
		return false
	if (call["said"] as Array).any(func(one: Variant) -> bool: return not one is Dictionary or not (one as Dictionary).has_all(["who", "text", "at"])):
		return false
	var asks: Dictionary = call["asks"]
	return asks.is_empty() or asks.has_all(["kind", "from", "to", "text"])


## What he has told about a place: words under names, and a room that is there.
static func is_told(id: String, told: Variant) -> bool:
	return told is Dictionary and (told as Dictionary).values().all(func(one: Variant) -> bool: return one is String) \
			and (told as Dictionary).keys().all(func(key: String) -> bool: return not (key == "at" or key.begins_with("stands:")) \
			or told[key] == "" or (Zeb.info(id)["rooms"] as Array).any(func(room: Dictionary) -> bool: return room["id"] == told[key]))


static func are_parts(value: Variant) -> bool:
	return value is Array and (value as Array).all(func(one: Variant) -> bool: return one is Dictionary)


# ---------------------------------------------------------------------------
# Things and ends

static func things(id: String) -> Dictionary:
	return Zeb.info(id)["things"]


static func device_of(id: String, thing: String) -> String:
	return str((things(id)[thing] as Dictionary).get("device", thing))


## The ends of a thing that is there.
static func ends(sim: NetworkSim, id: String, thing: String) -> Array:
	if is_wireless(id, thing):
		return []
	var device: NetworkSim.SimDevice = sim.dev(device_of(id, thing))
	return ((things(id)[thing] as Dictionary).get("ports", Array(device.port_order)) as Array).map(func(port: String) -> String: return device.id + "/" + port)


## Something without a cable. It hangs in the air, and nobody can plug it in anywhere.
static func is_wireless(id: String, thing: String) -> bool:
	return str((things(id)[thing] as Dictionary)["look"]) == "phone"


## Where the lamp of a computer would be, also for one without a cable.
static func _socket(sim: NetworkSim, id: String, thing: String) -> String:
	var device: NetworkSim.SimDevice = sim.dev(device_of(id, thing))
	return "%s/%s" % [device.id, device.port_order[0]]


## The thing this end is on.
static func thing_at(id: String, port_id: String) -> String:
	if not _drawn_as.has(id):
		var on: Dictionary = {}
		for thing: String in things(id):
			(on.get_or_add(device_of(id, thing), []) as Array).append(thing)
		_drawn_as[id] = Kept.locked(on)
	for thing: String in _drawn_as[id].get(port_id.get_slice("/", 0), []):
		var facts: Dictionary = things(id)[thing]
		if not facts.has("ports") or (facts["ports"] as Array).has(port_id.get_slice("/", 1)):
			return thing
	return ""


static func is_host(id: String, thing: String) -> bool:
	return ENDS_THERE.has(str((things(id)[thing] as Dictionary)["look"]))


static func room_of(sim: NetworkSim, id: String, port_id: String) -> String:
	return room_now(id, sim.firm.zeb.call["told"], thing_at(id, port_id))


## The room a thing stands in. A box can be put in another one, and before anybody has said where it stands nowhere: "".
static func room_now(id: String, told: Dictionary, thing: String) -> String:
	return str(told.get("stands:" + thing, things(id)[thing]["room"]))


static func room_name(id: String, room: String) -> String:
	for one: Dictionary in Zeb.info(id)["rooms"]:
		if str(one["id"]) == room:
			return str(one["name"])
	return ""


## Where he goes down with a paper of what to do, everything is there and works, so nothing is only drawn: see ZebSlips.
static func on_paper(sim: NetworkSim) -> bool:
	return int(sim.firm.zeb.call.get("paper", BUILT)) == DRAWN and not about(sim).has("slips")


## What an end is called now. The words by the holes can have been painted over.
static func port_name(sim: NetworkSim, id: String, told: Dictionary, port_id: String) -> String:
	var thing: String = thing_at(id, port_id)
	var before: Dictionary = (things(id)[thing] as Dictionary).get("before", {})
	if not before.is_empty() and not told.has("says:" + thing):
		return str(before[port_id.get_slice("/", 1)])
	return sim.port_label(sim.dev(port_id.get_slice("/", 0)), port_id.get_slice("/", 1))


## A thing or an end, in the middle of a sentence.
static func called(sim: NetworkSim, id: String, told: Dictionary, what: String) -> String:
	if things(id).has(what):
		return str(things(id)[what]["name"])
	var thing: String = thing_at(id, what)
	if is_host(id, thing):
		return str(things(id)[thing]["name"])
	var name: String = port_name(sim, id, told, what)
	if str(things(id)[thing]["look"]) == "wall":
		return "the " + name
	# Two boxes can both have a LAN 2.
	for other: String in here(sim, id):
		if other != thing and not is_host(id, other) and ends(sim, id, other).any(func(port_id: String) -> bool: return port_name(sim, id, told, port_id) == name):
			return "%s on %s" % [name, things(id)[thing]["name"]]
	return name


## Everything that is there now, as things.
static func here(sim: NetworkSim, id: String) -> Array:
	return things(id).keys().filter(func(thing: String) -> bool: return sim.is_present(device_of(id, thing)))


static func seen(sim: NetworkSim, id: String, told: Dictionary) -> Array:
	return here(sim, id).filter(func(thing: String) -> bool: return told.has("thing:" + thing))


## A place that he has put right by himself. There is nothing to ask or to do there any more.
static func is_settled(sim: NetworkSim, room: String) -> bool:
	return room != "" and (about(sim).get("visits", {}) as Dictionary).get(room, {}).has("alone") and sim.firm.zeb.call["told"].has("been:" + room) and room_works(sim, room)


## What he can look at and take hold of: what has been spoken of, and with two customers only what is where he stands.
static func near(sim: NetworkSim, id: String, told: Dictionary) -> Array:
	var out: Array = seen(sim, id, told).filter(func(thing: String) -> bool: return not is_gone(told, thing))
	if Zeb.info(id).has("visits"):
		if is_settled(sim, str(told.get("at", ""))):
			return []
		return out.filter(func(thing: String) -> bool: return room_now(id, told, thing) == str(told.get("at", "")))
	return out


## A box that he has taken away for good, to put another one in its place.
static func is_gone(told: Dictionary, thing: String) -> bool:
	return told.has("gone:" + thing)


# ---------------------------------------------------------------------------
# What he has told

static func _see(told: Dictionary, thing: String) -> void:
	if not told.has("thing:" + thing):
		told["thing:" + thing] = ""


## The cable in this end, or that there is none. What it goes to is on the drawing from then on.
static func _tell_cable(sim: NetworkSim, id: String, told: Dictionary, port_id: String) -> void:
	_see(told, thing_at(id, port_id))
	told["cable:" + port_id] = sim.peer_of(port_id)
	if sim.peer_of(port_id) != "":
		_see(told, thing_at(id, sim.peer_of(port_id)))
		told["cable:" + sim.peer_of(port_id)] = port_id


static func _say(sim: NetworkSim, who: String, text: String) -> void:
	(sim.firm.zeb.call["said"] as Array).append({"who": who, "text": text, "at": sim.firm.clock})


## One of several ways to say it, so that he does not say the same thing the same way twice in a row.
static func _pick(sim: NetworkSim, words: Variant) -> String:
	if words is String:
		return words
	return str((words as Array)[int((sim.firm.zeb.call["said"] as Array).size() * 0.5) % (words as Array).size()])


## One of several ways to say it, another one at each customer.
static func _by_turn(zeb: Zeb, words: Variant) -> String:
	return str((words as Array)[_turn(zeb) % (words as Array).size()]) if words is Array else str(words)


## Which of the customers this one is in the story. Some of the words are about the place itself, so they go by that and not by how many are done:
## one of them can have been passed over.
static func _turn(zeb: Zeb) -> int:
	return Zeb.all_order().find(str(zeb.call["id"]))


static func _words(part: String, key: String) -> Variant:
	return (Zeb.file()[part] as Dictionary)[key]


static func _take_time(sim: NetworkSim, what: String) -> void:
	var its: Dictionary = Zeb.value("minutes")
	var minutes: int = int(its[what]) if its.has(what) else ZebSame.minutes(what)
	sim.firm.clock += minutes
	sim.firm.zeb.call["minutes"] = int(sim.firm.zeb.call["minutes"]) + minutes


# ---------------------------------------------------------------------------
# He rings

## The phone is picked up. What he has learned to do first he has done already.
static func answer(sim: NetworkSim) -> void:
	# With two customers one box is in his bag from the start, until the player says otherwise. Also in a save from before that.
	var bag_of: Dictionary = about(sim)
	if bag_of.has("packed") and not (sim.firm.zeb.call["told"] as Dictionary).has("bag") and str((sim.firm.zeb.call["told"] as Dictionary).get("at", "")) == "" \
			and not sim.is_present(str(bag_of["brings"][bag_of["packed"]])):
		sim.firm.zeb.call["told"]["bag"] = str(bag_of["packed"])
	var zeb: Zeb = sim.firm.zeb
	var call: Dictionary = zeb.call
	var words: Dictionary = about(sim)
	var id: String = str(call["id"])
	var again: bool = str(call["state"]) == Zeb.WAITS
	call["state"] = Zeb.OPEN
	call["days"] = int(call["days"]) + 1
	call["ok"] = _works_now(sim)
	if again and words.has("slips"):
		ZebSlips.tell(sim)
		return
	if again and int(call["paper"]) == TAKEN:
		return  # ZebHands builds it, and then he says how it went
	if again:
		_say(sim, HIM, _again(sim, words))
		var still: String = str(_words("home", "paper_still")) if on_paper(sim) else _still(sim)
		if still != "":
			_say(sim, HIM, still)
		return
	for line: String in words["intro"]:
		_say(sim, HIM, line.format(_prices(sim)))
		if int(call["missed"]) > 0 and line == str(words["intro"][0]):
			_say(sim, HIM, str(_words("home", "missed")))
	_say(sim, HIM, str(words["heard"] if has_heard(zeb, id) else words.get("agreed", _by_turn(zeb, _words("home", "agreed")))).format({"called": words["called"], "hours": Zeb.hours_text(agreed(zeb, id)) if id != ZebSame.ID else ZebSame.agreed_text(sim)}))
	for thing: String in words["start"]:
		_see(call["told"], thing)
	for pair: Array in words.get("fixes", []) as Array:
		_tell_cable(sim, id, call["told"], str(pair[0]))
	if words.has("idea"):
		_all_known(sim)
		call["ok"] = []
		return
	if words.has("slips"):
		_all_known(sim)
		return
	if on_paper(sim):
		# Everything is still in crates, so there is not a cable anywhere.
		for thing: String in here(sim, id):
			for port_id: String in ends(sim, id, thing):
				call["told"]["cable:" + port_id] = ""
		return
	if not words.has("visits"):
		look_first(sim)


## He was here in the summer and has the drawing with him, so nobody has to ask what goes where. What he has drawn himself is marked.
static func _all_known(sim: NetworkSim) -> void:
	var id: String = str(sim.firm.zeb.call["id"])
	var told: Dictionary = sim.firm.zeb.call["told"]
	for thing: String in here(sim, id):
		_see(told, thing)
		for port_id: String in ends(sim, id, thing):
			_tell_cable(sim, id, told, port_id)
			if str(things(id)[thing]["look"]) == "wall":
				told["through:" + port_id] = _through(sim, port_id)
				told[_key(port_id, "goes", "")] = ""


static func _again(sim: NetworkSim, words: Dictionary) -> String:
	if not words.has("visits"):
		return str(_words("home", "again")).format({"place": words["place"]})
	var at: String = str(sim.firm.zeb.call["told"].get("at", ""))
	return str(words["again_nowhere"]) if at == "" else str(_words("home", "again")).format({"place": room_name(str(sim.firm.zeb.call["id"]), at)})


## What he has been asked for often enough he does before anybody asks.
static func look_first(sim: NetworkSim) -> void:
	var zeb: Zeb = sim.firm.zeb
	var call: Dictionary = zeb.call
	var id: String = str(call["id"])
	var at: String = str(call["told"].get("at", ""))
	var around: Array = here(sim, id).filter(func(thing: String) -> bool: return (at == "" or room_now(id, call["told"], thing) == at) and ZebSame.is_near(sim, thing))
	var cables: bool = _has_learned(zeb, "goes")
	var addresses: bool = _has_learned(zeb, "address")
	if cables:
		for thing: String in around:
			for port_id: String in ends(sim, id, thing):
				_tell_cable(sim, id, call["told"], port_id)
				_mark_cable(sim, id, call["told"], port_id)
	if addresses:
		for thing: String in around:
			if str(things(id)[thing]["look"]) in ["pc", "card", "printer", "router"]:
				_see(call["told"], thing)
				_mark_address(sim, id, call["told"], thing)
	if cables and at != "":
		var places: int = (call["told"] as Dictionary).keys().filter(func(key: String) -> bool: return key.begins_with("been:")).size()
		_say(sim, HIM, str((_words("learned", "there") as Array)[clampi(places - 1, 0, 1)]))
	elif cables or addresses:
		_say(sim, HIM, str(_words("learned", "both" if cables and addresses else ("cables" if cables else "addresses"))))


## What he says when he puts something right by himself. He remembers how it went the first time he met it.
static func alone_lines(sim: NetworkSim, alone: Dictionary) -> Array:
	var bad: bool = sim.firm.zeb.done.any(func(one: Dictionary) -> bool: return str(one["id"]) == str(alone["like"]) and int(one["tries"]) > int(Zeb.info(str(one["id"]))["best"]) + 2)
	return alone["says_bad" if bad else "says"]


static func _has_learned(zeb: Zeb, what: String) -> bool:
	return int(zeb.knows.get(what, 0)) >= int((Zeb.value("does_himself_after") as Dictionary)[what])


# ---------------------------------------------------------------------------
# Asking

## Everything that can be asked now: [{"about", "what", "to", "asked"}]. "about" is a thing, an end, "place" or "customer".
static func can_ask(sim: NetworkSim) -> Array:
	var out: Array = []
	if not is_open(sim):
		return out
	var id: String = str(sim.firm.zeb.call["id"])
	var told: Dictionary = sim.firm.zeb.call["told"]
	var known: Array = near(sim, id, told)
	var paper: bool = on_paper(sim)
	for thing: String in known:
		var look: String = str(things(id)[thing]["look"])
		if paper:
			# Nothing has power or a cable yet. What is in the walls is there already.
			out.append(_question(told, thing, "says"))
			if about(sim).has("idea"):
				out.append_array(_idea_asks(sim, id, told, thing, known))
			elif look == "wall":
				for port_id: String in ends(sim, id, thing):
					out.append(_question(told, port_id, "goes"))
			continue
		if is_host(id, thing):
			out.append(_question(told, thing, "goes"))
		else:
			for port_id: String in ends(sim, id, thing):
				out.append(_question(told, port_id, "goes"))
			if look != "wall":
				out.append(_question(told, thing, "all"))
		out.append(_question(told, thing, "says"))
		if ends(sim, id, thing).size() == 1 and not is_host(id, thing) and look != "wall":
			out.append(_question(told, thing, "lamps"))  # the others come along with their cables
		if not look in ["wall", "box", "camera"]:
			out.append(_question(told, thing, "address"))
		if ZebAlone.can_ask_lends(sim, thing) or ZebSame.can_ask_lends(sim, thing):
			out.append(_question(told, thing, "lends"))
		if look in ["pc", "card", "phone"] and not (about(sim).get("no_internet", []) as Array).has(room_now(id, told, thing)):
			out.append(_question(told, thing, "reach", INTERNET))
		if look in ["pc", "phone"]:
			for other: String in known:
				if other != thing and str(things(id)[other]["look"]) in (["pc", "card"] if look == "phone" else ["pc", "printer", "router", "camera"]) and ZebSame.can_try(sim, thing, other):
					out.append(_question(told, thing, "reach", other))
	if not about(sim).has("visits") or not known.is_empty():
		out.append(_question(told, PLACE, "around"))
	for what: String in _customer_asks(sim):
		out.append(_question(told, CUSTOMER, what))
	return out


## What can be asked about a thing on a drawing of something that is there already: who gets in on it, what it costs, and how far somebody at it would
## come if it was built like that.
static func _idea_asks(sim: NetworkSim, id: String, told: Dictionary, thing: String, known: Array) -> Array:
	var out: Array = []
	var facts: Dictionary = things(id)[thing]
	for what: String in ["who", "costs"]:
		if facts.has(what) and not told.has("carried:" + thing):
			out.append(_question(told, thing, what))
	if str(facts["look"]) in ["pc", "card", "phone"]:
		out.append(_question(told, thing, "reach", INTERNET))
	if str(facts["look"]) in ["pc", "phone"]:
		for other: String in known:
			if other != thing and str(things(id)[other]["look"]) in ["pc", "card", "phone"] and (str(facts["look"]) == "phone" or str(things(id)[other]["look"]) != "card"):
				out.append(_question(told, thing, "reach", other))
	return out


## What the customers can be asked now. When it works again at one of two places, nobody asks how bad it is there.
static func _customer_asks(sim: NetworkSim) -> Array:
	var told: Dictionary = sim.firm.zeb.call["told"]
	if works(sim):
		return []  # nothing is left to find out
	return (about(sim)["customer_asks"] as Dictionary).keys().filter(func(what: String) -> bool:
		var room: String = what.get_slice("_", 0)
		return not told.has("been:" + room) or not room_works(sim, room))


## The customer has nothing more to say after this one, and nobody has looked at anything yet. Then it is for the player to say where he begins.
static func _was_the_last(sim: NetworkSim, told: Dictionary, what: String) -> bool:
	if on_paper(sim) or about(sim).has("visits") or told.keys().any(func(key: String) -> bool: return key.begins_with("said:") and not key.contains(":" + PLACE)):
		return false
	return _customer_asks(sim).all(func(one: String) -> bool: return one == what or told.has(_key(CUSTOMER, one, "")))


static func _question(told: Dictionary, about_what: String, what: String, to: String = "") -> Dictionary:
	return {"about": about_what, "what": what, "to": to, "asked": told.has(_key(about_what, what, to))}


static func _key(about_what: String, what: String, to: String) -> String:
	if about_what == CUSTOMER:
		return "customer:" + what
	return "said:%s:%s%s" % [what, about_what, ">" + to if to != "" else ""]


## Ask him something. Returns {"text": what he says}.
static func ask(sim: NetworkSim, about_what: String, what: String, to: String) -> Dictionary:
	var zeb: Zeb = sim.firm.zeb
	var call: Dictionary = zeb.call
	var id: String = str(call["id"])
	var told: Dictionary = call["told"]
	call["asks"] = {}
	_say(sim, YOU, question_text(sim, about_what, what, to))
	var key: String = _key(about_what, what, to)
	var before: String = str(told.get(key, ""))
	var is_new: bool = not told.has(key)  # the answer notes it
	var text: String = _answer(sim, id, told, about_what, what, to)
	# Another way to say the same thing is not news.
	var core: String = _core(sim, id, about_what, what, to, text)
	if not is_new and before == core:
		text = _pick(sim, Zeb.file()["again"]).format({"text": text})
	else:
		_take_time(sim, "customer" if about_what == CUSTOMER else ("address" if what == "lends" else what))
		ZebSame.take_more(sim, what, about_what)
		if is_new:
			var counts: String = "goes" if what == "all" else what
			zeb.knows[counts] = int(zeb.knows.get(counts, 0)) + (int(Zeb.value("all_counts")) if what == "all" else 1)
		var more: String = _beside_it(sim, id, told, about_what, what, to)
		if about_what == CUSTOMER and is_new and _was_the_last(sim, told, what):
			more = str(_words("answers", "asked_all")).format({"who": about(sim)["called"]})
		if ZebSame.is_here(sim):
			more = ZebSame.adds(sim, about_what, what, more)
			text = ZebSame.voiced(sim, about_what, what, text)
		if more != "":
			told[key] = core
			_say(sim, HIM, text)
			for line: String in more.split("\n"):
				_say(sim, HIM, line)
			return _after(sim, text + "\n" + more)
	told[key] = core
	_say(sim, HIM, text)
	return _after(sim, text)


## What comes along, because he stands there already: the addresses of the other things in the same room, and whether a computer that he sits at
## reaches the rest of what is on the drawing. Then nobody has to ask for one at a time. "" when there is nothing more.
static func _beside_it(sim: NetworkSim, id: String, told: Dictionary, about_what: String, what: String, to: String) -> String:
	if what == "all" and str(things(id)[about_what]["look"]) != "wall":
		return _lamps_too(sim, id, told, about_what)
	if what == "goes" and things(id).has(about_what) and is_host(id, about_what):
		told["lamps:" + about_what] = ""
		var end: String = str(ends(sim, id, about_what)[0])
		return str(_words("answers", "dark_too")) if sim.peer_of(end) != "" and not NightPower._is_lit(sim, end) else ""
	if what == "address":
		var parts: Array = []
		for thing: String in near(sim, id, told):
			if thing == about_what or told.has(_key(thing, "address", "")) or (id == ZebSame.ID and told.has("address:" + thing)) or room_now(id, told, thing) != room_now(id, told, about_what) or not str(things(id)[thing]["look"]) in ["pc", "card", "printer", "router"]:
				continue
			_mark_address(sim, id, told, thing)
			var ip: String = Ip.to_text(address(sim, id, thing))
			var device: NetworkSim.SimDevice = sim.dev(device_of(id, thing))
			parts.append(str(_words("answers", "too_none" if ip == "" else ("too_typed" if device.kind in ["pc", "printer"] and not device.auto and not told.has(ZebSlips.KEEPS + thing) else "too"))).format({"thing": called(sim, id, told, thing), "ip": ip}))
		return "" if parts.is_empty() else str(_words("answers", "address_too")).format({"list": _list(parts)})
	if what != "reach" or on_paper(sim) or not str(things(id)[about_what]["look"]) in ["pc", "phone"]:
		return ""
	var yes: Array = []
	var no: Array = []
	for one: Dictionary in can_ask(sim):
		if str(one["about"]) != about_what or str(one["what"]) != "reach" or str(one["to"]) == to or bool(one["asked"]):
			continue
		var other: String = str(one["to"])
		var tried: Dictionary = reach(sim, id, about_what, other)
		if str(tried["code"]) == "NO_NUMBER":
			continue
		told["tried:%s>%s" % [about_what, other]] = "yes" if bool(tried["ok"]) else "no"
		told[_key(about_what, "reach", other)] = str(tried["code"])
		(yes if bool(tried["ok"]) else no).append(str(_words("answers", "the_internet")) if other == INTERNET else called(sim, id, told, other))
	if yes.is_empty() and no.is_empty():
		return ""
	return str(_words("answers", "reach_too" if not yes.is_empty() and not no.is_empty() else ("reach_too_yes" if no.is_empty() else "reach_too_no"))).format({"yes": _list(yes), "no": _list(no)})


## A cable that has been told is told from both ends.
static func _mark_cable(sim: NetworkSim, id: String, told: Dictionary, port_id: String) -> void:
	for end: String in [port_id, sim.peer_of(port_id)]:
		told.erase("unasked:" + end)
		if end != "" and sim.device_kind(sim.device_of(end)) != "panel":
			var thing: String = thing_at(id, end)
			told[_key(thing if is_host(id, thing) else end, "goes", "")] = _core(sim, id, end, "goes", "", "")


static func _mark_address(sim: NetworkSim, id: String, told: Dictionary, thing: String) -> void:
	told["address:" + thing] = Ip.to_text(address(sim, id, thing))
	if id == ZebSame.ID and str(things(id)[thing]["look"]) == "router" and not told.has(_key(thing, "address", "")):
		return  # there is more on its page than the number, for whoever asks for it
	told[_key(thing, "address", "")] = _address_text(sim, id, thing)


## What the answer comes to, without the way it was put.
static func _core(sim: NetworkSim, id: String, about_what: String, what: String, to: String, text: String) -> String:
	match what:
		"goes" when not on_paper(sim):
			var end: String = about_what if about_what.contains("/") else str(ends(sim, id, about_what)[0])
			return sim.peer_of(end) + "|" + (sim.peer_of(_through(sim, end)) if sim.device_kind(sim.device_of(end)) == "panel" else "")
		"all":
			return text + "|" + _lamps(sim, id, sim.firm.zeb.call["told"], about_what)
		"reach" when not on_paper(sim):
			return str(reach(sim, id, about_what, to)["code"])
	return text


static func question_text(sim: NetworkSim, about_what: String, what: String, to: String) -> String:
	var id: String = str(sim.firm.zeb.call["id"])
	var told: Dictionary = sim.firm.zeb.call["told"]
	if about_what == CUSTOMER:
		return str(about(sim)["customer_asks"][what]["you"])
	var key: String = what
	if what == "goes" and about_what.contains("/"):
		key = "comes_out" if on_paper(sim) else "goes_port"
	elif what == "reach" and to == INTERNET:
		key = "reach_internet_paper" if on_paper(sim) else "reach_internet"
	elif what == "reach" and on_paper(sim):
		key = "reach_paper"
	return str(_words("you", key)).format({"about": "" if about_what == PLACE else called(sim, id, told, about_what), "to": "" if to in ["", INTERNET] else called(sim, id, told, to)})


static func _answer(sim: NetworkSim, id: String, told: Dictionary, about_what: String, what: String, to: String) -> String:
	if about_what == CUSTOMER:
		if id == ZebAlone.ID and what == "new" and sim.is_present(ZebAlone.HELP):
			_see(told, ZebAlone.HELP)  # he has heard of it now, so it is on the drawing and can be asked about
		return str(about(sim)["customer_asks"][what]["answer"]).format(_prices(sim))
	match what:
		"around":
			var fresh: Array = here(sim, id).filter(func(thing: String) -> bool: return not told.has("thing:" + thing) and (not told.has("at") or room_now(id, told, thing) == str(told["at"])))
			for thing: String in fresh:
				_see(told, thing)
			return str(_words("answers", "around_paper" if on_paper(sim) else "around_none")) if fresh.is_empty() else str(_words("answers", "around")).format({"things": _list(fresh.map(func(thing: String) -> String: return called(sim, id, told, thing)))})
		"says":
			told["says:" + about_what] = ""
			return str(things(id)[about_what]["says"])
		"who":
			return str(things(id)[about_what]["who"])
		"costs":
			return str(_words("answers", "costs")).format({"price": int(Zeb.item(sim.firm, str(things(id)[about_what]["costs"]))["price"])})
		"all":
			return _all(sim, id, told, about_what)
		"goes":
			return _goes(sim, id, told, about_what if about_what.contains("/") else str(ends(sim, id, about_what)[0]))
		"lamps":
			told["lamps:" + about_what] = ""
			return _lamps(sim, id, told, about_what)
		"address":
			told["address:" + about_what] = Ip.to_text(address(sim, id, about_what))
			return _address_text(sim, id, about_what)
		"lends":
			return ZebSame.lends_text(sim, about_what) if id == ZebSame.ID else ZebAlone.lends_text(sim, about_what)
		"reach":
			if on_paper(sim):
				return _follow(sim, id, told, about_what, to)
			var tried: Dictionary = reach(sim, id, about_what, to)
			told["tried:%s>%s" % [about_what, to]] = "yes" if bool(tried["ok"]) else "no"
			return _reach_text(sim, id, told, about_what, to, tried)
	return ""


## Nobody can try what is only drawn. He follows it with his finger instead, and says how far it comes.
static func _follow(sim: NetworkSim, id: String, told: Dictionary, thing: String, to: String) -> String:
	var way: Dictionary = _way_on_paper(sim, id, thing, to)
	var passed: Array = (way["passed"] as Array).map(func(device: String) -> String: return called(sim, id, {}, _thing_of(id, device)))
	var values: Dictionary = {"to": str(_words("answers", "the_internet")) if to == INTERNET else called(sim, id, told, to), "thing": called(sim, id, told, thing), "way": ", ".join(PackedStringArray(passed)), "stops": called(sim, id, {}, str(way["stops"])) if way.has("stops") else ""}
	told["tried:%s>%s" % [thing, to]] = "yes" if str(way["how"]) == "yes" else "no"
	if is_wireless(id, thing) and to != INTERNET:
		told["saw"] = ""
	return str(_words("answers", "paper_" + str(way["how"]) + ("_straight" if str(way["how"]) == "yes" and passed.is_empty() else ""))).format(values)


## The drawing is another one now, so what he has followed on it has to be asked again.
static func forget_ways(sim: NetworkSim) -> void:
	var told: Dictionary = sim.firm.zeb.call["told"]
	for key: String in told.keys():
		if key.begins_with("tried:") or key.begins_with("said:reach:"):
			told.erase(key)


static func _thing_of(id: String, device: String) -> String:
	for thing: String in things(id):
		if device_of(id, thing) == device:
			return thing
	return ""


## How far one gets on the drawing: {"how": "yes", "door" for a router that lets nobody in from outside, "apart" for one that keeps its networks
## from each other, or "lost", "passed": the boxes on the way}.
static func _way_on_paper(sim: NetworkSim, id: String, thing: String, to: String) -> Dictionary:
	var from: String = device_of(id, thing)
	var result: Dictionary = {}
	if to == INTERNET:
		result = sim.connect_port(from, Ip.parse(str(Zeb.value("web"))), 80)
	else:
		var target: int = address(sim, id, to)
		if target < 0:
			return {"how": "lost", "passed": []}
		result = sim._blank_result(from, Ip.to_text(target))
		result["code"] = str(sim._exchange(result, sim._start_values(from, Ip.to_text(target)), from, target, "ping", "reply")["code"])
	var passed: Array = []
	for hop: Dictionary in result["forward"]:
		var device: String = str(hop["device"])
		var its: String = _thing_of(id, device)
		if its != "" and device != from and not passed.has(device) and str(things(id)[its]["look"]) in ["router", "switch"]:
			passed.append(device)
	if str(result["code"]) == "OK":
		return {"how": "yes", "passed": passed}
	var its: String = "" if to == INTERNET else _router_of(sim, id, address(sim, id, to))
	var above: PackedStringArray = _routers_above(sim, id, thing)
	if to == INTERNET or its == "" or above.is_empty():
		return {"how": "lost", "passed": passed}
	# Whoever is behind a second router comes to the first one from the inside as well, by one of its own holes and not by INTERNET.
	return {"how": "apart" if above.has(its) else "door", "passed": passed, "stops": its}


## The routers on the way from this one to the street, the nearest first.
static func _routers_above(sim: NetworkSim, id: String, thing: String) -> PackedStringArray:
	var out: PackedStringArray = []
	var router: String = _router_of(sim, id, address(sim, id, thing))
	while router != "" and not out.has(router):
		out.append(router)
		router = _router_of(sim, id, (sim.dev(device_of(id, router)).ports[NetworkSim.WAN] as NetworkSim.SimPort).ip)
	return out


## The router that has this address on its LAN side, or "".
static func _router_of(sim: NetworkSim, id: String, ip: int) -> String:
	for other: String in here(sim, id):
		if ip >= 0 and str(things(id)[other]["look"]) == "router" and not is_gone(sim.firm.zeb.call["told"], other) and sim.dev(device_of(id, other)).nets.any(func(net: RouterNet) -> bool: return net.holds(ip)):
			return other
	return ""


static func _list(parts: Array) -> String:
	return ", ".join(PackedStringArray(parts))


static func _all(sim: NetworkSim, id: String, told: Dictionary, thing: String) -> String:
	var parts: Array = []
	for port_id: String in ends(sim, id, thing):
		_tell_cable(sim, id, told, port_id)
		_mark_cable(sim, id, told, port_id)
		parts.append(str(_words("answers", "all_one")).format({"port": port_name(sim, id, told, port_id), "to": where(sim, id, told, sim.peer_of(port_id)) if sim.peer_of(port_id) != "" else str(_words("answers", "all_empty"))}))
	return ". ".join(PackedStringArray(parts))


## An end as the far side of a cable: "the card machine", "the tallnet s8, port 3" or "the wall, left socket in the kiosk".
static func where(sim: NetworkSim, id: String, told: Dictionary, port_id: String) -> String:
	var thing: String = thing_at(id, port_id)
	match str(things(id)[thing]["look"]):
		"wall":
			return "the " + port_name(sim, id, told, port_id)
		"router", "switch":
			return "%s, %s" % [things(id)[thing]["name"], port_name(sim, id, told, port_id)]
	return str(things(id)[thing]["name"])


static func _through(sim: NetworkSim, socket: String) -> String:
	return sim.device_of(socket) + "/" + Wires.other_side(sim.dev(sim.device_of(socket)), sim.port_name_of(socket))


static func _goes(sim: NetworkSim, id: String, told: Dictionary, port_id: String) -> String:
	var words: Dictionary = Zeb.file()["answers"]
	_tell_cable(sim, id, told, port_id)
	_mark_cable(sim, id, told, port_id)
	var peer: String = sim.peer_of(port_id)
	if sim.device_kind(sim.device_of(port_id)) == "panel":
		var other: String = _through(sim, port_id)
		told["through:" + port_id] = other
		told["through:" + other] = port_id
		_tell_cable(sim, id, told, other)
		if on_paper(sim):
			return str(words["wall_through"]).format({"port": called(sim, id, told, other)})
		var parts: Array = [str(words["wall_front"]).format({"to": where(sim, id, told, peer)}) if peer != "" else str(words["wall_empty"]), str(words["wall_through"]).format({"port": called(sim, id, told, other)}),
				str(words["wall_other"]).format({"to": where(sim, id, told, sim.peer_of(other))}) if sim.peer_of(other) != "" else str(words["wall_other_empty"])]
		return ". ".join(PackedStringArray(parts))
	if peer == "":
		return _pick(sim, words["host_nowhere" if is_host(id, thing_at(id, port_id)) else "goes_nowhere"]).format({"about": called(sim, id, told, port_id)})
	var thing: String = thing_at(id, peer)
	if is_host(id, thing):
		return _pick(sim, words["goes_host"]).format({"to": things(id)[thing]["name"]})
	if str(things(id)[thing]["look"]) == "wall":
		return _pick(sim, words["goes_wall"]).format({"port": called(sim, id, told, peer)})
	return _pick(sim, words["goes_port"]).format({"to": things(id)[thing]["name"], "port": port_name(sim, id, told, peer)})


static func _lamps(sim: NetworkSim, id: String, told: Dictionary, thing: String) -> String:
	var words: Dictionary = Zeb.file()["answers"]
	if is_host(id, thing):
		if sim.peer_of(str(ends(sim, id, thing)[0])) == "":
			return str(words["lamp_no_cable"])
		return str(words["lamp_on" if NightPower._is_lit(sim, str(ends(sim, id, thing)[0])) else "lamp_off"])
	var lit: Array = []
	var dark: Array = []
	for port_id: String in ends(sim, id, thing):
		var name: String = port_name(sim, id, told, port_id)
		if NightPower._is_lit(sim, port_id):
			lit.append(name)
		else:
			dark.append(str(words["dark_with_cable"]).format({"port": name}) if sim.peer_of(port_id) != "" else name)
	if lit.is_empty():
		return str(words["lamps_none"])
	if dark.is_empty() or dark.all(func(name: String) -> bool: return not name.contains(", ")):
		return str(words["lamps_all"]).format({"lit": _list(lit)})
	return str(words["lamps_box"]).format({"lit": _list(lit), "dark": _list(dark)})


## The lamps by the holes, for somebody who has just heard what is in them.
static func _lamps_too(sim: NetworkSim, id: String, told: Dictionary, thing: String) -> String:
	told["lamps:" + thing] = ""
	var text: String = _lamps(sim, id, told, thing)
	told[_key(thing, "lamps", "")] = text
	if text == str(_words("answers", "lamps_none")):
		return str(_words("answers", "lamps_too_none"))
	if not ends(sim, id, thing).any(func(port_id: String) -> bool: return sim.peer_of(port_id) != "" and not NightPower._is_lit(sim, port_id)):
		return str(_words("answers", "lamps_too_all"))
	return str(_words("answers", "lamps_too")).format({"lamps": text})


## The address a thing has on the inside, or -1.
static func address(sim: NetworkSim, id: String, thing: String) -> int:
	var device: NetworkSim.SimDevice = sim.dev(device_of(id, thing))
	if device.kind == "nat_router":
		return device.nets[0].ip
	return (device.ports[device.port_order[0]] as NetworkSim.SimPort).ip if device.kind in NetworkSim.HOST_KINDS else -1


## "typed" or "itself" for a machine that has an address, and "" for all else. He says it when he reads the address out.
static func _how_it_got_it(sim: NetworkSim, id: String, thing: String, told: Dictionary) -> String:
	var device: NetworkSim.SimDevice = sim.dev(device_of(id, thing))
	if device == null or device.dead or not device.kind in NetworkSim.HOST_KINDS or address(sim, id, thing) < 0:
		return ""
	return "itself" if device.auto or told.has(ZebSlips.KEEPS + thing) else "typed"


static func _address_text(sim: NetworkSim, id: String, thing: String) -> String:
	var words: Dictionary = Zeb.file()["answers"]
	var device: NetworkSim.SimDevice = sim.dev(device_of(id, thing))
	var ip: int = address(sim, id, thing)
	var values: Dictionary = {"ip": Ip.to_text(ip), "gateway": Ip.to_text(device.gateway)}
	var key: String = "address_auto"
	match "dead" if device.dead else device.kind:
		"dead":
			key = "address_dead"
		"switch":
			key = "address_switch"
		"nat_router":
			key = "address_router"
		"card":
			key = "address_card" if ip >= 0 else "address_card_none"
		_:
			if ip < 0:
				key = "address_none" if NightPower._is_lit(sim, _socket(sim, id, thing)) else "address_no_cable"
			elif not device.auto:
				key = "address_typed" if device.gateway >= 0 else "address_typed_bare"
				if key == "address_typed" and id == ZebAlone.ID and thing == ZebAlone.PRINTER:
					key = "address_typed_his"  # he put it in himself in September
	if (sim.firm.zeb.call.get("told", {}) as Dictionary).has(ZebSlips.KEEPS + thing):
		if sim.peer_of(str(ends(sim, id, thing)[0])) == "":
			key = "address_no_cable"
		elif not ZebSlips.lenders(sim, thing).any(func(box: String) -> bool: return sim.dev(box).nets[0].holds(ip)):
			key = "address_kept"
		else:
			key = "address_card" if device.kind == "card" else "address_auto"
	return str(words[key]).format(values)


## Try to get from one thing to another, or out on the internet: {"ok", "code"}. "NO_NUMBER" when there is no address to try.
static func reach(sim: NetworkSim, id: String, thing: String, to: String) -> Dictionary:
	var from: String = device_of(id, thing)
	var code: String = ""
	if to == INTERNET:
		var need: Dictionary = {}
		for one: Dictionary in sim.site_info(id)["needs"]:
			if one.has("address") and (str(one["from"]) == from or need.is_empty()):
				need = one
		if sim.device_kind(from) != "card" and int(need["port"]) != 80:
			need = {"address": Zeb.value("web"), "port": 80}
		code = str(sim.connect_port(from, Ip.parse(str(need["address"])), int(need["port"]))["code"])
	else:
		var target: int = address(sim, id, to)
		if target < 0:
			return {"ok": false, "code": "NO_NUMBER"}
		if id == ZebSame.ID and thing == ZebSame.DESK and to == ZebSame.TILL:
			code = str(SiteCheck.trace(sim, id, ZebSame.NEED)["code"])  # he opens it with the program, by any way in
		else:
			var result: Dictionary = sim._blank_result(from, Ip.to_text(target))
			code = str(sim._exchange(result, sim._start_values(from, Ip.to_text(target)), from, target, "ping", "reply")["code"])
	# With no power in the box at the other end it is the same to a computer as no cable.
	if not code in ["OK", "NO_IP"] and not NightPower._is_lit(sim, _socket(sim, id, thing)):
		code = "NO_LINK"
	return {"ok": code == "OK", "code": code}


static func _reach_text(sim: NetworkSim, id: String, told: Dictionary, thing: String, to: String, tried: Dictionary) -> String:
	var words: Dictionary = Zeb.file()["answers"]
	var card: bool = str(things(id)[thing]["look"]) == "card"
	if bool(tried["ok"]):
		return _pick(sim, words["reach_card_yes" if card else ("reach_internet_yes" if to == INTERNET else "reach_yes")])
	if card:
		return str(words["reach_card_no"])
	if str(tried["code"]) == "NO_NUMBER":
		return str(words["reach_no_number"]).format({"to": called(sim, id, told, to)})
	return str(words.get(str(tried["code"]), words["other"]))


# ---------------------------------------------------------------------------
# What has to work

## The needs that work now, as ids.
static func _works_now(sim: NetworkSim) -> Array:
	var out: Array = (sim.how_site(str(sim.firm.zeb.call["id"]))["needs"] as Array).filter(func(need: Dictionary) -> bool: return bool(need["ok"])).map(func(need: Dictionary) -> String: return str(need["id"]))
	if (about(sim)["needs"] as Dictionary).has("apart") and got_at(sim) == "":
		out.append("apart")
	return out


## What a guest there gets at of the customer's own things, the worst first, or "".
static func got_at(sim: NetworkSim) -> String:
	for one: Dictionary in sim.how_site(str(sim.firm.zeb.call["id"]))["reaches"]:
		if bool(one["arrives"]):
			return str(one["to"])
	return ""


static func works(sim: NetworkSim) -> bool:
	if sim.firm.zeb.call.is_empty() or int(sim.firm.zeb.call["paper"]) != BUILT:
		return false
	if ZebSlips.has(sim) and not ZebSlips.is_changed(sim):
		return false  # it works with the old box, and that is not what we were asked for
	if ZebAlone.is_here(sim) and not ZebAlone.is_settled(sim):
		return false  # it works this evening, and not when the next computer comes, or he has nothing to write down yet
	# Where there are guests, they are to have their internet and nothing else.
	return bool(sim.how_site(str(sim.firm.zeb.call["id"]))["apart" if str(sim.site_info(str(sim.firm.zeb.call["id"]))["guest"]) != "" else "mended"])


## The first thing that does not work, in his words, or "".
static func _still(sim: NetworkSim) -> String:
	var told: Dictionary = sim.firm.zeb.call["told"]
	if about(sim).has("visits"):
		if str(told.get("at", "")) == "":
			return str(about(sim)["nowhere"])
		if room_works(sim, str(told["at"])):
			return "" if works(sim) else str(about(sim)["visits"][told["at"]]["next"])
	for need: Dictionary in sim.how_site(str(sim.firm.zeb.call["id"]))["needs"]:
		if not bool(need["ok"]) and (not told.has("at") or room_of_need(sim, str(need["id"])) == str(told["at"])):
			var text: String = str(about(sim)["needs"][need["id"]]["off"])
			# Whatever has no cable at all is worth saying again.
			for one: Dictionary in sim.site_info(str(sim.firm.zeb.call["id"]))["needs"]:
				if str(one["id"]) == str(need["id"]):
					for device: String in [str(one["from"]), str(one.get("to", ""))]:
						if sim.has_port(device + "/eth0") and sim.peer_of(device + "/eth0") == "":
							return text + str(_words("did", "no_cable")).format({"thing": "it" if device == str(one["from"]) else called(sim, str(sim.firm.zeb.call["id"]), {}, device)})
			return text
	if (about(sim)["needs"] as Dictionary).has("apart") and got_at(sim) != "":
		return _with_what(sim, str(about(sim)["needs"]["apart"]["off"]))
	if ZebSlips.has(sim) and not ZebSlips.is_changed(sim):
		return str(about(sim)["not_changed"])
	return ZebAlone.still(sim) if ZebAlone.is_here(sim) else ""


static func _with_what(sim: NetworkSim, text: String) -> String:
	return text if not text.contains("{what}") else text.format({"what": called(sim, str(sim.firm.zeb.call["id"]), {}, got_at(sim))})


static func room_of_need(sim: NetworkSim, need_id: String) -> String:
	var id: String = str(sim.firm.zeb.call["id"])
	for one: Dictionary in sim.site_info(id)["needs"]:
		if str(one["id"]) == need_id:
			return room_of(sim, id, str(one["from"]) + "/eth0")
	return ""


## Whether everything works at one of two customers.
static func room_works(sim: NetworkSim, room: String) -> bool:
	return (sim.how_site(str(sim.firm.zeb.call["id"]))["needs"] as Array).all(func(need: Dictionary) -> bool: return bool(need["ok"]) or room_of_need(sim, str(need["id"])) != room)


## The first need that works now and goes through one of these cables, or "".
static func _need_through(sim: NetworkSim, cables: Array) -> String:
	var id: String = str(sim.firm.zeb.call["id"])
	for need: String in _works_now(sim).filter(func(one: String) -> bool: return one != "apart"):
		var way: Dictionary = SiteCheck.trace(sim, id, need)
		if cables.any(func(cable: int) -> bool: return cable >= 0 and ((way["cables_forward"] as Array).has(cable) or (way["cables_back"] as Array).has(cable))):
			return need
	return ""


static func _need_at(sim: NetworkSim, device: String) -> String:
	var id: String = str(sim.firm.zeb.call["id"])
	for need: String in _works_now(sim):
		for one: Dictionary in sim.site_info(id)["needs"]:
			if str(one["id"]) == need and device in [str(one["from"]), str(one.get("to", ""))]:
				return need
	return ""


# ---------------------------------------------------------------------------
# What can be suggested

## Everything he can be told to do now: [{"kind", "from", "to": [...]}]. "to" is [] when the kind has none.
##
## - "cable": the end `from` and the end `to` should be joined, or the cable in one hole of a box moved to another hole in it.
## - "take_out": the cable in `from`.
## - "address": `from` gets one like the thing `to`, or asks by itself when that is "itself". With "outside" it gets one that the router does not lend.
## - "pool_below": the router `from` lends fewer addresses, below the ones that are typed in. It is only for ZebAlone, and "outside" for that one and ZebSame.
## - "box": the item `from` ("s8", "r5") goes on the cable to `to`.
## - "take_back": the box `from` goes back in his bag.
## - "restart": the power on `from`. A machine only where it keeps an address that it has been lent, see ZebSlips.
## - "stop_lending", "lend": whether the router `from`, one of those he brought, lends addresses.
## - "new_numbers": the router `from` gets the network `to` inside, such as "192.168.2.0". "open_for": it lets the thing `to` be opened from its other
##   side. Both are only for ZebSame.
## - "stand": the box `from` goes in the room `to`. On paper that is said before it can have a cable, and "box" has rooms in `to` as well.
## - "turn": the routers `from` and `to` change places: the one that was behind comes first, and what hangs on each of them stays on it.
## - "own_net", "one_net": the hole `from` in a router with room for several networks gets one of its own, or belongs to the others again.
## - "go": he goes to the room `from`, which is another customer. "pack": he takes the item `from` with him.
static func can_suggest(sim: NetworkSim) -> Array:
	var out: Array = []
	if not is_open(sim) or ZebSlips.can_write(sim):
		return out  # what he does then stands on the paper he takes with him
	var id: String = str(sim.firm.zeb.call["id"])
	var told: Dictionary = sim.firm.zeb.call["told"]
	var paper: bool = on_paper(sim)
	var rooms: Array = (about(sim)["rooms"] as Array).map(func(room: Dictionary) -> String: return str(room["id"]))
	var visits: bool = about(sim).has("visits")
	var known: Array = near(sim, id, told)
	for thing: String in known:
		if (things(id)[thing] as Dictionary).has("at_in"):
			out.append({"kind": "stand", "from": thing, "to": rooms.filter(func(room: String) -> bool: return room != room_now(id, told, thing))})
	known = known.filter(func(thing: String) -> bool: return room_now(id, told, thing) != "")
	if about(sim).has("idea"):
		out.append_array(_idea_suggests(sim, id, known))
	var all: Array = []
	for thing: String in known:
		if not is_wireless(id, thing):
			all.append_array([thing] if is_host(id, thing) else ends(sim, id, thing))
	# A box can be named without saying which hole. Then he takes the first free one.
	var boxes: Array = known.filter(func(thing: String) -> bool: return not is_host(id, thing) and str(things(id)[thing]["look"]) != "wall")
	for from: String in all:
		out.append({"kind": "cable", "from": from, "to": (all + boxes).filter(func(to: String) -> bool: return to != from)})
		out.append({"kind": "take_out", "from": from, "to": []})
	for thing: String in known:
		var look: String = str(things(id)[thing]["look"])
		if look in ["pc", "printer"] and not paper:
			out.append({"kind": "address", "from": thing, "to": ["itself"] + (["outside"] if ZebAlone.is_here(sim) or ZebSame.can_type_outside(sim, thing) else []) + known.filter(func(other: String) -> bool: return other != thing and str(things(id)[other]["look"]) in ["pc", "printer"])})
		if (look in ["router", "switch"] or look in ["pc", "card"] and about(sim).has("slips")) and not paper:
			out.append({"kind": "restart", "from": thing, "to": []})
		if ZebAlone.can_shrink(sim, thing):
			out.append({"kind": "pool_below", "from": thing, "to": []})
		out.append_array(ZebSame.suggests(sim, thing))
		if (things(id)[thing] as Dictionary).has("box"):
			if not paper and look == "router":
				out.append({"kind": "stop_lending" if sim.dev(device_of(id, thing)).nets[0].dhcp_on else "lend", "from": thing, "to": []})
			out.append({"kind": "take_back", "from": thing, "to": []})
	for item: String in (about(sim).get("brings", {}) as Dictionary):
		if sim.is_present(str(about(sim)["brings"][item])):
			continue
		if (about(sim).get("swaps", {}) as Dictionary).has(item):
			if known.has(str(about(sim)["swaps"][item])):
				out.append({"kind": "box", "from": item, "to": [str(about(sim)["swaps"][item])]})
			continue
		if visits and str(told.get("bag", "")) != item:
			out.append({"kind": "pack", "from": item, "to": []})
			continue
		if visits and str(told.get("at", "")) == "":
			# He has not been anywhere with it yet, so it can come out again. Saying once more to bring it does no harm.
			out.append({"kind": "unpack", "from": item, "to": []})
			out.append({"kind": "pack", "from": item, "to": []})
		var box_thing: String = str(about(sim)["brings"][item])
		if visits and not (things(id)[box_thing] as Dictionary).has("at_in") and str(told.get("at", "")) != str(things(id)[box_thing]["room"]):
			continue
		var places: Array = rooms if paper else known.filter(func(thing: String) -> bool: return str(things(id)[thing]["look"]) in ["pc", "card"] or sim.dev(device_of(id, thing)).dead)
		if not paper:
			# Where a box has been taken away there is room for another one.
			places += seen(sim, id, told).filter(func(thing: String) -> bool: return is_gone(told, thing) and room_now(id, told, thing) == str(told.get("at", room_now(id, told, thing))))
		if not places.is_empty():
			out.append({"kind": "box", "from": item, "to": places})
	if visits:
		for room: String in rooms:
			if room != str(told.get("at", "")) and not is_settled(sim, room):
				out.append({"kind": "go", "from": room, "to": []})
	return out


static func _idea_suggests(sim: NetworkSim, id: String, known: Array) -> Array:
	var out: Array = []
	var routers: Array = known.filter(func(thing: String) -> bool: return str(things(id)[thing]["look"]) == "router")
	for thing: String in routers:
		var device: NetworkSim.SimDevice = sim.dev(device_of(id, thing))
		var others: Array = routers.filter(func(other: String) -> bool: return other != thing and (_is_first(sim, id, other) or _is_first(sim, id, thing)))
		if not others.is_empty() and (sim.firm.zeb.call["told"] as Dictionary).has("saw"):
			# That it is needed is found out first. Cable by cable it can be done at any time.
			out.append({"kind": "turn", "from": thing, "to": others})
		if device.net_limit > 1:
			for port_id: String in ends(sim, id, thing):
				if not port_id.ends_with("/" + NetworkSim.WAN):
					out.append({"kind": "own_net" if _net_at(device, port_id) < 0 else "one_net", "from": port_id, "to": []})
	return out


## The router that the cable from the street goes into.
static func _is_first(sim: NetworkSim, id: String, thing: String) -> bool:
	return thing_at(id, sim.peer_of(str(ends(sim, id, str(sim.site_info(id)["line"]["box"]))[0]))) == thing and sim.peer_of(device_of(id, thing) + "/" + NetworkSim.WAN) != ""


## The network that a hole has to itself, or -1.
static func _net_at(device: NetworkSim.SimDevice, port_id: String) -> int:
	for net: RouterNet in device.nets:
		if net.port == port_id.get_slice("/", 1) and net.tag == 0:
			return net.id
	return -1


## The suggestion in the player's words.
static func suggestion_text(sim: NetworkSim, kind: String, from: String, to: String) -> String:
	var id: String = str(sim.firm.zeb.call["id"])
	var told: Dictionary = sim.firm.zeb.call["told"]
	if kind == "unpack":
		return proper(sim, str(about(sim)["unpack"]["you"]).format({"from": str(Zeb.item(sim.firm, from)["name"])}))
	var key: String = kind
	if kind == "cable" and from.contains("/") and to.contains("/") and sim.device_of(from) == sim.device_of(to):
		key = "cable_same"
		# A line between two holes has no direction. What is said is the end that will be moved.
		if sim.peer_of(from) == "" and sim.peer_of(to) != "":
			var swap: String = from
			from = to
			to = swap
	elif kind == "address":
		key = {"itself": "address_self", "outside": "address_outside"}.get(to, "address_like")
	elif kind == "restart" and is_host(id, from):
		key = "restart_host"
	elif kind == "box" and room_name(id, to) != "":
		key = "box_room"
	elif kind == "box" and str((about(sim).get("swaps", {}) as Dictionary).get(from, "")) == to:
		key = "box_instead"
	elif kind == "box" and sim.dev(device_of(id, to)).dead:
		key = "box_instead"
	elif kind == "pack" and str(told.get("at", "")) != "":
		key = "fetch"
	if key in ["stand", "box_room", "go", "pack", "fetch"]:
		var item: bool = kind in ["box", "pack"]
		var said: String = str(_words("you", key)).format({"from": str(Zeb.item(sim.firm, from)["name"]) if item else (room_name(id, from) if kind == "go" else called(sim, id, told, from)), "room": room_name(id, to)})
		return said.left(1).to_upper() + said.substr(1)
	var values: Dictionary = {"from": str(Zeb.item(sim.firm, from)["name"]) if kind == "box" else called(sim, id, told, from), "to": "" if to in ["", "itself", "outside"] else (to if kind == "new_numbers" else called(sim, id, told, to))}
	var text: String = proper(sim, str(_words("you", key)).format(values))
	return text.left(1).to_upper() + text.substr(1)


## Zeb writes the names of the boxes with small letters. Nobody else does.
static func proper(sim: NetworkSim, text: String) -> String:
	for item: String in about(sim).get("brings", {}) as Dictionary:
		var name: String = str(Zeb.item(sim.firm, item)["name"])
		text = text.replace(name.to_lower(), name)
	return text


## The box comes out of his bag and stays behind.
static func unpack(sim: NetworkSim, item: String) -> Dictionary:
	var call: Dictionary = sim.firm.zeb.call
	_say(sim, YOU, suggestion_text(sim, "unpack", item, ""))
	call["asks"] = {}
	call["told"]["bag"] = ""
	_take_time(sim, "nothing")
	return nothing_done(sim, str(about(sim)["unpack"]["zeb"]).format({"box": str(Zeb.item(sim.firm, item)["name"]).to_lower()}))


# ---------------------------------------------------------------------------
# What a suggestion comes to

## Work out what he does: {"say": why nothing comes of it, or "", "asks": what he asks first, or "", "cut": [ends to pull], "join": [[end, end]],
## "did": the words for it, "values", "time"}. Nothing is changed.
static func plan(sim: NetworkSim, kind: String, from: String, to: String) -> Dictionary:
	var id: String = str(sim.firm.zeb.call["id"])
	var out: Dictionary = {"say": "", "asks": "", "cut": [], "join": [], "did": "", "values": {}, "time": kind}
	match kind:
		"cable":
			_plan_cable(sim, id, from, to, out)
		"take_out":
			_plan_take_out(sim, id, from, out)
		"address":
			_plan_address(sim, id, from, to, out)
		"box":
			_plan_box(sim, id, from, to, out)
		"take_back":
			_plan_take_back(sim, id, from, out)
		"restart":
			out["did"] = "restart_dead" if sim.dev(device_of(id, from)).dead else ("restarted_host" if is_host(id, from) else "restarted")
		"turn":
			_plan_turn(sim, id, from, to, out)
		"own_net", "one_net":
			out["did"] = kind
			out["values"] = {"from": called(sim, id, sim.firm.zeb.call["told"], from)}
			if sim.peer_of(from) != "":
				_ask_first(sim, out, [sim.port_at(from).cable_id])
		"stop_lending", "lend":
			out["did"] = kind
			out["values"] = {"from": called(sim, id, {}, from)}
			for holder: String in sim.dev(device_of(id, from)).nets[0].leases if kind == "stop_lending" else {}:
				var need: String = _need_at(sim, holder)
				if need != "" and str(out["asks"]) == "":
					out["asks"] = str(_words("asks", "works_now")).format({"need": about(sim)["needs"][need]["name"]})
		"pool_below":
			ZebAlone.plan_pool(sim, from, out)
		"new_numbers":
			ZebSame.plan_numbers(sim, from, to, out)
		"open_for":
			ZebSame.plan_opening(sim, from, to, out)
		"stand":
			out["cut"] = ends(sim, id, from).filter(func(port_id: String) -> bool: return sim.peer_of(port_id) != "")
			out["did"] = "stood" if (out["cut"] as Array).is_empty() else "stood_bare"
			out["values"] = {"from": called(sim, id, {}, from), "room": room_name(id, to)}
			out["stand"] = {from: to}
			_ask_first(sim, out, (out["cut"] as Array).map(func(port_id: String) -> int: return sim.port_at(port_id).cable_id))
	if on_paper(sim) and str(out["say"]) == "":
		# A line costs nothing to draw and nothing to rub out.
		out["asks"] = ""
		out["time"] = "paper"
		out["did"] = {"joined": "paper_line", "joined_after": "paper_line", "stood": "paper_stood", "stood_bare": "paper_stood_bare", "box_in": "paper_stood", "turned": "paper_turned", "own_net": "paper_own_net", "one_net": "paper_one_net", "swapped_in": "paper_swapped"}.get(out["did"], "paper_ok")
	return out


static func _nothing(out: Dictionary, key: String, values: Dictionary) -> void:
	out["say"] = str(_words("did", key)).format(values)
	out["time"] = "nothing"


static func _name(sim: NetworkSim, id: String, port_id: String) -> String:
	return where(sim, id, sim.firm.zeb.call["told"], port_id)


## The end that is meant: itself, the only one of a thing, or the first free one of a box. "" when the box is full.
static func _end(sim: NetworkSim, id: String, what: String) -> String:
	if what.contains("/"):
		return what
	if is_host(id, what):
		return str(ends(sim, id, what)[0])
	for port_id: String in ends(sim, id, what):
		if sim.peer_of(port_id) == "" and not port_id.ends_with("/" + NetworkSim.WAN):
			return port_id
	return ""


static func _plan_cable(sim: NetworkSim, id: String, from: String, to: String, out: Dictionary) -> void:
	var a: String = _end(sim, id, from)
	var b: String = _end(sim, id, to)
	# Already in that box is as good as a free hole in it.
	if not to.contains("/") and not is_host(id, to) and sim.peer_of(a) != "" and thing_at(id, sim.peer_of(a)) == to:
		return _nothing(out, "as_it_is", {})
	if a == "" or b == "":
		return _nothing(out, "full", {"to": called(sim, id, {}, to if b == "" else from)})
	if sim.peer_of(a) == b:
		return _nothing(out, "as_it_is", {})
	if sim.device_of(a) == sim.device_of(b):
		if sim.peer_of(a) == "":
			var swap: String = a
			a = b
			b = swap
		if sim.peer_of(a) == "":
			return _nothing(out, "both_empty", {})
		if room_of(sim, id, a) != room_of(sim, id, b):
			return _nothing(out, "too_short", {"at": _name(sim, id, a), "to": _name(sim, id, b)})
		return _move(sim, id, a, b, out)
	var first: bool = is_host(id, thing_at(id, a))
	if first and is_host(id, thing_at(id, b)):
		return _nothing(out, "two_alone", {})
	if first or is_host(id, thing_at(id, b)):
		var host: String = a if first else b
		var hole: String = b if first else a
		if sim.peer_of(host) != "":
			if on_paper(sim) and room_of(sim, id, host) != room_of(sim, id, hole):
				return _nothing(out, "too_far", {"from": _name(sim, id, host), "to": _name(sim, id, hole)})
			if room_of(sim, id, sim.peer_of(host)) != room_of(sim, id, hole):
				if room_of(sim, id, host) == room_of(sim, id, hole) or _has_long_cable(sim, id, host, hole):
					return _renew(sim, id, host, hole, out)
				return _nothing(out, "too_short", {"at": _name(sim, id, sim.peer_of(host)), "to": _name(sim, id, hole)})
			return _move(sim, id, sim.peer_of(host), hole, out)
	if room_of(sim, id, a) != room_of(sim, id, b) and not _has_long_cable(sim, id, a, b):
		return _nothing(out, "too_far", {"from": _name(sim, id, a), "to": _name(sim, id, b)})
	out["join"] = [[a, b]]
	out["cut"] = [a, b].filter(func(port_id: String) -> bool: return sim.peer_of(port_id) != "")
	out["values"] = {"from": _name(sim, id, a), "to": _name(sim, id, b)}
	out["did"] = "joined" if room_of(sim, id, a) == room_of(sim, id, b) else "joined_long"
	if not (out["cut"] as Array).is_empty():
		var at: String = str(out["cut"][0])
		out["did"] = "joined_after"
		out["values"]["other"] = _name(sim, id, sim.peer_of(at))
		var need: String = _need_through(sim, (out["cut"] as Array).map(func(port_id: String) -> int: return sim.port_at(port_id).cable_id))
		out["asks"] = str(_words("asks", "taken" if need == "" else "taken_works")).format({"at": called(sim, id, sim.firm.zeb.call["told"], at), "other": _name(sim, id, sim.peer_of(at)), "need": "" if need == "" else str(about(sim)["needs"][need]["name"])})


## The cable from `host` ends in another room, and `hole` is where it can be reached. He takes the old one out and another one from his bag.
static func _renew(sim: NetworkSim, id: String, host: String, hole: String, out: Dictionary) -> void:
	var other: String = sim.peer_of(hole)
	out["cut"] = [host] if other == "" else [host, hole]
	out["join"] = [[host, hole]]
	out["did"] = "renewed" if other == "" else "renewed_after"
	out["values"] = {"from": _name(sim, id, host), "to": _name(sim, id, hole), "other": "" if other == "" else _name(sim, id, other)}
	_ask_first(sim, out, (out["cut"] as Array).map(func(port_id: String) -> int: return sim.port_at(port_id).cable_id))


## A cable that somebody has pulled from one room to the other hangs there when it has been taken out, and can be put in again.
static func _has_long_cable(sim: NetworkSim, id: String, a: String, b: String) -> bool:
	# Some places have cables that somebody has laid through the floor, to one room.
	var down: Dictionary = Zeb.info(id).get("long", {})
	for way: Array in [[a, b], [b, a]]:
		if down.has(thing_at(id, str(way[0]))) and not is_host(id, thing_at(id, str(way[1]))) and room_of(sim, id, str(way[1])) == str(down[thing_at(id, str(way[0]))]):
			return true
	for pair: Array in sim.site_info(id)["cables"]:
		for way: Array in [[a, b], [b, a]]:
			if is_host(id, thing_at(id, str(way[0]))) and pair.has(way[0]) and room_of(sim, id, str(pair[1] if pair[0] == way[0] else pair[0])) == room_of(sim, id, str(way[1])):
				return true
	return false


## The end in `a` goes to `b`. What was in `b` takes its place.
static func _move(sim: NetworkSim, id: String, a: String, b: String, out: Dictionary) -> void:
	var far: String = sim.peer_of(a)
	var other: String = sim.peer_of(b)
	out["cut"] = [a] if other == "" else [a, b]
	out["join"] = [[far, b]] if other == "" else [[far, b], [other, a]]
	out["did"] = "moved" if other == "" else "swapped"
	if other != "" and sim.device_of(other) == sim.device_of(a):
		# It would go from a box back into the same box, so there is no place for it.
		out["join"] = [[far, b]]
		out["did"] = "pushed_out"
	out["values"] = {"to": called(sim, id, sim.firm.zeb.call["told"], b), "other": "" if other == "" else _name(sim, id, other)}
	_ask_first(sim, out, (out["cut"] as Array).map(func(port_id: String) -> int: return sim.port_at(port_id).cable_id))


## The two change places on the line in. What hangs on each of them goes with it.
static func _plan_turn(sim: NetworkSim, id: String, from: String, to: String, out: Dictionary) -> void:
	var first: String = from if _is_first(sim, id, from) else to
	var behind: String = to if first == from else from
	var its_door: String = device_of(id, first) + "/" + NetworkSim.WAN
	var new_door: String = device_of(id, behind) + "/" + NetworkSim.WAN
	var street: String = sim.peer_of(its_door)
	var cut: Array = [its_door]
	if sim.peer_of(new_door) != "":
		cut.append(new_door)
	for port_id: String in ends(sim, id, behind):
		# A cable from one of its LAN holes to the other box would make a ring.
		if port_id != new_door and sim.peer_of(port_id) != "" and _leads_to(sim, port_id, first, id):
			cut.append(port_id)
	var hole: String = ""
	for port_id: String in ends(sim, id, behind):
		if port_id != new_door and hole == "" and (sim.peer_of(port_id) == "" or cut.has(port_id)):
			hole = port_id
	if hole == "":
		return _nothing(out, "full", {"to": called(sim, id, {}, behind)})
	out["cut"] = cut
	out["join"] = [[street, new_door], [hole, its_door]]
	out["did"] = "turned"
	out["values"] = {"first": called(sim, id, {}, behind), "behind": called(sim, id, {}, first), "hole": sim.port_label(sim.dev(device_of(id, behind)), hole.get_slice("/", 1))}
	_ask_first(sim, out, cut.map(func(port_id: String) -> int: return sim.port_at(port_id).cable_id))


## Whether the cable in this end comes to that box, straight or through switches and walls.
static func _leads_to(sim: NetworkSim, port_id: String, thing: String, id: String) -> bool:
	return _piece(sim, sim.peer_of(port_id), {}).any(func(end: String) -> bool: return thing_at(id, end) == thing)


static func _ask_first(sim: NetworkSim, out: Dictionary, cables: Array) -> void:
	var need: String = _need_through(sim, cables)
	if need != "":
		out["asks"] = str(_words("asks", "works_now")).format({"need": about(sim)["needs"][need]["name"]})


static func _plan_take_out(sim: NetworkSim, id: String, from: String, out: Dictionary) -> void:
	var a: String = _end(sim, id, from)
	if sim.peer_of(a) == "":
		return _nothing(out, "took_nothing", {"from": called(sim, id, sim.firm.zeb.call["told"], from)})
	out["cut"] = [a]
	out["did"] = "taken_out"
	_ask_first(sim, out, [sim.port_at(a).cable_id])


static func _plan_address(sim: NetworkSim, id: String, from: String, to: String, out: Dictionary) -> void:
	var device: NetworkSim.SimDevice = sim.dev(device_of(id, from))
	if to == "itself":
		if device.auto:
			return _nothing(out, "asks_already", {})
		out["did"] = "asked_itself"
		out["time"] = "ask_itself"
	elif to == "outside":
		if id == ZebSame.ID:
			ZebSame.plan_outside(sim, from, out)
		else:
			ZebAlone.plan_outside(sim, from, out)
		if str(out["say"]) != "":
			return
	else:
		var like: NetworkSim.SimDevice = sim.dev(device_of(id, to))
		var there: NetworkSim.SimPort = like.ports[like.port_order[0]] as NetworkSim.SimPort
		if there.ip < 0:
			return _nothing(out, "like_none", {"to": called(sim, id, {}, to)})
		var own: NetworkSim.SimPort = device.ports[device.port_order[0]] as NetworkSim.SimPort
		if own.ip >= 0 and own.mask == there.mask and Ip.network_of(own.ip, own.mask) == Ip.network_of(there.ip, there.mask) and device.gateway == like.gateway:
			return _nothing(out, "like_same", {"ip": Ip.to_text(own.ip)})
		var ip: int = _free_like(sim, id, there)
		out["typed"] = {"ip": Ip.to_text(ip), "mask": Ip.to_text(there.mask), "gateway": Ip.to_text(like.gateway), "dns": Ip.to_text(like.dns)}
		out["did"] = "typed" if like.gateway >= 0 else "typed_bare"
		out["time"] = "give_address"
		out["values"] = {"ip": Ip.to_text(ip), "to": called(sim, id, {}, to)}
	var need: String = _need_at(sim, device.id)
	if need != "":
		out["asks"] = str(_words("asks", "works_now_address")).format({"need": about(sim)["needs"][need]["name"]})


## A number high up in the same network that nobody there has.
static func _free_like(sim: NetworkSim, id: String, there: NetworkSim.SimPort) -> int:
	var ip: int = Ip.network_of(there.ip, there.mask) + int(Zeb.value("typed_from"))
	while Array(sim._device_order).any(func(device_id: String) -> bool: return sim.site_of(device_id) == id and sim.dev(device_id).ports.values().any(func(port: NetworkSim.SimPort) -> bool: return port.ip == ip)):
		ip += 1
	return ip


## The box comes on the cable to `to`: what fed it goes in the first hole, and it goes in the second.
static func _plan_box(sim: NetworkSim, id: String, item: String, to: String, out: Dictionary) -> void:
	var box: String = str(about(sim)["brings"][item])
	out["box"] = item
	if room_name(id, to) != "":
		out["stand"] = {thing_at(id, box + "/1"): to}
		out["did"] = "box_in"
		out["values"] = {"from": "the " + str(Zeb.item(sim.firm, item)["name"]).to_lower(), "room": room_name(id, to)}
		return
	if str((about(sim).get("swaps", {}) as Dictionary).get(item, "")) == to:
		_plan_swap(sim, id, device_of(id, to), box, out)
		out["did"] = "swapped_in"
		out["gone"] = to
		if id == ZebSame.ID:
			out["did"] = "swapped_for_switch"
			out["values"]["box"] = str(Zeb.item(sim.firm, item)["name"]).to_lower()
		return
	if (things(id)[thing_at(id, box + "/1")] as Dictionary).has("at_in"):
		# It stands where the cable is that it goes on.
		out["stand"] = {thing_at(id, box + "/1"): room_now(id, sim.firm.zeb.call["told"], to)}
	if sim.dev(device_of(id, to)).dead:
		# The new one stands where the old one stood, and gets its cables in the same order.
		var holes: Array = Array(sim.dev(box).port_order).filter(func(port: String) -> bool: return port != NetworkSim.WAN)
		out["cut"] = ends(sim, id, to).filter(func(port_id: String) -> bool: return sim.peer_of(port_id) != "").slice(0, holes.size())
		for number: int in (out["cut"] as Array).size():
			(out["join"] as Array).append([sim.peer_of(out["cut"][number]), "%s/%s" % [box, holes[number]]])
		# The cables that hang loose beside it get a hole as well.
		for thing: String in near(sim, id, sim.firm.zeb.call["told"]):
			var number: int = (out["join"] as Array).size()
			if number < holes.size() and is_host(id, thing) and sim.peer_of(str(ends(sim, id, thing)[0])) == "":
				(out["join"] as Array).append([ends(sim, id, thing)[0], "%s/%s" % [box, holes[number]]])
		out["did"] = "box_instead"
		if is_gone(sim.firm.zeb.call["told"], to):
			out["did"] = "box_there_bare" if (out["join"] as Array).is_empty() else "box_there"
		out["gone"] = to
		out["values"] = {"box": str(Zeb.item(sim.firm, item)["name"]).to_lower(), "to": called(sim, id, {}, to)}
		return
	var end: String = _end(sim, id, to)
	var fed_by: String = sim.peer_of(end)
	var up: String = "%s/%s" % [box, "wan" if sim.device_kind(box) == "nat_router" else "1"]
	var down: String = "%s/%s" % [box, "lan1" if sim.device_kind(box) == "nat_router" else "2"]
	out["cut"] = [end] if fed_by != "" else []
	out["join"] = [[fed_by, up], [down, end]] if fed_by != "" else [[down, end]]
	out["did"] = "box_in" if fed_by != "" else "box_alone"
	out["values"] = {"box": str(Zeb.item(sim.firm, item)["name"]).to_lower(), "to": called(sim, id, {}, to), "up": sim.port_label(sim.dev(box), up.get_slice("/", 1)), "down": sim.port_label(sim.dev(box), down.get_slice("/", 1))}


## One router takes the place of another: every cable in the hole with the same name. A cable that he has pulled out of the old one, and that hangs loose,
## goes in the hole it was in.
static func _plan_swap(sim: NetworkSim, id: String, old: String, new: String, out: Dictionary) -> void:
	if id == ZebSame.ID:
		ZebSame.plan_swap(sim, old, new, out)
	for port_name: String in sim.dev(old).port_order if id != ZebSame.ID else PackedStringArray():
		if not sim.dev(new).port_order.has(port_name):
			continue
		var peer: String = sim.peer_of(old + "/" + port_name)
		if peer != "":
			(out["cut"] as Array).append(old + "/" + port_name)
		else:
			peer = str((sim.firm.zeb.call["told"] as Dictionary).get(ZebSlips.HUNG + port_name, ""))
			if peer == "" or sim.peer_of(peer) != "":
				continue
		if not sim.device_of(peer) in [old, new] and sim.peer_of(new + "/" + port_name) == "":
			(out["join"] as Array).append([peer, new + "/" + port_name])
	out["values"] = {"box": called(sim, id, {}, _thing_of(id, new)), "to": called(sim, id, {}, _thing_of(id, old))}
	_ask_first(sim, out, (out["cut"] as Array).map(func(port_id: String) -> int: return sim.port_at(port_id).cable_id))


static func _plan_take_back(sim: NetworkSim, id: String, from: String, out: Dictionary) -> void:
	if (about(sim).get("swaps", {}) as Dictionary).has(str(things(id)[from]["box"])):
		var old: String = str(about(sim)["swaps"][things(id)[from]["box"]])
		_plan_swap(sim, id, device_of(id, from), device_of(id, old), out)
		out["back"] = str(things(id)[from]["box"])
		out["back_again"] = old
		out["did"] = "box_back_alone" if (out["join"] as Array).is_empty() else "box_back_all"
		return
	var with_cable: Array = ends(sim, id, from).filter(func(port_id: String) -> bool: return sim.peer_of(port_id) != "")
	out["back"] = str(things(id)[from]["box"])
	out["cut"] = with_cable
	out["did"] = "box_back_alone"
	# What hung together before the box came does so again, whichever holes the cables are in by now.
	for pair: Array in _before(sim, id, device_of(id, from)):
		if pair.any(func(end: String) -> bool: return with_cable.has(sim.peer_of(end))) and pair.all(func(end: String) -> bool: return sim.is_present(sim.device_of(end)) and not is_gone(sim.firm.zeb.call["told"], thing_at(id, end)) and (sim.peer_of(end) == "" or with_cable.has(sim.peer_of(end)))):
			(out["join"] as Array).append(pair)
	var up: String = str(ends(sim, id, from)[0])
	var down: String = str(ends(sim, id, from)[1])
	if not (out["join"] as Array).is_empty():
		out["did"] = "box_back" if (out["join"] as Array).size() == 1 else "box_back_all"
	elif with_cable.has(up) and with_cable.has(down) and not (is_host(id, thing_at(id, sim.peer_of(up))) and is_host(id, thing_at(id, sim.peer_of(down)))) and sim.device_of(sim.peer_of(up)) != sim.device_of(sim.peer_of(down)):
		out["join"] = [[sim.peer_of(up), sim.peer_of(down)]]
		out["did"] = "box_back"
	var others: Array = with_cable.filter(func(port_id: String) -> bool: return not (out["join"] as Array).any(func(pair: Array) -> bool: return pair.has(sim.peer_of(port_id))))
	_ask_first(sim, out, others.map(func(port_id: String) -> int: return sim.port_at(port_id).cable_id))


## How the cables went when this box came. A game saved before that was written down has the cables that were there from the beginning.
static func _before(sim: NetworkSim, id: String, box: String) -> Array:
	var told: Dictionary = sim.firm.zeb.call["told"]
	if told.has("before:" + box):
		return Array(str(told["before:" + box]).split(" ", false)).map(func(pair: String) -> Array: return Array(pair.split("|")))
	return [] if on_paper(sim) else (sim.site_info(id)["cables"] as Array).map(func(pair: Array) -> Array: return pair.slice(0, 2))


## Written down before a box goes in, so that it can be taken out again.
static func remember_cables(sim: NetworkSim, box: String) -> void:
	sim.firm.zeb.call["told"]["before:" + box] = " ".join(PackedStringArray(_lines(sim).map(func(cable: Dictionary) -> String: return "%s|%s" % [cable["a"], cable["b"]])))


## True when these two are on the same piece of network already without the cable that would join them: then what everybody asks for goes
## round and round between them.
static func makes_a_ring(sim: NetworkSim, a: String, b: String) -> bool:
	var found: Dictionary = {}
	var queue: Array = [a]
	while not queue.is_empty():
		for beside: String in _beside(sim, str(queue.pop_front())):
			if beside == b:
				return true
			if found.has(beside):
				continue
			found[beside] = true
			var peer: String = sim.peer_of(beside)
			if peer != "" and not found.has(peer):
				found[peer] = true
				queue.append(peer)
	return false


## The other ends that a box passes on to from this one.
static func _beside(sim: NetworkSim, port_id: String) -> Array:
	var device: NetworkSim.SimDevice = sim.dev(sim.device_of(port_id))
	match device.kind:
		"switch":
			return Array(device.port_order).map(func(port: String) -> String: return device.id + "/" + port).filter(func(other: String) -> bool: return other != port_id)
		"nat_router":
			if sim.port_name_of(port_id) == NetworkSim.WAN:
				return []
			return Array(device.port_order).filter(func(port: String) -> bool: return port != NetworkSim.WAN).map(func(port: String) -> String: return device.id + "/" + port).filter(func(other: String) -> bool: return other != port_id)
		"panel":
			return [_through(sim, port_id)]
	return []


# ---------------------------------------------------------------------------
# After it

## True when nobody has asked about what this is done to: a guess. A try that somebody has a reason for may be wrong, and nobody minds.
static func is_blind(sim: NetworkSim, kind: String, from: String, to: String) -> bool:
	var id: String = str(sim.firm.zeb.call["id"])
	var told: Dictionary = sim.firm.zeb.call["told"]
	match kind:
		"cable", "take_out":
			return [from, to].any(func(what: String) -> bool: return what != "" and (what.contains("/") or is_host(id, what)) and (not told.has("cable:" + _end(sim, id, what)) or told.has("unasked:" + _end(sim, id, what))))
		"address":
			if to == "outside" and ZebAlone.is_here(sim) and ZebAlone.is_blind(sim):
				return true
			return not told.has("address:" + from) or (not to in ["itself", "outside"] and not told.has("address:" + to))
		"pool_below":
			return ZebAlone.is_blind(sim)
		"new_numbers", "open_for":
			return ZebSame.is_blind(sim, kind, to)
		"stop_lending", "lend":
			return not told.keys().any(func(key: String) -> bool: return key.begins_with("address:") or key.begins_with("tried:"))
		"restart":
			return not told.has("lamps:" + from) and not told.has("says:" + from) and not told.keys().any(func(key: String) -> bool: return key.begins_with("tried:"))
	return false


## The half hours that Jocke has told the customer it takes. That is what stands on the bill, however long it took.
static func agreed(zeb: Zeb, id: String) -> int:
	return int(Zeb.info(id)["most"]) - (1 if has_heard(zeb, id) else 0)


## At the last customer's he was told to try one thing after another. Such things are talked about, and the next one asks for less.
static func has_heard(zeb: Zeb, id: String) -> bool:
	return not zeb.done.is_empty() and int(zeb.done[-1].get("blind", 0)) >= int(Zeb.value("heard_from")) and str(zeb.done[-1]["id"]) != id and Zeb.info(id).has("heard")


## What reaches what where he is, of the things on the drawing: ["one>other"].
static func reached(sim: NetworkSim) -> Array:
	var id: String = str(sim.firm.zeb.call["id"])
	var known: Array = near(sim, id, sim.firm.zeb.call["told"])
	var out: Array = []
	for from: String in known:
		if not str(things(id)[from]["look"]) in ["pc", "phone"]:
			continue
		for to: String in known:
			if to != from and str(things(id)[to]["look"]) in ["pc", "printer", "camera"] and ZebSame.can_try(sim, from, to) and bool(reach(sim, id, from, to)["ok"]):
				out.append("%s>%s" % [from, to])
	return out


## Something else there has the same address.
static func _has_a_double(sim: NetworkSim, id: String, thing: String) -> bool:
	var own: int = address(sim, id, thing)
	return own >= 0 and things(id).keys().any(func(other: String) -> bool: return other != thing and sim.is_present(device_of(id, other)) and address(sim, id, other) == own)


## He has done it. Say what he sees now: his own words for what he did, then what is different, then whether all of it works.
## `could` is what reached() gave before it.
static func report(sim: NetworkSim, did: String, ends_touched: Array, is_blind: bool = false, could: Variant = null) -> Dictionary:
	var call: Dictionary = sim.firm.zeb.call
	var id: String = str(call["id"])
	var told: Dictionary = call["told"]
	var parts: Array = Array(did.split("\n"))
	for port_id: String in ends_touched:
		if sim.is_present(sim.device_of(port_id)):
			_tell_cable(sim, id, told, port_id)
	parts.append_array(_look_again(sim, id, told))
	var words: Dictionary = about(sim)["needs"]
	var before: Array = call["ok"]
	var now: Array = _works_now(sim)
	var news: bool = false
	var gone: bool = false
	for need: String in words:
		if now.has(need) != before.has(need):
			parts.append(_with_what(sim, str(words[need]["ok" if now.has(need) else "gone"])))
			news = true
			gone = gone or not now.has(need)
			for one: Dictionary in sim.site_info(id)["needs"]:
				if str(one["id"]) == need:
					var stopped: String = thing_at(id, str(one["from"]) + "/eth0")
					_see(told, stopped)
					if not now.has(need) and id == ZebSame.ID and not told.has(_key(stopped, "address", "")) and _has_a_double(sim, id, stopped):
						_mark_address(sim, id, told, stopped)
						parts.append(str(about(sim)["reads"]).format({"ip": Ip.to_text(address(sim, id, stopped))}))
	if not news and parts.size() == 1 and could is Array:
		# Half of it is mended, and he does not say that nothing happened.
		for pair: String in reached(sim):
			if not (could as Array).has(pair):
				var one: String = pair.get_slice(">", 0)
				var other: String = pair.get_slice(">", 1)
				told["tried:" + pair] = "yes"
				parts.append(str(_words("did", "reaches_now")).format({"thing": called(sim, id, told, one), "to": called(sim, id, told, other)}))
				break
	call["ok"] = now
	call["tries"] = int(call["tries"]) + 1
	# Everything is off while he changes it, and then he looks at all of it again.
	_take_time(sim, "look_again")
	if works(sim):
		parts.append_array(_works_lines(sim))
	elif ZebAlone.needs_notes(sim):
		# He does not ask to go home before he knows what to write down.
		parts.append_array(_works_lines(sim).slice(0, -1))
		if _still(sim) != "":
			parts.append(_still(sim))
	elif not news:
		if about(sim).has("visits") and room_works(sim, str(told["at"])):
			parts.append(_still(sim))
		else:
			parts.append((str(_words("did", "but_still")) if parts.size() > 1 else _pick(sim, _words("did", "the_same"))).format({"still": _still(sim)}))
	elif not gone and _still(sim) != "":
		parts.append(_still(sim))
	if is_blind and not now.any(func(need: String) -> bool: return not before.has(need)):
		call["blind"] = int(call["blind"]) + 1
		if int(call["blind"]) >= 2:
			# One wrong guess is nothing. After the next ones nobody knows what was changed, and he goes over everything.
			_take_time(sim, "go_over")
			# It is on the drawing now, but nobody has asked. To change it without asking is still a guess.
			for port_id: String in _see_all(sim):
				told["unasked:" + port_id] = ""
			var words_for_it: Array = _words("did", "go_over")
			parts.append(str(words_for_it[(int(call["blind"]) - 2) % words_for_it.size()]).format({"minutes": int((Zeb.value("minutes") as Dictionary)["go_over"])}))
		var noticed: Array = about(sim)["notices"]
		if int(call["blind"]) >= 2 and int(call["blind"]) - 2 < noticed.size():
			parts.append(noticed[int(call["blind"]) - 2])
	var text: String = "\n".join(PackedStringArray(parts))
	for part: String in parts:
		_say(sim, HIM, part)
	return _after(sim, text)


static func _prices(sim: NetworkSim) -> Dictionary:
	return {"s8": int(Zeb.item(sim.firm, "s8")["price"]), "r5": int(Zeb.item(sim.firm, "r5")["price"]), "r8": int(Zeb.item(sim.firm, "r8")["price"]), "w4": int(Zeb.item(sim.firm, "w4")["price"]), "how": _how_drawn(sim).format({"s8": int(Zeb.item(sim.firm, "s8")["price"])}), "line": int(sim.firm.plan_info("foretag")["price"])}


## Where he has drawn the cable to his own box, in his words, or "".
static func _how_drawn(sim: NetworkSim) -> String:
	return str(about(sim).get("how_" + str((sim.firm.zeb.call["told"] as Dictionary).get("drew", "")), ""))


## Which boxes stay there: "none", one item, or "other".
static func _way(call: Dictionary) -> String:
	var items: Array = (call["bought"] as Array).map(func(one: Dictionary) -> String: return str(one["item"]))
	if items.has("w4"):
		return "r8" if items.has("r8") else ("none" if items.size() == 1 else "other")
	return "none" if items.is_empty() else ("s8" if items == ["s8"] else "other")


## He has gone through everything where he is, so all the cables there are on the drawing. Returns the ends that were not on it before.
static func _see_all(sim: NetworkSim) -> Array:
	var id: String = str(sim.firm.zeb.call["id"])
	var told: Dictionary = sim.firm.zeb.call["told"]
	var around: Array = here(sim, id).filter(func(one: String) -> bool: return not told.has("at") or room_now(id, told, one) == str(told["at"]))
	var fresh: Array = []
	for thing: String in around:
		fresh.append_array(ends(sim, id, thing).filter(func(port_id: String) -> bool: return not told.has("cable:" + port_id) or told.has("unasked:" + port_id)))
	for thing: String in around:
		_see(told, thing)
		for port_id: String in ends(sim, id, thing):
			_tell_cable(sim, id, told, port_id)
			_mark_cable(sim, id, told, port_id)
	return fresh


## Everything he has been asked to look at he looks at once more. Returns what is different.
static func _look_again(sim: NetworkSim, id: String, told: Dictionary) -> Array:
	var out: Array = []
	var reached: Dictionary = {"yes": [], "no": []}
	var words: Dictionary = Zeb.file()["did"]
	for key: String in _sorted(told):
		var what: String = key.get_slice(":", 0)
		var rest: String = key.substr(what.length() + 1)
		if what == "address" and sim.is_present(device_of(id, rest)):
			var ip: String = Ip.to_text(address(sim, id, rest))
			if ip != str(told[key]):
				out.append(str(words["has_now" if ip != "" else "has_none_now"]).format({"thing": called(sim, id, told, rest), "ip": ip}))
			told[key] = ip
		elif what == "tried":
			var from: String = rest.get_slice(">", 0)
			var to: String = rest.get_slice(">", 1)
			var now: String = "yes" if bool(reach(sim, id, from, to)["ok"]) else "no"
			if now != str(told[key]) and to != INTERNET and not _is_need(sim, id, from, to):
				(reached[now] as Array).append(str(words["reaches_now" if now == "yes" else "not_now"]).format({"thing": called(sim, id, told, from), "to": called(sim, id, told, to)}))
			told[key] = now
	for now: String in reached:
		if (reached[now] as Array).size() <= 2:
			out.append_array(reached[now])
		else:
			out.append(str(words["more_reach" if now == "yes" else "fewer_reach"]))
	return out


## A save does not keep the order they were told in.
static func _sorted(told: Dictionary) -> Array:
	var keys: Array = told.keys()
	keys.sort()
	return keys


static func _is_need(sim: NetworkSim, id: String, from: String, to: String) -> bool:
	return (sim.site_info(id)["needs"] as Array).any(func(need: Dictionary) -> bool: return str(need["from"]) == device_of(id, from) and str(need.get("to", "")) == device_of(id, to))


## What he says when nothing came of it.
static func nothing_done(sim: NetworkSim, text: String) -> Dictionary:
	_say(sim, HIM, text)
	return _after(sim, text)


## After everything that takes time: he is sixteen, and goes home for the evening when it is late.
static func _after(sim: NetworkSim, text: String) -> Dictionary:
	if sim.firm.clock < GameDate.minutes_of(str(Zeb.value("home_by"))) or works(sim):
		return {"text": text, "works": works(sim), "went_home": false}
	var late: String = str(_words("home", "late"))
	_say(sim, HIM, late)
	go_home(sim)
	return {"text": text + "\n" + late, "works": false, "went_home": true}


## The ends of the call that can be chosen now: [{"how", "text"}].
static func can_end(sim: NetworkSim) -> Array:
	if not is_open(sim):
		return []
	var ways: Array = ["done" if works(sim) else "tomorrow"]
	if on_paper(sim) and not _lines(sim).is_empty() or ZebSlips.can_write(sim) and not ZebSlips.chosen(sim).is_empty():
		ways.push_front("take")
	return ways.map(func(how: String) -> Dictionary: return {"how": how, "text": _ending(sim, how), "warns": warning(sim) if how == "take" and on_paper(sim) else ""})


static func _ending(sim: NetworkSim, how: String) -> String:
	return str(about(sim)["take"]) if how == "take" and about(sim).has("take") else str(_words("you", how))


# What can be seen on the paper

## Why the drawing will not hold, in one sentence, or "". Only what somebody can see who looks at the paper: the sockets lead where it says on them,
## unless he has told where they come out. It is read from the lines alone, so that nothing is tried and nothing given away.
static func warning(sim: NetworkSim) -> String:
	if about(sim).has("idea"):
		# It hangs there today and works. Only what would stop is said. Who gets in is for the player to ask.
		for need: Dictionary in sim.how_site(str(sim.firm.zeb.call["id"]))["needs"]:
			if not bool(need["ok"]):
				return str(_words("warns", "stops")).format({"need": about(sim)["needs"][need["id"]]["name"]})
		return ""
	var id: String = str(sim.firm.zeb.call["id"])
	var told: Dictionary = sim.firm.zeb.call["told"]
	var sides: Dictionary = _believed(sim, id, told)
	var router: String = ""
	var fibre: String = str(sim.site_info(id)["line"]["box"])
	for thing: String in here(sim, id):
		if str(things(id)[thing]["look"]) == "router":
			router = thing
	var values: Dictionary = {"router": called(sim, id, {}, router)}
	if room_now(id, told, router) == "":
		return _warn("nowhere", values)
	var street: String = str(ends(sim, id, fibre)[0])
	if sim.peer_of(street) == "":
		return _warn("fibre_none", values)
	var outside: Array = _piece(sim, street, sides)
	values["on_label"] = _on_label(id, told, outside)
	var device: String = device_of(id, router)
	var inside: Array = []
	for port_id: String in ends(sim, id, router):
		if not port_id.ends_with("/" + NetworkSim.WAN):
			inside = _piece(sim, port_id, sides)  # the LAN holes are one box
			break
	if not outside.has(device + "/" + NetworkSim.WAN):
		return _warn("fibre_astray", values)
	if outside.any(func(port_id: String) -> bool: return inside.has(port_id)):
		return _warn("mixed", values)
	for need: Dictionary in sim.site_info(id)["needs"]:
		for host: String in [str(need["from"]), str(need.get("to", ""))]:
			if host == "":
				continue
			var end: String = host + "/eth0"
			values["thing"] = called(sim, id, {}, end)
			if sim.peer_of(end) == "":
				return _warn("bare", values)
			if outside.has(end):
				return _warn("street", values)
			if not inside.has(end):
				values["on_label"] = _on_label(id, told, _piece(sim, end, sides))
				return _warn("astray", values)
	return ""


static func _warn(key: String, values: Dictionary) -> String:
	var text: String = str(_words("warns", key)).format(values)
	text = text.left(1).to_upper() + text.substr(1)
	if key in ["nowhere", "fibre_none", "bare"] or str(values["on_label"]) == "":
		return text
	return str(_words("warns", "on_label")).format({"number": values["on_label"]}) + " " + text


## What it says on two sockets that are taken for one cable only because it says the same on both, when they are on this piece. "" when nobody has to guess.
static func _on_label(id: String, told: Dictionary, piece: Array) -> String:
	for pair: Array in Zeb.info(id).get("reads_as", []) as Array:
		for port_id: String in piece:
			if port_id.get_slice("/", 1) == str(pair[0]) and is_wall(id, port_id) and not told.has("through:" + port_id):
				return str(pair[0]).substr(1)
	return ""


static func is_wall(id: String, port_id: String) -> bool:
	return str(things(id)[thing_at(id, port_id)]["look"]) == "wall"


## Where each socket comes out, for somebody who has the paper and what Zeb has told: {end: end}.
static func _believed(sim: NetworkSim, id: String, told: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	var left: Array = []
	var wall: String = ""
	for thing: String in here(sim, id):
		if str(things(id)[thing]["look"]) == "wall":
			wall = device_of(id, thing)
			for port_id: String in ends(sim, id, thing):
				if told.has("through:" + port_id):
					out[port_id] = str(told["through:" + port_id])
				else:
					left.append(port_id)
	for pair: Array in Zeb.info(id).get("reads_as", []) as Array:
		var a: String = "%s/%s" % [wall, pair[0]]
		var b: String = "%s/%s" % [wall, pair[1]]
		if left.has(a) and left.has(b):
			out[a] = b
			out[b] = a
			left.erase(a)
			left.erase(b)
	if left.size() == 2:
		# The others have been told, so these two are one cable.
		out[left[0]] = left[1]
		out[left[1]] = left[0]
	return out


## All the ends that are on one piece of network with this one, on paper.
static func _piece(sim: NetworkSim, start: String, sides: Dictionary) -> Array:
	var found: Array = [start]
	var queue: Array = [start]
	while not queue.is_empty():
		var port_id: String = str(queue.pop_front())
		var next: Array = [str(sides.get(port_id, ""))] if sim.device_kind(sim.device_of(port_id)) == "panel" else _beside(sim, port_id)
		for other: String in next + [sim.peer_of(port_id)]:
			if other != "" and not found.has(other):
				found.append(other)
				queue.append(other)
	return found


# ---------------------------------------------------------------------------

## The cables there, or on paper the lines. The one that comes in from the street is nobody's to draw.
static func _lines(sim: NetworkSim) -> Array:
	var id: String = str(sim.firm.zeb.call["id"])
	return sim._cables.values().filter(func(cable: Dictionary) -> bool: return thing_at(id, str(cable["a"])) != "" and thing_at(id, str(cable["b"])) != "")


## Nothing works yet, and he goes home. He goes back on the next working day.
static func go_home(sim: NetworkSim) -> void:
	var zeb: Zeb = sim.firm.zeb
	ZebSlips.night(sim)
	zeb.call["state"] = Zeb.WAITS
	zeb.call["asks"] = {}
	zeb.ring_day = GameDate.add_working_days(sim.firm.day, 1)
	sim.remove_person(Zeb.WHO)


static func hang_up(sim: NetworkSim, how: String) -> Dictionary:
	_say(sim, YOU, _ending(sim, how))
	if how == "take" and about(sim).has("slips"):
		var goes: String = ZebSlips.run(sim)
		_say(sim, HIM, goes)
		return {"text": goes, "today": sim.firm.zeb.ring_day == sim.firm.day}
	if how == "take":
		var said: String = "\n".join(PackedStringArray(about(sim)["takes"]))
		for line: String in about(sim)["takes"]:
			_say(sim, HIM, line)
		for cable: Dictionary in _lines(sim):
			sim.firm.zeb.call["told"][_planned(str(cable["a"]), str(cable["b"]))] = ""
		sim.firm.zeb.call["paper"] = TAKEN
		go_home(sim)
		if about(sim).has("idea"):
			FullDays.plan_report(sim.firm)
		return {"text": said}
	if how == "tomorrow":
		var text: String = str(about(sim).get("told", _words("home", "told"))).format({"called": about(sim)["called"]})
		_say(sim, HIM, text)
		go_home(sim)
		return {"text": text}
	return finish(sim)


## He has put everything in as it was drawn. Now it shows whether the drawing was right.
static func built(sim: NetworkSim, lines: int) -> void:
	var call: Dictionary = sim.firm.zeb.call
	var words: Dictionary = about(sim)
	var minutes: int = lines * int((Zeb.value("minutes") as Dictionary)["build"])
	call["minutes"] = int(call["minutes"]) + minutes  # before he rang
	call["ok"] = _works_now(sim)
	for line: String in words["built"]:
		_say(sim, HIM, line.format({"lines": lines}))
	if words.has("idea"):
		_built_idea(sim, words)
		return
	for need: String in words["needs"]:
		if (call["ok"] as Array).has(need):
			_say(sim, HIM, str(words["needs"][need]["ok"]))
	for need: String in words["needs"]:
		if not (call["ok"] as Array).has(need):
			_say(sim, HIM, str(words["needs"][need]["off"]))
	if not works(sim):
		_say(sim, HIM, str(words["built_wrong"]))
		return
	_say(sim, HIM, str(words["built_right"]))
	for line: String in _works_lines(sim).slice((words["works"] as Array).size()):
		_say(sim, HIM, line)


## The customer has had it for a day. What it lets people do they have found out by now.
static func _built_idea(sim: NetworkSim, words: Dictionary) -> void:
	if works(sim):
		for line: String in [words["built_right"]] + _works_lines(sim):
			_say(sim, HIM, line)
		return
	var off: Array = (words["needs"] as Dictionary).keys().filter(func(need: String) -> bool: return need != "apart" and not (sim.firm.zeb.call["ok"] as Array).has(need))
	for need: String in off:
		_say(sim, HIM, str(words["needs"][need]["off"]))
	if got_at(sim) != "":
		sim.firm.zeb.call["told"]["saw"] = ""
	if off.is_empty():
		for line: String in words["noticed"][got_at(sim)]:
			_say(sim, HIM, line)
	elif got_at(sim) != "":
		_say(sim, HIM, _with_what(sim, str(words["needs"]["apart"]["off"])))
	_say(sim, HIM, str(words["built_wrong"]))


static func _works_lines(sim: NetworkSim) -> Array:
	var out: Array = (about(sim)["works"] as Array).duplicate()
	if about(sim).has("works_ways"):
		var way: String = _way(sim.firm.zeb.call)
		if way == "s8" and (about(sim)["works_ways"] as Dictionary).has("idle") and _is_idle(sim, str(about(sim)["brings"]["s8"])):
			way = "idle"
		if ZebSame.is_here(sim):
			way = ZebSame.way(sim)
		# What he says of one network is about his box, and it can be made without it.
		if not ZebSame.is_here(sim) or way == ZebSame.APART or sim.is_present(ZebSame.SWITCH):
			out.append(str(about(sim)["works_ways"][way]).format(_prices(sim)))
	out.append(str(about(sim)["ends_it"]))
	return out


## A box that only joins one cable to one other.
static func _is_idle(sim: NetworkSim, box: String) -> bool:
	return sim.is_present(box) and Array(sim.dev(box).port_order).filter(func(port: String) -> bool: return sim.peer_of(box + "/" + port) != "").size() < 3


## A box from his bag was always drawn in the same room, whatever cable it was put on, and then it could be joined to things in both. In a call from
## then it stands where most of its cables are, and one that would have to go from one room to another is out again.
static func move_old_boxes(sim: NetworkSim) -> void:
	var call: Dictionary = sim.firm.zeb.call
	if call.is_empty() or on_paper(sim) or not about(sim).has("brings"):
		return
	var id: String = str(call["id"])
	var told: Dictionary = call["told"]
	for box: String in (about(sim)["brings"] as Dictionary).values():
		if not sim.is_present(box) or told.has("stands:" + box) or not (things(id)[box] as Dictionary).has("at_in"):
			continue
		var rooms: Array = ends(sim, id, box).filter(func(port_id: String) -> bool: return sim.peer_of(port_id) != "").map(func(port_id: String) -> String: return room_of(sim, id, sim.peer_of(port_id)))
		var its: String = room_now(id, told, box)
		for room: String in rooms:
			if rooms.count(room) > rooms.count(its):
				its = room
		told["stands:" + box] = its
		for port_id: String in ends(sim, id, box):
			var peer: String = sim.peer_of(port_id)
			if peer == "" or room_of(sim, id, peer) == its:
				continue
			sim.disconnect_cable(sim.port_at(port_id).cable_id)
			for end: String in [port_id, peer]:
				_tell_cable(sim, id, told, end)
			if str(call["state"]) == Zeb.OPEN:
				_say(sim, HIM, str(_words("did", "too_long")).format({"from": where(sim, id, told, port_id), "to": where(sim, id, told, peer)}))


## Whose the box is that he puts in: with two customers the one he is at.
static func bill_name(sim: NetworkSim) -> String:
	var at: String = str((sim.firm.zeb.call["told"] as Dictionary).get("at", ""))
	for room: Dictionary in about(sim)["rooms"]:
		if str(room["id"]) == at and room.has("title"):
			return str(room["title"])
	return str(about(sim)["bill_name"])


## He has come to one of two customers. Returns the lines he says. What he can do by himself ZebHands does after it.
static func arrive(sim: NetworkSim, room: String) -> Array:
	var call: Dictionary = sim.firm.zeb.call
	var told: Dictionary = call["told"]
	var id: String = str(call["id"])
	var words: Dictionary = about(sim)["visits"][room]
	var first: bool = not told.has("been:" + room)
	var second: bool = told.keys().any(func(key: String) -> bool: return key.begins_with("been:"))
	told["at"] = room
	if not first:
		return [str(words["back"])]
	told["been:" + room] = ""
	var out: Array = (words["arrive"] as Array).duplicate()
	if int(call["days"]) > 1 and words.has("overnight"):
		out.append(words["overnight"])
	elif second and words.has("second"):
		sim.firm.clock += int(words["second_takes"])
		call["minutes"] = int(call["minutes"]) + int(words["second_takes"])
		out.append(str(words["second"]).format({"waits": int(words["second_takes"])}))
	for thing: String in words["start"]:
		_see(told, thing)
	return out


## The half hours he has been there: from when he came, and once more for each day he had to go back.
static func halves(call: Dictionary) -> int:
	return ceili((int(call["minutes"]) + int(call["days"]) * int(Zeb.value("there_before"))) / 30.0)


## It works, and he goes home. The customer pays for what was agreed: whoever knows what to do before he does it has the time left over.
static func finish(sim: NetworkSim) -> Dictionary:
	var zeb: Zeb = sim.firm.zeb
	var call: Dictionary = zeb.call
	var words: Dictionary = about(sim)
	var id: String = str(call["id"])
	var spent: int = halves(call)
	var billed: int = agreed(zeb, id)
	if id == ZebSame.ID:
		# There are two prices, and it goes by what was built.
		billed = ZebSame.billed(sim)
		call["told"]["way"] = ZebSame.way(sim)
	@warning_ignore("integer_division")
	var amount: int = billed * int(Zeb.value("sold")) / 2
	var tries: int = int(call["tries"])
	var best: int = int(words["best"]) if id != ZebSame.ID else ZebSame.best(sim)
	var ends_words: Dictionary = Zeb.file()["ends"]
	var at_once: Array = ends_words["first"]
	var parts: Array = [str(at_once[mini(_turn(zeb), at_once.size() - 1)] if tries <= best else _by_turn(zeb, ends_words["few" if tries <= best + 2 else "many"]))]
	if tries > best and (call["told"] as Dictionary).has(ZebSlips.WHOLE):
		parts[0] = str(words["all_on_it"])
	parts.append_array(words["thanks"])
	if words.has("thanks_later"):
		var free: int = _free_ports(sim, id)
		parts.append(str(words["thanks_later"]["free" if free >= 2 else "full"]).format({"free": free}))
	parts.append(str(_by_turn(zeb, ends_words["bill" if billed == spent else ("bill_most" if spent > billed else "bill_quick")])).format({"hours": Zeb.hours_text(billed), "worked": Zeb.hours_text(spent)}))
	var paid_for: int = 0
	for one: Dictionary in call["bought"]:
		paid_for += int(one["price"])
	zeb.done.append({"id": id, "day": sim.firm.day, "halves": spent, "billed": billed, "amount": amount, "parts": paid_for, "told": (call["told"] as Dictionary).duplicate(), "tries": tries, "blind": int(call["blind"])})
	zeb.worked += spent
	zeb.owed.append({"id": id, "halves": billed, "amount": amount, "parts": call["bought"].duplicate(true)})
	zeb.call = {}
	zeb.ring_day = zeb.next_ring(sim.firm.day, sim.firm)
	if id == ZebAlone.ID:
		ZebAlone.plan_mum(sim.firm)
	sim.remove_person(Zeb.WHO)
	return {"text": "\n".join(PackedStringArray(parts)), "finished": id, "hours": Zeb.hours_text(billed), "amount": amount, "parts": paid_for}


## Free ports in the boxes that have come to the kiosk, for what the customer wants there later.
static func _free_ports(sim: NetworkSim, id: String) -> int:
	var count: int = 0
	for thing: String in here(sim, id):
		if (things(id)[thing] as Dictionary).has("box"):
			count += ends(sim, id, thing).filter(func(port_id: String) -> bool: return sim.peer_of(port_id) == "" and not port_id.ends_with("/" + NetworkSim.WAN)).size()
	return count


# ---------------------------------------------------------------------------

## The open call, for the state.
static func snapshot(sim: NetworkSim) -> Dictionary:
	var call: Dictionary = sim.firm.zeb.call
	var words: Dictionary = about(sim)
	var id: String = str(call["id"])
	var needs: Array = []
	var picks: bool = ZebAlone.needs_notes(sim)
	for need: String in words["needs"]:
		needs.append({"id": need, "name": words["needs"][need]["name"], "ok": (call["ok"] as Array).has(need)})
	return {"id": id, "place": words["place"], "title": words["title"], "customer": words["customer"], "agreed": Zeb.hours_text(agreed(sim.firm.zeb, id)) if id != ZebSame.ID else ZebSame.agreed_text(sim), "eyes": (words.get("eyes", {}) as Dictionary).duplicate(), "proposal": ZebSame.proposal(sim), "paper": on_paper(sim), "idea": words.has("idea"), "at": str((call["told"] as Dictionary).get("at", "")), "minutes": call["minutes"], "tries": call["tries"], "said": (call["said"] as Array).duplicate(true), "asks": (call["asks"] as Dictionary).duplicate(),
			"date": GameDate.of(sim.firm.day)["text"], "needs": needs if (call["told"] as Dictionary).has("customer:need") or works(sim) else [], "works": works(sim), "can_ask": can_ask(sim), "can_suggest": can_suggest(sim), "can_end": can_end(sim), "drawing": drawing(sim, id, call["told"], call["asks"]),
			"folder_drawing": ZebAlone.folder_drawing(sim), "notes_pick": picks, "notes_choices": ZebAlone.notes_choices() if picks else [],
			"slips": ZebSlips.lines(sim), "hint": hint(sim), "customer_asks": _customer_asks(sim).map(func(what: String) -> Dictionary: return {"what": what, "text": words["customer_asks"][what]["you"]}),
			"bag": (words.get("brings", {}) as Dictionary).keys().map(func(item: String) -> Dictionary: return {"item": item, "name": Zeb.item(sim.firm, item)["name"], "price": int(Zeb.item(sim.firm, item)["price"]), "used": sim.is_present(str(words["brings"][item])), "carried": not words.has("visits") or str((call["told"] as Dictionary).get("bag", "")) == item})}


## Where the player stands, for what Jocke says when he is asked: {"key": what is wrong now, or "", "skip": how many of his ordinary hints have been
## found out already, "thing", "box"}. Only the bowling hall has more than one way that stops half way.
static func hint(sim: NetworkSim) -> Dictionary:
	var id: String = str(sim.firm.zeb.call["id"])
	var told: Dictionary = sim.firm.zeb.call["told"]
	var out: Dictionary = {"key": "", "skip": 0, "thing": "", "box": ""}
	if id == "two":
		return _hint_two(sim, out)
	if about(sim).has("idea"):
		return _idea_hint(sim, id, told, out)
	if about(sim).has("slips"):
		return ZebSlips.hint(sim, out)
	if id == ZebAlone.ID:
		out = ZebAlone.hint(sim, out)
		if str(out["key"]) == "" and int(out["skip"]) == 0 and not told.has("customer:new") and not told.has("thing:" + ZebAlone.HELP):
			# Nobody has said that there is a new computer, so Jocke does not speak of one.
			out["key"] = "ask_new"
		return out
	if id == ZebSame.ID:
		return ZebSame.hint(sim, out)
	if id != "bowling":
		return out
	if told.has("through:b_wall/k2"):
		out["skip"] = 1
		if ends(sim, id, "b_box").all(func(port_id: String) -> bool: return told.has("cable:" + port_id)):
			out["skip"] = 2
	var is_on: Callable = func(end: String) -> bool: return sim.peer_of(end) != ""
	for thing: String in ["b_desk", "b_lanes", "b_kiosk"]:
		if not is_on.call(str(ends(sim, id, thing)[0])):
			return out.merged({"key": "bare", "thing": called(sim, id, {}, thing)}, true)
	if sim.is_present("b_r5"):
		if is_on.call("b_r5/wan"):
			return out.merged({"key": "behind_desk" if room_now(id, told, "b_r5") == "desk" else "behind"}, true)
		if sim.dev("b_r5").nets[0].dhcp_on:
			return out.merged({"key": "lends"}, true)
	var has_card: bool = is_on.call(str(ends(sim, id, "b_card")[0]))
	var in_wall: bool = sim.peer_of(str(ends(sim, id, "b_card")[0])) == "b_wall/k2" and not is_on.call("b_wall/s2")
	for box: String in ["b_s8", "b_r5"]:
		if not sim.is_present(box) or _end(sim, id, box) == "":
			continue
		var name: String = proper(sim, called(sim, id, {}, box))
		if room_now(id, told, box) == "kiosk" and (not has_card or in_wall):
			return out.merged({"key": "free", "box": name}, true)
		if room_now(id, told, box) == "desk" and in_wall and _end(sim, id, "b_box") == "":
			return out.merged({"key": "far_end_box", "box": name}, true)
		if room_now(id, told, box) == "desk" and not has_card and not is_on.call("b_wall/s2"):
			return out.merged({"key": "free_far", "box": name}, true)
	if in_wall:
		return out.merged({"key": "far_end" if _end(sim, id, "b_box") == "" else "far_end_free"}, true)
	if is_on.call("b_wall/s2") and not has_card:
		return out.merged({"key": "near_end"}, true)
	return out


## The same for the evening with two customers. "thing" can also be the place he should go to, and "box" the one where he is.
static func _hint_two(sim: NetworkSim, out: Dictionary) -> Dictionary:
	var id: String = "two"
	var told: Dictionary = sim.firm.zeb.call["told"]
	var at: String = str(told.get("at", ""))
	if at == "":
		return out
	if room_works(sim, at):
		for room: Dictionary in Zeb.info(id)["rooms"]:
			if not room_works(sim, str(room["id"])):
				return out.merged({"key": "go_on", "thing": room["name"], "box": room_name(id, at)}, true)
		return out
	if at != "bakery":
		return out
	for box: String in ["bun_s8", "bun_r5"]:
		if not sim.is_present(box):
			continue
		for thing: String in ["bun_shop", "bun_oven", "bun_print"]:
			var peer: String = sim.peer_of(str(ends(sim, id, thing)[0]))
			if peer == "":
				return out.merged({"key": "bare", "thing": called(sim, id, {}, thing), "box": proper(sim, called(sim, id, {}, box))}, true)
			if peer == "bun_r5/" + NetworkSim.WAN:
				return out.merged({"key": "outside", "thing": called(sim, id, {}, thing)}, true)
		var none: Array = ["bun_shop", "bun_oven", "bun_print"].filter(func(thing: String) -> bool: return address(sim, id, thing) == -1)
		if not none.is_empty() and box == "bun_r5":
			return out.merged({"key": "lends_not"}, true)
		if none.size() == 3:
			return out.merged({"key": "nobody"}, true)
		if none.has("bun_print"):
			return out.merged({"key": "printer_none", "thing": called(sim, id, {}, "bun_oven" if none.has("bun_shop") else "bun_shop")}, true)
		if not none.is_empty():
			return out.merged({"key": "no_address", "thing": called(sim, id, {}, str(none[0]))}, true)
		return out.merged({"key": "apart"}, true)
	if ends(sim, id, "bun_old").all(func(port_id: String) -> bool: return told.has("cable:" + port_id)) and ["bun_shop", "bun_oven"].all(func(thing: String) -> bool: return told.has("address:" + thing)):
		out["skip"] = 1
	return out


## Over his own drawing: who gets in, how far they come, and which of the two boxes stops what. Then what the player has made of it.
static func _idea_hint(sim: NetworkSim, id: String, told: Dictionary, out: Dictionary) -> Dictionary:
	if on_paper(sim):
		if told.has("saw"):
			out["skip"] = 2
		elif told.has(_key(str(about(sim)["idea"]["air"]), "who", "")) or told.has("customer:private"):
			out["skip"] = 1
	for need: Dictionary in sim.how_site(id)["needs"]:
		if not bool(need["ok"]):
			return out.merged({"key": "stops", "thing": str(about(sim)["needs"][need["id"]]["name"])}, true)
	if got_at(sim) != "" and here(sim, id).any(func(thing: String) -> bool: return sim.dev(device_of(id, thing)).nets.size() > 1):
		return out.merged({"key": "shared"}, true)
	if on_paper(sim) and told.has("saw") and got_at(sim) == "":
		return out.merged({"key": "holds"}, true)
	return out


static func _planned(a: String, b: String, how: String = "planned") -> String:
	return "%s:%s>%s" % ([how, a, b] if a < b else [how, b, a])


## The drawing of a call that is over: it works, so he has filled in the cables nobody asked him about. What is kept in the save is still only what
## he was asked. A box that he has taken away stays as it was.
static func finished_drawing(sim: NetworkSim, id: String, told: Dictionary) -> Dictionary:
	var all: Dictionary = told.duplicate()
	for thing: String in seen(sim, id, told):
		if is_gone(told, thing):
			continue
		for port_id: String in ends(sim, id, thing):
			if not all.has("cable:" + port_id):
				_tell_cable(sim, id, all, port_id)
			if is_wall(id, port_id) and not all.has("through:" + port_id):
				all["through:" + port_id] = _through(sim, port_id)
	return drawing(sim, id, all, {})


## The same drawing, made once and shared until it would come out in another way: he has been in more places every month, and hardly anything
## changes where he is done.
static func kept_drawing(sim: NetworkSim, id: String, told: Dictionary) -> Dictionary:
	var made_of: Array = _made_of(sim, id, told)
	if not sim._drawn.has(id) or sim._drawn[id]["made_of"] != made_of:
		sim._drawn[id] = {"made_of": made_of, "drawing": Kept.locked(finished_drawing(sim, id, told))}
	return sim._drawn[id]["drawing"]


## Everything that finished_drawing() goes by. Every device of the place is one of the things, so what is lit follows from the cables and from who has power.
static func _made_of(sim: NetworkSim, id: String, told: Dictionary) -> Array:
	var out: Array = [told.duplicate(), str(sim.firm.zeb.call.get("id", "")) == id and on_paper(sim)]
	for thing: String in things(id):
		var device: NetworkSim.SimDevice = sim.dev(device_of(id, thing))
		if device == null:
			out.append(thing)
			continue
		out.append_array([sim.is_present(device.id), sim.has_power(device.id), device.dead, device.auto, device.net_limit, (device.ports[device.port_order[0]] as NetworkSim.SimPort).ip])
		for port_name: String in device.port_order:
			out.append(sim._cables.get((device.ports[port_name] as NetworkSim.SimPort).cable_id, {}))
		for net: RouterNet in device.nets:
			out.append([net.id, net.ip, net.port, net.tag])
	return out


## The drawing of a place, with only what he has told. `asks` is what he has asked about before he does it: it is drawn as a suggestion.
static func drawing(sim: NetworkSim, id: String, told: Dictionary, asks: Dictionary) -> Dictionary:
	var words: Dictionary = Zeb.info(id)
	var out: Dictionary = {"id": id, "title": words["title"], "rooms": (words["rooms"] as Array).duplicate(true), "things": [], "lines": [], "tried": []}
	var is_plan: bool = str(sim.firm.zeb.call.get("id", "")) == id and on_paper(sim)
	var instead: Dictionary = {}
	if words.has("idea") or id == ZebSame.ID:
		# A box that has taken the place of another is drawn where that one was, and nothing is left of the old one there: not its holes, not its address.
		for box: String in (words.get("swaps", {}) as Dictionary):
			if sim.is_present(device_of(id, str(words["brings"][box]))) and is_gone(told, str(words["swaps"][box])):
				instead[str(words["brings"][box])] = str(words["swaps"][box])
	for thing: String in seen(sim, id, told):
		if instead.values().has(thing):
			continue
		var facts: Dictionary = things(id)[thing]
		var room: String = room_now(id, told, thing)
		var entry: Dictionary = {"id": thing, "look": facts["look"], "gone": is_gone(told, thing), "room": room, "name": facts.get("drawn", facts["name"]), "at": facts["at_in"][room] if facts.has("at_in") else facts["at"], "says": facts["says"] if told.has("says:" + thing) else "",
				"address": {"known": told.has("address:" + thing), "text": Ip.to_text(address(sim, id, thing)) if told.has("address:" + thing) else "",
						"how": _how_it_got_it(sim, id, thing, told) if told.has("address:" + thing) else ""}, "ends": [],
				"air": words.has("idea") and thing == str(words["idea"]["air"]), "his": words.has("idea") and (thing in [str(words["idea"]["air"]), str(words["idea"]["phone"])] or thing == str(words["idea"]["switch"]) and str(told.get("drew", "")) == "switch"), "there": words.has("idea") and thing != str(words["idea"]["air"]) and (not facts.has("box") or told.has("carried:" + thing))}
		if str(facts["look"]) == "router":
			entry["lends"] = ZebAlone.lends_entry(told, thing)
		if instead.has(thing):
			entry["at"] = things(id)[str(instead[thing])]["at"]
		for port_id: String in ends(sim, id, thing):
			var known: bool = told.has("cable:" + port_id)
			(entry["ends"] as Array).append({"id": port_id, "name": port_name(sim, id, told, port_id), "known": known, "to": sim.peer_of(port_id) if known else "",
					"own": sim.dev(device_of(id, thing)).net_limit > 1 and _net_at(sim.dev(device_of(id, thing)), port_id) >= 0, "lamp": "" if not told.has("lamps:" + thing) else ("on" if NightPower._is_lit(sim, port_id) else "off")})
			if known and sim.peer_of(port_id) != "" and port_id < sim.peer_of(port_id):
				(out["lines"] as Array).append({"a": port_id, "b": sim.peer_of(port_id), "known": "told", "idea": told.has(_planned(port_id, sim.peer_of(port_id), "idea")), "planned": is_plan or told.has(_planned(port_id, sim.peer_of(port_id))), "alone": told.has(_planned(port_id, sim.peer_of(port_id), "alone"))})
			if told.has("through:" + port_id) and port_id < str(told["through:" + port_id]):
				(out["lines"] as Array).append({"a": port_id, "b": told["through:" + port_id], "known": "wall", "planned": false, "alone": false})
		(out["things"] as Array).append(entry)
	if str(asks.get("kind", "")) == "cable":
		(out["lines"] as Array).append({"a": asks["from"], "b": asks["to"], "known": "suggested", "planned": false, "alone": false})
	for key: String in _sorted(told):
		if key.begins_with("tried:") and not instead.values().any(func(old: String) -> bool: return old in [key.trim_prefix("tried:").get_slice(">", 0), key.get_slice(">", 1)]):
			(out["tried"] as Array).append({"from": key.trim_prefix("tried:").get_slice(">", 0), "to": key.get_slice(">", 1), "ok": str(told[key]) == "yes"})
	return out
