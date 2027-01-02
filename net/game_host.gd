class_name GameHost
extends RefCounted
## The one place where the game changes. Players send commands. The host checks each
## one, applies it to the simulation and tells everyone the new state.
##
## Single player uses this same class with one local player. Clients never decide an
## outcome: they submit a command and show what comes back.

signal state_changed(state: Dictionary)
signal ping_done(result: Dictionary)
signal lookup_done(result: Dictionary)

## There is one company so far and player 1 owns all of it.
const OWNER_ID := 1

var _sim: NetworkSim
var _log: Array[Dictionary] = []
var _rest: Dictionary = {}  # what the calendar says, worked out when the state is read for the first time after a command


func _init(seed_value: int = 1) -> void:
	_sim = NetworkSim.new(seed_value)


## Run one command. Returns {"ok", "code", "text", "field"}, plus what the command adds:
## "ping" for a ping, "lookup" for a name lookup, "cable_id" for a new cable, "order_id"
## for an order, "lent" when money was spent, "day", "days" and "events" when days passed,
## "connect" for a connection, "tries" for what Micke tried, and "machine_id", "rule_id",
## "net_id" or "invoice_id" for what was made, and "tripped", "watts" and "capacity" for
## the generator, "tells" and "call" for what Micke says on the phone in the night. "net_done" is there when this kept the customers' machines away from the firm's
## own PCs for the first time. An accepted firewall rule can come with a "text" too.
## At the clinic "cut" is what went off by it without anybody having been told, and "back" what works again.
## A refused command changes nothing.
##
## `person` is who does it: the player, or somebody in the firm that NetworkSim.add_person() knows. It is not
## a part of the command, because only the host may say it. What a player's computer sends is the player's.
func submit(command: NetCommand, player_id: int = 1, person: String = NetworkSim.PLAYER) -> Dictionary:
	if command == null:
		return NetCommand.refuse("UNKNOWN_COMMAND", _sim.error_text("UNKNOWN_COMMAND"))
	if player_id != OWNER_ID:
		return NetCommand.refuse("NOT_YOURS", _sim.error_text("NOT_YOURS"))
	if not _sim.people.has(person):
		return NetCommand.refuse("UNKNOWN_PERSON", _sim.error_text("UNKNOWN_PERSON"))
	_sim.who = person
	var reply: Dictionary = _carry_out(command)
	_rest = {}
	_sim.who = NetworkSim.PLAYER
	if not bool(reply["ok"]):
		return reply
	var entry: Dictionary = command.to_dict()
	if person != NetworkSim.PLAYER:
		entry["person"] = person
	_log.append(entry)
	state_changed.emit(get_state())
	if reply.has("ping"):
		ping_done.emit(reply["ping"] as Dictionary)
	if reply.has("lookup"):
		lookup_done.emit(reply["lookup"] as Dictionary)
	return reply


func _carry_out(command: NetCommand) -> Dictionary:
	var verdict: Dictionary = NightRules.check(_sim, command)
	if bool(verdict["ok"]):
		verdict = PlaceRules.check(_sim, command)
	if bool(verdict["ok"]):
		verdict = command.validate(_sim)
	if not bool(verdict.get("ok", false)):
		return verdict
	var reply: Dictionary = NetCommand.accept()
	var worked: Array[String] = OutWork.before(_sim)
	var swapped: Array[String] = OutWork.behind(_sim, command.type_name(), command.to_dict())
	# The evening is the player's. What somebody else does goes on beside it.
	if command.takes_time() and _sim.who == NetworkSim.PLAYER:
		_sim.firm.spend_time(command.type_name(), command.share_of_time())
	reply.merge(command.apply(_sim), true)
	if _sim.after_command(command.type_name()):
		reply["net_done"] = true
	FullDays.after(_sim, command.type_name())
	reply.merge(OutWork.after(_sim, command.type_name(), worked, swapped))
	return reply


## The state of the game. firm.rest is what the calendar says: see EndDayCommand.rest().
func get_state() -> Dictionary:
	var state: Dictionary = _sim.get_state()
	if _rest.is_empty():
		_rest = EndDayCommand.rest(_sim, state)
	state["firm"]["rest"] = _rest.duplicate()
	return state


## Every accepted command since the game was started or loaded, in order, with "person" when it was not the
## player's. Replaying it
## on a host that starts from the same place gives the same state and the same results.
func get_log() -> Array[Dictionary]:
	return _log.duplicate(true)


## Everything needed to carry on later, as plain values that can be written as JSON.
## SaveFile.write() puts it on disk.
func to_save() -> Dictionary:
	return _sim.to_save()


## Carry on from a save. Returns false, and changes nothing, if it cannot be used.
func load_save(data: Dictionary) -> bool:
	var usable: Dictionary = SaveFile.migrate(data)
	if usable.is_empty():
		return false
	var loaded := NetworkSim.new(1)
	if not loaded.load_save(usable):
		return false
	_sim = loaded
	_rest = {}
	_log.clear()
	state_changed.emit(get_state())
	return true
