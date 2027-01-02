extends "res://tests/case.gd"
## Every save there is, with the rule about rings off and on: each computer gets the same answer from each other one, and nothing goes round.
##
## The saves are those in tests/saves, and those in the folder that RINGS_SAVES names, or ../../saves beside the project when it is there. They are
## only read. It runs in PARTS methods that do not depend on each other, so they can go at the same time: test_rings_saves@1of4.

const PARTS := 8
const NAME_SERVER := "198.51.100.53"

static var _paths: PackedStringArray = PackedStringArray()


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		Rings.forced = -1


func test_part_1() -> void: _part(0)
func test_part_2() -> void: _part(1)
func test_part_3() -> void: _part(2)
func test_part_4() -> void: _part(3)
func test_part_5() -> void: _part(4)
func test_part_6() -> void: _part(5)
func test_part_7() -> void: _part(6)
func test_part_8() -> void: _part(7)


## One of each, however many copies there are.
static func _all_saves() -> PackedStringArray:
	if not _paths.is_empty():
		return _paths
	var beside: String = OS.get_environment("RINGS_SAVES")
	if beside == "":
		beside = ProjectSettings.globalize_path("res://").path_join("../../saves").simplify_path()
	var folders: PackedStringArray = ["res://tests/saves"]
	if DirAccess.dir_exists_absolute(beside):
		folders.append(beside)
		for folder: String in DirAccess.get_directories_at(beside):
			folders.append(beside.path_join(folder))
	var seen: Dictionary = {}
	for folder: String in folders:
		for file: String in DirAccess.get_files_at(folder):
			var path: String = folder.path_join(file)
			if not (file.ends_with(".json") or file.ends_with(".json.old")):
				continue
			var sum: String = FileAccess.get_md5(path)
			if not seen.has(sum):
				seen[sum] = true
				_paths.append(path)
	return _paths


func _part(which: int) -> void:
	var paths: PackedStringArray = _all_saves()
	check(paths.size() >= 23, "the saves are found: %d" % paths.size())
	for i: int in paths.size():
		if i % PARTS == which:
			_look_at(paths[i])


func _loaded(data: Dictionary, on: bool) -> GameHost:
	Rings.forced = int(on)
	var h: GameHost = host()
	return h if h.load_save(SaveFile.migrate(data.duplicate(true))) else null


func _look_at(path: String) -> void:
	var name: String = path.get_file() if path.begins_with("res://") else path.get_base_dir().get_file().path_join(path.get_file())
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not data is Dictionary or not (data as Dictionary).has("version"):
		print("      %s is no save" % name)
		return
	var off: GameHost = _loaded(data, false)
	if off == null:
		print("      %s does not load in this build: %s" % [name, SaveFile.last_error])
		return
	var before: Dictionary = _answers(off)
	var was: Dictionary = off.get_state()
	var on: GameHost = _loaded(data, true)
	check(on != null, name + " loads with the rule on")
	if on == null:
		return
	var after: Dictionary = _answers(on)
	equal(after.keys(), before.keys(), name + ": the same computers with the same addresses")
	for pair: String in before:
		if after.get(pair) != before[pair]:
			failures.append("%s: %s was %s and is %s" % [name, pair, before[pair], after.get(pair)])
	var held: PackedStringArray = _without_marks(on, was, name)
	print("      %s: %d pairs, %s" % [name, before.size(), "no port waits" if held.is_empty() else "waiting: " + ", ".join(held)])


## Everybody asks everybody, and a name server on the internet: {"pc1 to pc2 (192.168.1.20)": the code and its variant}. Nothing is drawn from the dice.
func _answers(h: GameHost) -> Dictionary:
	var sim: NetworkSim = h._sim
	var there: Array[NetworkSim.SimDevice] = sim.hosting.machines().duplicate()
	for id: String in sim._device_order:
		if sim.is_present(id) and (NetworkSim.HOST_KINDS.has(sim.device_kind(id)) or sim.device_kind(id) == "nat_router"):
			there.append(sim.dev(id))
	var out: Dictionary = {}
	var kept_ways: bool = Wires.remember(sim, true)
	for from: NetworkSim.SimDevice in there:
		if from.kind == "nat_router":
			continue
		for to: NetworkSim.SimDevice in there:
			var address: int = to.nets[0].ip if to.kind == "nat_router" else sim.port_address(to.id + "/" + sim.own_port(to))
			# The same numbers are used at many places, and there is no way from one to another but through the internet.
			if address >= 0 and from != to and (from.site == to.site or not Ip.is_private(address)):
				out["%s to %s (%s)" % [from.id, to.id, Ip.to_text(address)]] = _asks(sim, from.id, address)
		out["%s to the internet" % from.id] = _asks(sim, from.id, Ip.parse(NAME_SERVER))
	Wires.remember(sim, kept_ways)
	return out


func _asks(sim: NetworkSim, from: String, address: int) -> String:
	var result: Dictionary = sim._exchange(TraceWords._blank_result(from, ""), TraceWords._start_values(sim, from, ""), from, address, "ping", "reply")
	return ("%s %s" % [result["code"], result["variant"]]).strip_edges()


## The state is the same but for the ports that wait. Returns those.
func _without_marks(h: GameHost, was: Dictionary, name: String) -> PackedStringArray:
	var held := PackedStringArray()
	var now: Dictionary = h.get_state()
	for id: String in now["devices"]:
		var ports: Dictionary = now["devices"][id]["ports"]
		for port: String in ports:
			check(not (ports[port] as Dictionary).has("storm"), "%s: something goes round at %s/%s" % [name, id, port])
			if (ports[port] as Dictionary).has("held") or (ports[port] as Dictionary).has("waits"):
				held.append("%s/%s" % [id, port])
			(ports[port] as Dictionary).erase("held")
			(ports[port] as Dictionary).erase("waits")
	for key: String in now:
		if JSON.stringify(now[key]) != JSON.stringify(was[key]):
			failures.append("%s: the state is another in %s" % [name, _first_difference(was[key], now[key], key)])
	return held


func _first_difference(a: Variant, b: Variant, at: String) -> String:
	if a is Dictionary and b is Dictionary:
		for key: Variant in (a as Dictionary).keys() + (b as Dictionary).keys():
			if JSON.stringify(a.get(key)) != JSON.stringify(b.get(key)):
				return _first_difference(a.get(key), b.get(key), "%s.%s" % [at, key])
	if a is Array and b is Array and (a as Array).size() == (b as Array).size():
		for i: int in (a as Array).size():
			if JSON.stringify(a[i]) != JSON.stringify(b[i]):
				return _first_difference(a[i], b[i], "%s[%d]" % [at, i])
	return "%s: was %s and is %s" % [at, JSON.stringify(a).left(200), JSON.stringify(b).left(200)]
