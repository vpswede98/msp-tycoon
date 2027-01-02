extends "res://tests/case_firm.gd"
## "How we do it": one home that works, a paper with three things to choose for each line, and somebody who does it at two more homes. What goes
## wrong there has to follow from the paper and from the place, the player has to see why, and any way that works has to count.

const StandardSheet := preload("res://ui/sheets/standard_sheet.gd")
const ONE := "sippbacken"
const TWO := "krakvilan"
const THREE := "lindvreten"
const BEST: Dictionary = {"outside": "look", "inside": "look", "visitors": "look", "apart": "same", "alarm": "look", "lift": "leave"}


func begun() -> GameHost:
	var h: GameHost = host()
	StandardRun.begin(h._sim, true)
	h._sim.after_command("reset")
	return h


func no(h: GameHost, command: NetCommand, code: String) -> void:
	refused(h.submit(command), code if command != null else "UNKNOWN_COMMAND", code, str({"BAD_PAPER": "lines", "UNKNOWN_PLACE": "place", "UNKNOWN_PERSON": "by"}.get(code, "")) if command != null else "")


## The best paper with something else on some of its lines.
func paper(with: Dictionary = {}) -> Dictionary:
	return BEST.merged(with, true)


func all_of(how: String) -> Dictionary:
	var out: Dictionary = {}
	for line: String in Standard.LINES:
		out[line] = how
	return out


func how(h: GameHost) -> Dictionary:
	return firm(h)["standard"]


func home(h: GameHost, site: String) -> Dictionary:
	return (how(h)["places"] as Array).filter(func(one: Dictionary) -> bool: return str(one["id"]) == site)[0]


func faults(h: GameHost, site: String) -> Array:
	return Standard.checks(h._sim, site).filter(func(one: Dictionary) -> bool: return not bool(one["ok"])).map(func(one: Dictionary) -> String: return str(one["id"]))


func told(h: GameHost, site: String) -> Array:
	return (h._sim.firm.standard.places[site]["tells"] as Array).map(func(one: Dictionary) -> String: return str(one["id"]))


func write(h: GameHost, lines: Dictionary) -> void:
	does(h, MakeStandardCommand.new(lines) if h._sim.firm.standard.version() == 0 else ChangeStandardCommand.new(lines))


func send(h: GameHost, site: String) -> void:
	does(h, UseStandardCommand.new(site, Standard.who()))


# ---------------------------------------------------------------------------

func test_nothing_of_it_before_it_is_open() -> void:
	Standard.forced = 0
	var h: GameHost = host()
	check(not firm(h).has("standard"), "nothing in the state")
	no(h, MakeStandardCommand.new(all_of("same")), "NO_PAPER")
	StandardRun.begin(h._sim)
	check(not firm(h).has("standard"), "and nothing when it is switched off in a game that has it")
	for command: NetCommand in [MakeStandardCommand.new(all_of("same")), ChangeStandardCommand.new(all_of("same")), UseStandardCommand.new(TWO, Standard.who())]:
		no(h, command, "NO_PAPER")
	check(not (h.get_state()["place"]["known"] as Array).has(TWO), "the homes are not on the map")
	check(not (h.get_state()["devices"] as Dictionary).has("hb_box"), "and none of their things are in the state")
	check(host().load_save(h.to_save()), "such a game still loads")
	Standard.forced = 1
	check(firm(h).has("standard"), "and with the switch on it is there")
	Standard.forced = -1


func test_the_first_home_works_and_is_what_the_paper_says() -> void:
	var h: GameHost = begun()
	equal(faults(h, ONE), [], "everything works at the first one")
	equal(Standard.values(h._sim), {"wan": "203.0.113.131", "net": "192.168.10", "first": 100, "last": 200, "tag": 30, "hole": 6, "port": "", "guests": "192.168.30", "alarm": 50, "lift": 77}, "the numbers are read off the home as it stands")
	check(not Standard.works(h._sim, TWO) and not Standard.works(h._sim, THREE), "nothing is done at the others")
	equal((how(h)["lines"] as Array).size(), 6, "six lines")
	for line: Dictionary in how(h)["lines"]:
		for key: String in ["before", "value", "after", "same", "look", "leave"]:
			check(str(line[key]) != "" and not str(line[key]).contains("{"), "%s of %s is said" % [key, line["id"]])
	check(not h._sim.people.has(Standard.who()), "nobody is left standing there")


func test_the_best_paper_is_right_at_both() -> void:
	var h: GameHost = begun()
	write(h, BEST)
	for site: String in [TWO, THREE]:
		send(h, site)
		equal(faults(h, site), [], "everything works at " + site)
		equal(str(home(h, site)["hours"]), "3 hours", "and it took as long as a good paper takes")
	check(bool(how(h)["over"]), "then it is over")
	equal(str(how(h)["hours"]), "6 hours", "together")
	equal(str(how(h)["by_hand"]), "10 hours", "against ten")
	equal(faults(h, ONE), [], "nobody has touched the first one")


