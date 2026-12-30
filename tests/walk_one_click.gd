extends "res://tests/walk_office.gd"
## One click on something a step away goes up to it and opens it. Tried on everything that opens, in every place that is named, from played saves.
## A socket gets one click for the way there and nothing is pulled out. A double click opens one thing, and a key on the way takes it back.
##
## godot --audio-driver Dummy --path . --script res://tests/walk_one_click.gd -- <folder> 1920x1080 clicks <places, such as garage,office> <save.json>

const ALL_ROUND := 16


func _run() -> void:
	await wait(0.3)
	await stop_game()
	OutWork.forced = 1
	MillWork.forced = 1
	Errands.forced = 1
	var args: PackedStringArray = OS.get_cmdline_user_args()
	SaveFile.write(SaveFile.migrate(JSON.parse_string(FileAccess.get_file_as_string(args[-1])) as Dictionary), SAVE)
	shot_number = 1
	await start_game()
	await until(func() -> bool: return not bool(game.get("_day_busy")), 15.0)
	await wait(2.0)
	for where: String in args[-2].split(","):
		if str(state()["place"]["at"]) != where:
			await drive_to(where)
		await wait(1.5)
		await _everything_in(where)
	print("WALK_ONE_CLICK passed=%d failed=%d" % [passed, failed])
	await stop_game()
	DirAccess.remove_absolute(GameSettings.path)
	clean_up()
	quit(1 if failed > 0 else 0)


func _everything_in(where: String) -> void:
	var tried: Dictionary = {}
	var doubled: bool = false
	var given_up: bool = false
	for node: Node in get_nodes_in_group("interactable"):
		if not is_instance_valid(node):
			continue
		var spot := node as Interactable
		var opens: bool = GarageGame.OPENS.has(spot.kind) and not (spot.kind == "thing" and GarageGame.WORKED_WITH.has(spot.target))
		if not spot.enabled or not spot.is_visible_in_tree() or int(tried.get(spot.kind, 0)) >= (3 if opens else 1) or (not opens and spot.kind != "port"):
			continue
		if not await _a_step_away(spot, opens):
			print("  --    %s: no place to stand a step from %s %s" % [where, spot.kind, spot.target])
			continue
		tried[spot.kind] = int(tried.get(spot.kind, 0)) + 1
		var label: String = "%s: %s %s" % [where, spot.kind, spot.target]
		var said_at_first: String = prompt()
		var from: Vector3 = player.global_position
		if not opens:
			var cables: int = (state()["cables"] as Dictionary).size() if state()["cables"] is Dictionary else (state()["cables"] as Array).size()
			await click_world()
			await wait(1.4)
			check(label + ": only goes up to it", game.get("_held") == null and _cables() == cables, prompt())
			continue
		check(label + ": the dot says what it will do", said_at_first != "Step closer" and said_at_first != "", said_at_first)
		if not given_up and spot.kind in ["pc", "thing", "leave", "gate"]:
			given_up = true
			await click_world()
			await wait(0.12)
			await key(KEY_S, true)
			await wait(0.25)
			await key(KEY_S, false)
			await wait(1.2)
			check(label + ": whoever walks away has changed his mind", not _is_open(), _what_is_open())
			await _shut()
			if not await _a_step_away(spot, opens):
				continue
		var twice: bool = not doubled
		doubled = true
		await click_world()
		if twice:
			await wait(0.16)
			await click_world()
		var before: String = said()
		var opened: bool = await until(func() -> bool: return not player.is_stepping() and (_is_open() or (spot.kind in ["friend", "person", "micke", "cat"] and said() != before)), 3.2)
		check(label + ": one click opens it" + (", and so does a double click" if twice else ""), opened, "[%s] then [%s], went %.2f m" % [said_at_first, prompt(), from.distance_to(player.global_position)])
		if twice:
			var is_it: String = _what_is_open()
			await wait(0.6)
			check(label + ": it stays open", _what_is_open() == is_it, "%s then %s" % [is_it, _what_is_open()])
		if tried[spot.kind] == 1:
			await snap("%s_%s" % [where, spot.kind])
		await _shut()
		if str(state()["place"]["at"]) != where:
			check(label + ": nobody has gone anywhere", false, str(state()["place"]["at"]))
			return


func _cables() -> int:
	return (state()["cables"] as Dictionary).size() if state()["cables"] is Dictionary else (state()["cables"] as Array).size()


## Somewhere on the floor from where it is just out of reach and can be seen.
func _a_step_away(spot: Interactable, opens: bool) -> bool:
	var out: Vector3 = spot.global_basis.z
	var turn: float = atan2(out.x, out.z)
	var space: PhysicsDirectSpaceState3D = player.get_world_3d().direct_space_state
	for i: int in ALL_ROUND:
		var angle: float = turn + (float(i) / 2.0 if i % 2 == 0 else -float(i + 1) / 2.0) * TAU / ALL_ROUND
		var high: float = absf(1.62 - spot.global_position.y)
		var flat: float = sqrt(maxf(0.3, pow(spot.reach + 0.45, 2.0) - high * high))
		var stand: Vector3 = spot.global_position + Vector3(sin(angle), 0, cos(angle)) * flat
		var ask := PhysicsShapeQueryParameters3D.new()
		var body := SphereShape3D.new()
		body.radius = 0.28
		ask.shape = body
		ask.transform = Transform3D(Basis(), Vector3(stand.x, 0.9, stand.z))
		ask.exclude = [player.get_rid()]
		if not space.intersect_shape(ask, 1).is_empty():
			continue
		await look(stand, spot.global_position)
		await wait(0.2)
		if game.call("_what_is_looked_at") == null and game.call("_look_target", GarageGame.NEARLY) == spot and (not opens or bool(game.call("_opens_on_arrival", spot))):
			return true
	return false


func _is_open() -> bool:
	return _what_is_open() != ""


func _what_is_open() -> String:
	if str(game.get("_seated_at")) != "":
		return "seated at " + str(game.get("_seated_at"))
	if (game.get("_places") as Places).talks.sheet.is_open:
		return "a conversation"
	var open: Sheet = game.get("_open_sheet") as Sheet
	return str(open.get_script().resource_path.get_file()) if open != null else ""


func _shut() -> void:
	for turn: int in 6:
		if not _is_open():
			break
		await tap(KEY_ESCAPE)
		await wait(1.0)
	if str(game.get("_seated_at")) != "":
		game.get("_pc").call("_stand_up")
		await wait(1.2)
	await wait(0.5)
