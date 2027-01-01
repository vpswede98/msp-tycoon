extends "res://tests/case_home_day.gd"
## Every order of the six pieces of work at Sippbacken, for whoever has seen everything in January and for whoever has seen nothing, with the wireless hung by the
## player or by whoever came along. All of them end, and none of them takes more than two days. Each line of the table is printed as it is done.

const HOWS: Dictionary = {"box": "shelf", "through": "pipe", "air": "ceiling", "switch": "beside", "alarm": "line", "lift": "line"}


func every_order_with(who: String, seen: Array, ours: bool = false) -> void:
	var orders: Array = every_order(PIECES)
	equal(orders.size(), 720, "every order of six")
	var h: GameHost = there(who, seen)
	_go_through(h._sim, kept(h), orders, "%s, %s, %s" % [who, "everything seen" if not seen.is_empty() else "nothing seen", "hangs the wireless" if ours else "holds the other end"], ours)


func _go_through(sim: NetworkSim, was: Dictionary, orders: Array, label: String, ours: bool) -> void:
	var least: int = 99
	var most: int = 0
	var second: int = 0
	var latest: int = 0
	var told: Array = []
	for order: Array in orders:
		sets(sim, was)
		var out: Dictionary = by_rules(sim, order, HOWS, ours)
		check(PIECES.all(func(piece: String) -> bool: return _is_there(sim, piece)), "%s: %s has all of it in the end" % [label, order])
		check(int(out["days"]) <= 2, "%s: %s takes two days at the most" % [label, order])
		least = mini(least, int(out["took"]))
		most = maxi(most, int(out["took"]))
		second += 1 if int(out["days"]) == 2 else 0
		latest = maxi(latest, GameDate.minutes_of(str((out["ends"] as Array)[-1])))
		for id: String in out["told"]:
			if not told.has(id):
				told.append(id)
	print("TABLE %s | %s to %s hours | %d of %d on two days | latest %s | %s" % [label, HomeEnd.figure(least), HomeEnd.figure(most), second, orders.size(), GameDate.time_text(latest), ", ".join(PackedStringArray(told))])
