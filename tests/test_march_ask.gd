extends "res://tests/case_march.gd"
## What Zeb asks about is right for every paper that can be written: 3 to the power of 6 of them, in every home the paper can go to.


func _all_papers(part: int, parts: int) -> Array:
	var out: Array = []
	for number: int in 729:
		if number % parts != part:
			continue
		var paper: Dictionary = {}
		var rest: int = number
		for line: String in Standard.LINES:
			paper[line] = Standard.CHOICES[rest % 3]
			@warning_ignore("integer_division")
			rest /= 3
		out.append(paper)
	return out


func _numbers_there(sim: NetworkSim, site: String) -> Array:
	return (sim.site_info(site)["devices"] as Array).map(func(info: Dictionary) -> String: return Ip.to_text(Standard.address(sim, str(info["id"]))))


func test_every_question_is_true() -> void:
	var h: GameHost = before("malin", 2, BEST, true)
	var sim: NetworkSim = h._sim
	var kinds: Dictionary = {}
	var cached: Dictionary = {}
	for paper: Dictionary in _all_papers(0, 1):
		for site: String in [TWO, THREE]:
			var asked: Dictionary = MarchPaper.question(sim, site, paper)
			var line: String = asked["line"]
			kinds["%s/%s" % [asked["kind"], line]] = true
			var label: String = "%s at %s" % [JSON.stringify(paper), site]
			if str(asked["kind"]) == MarchPaper.WHY:
				# At Lindvreten the switch has no settings. Line 3 is about a switch, and the visitors' cable goes in the router.
				var in_router: bool = sim.device_of(sim.peer_of(Standard.thing(sim, site, "air") + "/lan1")) == Standard.thing(sim, site, "box")
				var plain: bool = not in_router and not sim.dev(Standard.thing(sim, site, "switch")).managed
				if line == "visitors" and str(asked["says"]) != ("why_moved" if in_router else "why_plain" if plain else "why"):
					check(false, "%s: whether the cable is where the line says" % label)
				for other: String in Standard.LINES:
					if not MarchPaper.holds(sim, site, other, str(paper[other])):
						check(false, "%s: %s does not hold, and he asks about something else" % [label, other])
			else:
				if MarchPaper.holds(sim, site, line, str(paper[line])):
					check(false, "%s: line %s is right there" % [label, line])
			var before_it: Array = Array(Standard.LINES).slice(0, Standard.LINES.find(line)).filter(func(other: String) -> bool: return str(paper[other]) == "same" and not MarchPaper.holds(sim, site, other, "same"))
			if not before_it.is_empty():
				check(false, "%s: %s comes first" % [label, before_it])
			var key: String = line + str(MarchPaper.SUGGESTS[line])
			if not cached.has(key):
				cached[key] = MarchPaper.holds_everywhere(sim, line, str(MarchPaper.SUGGESTS[line]))
			if str(asked["kind"]) != MarchPaper.WHY and not cached[key]:
				check(false, "%s: what he suggests for %s does not hold everywhere" % [label, line])
			for voice: String in ["zeb", "ours"]:
				var text: String = str(March.words(voice)["asks"][asked["says"]]).format(asked["values"])
				if text.contains("{") or text.contains("  "):
					check(false, "%s: %s" % [label, text])
			# What he says is there is there.
			var there: String = str((asked["values"] as Dictionary).get("there", ""))
			if there.contains("192.168.") and not _numbers_there(sim, site).has(there):
				check(false, "%s: nothing there has %s" % [label, there])
	var right: Dictionary = {"outside": "look", "inside": "look", "visitors": "look", "apart": "same", "alarm": "look", "lift": "look"}
	equal(str(MarchPaper.question(sim, THREE, right)["says"]), "why_plain", "the old switch at Lindvreten, before anybody has been there")
	does(h, UseStandardCommand.new(THREE, Standard.SELF))
	pull(h, "hc_air/lan1")
	does(h, ConnectCableCommand.new("hc_air/lan1", "hc_box/lan2"))
	var moved: Dictionary = MarchPaper.question(sim, THREE, right)
	equal([moved["says"], moved["values"].get("port", "")], ["why_moved", "LAN 2"], "and when the cable is in the router")
	check(kinds.size() >= 8, "there are many questions: %s" % [kinds.keys()])


## Whether a line holds is what comes of it when it is done there: tried for real, every line and every choice in both homes.
func test_what_holds_is_what_works() -> void:
	for site: String in [TWO, THREE]:
		for line: String in Standard.LINES:
			for how: String in Standard.CHOICES:
				var h: GameHost = before("malin", 1, BEST, true)
				h._sim.firm.standard.write(BEST.merged({line: how}, true))
				StandardRun.visit(h._sim, site)
				if not (h._sim.firm.standard.places[site]["left"] as Array).is_empty():
					StandardRun.visit(h._sim, site)      # there was no time for the last lines
				if line == "lift" and how == "same" and not h._sim.has_device(Standard.thing(h._sim, site, "lift")):
					check(not MarchPaper.holds(h._sim, site, line, how), "a way in for a lift that isn't there is wrong, whatever else works at %s" % site)
					continue
				var works: bool = Standard.works(h._sim, site)
				equal(MarchPaper.holds(h._sim, site, line, how), works, "%s %s at %s" % [line, how, site])


func test_whatever_the_answer_the_place_works() -> void:
	for lines: Dictionary in [BEST, BEST.merged({"outside": "same"}, true), BEST.merged({"inside": "same", "alarm": "leave"}, true), {"outside": "leave", "inside": "leave", "visitors": "leave", "apart": "leave", "alarm": "leave", "lift": "leave"},
			{"outside": "same", "inside": "same", "visitors": "same", "apart": "same", "alarm": "same", "lift": "same"}]:
		for answer: String in ["his", "keep", "same", "look", "leave"]:
			var h: GameHost = begun("nobody", 2, lines)
			does(h, SendPaperCommand.new(""))
			var line: String = march(h)["zeb"]["line"]
			var reply: Dictionary = does(h, JudgeLineCommand.new(line, answer, ""))
			check(Standard.works(h._sim, THREE), "%s with %s: it works there" % [JSON.stringify(lines), answer])
			equal(reply["right"], MarchPaper.is_right(h._sim, march(h)["zeb"], MarchPaper.now(h._sim.firm, line)), "and he knows whether the line is right")
			check(str(reply["text"]) != "" and not str(reply["text"]).contains("{"), "he says what he did")
