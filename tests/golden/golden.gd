extends SceneTree
## Whether the engine still does exactly what it did: the reply, the save and the state after
## every command, for the story along its three routes and for 200 lists of random commands.
##
##   godot --headless --path . --script res://tests/golden/golden.gd -- PART [write]
##
## PART is story_a, story_b, story_c, or random_0 to random_3 with 50 lists each.
## tests/golden/run.sh runs them all side by side. Exits with 1 when something is different.
##
## With "write" what happens now becomes what is right. That is only for a change that is
## meant to be seen in the game, or for new words in data/. It is never for a split.
##
## expected/PART.txt has the checksums, one line for each command: its number, what it was,
## and a checksum of the reply, of the save and of the state. They decide.
## expected/PART.rec has the same in full, packed. It is only opened to tell what is different.
##
## With "without=PATHS" some fields are left out before anything is compared, to see that new
## fields are all that is new. The paths have commas between them, and * stands for every key:
## without=save.devices.*.site,state.devices.*.site
## A path with a number after it is given that number: save.version=5
##
## "starts" plays the story and leaves a save at each of the steps in STARTS.

const DIR := "res://tests/golden/"
const LISTS_IN_A_PART := 50
const COMMANDS := 44
const SHOWN := 25  # how many differences are printed
const STARTS: PackedStringArray = ["a:plug_fibre", "a:router_internet", "a:set_dns", "a:level_server", "a:talk_micke", "a:micke_inside", "a:open_door", "a:write_invoice",
		"b:address_moved", "b:gittan_plan", "a:gittan_work", "a:zeb_work", "a:zeb_invoice", "a:net_fit", "a:net_vlan", "a:net_page", "a:net_reach", "a:tomas_work",
		"a:full_fit", "a:ingegerd_work", "a:move_server", "a:chapter_end", "a:night_look", "a:night_plugs", "b:night_tell",
		"a:net_page", "a:net_reach", "a:full_fit", "a:move_server", "a:night_plugs", "b:night_tell", "a:chapter_end"]


## A host that hands over everything it says.
class WatchedHost extends GameHost:
	var watcher: Callable

	func submit(command: NetCommand, player_id: int = 1, person: String = NetworkSim.PLAYER) -> Dictionary:
		var reply: Dictionary = super.submit(command, player_id, person)
		if watcher.is_valid():
			watcher.call(command.to_dict() if command != null else {"type": "nothing"}, reply)
		return reply


## Hears what goes wrong inside the engine. What it says is part of what a command did, without
## the place in the code. A spoiled save gives some, and so they are no reason to stop.
class Errors extends Logger:
	var _lock := Mutex.new()
	var _heard: Array[String] = []

	func _log_error(_function: String, _file: String, _line: int, code: String, rationale: String, _editor_notify: bool,
			_error_type: int, _backtraces: Array[ScriptBacktrace]) -> void:
		_lock.lock()
		_heard.append(rationale if rationale != "" else code)
		_lock.unlock()

	func take() -> Array[String]:
		_lock.lock()
		var out: Array[String] = _heard.duplicate()
		_heard.clear()
		_lock.unlock()
		return out


var _errors := Errors.new()
var _host: WatchedHost
var _sums: PackedStringArray = PackedStringArray()
var _told: PackedStringArray = PackedStringArray()  # the same lines, in full
var _run_name: String = ""
var _count: int = 0
var _without: PackedStringArray = PackedStringArray()  # the paths that are left out
var _before: Dictionary = {}  # the save and the state after the last command


func _init() -> void:
	var words: PackedStringArray = OS.get_cmdline_user_args()
	var part: String = words[0] if not words.is_empty() else ""
	var began: int = Time.get_ticks_msec()
	if part == "starts":
		_make_starts()
		quit(0)
		return
	for word: String in words:
		if word.begins_with("without="):
			_without = word.trim_prefix("without=").split(",", false)
	OS.add_logger(_errors)
	if part.begins_with("story_"):
		_play_story(part)
	elif part.begins_with("random_"):
		var first: int = part.trim_prefix("random_").to_int() * LISTS_IN_A_PART
		for number: int in range(first, first + LISTS_IN_A_PART):
			_play_list(number)
	OS.remove_logger(_errors)
	if _sums.is_empty():
		print("golden: there is no part called \"%s\"" % part)
		quit(1)
		return
	if words.has("write"):
		_write(part)
		quit(0)
		return
	var same: bool = _compare(part)
	print("%s  golden %s: %d commands in %.1f s" % ["ok   " if same else "FAIL ", part, _sums.size(), (Time.get_ticks_msec() - began) / 1000.0])
	quit(0 if same else 1)


