extends SceneTree
## Pictures of what stage (c3) puts in the rooms: the Bergfors G240 on the garage floor in all four cases, and the start lamp
## in the office window from every place the desk can have. It only looks: no game, no save.
##   godot --audio-driver Dummy --path . --script res://tests/c3_pictures.gd -- out=C:/pictures
## More, all optional:
##   size=1920x1080 (or 3440x1440)   preset=High   only=garage | office
##
## It also says whether somebody who stands in the room can get at both sockets and the button of the server, past
## whatever else is there, and whether the plate of the lamp hides the sign for somebody at the desk.

const NOVEMBER := 302      ## 25 November: the snow has come by the 22nd
const EYES := 1.62
const SQUATS := 0.95
const FOV := 68.0

## name: [the tyres stand there, the shelf is up]
const CASES: Dictionary[String, Array] = {
	"tyres_noshelf": [true, false], "notyres_noshelf": [false, false], "tyres_shelf": [true, true], "notyres_shelf": [false, true],
}
## name: [where one looks from, what at]
const GARAGE_VIEWS: Dictionary[String, Array] = {
	"": [Vector3(0.35, EYES, 1.15), Vector3(-1.50, 0.42, 0.10)],
	"_ports": [Vector3(-1.24, 0.46, 0.16), Vector3(-1.375, 0.26, 0.54)],
	"_front": [Vector3(-0.80, SQUATS, 1.75), Vector3(-1.58, 0.26, 0.95)],
}
## picture: [the place of the desk, the mark in Places where the player sits]
const DESKS: Dictionary[String, Array] = {
	"office_lamp_desk1": ["window", "CameraWindow"], "office_lamp_desk2": ["sink", "CameraSink"], "office_lamp_mirrors": ["mirrors", "CameraMirrors"],
}

var _args: Dictionary[String, String] = {}
var _view: SubViewport
var _camera: Camera3D
var _out: String = ""
var _bad: int = 0
var _taken: int = 0


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		_args[arg.get_slice("=", 0)] = arg.get_slice("=", 1)
	_run.call_deferred()


func _run() -> void:
	root.unfocusable = true
	root.position = Vector2i(-4000, -4000)
	var size: PackedStringArray = _args.get("size", "1920x1080").split("x")
	_view = SubViewport.new()
	_view.size = Vector2i(int(size[0]), int(size[1]))
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(_view)
	_out = _args.get("out", "user://c3")
	DirAccess.make_dir_recursive_absolute(_out)
	var only: String = _args.get("only", "")
	if only != "office":
		await _garage()
	if only != "garage":
		await _office()
	print("C3_PICTURES_%s taken=%d faults=%d" % ["OK" if _bad == 0 else "FAILED", _taken, _bad])
	quit(mini(_bad, 1))


# ---------------------------------------------------------------------------
# The garage

func _garage() -> void:
	# The room without the game in it: the game would open a save.
	var scene: Node3D = (load("res://game/garage/garage.tscn") as PackedScene).instantiate() as Node3D
	scene.set_script(null)
	scene.get_node("Player").free()
	_view.add_child(scene)
	var environment: Environment = (scene.find_children("*", "WorldEnvironment", true, false)[0] as WorldEnvironment).environment
	_new_camera(null, "garage")
	GraphicsPresets.apply(_args.get("preset", "High"), environment, _view)
	var firm: Node3D = scene.get_node("Firm") as Node3D
	for thing: String in ["FibreBox", "Router5", "Switch8", "ExtensionLead", "Server"]:
		(firm.get_node(thing) as Node3D).visible = true
	var old: ServerView = firm.get_node("Server") as ServerView
	var new_one: Server2View = firm.get_node("Server2") as Server2View
	new_one.set_present(true)
	new_one.set_power(true)
	for port: String in ["eth0", "eth1"]:
		new_one.set_link(port, true)
	for case: String in CASES:
		var tyres: bool = CASES[case][0]
		var shelf: bool = CASES[case][1]
		(scene.get_node("Family/TyreStack") as Node3D).visible = tyres
		(firm.get_node("WallShelf") as Node3D).visible = shelf
		# With neither there is nothing for the old one to stand on.
		old.visible = tyres or shelf
		old.show_state(true, true, true)
		old.place("shelf" if shelf and not tyres else "tyres", true)
		if not old.visible:
			for cord: String in ["ServerCord", "ServerCordShelf"]:
				(firm.get_node("ExtensionLead/" + cord) as Node3D).visible = false
		await _frames(40)
		_can_reach(case, new_one)
		for view: String in GARAGE_VIEWS:
			_camera.look_at_from_position(GARAGE_VIEWS[view][0] as Vector3, GARAGE_VIEWS[view][1] as Vector3, Vector3.UP)
			await _take("g240_" + case + view)
	scene.queue_free()
	_camera.queue_free()
	await _frames(3)


