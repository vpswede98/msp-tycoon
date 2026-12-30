extends "res://tests/case_orders.gd"
## From the day the fibre is in until the garage answers by name, by a player who does what the
## yellow marks and the yellow note say. He may have put any cable anywhere, and typed anything,
## before he starts to listen. Same rules as in test_first_evening_orders.gd.

const LIMIT := 26
## Where PC-1's cable goes, and PC-2's.
const PC1_ENDS: PackedStringArray = ["switch/1", "", "router/eth0", "router5/lan2"]
const PC2_ENDS: PackedStringArray = ["switch/2", "", "router/eth1", "router5/lan3"]
const OLD_ENDS: PackedStringArray = ["eth0", "", "both"]                    ## the old router's cables to the switch
const NEW_ENDS: Array = [["", ""], ["fibre/lan", ""], ["fibre/lan", "switch/24"], ["switch/9", ""], ["", "switch/24"]]  ## INTERNET and port 1
## PC-1's address, mask, gateway and DNS server.
const PC_SETTINGS: Array = [["192.168.1.10", M, "192.168.1.1", ""], ["", "", "", ""], ["10.0.5.2", M, "10.0.5.1", "10.0.5.1"], ["192.168.1.1", M, "", ""],
		["192.168.0.7", M, "", "198.51.100.53"], ["192.168.1.10", "255.255.255.128", "192.168.1.9", ""]]
const INSIDE: PackedStringArray = ["", "192.168.1.1", "10.0.5.1"]
const OUTSIDE: PackedStringArray = ["", "auto", "203.0.113.58", "203.0.113.99"]

static var _saves: Dictionary = {}
static var _known: Dictionary = {}
static var _read: Dictionary = {}
var _isp: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/isp.json")) as Dictionary


## see: a cable was asked for into a router with both ports full.
func test_no_cable_is_asked_for_into_a_full_router() -> void:
	var h: GameHost = _ready_for("foretag", false)
	_cabling(h, "switch/1", "router/eth1", "eth0", ["", ""])
	var state: Dictionary = h.get_state()
	equal(Guide.targets(state), {"kind": "thing", "thing": "pricelist"}, "the price list, and no cable")
	check(_words(state, "say").contains("Both ports on the old router are taken"), "he says that it is full: " + _words(state, "say"))
	unplug(h, "pc2/eth0")
	check(not _words(h.get_state(), "say").contains("taken"), "and not when it isn't")


func test_the_arrow_is_at_what_the_words_say() -> void:
	for plan: String in ["foretag", "villa"]:
		var h: GameHost = _ready_for(plan, true)
		_cabling(h, "switch/1", "switch/2", "", ["fibre/lan", "switch/24"])
		pc(h, "pc1", "192.168.1.10", M, "192.168.1.1")
		does(h, SetRouterLanCommand.new("router5", "192.168.1.1", M))
		equal(Guide.step(h.get_state()), "router_internet", plan)
		var fixed: bool = plan == "foretag"
		equal(Guide.targets(h.get_state())["field"], "internet_fixed" if fixed else "internet", plan + ": the choice he names")
		check(_words(h.get_state(), "say").contains("choose Fixed address" if fixed else "choose Get the address from the ISP"), plan + ": " + _words(h.get_state(), "say"))


## The switch for NAT is right already, so the card asks for the ping and not for the switch.
func test_nat_is_not_asked_for_twice() -> void:
	var h: GameHost = _ready_for("foretag", true)
	_cabling(h, "switch/1", "switch/2", "", ["fibre/lan", "switch/24"])
	pc(h, "pc1", "192.168.1.10", M, "192.168.1.1")
	does(h, SetRouterLanCommand.new("router5", "192.168.1.1", M))
	internet(h, "203.0.113.58")
	ping(h, "pc1", "203.0.113.1")
	check(_words(h.get_state(), "where").contains("Switch NAT off"), "first the switch")
	does(h, SetNatCommand.new("router5", false))
	check(_words(h.get_state(), "where").contains("ping 203.0.113.1") and not _words(h.get_state(), "where").contains("NAT"), "then the ping: " + _words(h.get_state(), "where"))
	ping(h, "pc1", "203.0.113.1")
	check(_words(h.get_state(), "where").contains("Switch NAT on"), "then the switch")
	does(h, SetNatCommand.new("router5", true))
	check(_words(h.get_state(), "where").contains("ping 198.51.100.10") and not _words(h.get_state(), "where").contains("NAT"), "then further out")


