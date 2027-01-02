extends SceneTree
## How long a load of a save and fifty pings in it take, three times each.
##
##   godot --headless --audio-driver Dummy --path . --script res://tests/time_rings.gd -- <save> [<save> ...]


func _initialize() -> void:
	var rings: GDScript = load("res://sim/rings.gd") as GDScript if ResourceLoader.exists("res://sim/rings.gd") else null
	for path: String in OS.get_cmdline_user_args():
		var data: Dictionary = SaveFile.migrate(JSON.parse_string(FileAccess.get_file_as_string(path)) as Dictionary)
		for on: int in [0, 1] if rings != null else [0]:
			if rings != null:
				rings.set("forced", on)
			var loads := PackedStringArray()
			var pings := PackedStringArray()
			var states := PackedStringArray()
			for turn: int in 3:
				var h := GameHost.new()
				var from: int = Time.get_ticks_usec()
				if not h.load_save(data.duplicate(true)):
					print("%s does not load" % path)
					quit(1)
					return
				loads.append("%.0f" % ((Time.get_ticks_usec() - from) / 1000.0))
				from = Time.get_ticks_usec()
				for i: int in 50:
					h._sim.ping("pc1", Ip.parse("198.51.100.53" if i % 2 == 0 else "192.168.1.1"))
				pings.append("%.0f" % ((Time.get_ticks_usec() - from) / 1000.0))
				from = Time.get_ticks_usec()
				h.get_state()
				states.append("%.0f" % ((Time.get_ticks_usec() - from) / 1000.0))
			print("%s, rule %s: load %s ms, fifty pings %s ms, state %s ms" % [path.get_file(), "on" if on == 1 else "off", "/".join(loads), "/".join(pings), "/".join(states)])
	quit(0)
