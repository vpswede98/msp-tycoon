extends "res://tests/case_firm.gd"
## Zeb's game: UDP is a door of its own.


func test_tcp_is_not_udp() -> void:
	var h: GameHost = at("gittan")
	until_asked(h, "zeb")
	var id: String = machine_for(h, "zeb")
	var result: Dictionary = ask(h, "zeb")[0]
	fails(result, "BLOCKED_BY_FIREWALL", "nothing is open")
	check(not str(result["text"]).contains("TCP"), "nothing to say about TCP: " + str(result["text"]))
	var line: int = allow(h, 28500, HOME["zeb"])
	result = ask(h, "zeb")[0]
	fails(result, "BLOCKED_BY_FIREWALL", "a rule for TCP")
	check(str(result["plain"]).contains("another door"), "says it is the other kind: " + str(result["plain"]))
	check(str((result["forward"] as Array)[-1]["what"]).contains("TCP"), "in the trace too")
	does(h, ChangeRuleCommand.new("router5", line, rule(28500, HOME["micke"], {"proto": "udp"})))
	fails(ask(h, "zeb")[0], "PORT_CLOSED", "Micke has no game on his")
	does(h, ChangeRuleCommand.new("router5", line, rule(28500, HOME["zeb"], {"proto": "udp"})))
	result = ask(h, "zeb")[0]
	equal([result["code"], result["proto"], result["service"]], ["OK", "udp", "the game"], "in")
	texts_filled(result, "Zeb is in")
	equal(connects(h, "pc1", HOME["zeb"], 28500, "udp")["code"], "OK", "from inside too")
	equal(connects(h, "pc1", HOME["zeb"], 28500, "tcp")["code"], "PORT_CLOSED", "but not over TCP")
	equal(connects(h, "pc1", HOME["zeb"], 80)["code"], "PORT_CLOSED", "and there is no web page on it")
	equal(device(h, "server")["machines"][2]["id"], id, "his machine")


func test_he_pays_late() -> void:
	var h: GameHost = at("gittan")
	until_asked(h, "zeb")
	serve(h, "zeb")
	var day: int = int(firm(h)["day"])
	equal(firm(h)["next"], {"day": day + 9, "text": "Zeb pays invoice 3"}, "nine days")
	equal(firm(h)["current"], "zeb", "he is not done")
	days_until(h, day + 8)
	equal([person(h, "zeb")["state"], person(h, "tomas")["ask_day"]], ["invoiced", -1], "not yet, and Tomas waits for it")
	end_day(h)
	equal([person(h, "zeb")["state"], person(h, "tomas")["ask_day"]], ["paid", -1], "paid, and Tomas waits for something else")
	equal(firm(h)["net"]["day"], day + 10, "which comes up tomorrow")


func test_all_ports_open_works_and_is_marked() -> void:
	var h: GameHost = at("gittan")
	until_asked(h, "zeb")
	machine_for(h, "zeb")
	allow(h, 0, HOME["zeb"], {"proto": "udp"})
	equal([ask(h, "zeb")[0]["code"], device(h, "router5")["wide_open"]], ["OK", true], "it works, and the mark is there")
