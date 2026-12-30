class_name StaffErrand
extends RefCounted
## Somebody of ours does an errand at the school from the paper the player wrote. They send the same commands as the player
## does, and those are checked in the same way. They follow the paper. What is not on it they solve the way that person would:
##
## - Kent-Ove does what it says and nothing else. He rings when a number he needs is missing.
## - Malin finds the numbers herself, changes one thing more than she was asked to, and says so only when it was asked for.
## - Marita clears away what is in the way so that it works today, and does not ask why it was full.
## - Dragan finds the cause himself, and is stopped in the door by a teacher who has not been told that he comes.
##
## It is a part of going home, so it is not in the host's list of commands: the same evening gives the same result.

const BOX := "s_box"


static func new_day(sim: NetworkSim) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var school: SchoolJob = sim.firm.school
	var staff: Staff = sim.firm.staff
	if school.stage != SchoolJob.PLANNED or school.self_goes or school.go_day != sim.firm.day or staff.hired == "":
		return out
	staff.tells = []
	staff.stuck = ""
	if staff.hired == "malin":
		_tell(staff, "late")
	var clock: int = sim.firm.clock
	sim.firm.clock = GameDate.minutes_of(str(Staff.value("at")))
	_be_there(sim)
	_work(sim)
	# If they have to ring it is ten in the morning, and the rest of the day waits for the answer.
	if staff.stuck == "":
		sim.firm.clock = clock
	sim._school_found = {}
	out.append({"type": "staff_rings" if staff.stuck != "" else "staff_done", "day": sim.firm.day, "who": staff.hired, "at": sim.firm.clock, "said": told(staff),
			"needs_player": staff.stuck != "" or staff.tells.any(func(one: Dictionary) -> bool: return str(one["id"]) == "one_more")})
	return out


## Everything they have to tell, in their own words. "" when nobody works here.
static func told(staff: Staff) -> String:
	if not staff.works_here():
		return ""
	var words: Dictionary = (Staff.file()["tells"] as Dictionary)[staff.hired]
	return "\n".join(PackedStringArray(staff.tells.map(func(one: Dictionary) -> String: return str(words[one["id"]]).format(one["values"]))))


## Say what they asked for, or let it ring. They go on from there, now or on the next school day if it got too late for them.
## When nobody rings any more the working day is over.
static func help(sim: NetworkSim, answer: String, way: String, value: String) -> void:
	_help(sim, answer, way, value)
	if sim.firm.staff.stuck == "":
		sim.firm.clock = sim.firm.evening()


static func _help(sim: NetworkSim, answer: String, way: String, value: String) -> void:
	var staff: Staff = sim.firm.staff
	var school: SchoolJob = sim.firm.school
	if not staff.works_here():
		# Whoever rang does not work here any more, so somebody still has to go there: as in Staff.put_away().
		staff.stuck = ""
		if school.stage == SchoolJob.RINGS:
			school.come_to(SchoolJob.DAYTIME, sim.firm.day)
		return
	var lines: Array = staff.paper.get_or_add("lines", [])
	var noon: int = GameDate.minutes_of(str(Staff.value("again_at")))
	if answer == "let_ring" and staff.things.has("mobile") and sim.firm.clock < noon:
		sim.firm.clock = noon
		return
	var late: bool = answer == "vouch" and had_to_leave(sim)
	match answer:
		"come_home", "let_ring":
			if answer == "let_ring":
				_tell(staff, "not_answered")
			staff.stuck = ""
			_leave(sim)
			school.come_to(SchoolJob.AGAIN, sim.firm.day)
			return
		"page":
			lines.append("page")
		"lesson":
			lines.append("ask_first")
		"vouch":
			school.vouched = true
		"what":
			if not lines.has("what"):
				lines.append("what")
			staff.paper["way"] = way
			staff.paper["value"] = value
	staff.stuck = ""
	if late:
		school.come_to(SchoolJob.PLANNED, sim.firm.day)
		school.go_day = SchoolDay.next_school_day(sim.firm.day)
		_leave(sim)
		return
	_be_there(sim)
	_work(sim)


## Dragan fetches his son on Tuesdays and Thursdays, and a teacher who has stopped him wants to finish the lesson first. With a telephone
## in his pocket he hands it to her, and is let in at once.
static func had_to_leave(sim: NetworkSim) -> bool:
	var staff: Staff = sim.firm.staff
	return not staff.things.has("mobile") and (Staff.info(staff.hired).get("leaves_early", []) as Array).any(func(weekday: Variant) -> bool: return int(weekday) == GameDate.weekday_of(sim.firm.day))


# ---------------------------------------------------------------------------

