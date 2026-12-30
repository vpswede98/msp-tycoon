extends "res://tests/case_night.gd"
## From anywhere in the night, whatever was done first and in whatever order, the friend's
## advice leads to the morning: never in a circle, and nothing that works is taken back.

## Half of the combinations are run by test_night_orders.gd, the other half by test_night_orders_b.gd, side by side.
var backwards: bool = false

## What a player can do before looking at the card. Each in its own words, any of them together.
const PARTS: PackedStringArray = ["door", "roll", "lead", "start", "radiator", "server", "pc2", "cable", "wall"]


func _done(what: int, part: String) -> bool:
	return what & (1 << PARTS.find(part)) != 0


func _do(h: GameHost, part: String) -> bool:
	var commands: Dictionary = {
		"door": NightDoorCommand.new(), "roll": RollGeneratorCommand.new(), "lead": GeneratorLeadCommand.new(1), "start": StartGeneratorCommand.new(),
		"radiator": PlugCommand.new("radiator", false), "server": PlugCommand.new("server", false), "pc2": PlugCommand.new("pc2", false),
		"cable": DisconnectCableCommand.new(cable_in(h, "server/eth0")), "wall": WallPlugCommand.new(false),
	}
	return bool(h.submit(commands[part])["ok"])


func test_every_combination() -> void:
	var tried: int = 0
	var from: Dictionary = woken().to_save()
	for what: int in 1 << PARTS.size():
		var order: Array = Array(PARTS).filter(func(part: String) -> bool: return _done(what, part))
		if backwards:
			# The plugs and the cable first, and then outside.
			order = order.filter(func(part: String) -> bool: return PARTS.find(part) > 3) + order.filter(func(part: String) -> bool: return PARTS.find(part) <= 3)
		var h: GameHost = host()
		check(h.load_save(from), "loads")
		if not order.all(func(part: String) -> bool: return _do(h, part)):
			continue
		tried += 1
		var label: String = "done before: " + ", ".join(order)
		var path: Array[String] = to_morning(h, label)
		for pair: Array in [["door", "night_door"], ["roll", "night_roll"], ["lead", "night_lead"]]:
			check(not (_done(what, pair[0]) and path.has(pair[1])), "%s: asks for it again: %s" % [label, path])
		if not _done(what, "cable"):
			check(not path.has("night_reach"), "%s: only the power was missing: %s" % [label, path])
		equal(path.count("night_wall"), int(not _done(what, "wall")), "%s: the plug in the wall once, and not at all when it was pulled in time: %s" % [label, path])
		if not failures.is_empty():
			return
	equal(tried, 192, "every combination that can be done")