## Each of these follows from one line and from what stands in that home.
func test_every_line_goes_wrong_in_its_own_way() -> void:
	# There is time to look up four of them, so one that is looked up as well takes the time of the alarm centre.
	var cases: Array = [
		[{"outside": "same"}, TWO, ["net", "alarm", "phone"], "saw_net_wrong"],
		[{"outside": "leave"}, TWO, ["net", "alarm", "phone"], "saw_net_empty"],
		[{"inside": "same"}, TWO, [], "tried_works"],
		[{"inside": "same"}, THREE, ["net", "print"], "saw_print_two"],
		[{"inside": "leave"}, TWO, ["medicine", "print", "alarm"], "saw_print_apart"],
		[{"visitors": "same"}, TWO, [], "tried_works"],
		[{"visitors": "same"}, THREE, ["apart"], "refused_switch"],
		[{"visitors": "leave"}, TWO, ["apart"], "saw_apart"],
		[{"apart": "look"}, TWO, ["alarm", "apart"], "look_apart_open"],
		[{"apart": "look"}, THREE, ["alarm"], "time"],
		[{"apart": "look", "alarm": "same"}, THREE, [], "tried_works"],
		[{"apart": "leave"}, THREE, ["apart"], "saw_apart"],
		[{"alarm": "same"}, TWO, ["alarm"], "saw_alarm_other"],
		[{"alarm": "same"}, THREE, [], "tried_works"],
		[{"alarm": "leave"}, THREE, ["alarm"], "saw_alarm_none"],
		[{"lift": "same"}, TWO, [], "tried_works"],
		[{"lift": "same"}, THREE, ["nobody"], "saw_nobody"],
		[{"lift": "look"}, TWO, [], "tried_so_far"],
		[{"lift": "look", "inside": "same"}, TWO, [], "look_lift_none"],
	]
	for one: Array in cases:
		var h: GameHost = begun()
		write(h, paper(one[0]))
		send(h, one[1])
		equal(faults(h, one[1]), one[2], "%s at %s" % [one[0], one[1]])
		check(told(h, one[1]).has(one[3]), "%s at %s is told as %s, not only %s" % [one[0], one[1], one[3], told(h, one[1])])
		equal(faults(h, ONE), [], "the first home does not notice")
		for text: String in home(h, one[1])["tells"]:
			check(not text.contains("{") and text != "", "told in whole words: " + text)


func paper_number(number: int) -> Dictionary:
	var lines: Dictionary = {}
	var left: int = number
	for line: String in Standard.LINES:
		lines[line] = Standard.CHOICES[left % 3]
		@warning_ignore("integer_division")
		left = left / 3
	return lines


## What there was no time for is not done yet, and nobody went wrong there. Whoever stands in that home sees that it doesn't work, and can ask why.
func test_what_there_was_no_time_for_can_be_asked_about_there() -> void:
	var h: GameHost = begun()
	write(h, all_of("look"))
	send(h, THREE)
	send(h, TWO)
	equal(faults(h, THREE), ["alarm"], "there was no time for the alarm centre")
	var sheet := StandardSheet.new()
	sheet.show_how(how(h))
	sheet.turn_to(THREE)
	equal([asks_why(sheet), not_yet(sheet)], [[], 1], "in our office it is still to be done, and nothing is wrong")
	does(h, UseStandardCommand.new(THREE, Standard.SELF))
	sheet.show_how(how(h))
	equal([asks_why(sheet), not_yet(sheet)], [["alarm"], 0], "there it has a cross and a Why?")
	sheet.jocke_says("Click Why? by the first cross.")
	check(sheet.strip.foot_text() != "", "and how to go about it stands under what Jocke says")
	sheet.turn_to(TWO)
	equal([asks_why(sheet), not_yet(sheet)], [["apart"], 1], "at the other home the alarm centre is still to be done")
	sheet.turn_to("paper")
	var on_paper: String = " ".join(PackedStringArray(sheet.find_children("*", "Label", true, false).map(func(one: Node) -> String: return (one as Label).text)))
	check(on_paper.contains("Lines 5 and 6 are still to do."), "and so it stands on the paper")
	sheet.turn_to(THREE)
	does(h, AddRuleCommand.new("hc_box", {"action": "allow", "from": "192.0.2.171", "outside": 1, "proto": "tcp", "port": 5200, "to_ip": "192.168.10.50"}))
	sheet.show_how(how(h))
	equal([asks_why(sheet), not_yet(sheet), bool(home(h, THREE)["works"])], [[], 0, true], "then everything has a tick")
	sheet.jocke_says("Everything on the list has a tick.")
	equal(sheet.strip.foot_text(), "", "and nothing more is to be clicked on the drawing")
	does(h, UseStandardCommand.new(THREE, Standard.BACK))
	sheet.show_how(how(h))
	sheet.turn_to(TWO)
	equal([asks_why(sheet), not_yet(sheet)], [["apart"], 1], "and in our office the other home is as it was")
	sheet.free()


## The checks with a Why? on the note.
func asks_why(sheet: StandardSheet) -> Array:
	return sheet.buttons.keys().filter(func(key: String) -> bool: return key.begins_with("why:")).map(func(key: String) -> String: return key.trim_prefix("why:"))


## How many of them have a dash instead of a cross or a tick.
func not_yet(sheet: StandardSheet) -> int:
	return sheet._on_note.find_children("*", "", true, false).filter(func(one: Node) -> bool: return one is StandardSheet.CheckMark and (one as StandardSheet.CheckMark).is_open).size()


