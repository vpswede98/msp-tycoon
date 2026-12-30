extends "res://tests/screen_test.gd"
## Pictures of the auction's papers by themselves, with real states: the catalogue open and turned over, the slip in the hand, and the bill.
##
##   godot --path . --script res://tests/auction_paper_pictures.gd -- <folder for pictures> 1920x1080

var window_size := Vector2i(1920, 1080)
var out: String = ""


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	out = args[0]
	if args.size() > 1:
		window_size = Vector2i(int(args[1].get_slice("x", 0)), int(args[1].get_slice("x", 1)))
	root.size = window_size
	_run.call_deferred()


func _run() -> void:
	var back := ColorRect.new()
	back.color = Color("6f7a7c")
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(back)
	var layer := Control.new()
	layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(layer)
	var hud := Hud.new()
	layer.add_child(hud)
	var case: RefCounted = (load("res://tests/case_auction.gd") as GDScript).new()
	var sheet := CatalogueSheet.new()
	var u: float = minf(float(window_size.y), float(window_size.x) * 9.0 / 16.0) / 1080.0
	sheet.scale = Vector2.ONE * u
	layer.add_child(sheet)
	await _sheet_at(sheet, case.call("at", "told"), "open", "told")
	await _sheet_at(sheet, case.call("at", "selling"), "open", "found")
	await _sheet_at(sheet, case.call("at", "selling"), "back", "back")
	await _sheet_at(sheet, case.call("at", "yard"), "back", "sold")
	var its: Dictionary = (case.call("at", "selling") as GameHost).get_state()["firm"]["auction"]
	var slip := CatalogueSlip.new(hud)
	layer.add_child(slip)
	slip.show_found(its["lots"][1], str(its["lots"][1]["found"][1]["text"]), true, 9.0)
	hud.speak("Jocke", "They're a pair. You put one on each roof, point them at each other, and then you have a network between two houses without a cable.", 20.0)
	await _wait(5.0)
	await _snap("slip_found")
	var play: Dictionary = Auction.words()["play"]
	var bid: Dictionary = {"text": "850 kr, the blue jacket", "limit": "my highest price: 900 kr", "past": false, "hand": "Raise your hand: 900 kr", "let_go": "Let it go", "can_hand": true, "can_let_go": true}
	slip.show_bid(its["lots"][0], bid)
	await _wait(1.0)
	await _snap("slip_bid")
	bid = bid.duplicate()
	bid["past"] = true
	bid["text"] = str(play["now"]["you"]).format({"kr": "1 000 kr"})
	bid["can_let_go"] = false
	slip.show_bid(its["lots"][0], bid)
	await _wait(1.2)
	await _snap("slip_past")
	quit(0)


func _sheet_at(sheet: CatalogueSheet, h: GameHost, side: String, called: String) -> void:
	sheet.show_catalogue(h.get_state(), side)
	await _wait(0.7)
	await _snap(called)
	sheet.close_sheet()
	await _wait(0.2)


func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func _snap(called: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg(out.path_join(called + ".jpg"), 0.85)
	print("        picture ", called)