## Somebody stands somewhere on the free floor, and sees the socket itself, from its open side and within an arm's length.
func _can_reach(case: String, server: Server2View) -> void:
	var button: Node3D = server.find_child("Power_Button", true, false) as Node3D
	var spots: Dictionary[String, Transform3D] = {"port 1": server.mouth("eth0"), "port 2": server.mouth("eth1"), "the button": button.global_transform}
	for what: String in spots:
		var from: Vector3 = _stand_for(server.get_parent().get_parent() as Node3D, spots[what])
		if from == Vector3.INF:
			_bad += 1
			print("FAIL  [%s] nobody can get at %s" % [case, what])
		else:
			print("ok    [%s] %s from (%.2f, %.2f), %.2f m" % [case, what, from.x, from.z, from.distance_to(spots[what].origin)])
	_ports_come_first(case, server)


## Whoever aims at a socket from behind, standing or crouching, hits that socket: the server itself answers there too, and comes after it.
## Whoever looks at the back beside the sockets is on the back, and whoever looks at the floor in front of it is on nothing.
func _ports_come_first(case: String, server: Server2View) -> void:
	var use := server.get_node("UseServer") as Interactable
	for port_name: String in server.port_names:
		var port := server.get_node("Port_" + port_name) as Interactable
		var other := server.get_node("Port_" + ("eth1" if port_name == "eth0" else "eth0")) as Interactable
		var wrong: int = 0
		var tried: int = 0
		for height: float in [1.62, 0.95]:
			for back: float in [0.5, 0.9, 1.3]:
				for side: float in [-0.6, 0.0, 0.6]:
					var eyes: Vector3 = port.global_position + port.global_basis.z * back + port.global_basis.x * side
					eyes.y = height
					if eyes.distance_to(port.global_position) > Server2View.PORT_REACH:
						continue
					var way: Vector3 = (port.global_position - eyes).normalized()
					var score: float = port.pick_score(eyes, way)
					var beside: float = other.pick_score(eyes, way)
					tried += 1
					var itself: float = use.pick_score(eyes, way)
					if score < 0.0 or (itself >= 0.0 and itself <= score) or not server.is_on_the_back(eyes, way) or (beside >= 0.0 and beside <= score):
						wrong += 1
		if wrong > 0 or tried == 0:
			_bad += 1
		print("%s [%s] %s is hit from behind, %d of %d" % ["FAIL " if wrong > 0 or tried == 0 else "ok   ", case, port_name, tried - wrong, tried])
	var front: Vector3 = server.global_transform * Vector3(0.10, EYES, 1.20)
	for spot: Array in [["the case", Vector3(0, 0.25, 0.30), true], ["the floor in front of it", Vector3(0, 0.0, 0.62), false], ["the floor beside it", Vector3(0.45, 0.0, 0.1), false]]:
		var is_hit: bool = use.pick_score(front, (server.global_transform * (spot[1] as Vector3) - front).normalized()) >= 0.0
		if is_hit != bool(spot[2]):
			_bad += 1
		print("%s [%s] %s %s" % ["ok   " if is_hit == bool(spot[2]) else "FAIL ", case, spot[0], "is the server" if is_hit else "is nothing"])