func test_before_the_new_router_is_ordered() -> void:
	var tried: int = 0
	for one: String in ["switch/1", "", "router/eth0"]:
		for two: String in ["switch/2", "", "router/eth1"]:
			for old: String in OLD_ENDS:
				for fibre_end: String in ["", "router/eth0", "router/eth1", "switch/9"]:
					var h: GameHost = _ready_for("foretag", false)
					if not _cabling(h, one, two, old, [fibre_end, ""], false):
						continue
					tried += 1
					var state: Dictionary = h.get_state()
					equal(Guide.targets(state)["thing"], "pricelist", "a new router, whatever is plugged in: " + Guide.step(state))
					does(h, OrderItemCommand.new("r5"))
					equal(Guide.step(h.get_state()), "wait_router", "and then he waits")
	check(tried > 40, "%d" % tried)


func test_from_every_cabling_with_a_fixed_address() -> void:
	_every("foretag")


func test_from_every_cabling_with_an_address_on_loan() -> void:
	_every("villa")


func _every(plan: String) -> void:
	var tried: int = 0
	var turn: int = 0
	var h: GameHost = null
	for one: String in PC1_ENDS:
		for two: String in PC2_ENDS:
			for new: Array in NEW_ENDS:
				for old: String in OLD_ENDS:
					# Every setting with the cables as they should be. Elsewhere they take turns.
					var straight: bool = one == "switch/1" and two == "switch/2" and new == NEW_ENDS[2] and old == "eth0"
					if plan != "foretag" and not straight:
						continue  # the plan matters for the router's settings only
					turn += 1
					for settings: Array in PC_SETTINGS if plan == "foretag" else PC_SETTINGS.slice(0, 3):
						if not straight and settings != PC_SETTINGS[floori(turn / 4.0) % PC_SETTINGS.size()]:
							continue
						for number: int in INSIDE.size() * OUTSIDE.size():
							if not straight and number != tried * 5 % (INSIDE.size() * OUTSIDE.size()):
								continue
							if _is_left_out(3 if straight else 2):
								continue
							tried += 1
							h = _ready_for(plan, true)
							if not _cabling(h, one, two, old, new):
								break
							var inside: String = INSIDE[number % INSIDE.size()]
							var outside: String = OUTSIDE[floori(float(number) / INSIDE.size())]
							if inside != "":
								does(h, SetRouterLanCommand.new("router5", inside, M))
							if outside == "auto":
								does(h, SetInternetCommand.new("router5", "auto"))
							elif outside != "":
								internet(h, outside)
							pc_dns(h, "pc1", settings[0], settings[2], settings[3], settings[1])
							if number % 2 == 1:
								does(h, SetNatCommand.new("router5", false))
							_listen(h, "%s, PC-1 in %s with %s, PC-2 in %s, old router %s, new router %s, inside %s, outside %s" % [plan, one, settings, two, old, new, inside, outside])
							if not failures.is_empty():
								return
	check(tried > 6, "every combination was tried: %d" % tried)


## A garage where the fibre is in and Micke's mail is read, with the new router on its shelf or not.
func _ready_for(plan: String, placed: bool) -> GameHost:
	var key: String = plan + str(placed)
	if not _saves.has(key):
		var made: GameHost = host()
		_bench(made)
		does(made, NoteSeenCommand.new("micke_mail"))
		fibre(made, plan)
		if placed:
			buy(made, "r5")
		for line: Dictionary in made.get_state()["cables"]:
			made.submit(DisconnectCableCommand.new(int(line["id"])))
		_saves[key] = JSON.stringify(made.to_save())
	var h: GameHost = host()
	check(h.load_save(JSON.parse_string(_saves[key]) as Dictionary), "the save loads")
	return h


## The three jobs on the bench.
func _bench(h: GameHost) -> void:
	lan(h)
	ping(h, "pc1", "192.168.1.20")
	ping(h, "pc1", "192.168.1.1")
	unplug(h, "pc2/eth0")
	cable(h, "pc2/eth0", "router/eth1")
	_jocke(h)
	router(h, "eth1", "192.168.2.1")
	pc(h, "pc1", "192.168.1.10", M, "192.168.1.1")
	equal(ping(h, "pc1", "192.168.2.20")["code"], "OK", "the bench is done")


func _cabling(h: GameHost, one: String, two: String, old: String, new: Array, with_new: bool = true) -> bool:
	var pairs: Array = [["pc1/eth0", one], ["pc2/eth0", two]]
	for index: int in 2:
		if old in ["eth%d" % index, "both"]:
			pairs.append(["router/eth%d" % index, "switch/%d" % (20 + index)])
	pairs.append(["router5/wan", new[0]] if with_new else ["fibre/lan", new[0]])
	pairs.append(["router5/lan1", new[1]])
	for pair: Array in pairs:
		if pair[1] != "" and not bool(cable(h, pair[0], pair[1])["ok"]):
			return false
	return true


func _words(state: Dictionary, key: String) -> String:
	return FriendLines.new(state, _friend, _isp, {}).step(Guide.step(state), key)


