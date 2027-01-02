class_name LabHost
extends GameHost
## The host of a sheet in network mode. It has the same face as GameHost, so every window of the game works with it: commands in, state out,
## and the same answers from a ping. Beside that it can take back what was done, and do it again.

const TYPES: Dictionary = {
	"lab_add": "res://net/commands/lab_add_command.gd",
	"lab_move": "res://net/commands/lab_move_command.gd",
	"lab_remove": "res://net/commands/lab_remove_command.gd",
	"lab_copy": "res://net/commands/lab_copy_command.gd",
	"lab_text": "res://net/commands/lab_text_command.gd",
	"lab_frame": "res://net/commands/lab_frame_command.gd",
	"lab_serve": "res://net/commands/lab_serve_command.gd",
	"lab_name_server": "res://net/commands/lab_name_server_command.gd",
	"lab_pool": "res://net/commands/lab_pool_command.gd",
	"lab_relay": "res://net/commands/lab_relay_command.gd",
	"lab_vlan_ip": "res://net/commands/lab_vlan_ip_command.gd",
	"lab_spare": "res://net/commands/lab_spare_command.gd",
	"lab_internet": "res://net/commands/lab_internet_command.gd",
	"lab_bare": "res://net/commands/lab_bare_command.gd",
	"lab_ask": "res://net/commands/lab_ask_command.gd",
	"lab_acl": "res://net/commands/lab_acl_command.gd",
	"lab_bundle": "res://net/commands/lab_bundle_command.gd",
	"lab_tree": "res://net/commands/lab_tree_command.gd",
	"lab_ospf": "res://net/commands/lab_ospf_command.gd",
	"lab_ospf_side": "res://net/commands/lab_ospf_side_command.gd",
}
## The commands of the story that mean the same on a sheet. All others belong to the story.
const FROM_THE_STORY: PackedStringArray = ["connect_cable", "disconnect_cable", "set_pc_address", "set_pc_auto", "renew_address", "ping", "lookup", "connect",
		"set_router_lan", "set_internet", "set_nat", "set_dhcp", "free_lease", "set_extra_address", "add_rule", "remove_rule", "change_rule", "move_rule",
		"set_router_net", "remove_router_net", "set_reach", "set_reach_ports", "set_route", "remove_route",
		"set_vlan", "remove_vlan", "set_port_vlan", "set_ports_vlan", "set_ports_shut", "set_spanning_tree", "set_name", "set_secret", "open_console", "close_console",
		"save_settings", "restart_device", "empty_device", "power_plug", "plug_console",
		"set_power", "set_server_address", "create_machine", "set_machine", "set_machine_power", "delete_machine", "reach_from_machine"]
## What asks and leaves everything as it was. There is nothing to take back afterwards.
const ONLY_ASKS: PackedStringArray = ["ping", "lookup", "connect", "reach_from_machine", "open_console", "close_console", "lab_ask"]
## What is about an internet side, which a router with nothing but routed ports does not have.
const INTERNET_SIDE: PackedStringArray = ["set_internet", "set_nat", "set_extra_address", "add_rule", "remove_rule", "change_rule", "move_rule"]

## What is told otherwise to a switch that routes: its networks are its VLANs.
const NOT_ON_A_SWITCH: PackedStringArray = ["set_router_lan", "set_router_net", "remove_router_net", "set_dhcp", "set_reach", "set_reach_ports"]

var _back: Array[Dictionary] = []  # the sheets before each step, the last one last
var _ahead: Array[Dictionary] = []
var _before: Dictionary = {}  # while several commands are one step: the sheet before the first of them
var _steps: int = 0
var _has_changed: bool = false


func _init(seed_value: int = 1) -> void:
	_sim = LabSim.new(seed_value)


func sheet() -> LabSim:
	return _sim as LabSim


## The command somebody wrote down, one of the sheet's or one of the story's, or null when it is none. See NetCommand.from_dict().
static func command_from(data: Dictionary) -> NetCommand:
	var type: String = str(data.get("type", ""))
	return NetCommand.read_as(str(TYPES[type]), data) if TYPES.has(type) else NetCommand.from_dict(data)


func submit(command: NetCommand, player_id: int = 1, _person: String = NetworkSim.PLAYER) -> Dictionary:
	if command == null:
		return NetCommand.refuse("UNKNOWN_COMMAND", _sim.error_text("UNKNOWN_COMMAND"))
	if player_id != OWNER_ID:
		return NetCommand.refuse("NOT_YOURS", _sim.error_text("NOT_YOURS"))
	var reply: Dictionary = _carry_out(command)
	if not bool(reply["ok"]):
		return reply
	_log.append(command.to_dict())
	if _steps == 0:
		state_changed.emit(get_state())
	if reply.has("ping"):
		ping_done.emit(reply["ping"] as Dictionary)
	if reply.has("lookup"):
		lookup_done.emit(reply["lookup"] as Dictionary)
	return reply


