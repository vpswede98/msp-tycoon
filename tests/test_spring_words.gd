extends "res://tests/case_spring.gd"
## Every line of January, as it is read or said at every point of it: nothing left to fill in, every number the one in the data, no line twice, and nobody
## says "ring" about a phone. SPRING_LINES=<file> writes all of them there, each with who says it and when, for whoever reads them.

## The files that hold nothing but this.
const FILES: PackedStringArray = ["spring_words", "spring_talk", "envelope"]
## These are said by the same person in two places where only one of the two is ever heard.
const MAY_RETURN: PackedStringArray = ["evening", "evening_won", "won", "won_same", "won_seen"]

var _lines: Array[PackedStringArray] = []


func _clean(text: String, label: String) -> void:
	check(text.strip_edges() != "", label + ": says nothing")
	check(not text.contains("{") and not text.contains("}"), "%s: something is not filled in: %s" % [label, text])
	check(not text.contains("!") and not text.contains("  ") and text == text.strip_edges(), "%s: is not clean: %s" % [label, text])
	check(not text.contains(" 0 kr") and not text.contains("-1 "), "%s: a number that is none: %s" % [label, text])
	_note(label, text)


## Each line once, where it is said first.
func _note(label: String, text: String) -> void:
	if not _lines.any(func(line: PackedStringArray) -> bool: return line[1] == text):
		_lines.append(PackedStringArray([label, text]))


func _isp() -> Dictionary:
	return OutWork.read_file("res://data/isp.json")


func _step(h: GameHost, label: String) -> String:
	var state: Dictionary = h.get_state()
	var step: String = Guide.step(state)
	if not GuideSpring.owns(step):
		return ""
	for key: String in ["say", "ask", "task", "where"]:
		_clean(SiteLines.step(state, _isp(), step, key), "Jocke's step %s, %s, %s" % [step, key, label])
	for asked: int in 3:
		_clean(SiteLines.hint(state, _isp(), step, asked), "Jocke's step %s, when asked again, %s" % [step, label])
	check(SiteLines.note(state, _isp(), step).is_empty(), step + ": there is nothing to type in, so no note")
	check(str(GuideSites.targets(state, step)["kind"]) != "none", step + ": says where")
	return step


## Everybody who is there answers, and everything there is to say to them has an answer.
func _talk(h: GameHost, label: String) -> void:
	var state: Dictionary = h.get_state()
	for who: String in SiteTalk.present(state):
		if not SpringTalk.owns(state, who):
			continue
		var topic: String = SiteTalk.topic(state, who)
		check(topic != "", "%s %s: says something when clicked" % [label, who])
		for line: String in PlaceTalk.lines(state, who, topic):
			_clean(line, "%s, %s (%s)" % [who, label, topic])
		for id: String in SiteTalk.says(state, who):
			_clean(SpringTalk.you(state, who, id), "the player to %s, %s" % [who, label])
			for line: String in PlaceTalk.lines(state, who, "say/" + id):
				_clean(line, "%s answers that, %s" % [who, label])


func _calendar(h: GameHost, label: String) -> void:
	for one: Dictionary in SpringDays.waiting(h._sim.firm):
		_clean(str(one["text"]), "calendar, " + label)


