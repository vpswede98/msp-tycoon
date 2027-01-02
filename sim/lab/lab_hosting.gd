class_name LabHosting
extends Hosting
## The servers on a sheet: any number of them, each with its power, the port its own page is on, and its machines.
##
## They stand level and are on from the start, and nothing is fitted in them. What each model holds is in data/server.json, as in the story.

const BIG := "g240"

var _servers: Dictionary = {}  # device id -> {"model", "power", "page_port"}


func add_server(id: String, model: String, port_name: String) -> void:
	_servers[id] = {"model": model, "power": true, "page_port": port_name}


## The server goes, with every machine on it.
func remove_server(id: String) -> void:
	for found: NetworkSim.SimDevice in machines(id):
		_machines.erase(found)
	_servers.erase(id)


func has_server(id: String) -> bool:
	return _servers.has(id)


func page_port(id: String) -> String:
	return str(_servers[id]["page_port"])


func set_page_port(id: String, port_name: String) -> void:
	_servers[id]["page_port"] = port_name


func set_powered(id: String, on: bool) -> void:
	_servers[id]["power"] = on


func is_powered(host: String) -> bool:
	return bool((_servers.get(host, {}) as Dictionary).get("power", false))


func is_level(_host: String) -> bool:
	return true


func total(what: String, host: String = FIRST) -> int:
	return size_value(what, "total", host)


func snapshot(host: String = FIRST) -> Dictionary:
	return {
		"power": is_powered(host), "level": true, "memory": _bar("memory", host), "disk": _bar("disk", host), "machines": _listed(host),
		"page_port": page_port(host), "parts": [], "place": ON_SHELF,
	}


## A machine with this number, which a save has or a copy needs. The next new one gets a higher number.
func add_as(number: int, host: String, nic: String) -> NetworkSim.SimDevice:
	var made: NetworkSim.SimDevice = _blank("vm%d" % number)
	_hang_on(made, host, nic)
	_machines.append(made)
	_next_id = maxi(_next_id, number + 1)
	return made


## Numbers below this one are used up.
func next_number() -> int:
	return _next_id


func use_up(number: int) -> void:
	_next_id = maxi(_next_id, number)


## The names of the ports that a sheet has names for go before those of the story, where 443 is the page of a server of ours.
func service_name(proto: String, port: int) -> String:
	for service: Dictionary in LabSim.facts()["services"]:
		for one: Dictionary in service["ports"]:
			if str(one["proto"]) == proto and int(one["port"]) == port:
				return str(service["called"])
	return super(proto, port)


func _data_of(host: String) -> Dictionary:
	return _data.get(SECOND_DATA, {}) as Dictionary if str((_servers.get(host, {}) as Dictionary).get("model", "")) == BIG else _data
