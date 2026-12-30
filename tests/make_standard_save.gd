extends SceneTree
## Writes a save where the paper with how we do it lies on the desk in our office, from any later save of chapter 2 in which that office has
## its desk. The save it begins from is only read. "data/site_work.json" need not say that it is open: this save carries that itself.
##
##   godot --headless --path . --script res://tests/make_standard_save.gd -- <save to begin from> <save to write>


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var h := GameHost.new(3)
	h.load_save(SaveFile.migrate(JSON.parse_string(FileAccess.get_file_as_string(args[0])) as Dictionary))
	var at: String = h.get_state()["place"]["at"]
	if at != OutWork.OFFICE:
		print("driving there: ", h.submit(GoCommand.new(OutWork.OFFICE)))
	StandardRun.begin(h._sim, true)
	var written: bool = SaveFile.write(h.to_save(), args[1])
	# Read back the way the game reads it.
	var again := GameHost.new(3)
	again.load_save(SaveFile.migrate(JSON.parse_string(FileAccess.get_file_as_string(args[1])) as Dictionary))
	var state: Dictionary = again.get_state()
	var ok: bool = written and state["firm"].has("standard") and str(state["place"]["at"]) == OutWork.OFFICE and str(state["firm"]["office"]["desk"]) != ""
	print("STANDARD_SAVE %s day=%d at=%s money=%d" % ["written" if ok else "FAILED", int(state["firm"]["day"]), state["place"]["at"], int(state["firm"]["money"])])
	quit(0 if ok else 1)