# ---------------------------------------------------------------------------
# What is played

func _begin(run_name: String, seed_value: int) -> void:
	_run_name = run_name
	_count = 0
	_before = {"save": {}, "state": {}}
	_host = WatchedHost.new(seed_value)


func _play_story(part: String) -> void:
	_begin(part, 2008)
	var story: RefCounted = (load("res://tests/story.gd") as GDScript).new()
	var told: bool = true
	var note: String = "Copy, March"
	match part:
		"story_b":
			story.set("plan", "villa")
			told = false
			note = ""
		"story_c":
			var old: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://tests/saves/v3_month.json"))
			_note({"type": "=load v3_month"}, {"ok": _host.load_save(old as Dictionary)})
			_host.watcher = _note
			_host.submit(EndDayCommand.new(int(_host.get_state()["firm"]["day"]) + 1))
			note = "copy"
	_host.watcher = _note
	story.call("play", _host, told, note)
	_note({"type": "=what was shown"}, {"lines": Array(story.get("lines") as PackedStringArray), "problems": Array(story.get("problems") as PackedStringArray)})
	_host.watcher = Callable()


func _play_list(number: int) -> void:
	_begin("list %d" % number, number)
	var player: RefCounted = (load(DIR + "random_player.gd") as GDScript).new(number)
	# One in nine begins with an empty bench, the others somewhere in the story.
	if number % 9 != 0:
		var start: String = STARTS[number % STARTS.size()].replace(":", "_")
		var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(DIR + "starts/%s.json" % start))
		_note({"type": "=load " + start}, {"ok": data is Dictionary and _host.load_save(data as Dictionary)})
	else:
		_note({"type": "=new"}, {})
	var beginning: Dictionary = _host.to_save()
	for turn: int in COMMANDS:
		var wanted: Dictionary = player.call("next", _before["state"]) as Dictionary
		match str(wanted["type"]):
			"=probe":
				_note(wanted, _probe(wanted))
			"=reload":
				var data: Dictionary = JSON.parse_string(JSON.stringify(_host.to_save())) as Dictionary
				_note(wanted, {"ok": _host.load_save(data)})
			"=back":
				_note(wanted, {"ok": _host.load_save(JSON.parse_string(JSON.stringify(beginning)) as Dictionary)})
			"=shake":
				_note(wanted, _shake(int(wanted["seed"])))
			"=broken":
				_note(wanted, _load_broken(int(wanted["seed"])))
			_:
				var command: NetCommand = NetCommand.from_dict(wanted)
				_note(wanted, _host.submit(command) if command != null else {"not_a_command": true})


## What is only asked inside the engine, from any device and from out on the internet.
func _probe(wanted: Dictionary) -> Dictionary:
	var sim: NetworkSim = _host._sim
	var out: Dictionary = {"tried": [], "gets_to": [], "online": []}
	for ask: Array in wanted["asks"]:
		var from: String = str(ask[0])
		var target: int = Ip.parse(str(ask[1]))
		if target >= 0:
			out["tried"].append(sim.ping(from, target) if int(ask[2]) == 0 else sim.connect_port(from, target, int(ask[2]), str(ask[3])))
		if not from.begins_with("net:"):
			out["gets_to"].append(sim.gets_to(from, target))
		out["online"].append(sim.is_online(from))
	out["page"] = sim.opens_server_page()
	out["due"] = sim.is_night_call_due()
	out["addresses"] = sim.own_addresses()
	for customer: String in sim.firm.customers.ids():
		out["door_" + customer] = str(sim.stopped_at_door(customer).get("code", "in"))
	return out


