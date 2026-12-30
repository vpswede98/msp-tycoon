extends "res://tests/case_care.gd"
## What is said on the evenings of the copies, and whether it leads anywhere.

const HOME := "203.0.113.71"  ## the clinic's address on the internet


func evening_lines(h: GameHost) -> Array:
	return (c(h)["lines"]["birgitta"] as Array).filter(func(line: String) -> bool: return line.begins_with("copy/evenings/"))


## Our server, then the treatment room, then our server again. The computer has to be on at night in the end, and Birgitta does what she was asked last.
func test_birgitta_can_be_asked_again_when_the_copy_moves() -> void:
	var h: GameHost = at(3)
	drive_to_clinic(h)
	does(h, TryCopyBackCommand.new(0))
	say(h, "eva", "copy/copy_one")
	say(h, "eva", "copy/catch/one_night")
	say(h, "birgitta", "copy/evenings")
	equal(evening_lines(h), ["copy/evenings/night"], "she can be asked to leave it on")
	for _round: int in 2:
		say(h, "birgitta", "copy/evenings/night")
		equal([c(h)["evenings"], evening_lines(h)], ["night", []], "she leaves it on, and there is nothing to ask twice")
		say(h, "eva", "copy/change/yes")
		say(h, "eva", "copy/copy_treat")
		say(h, "eva", "copy/catch/one_night")
		equal(evening_lines(h), ["copy/evenings/day"], "now she need not")
		say(h, "birgitta", "copy/evenings/day")
		equal([c(h)["evenings"], evening_lines(h)], ["day", []], "she switches it off again")
		say(h, "eva", "copy/change/yes")
		say(h, "eva", "copy/copy_one")
		say(h, "eva", "copy/catch/one_night")
		equal(evening_lines(h), ["copy/evenings/night"], "and back")
	h = reloaded(h)
	equal(evening_lines(h), ["copy/evenings/night"], "also after the game has been closed")


## The step says that Copies finds the port by itself. Port 22 leads to Micke, and nothing but the rule is changed.
func test_copies_needs_no_port_typed_in() -> void:
	var step: Dictionary = (OutWork.read_file("res://data/care_steps.json")["c1"]["steps"] as Dictionary)["copy_door"]
	for key: String in ["taken_ask", "taken_where"]:
		check(not str(step[key]).contains("rite the same"), "%s sends nobody to a field that is not there" % key)
		check(str(step[key]).contains("{free_port}"), "%s names a port" % key)
	var h: GameHost = at(3)
	var vm: String = str(does(h, CreateMachineCommand.new("records", 128, 20, "barkbat", "192.168.10.20", "255.255.255.0", "192.168.10.1", "clinic"))["machine_id"])
	does(h, SetMachinePowerCommand.new(vm, true))
	drive_to_clinic(h)
	does(h, SetCopyCommand.new("k_rec", vm, 1))
	check(not bool(c(h)["copy_ways"]["copy_one"]["ok"]), "it ends up at Micke's")
	go(h, "garage")
	does(h, AddRuleCommand.new("router5", rule(CopyWork.free_port(h._sim), "192.168.10.20", {"to_port": 22, "from": HOME})))
	check(bool(c(h)["copy_ways"]["copy_one"]["ok"]), "the rule was all it needed: " + str(c(h)["copy_ways"]["copy_one"]["text"]))


## The programs on Birgitta's computer have a maker, and the maker is on the list of what has been invented.
func test_the_makers_are_on_the_list() -> void:
	var list: String = FileAccess.get_file_as_string("res://docs/ART_DIRECTION.md")
	var programs: Dictionary = OutWork.read_file("res://data/copies.json")
	for key: String in ["window", "patients"]:
		var row: String = ""
		for line: String in list.split("\n"):
			if line.begins_with("| **%s**" % str(programs[key]["maker"]).get_slice(",", 0)):
				row = line
		check(row.contains(str(programs[key]["make"])), "%s has its row" % programs[key]["make"])


## Micke is shut out while he also waits for something else, such as more memory. His letter is there once whatever else he wants.
func test_a_letter_about_being_shut_out_is_never_lost() -> void:
	var letters: Dictionary = OutWork.read_file("res://data/letters.json")
	var state: Dictionary = at(3).get_state().duplicate(true)
	var firm_now: Dictionary = state["firm"]
	var micke: Dictionary = firm_now["customers"]["micke"]
	var today: int = int(firm_now["day"])
	(firm_now["care"]["mails"] as Array).append({"id": "micke_shut_home", "day": today, "at": 0, "values": {}, "reply": ""})
	for want: String in ["", "more"]:
		micke["want"] = want
		micke["want_day"] = today
		micke["trouble"] = {"day": today, "code": "NO_LINK", "at": 0}
		var ids: Array = FirmMail.mails(state, letters, {}).map(func(mail: Dictionary) -> String: return str(mail["id"]))
		equal(ids.count("micke_shut_home"), 1, "want '%s': %s" % [want, str(ids)])


