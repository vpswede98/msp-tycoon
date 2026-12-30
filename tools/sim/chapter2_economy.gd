extends SceneTree
## Plays chapter 2 from the dentist's call and twelve months on, and prints the money at the end of every
## month: paid every month or by the visit, with the new office and without, from an account of 320 kr and
## from one of nothing with 2 000 kr owed to Jocke. Exits with 1 when the money moves in a way it should not.
##
##   godot --headless --path . --script res://tools/sim/chapter2_economy.gd

const PLAYER := "res://tests/case_clinic.gd"


func _init() -> void:
	var fine: bool = true
	for start: Array in [[320, 0], [0, 2000]]:
		for contract: String in ["month", "visit"]:
			for rents: bool in [true, false]:
				fine = _play(start, contract, rents) and fine
	quit(0 if fine else 1)


func _play(start: Array, contract: String, rents: bool) -> bool:
	var play: RefCounted = (load(PLAYER) as GDScript).new() as RefCounted
	play.set("start_money", start)
	var h: GameHost = play.call("_apart", contract)
	for command: NetCommand in [InvoiceClinicCommand.new("visit"), InvoiceClinicCommand.new("job")]:
		play.call("does", h, command)
	while str(h.get_state()["firm"]["clinic"]["state"]) != "paid":
		play.call("end_day", h)
	if rents:
		for command: NetCommand in [GoCommand.new("office"), RentCommand.new(), GoCommand.new("garage"), OrderFibreCommand.new("foretag", "office")]:
			play.call("does", h, command)
	var from: int = int(h.get_state()["firm"]["day"])
	while int(h.get_state()["firm"]["day"]) < from + 365:
		play.call("end_day", h)
	var firm: Dictionary = h.get_state()["firm"]
	print("\n%d kr, owed %d kr, paid by the %s, %s" % [start[0], start[1], contract, "with the office" if rents else "without the office"])
	for month: Dictionary in (firm["months"] as Array).slice(-13):
		print("  %-10s in %6d  out %6d  left %6d" % [month["month"], month["in"], month["out"], int(month["in"]) - int(month["out"])])
	print("  after a year %d kr, owed to Jocke %d kr" % [firm["money"], firm["loan"]])
	for failure: String in play.get("failures"):
		print("  >>>>>> " + failure)
	return (play.get("failures") as PackedStringArray).is_empty()