func test_every_step_comes_and_says_something() -> void:
	var steps: Dictionary = {}
	for who: String in ["malin", "nobody"]:
		for point: String in POINTS:
			var h: GameHost = on(point, who)
			for place: String in ["garage", "office"] if not point in ["morning", "looking"] else [""]:
				if place != "":
					go(h, place)
				steps[_step(h, "%s, %s" % [point, place])] = true
			_calendar(h, point)
	var letters: GameHost = on("letters")
	go(letters, "office")
	does(letters, ReadLetterCommand.new("homes"))
	does(letters, ReadLetterCommand.new("shop"))
	steps[_step(letters, "both read")] = true
	calls_up(letters, "homes")
	calls_up(letters, "homes", "no")
	_step(letters, "one answered")
	calls_up(letters, "shop")
	calls_up(letters, "shop", "wait")
	steps[_step(letters, "both answered")] = true
	var pad: GameHost = on("pad")
	does(pad, WritePadCommand.new("once", 10))
	does(pad, WritePadCommand.new("monthly", 10))
	steps[_step(pad, "written")] = true
	var shop: GameHost = on("shop")
	calls_up(shop, "shop")
	steps[_step(shop, "on the phone")] = true
	var again: GameHost = on("chairs")
	go(again, "office")
	does(again, HireCommand.new("nobody"))
	_calendar(again, "one more")
	until(again, "chairs")
	go(again, "office")
	_step(again, "one more")
	for step: String in _our_steps():
		check(steps.has(step), step + " never comes")


func test_the_letters_and_the_calls() -> void:
	var h: GameHost = on("letters")
	go(h, "office")
	for which: String in SpringJob.BOTH:
		var letter: Dictionary = does(h, ReadLetterCommand.new(which))
		_clean(str(letter["from"]), "on the letter, from")
		_clean(str(letter["how"]), "on the letter, how it looks")
		for line: String in letter["lines"]:
			_clean(line, "the letter from " + which)
	for result: String in ["won", "won_same", "won_seen", "lost_dear", "lost_dear_seen", "lost_missing", "none", "absent"]:
		check((SpringJob.words("calls")["homes"] as Dictionary).has(result), "she has words for " + result)
	_every_call(on("letters"), "the evening of the letters", true)
	_every_call(on("shop"), "January, he calls", false)
	var lost: GameHost = on("pad")
	price(lost, 40000, 9000)
	until(lost, "answer")
	calls_up(lost, "homes")
	_every_call(lost, "January, he calls and we have lost", false)


## Everything that can be said on the phone from here, each on a phone of its own.
func _every_call(h: GameHost, label: String, read: bool) -> void:
	if read:
		go(h, "office")
		does(h, ReadLetterCommand.new("homes"))
		does(h, ReadLetterCommand.new("shop"))
	h._sim.firm.zeb.stage = Zeb.WORKS
	Zeb.forced = 1
	var saved: Dictionary = h._sim.firm.spring.to_save()
	for who: String in SpringJob.calls(h._sim):
		for line: String in SpringJob.calls(h._sim)[who]:
			_say(h, saved, who, line, label)
	for who: String in SpringJob.calls(h._sim):
		h._sim.firm.spring._take(saved.duplicate(true))
		if SpringJob.calls(h._sim)[who] == [""]:
			SpringJob.call_them(h._sim, who, "")
			var after: Dictionary = h._sim.firm.spring.to_save()
			for line: String in SpringJob.calls(h._sim).get(who, []):
				_say(h, after, who, line, label)
	h._sim.firm.spring._take(saved.duplicate(true))
	Zeb.forced = 0


func _say(h: GameHost, saved: Dictionary, who: String, line: String, label: String) -> void:
	h._sim.firm.spring._take(saved.duplicate(true))
	if line != "":
		_clean(str(SpringJob.snapshot(h._sim)["say"][who][line]), "the player on the phone to %s, %s" % [who, label])
	_clean(str(SpringJob.call_them(h._sim, who, line)["text"]), "%s on the phone, %s" % [who, label])
	h._sim.firm.spring._take(saved.duplicate(true))


