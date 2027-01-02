extends "res://tests/case_spring.gd"
## The second place to work in our office: it is there from the evening of the letters, every part has to be put where it belongs, in an order that holds together, and
## then the computer has to get out, by any way that works. It can be left at any point, and whoever is employed does what is left.

const PC := SecondDesk.PC


func table(h: GameHost) -> Dictionary:
	return its(h).get("desk", {})


func puts(h: GameHost, parts: Array) -> void:
	for part: String in parts:
		does(h, BuildTableCommand.new(part))


func built(h: GameHost) -> void:
	go(h, "office")
	puts(h, Array(SecondDesk.PARTS))


func step(h: GameHost) -> String:
	return Guide.step(h.get_state())


func wire(h: GameHost) -> void:
	does(h, ConnectCableCommand.new(PC + "/eth0", str(Guide.free_ports(h.get_state(), OutWork.OFFICE_ROUTER, NetworkSim.WAN)[0])))


func loaded(h: GameHost) -> GameHost:
	var out: GameHost = host()
	check(out.load_save(SaveFile.migrate(JSON.parse_string(JSON.stringify(h.to_save())) as Dictionary)), "it loads")
	return out


func test_it_stands_there_that_evening() -> void:
	var h: GameHost = on("letters")
	equal((table(h)["left"] as Array).size(), SecondDesk.PARTS.size(), "all of it is in pieces")
	check(not (h.get_state()["devices"] as Dictionary).has(PC), "the computer is not on the network map before it is put there")
	check(not (h.to_save()["devices"] as Dictionary).has(PC), "nor in a save")
	check(not step(h).begins_with("spring_desk"), "the letters come first: " + step(h))
	go(h, "garage")
	refused(h.submit(BuildTableCommand.new("top")), "TABLE_NOT_HERE", "from the garage")


## Somebody who has built it begins another game, or loads one from before that evening, without closing the game in between.
func test_the_next_game_has_all_its_parts() -> void:
	spring_opened()
	for game: String in ["the first game", "the next one"]:
		var h: GameHost = host()
		check(h.load_save(SaveFile.migrate(old_save())), "the old save loads")
		until_letters(h)      # the evening comes in the running game: from a save each has parts of its own
		equal((table(h)["left"] as Array).size(), SecondDesk.PARTS.size(), game + ": all of it is in pieces")
		loaded(h)
		built(h)
		check((h.get_state()["devices"] as Dictionary).has(PC), game + ": the computer comes")
		loaded(h)


## Whatever a part of the spring begins with is its own, and not what another game has changed.
func test_nothing_to_begin_with_is_shared() -> void:
	var looked_at: int = 0
	for file: String in DirAccess.get_files_at("res://sim"):
		if not file.ends_with(".gd"):
			continue
		var script: GDScript = load("res://sim/" + file) as GDScript
		if not script.get_script_method_list().any(func(one: Dictionary) -> bool: return str(one["name"]) == "blank" and (one["args"] as Array).is_empty() and bool(int(one["flags"]) & METHOD_FLAG_STATIC)):
			continue
		looked_at += 1
		var first: Dictionary = script.call("blank")
		var second: Dictionary = script.call("blank")
		for key: String in first:
			if first[key] is Array or first[key] is Dictionary:
				check(not is_same(first[key], second[key]), "%s: %s is the same in every game" % [file, key])
	check(looked_at >= 10, "the parts were found: %d" % looked_at)


