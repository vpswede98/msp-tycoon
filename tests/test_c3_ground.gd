extends "res://tests/case_care_c3.gd"
## What the two evenings after the Monday stand on: the switch, the saves, the new server in the data and three commands. While "open_c3" is off in
## data/site_work.json nothing of it is met.

const COMMANDS: PackedStringArray = ["set_watch", "hang_lamp", "call_clinic"]
## A game that was played to 25 September 2008.
const REAL := "res://tests/saves/v8_september.json"
const OLD: PackedStringArray = ["res://tests/saves/v7_july.json", "res://tests/saves/v8_fibre_up.json", "res://tests/saves/v9_care_copy.json"]


func _saved(h: GameHost) -> Dictionary:
	return JSON.parse_string(JSON.stringify(h.to_save())) as Dictionary


func _old_games() -> Dictionary:
	var out: Dictionary = {}
	for path: String in OLD + PackedStringArray([REAL]):
		check(FileAccess.file_exists(path), "%s is there" % path)
		out[path.get_file()] = JSON.parse_string(FileAccess.get_file_as_string(path))
	return out


func _watch(change: Dictionary = {}) -> Dictionary:
	return {"id": 1, "from": "server", "to": "203.0.113.71", "ask": "ping", "port": 0, "label": "clinic", "since": 300}.merged(change, true)


# ---------------------------------------------------------------------------

func test_it_waits_for_its_switch() -> void:
	Care.forced = -1
	Care.forced_c2 = -1
	Care.forced_c3 = -1
	equal(OutWork.read_file(OutWork.PATH)["open_c3"], true, "it is on in the file")
	check(Care.is_c2_open() and Care.is_c3_open(), "and that decides")
	Care.forced_c3 = 0
	check(not Care.is_c3_open(), "a test can switch it off")
	Care.forced_c3 = 1
	check(Care.is_c3_open(), "and on again")
	Care.forced_c2 = 0
	check(not Care.is_c3_open(), "never without what comes before it")
	Care.forced_c2 = 1
	Care.forced_c3 = 0
	check(not Care.is_c3_open(), "and off again")


func test_the_evenings_come_last() -> void:
	equal(Array(Care.STAGES).slice(-3), [Care.MONDAY, Care.LAMP, Care.WATCHED], "after the Monday")
	equal(Array(Care.C3), [Care.LAMP, Care.WATCHED], "both of them")
	for evening: String in Care.C3:
		check((Care.value("evenings") as Dictionary).has(evening), evening + " has its days")


func test_nothing_comes_after_the_monday_while_it_is_off() -> void:
	var h: GameHost = at("monday")
	finish_monday(h)
	equal(Care.next_stage(h._sim.firm), Care.LAMP, "with the switch on the lamp is next")
	Care.forced_c3 = 0
	equal([Care.next_stage(h._sim.firm), Care.next_day(h._sim.firm)], ["", -1], "and off there is no next evening")
	for one: Dictionary in Care.waiting(h._sim.firm):
		check(not str(one["text"]) in [Care.value("evenings")[Care.LAMP]["calendar"], Care.value("evenings")[Care.WATCHED]["calendar"]], "the calendar says nothing: %s" % one["text"])
	go(h, "garage")
	for _day: int in 14:
		end_day(h)
	equal(care_of(h).stage, Care.MONDAY, "two weeks later too")
	_has_none_of_it(h, "after the Monday")


func test_the_lamp_comes_when_it_is_on() -> void:
	var h: GameHost = at("lamp")
	equal([care_of(h).lamp, care_of(h).watches], [Care.blank_lamp(), []], "a lamp that does not hang yet")
	var told: Array = (c(h)["lamp"] as Dictionary).keys()
	told.sort()
	equal([told, c(h)["watches"]], [["called", "hangs", "rings_out", "seen", "sees"], []], "and nobody is told about plugs")
	for secret: String in ["off", "off_day", "off_at"]:
		check(not told.has(secret), "not a word of " + secret)
	check((firm(h)["price_list"] as Array).has("g240"), "the shop has the new server")
	reloaded(h)
	Care.forced_c3 = 0
	reloaded(h)
	check(not (firm(h)["price_list"] as Array).has("g240"), "but not with the switch off")


# ---------------------------------------------------------------------------
# Saves

func _has_none_of_it(h: GameHost, about: String) -> void:
	var state: Dictionary = h.get_state()
	check(not (state["devices"] as Dictionary).has("server2"), about + ": no new server to see")
	check(not (_saved(h)["devices"] as Dictionary).has("server2"), about + ": nor in the save")
	check(not h._sim.is_present("server2"), about + ": it is not in the room")
	check(not (state["firm"]["price_list"] as Array).has("g240"), about + ": nor in the shop")
	equal(OrderItemCommand.new("g240").validate(h._sim)["code"], "NOT_WANTED", about + ": an order for it")
	equal([h._sim.firm.care.lamp, h._sim.firm.care.watches], [{}, []], about + ": no lamp and no watches")
	if (state["firm"] as Dictionary).has("care"):
		check(not (state["firm"]["care"] as Dictionary).has("lamp") and not (state["firm"]["care"] as Dictionary).has("watches"), about + ": nor in the state")


