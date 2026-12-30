extends "res://tests/case_site.gd"
## Base for the tests of the school's network. The player is there on a day when lessons are on, and may change what they like.

const BOX := "s_box"
const TUESDAY := 8


## At the school, on a Tuesday unless another day is asked for.
func school(day: int = TUESDAY) -> GameHost:
	var h: GameHost = host()
	h._sim.firm.day = day
	h._sim.put_in_place("clinic")
	h._sim.put_in_place("school")
	does(h, GoCommand.new("school"))
	return h


## What works there, after one of those that had given up has been told to ask again, if it would help.
func found(h: GameHost) -> Dictionary:
	if str(h._sim.place) == "school":
		for id: String in (h._sim.how_site("school")["can_ask"] as Array).slice(0, 1):
			does(h, RenewAddressCommand.new(id))
	return h._sim.how_site("school")


func have(h: GameHost) -> int:
	return (found(h)["room"] as Array).filter(func(one: Dictionary) -> bool: return bool(one["ok"])).size()


func pool(h: GameHost) -> Dictionary:
	return device(h, BOX)["dhcp"]


## Hand out from .100 to `last`, each for so many minutes, or as long as before with -1.
func lend(h: GameHost, last: String = "192.168.10.149", minutes: int = -1) -> Dictionary:
	return does(h, SetDhcpCommand.new(BOX, true, "192.168.10.100", last, 1, minutes))


## Go home, and do nothing at the school until so many school days have passed. Returns who was without on each.
func school_days(h: GameHost, count: int) -> Array:
	var out: Array = []
	while out.size() < count:
		end_day(h)
		if SchoolDay.is_school_day(int(firm(h)["day"])):
			out.append((firm(h)["school"]["without"] as Array).duplicate())
	return out


func all_well(h: GameHost, label: String) -> void:
	var now: Dictionary = found(h)
	check(bool(now["mended"]), "%s: %d now, %d the next morning, %s" % [label, now["now"], now["morning"], str(now["stopped"])])
	equal(now["later"], {}, label + ": and nobody is without later")
	for without: Array in school_days(h, 12):
		equal(without, [], label + ": on every day after that")