func test_only_an_order_that_holds() -> void:
	var h: GameHost = on("note")
	go(h, "office")
	for part: String in ["side_a", "side_b", "bar", "turn", "pc", "screen", "chair"]:
		refused(h.submit(BuildTableCommand.new(part)), "TABLE_ORDER", part + " before the top")
	refused(h.submit(BuildTableCommand.new("lamp")), "TABLE_NOT_HERE", "no such part", "part")
	puts(h, ["top"])
	refused(h.submit(BuildTableCommand.new("top")), "TABLE_DONE", "twice")
	puts(h, ["side_b"])
	refused(h.submit(BuildTableCommand.new("bar")), "TABLE_ORDER", "a bar with one pair of legs")
	puts(h, ["side_a"])
	refused(h.submit(BuildTableCommand.new("turn")), "TABLE_ORDER", "it would fold")
	puts(h, ["bar"])
	refused(h.submit(BuildTableCommand.new("pc")), "TABLE_ORDER", "on its face")
	puts(h, ["turn", "chair", "screen", "pc"])
	equal(str(table(h)["by"]), "you", "the player did it")
	refused(h.submit(BuildTableCommand.new("pc")), "TABLE_DONE", "all of it is there")


func test_saved_after_every_part() -> void:
	var h: GameHost = on("note")
	go(h, "office")
	for part: String in SecondDesk.PARTS:
		puts(h, [part])
		h = loaded(h)
		check(not (table(h)["left"] as Array).has(part), part + " is still there")
		equal((h.get_state()["devices"] as Dictionary).has(PC), not (table(h)["left"] as Array).has("pc"), "the computer after " + part)
	wire(h)
	h = loaded(h)
	equal(step(h), "spring_desk_numbers", "the cable is in after a load")
	does(h, SetPcAutoCommand.new(PC))
	h = loaded(h)
	check(bool(table(h)["works"]), "and it works after a load")


func test_what_cannot_be_is_refused() -> void:
	var h: GameHost = on("note")
	var good: Dictionary = h.to_save()
	for wrong: Variant in [{"left": ["top"], "by": ""}, {"left": [], "by": ""}, {"left": ["pc"], "by": "you"}, {"left": ["lamp"], "by": ""}, {"left": ["pc", "pc"], "by": ""}, {"left": ["pc"]}, 7]:
		var save: Dictionary = JSON.parse_string(JSON.stringify(good)) as Dictionary
		save["firm"]["spring"]["desk"] = wrong
		check(not host().load_save(save), "refused: %s" % str(wrong))
	var older: Dictionary = JSON.parse_string(JSON.stringify(good)) as Dictionary
	(older["firm"]["spring"] as Dictionary).erase("desk")
	var h2: GameHost = host()
	check(h2.load_save(older), "a January without it loads")
	check(not its(h2).has("desk") and not (h2.to_save()["firm"]["spring"] as Dictionary).has("desk"), "and stays without it")
	check(not step(h2).begins_with("spring_desk"), "and nothing asks for it")


func test_the_steps_lead_on() -> void:
	for who: String in ["malin", "nobody"]:
		var h: GameHost = on("note" if who == "malin" else "before", who)
		go(h, "garage")
		equal(step(h), "spring_desk", who + ": it is told of at home too")
		equal(Guide.targets(h.get_state()), {"kind": "map", "place": "office"}, "the way there")
		go(h, "office")
		for _i: int in SecondDesk.PARTS.size():
			equal(step(h), "spring_desk", "until all of it stands")
			puts(h, [str(Guide.targets(h.get_state())["thing"]).trim_prefix("table_")])
		equal(step(h), "spring_desk_wire", "then the cable")
		does(h, ConnectCableCommand.new(PC + "/eth0", str((Guide.targets(h.get_state())["to"] as Array)[0])))
		equal(step(h), "spring_desk_numbers", "Gittan's numbers are in it")
		check(not bool(table(h)["works"]), "and with those it gets nowhere")
		does(h, SetPcAutoCommand.new(PC))
		check(bool(table(h)["works"]), "it works")
		check(not step(h).begins_with("spring_desk"), "nothing more of it: " + step(h))