func test_the_games_of_others_load() -> void:
	equal(SaveFile.VERSION, 11, "the format has the same number")
	var games: Dictionary = _old_games()
	Care.forced = -1
	Care.forced_c2 = -1
	for on: int in 2:
		Care.forced_c3 = on
		for name: String in games:
			var h: GameHost = host()
			check(h.load_save((games[name] as Dictionary).duplicate(true)), "%s loads, %d" % [name, on])
			_has_none_of_it(h, "%s, %d" % [name, on])
			var again: GameHost = host()
			check(again.load_save(_saved(h)), "%s loads again, %d" % [name, on])
			same(_saved(again), _saved(h), "%s, %d" % [name, on])


## A game saved in this version by the release before this one has neither of the two.
func test_a_save_from_before_the_lamp() -> void:
	var h: GameHost = at("monday")
	var now: Dictionary = _saved(h)
	var old: Dictionary = now.duplicate(true)
	for key: String in ["watches", "lamp"]:
		check((old["firm"]["care"] as Dictionary).erase(key), key + " is in a new one")
	var after: GameHost = host()
	check(after.load_save(old), "it loads")
	same(_saved(after), now, "saved again")


func test_what_cannot_be_is_not_loaded() -> void:
	var early: Dictionary = _saved(at("monday"))
	var good: Dictionary = _saved(at("lamp"))
	var lamp: Dictionary = Care.blank_lamp()
	for one: Array in [[early, [], {}, true], [early, [_watch()], {}, false], [early, [], lamp, false],
			[good, [_watch()], lamp, true], [good, [_watch({"from": "server2", "ask": "tcp", "port": 443, "label": ""})], lamp, true], [good, [], {}, false],
			[good, [_watch()], lamp.merged({"off": "k_router", "off_day": 300, "off_at": 900, "seen": {"1": "no"}}, true), true],
			[good, [], lamp.merged({"off": "pc1", "off_day": 300}, true), false], [good, [], lamp.merged({"off": "k_router"}, true), false],
			[good, [], lamp.merged({"seen": {"5": "ok"}}, true), false], [good, [], lamp.merged({"seen": {"1": "red"}}, true), false],
			[good, [], lamp.merged({"hangs": 1}, true), false], [good, [_watch(), _watch()], lamp, false],
			[good, [1, 2, 3, 4].map(func(id: int) -> Dictionary: return _watch({"id": id})), lamp, true],
			[good, [1, 2, 3, 4, 5].map(func(id: int) -> Dictionary: return _watch({"id": id})), lamp, false],
			[good, [_watch({"id": 0})], lamp, false], [good, [_watch({"from": "pc1"})], lamp, false], [good, [_watch({"to": "the clinic"})], lamp, false],
			[good, [_watch({"ask": "udp"})], lamp, false], [good, [_watch({"port": 80})], lamp, false], [good, [_watch({"ask": "tcp"})], lamp, false],
			[good, [_watch({"ask": "tcp", "port": 65536})], lamp, false], [good, [_watch({"label": "x".repeat(15)})], lamp, false], [good, [_watch({"since": "today"})], lamp, false]]:
		var data: Dictionary = (one[0] as Dictionary).duplicate(true)
		data["firm"]["care"]["watches"] = one[1]
		data["firm"]["care"]["lamp"] = one[2]
		equal(host().load_save(JSON.parse_string(JSON.stringify(data)) as Dictionary), one[3], "with %s and %s" % [one[1], one[2]])


# ---------------------------------------------------------------------------
# The new server

func test_the_new_server_in_the_data() -> void:
	var h: GameHost = host()
	var server: NetworkSim.SimDevice = h._sim.dev("server2")
	check(server != null, "it is known")
	equal([server.kind, server.name, Array(server.port_order)], ["server", "Bergfors G240", ["eth0", "eth1"]], "with two ports")
	equal([server.ports["eth0"].label, server.ports["eth1"].label], ["port 1", "port 2"], "and what they are called")
	var item: Dictionary = h._sim.firm.item_info("g240")
	equal([int(item["price"]), item["device"], item["group"], item["from"]], [6900, "server2", "server2", "care_c3"], "what the shop sells")
	check(str(OutWork.read_file("res://data/shop.json")["words"]["items"].get("g240", "")) != "", "and says about it")
	var sizes: Dictionary = OutWork.read_file(Hosting.SERVER_PATH)["g240"]
	equal([int(sizes["memory"]["total"]), int(sizes["disk"]["total"]), int(sizes["electricity"])], [4096, 292, 160], "how big it is")
	_has_none_of_it(h, "a new game")