## However somebody has left a home: whoever goes there can set it right on the router's and the switch's own pages, until everything has a tick.
func test_everything_can_be_ticked_by_hand() -> void:
	var h: GameHost = begun()
	for site: String in [TWO, THREE]:
		var kept: Dictionary = StandardRun._keep(h._sim, site)
		var seen: Dictionary = {}
		for number: int in range(-1, 729):
			afresh(h, site, kept, paper_number(maxi(number, 0)))
			for visit: int in 2 if number >= 0 else 1:
				if number >= 0:
					if Standard.works(h._sim, site):
						break
					StandardRun.visit(h._sim, site)
				var left_as: String = Standard.how_set(h._sim, site)
				if seen.has(left_as) or Standard.works(h._sim, site):
					continue
				seen[left_as] = true
				var before: Dictionary = StandardRun._keep(h._sim, site)
				var its: Dictionary = (h._sim.firm.standard.places[site] as Dictionary).duplicate(true)
				mend(h, site)
				if not faults(h, site).is_empty():
					check(false, "%s cannot be mended after %s: %s" % [site, paper_number(maxi(number, 0)), faults(h, site)])
				StandardRun._put_back(h._sim, site, before)
				h._sim._site_found = {}
				h._sim.firm.standard.places[site] = its
		check(seen.size() > 40, "%s was left in %d ways, and each of them could be set right" % [site, seen.size()])


## As anybody would who begins from the top: what is there is taken away, and then the router is set, the visitors' cable is moved to it and
## the alarm centre is let in.
func mend(h: GameHost, site: String) -> void:
	var box: String = Standard.thing(h._sim, site, "box")
	var air: String = Standard.thing(h._sim, site, "air") + "/lan1"
	does(h, UseStandardCommand.new(site, Standard.SELF))
	for rule: Dictionary in h._sim.dev(box).rules.duplicate():
		does(h, RemoveRuleCommand.new(box, int(rule["id"])))
	for net: RouterNet in h._sim.dev(box).nets.slice(1):
		does(h, RemoveRouterNetCommand.new(box, net.id))
	does(h, SetInternetCommand.new(box, "fixed", Standard.values(h._sim)["wan"].get_basename() + (".132" if site == TWO else ".133"), "255.255.255.0", "203.0.113.1"))
	does(h, SetRouterLanCommand.new(box, "192.168.10.1", "255.255.255.0"))
	does(h, SetDhcpCommand.new(box, true, "192.168.10.110", "192.168.10.200"))
	if h._sim.peer_of(box + "/lan2") == "":
		does(h, DisconnectCableCommand.new(cable_in(h, air)))
		does(h, cable_command(air, box + "/lan2"))
	does(h, SetRouterNetCommand.new(box, 0, {"name": "Visitors", "ip": "192.168.30.1", "mask": "255.255.255.0", "port": "lan2", "tag": 0, "dhcp": {"on": true, "first": "192.168.30.100", "last": "192.168.30.200"}}))
	does(h, SetReachCommand.new(box, h._sim.dev(box).nets[-1].id, 1, false))
	does(h, AddRuleCommand.new(box, {"action": "allow", "from": "192.0.2.171", "outside": 1, "proto": "tcp", "port": 5200, "to_ip": "192.168.10.60" if site == TWO else "192.168.10.50"}))
	does(h, UseStandardCommand.new(site, Standard.BACK))


## A home as nobody has been in it, with the last paper being this one.
func afresh(h: GameHost, site: String, kept: Dictionary, lines: Dictionary) -> void:
	StandardRun._put_back(h._sim, site, kept)
	h._sim._site_found = {}
	h._sim.firm.standard.places[site] = Standard.blank()
	h._sim.firm.standard.papers = [lines]


## Every paper there is, at both homes. What is told fits what is wrong. No visit is longer than they lend their office, somebody can always go
## there again for what was left, and in the end the home stands as if there had been no hurry.
func test_every_paper_comes_to_an_end() -> void:
	var h: GameHost = begun()
	var kept: Dictionary = {}
	var hours: Dictionary = Standard.file()["hours"]
	var tally: Dictionary = {"most": 0, "papers": 0}
	var fits: Dictionary = {TWO: {}, THREE: {}}  # the number of a paper that is right -> the half hours it took
	for site: String in [TWO, THREE]:
		kept[site] = StandardRun._keep(h._sim, site)
	for number: int in 729:
		var lines: Dictionary = paper_number(number)
		for site: String in [TWO, THREE]:
			var its_day: int = hours["day"]
			afresh(h, site, kept[site], lines)
			hours["day"] = 99
			StandardRun.visit(h._sim, site)
			hours["day"] = its_day
			var unhurried: String = Standard.how_set(h._sim, site)
			afresh(h, site, kept[site], lines)
			var visits: int = 0
			while visits < 5:
				var before: int = int(h._sim.firm.standard.places[site]["halves"])
				if not bool(UseStandardCommand.new(site, Standard.who()).validate(h._sim)["ok"]):
					break
				StandardRun.visit(h._sim, site)
				visits += 1
				var its: Dictionary = h._sim.firm.standard.places[site]
				if int(its["halves"]) - before > Standard.day():
					check(false, "a visit with %s to %s was longer than they lend their office" % [lines, site])
				var open: Array = faults(h, site).filter(func(id: String) -> bool: return not (its["left"] as Array).has(id))
				if told(h, site).has("time") == (its["left"] as Array).is_empty() or told(h, site).filter(func(id: String) -> bool: return id.begins_with("saw_")).size() != open.size():
					check(false, "not told as it is: %s at %s, %s" % [lines, site, told(h, site)])
				if (its["left"] as Array).any(func(line: String) -> bool: return str(lines[line]) == Standard.LEAVE):
					check(false, "a line that is crossed out is still to be done: %s at %s" % [lines, site])
				if visits > 1 and int(its["halves"]) - before >= Standard.takes(lines, Standard.LINES):
					check(false, "the second visit did everything once more: %s at %s" % [lines, site])
			tally["most"] = maxi(int(tally["most"]), visits)
			tally["papers"] += 1
			if Standard.works(h._sim, site):
				fits[site][number] = int(h._sim.firm.standard.places[site]["halves"])
			elif Standard.how_set(h._sim, site) != unhurried or not (h._sim.firm.standard.places[site]["left"] as Array).is_empty():
				check(false, "%s at %s does not end the way the paper says" % [lines, site])
	equal(int(tally["papers"]), 1458, "every paper, at both homes")
	equal(int(tally["most"]), 2, "two visits are enough for any paper")
	var both: Array = (fits[TWO] as Dictionary).keys().filter(func(number: int) -> bool: return (fits[THREE] as Dictionary).has(number))
	equal(both.map(func(number: int) -> int: return int(fits[TWO][number]) + int(fits[THREE][number])).min(), 12, "one paper for both: three hours at each")
	equal((fits[TWO] as Dictionary).values().min(), 4, "a paper of its own for the second home: two hours")
	equal((fits[THREE] as Dictionary).values().min(), 5, "and for the third: two and a half")
	for number: int in both:
		if int(fits[TWO][number]) == 6 and int(fits[THREE][number]) == 6:
			check(paper_number(number).merged({"lift": "leave"}, true) == BEST, "the right four are looked up, and nothing else: %s" % [paper_number(number)])


