extends "res://tests/play_through.gd"
## The first minutes of a new game, with the slips that explain what is on the screen.
##   godot --path . --script res://tests/walk_start.gd -- <folder for screenshots> 1920x1080


func _run() -> void:
	shot_number = 1
	await wait(1.5)
	player = game.get_node("Player") as Player
	await press(sheet("_paper_sheet"), "Turn the light on")
	await wait(1.0)
	var slip: FirstLook = game.get("_first_look") as FirstLook
	check("nothing is explained before it is there", not slip.is_open)
	await read_look("jocke")
	check("his line is still there afterwards", said() != "")
	await read_look("step")
	await read_look("marks")
	await wait(1.0)
	check("then the player is left alone", not slip.is_open and player.can_walk and player.can_look)
	var before: Vector3 = player.global_position
	key(KEY_W, true)
	await wait(0.6)
	key(KEY_W, false)
	check("walking works again", player.global_position.distance_to(before) > 0.3)
	# While his line still stands there, F1 gives the short of it. Whoever asks when it has gone hears all of it first.
	await until(func() -> bool: return said() == "", 45.0)
	check("his first line goes away by itself", said() == "", said())
	await tap(KEY_F1)
	await wait(0.4)
	check("F1 says the whole line again", said().contains("the flat box on the bench"), said())
	await tap(KEY_F1)
	await wait(0.4)
	check("and the short of it the time after", said().contains("Back of your PC"), said())
	_host().submit(ConnectCableCommand.new("pc1/eth0", "switch/1"))
	_host().submit(ConnectCableCommand.new("pc2/eth0", "switch/2"))
	await wait(0.3)
	check("the step is the address", step() == "address_pc1", step())
	if mode == "seated":
		await sit("pc1")
		await read_look("note", 40.0)
		check("still at the PC", int(game.get("_mode")) == 1 and not player.can_walk)
		await stand()
	else:
		await read_look("note", 40.0)
	await wait(1.5)
	check("no slip comes twice", not slip.is_open)
	game.call("_save")
	await stop_game()
	await start_game()
	await wait(9.0)
	check("nor after loading the game", not (game.get("_first_look") as FirstLook).is_open)
	print("WALK_START %s passed=%d failed=%d" % [mode, passed, failed])
	await stop_game()
	DirAccess.remove_absolute(GameSettings.path)
	clean_up()
	quit(1 if failed > 0 else 0)