## Her answer on the Wednesday, whichever it is, with the reason in it.
func test_every_answer_she_can_give() -> void:
	var theirs: int = SpringPrice.theirs()
	var h: GameHost = on("answer")
	var spring: SpringJob = rules(h)
	for one: Array in [[theirs, 0, [], "exactly the same"], [100, 0, [], "cheaper"], [theirs + 10, 0, ["pipe"], "10 kronor"], [theirs * 2, 0, [], "cheaper"], [14900, 20000, ["floor"], "floor"]]:
		for seen: String in SpringPrice.need_ids() if one[2] == ["pipe"] else one[2] if not (one[2] as Array).is_empty() else [""]:
			spring.envelope["once"] = one[0]
			spring.envelope["monthly"] = one[1]
			spring.envelope["says"] = DEMANDS + ([seen] if seen != "" else [])
			_answer(spring, h, str(one[3]) if seen == "" or one[2] == ["floor"] else str(SpringPrice.find(seen)["hers"]))
	for left_out: String in DEMANDS:
		spring.envelope["says"] = DEMANDS.filter(func(id: String) -> bool: return id != left_out)
		_answer(spring, h, str(SpringPrice.said_values(spring)["missing"]))
	spring.envelope["shut"] = false
	_answer(spring, h, "one envelope")
	spring.envelope["result"] = SpringPrice.ABSENT
	_clean(str((SpringJob.words("calls")["homes"][spring.result_topic()]["answer"])), "homes on the phone, nobody came")
	spring.mails = [{"id": "manager_card", "day": 1, "at": 1}]
	for line: String in SpringJob.mails_text(h._sim.firm)[0]["lines"]:
		_clean(line, "mail from Inger Stavling when nobody has answered three times")
	_clean(str(SpringJob.mails_text(h._sim.firm)[0]["subject"]), "the subject of that mail")


func _answer(spring: SpringJob, h: GameHost, says: String) -> void:
	spring.envelope["result"] = SpringPrice.judge(spring.envelope)
	var text: String = str(SpringJob.words("calls")["homes"][spring.result_topic()]["answer"]).format(SpringJob.said_values(h._sim.firm))
	_clean(text, "homes on the phone, " + spring.result_topic())
	check(says != "" and text.contains(says), "%s: \"%s\" is why: %s" % [spring.result_topic(), says, text])


func test_the_note_and_those_who_read_it() -> void:
	var h: GameHost = on("letters")
	go(h, "office")
	_clean(str(its(h)["note_text"]), "the note in the window")
	check(str(its(h)["note_text"]).contains("Tuesday 13 January"), "it says when")
	for way: String in ["somebody", "nobody"]:
		_clean(str(firm(h)["staff"]["costs"][way]), "the note, what it costs with " + way)
	h._sim.firm.school.stage = SchoolJob.OVER
	h._sim.firm.school.contract = "each"
	_clean(str(firm(h)["staff"]["costs"]["somebody"]), "the note, what it costs, with the school")
	for button: String in ["hang", "skip", "take_down", "none_of_them"]:
		_clean(str(SpringJob.words("note")[button]), "a button by the note")
	var chairs: GameHost = on("chairs")
	go(chairs, "office")
	_people(chairs, ["malin", "kent_ove", "dragan"])
	does(chairs, HireCommand.new("nobody"))
	until(chairs, "chairs")
	go(chairs, "office")
	_people(chairs, ["marita"])


func _people(h: GameHost, who_are: Array) -> void:
	_talk(h, "before they are asked in")
	for who: String in who_are:
		var person: Dictionary = firm(h)["staff"]["people"][who]
		_clean(str(person["how"]), "how %s writes" % who)
		for line: String in person["letter"]:
			_clean(line, "%s writes" % who)
		does(h, MeetCommand.new(who))
		for line: String in SpringJob.person(who)["questions"]:
			_clean(str(SpringJob.person(who)["questions"][line]["say"]), "the player asks " + who)
			_clean(str(SpringJob.person(who)["questions"][line]["answer"]), who + " answers")
	_talk(h, "asked in")
	for who: String in who_are:
		for line: String in (firm(h)["staff"]["questions"][who] as Array).slice(0, 2):
			does(h, SayCommand.new(who, line))
	_talk(h, "after two questions")
	for who: String in who_are:
		var other: GameHost = host()
		check(other.load_save(JSON.parse_string(JSON.stringify(h.to_save())) as Dictionary), "it loads")
		var reply: Dictionary = does(other, HireCommand.new(who))
		_clean(str(reply["text"]), who + " gets the job")
		for loser: String in reply["others"]:
			_clean(str(reply["others"][loser]), loser + " does not get the job")
		_talk(other, "the same evening, with the job")
	var none: GameHost = host()
	none.load_save(JSON.parse_string(JSON.stringify(h.to_save())) as Dictionary)
	for loser: String in does(none, HireCommand.new("nobody"))["others"]:
		_clean(str(SpringTalk.at(PackedStringArray(["chairs", loser, "nobody"]))), loser + ", when nobody gets the job")