## To look up everything is no longer the easy way out. It is two visits, and as long as doing it by hand.
func test_looking_up_everything_takes_two_visits() -> void:
	var h: GameHost = begun()
	write(h, all_of("look"))
	equal(Standard.takes(all_of("look"), Standard.LINES), 8, "four hours, and they want their office back after three")
	send(h, THREE)
	equal(home(h, THREE)["left"], ["alarm", "lift"], "she got as far as the fourth line")
	equal(home(h, THREE)["refused"], [], "and nothing was refused")
	equal(str(home(h, THREE)["hours"]), "3 hours", "after three hours she went home")
	equal(faults(h, THREE), ["alarm"], "what was not done does not work")
	check(not told(h, THREE).has("saw_alarm_none") and told(h, THREE).has("tried_so_far"), "and she does not wonder why")
	equal(h._sim.firm.standard.due(THREE), ["alarm", "lift"], "the rest is still to be done")
	var again: GameHost = host()
	check(again.load_save(JSON.parse_string(JSON.stringify(h.to_save()))), "saved and loaded in the middle")
	equal(how(again), how(h), "with everything as it was")
	for one: GameHost in [h, again]:
		send(one, THREE)
		equal(faults(one, THREE), [], "and the same paper again does the rest")
		equal(str(home(one, THREE)["hours"]), "5 hours", "as long as by hand")
		no(one, UseStandardCommand.new(THREE, Standard.who()), "WORKS")


func test_a_new_paper_while_something_is_left() -> void:
	var h: GameHost = begun()
	write(h, all_of("look"))
	send(h, TWO)
	equal(faults(h, TWO), ["alarm", "apart"], "the manager wanted it open, and the rest was not done")
	write(h, all_of("look").merged({"apart": "same", "lift": "leave"}, true))
	equal(h._sim.firm.standard.due(TWO), ["apart", "alarm", "lift"], "what is new, and what was left")
	send(h, TWO)
	equal(faults(h, TWO), [], "both are done")
	equal(home(h, TWO)["left"], [], "and nothing is left")
	no(h, UseStandardCommand.new(TWO, Standard.who()), "WORKS")


## What is crossed out is never still to be done. What an earlier paper opened is shut also when the time runs out.
func test_a_crossed_out_line_is_never_left() -> void:
	var five: Dictionary = all_of("look").merged({"lift": "leave"}, true)
	var h: GameHost = begun()
	write(h, five)
	send(h, THREE)
	equal(home(h, THREE)["left"], ["alarm"], "only what stands on the paper is still to be done")
	h = begun()
	write(h, all_of("same"))
	send(h, THREE)
	equal(Standard.rules_for(h._sim, THREE, "lift").size(), 1, "the first paper lets the lift firm in")
	write(h, five)
	send(h, THREE)
	check(told(h, THREE).has("time"), "the second one takes too long")
	equal(home(h, THREE)["left"], ["alarm"], "and the same line is left")
	equal(Standard.rules_for(h._sim, THREE, "lift").size(), 0, "but the lift firm is shut out")
	check(told(h, THREE).has("gone"), "which is told")
	equal(h._sim.firm.standard.due(THREE), ["alarm"], "and nobody goes there for that again")


func test_what_a_line_and_a_paper_cost() -> void:
	equal([Standard.price("same"), Standard.price("look"), Standard.price("leave")], [0, 1, 0], "only what is looked up takes time")
	equal(Standard.takes(all_of("same"), Standard.LINES), 2, "an hour, there and back")
	equal(Standard.takes(BEST, Standard.LINES), Standard.day(), "the right one just fits")
	var its: Dictionary = Standard.blank()
	equal(Standard.due_with(its, {"alarm": "look"}).size(), 6, "a paper that is not finished can be counted as well")
	equal(Standard.takes({"alarm": "look"}, Standard.LINES), 3, "with what has been decided")