func _listen(h: GameHost, label: String) -> void:
	var path: Array[String] = []
	var been: Dictionary = {}
	_held = ""
	for turn: int in LIMIT:
		var state: Dictionary = _jocke(h)
		var step: String = Guide.step(state)
		path.append(step)
		var now: String = _where(state)
		if step == "online_done" or _known.has(now):
			_known.merge(been)
			return
		check(not been.has(now), "%s: in a circle: %s" % [label, path])
		been[now] = true
		var lines := FriendLines.new(state, _friend, _isp, {})
		var note: String = "\n".join(lines.note(step))
		# The words change with the step and with what is marked.
		var said: String = "%s %s" % [step, Guide.targets(state)]
		for key: String in ["say", "ask", "task", "where"] if not _read.has(said) else []:
			var text: String = lines.step(step, key)
			check(text != "" and not text.contains("{"), "%s: %s has no %s: %s" % [label, step, key, text])
		_read[said] = true
		check(not note.contains("{"), "%s: %s: %s" % [label, step, note])
		if failures.is_empty():
			_do(h, state, step, note, label)
		if not failures.is_empty():
			failures.append("by way of %s, note: %s" % [path, note.replace("\n", " | ")])
			return
	check(false, "%s: not there after %d steps: %s" % [label, LIMIT, path])


## Everything the advice can depend on.
func _where(state: Dictionary) -> String:
	var parts: Array = [state["firm"]["online"], state["firm"]["seen"].keys(), state["firm"]["fibre"]["plan"], _held]
	for id: String in ["pc1", "pc2", "router", "router5"]:
		var box: Dictionary = state["devices"][id]
		parts.append([box.get("gateway", ""), box.get("dns", ""), box.get("nat", ""), box.get("wan", ""), box.get("lan", "")])
		for port_name: String in box["ports"]:
			var port: Dictionary = box["ports"][port_name]
			parts.append([port.get("ip", ""), port.get("mask", ""), "switch" if str(port["peer"]).begins_with("switch") else port["peer"]])
	return str(parts)


func _do(h: GameHost, state: Dictionary, step: String, note: String, label: String) -> void:
	var target: Dictionary = Guide.targets(state)
	var reply: Dictionary = {"ok": true}
	if str(target["kind"]) != "cable":
		_held = ""
	match str(target["kind"]) + " " + str(target.get("field", "")):
		"cable ":
			_plug(h, target)
		"router5 lan":
			reply = h.submit(SetRouterLanCommand.new("router5", _address.search(note).get_string(), _mask.search(note).get_string(1)))
		"router5 internet":
			equal(note, "", "%s: %s: nothing to type when the ISP hands it out" % [label, step])
			reply = h.submit(SetInternetCommand.new("router5", "auto"))
		"router5 internet_fixed":
			var numbers: Array[RegExMatch] = _address.search_all(note)
			reply = internet(h, numbers[0].get_string(), numbers[1].get_string(), numbers[2].get_string())
		"router5 nat":
			reply = h.submit(SetNatCommand.new("router5", step == "nat_on"))
			check(note == "" or note.begins_with("ping "), "%s: %s: only what is typed: %s" % [label, step, note])
		_:
			if str(target["kind"]) != "pc":
				check(false, "%s: %s points nowhere: %s" % [label, step, target])
			elif target["window"] == "console":
				_ping(h, step, note, label)
			else:
				reply = _type_in(h, note)
	check(bool(reply["ok"]), "%s: %s: what the note says is turned down: %s" % [label, step, reply.get("text", "")])
	if str(target["kind"]) == "router5":
		check(Guide.targets(h.get_state()) != target, "%s: %s: still asked for after it was done" % [label, step])


func _ping(h: GameHost, step: String, note: String, label: String) -> void:
	check(note.begins_with("ping "), "%s: %s: %s" % [label, step, note])
	var target: String = note.trim_prefix("ping ")
	var expected: String = {"nat_off": "NO_NAT", "ping_name": "NO_DNS_SERVER"}.get(step, "OK")
	equal(ping(h, "pc1", target)["code"], expected, "%s: %s: %s" % [label, step, note])
	if expected == "OK" and target != str(_isp["gateway"]):
		h.submit(NoteSeenCommand.new("ping_out"))  # as the game does


func _type_in(h: GameHost, note: String) -> Dictionary:
	var mine: Dictionary = device(h, "pc1")
	var ip: String = str(mine["ports"]["eth0"]["ip"])
	var mask: String = str(mine["ports"]["eth0"]["mask"])
	var gateway: String = str(mine.get("gateway", ""))
	var dns: String = str(mine.get("dns", ""))
	for line: String in note.split("\n"):
		var number: RegExMatch = _address.search(line)
		if line.begins_with("me "):
			ip = line.trim_prefix("me").strip_edges().get_slice(". and", 0) + ".50"
		elif number != null and line.begins_with("mask"):
			mask = number.get_string()
		elif number != null and line.begins_with("DNS"):
			dns = number.get_string()
		elif number != null:
			gateway = number.get_string()
	return pc_dns(h, "pc1", ip, gateway, dns, mask)
