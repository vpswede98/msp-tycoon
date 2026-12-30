class_name TraceRoom
extends GamePart
## The last ping or connection, shown in the room: the lights along the cables, the tags where it
## stopped, and the slip of paper on the bench.

const FLAG_SCENE := "res://assets/models/ping_marker.glb"
const FLAG_SECONDS := 10.0


## A connection leaves a trace on the bench like a ping does.
func _keep_trace(reply: Dictionary, device_id: String) -> void:
	if reply.has("connect"):
		_game._last_ping = reply["connect"]
		_note_trace(device_id)


## The slip of paper on the bench with the last result.
func _note_trace(device_id: String) -> void:
	_game._trace_paper.visible = true
	var summary: Label3D = _game._trace_paper.get_node_or_null("Summary") as Label3D
	if summary != null:
		var asked: String = str(_game._last_ping["name"]) if str(_game._last_ping.get("name", "")) != "" else str(_game._last_ping["target"])
		var sender: String = DeviceNames.in_text(str(_state["devices"][device_id]["name"])) if (_state["devices"] as Dictionary).has(device_id) else str(_game._last_ping["forward"][0]["name"])
		var what: String = "port %d on" % int(_game._last_ping["port"]) if int(_game._last_ping.get("port", 0)) > 0 else "ping"
		summary.text = "%s %s\nfrom %s\n\n%s" % [what, asked, sender, _game._last_ping["title"]]


func _cable_paths(start_device: String, cable_ids: Array) -> Array[PackedVector3Array]:
	var paths: Array[PackedVector3Array] = []
	var current: String = start_device
	for raw_id: Variant in cable_ids:
		var view: CableView = _game._cables.get(int(raw_id))
		if view == null:
			continue
		var points: PackedVector3Array = view.path()
		var a_device: String = view.port_a.get_slice("/", 0)
		var b_device: String = view.port_b.get_slice("/", 0)
		if a_device != current:
			points.reverse()
			current = a_device
		else:
			current = b_device
		paths.append(points)
		for port_id: String in [view.port_a, view.port_b]:
			if _devices.has(port_id.get_slice("/", 0)):
				_devices[port_id.get_slice("/", 0)].flash(port_id.get_slice("/", 1), 0.5)
	return paths


## One question and its answer, for a ping with a count.
func show_once(ping: Dictionary) -> void:
	await _show_ping_in_room(ping, 1)


func _show_ping_in_room(ping: Dictionary, times: int = 4) -> void:
	var ok: bool = ping["code"] == "OK"
	# What comes from the internet comes into the room at the fibre box.
	var start: String = str(ping["from"]) if _is_in_room(str(ping["from"])) else _way_in()
	var forward: Array[PackedVector3Array] = _cable_paths(start, ping.get("cables_forward", []))
	var rounds: int = times if ok else 1
	for i: int in rounds:
		var out := PacketRunner.new()
		_game.add_child(out)
		out.run(forward, false, not ok, 0.40)
		if ok:
			await out.arrived
			var back_start: String = _last_device(start, ping.get("cables_forward", []))
			var back: Array[PackedVector3Array] = _cable_paths(back_start, ping.get("cables_back", []))
			var home := PacketRunner.new()
			_game.add_child(home)
			home.run(back, true, false, 0.40)
			await _game.get_tree().create_timer(PcScreen.PING_STEP - 0.42).timeout
		else:
			if not forward.is_empty():
				await out.arrived
			_plant_flags(ping)


## A device that belongs to the room that is shown.
func _is_in_room(id: String) -> bool:
	var play: PlacePlay = _game._places.play()
	return _devices.has(id) if play == null else play.owns(id)


## Where the internet comes into the room.
func _way_in() -> String:
	return "fibre" if _game._places.play() == null else _game._places.play().fibre_box()


func _last_device(start_device: String, cable_ids: Array) -> String:
	var current: String = start_device
	for raw_id: Variant in cable_ids:
		var view: CableView = _game._cables.get(int(raw_id))
		if view == null:
			continue
		var a_device: String = view.port_a.get_slice("/", 0)
		current = view.port_b.get_slice("/", 0) if a_device == current else a_device
	return current


## What in the garage shows where a ping or a connection stopped. Out on the internet the
## fibre box is the door to it. A name that is wrong is not wrong anywhere in here.
func _flag_devices(ping: Dictionary) -> PackedStringArray:
	var out := PackedStringArray()
	if str(ping.get("code", "OK")) in ["OK", "NAME_POINTS_ELSEWHERE", "NAME_NOT_FOUND"]:
		return out
	var found: Array = ping.get("dup_devices", [])
	if found.is_empty():
		var port_device: String = str(ping.get("fail_port", "")).get_slice("/", 0)
		found = [port_device if _is_in_room(port_device) else str(ping.get("fail_device", ""))]
	for raw: Variant in found:
		var id: String = str(raw)
		if id == "":
			continue
		if not _is_in_room(id):
			id = GarageGame.SERVER if id.begins_with("vm") and _game._places.is_garage() else _way_in()
		if _devices[id].is_visible_in_tree() and not out.has(id):
			out.append(id)
	return out


