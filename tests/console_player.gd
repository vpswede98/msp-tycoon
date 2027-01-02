extends RefCounted
## Somebody who does what Jocke says with the second-hand switch in our office, for the tests that play a whole story. They type what stands on the
## yellow note, line by line in the black window, and nothing they were not told.


## Does what this step asks for. Returns what was done, a line for each. A line that begins with "REFUSED" is a fault.
static func act(h: GameHost, step: String) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	match step:
		"console_plug":
			_do(h, PowerPlugCommand.new(Auction.K24, true), out)
		"console_cable":
			_do(h, PlugConsoleCommand.new(Auction.K24, GuideConsole.PC), out)
		"console_open":
			if str(GuideConsole.targets(h.get_state(), step)["kind"]) == "thing":
				_do(h, EmptyDeviceCommand.new(Auction.K24), out)
			else:
				_type(h, step, out)
		"console_name":
			_type(h, step, out)
		"console_save", "console_restart":
			_do(h, PowerPlugCommand.new(Auction.K24, false), out)  # it goes in again at the next step
		_:
			out.append("REFUSED nobody knows what to do at " + step)
	return out


## Sits down at the window and types the note. When the switch asks for a password that is not on it, the game remembers that it has asked.
static func _type(h: GameHost, step: String, out: PackedStringArray) -> void:
	var session := CliSession.new()
	session.open(h.get_state(), Auction.K24)
	var asks: String = ""
	for line: String in str(GuideConsole.texts(h.get_state(), step)["note"]).split("\n"):
		var answer: Dictionary = session.enter(line, h.get_state())
		asks = str(answer["ask"])
		var replies: Array[Dictionary] = []
		for command: NetCommand in answer["commands"]:
			replies.append(_do(h, command, out))
			if not bool(replies[-1]["ok"]):
				break
		var said: Array = answer["lines"] if replies.is_empty() else session.answer(replies, h.get_state())
		if said.any(func(one: String) -> bool: return one.begins_with("%")):
			out.append("REFUSED \"%s\" is answered with %s" % [line, said])
	if asks == "password":
		_do(h, NoteSeenCommand.new(Console.ASKED), out)


static func _do(h: GameHost, command: NetCommand, out: PackedStringArray) -> Dictionary:
	var reply: Dictionary = h.submit(command)
	out.append(("CONSOLE  " if bool(reply["ok"]) else "REFUSED ") + JSON.stringify(command.to_dict()) + ("" if bool(reply["ok"]) else " " + str(reply["text"])))
	return reply