func test_a_line_that_is_refused_changes_nothing() -> void:
	var h: GameHost = begun()
	write(h, paper({"visitors": "same", "outside": "leave", "inside": "leave", "alarm": "leave"}))
	var before: String = Standard.how_set(h._sim, THREE)
	send(h, THREE)
	equal(Standard.how_set(h._sim, THREE), before, "the third home is as it was")
	equal(home(h, THREE)["refused"], ["visitors"], "one line did not go in")
	# Half of a line goes in and the rest does not: the half is taken out again.
	h = begun()
	does(h, UseStandardCommand.new(TWO, Standard.SELF))
	does(h, SetRouterNetCommand.new("hb_box", 0, {"name": "Guests", "ip": "192.168.30.1", "mask": "255.255.255.0", "port": "lan2", "tag": 0, "dhcp": {"on": false}}))
	does(h, UseStandardCommand.new(TWO, Standard.BACK))
	write(h, paper({"visitors": "same", "apart": "leave"}))
	send(h, TWO)
	equal(home(h, TWO)["refused"], ["visitors"], "the router has those numbers already")
	check(not h._sim.has_vlan("hb_switch", 30), "so the switch is as it was")
	equal(h._sim.port_at("hb_switch/6").vlan, 1, "and so is the hole")


func test_the_second_paper_does_what_is_new_on_it() -> void:
	var h: GameHost = begun()
	write(h, paper({"visitors": "same", "lift": "same"}))
	send(h, THREE)
	equal(faults(h, THREE), ["apart", "nobody"], "two things are wrong at the third home")
	no(h, UseStandardCommand.new(THREE, Standard.who()), "SAME_PAPER")
	no(h, ChangeStandardCommand.new(paper({"visitors": "same", "lift": "same"})), "SAME_PAPER")
	write(h, BEST)
	equal(int(how(h)["version"]), 2, "the second paper")
	equal(int(home(h, THREE)["version"]), 1, "which they do not have there yet")
	send(h, THREE)
	equal(faults(h, THREE), [], "and with it everything works")
	equal(int(home(h, THREE)["version"]), 2, "now they have it")
	check(told(h, THREE).has("gone"), "the lift firm's opening was taken away again")
	equal(str(home(h, THREE)["hours"]), "4 hours", "two and a half, and one and a half")
	no(h, UseStandardCommand.new(THREE, Standard.who()), "WORKS")
	send(h, TWO)
	check(bool(how(h)["over"]), "the second home gets the second paper at once")


## From any paper to any other, the end is as if the last one had been the only one.
func test_the_last_paper_counts() -> void:
	var visit: Callable = func(h: GameHost, site: String) -> void:
		StandardRun.visit(h._sim, site)
		if not (h._sim.firm.standard.places[site]["left"] as Array).is_empty():
			StandardRun.visit(h._sim, site)
	var some: Array = [all_of("same"), all_of("look"), all_of("leave"), paper({"visitors": "same"}), paper({"apart": "leave"}), BEST]
	for site: String in [TWO, THREE]:
		for first: Dictionary in some:
			for second: Dictionary in some:
				if first == second or str(second["outside"]) == "leave" or str(second["inside"]) == "leave":
					continue  # what the router got from the first paper is not wiped
				var h: GameHost = begun()
				h._sim.firm.standard.write(first)
				visit.call(h, site)
				h._sim.firm.standard.write(second)
				visit.call(h, site)
				if not (home(h, site)["refused"] as Array).is_empty():
					continue  # and what a refused line did the last time stays, since it changes nothing
				var alone: GameHost = begun()
				alone._sim.firm.standard.write(second)
				visit.call(alone, site)
				equal(faults(h, site), faults(alone, site), "%s and then %s at %s" % [first, second, site])


func test_a_paper_nobody_has_taken_anywhere_is_written_over() -> void:
	var h: GameHost = begun()
	no(h, ChangeStandardCommand.new(BEST), "NOT_WRITTEN")
	write(h, all_of("same"))
	no(h, MakeStandardCommand.new(BEST), "WRITTEN")
	equal(int(how(h)["next"]), 1, "it can still be the first")
	write(h, BEST)
	equal(int(how(h)["version"]), 1, "still the first paper")
	send(h, TWO)
	equal(int(how(h)["next"]), 2, "the next change makes a second one")