## Where it stopped, in words. When that was in another place than this one, the place is named: the tag hangs on
## the box the cable from there comes in through, and that one has done nothing.
func _title(ping: Dictionary) -> String:
	var title: String = str(ping.get("title", ""))
	var id: String = str(ping.get("fail_port", "")).get_slice("/", 0)
	if id == "" or not (_state["devices"] as Dictionary).has(id):
		id = str(ping.get("fail_device", ""))
	if id.begins_with("vm"):
		id = GarageGame.SERVER
	if not (_state["devices"] as Dictionary).has(id) or not (_state["firm"] as Dictionary).has("clinic") or not GuideSites.is_on(_state):
		return title
	var site: String = str(_state["devices"][id].get("site", ""))
	var here: String = str(_state["place"]["at"])
	site = NetworkSim.GARAGE if site == "" else site
	if site == here:
		return title
	return title + "\n" + SiteLines.stopped_in(site, id, str(_state["devices"][id]["name"]))


## The text on a card cut to its size, in the holder where the small one sat.
func _write_flag(flag: Node3D, text: String) -> void:
	const WIDEST := 640.0
	const PIXEL := 0.00036  # to be read from the middle of the floor
	var words := Label3D.new()
	words.text = "X\n" + text
	words.font = _game._hand_font
	words.font_size = 72
	words.pixel_size = PIXEL
	words.modulate = Color("7a0f08")
	words.outline_modulate = words.modulate  # a thick pen
	words.outline_size = 5
	words.line_spacing = -10.0
	words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	words.width = WIDEST
	words.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var size: Vector2 = _game._hand_font.get_multiline_string_size(words.text, HORIZONTAL_ALIGNMENT_CENTER, WIDEST, words.font_size)
	size = (size + Vector2(56, 24)) * PIXEL
	var small: MeshInstance3D = flag.find_child("Card", true, false) as MeshInstance3D
	small.visible = false
	var paper := MeshInstance3D.new()
	paper.name = "Paper"
	var sheet := BoxMesh.new()
	sheet.size = Vector3(size.x, size.y, 0.0008)
	paper.mesh = sheet
	paper.material_override = small.get_active_material(0)
	flag.add_child(paper)
	paper.position = Vector3(0, 0.052 + size.y * 0.5, 0.0009)
	flag.add_child(words)
	words.position = paper.position + Vector3(0, 0, 0.001)


## Mark where a ping stopped. The flags leave after a while.
func _plant_flags(ping: Dictionary) -> void:
	for flag: Node3D in _game._flags:
		if is_instance_valid(flag):
			flag.queue_free()
	_game._flags.clear()
	var fail_port: String = str(ping.get("fail_port", ""))
	for device_id: String in _flag_devices(ping):
		var place: Vector3 = _devices[device_id].flag_position()
		var flag: Node3D = (load(FLAG_SCENE) as PackedScene).instantiate() as Node3D
		_game.add_child(flag)
		flag.global_position = place + Vector3(0, 0.25, 0)
		var facing: Vector3 = _player.global_position - place
		flag.rotation.y = atan2(facing.x, facing.z)
		# The place comes last, when it is a socket with a name of its own.
		var text: String = _title(ping)
		var socket: String = _game._port_label(fail_port).get_slice(", ", 1) if fail_port.begins_with(device_id + "/") and _game._port_label(fail_port).contains(", ") else ""
		if socket != "" and not text.contains(socket):
			text += "\n" + socket
		_write_flag(flag, text)
		_game._flags.append(flag)
		# It drops in and settles, then leaves.
		var tween: Tween = flag.create_tween()
		tween.tween_property(flag, "global_position", place, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tween.tween_interval(FLAG_SECONDS)
		tween.tween_property(flag, "scale", Vector3.ONE * 0.01, 0.2)
		tween.tween_callback(flag.queue_free)
		_sounds.play_at("flag_tick", place, -10.0)


func _on_show_in_room(result: Dictionary) -> void:
	_game._desk._close_sheet()
	if _game._mode == GarageGame.Mode.SEATED:
		_game._pc._stand_up()
	_plant_flags(result)
	var at := PackedStringArray()
	for device_id: String in _flag_devices(result):
		at.append(str({"pc2": "Jocke's PC", "pc1": "your PC"}.get(device_id, DeviceNames.in_text(str(_state["devices"][device_id]["name"])))))
	_hud.say("There's a tag on %s for %d seconds: %s" % [" and ".join(at), int(FLAG_SECONDS), _title(result)], 5.0)
