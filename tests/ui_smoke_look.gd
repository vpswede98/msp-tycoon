extends "res://tests/screen_test.gd"
## The slips that explain the papers on the screen, in every shape of screen: whole on the
## screen, and never over the paper they are about.
##   godot --headless --path . --script res://tests/ui_smoke_look.gd

const SIZES: Array[Vector2i] = [Vector2i(1920, 1080), Vector2i(3440, 1440), Vector2i(3840, 2160), Vector2i(1280, 800), Vector2i(1280, 1024)]

var _checks: int = 0
var _failed: int = 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var friend: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/friend.json"))
	var looks: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/first_look.json"))
	var words: Dictionary = friend["steps"]["address_pc1"]
	for view: Vector2i in SIZES:
		root.size = view
		var hud := Hud.new()
		root.add_child(hud)
		var look := FirstLook.new()
		root.add_child(look)
		for side: bool in [false, true]:
			hud.set_side(side)
			hud.set_step(words["task"], words["where"], "F1: Jocke says it again")
			hud.set_facts(PackedStringArray(["Jocke  192.168.1.20\nmask  255.255.255.0", "me  192.168.1. and\na number of my own,\n1 to 254, not 20"]), {})
			hud.speak("Jocke", words["say"], 60.0)
			hud.set("_said", 10000.0)
			await create_timer(0.4).timeout
			for which: String in ["jocke", "step", "note"]:
				var label: String = "%s %s %s" % [view, "seated" if side else "walking", which]
				var about: Control = hud.paper(which)
				if which == "note" and about == null and side:
					# No room beside his line. It is explained when the line has gone.
					hud.clear_speech()
					await process_frame
					about = hud.paper(which)
				_check(about != null, label + ": it is there")
				if about == null:
					continue
				look.open(about, looks[which]["title"], str(looks[which]["text"]) + "\n\n" + str(looks[which].get("marks", "")), looks["go_on"])
				await process_frame
				await process_frame
				var slip: Rect2 = look.slip_rect()
				_check(root.get_visible_rect().encloses(slip), "%s: the slip is on the screen: %s" % [label, slip])
				_check(not slip.intersects(Rect2(about.position, about.size)), "%s: the slip is not over it: %s %s" % [label, slip, about.position])
				_check(slip.size.x > 200.0 and slip.size.y > 100.0, "%s: it has a size: %s" % [label, slip])
				look.close()
		hud.queue_free()
		look.queue_free()
		await process_frame
	print("UI_LOOK_OK checks=%d" % _checks if _failed == 0 else "UI_LOOK_FAILED %d of %d" % [_failed, _checks])
	quit(0 if _failed == 0 else 1)


func _check(ok: bool, what: String) -> void:
	_checks += 1
	if not ok:
		_failed += 1
		print("  FAILED  ", what)