# ---------------------------------------------------------------------------
# The commands

func test_the_commands_are_registered() -> void:
	for type: String in COMMANDS:
		check(NetCommand.TYPES.has(type) and NightRules.LATER.has(type), type + " is known, and waits for the light")
		check(PlaceRules.ANYWHERE.has(type) or PlaceRules.AT_SCREEN.has(type), type + " has its place")
	check(PlaceRules.PLAYER_ONLY.has("call_clinic"), "only the player calls")
	for command: NetCommand in [SetWatchCommand.new(2, "server", "203.0.113.71", "tcp", 443, "clinic", "o_pc"), SetWatchCommand.new(), HangLampCommand.new(), CallClinicCommand.new("plug")]:
		var again: NetCommand = NetCommand.from_dict(JSON.parse_string(JSON.stringify(command.to_dict())))
		check(again != null and JSON.stringify(again.to_dict()) == JSON.stringify(command.to_dict()), command.type_name() + " can be sent")
	check(not SetWatchCommand.new().to_dict().has("from_device"), "PC-1 is not mentioned")
	check(NetCommand.from_dict({"type": "set_watch", "id": 1.5, "from": "server", "to": "", "ask": "ping", "port": 0, "label": ""}) == null, "half a lamp")
	check(NetCommand.from_dict({"type": "call_clinic"}) == null, "a call with nothing in it")


func test_the_commands_are_refused_while_it_is_off() -> void:
	var h: GameHost = at("monday")
	go(h, "garage")
	for switch: int in [0, -1]:
		Care.forced_c3 = switch
		var before: Dictionary = _saved(h)
		for command: NetCommand in [SetWatchCommand.new(1, "server", "203.0.113.71", "ping", 0, "clinic"), SetWatchCommand.new(1), HangLampCommand.new(), CallClinicCommand.new("plug")]:
			refused(h.submit(command), "NOT_YET", command.type_name())
		same(_saved(h), before, "nothing has changed")


func test_nobody_watches_yet() -> void:
	Care.forced_c3 = 0
	var h: GameHost = host()
	equal([Watch.look(h._sim).size(), Watch.would_see(h._sim).size(), Watch.snapshot(h._sim)], [0, 0, {}], "nothing to tell")


# ---------------------------------------------------------------------------
# What is said

func test_no_step_has_the_name_of_another() -> void:
	var others: Array = Array(Guide.STEPS + GuideSites.STEPS + MillGuide.STEPS + GuideErrands.STEPS + GuideZeb.STEPS + GuideCare.STEPS + GuideCareC2.STEPS)
	for step_id: String in GuideCareC3.STEPS:
		check(not others.has(step_id), step_id + " belongs to somebody else")
		check(GuideCare.owns(step_id), step_id + " is asked for here")
		check(GuideCare.place_of(step_id) >= GuideCare.STEPS.size() + GuideCareC2.STEPS.size(), step_id + " comes after the others")
	for step_id: String in GuideCareC3.IDLE:
		check(GuideCareC3.owns(step_id) and GuideCare.is_idle(step_id), step_id + " can be left alone")


func test_the_words_are_all_in_one() -> void:
	check(OutWork.read_file(CareTalk.C3).has("c3"), "the file for what is said")
	for part: String in GuideCareC2.file():
		# What the card says while an update goes in belongs to GuideUpdates, for every computer there is.
		check(part == "updates" or GuideCareC3.file().has(part), "has part " + part)
	check(Care.words().has("marja") and Care.words().has("phone_eva"), "what was there is still there")


# ---------------------------------------------------------------------------
# The reality notes

## Both are in the folder, and nothing leads to them while the switch is off. The first comes with the lamp, and the second with a server that can be had.
func test_nothing_leads_to_the_notes_while_it_is_off() -> void:
	for id: String in ["watching", "own_network"]:
		check(FileAccess.file_exists("res://data/notes/%s.json" % id), id + " is there")
		for step_id: String in GuideSites.NOTES:
			check(str(GuideSites.NOTES[step_id]) != id, "%s leads to %s" % [step_id, id])
	var h: GameHost = at("monday")
	finish_monday(h)
	Care.forced_c3 = 0
	for place: String in ["garage", "office"]:
		go(h, place)
		var state: Dictionary = h.get_state()
		equal(GuideCareC3.step(state), "", "no step of it in the " + place)
		for step_id: String in GuideCareC3.STEPS:
			equal(GuideCare.note_of(state, step_id), "", "%s in the %s" % [step_id, place])
	Care.forced_c3 = 1
	h = at("lamp")
	equal([GuideCare.note_of(h.get_state(), "lamp_watch"), GuideCare.note_of(h.get_state(), "lamp_server")], ["watching", "own_network"], "with the lamp they are there")
	Care.forced_c3 = 0
	equal(GuideCare.note_of(h.get_state(), "lamp_server"), "", "no server to be had, and no note about its ports")