func _carry_out(command: NetCommand) -> Dictionary:
	var type: String = command.type_name()
	var verdict: Dictionary = _may(command)
	if bool(verdict["ok"]):
		verdict = command.validate(_sim)
	if not bool(verdict.get("ok", false)):
		return verdict
	var changes: bool = not ONLY_ASKS.has(type)
	if changes and _steps == 0:
		_note(_sim.to_save())
	_has_changed = _has_changed or changes
	var reply: Dictionary = NetCommand.accept()
	reply.merge(command.apply(_sim), true)
	_sim.firm.last_try = {}
	for kind: String in ["ping", "connect", "lookup"]:
		if reply.has(kind):
			sheet().tried = (reply[kind] as Dictionary).merged({"lookup": true} if kind == "lookup" else {})
	return reply


## Whether this kind of thing can be done on a sheet, and to this device.
func _may(command: NetCommand) -> Dictionary:
	var type: String = command.type_name()
	if TYPES.has(type):
		return NetCommand.accept()
	if not FROM_THE_STORY.has(type):
		return NetCommand.refuse("UNKNOWN_COMMAND", _sim.error_text("LAB_NOT_HERE"))
	var data: Dictionary = command.to_dict()
	var device: NetworkSim.SimDevice = _sim.dev(str(data.get("device_id", "")))
	if type == "set_dhcp" and device != null and bool(data["on"]) and _sim.net_of(device, int(data["net"])) != null and _sim.net_of(device, int(data["net"])).relay >= 0:
		return NetCommand.refuse("LAB_RELAY_HERE", _sim.error_text("LAB_RELAY_HERE", {"to": Ip.to_text(_sim.net_of(device, int(data["net"])).relay)}), "first")
	if device == null or not sheet().is_routed(device):
		return NetCommand.accept()
	if NOT_ON_A_SWITCH.has(type) and LabVlanIp.is_core(device):
		return NetCommand.refuse("UNKNOWN_COMMAND", _sim.error_text("LAB_NOT_HERE"))
	if INTERNET_SIDE.has(type):
		return NetCommand.refuse("NO_INTERNET_SIDE", _sim.error_text("LAB_NO_INTERNET_SIDE", {"device": device.name}))
	if type == "set_dhcp" and bool(data["on"]) and _sim.net_of(device, int(data["net"])) != null and _sim.net_of(device, int(data["net"])).ip < 0:
		return NetCommand.refuse("NO_IP", _sim.error_text("LAB_PORT_NO_ADDRESS"), "first")
	if type == "set_route" and _sim.set_nets(device).is_empty():
		return NetCommand.refuse("NO_IP", _sim.error_text("LAB_NO_NETWORKS", {"device": device.name}), "via")
	return NetCommand.accept()


func get_state() -> Dictionary:
	var state: Dictionary = _sim.get_state()
	state["firm"]["rest"] = {}
	return state


# ---------------------------------------------------------------------------
# Taking back

## Keep the sheet as it was. What had been taken back is gone from here on.
func _note(before: Dictionary) -> void:
	_back.append(before)
	if _back.size() > int(LabSim.facts()["undo"]):
		_back.pop_front()
	_ahead.clear()


## Everything until end_step() is one step for undo(), such as moving ten things at once. The state is only told at the end. It can be nested.
func begin_step() -> void:
	if _steps == 0:
		_before = _sim.to_save()
		_has_changed = false
	_steps += 1


func end_step() -> void:
	if _steps == 0:
		return
	_steps -= 1
	if _steps > 0:
		return
	if _has_changed:
		_note(_before)
	_before = {}
	state_changed.emit(get_state())


## Take back the last step for good, because one of its commands was refused half way. It cannot be done again.
func drop_step() -> void:
	if undo():
		_ahead.clear()
		state_changed.emit(get_state())


func can_undo() -> bool:
	return not _back.is_empty() and _steps == 0


func can_redo() -> bool:
	return not _ahead.is_empty() and _steps == 0


## Take back the last step. Returns false when there is none.
func undo() -> bool:
	return can_undo() and _go_to(_back, _ahead)


## Do again what was taken back last.
func redo() -> bool:
	return can_redo() and _go_to(_ahead, _back)


func _go_to(from: Array[Dictionary], other: Array[Dictionary]) -> bool:
	var now: Dictionary = _sim.to_save()
	var wanted: Dictionary = (from.pop_back() as Dictionary).duplicate(true)
	# A number that was used stays used, also for something that is not there any more.
	wanted["next"] = now["next"]
	if not _take(wanted):
		return false
	other.append(now)
	state_changed.emit(get_state())
	return true


## Another sheet in place of this one. False, and nothing has changed, when it is none.
func _take(data: Dictionary) -> bool:
	var loaded := LabSim.new(1)
	if not loaded.load_save(data):
		return false
	loaded._rng.state = _sim._rng.state
	loaded.asked = sheet().asked
	loaded.tried = sheet().tried
	_sim = loaded
	return true


# ---------------------------------------------------------------------------

## Carry on from a sheet that LabFile has read. Returns false, and changes nothing, when it cannot be used.
func load_save(data: Dictionary) -> bool:
	if not _take(data):
		return false
	sheet().tried = {}
	_back.clear()
	_ahead.clear()
	_log.clear()
	_steps = 0
	state_changed.emit(get_state())
	return true
