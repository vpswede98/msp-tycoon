extends "res://tests/ui_smoke_places.gd"
## The papers of the new office with everything on them: our own figures with two addresses, the ISP's letter, the
## drawing, the calendar and the list of controls. With a folder it takes pictures of them.
##
##   godot --audio-driver Dummy --path . --script res://tests/office_papers_smoke.gd -- <folder>


func _run() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	_folder = args[0] if args.size() > 0 else ""
	if _folder != "":
		DirAccess.make_dir_recursive_absolute(_folder)
	_view = SubViewport.new()
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(_view)
	_holder = Control.new()
	_view.add_child(_holder)
	await _screen(SIZES[0])
	await _papers()
	print("OFFICE_PAPERS %d checks, %d failed" % [_checks, _failed])
	quit(0 if _failed == 0 else 1)


func _papers() -> void:
	var made: Object = (load("res://tests/test_said_there.gd") as GDScript).new()
	var h: GameHost = made.call("_late") as GameHost
	made.call("_wire", h)
	h.submit(SetExtraAddressCommand.new("o_router", "203.0.113.74"))
	var state: Dictionary = h.get_state()
	var isp: Dictionary = OutWork.read_file("res://data/isp.json")
	var paper: Sheet = (load("res://ui/sheets/paper_sheet.gd") as GDScript).new()
	_holder.add_child(paper)
	var terms: Dictionary = SiteMail.letter(state, isp, "gittan_terms")
	paper.call("show_paper", {"title": terms["heading"], "kind": "hand", "lines": terms["lines"], "own": terms["own"]}, {})
	await _shot(paper, "terms")
	var letter: Dictionary = SiteMail.letter(state, isp, "isp_office")
	paper.call("show_paper", {"title": letter["heading"], "kind": "letter", "lines": letter["lines"]}, {})
	_check(not (paper.get("_own") as Control).visible, "the slip is not under another paper")
	await _shot(paper, "letter")
	paper.queue_free()
	var drawing: Sheet = (load("res://ui/sheets/sketch_sheet.gd") as GDScript).new()
	_holder.add_child(drawing)
	drawing.call("show_sketch", "office", state)
	await _shot(drawing, "drawing")
	drawing.queue_free()
	var calendar: Sheet = (load("res://ui/sheets/calendar_sheet.gd") as GDScript).new()
	_holder.add_child(calendar)
	calendar.call("show_days", state["firm"])
	await _shot(calendar, "calendar")
	calendar.queue_free()
	var menu: Sheet = (load("res://ui/pause_menu.gd") as GDScript).new()
	_holder.add_child(menu)
	menu.call("set_has_drawing", true)
	menu.call("open_menu")
	await _shot(menu, "menu")
	menu.queue_free()
