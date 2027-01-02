extends SceneTree
## Every cable, lead and wire of a place, the ones that hang there from the start and the ones the player lays: nothing goes
## through a thing or a wall, nothing lies on a mouse or a keyboard, nothing ends in the air or on a bare surface, and no two cut across each other.
##
##   godot --headless --audio-driver Dummy --path . --script res://tests/cable_clear.gd -- room=saw [part=still|laid] [show=20] [only=Vga]
##
## Rooms: saw, hut, post, hall, yard, clinic, cupboard, treatment, office, garage, bedroom, school, roof, sippbacken, barometerboden, track. How a cable is followed is in cable_follow.gd.

const Follow := preload("res://tests/cable_follow.gd")
const Rooms := preload("res://tests/cable_rooms.gd")

var _args: Dictionary[String, String] = {}
var _room: Node3D
var _follow: Follow
var _rooms: Rooms
var _bad: int = 0
var _seen: int = 0
var _said: Dictionary[String, bool] = {}
var _cable: CableView


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		_args[arg.get_slice("=", 0)] = arg.get_slice("=", 1)
	_run.call_deferred()


func _run() -> void:
	_rooms = Rooms.new()
	var which: String = _args.get("room", "saw")
	_room = _rooms.open(which, root)
	await process_frame
	await process_frame
	_follow = Follow.new()
	_follow.region = _rooms.region
	# The game looks round when a place is entered. Without it a lead does not know what hangs on the wall under it.
	CableMath.look_round(_room)
	var part: String = _args.get("part", "")
	for state: Array in _rooms.states():
		(state[1] as Callable).call()
		await process_frame
		_follow.take_in(_room)
		if part != "laid":
			_still(str(state[0]))
		if part != "still":
			_laid(str(state[0]))
	print("CABLE_CLEAR room=%s followed=%d faults=%d" % [which, _seen, _bad])
	quit(1 if _bad > 0 or _seen == 0 else 0)


func _tell(state: String, cable: String, words: String) -> void:
	# What is there in every state is said once.
	var key: String = cable + words
	if _said.has(key):
		return
	_said[key] = true
	_bad += 1
	print("FAIL  [%s] %s %s" % [state, cable, words])


## Is the end of a cable where another piece of it goes on: at the end of another one, or where the one hangs that the player moves?
func _goes_on(at: Vector3, called: String, lines: Array[Array]) -> bool:
	for line: Array in lines:
		var path: PackedVector3Array = line[1]
		if line[0] != called and minf(path[0].distance_to(at), path[path.size() - 1].distance_to(at)) < 0.006:
			return true
	var places: Node = _room.get_node_or_null("Places")
	if places != null:
		for mark: Node in places.get_children():
			if (str(mark.name).begins_with("Yard") or str(mark.name).begins_with("Fibre")) and (mark as Node3D).global_position.distance_to(at) < 0.004:
				return true
	return false


func _still(state: String) -> void:
	var lines: Array[Array] = []    # [name, path, radius]
	var wrong: Array[Array] = []    # [name, where it ends, what is wrong there]
	for run: Node in _room.find_children("*", "MeshInstance3D", true, false):
		if not run is CableRun or not (run as CableRun).is_visible_in_tree() or (run as CableRun).points.size() < 2:
			continue
		var path: PackedVector3Array = Follow.line_of(run)
		if not _rooms.is_here(path):
			continue
		var called: String = "%s/%s" % [run.get_parent().name, run.name]
		_seen += 1
		var ends: Array = [null, null]
		for end: int in 2:
			var found: Array = _follow.end_at(path[0 if end == 0 else path.size() - 1], (run as CableRun).radius)
			ends[end] = found[0]
			if found[1] != "" and not (run.get_meta("loose_ends", []) as Array).has(end):
				wrong.append([called, path[0 if end == 0 else path.size() - 1], found[1]])
		_say_through(state, called, _follow.through(path, (run as CableRun).radius, ends))
		lines.append([called, path, (run as CableRun).radius])
	for node: Node in _room.find_children("*", "Node3D", true, false):
		if not (node as Node3D).is_visible_in_tree():
			continue
		for lead: Array in Follow.written_in(node):
			if not _rooms.is_here(lead[1]):
				continue
			var called: String = "%s/%s" % [node.name, lead[0]]
			_seen += 1
			var ends: Array = [null, null]
			for end: int in 2:
				var held: String = str((lead[3] as Array)[end])
				var tip: Vector3 = (lead[1] as PackedVector3Array)[0 if end == 0 else (lead[1] as PackedVector3Array).size() - 1]
				if held.begins_with("the wall") and not _follow.is_at_a_hole(tip):
					wrong.append([called, tip, "goes into %s without a hole at %.3v" % [held, tip]])
				if held == "":
					var found: Array = _follow.end_at((lead[1] as PackedVector3Array)[0 if end == 0 else (lead[1] as PackedVector3Array).size() - 1], lead[2])
					ends[end] = found[0]
					if found[1] != "":
						var path: PackedVector3Array = lead[1]
						wrong.append([called, path[0 if end == 0 else path.size() - 1], found[1]])
			_say_through(state, called, _follow.through(_inner(lead[1], lead[3]), lead[2], ends))
			lines.append([called, lead[1], lead[2]])
	for end: Array in wrong:
		if str(end[2]).contains("no plug") or not _goes_on(end[1], end[0], lines):
			_tell(state, end[0], end[2])
	for i: int in lines.size():
		for j: int in range(i + 1, lines.size()):
			var where: String = Follow.cut_across(lines[i][1], lines[i][2], lines[j][1], lines[j][2])
			if where != "":
				_tell(state, lines[i][0], "cuts across %s at %s" % [lines[j][0], where])
	for words: String in _follow.loose_plugs():
		_tell(state, "", words)


