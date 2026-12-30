extends "res://tests/case.gd"
## The line over the hops of a trace says where they are. Every place there is has its own, also those that are only spoken of on the phone:
## a customer's router is not "In the garage".


func test_every_place_has_its_own_line() -> void:
	var places: Dictionary = Sites.read_all()
	check(places.size() > 10, "%d places" % places.size())
	for site: String in places:
		for device: Dictionary in (places[site] as Dictionary).get("devices", []) as Array:
			var its_name: String = str((places[site] as Dictionary)["name"])
			var line: String = TraceSheet._side({"device": str(device["id"])})
			equal(line, "In the garage" if site == NetworkSim.GARAGE else "At " + its_name, "%s at %s" % [device["id"], site])
	equal(TraceSheet._side({"device": "pc1"}), "In the garage", "what is in no list is ours")
	equal(TraceSheet._side({"device": "isp"}), "Out on the internet", "and the line out is nobody's")