## The card says in the morning that somebody has written, and the step sends the player to the letter. It must be there when the player comes in.
func test_every_letter_is_there_when_the_player_comes_in() -> void:
	var times: Array = ((OutWork.read_file("res://data/care_mails.json")["after"] as Dictionary).values())
	for id: String in Care.words()["mails"]:
		times.append(str(Care.words()["mails"][id]["time"]))
	var looked_at: int = 0
	for time: String in times:
		if time != "{time}":
			looked_at += 1
			check(GameDate.minutes_of(time) <= FirmMail.COMES_IN, "a letter at %s comes after the player" % time)
	check(looked_at >= 8, "the letters were looked at: %d" % looked_at)


func agneta(h: GameHost) -> String:
	var found: Dictionary = CareLines.opening(h.get_state(), "agneta", "")
	if not found.is_empty() and not CareLines.has_heard(h.get_state(), "agneta", str(found["topic"])):
		does(h, NoteSeenCommand.new(CareLines.heard_key("agneta", str(found["topic"]))))
	for line: String in found.get("lines", []):
		check(line != "" and not line.contains("{"), "filled in: " + line)
	return str(found.get("topic", ""))


## Agneta says what is true when she is talked to, from the first word to the day after, and the box has its own name again when it is done.
func test_agneta_from_the_first_word_to_the_last() -> void:
	var h: GameHost = at(5)
	go(h, "school")
	var began: Array = [agneta(h), agneta(h), c(h)["school"].get("title", "")]
	equal(began, ["papers_first", "papers_waiting", "WELCOME TO MATHS PRISON"], "she tells it once")
	does(h, SetDhcpCommand.new("s_box", true, c(h)["school"]["before_first"], c(h)["school"]["before_last"]))
	equal(agneta(h), "papers_waiting", "the front row has not asked again")
	check(let_one_ask(h), "one of them can")
	equal(agneta(h), "papers_ready", "they are all online, and she has not been told")
	say(h, "agneta", "prison/you_done")
	equal([agneta(h), c(h)["lines"]["agneta"].has("prison/still_open")], ["papers_done", true], "she asks what happens the next time")
	does(h, SetPasswordCommand.new("s_box"))
	say(h, "agneta", "prison/own_password")
	h = reloaded(h)
	equal([agneta(h), c(h)["school"].has("title")], ["papers_after", false], "and then it is over")


## Whoever is sent to the sawmill reads the same line on the screen as Rolf does.
func test_kent_ove_counts_the_same_pieces() -> void:
	var words: Dictionary = Care.words()["staff"]["tells"]["kent_ove"]
	check(str(words["mill_done"]).contains("{pieces}"), "he says how many it is that day: " + str(words["mill_done"]))


## Rolf answers whenever he is clicked on the evening of the papers: before the box is read, once more after that, and when it is gone.
func test_rolf_is_never_silent_about_the_yellow_box() -> void:
	var h: GameHost = at(5)
	go(h, "mill")
	for expected: String in ["papers_first", "papers_waiting"]:
		var usual: String = str(does(h, TalkCommand.new("rolf"))["topic"])
		var found: Dictionary = CareLines.opening(h.get_state(), "rolf", usual)
		equal(str(found.get("topic", "")), expected, "how he begins")
		check(not (found.get("lines", []) as Array).is_empty(), expected + ": he says something")
		for line: String in found.get("lines", []):
			check(line != "" and not line.contains("{"), "filled in: " + line)
		does(h, NoteSeenCommand.new(CareLines.heard_key("rolf", expected)))
	var said: Array = CareLines.choices(h.get_state(), "rolf")
	equal(said.map(func(one: Dictionary) -> String: return str(one["id"])), ["yellow/since", "yellow/says", "yellow/planks"], "what he can be asked")
	for one: Dictionary in said:
		check(str(one["text"]) != "" and not str(one["text"]).contains("{"), "filled in: " + str(one["text"]))
		var reply: Dictionary = h.submit(NetCommand.from_dict(one["command"] as Dictionary))
		check(bool(reply["ok"]) and not (reply.get("text", []) as Array).is_empty(), "%s is answered: %s" % [one["id"], str(reply)])
	h._sim.dev("m_saw").patch = 1
	h._sim.dev("m_saw").restart = false
	h._sim.after_command("restart_pc")
	equal(CareLines.choices(h.get_state(), "rolf").map(func(one: Dictionary) -> String: return str(one["id"])), ["yellow/you_done"], "he can be told")
	say(h, "rolf", "yellow/you_done")
	var topic: String = str(does(h, TalkCommand.new("rolf"))["topic"])
	equal(CareLines.opening(h.get_state(), "rolf", topic), {}, "the yellow box is over")
	check(not PlaceTalk.lines(h.get_state(), "rolf", topic).is_empty(), "and he has something else to say: " + topic)