func test_the_home() -> void:
	for who: String in ["malin", "kent_ove", "dragan", "nobody"]:
		var h: GameHost = on("looking", who)
		_talk(h, "in the home, the first time")
		for person: String in SiteTalk.present(h.get_state()):
			does(h, TalkCommand.new(person, ""))
		_talk(h, "in the home, spoken to")
		if who == "nobody":
			for spot: String in SpringPrice.spots():
				_clean(str(does(h, LookAtHomeCommand.new(spot))["text"]), "looking at " + spot)
			_talk(h, "in the home, everything looked at")
			for one: Dictionary in its(h)["home"]["paper"]["lines"]:
				_clean(str(one["text"]), "her paper")
			_clean(str(its(h)["home"]["paper"]["head"]), "the head of her paper")
		for person: String in SpringTalk.PEOPLE:
			while not SiteTalk.says(h.get_state(), person).is_empty():
				does(h, TalkCommand.new(person, SiteTalk.says(h.get_state(), person)[0]))
		for way: Dictionary in SpringPrice.value("ways"):
			var reply: Dictionary = does(h, MeasureHomeCommand.new(way["ends"][0], way["ends"][1]))
			_clean(str(reply["text"]), "the tape measure")
			if not (reply["says"] as Dictionary).is_empty():
				_clean(str(reply["says"]["text"]), "%s, with the other end of the tape" % reply["says"]["who"])
		_talk(h, "in the home, all said")
	for who: String in ["malin", "kent_ove", "dragan"]:
		for one: Dictionary in does(on("looking", who), LeaveHomeCommand.new())["says"]:
			_clean(str(one["text"]), "%s, on the way out or in the car" % one["who"])
	for part: String in ["before", "now"]:
		_clean(str(SpringTalk.at(PackedStringArray(["home", "marita", part]))[0]), "marita, in the home (%s)" % part)
	for part: String in ["there", "car"]:
		_clean(str(SpringPrice.value("sees")["marita"][part]), "marita, what she has seen (%s)" % part)


func test_the_pad() -> void:
	for who: String in ["malin", "nobody"]:
		for looks: bool in [false, true]:
			for asks: String in ["", "houses", "today"]:
				var h: GameHost = on("looking", who)
				h._sim.firm.clinic.contract = "month" if looks else ""
				h._sim.firm.school.contract = "month" if looks else ""
				if asks != "":
					does(h, TalkCommand.new("manager", ""))
					does(h, TalkCommand.new("manager", asks))
				if looks:
					for spot: String in SpringPrice.spots().filter(func(one: String) -> bool: return one != "pipe_through" or asks == ""):
						does(h, LookAtHomeCommand.new(spot))
					does(h, TalkCommand.new("electrician", ""))
					does(h, TalkCommand.new("electrician", "lift"))
					does(h, TalkCommand.new("nurse", ""))
					does(h, TalkCommand.new("nurse", "night"))
				does(h, LeaveHomeCommand.new())
				for line: Dictionary in its(h)["pad"]["lines"]:
					_clean(str(line["name"]), "a line on the pad")
					for text: String in line["known"]:
						_clean(text, "the pad, %s, known" % line["id"])
					for text: String in line["guess"]:
						_clean(text, "the pad, %s, a guess" % line["id"])
				for one: Dictionary in its(h)["pad"]["offer"]:
					_clean(str(one["text"]), "what can stand on our paper")
	var names: Dictionary = SpringPrice.value("pad")
	for key: String in ["known_head", "guess_head", "offer_head", "figures_head", "shut"]:
		_clean(str(names[key]), "on the pad")
	for figure: String in SpringPrice.FIGURES:
		_clean(str(names[figure]["name"]), "on the pad")
	_clean(str(names["added"]).format({"sum": "1 000"}), "on the pad")
	_clean(str(names["shut_done"]).format({"date": "Wednesday 21 January"}), "on the pad")