## A cable that is part of a model has a flat end inside what holds it.
func _inner(path: PackedVector3Array, held: Array) -> PackedVector3Array:
	# Tape, and the lid of a duct, lie over the last of a cable.
	var flat: float = 0.030 if str(held[1]).begins_with("under") else 0.006
	var from: int = 0
	var to: int = path.size() - 1
	while from < to - 2 and path[from].distance_to(path[0]) < 0.006:
		from += 1
	while to > from + 2 and path[to].distance_to(path[path.size() - 1]) < flat:
		to -= 1
	return path.slice(from, to + 1)


func _say_through(state: String, called: String, hits: Dictionary) -> void:
	for thing: String in hits:
		_tell(state, called, "goes through %s for %.0f mm, from %.3v to %.3v" % [thing, float(hits[thing][1]) * 1000.0, hits[thing][0], hits[thing][2]])


## The ones the player lays, between any two sockets, and the ones that come out of a wall.
func _laid(state: String) -> void:
	CableMath.surfaces.assign(_room.get_meta("cable_surfaces", []) as Array)
	CableMath.holes.assign(_room.get_meta("cable_holes", []) as Array)
	CableMath.gates.assign(_room.get_meta("cable_gates", []) as Array)
	CableMath.look_round(_room)
	_rooms.before_laying()
	if _cable == null:
		_cable = CableView.new()
		root.add_child(_cable)
		_cable.set_process(false)
	var sums: Dictionary[String, PackedStringArray] = {}
	var count: int = 0
	for way: Dictionary in _rooms.ways():
		if _args.has("only") and not str(way["name"]).contains(_args["only"]):
			continue
		count += 1
		_cable.use_plug(way.get("plug", CableView.PLUG_SCENE))
		_cable.radius = way.get("radius", CableView.RADIUS)
		# As the game dresses it: a fibre does not hang the way a copper cable does.
		_cable.falls = way.get("falls", false)
		var own: Array = [null, null]
		for end: int in 2:
			if way["bare"] == end:
				_cable.run_out_of(end, way["ends"][end])
			else:
				_cable.seat(end, way["ends"][end], false)
			own[end] = way["in"][end]
		# Hanging still, and as it is the moment it is let go.
		for slack: float in [0.16, 0.02]:
			_cable.set("_slack", slack)
			_cable.set("_slack_goal", slack)
			_cable.set("_slack_speed", 0.0)
			_cable.set("_dirty", true)
			_cable._process(0.0)
			var path: PackedVector3Array = CableRun.smooth_path(_cable.path(), 0.02)
			var hits: Dictionary = _follow.through(path, _cable.radius, own)
			if _args.has("print") and (_args["print"] == "1" or not hits.is_empty()):
				print("PATH %s [%s] slack %.2f hits %s" % [way["name"], state, slack, hits.keys()])
				for p: Vector3 in _cable.path():
					print("   P %.3v" % p)
			var lies: Dictionary = _follow.lies_on(path, _cable.radius, own)
			for thing: String in lies:
				var words: String = "%s, on top of %s" % [way["kind"], thing]
				if not sums.has(words):
					sums[words] = PackedStringArray()
				var spot: String = "%s at %.2v" % [way["name"], lies[thing][0]]
				if not sums[words].has(spot):
					sums[words].append(spot)
			# The plugs are followed too, from just outside their sockets.
			for end: int in 2:
				if way["bare"] == end:
					continue
				var mouth: Transform3D = way["ends"][end]
				var out: Vector3 = path[0 if end == 0 else path.size() - 1]
				hits.merge(_follow.through(PackedVector3Array([mouth.origin + mouth.basis.z.normalized() * 0.004, out]), 0.0035))
			for thing: String in hits:
				var key: String = "%s, through %s" % [way["kind"], thing]
				if not sums.has(key):
					sums[key] = PackedStringArray()
				var where: String = "%s at %.2v" % [way["name"], hits[thing][0]]
				if not sums[key].has(where):
					sums[key].append(where)
	_seen += count
	for key: String in sums:
		_tell(state, key, ": %d  (%s)" % [sums[key].size(), ", ".join(sums[key].slice(0, int(_args.get("show", "4"))))])
	print("      [%s] %d laid" % [state, count])
