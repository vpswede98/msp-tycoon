extends SceneTree
## Pictures of the envelopes and of our letter from close by: the back shut, half open and open, the inside of the flap, and a letter with its fold.
##   godot --path . --script res://tests/look_envelope.gd -- <folder for pictures>


func _init() -> void:
	_run()


func _run() -> void:
	var folder: String = OS.get_cmdline_user_args()[0]
	root.size = Vector2i(1920, 1080)
	var world := WorldEnvironment.new()
	world.environment = Environment.new()
	world.environment.background_mode = Environment.BG_COLOR
	world.environment.background_color = Color("4a4238")
	world.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	world.environment.ambient_light_color = Color("d9cdb8")
	world.environment.ambient_light_energy = 0.35
	world.environment.tonemap_mode = Environment.TONE_MAPPER_AGX
	root.add_child(world)
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(-0.42, 0.34, 0.30)
	lamp.light_color = Color("ffe2b8")
	lamp.light_energy = 1.1
	lamp.omni_range = 2.0
	lamp.shadow_enabled = true
	lamp.shadow_bias = 0.005
	root.add_child(lamp)
	var eye := Camera3D.new()
	eye.position = Vector3(0, 0.0, 0.62)
	eye.fov = 45.0
	root.add_child(eye)
	var white := Color("efece2")
	var words: Dictionary = {"from": "Lada Data", "date": "Monday 19 January", "head": "What it costs", "lines": ["A line on it."], "figures": [["Paid once", "14 000 kr"]], "to": "Lada Data", "posted": "2.1.09"}
	var at: float = -0.36
	for pair: Array in [["our", 0.0], ["our", 0.55], ["our", 1.0]]:
		var envelope := EnvelopeView.make(Vector2(0.229, 0.162), SpringDrawing.make("our_front", SpringDrawing.C5, words, white), SpringDrawing.make("our_back", SpringDrawing.C5, words, white), white)
		root.add_child(envelope)
		envelope.position = Vector3(at, -0.02, 0)
		envelope.rotation = Vector3(-0.16, PI + 0.10, 0)
		envelope.opened = float(pair[1])
		at += 0.255
	var letter := DrawnPaper.make(Vector2(0.21, 0.297), SpringDrawing.make("offer", SpringDrawing.A4, words, Color("f4f2ea")), null, true, Color("f4f2ea"))
	root.add_child(letter)
	letter.position = Vector3(at - 0.005, 0, 0)
	letter.fold = 0.06
	for i: int in 40:
		await process_frame
	await create_timer(1.0).timeout
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(folder + "/envelope.png")
	print("LOOK done")
	quit()