func test_by_hand_works_as_well() -> void:
	var h: GameHost = begun()
	no(h, SetInternetCommand.new("hc_box", "auto"), "NOT_THERE")
	no(h, SetInternetCommand.new("ha_box", "auto"), "NOT_THERE")
	does(h, UseStandardCommand.new(THREE, Standard.SELF))
	no(h, UseStandardCommand.new(TWO, Standard.SELF), "AWAY")
	no(h, SetInternetCommand.new("hb_box", "auto"), "NOT_THERE")
	check((h.get_state()["devices"] as Dictionary).has("hc_box"), "the things there can be set now")
	check(not (h.get_state()["devices"] as Dictionary).has("hb_box"), "and only those")
	does(h, UseStandardCommand.new(THREE, Standard.BACK))
	equal(str(home(h, THREE)["hours"]), "", "to look and go home again takes nothing")
	does(h, UseStandardCommand.new(THREE, Standard.SELF))
	# In other numbers than the paper's, and with the address the line gives by itself.
	does(h, SetInternetCommand.new("hc_box", "auto"))
	does(h, SetRouterLanCommand.new("hc_box", "192.168.10.254", "255.255.255.0"))
	does(h, SetDhcpCommand.new("hc_box", true, "192.168.10.1", "192.168.10.40"))
	does(h, DisconnectCableCommand.new(cable_in(h, "hc_air/lan1")))
	does(h, cable_command("hc_air/lan3", "hc_box/lan4"))
	does(h, SetRouterNetCommand.new("hc_box", 0, {"name": "", "ip": "10.0.0.1", "mask": "255.255.255.0", "port": "lan4", "tag": 0, "dhcp": {"on": true, "first": "10.0.0.10", "last": "10.0.0.90"}}))
	does(h, SetReachCommand.new("hc_box", 2, 1, false))
	does(h, AddRuleCommand.new("hc_box", {"action": "allow", "from": "192.0.2.171", "outside": 1, "proto": "tcp", "port": 5200, "to_ip": "192.168.10.50"}))
	# The printer and the others have .1 as their way out. Nothing there needs one but the alarm box.
	equal(faults(h, THREE), ["alarm"], "the answer from the alarm box goes to .1, and nobody is there")
	does(h, SetDhcpCommand.new("hc_box", true, "192.168.10.2", "192.168.10.40"))
	does(h, SetRouterLanCommand.new("hc_box", "192.168.10.1", "255.255.255.0"))
	equal(faults(h, THREE), [], "any way that works counts")
	does(h, UseStandardCommand.new(THREE, Standard.BACK))
	equal(str(home(h, THREE)["hours"]), "5 hours", "by hand")
	check(bool(home(h, THREE)["hand"]), "and the list says so")
	no(h, SetInternetCommand.new("hc_box", "auto"), "NOT_THERE")


func cable_command(a: String, b: String) -> NetCommand:
	return ConnectCableCommand.new(a, b)


func test_mending_after_somebody_takes_less() -> void:
	var h: GameHost = begun()
	write(h, paper({"inside": "same"}))
	send(h, THREE)
	does(h, UseStandardCommand.new(THREE, Standard.SELF))
	does(h, SetDhcpCommand.new("hc_box", true, "192.168.10.110", "192.168.10.200"))
	does(h, UseStandardCommand.new(THREE, Standard.BACK))
	equal(faults(h, THREE), [], "one page on the router")
	equal(str(home(h, THREE)["hours"]), "4½ hours", "two and a half, and two")


func test_what_is_shown() -> void:
	var h: GameHost = begun()
	var before: Dictionary = home(h, TWO)
	check(not bool(before["been"]) and (before["checks"] as Array).is_empty(), "nobody has tried anything there")
	for thing: Dictionary in before["drawing"]["things"]:
		check(not bool(thing["address"]["known"]), "no number is known before that: " + str(thing["id"]))
		check(str(before["says"][thing["id"]]) != "", "but something can be asked about " + str(thing["id"]))
	write(h, paper({"alarm": "same"}))
	send(h, TWO)
	var after: Dictionary = home(h, TWO)
	var failed: Dictionary = (after["checks"] as Array).filter(func(one: Dictionary) -> bool: return not bool(one["ok"]))[0]
	check(str(failed["result"]["plain"]) != "" and not (failed["result"]["forward"] as Array).is_empty(), "the way it went can be looked at")
	equal(str(failed["result"]["forward"][-1]["device"]), "hb_print", "and it ends at the printer")


func test_saved_and_loaded() -> void:
	var h: GameHost = begun()
	write(h, all_of("same"))
	send(h, THREE)
	does(h, UseStandardCommand.new(TWO, Standard.SELF))
	does(h, SetInternetCommand.new("hb_box", "auto"))
	var saved: Dictionary = JSON.parse_string(JSON.stringify(h.to_save()))
	check(SaveFile.is_sound(saved), "a save file takes it")
	var again: GameHost = host()
	check(again.load_save(saved), "it loads")
	equal(how(again), how(h), "with everything as it was")
	does(again, UseStandardCommand.new(TWO, Standard.BACK))
	equal(str(home(again, TWO)["hours"]), "5 hours", "also what was done before it was saved")


func test_a_save_with_nonsense_is_refused() -> void:
	var h: GameHost = begun()
	write(h, BEST)
	send(h, TWO)
	var good: Dictionary = JSON.parse_string(JSON.stringify(h.to_save()))
	check(host().load_save(good.duplicate(true)), "the good one loads")
	var older: Dictionary = good.duplicate(true)
	for site: String in older["firm"]["standard"]["places"]:
		older["firm"]["standard"]["places"][site].erase("left")
	var from_before: GameHost = host()
	check(from_before.load_save(older), "one from before a visit had an end loads as well")
	equal(home(from_before, TWO)["left"], [], "with nothing left over")
	var wrong: Array[Callable] = [
		func(its: Dictionary) -> void: its["papers"][0]["alarm"] = "sometimes",
		func(its: Dictionary) -> void: its["papers"][0].erase("lift"),
		func(its: Dictionary) -> void: its["papers"][0]["door"] = "same",
		func(its: Dictionary) -> void: its["papers"] = [],
		func(its: Dictionary) -> void: its["places"].erase(THREE),
		func(its: Dictionary) -> void: its["places"]["clinic"] = Standard.blank(),
		func(its: Dictionary) -> void: its["places"][TWO]["version"] = 2,
		func(its: Dictionary) -> void: its["places"][TWO]["halves"] = -4,
		func(its: Dictionary) -> void: its["places"][TWO]["refused"] = ["roof"],
		func(its: Dictionary) -> void: its["places"][TWO]["left"] = ["roof"],
		func(its: Dictionary) -> void: its["places"][TWO]["left"] = "alarm",
		func(its: Dictionary) -> void: its["places"][THREE]["left"] = ["alarm"],
		func(its: Dictionary) -> void: its["places"][TWO]["tells"] = [{"id": "nonsense", "values": {}}],
		func(its: Dictionary) -> void: its["places"][TWO]["tells"] = ["free text"],
		func(its: Dictionary) -> void: its["at"] = ONE,
		func(its: Dictionary) -> void: its["at"] = "garage",
		func(its: Dictionary) -> void: its["trial"] = "yes",
	]
	for i: int in wrong.size():
		var bad: Dictionary = good.duplicate(true)
		wrong[i].call(bad["firm"]["standard"])
		check(not host().load_save(bad), "nonsense %d is refused" % i)
	var gone: Dictionary = good.duplicate(true)
	gone["firm"].erase("standard")
	check(not host().load_save(gone), "homes without a paper belong to nobody")


