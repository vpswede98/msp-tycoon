extends "res://tests/case_night.gd"
## What the player knows is wrong, from the last ping or connection that failed: it holds while it is so, and no longer.


func test_the_night() -> void:
	var h: GameHost = woken()
	lit(h)
	does(h, SetMachinePowerCommand.new(machine_id(h, "zeb"), false))
	equal(step(h), "night_reach", "his machine has stopped")
	var machine: String = ""
	for one: Dictionary in device(h, "server")["machines"]:
		if str(one["id"]) == machine_id(h, "zeb"):
			machine = str(one["ip"])
	check(str(does(h, PingCommand.new("pc1", machine))["ping"]["code"]) != "OK", "it does not answer")
	check(str(firm(h)["known"].get("title", "")).contains("switched off"), str(firm(h)["known"]))
	var words := FriendLines.new(h.get_state(), Firm._read_json("res://data/friend.json"), Firm._read_json("res://data/isp.json"), Firm._read_json("res://data/letters.json"))
	check(words.step("night_reach", "where").contains("switched off"), words.step("night_reach", "where"))


func test_it_holds_as_long_as_it_is_so() -> void:
	var h: GameHost = evening()
	equal(firm(h)["known"], {}, "nothing has been tried")
	var cable: int = cable_in(h, "pc1/eth0")
	does(h, DisconnectCableCommand.new(cable))
	does(h, PingCommand.new("pc1", "192.168.1.1"))
	check(str(h._sim.firm.last_try["title"]).begins_with("No cable"), "noted")
	equal(firm(h)["known"], {}, "but nobody has asked, and the customers get in")
	var other: GameHost = host()
	check(other.load_save(JSON.parse_string(JSON.stringify(h.to_save()))), "saved")
	equal(other._sim.firm.last_try, h._sim.firm.last_try, "and still noted")
	var old: Dictionary = h.to_save()
	(old["firm"] as Dictionary).erase("last_try")
	check(other.load_save(old), "a save from before loads")
	equal(other._sim.firm.last_try, {}, "and knows nothing")


## A ping to an address nobody has shows nothing about what is wrong.
func test_a_try_at_nothing() -> void:
	var h: GameHost = woken()
	lit(h)
	does(h, SetMachinePowerCommand.new(machine_id(h, "zeb"), false))
	does(h, PingCommand.new("pc1", "192.168.1.231"))
	equal(firm(h)["known"], {}, "that one is not why he can't get in")