func test_numbers_by_hand_work_too() -> void:
	var h: GameHost = on("note")
	built(h)
	wire(h)
	var lan: Dictionary = h.get_state()["devices"][OutWork.OFFICE_ROUTER]["lan"]
	var net: String = str(lan["ip"]).get_slice(".", 0) + "." + str(lan["ip"]).get_slice(".", 1) + "." + str(lan["ip"]).get_slice(".", 2)
	does(h, SetPcAddressCommand.new(PC, net + ".60", str(lan["mask"]), str(lan["ip"]), "198.51.100.53"))
	check(bool(table(h)["works"]), "typed in, and it works")
	check(not step(h).begins_with("spring_desk"), step(h))


func test_no_address_to_be_had() -> void:
	var h: GameHost = on("note")
	built(h)
	does(h, SetPcAutoCommand.new(PC))
	equal(step(h), "spring_desk_wire", "it asks, and nothing is connected")
	var id: int = int((does(h, ConnectCableCommand.new(PC + "/eth0", "o_pc/eth0")) if str(h.get_state()["devices"]["o_pc"]["ports"]["eth0"]["peer"]) == "" else {"cable_id": -1}).get("cable_id", -1))
	if id >= 0:
		equal(step(h), "spring_desk_nothing", "nobody lends one at that end")


## None of it is in the way of going home, on any evening, and nothing of it changes when the rest comes.
func test_it_can_be_left() -> void:
	var h: GameHost = on("note")
	go(h, "office")
	puts(h, ["top", "side_a"])
	until(h, "chairs")
	equal(str(step(h)), "spring_meet", "those who have come go first")
	does(h, MeetCommand.new("malin")) if h.get_state()["place"]["at"] == "office" else go(h, "office")
	if not (firm(h)["staff"]["met"] as Dictionary).has("malin"):
		does(h, MeetCommand.new("malin"))
	does(h, HireCommand.new("malin"))
	equal(step(h), "spring_desk", "and now it is for somebody")
	go(h, "garage")
	for _day: int in 5:
		if str(table(h)["by"]) != "":
			break
		does(h, EndDayCommand.new())
	equal(str(table(h)["by"]), "malin", "Malin does what is left on the first morning")
	check(bool(table(h)["works"]), "with a cable and an address")
	equal(str(table(h)["whose"]), "malin", "and it is Malin's")
	loaded(h)


func test_what_the_player_did_is_theirs() -> void:
	var h: GameHost = on("before", "kent_ove")
	built(h)
	wire(h)
	does(h, SetPcAutoCommand.new(PC))
	var cables: int = (h.get_state()["cables"] as Array).size()
	until(h, "morning")
	equal(str(table(h)["by"]), "you", "nobody has done it over")
	equal((h.get_state()["cables"] as Array).size(), cables, "nor put in another cable")
	equal(str(table(h)["whose"]), "kent_ove", "and Kent-Ove sits there")


func test_with_nobody_it_is_the_firms() -> void:
	var h: GameHost = on("before", "nobody")
	go(h, "office")
	puts(h, ["top"])
	until(h, "morning")
	equal((table(h)["left"] as Array).size(), SecondDesk.PARTS.size() - 1, "nobody touches it")
	equal(str(table(h)["whose"]), "", "it is nobody's own")


## Every line of it, for each reason there can be.
func test_the_words() -> void:
	for pair: Array in [["note", "malin"], ["before", "malin"], ["before", "nobody"]]:
		for desk: String in ["window", "mirrors", "sink"]:
			var h: GameHost = on(pair[0], pair[1])
			h._sim.firm.office.desk = desk
			go(h, "office")
			for part: String in SecondDesk.PARTS:
				var values: Dictionary = SecondDesk.values(h.get_state())
				for key: String in values:
					check(not str(values[key]).contains("{"), "%s is filled in: %s" % [key, values[key]])
				check(str(values["desk_now"]) != "" and str(values["desk_for"]) != "", "something to do and a reason for it")
				puts(h, [part])
	equal(SecondDesk.where("window"), "mirrors", "never by the same wall")
	equal(SecondDesk.where("mirrors"), "window", "never by the same wall")
