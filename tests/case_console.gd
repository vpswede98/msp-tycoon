extends "res://tests/case_auction.gd"
## Base for the tests of the switch that is only set by typing to it. counter() is the Saturday afternoon after the auction, in our office,
## with the K24 on the counter as it came. type() goes the whole way: the black window, the host, and the answer on the screen.

const K24 := "o_k24"
const OFFICE_PC := "o_pc"
const WORD := "Siv1998"
const GIVEN := "Garaget"

var _session: CliSession


func counter() -> GameHost:
	var h: GameHost = at("over")
	go(h, "office")
	return h


## With its plug in and the blue cable to the computer on the desk.
func connected() -> GameHost:
	var h: GameHost = counter()
	does(h, PowerPlugCommand.new(K24, true))
	does(h, PlugConsoleCommand.new(K24, OFFICE_PC))
	return h


func opened_up() -> GameHost:
	var h: GameHost = connected()
	does(h, OpenConsoleCommand.new(K24, WORD))
	return h


func emptied() -> GameHost:
	var h: GameHost = connected()
	does(h, EmptyDeviceCommand.new(K24))
	return h


func box(h: GameHost) -> Dictionary:
	return device(h, K24)


## The network cable from the computer on the desk goes to this port of the switch, and another from there to the router, in the port it had before.
func between(h: GameHost, port: String, up: String) -> void:
	var had: String = str(device(h, OFFICE_PC)["ports"]["eth0"]["peer"])
	unplug(h, OFFICE_PC + "/eth0")
	does(h, ConnectCableCommand.new(OFFICE_PC + "/eth0", K24 + "/" + port))
	does(h, ConnectCableCommand.new(K24 + "/" + up, had))


## Its plug out of the wall and in again.
func replug(h: GameHost) -> void:
	for on: bool in [false, true]:
		does(h, PowerPlugCommand.new(K24, on))
		if _session != null:
			_session.see(h.get_state())  # the window looks at every new state


## Somebody sits down at the black window.
func sits_down(h: GameHost) -> void:
	_session = CliSession.new()
	_session.open(h.get_state(), K24)


## Types these lines one after the other and gives what the last one was answered with. Whatever the host refuses is on the screen.
func type(h: GameHost, lines: Array) -> Array[String]:
	var last: Array[String] = []
	for line: String in lines:
		var out: Dictionary = _session.enter(line, h.get_state())
		last.assign(out["lines"] as Array)
		var replies: Array[Dictionary] = []
		for command: NetCommand in out["commands"]:
			replies.append(h.submit(NetCommand.from_dict(JSON.parse_string(JSON.stringify(command.to_dict())) as Dictionary)))  # as it goes over a network
			if not bool(replies[-1]["ok"]):
				break
		if not replies.is_empty():
			last.append_array(_session.answer(replies, h.get_state()))
	return last


func prompt(h: GameHost) -> String:
	_session.see(h.get_state())
	return _session.prompt()


## What it is set to now, as the state tells it.
func set_to(h: GameHost) -> Dictionary:
	return CliShow.settings(box(h)).duplicate(true)
