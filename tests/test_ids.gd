extends "res://tests/case.gd"
## Every place is in the same simulation, and a save names things by their ids. An id that is used twice takes something away from the other one.


func _once(all: Dictionary, id: String, where: String) -> void:
	check(id != "", "%s: there is an id" % where)
	check(not all.has(id), "%s is in %s and in %s" % [id, all.get(id, ""), where])
	all[id] = where


func test_devices_and_whoever_comes_and_goes() -> void:
	var all: Dictionary = {}
	for device: Dictionary in OutWork.read_file(SaveFile.DEVICES_PATH)["devices"]:
		_once(all, str(device["id"]), NetworkSim.GARAGE)
	var sites: Dictionary = OutWork.read_file(NetworkSim.SITES_PATH)
	for site: String in OutWork.read_file(Zeb.SITES_PATH):
		check(not sites.has(site), "%s is a place on the map and one on the phone" % site)
	sites = Sites.read_all()
	for site: String in sites:
		if not sites[site] is Dictionary:
			continue
		for device: Dictionary in (sites[site] as Dictionary).get("devices", []) as Array:
			_once(all, str(device["id"]), site)
	for one: Dictionary in SchoolDay.visitors():
		_once(all, str(one["id"]), "the list at the school")
	for id: String in all:
		check(not id.begins_with("vm") and not id.begins_with(NetworkSim.HOST_PREFIX), "%s could be a machine on the server or somebody on the internet" % id)
	check(all.size() > 80, "all of them were read: %d" % all.size())
	# What is told about a call names things, holes ("thing/hole") and rooms in the same way.
	var things: Dictionary = {}
	for call: String in Zeb.all_order():
		var words: Dictionary = Zeb.info(call)
		check((sites.get(call, {}) as Dictionary).get("by_phone", false) == true, call + " is a place on the phone")
		for thing: String in ZebCall.things(call):
			_once(things, thing, call)
			equal(all.get(ZebCall.device_of(call, thing), ""), call, thing + " is a device there")
		var rooms: Dictionary = {}
		for room: Dictionary in words["rooms"]:
			_once(rooms, str(room["id"]), call)
			check(not ZebCall.things(call).has(room["id"]), "%s is a room and a thing in %s" % [room["id"], call])
		for item: String in words.get("brings", {}):
			equal(all.get(str(words["brings"][item]), ""), call, item + " becomes a device there")


func test_people_papers_and_places() -> void:
	var people: Dictionary = {}
	_once(people, NetworkSim.PLAYER, "the player")
	for who: String in GameHost.new(1)._sim.firm.customers.ids():
		_once(people, who, "the customers")
	for who: String in Staff.PEOPLE:
		_once(people, who, "those who answer the note")
	# He is a customer who comes to work here, and is the same one.
	equal(people.get(Zeb.WHO, ""), "the customers", "Zeb")
	var calls: Dictionary = {}
	for id: String in Zeb.all_order():
		_once(calls, id, "the calls")
	equal(calls.size(), (OutWork.read_file(Zeb.CALLS_PATH)["calls"] as Dictionary).size(), "every call is in the order")
	for site: String in Sites.read_all():
		if not Sites.read_all()[site] is Dictionary:
			continue
		var needs: Dictionary = {}
		for need: Dictionary in (Sites.read_all()[site] as Dictionary).get("needs", []) as Array:
			_once(needs, str(need["id"]), site)