func _stand_for(room: Node3D, spot: Transform3D) -> Vector3:
	var space: PhysicsDirectSpaceState3D = room.get_world_3d().direct_space_state
	var body := CapsuleShape3D.new()
	body.radius = 0.24
	body.height = 1.7
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = body
	var best := Vector3.INF
	for ix: int in 30:
		for iz: int in 24:
			var at := Vector3(-1.7 + 0.1 * ix, 0.0, -0.7 + 0.1 * iz)
			var eyes: Vector3 = at + Vector3(0, EYES, 0)
			if eyes.distance_to(spot.origin) > Server2View.PORT_REACH or (eyes - spot.origin).normalized().dot(spot.basis.z) < 0.10:
				continue
			query.transform = Transform3D(Basis.IDENTITY, at + Vector3(0, 0.88, 0))
			if not space.intersect_shape(query, 1).is_empty() or _is_covered(room, eyes, spot.origin + spot.basis.z * 0.012):
				continue
			if best == Vector3.INF or eyes.distance_to(spot.origin) < best.distance_to(spot.origin):
				best = eyes
	return best


## Is there anything that is drawn between the eyes and it?
func _is_covered(room: Node3D, eyes: Vector3, at: Vector3) -> bool:
	for node: Node in room.find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		if mesh.mesh == null or not mesh.is_visible_in_tree():
			continue
		var into: Transform3D = mesh.global_transform.affine_inverse()
		var from: Vector3 = into * eyes
		var to: Vector3 = into * at
		if mesh.get_aabb().intersects_segment(from, to) == null:
			continue
		var tris: TriangleMesh = mesh.mesh.generate_triangle_mesh()
		if tris != null and not tris.intersect_segment(from, to).is_empty():
			return true
	return false


# ---------------------------------------------------------------------------
# The office

func _office() -> void:
	var room: OfficeRoom = (load("res://game/places/office.tscn") as PackedScene).instantiate() as OfficeRoom
	_view.add_child(room)
	_new_camera(room.environment, "office")
	GraphicsPresets.apply(_args.get("preset", "High"), room.environment, _view)
	room.set_day(NOVEMBER)
	room.set_mirrors(false)
	room.set_to_let(false)
	room.set_open(true)
	room.set_furniture(true)
	# In the game these are only there when somebody has brought them.
	for thing: String in ["BarbroPc", "BarbroLid"]:
		(room.get_node("Firm/" + thing) as Node3D).visible = false
	(room.get_node("Papers/SignPaper") as Node3D).visible = false
	for place: String in OfficeRoom.DESK_PLACES.values():
		(room.get_node("Papers/Tape" + place) as Node3D).visible = false
	(room.get_node("Brought") as Node3D).visible = false
	room.set_sign("Verkstan Nät & Data", "Vi kommer när det är mörkt")
	room.set_globe_mended(true)
	room.set_start_lamp("window")
	var lamp: StartLampView = room.start_lamp()
	lamp.show_lamps(_lamps(["ok", "ok", "ok", "ok"]), true)
	_at(room, 13)
	for picture: String in DESKS:
		room.set_desk(str(DESKS[picture][0]))
		var seat: Vector3 = room.place_of(str(DESKS[picture][1])).origin
		_look_at_lamp(room, seat, picture)
		for paper: bool in [false, true]:
			room.set_paper(paper)
			await _frames(40)
			await _take(picture + ("_paper" if paper else ""))
	room.set_paper(false)

	# Nearer: what is written on the tape, and one that has gone red.
	room.set_desk("mirrors")
	lamp.show_lamps(_lamps(["ok", "no", "ok", "no"]), true)
	_look_from(Vector3(0.02, EYES, 2.35), lamp.global_transform * Vector3(0, 0.12, 0))
	await _frames(40)
	await _take("office_lamp_near")
	_look_from(Vector3(-0.55, EYES, 1.15), Vector3(-0.60, 1.75, 3.5))
	await _take("office_lamp_sign")

	# The evening somebody pulls the plug: dark, snow in the window, the desk lamp, one of them red.
	room.set_desk("window")
	_at(room, 16)
	room.set_lights(false)
	room.set_desk_lamp(true)
	lamp.show_lamps(_lamps(["no", "ok", "dark", "dark"]), true)
	_look_from(Vector3(0.45, EYES, 0.20), Vector3(-0.35, 1.45, 3.4))
	await _frames(80)
	await _take("office_lamp_dusk_red")

	# As it was put down.
	_at(room, 18)
	room.set_lights(true)
	room.set_desk_lamp(false)
	room.set_start_lamp("counter")
	lamp.show_lamps([] as Array[Dictionary], true)
	_look_from(Vector3(1.02, EYES, 1.42), Vector3(1.80, 0.95, 1.30))
	await _frames(60)
	await _take("office_lamp_counter")


