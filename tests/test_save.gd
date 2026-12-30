extends "res://tests/case.gd"
## Saving and loading: the saved game carries on exactly where it was.

const DIR := "user://test_saves"
const PATH := "user://test_saves/save.json"


func _clean() -> void:
	DirAccess.make_dir_recursive_absolute(DIR)
	for file: String in DirAccess.get_files_at(DIR):
		DirAccess.remove_absolute(DIR + "/" + file)


## A game with a bit of everything in it.
func _played(seed_value: int) -> GameHost:
	var h: GameHost = host(seed_value)
	online(h, "bas", "auto")
	unplug(h, "router5/wan")
	cable(h, "fibre/lan", "router5/wan")
	h.submit(StoreDeviceCommand.new("router"))
	h.submit(OrderItemCommand.new("s8"))
	h.submit(ChangePlanCommand.new("foretag"))
	h.submit(NoteSeenCommand.new("isp_letter"))
	ping(h, "pc1", "192.168.1.20")
	ping(h, "pc1", "stadsnat.example")
	h.submit(SetNatCommand.new("router5", false))
	ping(h, "pc1", "203.0.113.1")
	h.submit(SetNatCommand.new("router5", true))
	return h


func _next_answers(h: GameHost) -> Array:
	var out: Array = []
	for target: String in ["198.51.100.10", "192.168.1.20", "stadsnat.example", "203.0.113.1", "198.51.100.99"]:
		out.append(ping(h, "pc1", target))
	out.append(h.submit(LookupCommand.new("pc2", "stadsnat.example"))["lookup"])
	end_day(h)
	out.append(ping(h, "pc1", "198.51.100.10"))
	out.append(h.get_state())
	return out


func test_save_has_what_the_contract_names() -> void:
	var save: Dictionary = _played(3).to_save()
	equal(save["version"], SaveFile.VERSION, "version")
	for key: String in ["seed", "rng_state", "day", "devices", "cables", "firm", "jobs"]:
		check(save.has(key), "the save has '%s'" % key)
	equal(save["day"], 15, "the day")
	equal(save["seed"], "3", "the seed")
	var text: String = JSON.stringify(save)
	check(JSON.parse_string(text) is Dictionary, "it can be written as JSON")


func test_round_trip_in_memory() -> void:
	var first: GameHost = _played(11)
	var save: Dictionary = JSON.parse_string(JSON.stringify(first.to_save())) as Dictionary
	var second: GameHost = host(999)
	var signals: Array[int] = []
	second.state_changed.connect(func(_state: Dictionary) -> void: signals.append(1))
	check(second.load_save(save), "the save is taken")
	equal(signals.size(), 1, "and the new state is announced once")
	equal(second.get_state(), first.get_state(), "the state after loading")
	equal(second.get_log(), [] as Array[Dictionary], "the command log starts again")
	equal(_next_answers(second), _next_answers(first), "the same answers and the same reply times from here on")


func test_round_trip_through_a_file() -> void:
	_clean()
	var first: GameHost = _played(21)
	check(SaveFile.write(first.to_save(), PATH), "written")
	equal(SaveFile.last_error, "", "no complaint")
	check(FileAccess.file_exists(PATH), "the file is there")
	check(not FileAccess.file_exists(PATH + ".tmp"), "and nothing half written beside it")
	var read: Dictionary = SaveFile.read(PATH)
	check(not read.is_empty(), "read")
	var second: GameHost = host()
	check(second.load_save(read), "loaded")
	equal(second.get_state(), first.get_state(), "the state after loading")
	equal(_next_answers(second), _next_answers(first), "the same answers from here on")
	check(SaveFile.write(second.to_save(), PATH), "a second save replaces the first")
	equal(int(SaveFile.read(PATH)["day"]), 16, "with the newer day")
	check(SaveFile.erase(PATH), "erased")
	check(not FileAccess.file_exists(PATH), "the file is gone")
	check(SaveFile.erase(PATH), "erasing nothing is fine")
	_clean()


func test_saving_twice_changes_nothing() -> void:
	var h: GameHost = _played(8)
	var before: Dictionary = h.get_state()
	var one: Dictionary = h.to_save()
	equal(h.to_save(), one, "two saves in a row are the same")
	equal(h.get_state(), before, "and saving does not touch the game")


func test_a_new_game_saves_and_loads() -> void:
	var first: GameHost = host(4)
	var second: GameHost = host(5)
	lan(second)
	check(second.load_save(JSON.parse_string(JSON.stringify(first.to_save())) as Dictionary), "a save from day 0 loads over a game in progress")
	equal(second.get_state(), first.get_state(), "and gives the empty bench")
	routed(first)
	routed(second)
	equal(ping(second, "pc1", "10.0.0.20"), ping(first, "pc1", "10.0.0.20"), "with the first host's reply times")


func test_no_file() -> void:
	_clean()
	equal(SaveFile.read(PATH), {}, "no file gives nothing")
	equal(SaveFile.last_error, "", "and that is not an error")


