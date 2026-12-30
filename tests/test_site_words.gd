extends "res://tests/case_clinic.gd"
## Everything the rules of chapter 2 can come to has its words, its note and its place in the data.


func test_every_step_has_words() -> void:
	var data: Dictionary = OutWork.read_file(OutWork.STEPS_PATH)
	for id: String in GuideSites.STEPS + MillGuide.STEPS + GuideErrands.STEPS + GuideZeb.STEPS:
		check(Guide.is_idle(id) == (GuideSites.IDLE + MillGuide.IDLE + GuideErrands.IDLE + GuideZeb.IDLE).has(id), id + " is idle in both or in none")
		if check_has(data["steps"], id):
			for key: String in ["say", "ask", "task", "where"]:
				check(str((data["steps"][id] as Dictionary).get(key, "")) != "" or (id == "stage_end" and key == "say"), "%s has %s" % [id, key])
	for id: String in data["steps"]:
		check(GuideSites.owns(id) or id in ["keep_apart_offer", "keep_apart_mine_nothing", "keep_apart_mine_r5", "keep_apart_mine_r8", "keep_apart_mine_both"], id + " is used")
	for id: String in GuideSites.IDLE:
		check(GuideSites.STEPS.has(id), id + " is a step")
	for id: String in GuideSites.NOTES:
		check(GuideSites.owns(id), id + " is a step")
		check(FileAccess.file_exists("res://data/notes/%s.json" % GuideSites.NOTES[id]), str(GuideSites.NOTES[id]) + " is there")


func check_has(where: Dictionary, id: String) -> bool:
	check(where.has(id), id + " has words")
	return where.has(id)


## Every topic that the rules can come to has something in it to say.
func test_every_topic_has_words() -> void:
	var source: String = FileAccess.get_file_as_string("res://sim/site_talk.gd")
	var found := RegEx.create_from_string("\"((?:evening_\\w+|other_evening)(?:/\\w+)*)\"")
	for who: String in ["birgitta", "eva", "zeb"]:
		var from: int = source.find("static func _%s(state" % who)
		var body: String = source.substr(from, source.find("\n\n\n", from) - from)
		var count: int = 0
		for one: RegExMatch in found.search_all(body):
			count += 1
			check(SiteTalk.at(who + "/" + one.get_string(1)) != null, "%s has words for %s" % [who, one.get_string(1)])
		check(count > 5, who + " has topics")
	for key: String in ["rec", "card", "treat", "xray", "xray_other", "xray_silent", "no_address", "no_internet", "internet_too", "only_internet"]:
		check(SiteTalk.at("zeb/evening_3/" + key) != null, "Zeb has words for " + key)
	for key: String in ["first", "seated", "after", "hood_on", "hood_off", "you_plug", "you_unplug"]:
		check(SiteTalk.at("micke/" + key) != null, "Micke has words for " + key)
	for id: String in ["eva_quiet", "eva_paid", "eva_ask_again", "birgitta_socket", "gittan_keep"]:
		var ids: Array = SiteMail._replies(OutWork.read_file("res://data/site_mails.json")["mails"][id]).map(func(one: Dictionary) -> String: return str(one["id"]))
		equal(ids, OutWork.replies_to(id), "the buttons under " + id)


## The evenings after the night: every one that begins has a reason, and the calendar says no more than is known.
func test_home_until_something_happens() -> void:
	var h: GameHost = _open()
	equal([firm(h)["rest"]["day"], firm(h)["rest"]["known"]], [91, false], "nobody has said that anybody rings")
	rest(h)
	equal([firm(h)["day"], Guide.step(h.get_state())], [91, "phone_eva"], "the first evening of the stage")
	h = _apart()
	does(h, InvoiceClinicCommand.new("visit"))
	does(h, InvoiceClinicCommand.new("job"))
	equal([Guide.step(h.get_state()), firm(h)["rest"]["known"]], ["wait_eva", true], "she has said when she pays")
	var begun: Array[String] = []
	while int(firm(h)["day"]) < 118:
		rest(h)
		var step: String = Guide.step(h.get_state())
		check(not Guide.is_idle(step), "%s begins with %s" % [firm(h)["date"]["text"], step])
		begun.append(step)
		match step:
			"micke_more":
				h._sim.firm.customers.note_worked("micke", int(firm(h)["day"]), true)
				does(h, ReplyMailCommand.new("eva_paid", "garage"))
			"answer_birgitta":
				does(h, ReplyMailCommand.new("birgitta_socket", "no"))
		if begun.size() > 25:
			break
	equal(int(firm(h)["day"]), 118, "the 25th comes: " + str(begun))
	OutWork.forced = -1