func _lamps(states: Array) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var labels: PackedStringArray = ["tandvården", "sågen, routern", "skolan", "micke"]
	for i: int in states.size():
		out.append({"id": i + 1, "state": states[i], "label": labels[i] if states[i] != "dark" else ""})
	return out


func _at(room: OfficeRoom, hour: int) -> void:
	room._hour = -1.0
	room.set_clock(hour, 0)


func _look_from(eyes: Vector3, at: Vector3) -> void:
	_camera.look_at_from_position(eyes, at, Vector3.UP)


## From the chair, turned to the window. The plate must be in sight and must not stand before the sign.
func _look_at_lamp(room: OfficeRoom, seat: Vector3, picture: String) -> void:
	var lamp: StartLampView = room.start_lamp()
	_look_from(seat, (lamp.global_position + Vector3(-0.35, -0.12, 0)))
	var here: Transform3D = lamp.global_transform
	for corner: Vector3 in [Vector3(-0.31, 0, 0), Vector3(0.31, 0, 0), Vector3(-0.31, 0.24, 0), Vector3(0.31, 0.24, 0), Vector3(0, 0.13, 0.03)]:
		if _is_covered_but(room, seat, here * (corner * 0.96 + Vector3(0, 0.004, 0.008))):
			_bad += 1
			print("FAIL  [%s] something stands before the lamp at %s" % [picture, corner])
	# Its lower edge, seen on the pane behind it, is over the top of the letters.
	var top: float = -INF
	for row: String in ["Name", "Line"]:
		var words: MeshInstance3D = room.get_node("Room/Sign/" + row) as MeshInstance3D
		top = maxf(top, (words.global_transform * words.get_aabb()).end.y)
	var pane: float = (room.get_node("Room/Sign") as Node3D).global_position.z
	var edge: Vector3 = here * Vector3(0, 0, 0.0)
	var on_pane: float = seat.y + (edge.y - seat.y) * (pane - seat.z) / (edge.z - seat.z)
	print("%s  [%s] the lamp ends %.0f mm over the sign" % ["ok  " if on_pane > top else "FAIL", picture, (on_pane - top) * 1000.0])
	_bad += int(on_pane <= top)


func _is_covered_but(room: OfficeRoom, eyes: Vector3, at: Vector3) -> bool:
	var lamp: Node3D = room.start_lamp()
	lamp.visible = false
	var covered: bool = _is_covered(room, eyes, at)
	lamp.visible = true
	return covered


# ---------------------------------------------------------------------------

func _new_camera(environment: Environment, place: String) -> void:
	_camera = Camera3D.new()
	_camera.fov = FOV
	_camera.near = 0.03
	_camera.far = Places.reach(place)
	_camera.environment = environment
	_view.add_child(_camera)
	_camera.current = true


func _take(picture: String) -> void:
	await _frames(26)
	await RenderingServer.frame_post_draw
	_view.get_texture().get_image().save_png(_out.path_join(picture + ".png"))
	_taken += 1


func _frames(count: int) -> void:
	for i: int in count:
		await process_frame