## The cards of the day, the map and the refusals.
func test_the_cards_and_the_refusals() -> void:
	var cards: Dictionary = OutWork.read_file(OutWork.CARDS_PATH)
	for key: String in ["letters", "letters_again", "note_again", "chairs", "chairs_again", "marita", "morning", "pad_again", "answer", "answer_again", "shop", "shop_again"]:
		_clean(str((cards["days"] as Dictionary).get("spring_" + key, "")), "the card of the day, " + key)
	_clean(str(cards["drive"]["home"]), "on the way there")
	for key: String in ["home", "home_when"]:
		_clean(str(OutWork.read_file("res://data/map.json")["words"][key]), "on the map")
	var errors: Dictionary = OutWork.read_file("res://data/command_errors.json")
	for key: String in errors:
		if key.begins_with("SPRING_"):
			_clean(str(errors[key]).format({"date": "Monday 19 January", "most": "99 999", "room": 6}), "refused, " + key)


# ---------------------------------------------------------------------------
# What holds for all of it

func _all_in(part: Variant, path: String, out: Dictionary) -> void:
	if part is Dictionary:
		for key: String in part:
			_all_in(part[key], path + "/" + key, out)
	elif part is Array:
		for i: int in (part as Array).size():
			_all_in(part[i], "%s/%d" % [path, i], out)
	elif part is String:
		(out.get_or_add(part, []) as Array).append(path)


## Those that begin with "home" belong to the day the first one is done by hand, which has tests of its own.
func _our_steps() -> Array:
	return Array(GuideSpring.STEPS).filter(func(step: String) -> bool: return step.begins_with("spring_"))


func _texts() -> Dictionary:
	var out: Dictionary = {}
	for file: String in FILES:
		_all_in(OutWork.read_file("res://data/%s.json" % file), file, out)
	var steps: Dictionary = OutWork.read_file("res://data/site_steps.json")["steps"]
	for step: String in _our_steps():
		_all_in(steps[step], step, out)
	return out


## Nothing that is a sentence stands in two places.
func test_no_line_twice() -> void:
	var texts: Dictionary = _texts()
	for text: String in texts:
		if text.contains(" ") and text.length() > 12 and (texts[text] as Array).size() > 1:
			# The player may ask two of them the same thing, and a name is a name.
			var may: bool = (texts[text] as Array).all(func(path: String) -> bool: return path.contains("/questions/") and path.ends_with("/say")) or text.begins_with("Inger Stavling") and text.length() < 30
			check(may, "\"%s\" stands in %s" % [text, str(texts[text])])


func test_how_they_talk() -> void:
	var texts: Dictionary = _texts()
	var ring := RegEx.create_from_string("(?i)\\b(rings?|ringing|rang|rung)\\b")
	for text: String in texts:
		var path: String = str(texts[text][0])
		check(not text.contains("!"), "%s: %s" % [path, text])
		if text.contains(" ") and ring.search(text) != null:
			check(path.contains("door_bell") or text.contains("Now they ring first"), "%s: somebody says ring, and it is not about the bell on a door: %s" % [path, text])
		if path.contains("malin") and text.contains(" ") and not path.ends_with("/say") and not path.ends_with("/how"):
			equal(text, text.to_lower(), "Malin writes and talks in small letters: " + path)
		if path.begins_with("spring_") and not path.begins_with("spring_words") and not path.begins_with("spring_talk"):
			check(not text.contains("Jocke"), path + ": he says I")


