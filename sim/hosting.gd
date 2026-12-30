class_name Hosting
extends RefCounted
## The server: where it stands, whether it is level and switched on, the parts put into it,
## and the machines made on it, with the memory and disk each was promised.
##
## It counts and checks sizes and names. Where the machines sit on the network is
## NetworkSim's business: each machine is a SimDevice of kind "vm" behind the server's
## port. The values come from data/server.json.
##
## There can be two of them. The second has two network ports, and each is a small switch of its
## own: a machine hangs on one of them, and so does the server's own page. Nothing said about
## `host` means the first one.

const SERVER_PATH := "res://data/server.json"
const SHOP_PATH := "res://data/shop.json"
const PORT := "eth0"
const FIRST := "server"
const SECOND := "server2"
const NICS: Dictionary = {"server": ["eth0"], "server2": ["eth0", "eth1"]}
const SECOND_DATA := "g240"
const ON_TYRES := "tyres"
const ON_SHELF := "shelf"

var power: bool = false
var level: bool = false
var place: String = ON_TYRES
var parts: Array[String] = []  # item ids of what has been fitted

## The second one: whether it is on, whether it stands level, and which port its page is on.
var second: Dictionary = blank_second()

## Names for ports that other places answer on, from data/sites.json.
var more_services: Array = []

var _machines: Array[NetworkSim.SimDevice] = []
var _next_id: int = 1
var _data: Dictionary = {}
var _gives: Dictionary = {}  # part -> {"memory": new total} or {"disk": new total}


func _init() -> void:
	_data = OutWork.read_file(SERVER_PATH)
	for raw: Variant in OutWork.read_file(SHOP_PATH).get("items", []) as Array:
		if (raw as Dictionary).has("gives"):
			_gives[str((raw as Dictionary)["id"])] = (raw as Dictionary)["gives"]


func reset() -> void:
	more_services = []
	power = false
	level = false
	place = ON_TYRES
	parts = []
	second = blank_second()
	_machines = []
	_next_id = 1


## The second one the way it comes out of its box.
static func blank_second() -> Dictionary:
	return {"power": false, "level": true, "page_port": PORT}


# ---------------------------------------------------------------------------
# Reading

## Every machine, in the order they were made, or only those on one of the servers.
func machines(host: String = "") -> Array[NetworkSim.SimDevice]:
	if host.is_empty():
		return _machines
	return _machines.filter(func(found: NetworkSim.SimDevice) -> bool: return host_of(found) == host)


## The server this machine is on.
static func host_of(found: NetworkSim.SimDevice) -> String:
	return str(found.info.get("host", FIRST))


## The network port of its server this machine hangs on.
static func nic_of(found: NetworkSim.SimDevice) -> String:
	return str(found.info.get("nic", PORT))


func is_powered(host: String) -> bool:
	return bool(second["power"]) if host == SECOND else power


func is_level(host: String) -> bool:
	return bool(second["level"]) if host == SECOND else level


## The machine with this id, or null.
func machine(machine_id: String) -> NetworkSim.SimDevice:
	for found: NetworkSim.SimDevice in _machines:
		if found.id == machine_id:
			return found
	return null


func size_value(what: String, key: String, host: String = FIRST) -> int:
	return int((_data_of(host).get(what, {}) as Dictionary).get(key, 0))


## What data/server.json says of this server.
func _data_of(host: String) -> Dictionary:
	return _data.get(SECOND_DATA, {}) as Dictionary if host == SECOND else _data


## What it costs in electricity a month.
func electricity(host: String) -> int:
	return int(_data_of(host).get("electricity", 0))


## How much memory or disk the server has, with what has been fitted. Parts only go in the first one.
func total(what: String, host: String = FIRST) -> int:
	var out: int = size_value(what, "total", host)
	if host != FIRST:
		return out
	for part: String in parts:
		out = int((_gives[part] as Dictionary).get(what, out))
	return out


## How much memory or disk is promised to machines, running or not.
func used(what: String, host: String = FIRST) -> int:
	var sum: int = 0
	for found: NetworkSim.SimDevice in machines(host):
		sum += found.memory if what == "memory" else found.disk
	return sum


func free_size(what: String, host: String = FIRST) -> int:
	return total(what, host) - size_value(what, "own", host) - used(what, host)


func system_info(system_id: String) -> Dictionary:
	for raw: Variant in _data.get("systems", []) as Array:
		if str((raw as Dictionary).get("id", "")) == system_id:
			return raw as Dictionary
	return {}


