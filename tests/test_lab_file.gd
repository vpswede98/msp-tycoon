extends "res://tests/case_lab.gd"
## Sheets on disk, and files from others: strange ones, cut off ones and huge ones. None of them may do any harm.

const HERE := "user://test_sheets"


## Nobody sets these back: the case before this one is let go after this one is made, and then the rest would be written among the player's own.
func _init() -> void:
	LabFile.home = HERE + "/sheets"
	LabFile.thrown = HERE + "/thrown"
	_clean(HERE)


## Only what this test has made itself.
func _clean(path: String) -> void:
	if not path.begins_with(HERE) or not DirAccess.dir_exists_absolute(path):
		return
	for file: String in DirAccess.get_files_at(path):
		DirAccess.remove_absolute(path.path_join(file))
	for folder: String in DirAccess.get_directories_at(path):
		_clean(path.path_join(folder))
	DirAccess.remove_absolute(path)


## A small one with something of most kinds.
func _some(h: LabHost) -> void:
	for model: String in ["pc", "g140", "s8v", "r8", "r40", "internet", "k24", "laptop"]:
		put(h, model)
	for ends: Array in [["d1/eth0", "d3/1"], ["d2/eth0", "d3/2"], ["d3/8", "d4/lan1"], ["d4/wan", "d6/lan"], ["d4/lan2", "d5/port1"], ["d8/eth0", "d7/1"]]:
		join(h, ends[0], ends[1])
	does(h, SetInternetCommand.new("d4", "auto"))
	does(h, SetDhcpCommand.new("d4", true, "192.168.0.100", "192.168.0.150"))
	does(h, SetServerAddressCommand.new("192.168.0.20", M, "192.168.0.1", "d2"))
	does(h, LabServeCommand.new("d2", ["names"], {"shop.example": "192.168.0.20"}))
	does(h, CreateMachineCommand.new("Web", 128, 4, "tjader", "192.168.0.21", M, "192.168.0.1", "", 0, "d1", "d2", "eth0"))
	does(h, SetVlanCommand.new("d3", 10, "Office"))
	trunk(h, "d3", "8", 1, [10])
	net(h, "d4", "10.0.10.1", "lan1", 10)
	net(h, "d4", "10.0.9.1", "lan2", 0, M30)
	face(h, "d5", 1, "10.0.9.2", M30)
	route(h, "d5", "0.0.0.0", "10.0.9.1", "0.0.0.0")
	does(h, AddRuleCommand.new("d4", {"action": "allow", "from": "any", "outside": 1, "proto": "tcp", "port": 80, "to_ip": "192.168.0.20", "to_port": 80}))
	does(h, LabTextCommand.new(0, "Lesson 3", 40, 40))
	does(h, LabFrameCommand.new(0, "Office", 10, 10, 500, 400))


func _shown(h: LabHost) -> String:
	var state: Dictionary = h.get_state()
	state["firm"] = {}
	return JSON.stringify(state)


func test_there_and_back() -> void:
	var h: LabHost = lab()
	_some(h)
	var written: Dictionary = LabFile.write(h, "  Lesson 3\n")
	check(bool(written["ok"]), "written: " + str(written))
	var other: LabHost = lab()
	var read: Dictionary = LabFile.read(written["id"], other)
	equal([read.get("ok"), read.get("name")], [true, "Lesson 3"], "read")
	equal(_shown(other), _shown(h), "all of it is there")
	gives(other, "d1", "198.51.100.53", "OK", "and works")
	equal(put(other, "pc"), "d9", "the numbers go on")


func test_the_list() -> void:
	equal(LabFile.all().size(), 0, "none yet")
	var h: LabHost = lab()
	put(h, "pc")
	var id: String = LabFile.write(h, "One")["id"]
	put(h, "pc")
	equal(LabFile.write(h, "One", id)["id"], id, "over the same")
	equal(LabFile.all().size(), 1, "still one")
	equal(LabFile.all()[0]["things"], 2, "with two things on it")
	var second: String = LabFile.copy(id)["id"]
	check(second != id, "the copy is another")
	equal(LabFile.all().map(func(one: Dictionary) -> String: return one["name"]).has("One (2)"), true, "with a name of its own")
	check(bool(LabFile.rename(second, "Two")["ok"]), "another name")
	check(not bool(LabFile.rename(second, "  ")["ok"]), "but not none")
	var gone: Dictionary = LabFile.throw_away(id)
	check(bool(gone["ok"]), "thrown away")
	check(FileAccess.file_exists(HERE + "/thrown/%s/sheet.json" % id), "and still on the disk")
	equal(LabFile.all().map(func(one: Dictionary) -> String: return one["name"]), ["Two"], "one left")
	check(not bool(LabFile.read(id, h)["ok"]), "it cannot be opened any more")
	check(LabFile.write(h, "Three")["id"] != id, "and its number is not used again")


func test_no_way_out_of_the_folder() -> void:
	var h: LabHost = lab()
	for id: String in ["..", "../..", "s1/../..", "", "s0", "s-1", "s1 ", "S1", "C:/Windows", "s99999999999999999999"]:
		check(not bool(LabFile.read(id, h)["ok"]), "no sheet: " + id)
		check(not bool(LabFile.throw_away(id)["ok"]), "nothing to throw away: " + id)
		check(id == "" or not bool(LabFile.write(h, "x", id)["ok"]), "nowhere to write: " + id)