static func _work(sim: NetworkSim) -> void:
	var staff: Staff = sim.firm.staff
	var who: String = staff.hired
	var lines: Array = staff.paper["lines"]
	if who == "dragan" and not lines.has("vouch") and not sim.firm.school.vouched:
		return _ring(sim, Staff.TEACHER)
	if who == "kent_ove" and not lines.has("page"):
		return _ring(sim, Staff.PAGE)
	var way: String = str(staff.paper["way"])
	var value: String = str(staff.paper["value"])
	if not lines.has("what"):
		if who == "kent_ove":
			return _ring(sim, Staff.WHAT)
		way = str(Staff.info(who).get("own_way", "time"))
		value = str(Staff.info(who)["own_idea"])
		_tell(staff, "own_idea")
	if way == "typed" and not lines.has("ask_first"):
		return _ring(sim, Staff.LESSON)
	var refused: Dictionary = {}
	var done: int = 0
	for command: NetCommand in commands(sim, way, value):
		var reply: Dictionary = _do(sim, command)
		if not bool(reply["ok"]) and refused.is_empty():
			refused = reply
		done += int(bool(reply["ok"]))
	if not refused.is_empty():
		return _ring(sim, Staff.REFUSED, {"text": refused["text"]})
	# There may have been fewer to take back than the paper says.
	_tell(staff, "did_free_one" if way == "free" and done == 1 else "did_" + way, {"value": how_long(int(value)) if way == "time" else str(done) if way == "free" else value})
	if who == "malin" and not lines.has("copier"):
		var pool: RouterNet = sim.net_of(sim.dev(BOX), RouterNet.FIRST)
		var first: String = str(Staff.info(who)["own_range"])
		if pool.dhcp_on and Ip.parse(first) < pool.dhcp_first and bool(_do(sim, SetDhcpCommand.new(BOX, true, first, Ip.to_text(pool.dhcp_last)))["ok"]):
			_tell(staff, "one_more" if lines.has("write_down") else "one_more_quiet", {"first": first})
	var have: Array = room_now(sim)
	if who == "dragan" or lines.has("try_all"):
		var off: Array = SchoolDay.room(sim).filter(func(id: String) -> bool: return not have.has(id))
		if not off.is_empty():
			return _ring(sim, Staff.STILL, {"count": off.size(), "pcs": SchoolWork._numbers(off)})
		_tell(staff, "tried_all")
	else:
		_tell(staff, "tried_one" if have.has(SchoolDay.room(sim)[0]) else "tried_one_off")
	if lines.has("write_down") and who != "malin":
		_tell(staff, "wrote")
	_leave(sim)
	sim.firm.school.come_to(SchoolJob.RESULT, sim.firm.day)


## The commands that a line on the paper comes to. "time" is minutes, "range" the last address to hand out, "typed" the
## address of the first computer, and "free" how many addresses to take back, from those who have been gone the longest.
static func commands(sim: NetworkSim, way: String, value: String) -> Array[NetCommand]:
	var out: Array[NetCommand] = []
	var pool: RouterNet = sim.net_of(sim.dev(BOX), RouterNet.FIRST)
	match way:
		"time":
			out.append(SetDhcpCommand.new(BOX, true, Ip.to_text(pool.dhcp_first), Ip.to_text(pool.dhcp_last), RouterNet.FIRST, value.to_int()))
		"range":
			out.append(SetDhcpCommand.new(BOX, true, Ip.to_text(pool.dhcp_first), value))
		"typed":
			for at: int in SchoolDay.room(sim).size():
				out.append(SetPcAddressCommand.new(str(SchoolDay.room(sim)[at]), Ip.to_text(Ip.parse(value) + at) if Ip.parse(value) >= 0 else value, Ip.to_text(pool.mask), Ip.to_text(pool.ip), Ip.to_text(sim.dev(BOX).dns)))
		"free":
			var gone: Array = SchoolDay.list(sim, BOX).filter(func(one: Dictionary) -> bool: return not bool(one["here"]))
			for one: Dictionary in gone.slice(0, value.to_int()):
				out.append(FreeLeaseCommand.new(BOX, str(one["id"])))
	return out


## What is wrong with this line for the paper, as a name in data/command_errors.json, or "". Only what cannot be read at all: a number
## that is wrong is theirs to find out about.
static func bad_line(way: String, value: String) -> String:
	if not Staff.WAYS.has(way):
		return "PAPER_WAY"
	if way in ["time", "free"]:
		return "" if value.is_valid_int() and value.to_int() > 0 else "PAPER_NUMBER"
	return "" if Ip.parse(value) >= 0 else "PAPER_ADDRESS"


static func how_long(minutes: int) -> String:
	var words: Dictionary = Staff.file()["time"]
	for one: Array in [["days", 1440], ["hours", 60]]:
		if minutes % int(one[1]) == 0:
			@warning_ignore("integer_division")
			var count: int = minutes / int(one[1])
			return str(words[one[0]]).format({"n": count}) if count > 1 else str(words[str(one[0]) + "_one"])
	return str(words["minutes"]).format({"n": minutes}) if minutes > 1 else str(words["minutes_one"])


## Which of the sixteen have the internet now.
static func room_now(sim: NetworkSim) -> Array:
	var out: Array = []
	for one: Dictionary in SchoolDay._try_all(sim):
		if bool(one["ok"]):
			out.append(one["id"])
	return out


# ---------------------------------------------------------------------------

## As GameHost does it: where they stand decides what they can reach, and a command that is refused changes nothing.
static func _do(sim: NetworkSim, command: NetCommand) -> Dictionary:
	sim.who = sim.firm.staff.hired
	var verdict: Dictionary = PlaceRules.check(sim, command)
	if bool(verdict["ok"]):
		verdict = command.validate(sim)
	if bool(verdict["ok"]):
		verdict = NetCommand.accept().merged(command.apply(sim), true)
		sim.after_command(command.type_name())
	sim.who = NetworkSim.PLAYER
	return verdict


static func _be_there(sim: NetworkSim) -> void:
	if not sim.people.has(sim.firm.staff.hired):
		sim.add_person(sim.firm.staff.hired)
	if str(sim.people[sim.firm.staff.hired]) != SchoolDay.SITE:
		_do(sim, GoCommand.new(SchoolDay.SITE))


static func _leave(sim: NetworkSim) -> void:
	sim.remove_person(sim.firm.staff.hired)
	sim._school_found = {}
	sim._settle()


static func _ring(sim: NetworkSim, why: String, values: Dictionary = {}) -> void:
	sim.firm.staff.stuck = why
	_tell(sim.firm.staff, "stuck_" + why, values)
	sim.firm.school.come_to(SchoolJob.RINGS, sim.firm.day)


static func _tell(staff: Staff, id: String, values: Dictionary = {}) -> void:
	staff.tells.append({"id": id, "values": values})