## What usually answers on a port: "SSH", "web page", "server page" or "".
func service_name(proto: String, port: int) -> String:
	for raw: Variant in (_data.get("services", []) as Array) + more_services:
		var service: Dictionary = raw as Dictionary
		if str(service["proto"]) == proto and int(service["port"]) == port:
			return str(service["name"])
	return ""


func service_port(service_id: String) -> int:
	for raw: Variant in _data.get("services", []) as Array:
		if str((raw as Dictionary)["id"]) == service_id:
			return int((raw as Dictionary)["port"])
	return -1


## The server's part of its device entry in the state.
func snapshot(host: String = FIRST) -> Dictionary:
	var out: Dictionary = {"power": is_powered(host), "level": is_level(host), "memory": _bar("memory", host), "disk": _bar("disk", host), "machines": _listed(host)}
	if host == SECOND:
		out["page_port"] = second["page_port"]
	else:
		out.merge({"parts": parts.duplicate(), "place": place})
	return out


## The machines on one server, or on both with "". One on the second says so, and on which port:
## {"host", "nic"}. One without them is on the first.
func _listed(host: String) -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	for found: NetworkSim.SimDevice in machines(host):
		var port: NetworkSim.SimPort = found.ports[PORT] as NetworkSim.SimPort
		list.append({
			"id": found.id, "name": found.name, "memory": found.memory, "disk": found.disk, "system": found.system,
			"on": found.on, "ip": Ip.to_text(port.ip), "mask": Ip.to_text(port.mask), "gateway": Ip.to_text(found.gateway),
			"web": found.web, "customer": found.customer, "vlan": found.vlan,
		})
		list[-1].merge(found.info)
	return list


func _bar(what: String, host: String) -> Dictionary:
	return {"total": total(what, host), "own": size_value(what, "own", host), "used": used(what, host), "free": free_size(what, host)}


# ---------------------------------------------------------------------------
# Checking. Each returns {} when it is fine, or {"code", "key", "field", "values"}: the
# key names a sentence in data/command_errors.json.

func check_name(name: String) -> Dictionary:
	var most: int = int(_data.get("machine_name_max", 20))
	if name.is_empty():
		return _bad("BAD_NAME", "MACHINE_NAME_EMPTY", "name", {})
	if name.length() > most:
		return _bad("BAD_NAME", "MACHINE_NAME_LONG", "name", {"max": most})
	for sign_text: String in name:
		if not Customers.is_letter(sign_text) and not Customers.is_digit(sign_text) and not sign_text in [" ", "-", "'"]:
			return _bad("BAD_NAME", "MACHINE_NAME_SIGNS", "name", {"sign": sign_text})
	for found: NetworkSim.SimDevice in _machines:
		if found.name.to_lower() == name.to_lower():
			return _bad("NAME_TAKEN", "MACHINE_NAME_TAKEN", "name", {"name": found.name})
	return {}


## Check the memory and disk asked for. `changed` is the machine that would get them, or
## null for a new one: what it has already is not counted twice.
func check_size(memory: int, disk: int, system_id: String, changed: NetworkSim.SimDevice = null, host: String = FIRST) -> Dictionary:
	var system: Dictionary = system_info(system_id)
	if system.is_empty():
		return _bad("UNKNOWN_SYSTEM", "UNKNOWN_SYSTEM", "system", {})
	for what: String in ["memory", "disk"]:
		var wanted: int = memory if what == "memory" else disk
		var least: int = size_value(what, "least", host)
		var step: int = maxi(1, size_value(what, "step", host))
		var upper: String = what.to_upper()
		if wanted < least or wanted % step != 0:
			return _bad("BAD_" + upper, "BAD_" + upper, what, {"value": wanted, "least": least, "step": step})
		var needs: int = int(system["min_" + what])
		if wanted < needs:
			return _bad("SYSTEM_TOO_BIG", "SYSTEM_NEEDS_" + upper, what, {"system": system["name"], "least": needs})
		var left: int = free_size(what, host)
		if changed != null:
			left += changed.memory if what == "memory" else changed.disk
		if wanted > left:
			return _bad("NOT_ENOUGH_" + upper, "NOT_ENOUGH_" + upper, what, {"value": wanted, "free": left})
	return {}


func _bad(code: String, key: String, field: String, values: Dictionary) -> Dictionary:
	return {"code": code, "key": key, "field": field, "values": values}


# ---------------------------------------------------------------------------
# Changing. Only NetworkSim calls these, after validation.