func test_out_and_in() -> void:
	var h: LabHost = lab()
	_some(h)
	var id: String = LabFile.write(h, "Lesson 3")["id"]
	var path: String = HERE + "/for_you.sheet"
	check(bool(LabFile.export_to(id, path)["ok"]), "out")
	var taken: Dictionary = LabFile.import_from(path)
	check(bool(taken["ok"]), "in: " + str(taken))
	var other: LabHost = lab()
	LabFile.read(taken["id"], other)
	equal(_shown(other), _shown(h), "the same sheet")
	check(not bool(LabFile.export_to(id, HERE + "/no/such/folder/x.sheet")["ok"]), "nowhere to put it")
	check(not bool(LabFile.import_from(HERE + "/nothing.sheet")["ok"]), "nothing there")


func _text_in(text: String) -> Dictionary:
	var file: FileAccess = FileAccess.open(HERE + "/strange.sheet", FileAccess.WRITE)
	file.store_string(text)
	file.close()
	return LabFile.import_from(HERE + "/strange.sheet")


func test_strange_files() -> void:
	DirAccess.make_dir_recursive_absolute(HERE)
	for text: String in ["", "{", "[]", "null", "7", "hello", "{}", "{\"version\":1}", "{\"version\":1,\"name\":\"x\",\"made\":\"\",\"changed\":\"\",\"sheet\":{}}",
			"{\"version\":1,\"name\":7,\"made\":\"\",\"changed\":\"\",\"sheet\":{\"devices\":[]}}", "[".repeat(100000), "{\"a\":".repeat(5000), "\u0000\u0001", "<html></html>"]:
		var said: Dictionary = _text_in(text)
		check(not bool(said["ok"]) and str(said["text"]) != "", "refused with a sentence: " + text.left(40))
	equal(LabFile.all().size(), 0, "none of them became a sheet")
	equal(_text_in("{\"version\":99,\"name\":\"x\",\"made\":\"\",\"changed\":\"\",\"sheet\":{\"devices\":[]}}")["code"], "LAB_FILE_NEWER", "one from a newer game is told of as that")


func test_a_huge_file() -> void:
	DirAccess.make_dir_recursive_absolute(HERE)
	var began: int = Time.get_ticks_msec()
	check(not bool(_text_in(" ".repeat(LabFile.LARGEST + 10))["ok"]), "too large to open")
	var many: Array = []
	for i: int in 5000:
		many.append({"id": "d%d" % (i + 1), "model": "pc", "name": "PC-%d" % i, "x": 1, "y": 1, "auto": true})
	check(not bool(_text_in(JSON.stringify(_whole({"devices": many})))["ok"]), "more things than there is room for")
	check(Time.get_ticks_msec() - began < 4000, "and it is quick to say no")


func _whole(over: Dictionary = {}) -> Dictionary:
	var sheet: Dictionary = lab().to_save()
	sheet.merge(over, true)
	return {"version": 1, "name": "x", "made": "", "changed": "", "sheet": sheet}


func test_cut_off_anywhere() -> void:
	DirAccess.make_dir_recursive_absolute(HERE)
	var h: LabHost = lab()
	_some(h)
	var text: String = JSON.stringify({"version": 1, "name": "x", "made": "", "changed": "", "sheet": h.to_save()})
	for i: int in 40:
		check(not bool(_text_in(text.left(text.length() * i / 40))["ok"]), "cut off after %d fortieths" % i)
	check(bool(_text_in(text)["ok"]), "and whole it is taken")


## Every value in a sheet is changed to something else, one at a time. Whatever comes of it, it is refused, or it is a sheet that can be used.
func test_each_value_is_wrong_once() -> void:
	var h: LabHost = lab()
	_some(h)
	var good: String = JSON.stringify(h.to_save())
	var places: Array[Array] = []
	_places(JSON.parse_string(good), [], places)
	check(places.size() > 200, "there is a lot to get wrong: %d" % places.size())
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var wrong: Array = [null, true, -1, 1.5, 1e300, 99999999999.0, "", "x", "../../x", "300.1.1.1", "255.255.255.255", [], {}, [[]], {"id": 1}, "\n", "d99", NAN]
	for i: int in places.size():
		var data: Dictionary = JSON.parse_string(good)
		var inside: Variant = data
		for step: Variant in (places[i] as Array).slice(0, -1):
			inside = inside[step]
		inside[places[i][-1]] = wrong[rng.randi() % wrong.size()]
		var other: LabHost = lab()
		if other.load_save(data):
			_can_be_used(other, str(places[i]))
		else:
			equal(other.get_state()["devices"], {}, "refused, and nothing has changed: " + str(places[i]))


func _can_be_used(h: LabHost, label: String) -> void:
	h.get_state()
	for id: String in ["d1", "d2", "d8"]:
		if h.sheet().has_device(id):
			filled(pinged(h, id, "198.51.100.53"), label)
	check(lab().load_save(JSON.parse_string(JSON.stringify(h.to_save()))), "what was taken in can be written and read again: " + label)


func _places(value: Variant, at_place: Array, out: Array[Array]) -> void:
	if value is Dictionary or value is Array:
		for key: Variant in (value as Dictionary).keys() if value is Dictionary else range((value as Array).size()):
			out.append(at_place + [key])
			_places(value[key], at_place + [key], out)
