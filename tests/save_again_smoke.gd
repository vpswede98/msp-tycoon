extends "res://tests/play_through.gd"
## The save is held by another program while the game is on. The player is told once, the game tries again by itself, and says when it worked.
##
##   godot --headless --path . --script res://tests/save_again_smoke.gd

func _run() -> void:
	await wait(0.5)
	await stop_game()
	SaveFile.erase(SAVE)
	var first: GameHost = GameHost.new(2008)
	first.submit(ConnectCableCommand.new("pc1/eth0", "switch/1"))
	check("a save to begin from", SaveFile.write(first.to_save(), SAVE))
	await start_game()
	await until(func() -> bool: return not bool(game.get("_day_busy")), 20.0)
	# Held so that it can be read by others but not moved.
	var held: FileAccess = FileAccess.open(SAVE, FileAccess.READ)
	(game.get("_host") as GameHost).submit(ConnectCableCommand.new("pc2/eth0", "switch/2"))
	game.call("_save")
	check("it cannot be saved now", float(game.get("_save_again_at")) > 0.0)
	var why: String = str(SaveFile.last_error)
	check("the player is told what it is", why.contains("another program") and _on_screen(why), why)
	var tries: int = 0
	var at: float = float(game.get("_save_again_at"))
	var longest: float = 0.0
	var until_time: int = Time.get_ticks_msec() + 14000
	while Time.get_ticks_msec() < until_time:
		var from: int = Time.get_ticks_usec()
		await process_frame
		if float(game.get("_save_again_at")) != at:
			at = float(game.get("_save_again_at"))
			tries += 1
			longest = maxf(longest, float(Time.get_ticks_usec() - from) / 1000.0)
	check("it tries again while it is held", tries >= 2, "%d tries, the longest frame with one %.0f ms" % [tries, longest])
	check("and goes on trying", float(game.get("_save_again_at")) > 0.0)
	held.close()
	held = null
	check("it works by itself when the file is let go", await until(func() -> bool: return float(game.get("_save_again_at")) < 0.0, 12.0))
	check("and nothing is left beside it", not FileAccess.file_exists(SAVE + ".tmp") and not FileAccess.file_exists(SAVE + ".tmp2"))
	check("and the player is told", _on_screen("Saved") or _on_screen("saved"))
	await stop_game()
	var saved: Dictionary = SaveFile.read(SAVE)
	check("both cables are in the save", (saved.get("cables", []) as Array).size() == 2, str(saved.get("cables", [])))
	# Only what never got its name is left. That is a game, and not a new one.
	DirAccess.rename_absolute(SAVE, SAVE + ".tmp")
	DirAccess.remove_absolute(SAVE + ".old")
	await start_game()
	check("it is found when the game starts", (((game.get("_host") as GameHost).get_state()["cables"]) as Array).size() == 2 and bool(game.get("_has_save")))
	await _by_itself()
	await _start_over()
	await _from_a_newer_game()
	print("SAVE_AGAIN passed=%d failed=%d" % [passed, failed])
	SaveFile.erase(SAVE)
	DirAccess.remove_absolute(GameSettings.path)
	clean_up()
	quit(1 if failed > 0 else 0)


## Nobody asks for it, and the game does not end the way it should: what was done is on the disk all the same.
func _by_itself() -> void:
	await until(func() -> bool: return not bool(game.get("_day_busy")) and float(game.get("_save_again_at")) < 0.0, 20.0)
	var h: GameHost = game.get("_host") as GameHost
	h.submit(ConnectCableCommand.new("pc3/eth0", "switch/3"))
	check("not in the same moment", _cables_on_disk() == 2, str(_cables_on_disk()))
	check("but soon after", await until(func() -> bool: return _cables_on_disk() == 3, 4.0), str(_cables_on_disk()))
	# Somebody who never stops for as long as two seconds.
	var from: int = Time.get_ticks_msec()
	h.submit(DisconnectCableCommand.new(int((h.get_state()["cables"] as Array)[-1]["id"])))
	while _cables_on_disk() == 3 and Time.get_ticks_msec() - from < 20000:
		h.submit(SetPcAddressCommand.new("pc1", "192.168.1.%d" % (10 + (Time.get_ticks_msec() / 1000) % 100), "255.255.255.0", ""))
		await wait(1.0)
	check("nor for somebody who never pauses", Time.get_ticks_msec() - from < 14500, "%d ms" % (Time.get_ticks_msec() - from))


func _cables_on_disk() -> int:
	var there: Variant = JSON.parse_string(FileAccess.get_file_as_string(SAVE))
	return ((there as Dictionary)["cables"] as Array).size() if there is Dictionary else -1


## Start over while the save is held: the new game takes its place by itself.
func _start_over() -> void:
	await until(func() -> bool: return not bool(game.get("_day_busy")), 20.0)
	var held: FileAccess = FileAccess.open(SAVE, FileAccess.READ)
	await (game.get("_evenings") as Object).call("_start_over")
	check("started over", (((game.get("_host") as GameHost).get_state()["cables"]) as Array).is_empty())
	held.close()
	held = null
	check("the new game is saved without anybody asking", await until(func() -> bool: return FileAccess.file_exists(SAVE) and float(game.get("_save_again_at")) < 0.0, 12.0))
	await stop_game()
	var saved: Dictionary = SaveFile.read(SAVE)
	check("it is the new one", not saved.is_empty() and (saved["cables"] as Array).is_empty(), str(saved.get("cables", "nothing")))


## The newest save is from a newer game, and the one before it can be used.
func _from_a_newer_game() -> void:
	SaveFile.erase(SAVE)
	var before: GameHost = GameHost.new(2008)
	before.submit(ConnectCableCommand.new("pc1/eth0", "switch/1"))
	SaveFile.write(before.to_save(), SAVE)
	DirAccess.rename_absolute(SAVE, SAVE + ".old")
	var file: FileAccess = FileAccess.open(SAVE, FileAccess.WRITE)
	file.store_string(JSON.stringify({"version": 999, "day": 3}))
	file.close()
	await start_game()
	check("the one before is played", (((game.get("_host") as GameHost).get_state()["cables"]) as Array).size() == 1)
	var shown: String = str(((game.get("_hud") as Hud).get("_line_label") as Label).text)
	check("the player is told what happened and where the file is", shown.contains("newer version") and shown.contains("save_broken.json") and shown.contains("the one before"), shown)
	await stop_game()


func _on_screen(text: String) -> bool:
	return root.find_children("*", "Label", true, false).any(func(label: Node) -> bool: return (label as Label).text.contains(text))