## What stands in words is what the data has.
func test_the_numbers_are_the_datas() -> void:
	equal(int(SpringJob.value("visit")["minutes"]), 11, "eleven minutes")
	equal((SpringPrice.value("demands") as Array).size(), 4, "four things")
	equal(int(SpringJob.value("calls_most")), 3, "three days in a row")
	equal(str(SpringJob.value("visit")["at"]), "09:50", "the time on the card and on the map")
	equal((SpringPrice.value("looks") as Dictionary).keys().filter(func(spot: String) -> bool: return spot.begins_with("outlet_") and spot != "outlet_panel").size(), 8, "eight sockets")
	for way: Dictionary in SpringPrice.value("ways"):
		check(str(way["text"]).begins_with("%s metres" % str(way["metres"])), "%s is as long as it says" % way["id"])
	var three: int = int(SpringPrice.value("boxes_home")) * 3
	check(str(SpringPrice.value("pad")["boxes"]["known"][0]["text"]).contains("{three_kr}") and three == 8370, "three times the boxes")


## What a line leans on is there: every find, every spot and every person.
func test_everything_leads_somewhere() -> void:
	var finds: Array = SpringPrice.finds().map(func(one: Dictionary) -> String: return one["id"])
	for spot: String in SpringPrice.spots():
		check(finds.has(str(SpringPrice.value("looks")[spot].get("find", "pipe"))), spot + " finds something there is")
	for who: String in SpringTalk.PEOPLE:
		for one: Dictionary in SpringTalk._questions(who):
			check(finds.has(str(one.get("find", "pipe"))), "%s %s tells something there is" % [who, one["id"]])
			for spot: String in one.get("seen", []):
				check(SpringPrice.spots().has(spot), "%s %s: %s can be looked at" % [who, one["id"], spot])
	for who: String in Staff.PEOPLE:
		check(finds.has(str(SpringPrice.value("sees")[who]["find"])), who + " sees something there is")
		equal((SpringJob.person(who)["questions"] as Dictionary).size(), 4, who + " can be asked four things")
	for line: String in SpringPrice.LINES:
		for part: String in ["known", "guess"]:
			for one: Dictionary in SpringPrice.value("pad")[line][part]:
				for key: String in ["found", "not_found"]:
					check(finds.has(str(one.get(key, "pipe"))), "the pad, %s: %s" % [line, one["text"]])


func _notification(what: int) -> void:
	super(what)
	var out: String = OS.get_environment("SPRING_LINES")
	if what == NOTIFICATION_PREDELETE and out != "" and not _lines.is_empty():
		var file: FileAccess = FileAccess.open("%s_%d.txt" % [out, Time.get_ticks_usec()], FileAccess.WRITE)
		for line: PackedStringArray in _lines:
			file.store_line("%s\t%s" % [line[0], line[1]])


## What has been written on the pad from Sippbacken is all there when it is held up, and not only while it is being written.
func test_the_pad_can_be_read() -> void:
	var notes: Dictionary = (OutWork.read_file("res://data/place_prompts.json")["home"] as Dictionary)["notes"]
	var drawing := HomePadDrawing.new()
	for page: Dictionary in HomePadDrawing.pages_of(notes.values(), "Sippbacken"):
		check((page["rows"] as Array).size() <= HomePadDrawing.LINES, "no page has more than fits")
		drawing.page = page
		drawing.written = -1.0
		var ends: Vector2 = drawing.pen_at()
		check(ends.y > HomePadDrawing.FIRST and ends.x > HomePadDrawing.LEFT, "the last letter of the page is written: %s" % ends)
	drawing.free()