func add(name: String, memory: int, disk: int, system: String, host: String = FIRST, nic: String = PORT) -> NetworkSim.SimDevice:
	var made: NetworkSim.SimDevice = _blank("vm%d" % _next_id)
	_next_id += 1
	made.name = name
	made.memory = memory
	made.disk = disk
	made.system = system
	_hang_on(made, host, nic)
	_machines.append(made)
	return made


## What is on the first server carries no mark of it.
static func _hang_on(made: NetworkSim.SimDevice, host: String, nic: String) -> void:
	made.info = {"host": host, "nic": nic} if host != FIRST else {}


func set_nic(machine_id: String, nic: String) -> void:
	_hang_on(machine(machine_id), host_of(machine(machine_id)), nic)


## The second one goes back in its box: off, and with nothing on it.
func clear_second() -> void:
	for found: NetworkSim.SimDevice in machines(SECOND):
		_machines.erase(found)
	second = blank_second()


func fit(part: String) -> void:
	if not parts.has(part):
		parts.append(part)


func remove(machine_id: String) -> void:
	_machines.erase(machine(machine_id))


func _blank(machine_id: String) -> NetworkSim.SimDevice:
	var made := NetworkSim.SimDevice.new()
	made.id = machine_id
	made.kind = "vm"
	made.on = false
	var port := NetworkSim.SimPort.new()
	port.name = PORT
	port.label = "network port"
	made.ports[PORT] = port
	made.port_order.append(PORT)
	return made


# ---------------------------------------------------------------------------
# Saving

func to_save() -> Dictionary:
	var out: Dictionary = {"power": power, "level": level, "machines": _listed(""), "next_machine_id": _next_id,
			"parts": parts.duplicate(), "place": place}
	if second != blank_second():
		out["second"] = second.duplicate()
	return out


## Take over what to_save() wrote. Returns false when it cannot be used.
func load_save(data: Dictionary) -> bool:
	if not data.get("machines", null) is Array or not data.get("parts", null) is Array or not str(data.get("place", "")) in [ON_TYRES, ON_SHELF]:
		return false
	reset()
	place = str(data["place"])
	for part: Variant in data["parts"] as Array:
		if not _gives.has(str(part)):
			return false
		fit(str(part))
	power = bool(data.get("power", false))
	level = bool(data.get("level", false))
	if not _load_second(data.get("second", blank_second())):
		return false
	for raw: Variant in data["machines"] as Array:
		if not raw is Dictionary:
			return false
		var saved: Dictionary = raw as Dictionary
		var machine_id: String = str(saved.get("id", ""))
		var number: String = machine_id.trim_prefix("vm")
		if not machine_id.begins_with("vm") or not number.is_valid_int() or machine(machine_id) != null:
			return false
		var made: NetworkSim.SimDevice = _blank(machine_id)
		made.name = str(saved.get("name", ""))
		made.memory = int(saved.get("memory", 0))
		made.disk = int(saved.get("disk", 0))
		made.system = str(saved.get("system", ""))
		var host: String = str(saved.get("host", FIRST))
		var nic: String = str(saved.get("nic", PORT))
		if not NICS.has(host) or not NICS[host].has(nic):
			return false
		_hang_on(made, host, nic)
		if made.name.is_empty() or not check_size(made.memory, made.disk, made.system, null, host).is_empty():
			return false
		made.on = bool(saved.get("on", false))
		made.web = bool(saved.get("web", false))
		made.customer = str(saved.get("customer", ""))
		made.gateway = Ip.parse(str(saved.get("gateway", "")))
		made.vlan = NetworkSim._whole(saved.get("vlan", null))
		if made.vlan < 0 or made.vlan > NetworkSim.VLAN_MAX:
			return false
		var port: NetworkSim.SimPort = made.ports[PORT] as NetworkSim.SimPort
		port.ip = Ip.parse(str(saved.get("ip", "")))
		port.mask = Ip.parse(str(saved.get("mask", "")))
		_machines.append(made)
		_next_id = maxi(_next_id, number.to_int() + 1)
	_next_id = maxi(_next_id, int(data.get("next_machine_id", 1)))
	return true


func _load_second(saved: Variant) -> bool:
	if not saved is Dictionary or not (saved as Dictionary).get("power", null) is bool or not (saved as Dictionary).get("level", null) is bool:
		return false
	var port: String = str((saved as Dictionary).get("page_port", ""))
	if not NICS[SECOND].has(port):
		return false
	second = {"power": saved["power"], "level": saved["level"], "page_port": port}
	return true
