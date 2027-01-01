extends RefCounted
## A switch with 24 ports and a black window beside it, for the tests of what is typed there. It is the one in the garage made into another model,
## with the blue cable to PC-1, and every line is judged and carried out by the real commands. The K24 in our office, through the host and with its
## plug and its button, is in tests/test_console.gd.

const SWITCH := "switch"
const DESK := "pc1"

var sim := NetworkSim.new(1)
var session: CliSession
## Everything that has been on the screen, with what was typed.
var screen: Array[String] = []
## What the last line asked the host for: the commands, or for several ports at once {"command": "SetPortsVlan", and what it says}.
var sent: Array = []
var closed: bool = false

var _state: Dictionary = {}


func _init(words: CliWords = null, model: String = "k24") -> void:
	sim._become(_box(), model)
	# The one in the garage has a name for VLAN 1 from the start, and a K24 has none.
	_box().info = _box().info.duplicate()
	_box().info.erase("vlan_name")
	_box().vlans.assign([{"id": 1, "name": ""}])
	_box().name = "Tallnet " + model.to_upper()
	if model == "k24":
		_box().console_to = DESK
	session = CliSession.new(words)
	fresh()
	session.open(_state, SWITCH)


func _box() -> NetworkSim.SimDevice:
	return sim.dev(SWITCH)


## As it came from P-O: locked, and set to what the old firm had.
func from_the_auction() -> void:
	Console.as_it_came(sim, _box())
	_box().plugged = true
	fresh()
	session.open(_state, SWITCH)


func take(set_to: Dictionary) -> void:
	assert(Console.take_settings(sim, _box(), set_to), "no command could have set it so")


## How it is set now, in the form that CliShow.settings() gives.
func settings() -> Dictionary:
	return CliShow.settings(box_state()).duplicate(true)


func box_state() -> Dictionary:
	return _state["devices"][SWITCH] as Dictionary


func state() -> Dictionary:
	return _state


func fresh() -> void:
	_state = {"devices": {SWITCH: (sim.get_state()["devices"][SWITCH] as Dictionary).duplicate(true)}}


## Type a line and press Enter. Returns what the box answers.
func type(line: String) -> Array[String]:
	var before: String = session.prompt()
	var hidden: bool = before == "Password: "
	screen.append(before + ("" if hidden else line))
	var out: Dictionary = session.enter(line, _state)
	var lines: Array[String] = []
	lines.assign(out["lines"] as Array)
	sent = (out["commands"] as Array).map(_described)
	closed = bool(out["close"])
	if not sent.is_empty():
		var replies: Array[Dictionary] = []
		for command: NetCommand in out["commands"]:
			replies.append(command.validate(sim))
			if not bool(replies[-1]["ok"]):
				break
			command.apply(sim)
		fresh()
		lines.append_array(session.answer(replies, _state))
	screen.append_array(lines)
	return lines


## Several lines after each other. Returns the answer to the last one.
func types(lines: Array) -> Array[String]:
	var last: Array[String] = []
	for line: String in lines:
		last = type(line)
	return last


func ask(line: String) -> Array[String]:
	screen.append(session.prompt() + line + "?")
	var lines: Array[String] = session.help(line, _state)
	screen.append_array(lines)
	return lines


func tab(line: String) -> String:
	return session.complete(line, _state)


## For the tests that read what was asked for word by word.
func _described(command: NetCommand) -> Variant:
	if not command is SetPortsVlanCommand:
		return command
	var many: SetPortsVlanCommand = command as SetPortsVlanCommand
	return {"command": "SetPortsVlan", "device_id": many.device_id, "ports": many.ports, "mode": "trunk" if many.trunk else "access", "vlan": many.vlan, "allowed": many.allowed}
