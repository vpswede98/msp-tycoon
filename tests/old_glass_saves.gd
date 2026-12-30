extends SceneTree
## Loads saves from before the fibre was put up by hand, and follows what is asked for until the work can be shown.
##
##   godot --headless --audio-driver Dummy --path . --script res://tests/old_glass_saves.gd -- <save> [<save> ...]


func _initialize() -> void:
	var bad: int = 0
	for path: String in OS.get_cmdline_user_args():
		OutWork.forced = 1
		MillWork.forced = 1
		var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path)) as Dictionary
		var version: int = int(data["version"])
		var h := GameHost.new()
		var loads: bool = h.load_save(SaveFile.migrate(data))
		if not loads:
			bad += 1
			print("OLD_SAVE %s FAIL does not load" % path.get_file())
			continue
		var before: Dictionary = h.get_state()["firm"]["mill"]
		if not before.has("mended"):
			print("OLD_SAVE %s ok version %d: %s, the sawmill is not on the map yet" % [path.get_file(), version, Guide.step(h.get_state())])
			continue
		var was: String = "%s, %s, mended %s" % [Guide.step(h.get_state()), JSON.stringify(before["glass"]), before["mended"]]
		var again := GameHost.new()
		var twice: bool = again.load_save(JSON.parse_string(JSON.stringify(h.to_save())) as Dictionary)
		var path_taken: PackedStringArray = _follow(h) if str(h.get_state()["place"]["at"]) == "mill" and not bool(before["mended"]) and (bool(before["glass"]["open"]) or Guide.step(h.get_state()) == "mill_fibre_box") else PackedStringArray(["nothing to do"])
		var good: bool = twice and (bool(h.get_state()["firm"]["mill"]["mended"]) or path_taken[0] == "nothing to do")
		bad += 0 if good else 1
		print("OLD_SAVE %s %s version %d: %s\n    then %s" % [path.get_file(), "ok" if good else "FAIL", version, was, ", ".join(path_taken)])
	quit(1 if bad > 0 else 0)


## Does what the step says, with the shortest hands there are.
func _follow(h: GameHost) -> PackedStringArray:
	var case: RefCounted = (load("res://tests/case_sawmill.gd") as GDScript).new()
	var out: PackedStringArray = []
	for turn: int in 14:
		var step: String = Guide.step(h.get_state())
		out.append(step)
		var glass: Dictionary = h.get_state()["firm"]["mill"]["glass"]
		match step:
			"mill_fibre_box":
				case.call("does", h, PlaceDeviceCommand.new(int(case.call("order_of", h, "fibre_set"))))
			"mill_fibre_walls", "mill_fibre_power":
				for side: String in MillGlass.SIDES:
					var box: Dictionary = glass["boxes"][MillGlass.BOX_OF[side]]
					if str(box["wall"]) == "":
						case.call("wall_box", h, side)
					elif not bool(box["power"]):
						case.call("does", h, BoxLeadCommand.new(MillGlass.BOX_OF[side]))
			"mill_fibre_run":
				for side: String in MillGlass.SIDES:
					if str(glass["ends"][side]) == "":
						case.call("bring_in", h, side)
			"mill_fibre_join":
				for side: String in MillGlass.SIDES:
					if not str(glass["ends"][side]).contains("/"):
						h.submit(FibreEndCommand.new(side, MillGlass.BOX_OF[side] + "/fibre"))
				if int(case.call("cable_in", h, "m_saw/eth0")) >= 0:
					h.submit(DisconnectCableCommand.new(int(case.call("cable_in", h, "m_saw/eth0")), "m_saw/eth0"))
				h.submit(YardPlugCommand.new("saw", ""))
				h.submit(YardPlugCommand.new("office", ""))
				if int(case.call("cable_in", h, "m_fo/lan")) < 0:
					h.submit(ConnectCableCommand.new("m_office/6", "m_fo/lan"))
				h.submit(ConnectCableCommand.new("m_fs/lan", "m_saw/eth0"))
			_:
				break
	out.append_array(case.get("failures") as PackedStringArray)
	return out
