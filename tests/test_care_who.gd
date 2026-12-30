extends "res://tests/case_care.gd"
## Who can be sent and who can be rung in the autumn. Zeb goes to school on weekdays, so while nobody else works for the firm the papers are the
## player's own, and Jocke writes a rule for somebody only while he sits in the garage and they are somewhere else.

const NO_MORE: PackedStringArray = ["malin", "kent_ove", "dragan", "marita"]


## Zeb is not in Staff.hired: he has his own place in the firm. To the papers that is a firm where nobody can be sent.
func test_nobody_is_sent_when_only_zeb_works_for_us() -> void:
	var h: GameHost = at(5)
	equal(h._sim.firm.staff.works_here(), false, "none of the four applicants works here")
	for errand: String in CareErrand.LINES:
		refused(h.submit(SendErrandCommand.new(errand, (CareErrand.LINES[errand] as Array).slice(0, 1))), "NOBODY", errand)
	for place: String in ["garage", "office", "mill", "garage"]:
		go(h, place)
		var step: String = Guide.step(h.get_state())
		check(step.begins_with("paper"), "the papers are what there is to do: " + step)
		var text: String = JSON.stringify(GuideCare.texts(h.get_state(), step))
		check(not text.contains("can take the school"), "the card sends nobody: " + text)
		for who: String in NO_MORE:
			check(not text.contains(str(Staff.info(who)["called"])), "%s is not in it: %s" % [who, text])
	equal(GuideCare.sent_papers(h.get_state()), [], "no paper is on its way with anybody")


func test_a_rule_is_told_to_jocke_only_from_where_he_is_not() -> void:
	var h: GameHost = at(3)
	var rule: Dictionary = FirewallRule.tidy({"port": 2222, "to_ip": address(h, "server"), "to_port": 22, "from": address(h, "k_router")})
	for place: String in ["garage", "clinic", "office"]:
		go(h, place)
		var state: Dictionary = h.get_state()
		var there: bool = SiteTalk.present(state).has("jocke")
		var offered: bool = place == "office" and not there
		equal(GuideSites.can_dictate(state), offered, "%s, and he is %s" % [place, "here" if there else "in the garage"])
		var reply: Dictionary = h.submit(DictateRuleCommand.new(rule))
		if offered:
			check(bool(reply["ok"]) or not str(reply["code"]) in ["NOT_THERE", "NOBODY"], "he writes it: %s" % reply)
		else:
			check(str(reply["code"]) in ["NOT_THERE", "NOBODY"], "nobody writes it there: %s" % reply)