func test_a_broken_file_is_set_aside() -> void:
	_clean()
	var file: FileAccess = FileAccess.open(PATH, FileAccess.WRITE)
	file.store_string("{\"version\": 1, \"devices\": {\"pc1\": ")
	file.close()
	equal(SaveFile.read(PATH), {}, "a file cut off in the middle gives nothing")
	check(not SaveFile.last_error.is_empty(), "and a sentence says so")
	check(SaveFile.last_error.contains("save_broken.json"), "naming where it went: " + SaveFile.last_error)
	check(not SaveFile.last_error.contains("{") and not SaveFile.last_error.contains("!"), "a clean sentence")
	check(not FileAccess.file_exists(PATH), "the broken file is out of the way")
	check(FileAccess.file_exists(DIR + "/save_broken.json"), "and kept under another name")
	# A second broken save is kept beside the first one.
	file = FileAccess.open(PATH, FileAccess.WRITE)
	file.store_string("[1, 2, 3]")
	file.close()
	equal(SaveFile.read(PATH), {}, "a file that is not a save gives nothing either")
	equal(FileAccess.get_file_as_string(DIR + "/save_broken_2.json"), "[1, 2, 3]", "and is kept too")
	check(FileAccess.get_file_as_string(DIR + "/save_broken.json").contains("pc1"), "without taking the first one's place")
	equal(SaveFile.read(PATH), {}, "after that there is simply no save")
	equal(SaveFile.last_error, "", "and no complaint")
	_clean()


func test_migrate() -> void:
	var save: Dictionary = _played(2).to_save()
	equal(SaveFile.migrate(save), save, "a save of this version is returned as it is")
	var as_json: Dictionary = JSON.parse_string(JSON.stringify(save)) as Dictionary
	equal(SaveFile.migrate(as_json), as_json, "also when its number came back from a file")
	var newer: Dictionary = save.duplicate(true)
	newer["version"] = SaveFile.VERSION + 1
	equal(SaveFile.migrate(newer), {}, "a save from a newer game cannot be used")
	check(not SaveFile.last_error.is_empty(), "and a sentence says so")
	equal(SaveFile.migrate({"devices": {}}), {}, "nor can something without a version")
	equal(SaveFile.migrate({"version": 0}), {}, "nor version 0")
	equal(SaveFile.migrate({"version": "1"}), {}, "nor a version that is not a number")
	equal(SaveFile.migrate({}), {}, "nor nothing")


func test_a_save_that_cannot_be_used_changes_nothing() -> void:
	var h: GameHost = _played(6)
	var before: Dictionary = h.get_state()
	var good: Dictionary = h.to_save()
	var signals: Array[int] = []
	h.state_changed.connect(func(_state: Dictionary) -> void: signals.append(1))

	var cases: Dictionary = {}
	cases["nothing"] = {}
	cases["a newer version"] = good.duplicate(true)
	cases["a newer version"]["version"] = SaveFile.VERSION + 1
	cases["no devices"] = good.duplicate(true)
	cases["no devices"].erase("devices")
	cases["a device missing"] = good.duplicate(true)
	cases["a device missing"]["devices"].erase("pc2")
	cases["a cable into a port that does not exist"] = good.duplicate(true)
	cases["a cable into a port that does not exist"]["cables"].append({"id": 90, "a": "pc9/eth0", "b": "switch/20"})
	cases["two cables in one port"] = good.duplicate(true)
	cases["two cables in one port"]["cables"].append({"id": 91, "a": "switch/1", "b": "switch/20"})
	cases["a cable into the router on the shelf"] = good.duplicate(true)
	cases["a cable into the router on the shelf"]["cables"].append({"id": 92, "a": "router/eth0", "b": "switch/20"})
	cases["no firm"] = good.duplicate(true)
	cases["no firm"]["firm"] = "none"
	cases["an order for something the shop never had"] = good.duplicate(true)
	cases["an order for something the shop never had"]["firm"]["orders"][0]["item"] = "r99"
	cases["a plan the ISP never had"] = good.duplicate(true)
	cases["a plan the ISP never had"]["firm"]["fibre"]["plan"] = "guld"
	cases["two jobs"] = good.duplicate(true)
	cases["two jobs"]["jobs"] = [true, true]
	cases["a generator state that is not a number"] = good.duplicate(true)
	cases["a generator state that is not a number"]["rng_state"] = "soon"
	cases["a mode that does not exist"] = good.duplicate(true)
	cases["a mode that does not exist"]["devices"]["router5"]["wan_mode"] = "dhcp"
	for label: String in cases:
		check(not h.load_save(cases[label] as Dictionary), "%s is not taken" % label)
		equal(h.get_state(), before, "%s leaves the game as it was" % label)
	equal(signals.size(), 0, "and nothing was announced")
	equal(h.to_save(), good, "the generator was not touched either")
	check(h.load_save(good), "the good save still loads")