## What is sent is only which lines, which place and who. Everything else is worked out by the host.
func test_a_sender_who_lies() -> void:
	var h: GameHost = begun()
	for lines: Variant in [{}, {"outside": "same"}, all_of("always"), all_of("same").merged({"roof": "same"}), all_of("same").merged({"lift": 1}, true), "same", null, [1, 2, 3, 4, 5, 6]]:
		var reply: Dictionary = h.submit(NetCommand.from_dict({"type": "make_standard", "lines": lines, "version": 7}))
		check(not bool(reply["ok"]) and str(reply["code"]) in ["BAD_PAPER", "UNKNOWN_COMMAND"], "refused: %s" % [lines])
	equal(h._sim.firm.standard.papers, [], "nothing was written")
	write(h, all_of("same"))
	no(h, NetCommand.from_dict({"type": "change_standard", "lines": all_of("never")}), "BAD_PAPER")
	for place: Variant in [ONE, "garage", "clinic", "", null, 4, {"id": TWO}]:
		no(h, NetCommand.from_dict({"type": "use_standard", "place": place, "by": Standard.who()}), "UNKNOWN_PLACE")
	for by: Variant in ["", "zeb", "player", null, 1]:
		no(h, NetCommand.from_dict({"type": "use_standard", "place": TWO, "by": by}), "UNKNOWN_PERSON")
	no(h, NetCommand.from_dict({"type": "use_standard", "place": TWO, "by": "back"}), "NOT_AWAY")
	does(h, NetCommand.from_dict({"type": "use_standard", "place": TWO, "by": Standard.who(), "works": true, "halves": 0, "version": 9, "left": ["alarm"], "day": 99}))
	check(not Standard.works(h._sim, TWO), "it does not work because somebody says so")
	equal(int(home(h, TWO)["version"]), 1, "and the paper is the one that was written")
	equal(int(h._sim.firm.standard.places[TWO]["halves"]), 2, "and the hours are what it took")
	no(h, NetCommand.from_dict({"type": "use_standard", "place": TWO, "by": Standard.who(), "left": ["alarm"]}), "SAME_PAPER")


## Anybody, or only the one it was opened for: she says no more than what is true.
func test_who_gets_in_is_told_as_it_is() -> void:
	for one: Array in [["any", "saw_nobody_other", "A stranger on the internet"], ["192.0.2.171", "saw_nobody_alarm", "The alarm centre"], ["192.0.2.172", "saw_nobody", "The lift firm"]]:
		var h: GameHost = begun()
		write(h, BEST)
		send(h, TWO)
		h._sim.firm.standard.at = TWO  # nobody goes to a home that works, so the player is still there
		does(h, AddRuleCommand.new("hb_box", {"action": "allow", "from": one[0], "outside": 1, "proto": "tcp", "port": 8080, "to_ip": "192.168.10.30"}))
		equal(faults(h, TWO), ["nobody"], "only that is wrong")
		var check_of: Dictionary = Standard.checks(h._sim, TWO).filter(func(its: Dictionary) -> bool: return str(its["id"]) == "nobody")[0]
		equal(Standard.saw(h._sim, TWO, check_of, false), {"id": one[1], "values": {"thing": "medicine computer"}}, "from " + str(one[0]))
		equal(first_read(check_of["result"]), str(one[2]) + " gets in to the medicine computer, and shouldn't.", "and the trace begins with it")


## What stands first on the trace, and that the way is still under it.
func first_read(result: Dictionary) -> String:
	var trace := TraceSheet.new()
	trace.show_result(result, false)
	var text: String = (trace.get("_plain") as Label).text
	check((trace.get("_hops") as Control).get_child_count() >= 4 and not (trace.get("_explanation") as Control).visible and not (trace.get("_check_heading") as Control).visible, "the way they took is still there, and no advice about it")
	trace.free()
	return text