## Take a copy of the network, set and cable everything at random from very few addresses, and
## send something from everywhere to everywhere. This is where the rare ways to fail are met:
## twins, sleeping twins, masks that do not agree, two routers in a circle, tags on one side only.
func _shake(seed_value: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var pick: Callable = func(from: Array) -> Variant: return from[rng.randi_range(0, from.size() - 1)]
	var sim := NetworkSim.new(seed_value)
	sim.load_save(JSON.parse_string(JSON.stringify(_host.to_save())) as Dictionary)
	var addresses: Array = ["192.168.1.1", "192.168.1.2", "192.168.1.3", "192.168.1.130", "10.10.10.1", "10.10.10.2", "203.0.113.58", "203.0.113.1"].map(Ip.parse)
	var masks: Array = ["255.255.255.0", "255.255.255.0", "255.255.255.0", "255.255.255.0", "255.255.255.128", "255.255.0.0", "255.0.0.0"].map(Ip.parse)
	var gates: Array = addresses + [-1]
	var modern: bool = rng.randf() < 0.6
	if modern:
		sim._become(sim.dev("switch"), "s24v")
		sim._become(sim.dev("router5"), "r8")
	for device_id: String in sim.get_state()["devices"]:
		sim.dev(device_id).present = true
	while sim.hosting.machines().size() < 3:
		sim.create_machine("shaken%d" % sim.hosting.machines().size(), 256, 10, "barkbat", -1, -1, -1)
	sim.set_power(rng.randf() < 0.92)
	for cable: Dictionary in sim.get_state()["cables"]:
		if rng.randf() < 0.4:
			sim.disconnect_cable(int(cable["id"]))
	for vlan: int in [10, 20]:
		if modern:
			sim.set_vlan("switch", vlan, "V%d" % vlan)
	var ends: Array = ["pc1/eth0", "pc2/eth0", "laptop/eth0", "server/eth0", "router/eth0", "router/eth1", "router5/wan", "router5/lan1", "router5/lan2", "router5/lan3", "fibre/lan", "switch8/1"]
	var hubs: Array = ["switch/1", "switch/2", "switch/3", "switch/4", "switch/5", "switch/6", "switch/7", "switch8/2", "switch8/3", "switch8/4", "router5/lan4", "router/eth1", "router5/wan"]
	for end: String in ends:
		var hub: String = str(pick.call(hubs))
		if not sim.port_in_use(end) and not sim.port_in_use(hub) and sim.device_of(end) != sim.device_of(hub) and rng.randf() < 0.85:
			sim.connect_cable(end, hub)
	if modern:
		for number: int in range(1, 8):
			if rng.randf() < 0.4:
				var native: int = int(pick.call([1, 10, 20]))
				var allowed: Array[int] = []
				allowed.assign([1, 10, 20].filter(func(vlan: int) -> bool: return vlan != native and rng.randf() < 0.6))
				sim.set_port_vlan("switch/%d" % number, rng.randf() < 0.5, native, allowed)
		for net: int in rng.randi_range(0, 2):
			var made: Dictionary = {"name": "", "ip": pick.call(["10.10.10.1", "172.16.0.1", "10.10.20.1"]), "mask": "255.255.255.0", "port": "lan%d" % rng.randi_range(1, 4), "tag": pick.call([0, 10, 20]),
					"dhcp": {"on": false, "first": "", "last": ""}}
			if bool(sim.check_net("router5", 0, made)["ok"]):
				var id: int = sim.set_net("router5", 0, made)
				sim.set_reach("router5", 1, id, rng.randf() < 0.5)
				sim.set_reach("router5", id, 1, rng.randf() < 0.5)
	for device_id: String in ["pc1", "pc2", "server"]:
		sim.set_pc_address(device_id, pick.call(addresses), pick.call(masks), pick.call(gates), Ip.parse("198.51.100.53"))
	for port: String in ["router/eth0", "router/eth1"]:
		sim.set_router_port(port, pick.call(addresses), pick.call(masks))
	if rng.randf() < 0.5:
		sim.set_internet_fixed("router5", pick.call(addresses), pick.call(masks), pick.call(addresses))
	sim.set_nat("router5", rng.randf() < 0.7)
	for machine: NetworkSim.SimDevice in sim.hosting.machines():
		sim.set_machine(machine.id, 256, 10, pick.call(addresses), pick.call(masks), pick.call(gates), "", pick.call([0, 0, 10, 20]))
		sim.set_machine_power(machine.id, rng.randf() < 0.65)
	for round: int in 3:
		sim.add_rule("router5", FirewallRule.tidy({"action": pick.call(["allow", "allow", "block"]), "from": pick.call(["any", "192.0.2.44"]), "outside": 1, "proto": pick.call(["tcp", "any", "udp"]),
				"port": pick.call([22, 80, 0]), "to_ip": Ip.to_text(pick.call(addresses)), "to_port": 0}))
	var tried: Array[String] = []
	var whole: Array = []
	for from: String in ["pc1", "pc2", "laptop", "server", "router", "router5", "net:micke"] + sim.hosting.machines().map(func(machine: NetworkSim.SimDevice) -> String: return machine.id):
		for target: int in addresses:
			if rng.randf() < 0.45:
				continue
			var port: int = int(pick.call([0, 0, 22, 80, 443]))
			var result: Dictionary = sim.ping(from, target) if port == 0 else sim.connect_port(from, target, port)
			whole.append(result)
			tried.append("%s to %s %d: %s. %s" % [from, Ip.to_text(target), port, result["code"], result["plain"]])
	return {"tried": tried, "all": _sum(whole)}


## Spoil one thing in the save, and see whether it is taken.
func _load_broken(seed_value: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var data: Dictionary = JSON.parse_string(JSON.stringify(_left_out({"save": _host.to_save()})["save"])) as Dictionary
	var out: Array = []
	for round: int in 6:
		var spoiled: Dictionary = data.duplicate(true)
		var path: String = _spoil(spoiled, rng)
		if not _without.is_empty() and spoiled.get("version") is float:
			# Without the new fields it is an older save.
			spoiled = SaveFile.migrate(spoiled)
		var sim := NetworkSim.new(1)
		var taken: bool = sim.load_save(spoiled)
		out.append([path, taken, _sum(_left_out({"save": sim.to_save()})["save"]) if taken else ""])
	return {"loads": out}


func _spoil(data: Dictionary, rng: RandomNumberGenerator) -> String:
	if rng.randf() < 0.2:
		# What a switch port carries has to agree with the rest of it.
		var number: String = str(rng.randi_range(1, 6))
		var port: Dictionary = data["devices"]["switch"]["ports"][number]
		var change: Array = [["allowed", [1]], ["allowed", [10]], ["allowed", [2, 2]], ["mode", "trunk"], ["mode", "access"], ["vlan", 10], ["vlan", 2]][rng.randi_range(0, 6)]
		port[change[0]] = change[1]
		return "/devices/switch/ports/%s/%s = %s" % [number, change[0], JSON.stringify(change[1])]
	var at: Variant = data
	var path: String = ""
	while true:
		var keys: Array = (at as Dictionary).keys() if at is Dictionary else range((at as Array).size())
		if path.is_empty() and rng.randf() < 0.6:
			keys = ["devices", "devices", "devices", "cables", "isp", "server"]
		elif path == "/devices" and rng.randf() < 0.7:
			keys = ["router5", "router5", "switch"]
		var key: Variant = keys[rng.randi_range(0, keys.size() - 1)]
		path += "/" + str(key)
		var value: Variant = at[key]
		if (value is Dictionary or value is Array) and not value.is_empty() and rng.randf() < 0.88:
			at = value
			continue
		match rng.randi_range(0, 5):
			0:
				if at is Dictionary:
					(at as Dictionary).erase(key)
				else:
					(at as Array).remove_at(int(key))
				return path + " gone"
			1:
				at[key] = null
			2:
				at[key] = rng.randi_range(-2, 30)
			3:
				at[key] = ["", "auto", "192.168.1.1", "trunk", "on", "arrived", "r8", "s24v"][rng.randi_range(0, 7)]
			4:
				if at is Array:
					(at as Array).append(value)
				else:
					at[key] = [] if value is Dictionary else {}
			5:
				at[key] = not value if value is bool else (value + 1 if value is float else value)
		return "%s = %s" % [path, JSON.stringify(at[key])]
	return path


## A save for the lists to begin with, for each of STARTS.
func _make_starts() -> void:
	for route: String in ["a", "b"]:
		var story: RefCounted = (load("res://tests/story.gd") as GDScript).new()
		var folder: String = OS.get_user_data_dir().path_join("golden_" + route)
		DirAccess.make_dir_recursive_absolute(folder)
		for old: String in DirAccess.get_files_at(folder):
			DirAccess.remove_absolute(folder.path_join(old))
		story.set("save_to", folder)
		if route == "b":
			story.set("plan", "villa")
		story.call("play", GameHost.new(2008), route == "a", "Copy, March" if route == "a" else "")
		var steps: PackedStringArray = PackedStringArray()
		for file: String in DirAccess.get_files_at(folder):
			var step: String = file.get_basename().substr(4)
			steps.append(step)
			if STARTS.has(route + ":" + step):
				DirAccess.copy_absolute(folder.path_join(file), ProjectSettings.globalize_path(DIR + "starts/%s_%s.json" % [route, step]))
			DirAccess.remove_absolute(folder.path_join(file))
		DirAccess.remove_absolute(folder)
		for wanted: String in STARTS:
			if wanted.begins_with(route + ":") and not steps.has(wanted.substr(2)):
				print("golden: the story never comes to %s. It comes to %s" % [wanted, ", ".join(steps)])


# ---------------------------------------------------------------------------
# Writing down

func _note(command: Dictionary, reply: Dictionary) -> void:
	var now: Dictionary = _left_out({"save": _host.to_save(), "state": _host.get_state()})
	var errors: Array[String] = _errors.take()
	if not errors.is_empty():
		reply = reply.merged({"errors": errors})
	_sums.append("%s #%d %s %s %s %s" % [_run_name, _count, str(command["type"]).replace(" ", "_"), _sum(reply), _sum(now["save"]), _sum(now["state"])])
	var changed: Dictionary = {}
	_differences(_before, now, "", changed)
	_told.append(JSON.stringify({"command": command, "reply": reply, "changed": changed}, "", false))
	_before = now
	_count += 1


## The save and the state without the paths that were asked to be left out.
func _left_out(now: Dictionary) -> Dictionary:
	if _without.is_empty():
		return now
	var out: Dictionary = now.duplicate(true)
	for path: String in _without:
		if path.contains("="):
			_erase(out, path.get_slice("=", 0).split("."), path.get_slice("=", 1).to_int())
		else:
			_erase(out, path.split("."))
	return out


static func _erase(at: Variant, path: PackedStringArray, number: Variant = null) -> void:
	if not at is Dictionary:
		return
	for key: Variant in (at as Dictionary).keys() if path[0] == "*" else [path[0]]:
		if path.size() == 1:
			if number == null:
				(at as Dictionary).erase(key)
			else:
				at[key] = number
		elif (at as Dictionary).has(key):
			_erase(at[key], path.slice(1), number)


static func _sum(what: Variant) -> String:
	return JSON.stringify(what, "", false, true).md5_text().left(10)


## Every place where the two are not the same, as path -> what stands there in `b`.
static func _differences(a: Variant, b: Variant, path: String, out: Dictionary) -> void:
	if typeof(a) == typeof(b) and a == b:
		return
	if a is Dictionary and b is Dictionary:
		for key: Variant in b:
			if (a as Dictionary).has(key):
				_differences(a[key], b[key], path + "." + str(key), out)
			else:
				out[path + "." + str(key)] = b[key]
		for key: Variant in a:
			if not (b as Dictionary).has(key):
				out[path + "." + str(key)] = "(gone)"
		return
	if a is Array and b is Array and (a as Array).size() == (b as Array).size():
		for place: int in (a as Array).size():
			_differences(a[place], b[place], "%s[%d]" % [path, place], out)
		return
	out[path] = b


func _write(part: String) -> void:
	var file: FileAccess = FileAccess.open(DIR + "expected/%s.txt" % part, FileAccess.WRITE)
	file.store_string("\n".join(_sums) + "\n")
	file.close()
	var bytes: PackedByteArray = "\n".join(_told).to_utf8_buffer()
	file = FileAccess.open(DIR + "expected/%s.rec" % part, FileAccess.WRITE)
	file.store_64(bytes.size())
	file.store_buffer(bytes.compress(FileAccess.COMPRESSION_ZSTD))
	file.close()
	print("golden %s: wrote down %d commands" % [part, _sums.size()])


# ---------------------------------------------------------------------------
# Comparing

func _compare(part: String) -> bool:
	var expected: PackedStringArray = FileAccess.get_file_as_string(DIR + "expected/%s.txt" % part).strip_edges().split("\n", false)
	if expected == _sums:
		return true
	if expected.is_empty():
		print("golden: nothing is written down for %s" % part)
		return false
	var at: int = 0
	while at < mini(expected.size(), _sums.size()) and expected[at] == _sums[at]:
		at += 1
	if at >= mini(expected.size(), _sums.size()):
		print("golden %s: there were %d commands, now there are %d" % [part, expected.size(), _sums.size()])
		return false
	_tell(part, at, expected[at])
	return false


## The first command after which something is not as it was, and what that is.
func _tell(part: String, at: int, was_line: String) -> void:
	var now: Dictionary = JSON.parse_string(_told[at]) as Dictionary
	print("\nThe first difference in %s is in %s." % [part, _sums[at].get_slice(" #", 0)])
	for place: int in range(maxi(0, at - 3), at):
		if _sums[place].get_slice(" #", 0) == _sums[at].get_slice(" #", 0):
			print("  before it: #%s  %s" % [_sums[place].get_slice("#", 1).get_slice(" ", 0), JSON.stringify((JSON.parse_string(_told[place]) as Dictionary)["command"])])
	print("  command:   #%s  %s" % [_sums[at].get_slice("#", 1).get_slice(" ", 0), JSON.stringify(now["command"])])
	var sums: Array = [was_line.split(" "), _sums[at].split(" ")]
	for place: int in 3:
		if sums[0][-3 + place] != sums[1][-3 + place]:
			print("  %s is not the same" % ["the reply", "the save", "the state"][place])
	var was: Dictionary = _recorded(part, at)
	if was.is_empty():
		print("  what it was is not in expected/%s.rec. Now it is: %s" % [part, _told[at].left(3000)])
		return
	var found: Dictionary = {}
	_differences(was["command"], now["command"], "command", found)
	_differences(was["reply"], now["reply"], "reply", found)
	_print_found(was, now, found)
	var paths: Dictionary = {}
	for path: String in (was["changed"] as Dictionary).keys() + (now["changed"] as Dictionary).keys():
		paths[path] = true
	for path: String in paths:
		var old: Variant = was["changed"].get(path, "(not changed by it)")
		var new: Variant = now["changed"].get(path, "(not changed by it)")
		var inside: Dictionary = {}
		_differences(old, new, path.trim_prefix("."), inside)
		_print_found({path.trim_prefix("."): old}, {path.trim_prefix("."): new}, inside)
		found.merge(inside)
	if found.is_empty():
		print("  the values are the same, and only their order or their kind (1 or 1.0) is not")


var _printed: int = 0

func _print_found(_was: Dictionary, _now: Dictionary, found: Dictionary) -> void:
	var olds: Dictionary = {}
	for start: String in _was:
		if _now.has(start):
			_differences(_now[start], _was[start], start, olds)
	for path: String in found:
		_printed += 1
		if _printed > SHOWN:
			return
		print("  %s\n      was  %s\n      is   %s" % [path, JSON.stringify(olds.get(path, "(not there)")).left(500), JSON.stringify(found[path]).left(500)])


func _recorded(part: String, at: int) -> Dictionary:
	var file: FileAccess = FileAccess.open(DIR + "expected/%s.rec" % part, FileAccess.READ)
	if file == null:
		return {}
	var size: int = file.get_64()
	var text: String = file.get_buffer(file.get_length() - 8).decompress(size, FileAccess.COMPRESSION_ZSTD).get_string_from_utf8()
	var lines: PackedStringArray = text.split("\n")
	return JSON.parse_string(lines[at]) as Dictionary if at < lines.size() else {}