## Somebody who got in where they shouldn't has a way that worked from end to end. Nobody is told that as good news.
func test_a_way_that_should_be_shut_is_no_good_news() -> void:
	var h: GameHost = begun()
	write(h, paper({"visitors": "same", "lift": "same"}))
	send(h, THREE)
	var results: Dictionary = {}
	for one: Dictionary in home(h, THREE)["checks"]:
		results[str(one["id"])] = one["result"]
	equal([str(results["apart"]["code"]), str(results["nobody"]["code"])], ["OK", "OK"], "both ways worked")
	var got: String = first_read(results["apart"])
	check(got.begins_with("A visitor's phone gets in to the ") and got.ends_with(", and shouldn't."), "who got in where: " + got)
	equal(first_read(results["nobody"]), "The lift firm gets in to the medicine computer, and shouldn't.", "and the other one")
	# Nothing is shut at a home nobody has been to. The numbers differ, so this try stops, and what is open is said all the same.
	h = begun()
	does(h, UseStandardCommand.new(THREE, Standard.SELF))
	for step: Array in [[null, "is on the same cables as the medicine computer"], [SetRouterLanCommand.new("hc_box", "192.168.10.254", "255.255.255.0"), "gets in to the medicine computer, and shouldn't."]]:
		if step[0] != null:
			does(h, step[0])
			does(h, SetDhcpCommand.new("hc_box", true, "192.168.10.110", "192.168.10.200"))
		var open: Dictionary = (home(h, THREE)["checks"] as Array).filter(func(its: Dictionary) -> bool: return str(its["id"]) == "apart")[0]
		check(first_read(open["result"]).contains(str(step[1])), first_read(open["result"]))
	does(h, DisconnectCableCommand.new(cable_in(h, "hc_air/lan1")))
	does(h, cable_command("hc_air/lan1", "hc_box/lan2"))
	does(h, SetRouterNetCommand.new("hc_box", 0, {"name": "Visitors", "ip": "192.168.30.1", "mask": "255.255.255.0", "port": "lan2", "tag": 0, "dhcp": {"on": true, "first": "192.168.30.100", "last": "192.168.30.200"}}))
	var half: Dictionary = (home(h, THREE)["checks"] as Array).filter(func(its: Dictionary) -> bool: return str(its["id"]) == "apart")[0]
	equal([str(half["result"]["code"]) != "OK", first_read(half["result"])], [true, "What a visitor's phone sends reaches the medicine computer, and shouldn't. Only the answer is lost."], "the answers go to .1, and nobody is there")
	# What works and should work is still told as it was.
	h = begun()
	write(h, BEST)
	send(h, THREE)
	check(first_read(SiteCheck.trace(h._sim, THREE, "medicine")).begins_with("It worked"), "what should work, works")


## At a home the others can be read, and only that one can be changed.
func test_the_papers_are_along_at_a_home() -> void:
	var h: GameHost = begun()
	write(h, BEST)
	send(h, TWO)
	does(h, UseStandardCommand.new(THREE, Standard.SELF))
	no(h, ChangeStandardCommand.new(all_of("look")), "AWAY")
	var sheet := StandardSheet.new()
	sheet.show_how(how(h))
	equal(sheet.shown, THREE, "it begins where the player is")
	check((sheet.tabs[THREE] as Button).text.contains("you are here") and not (sheet.tabs[TWO] as Button).text.contains("here"), "and the tab says so in words")
	for id: String in ["paper", ONE, TWO]:
		sheet.turn_to(id)
		equal(sheet.shown, id, "it opens")
		sheet.show_how(how(h))
		equal(sheet.shown, id, "and stays when something is told again")
		equal(sheet.buttons.keys().filter(func(key: String) -> bool: return not key.begins_with("why:") and key != "again"), [], "there is nothing to change on " + id)
	check(sheet.paper.locked, "the paper is only read")
	var pulls: Array = []
	sheet.pulled.connect(func(from: String, _to: String) -> void: pulls.append(from))
	sheet.thing_opened.connect(func(id: String) -> void: pulls.append(id))
	sheet.drawing.pulled.emit("hb_switch/6", "hb_box/lan2")
	check(sheet.strip.shown_text().contains("while you are there"), "why no cable moves there: " + sheet.strip.shown_text())
	sheet.drawing.clicked.emit("hb_box")
	equal(pulls, [], "and neither does a click open anything")
	check(sheet.strip.shown_text().contains("Tallnet R8"), "but it is told what it is")
	sheet.show_how(how(h), true)
	equal(sheet.shown, THREE, "whoever takes the papers out again begins where they are")
	# A cable in a port says where it goes, and how it is moved stands there the whole time.
	sheet.drawing.clicked.emit("hc_switch/6")
	check(sheet.strip.shown_text().contains("the visitors' box") and sheet.strip.foot_text().contains("Drag from one port"), sheet.strip.shown_text())
	for spot: String in ["hc_air/lan1", "hc_alarm", "hc_switch"]:
		sheet.drawing.clicked.emit(spot)
		check(sheet.strip.foot_text().contains("Drag from one port"), "it still says how a cable is moved, over " + spot)
	sheet.show_result({"ok": false, "text": "No."})
	check(sheet.strip.shown_text() == "No." and sheet.strip.foot_text().contains("Drag from one port"), "also under what could not be done")
	equal(pulls, [], "nothing was opened by that")
	sheet.drawing.clicked.emit("hc_box/lan2")
	equal(pulls, ["hc_box"], "an empty port is the router")
	does(h, UseStandardCommand.new(THREE, Standard.BACK))
	sheet.show_how(how(h))
	check(not sheet.paper.locked and sheet.buttons.has("go") and not (sheet.tabs[THREE] as Button).text.contains("here"), "home again, everything can be chosen")
	sheet.free()
