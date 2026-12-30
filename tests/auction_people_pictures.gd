extends SceneTree
## The people at the auction in a plain hall with the windows behind them: all thirteen in a row, the hall as the player sees it from the back, two bids across the
## room, each of the five close up, and what they do in strips of pictures. Without a window it only measures how they move. No game, no save.
##   godot --audio-driver Dummy --path . --script res://tests/auction_people_pictures.gd -- out=C:/pictures part=stills
##   godot --headless --audio-driver Dummy --path . --script res://tests/auction_people_pictures.gd -- part=checks
## part: stills, close, strips or checks. More, all optional: size=3440x1440  views=hall,bids  preset=High

const Who := AuctionPeople.Person
const EYES := 1.62
const FRAME := 1.0 / 60.0
const WALL := -3.4               ## the wall with the windows
const STRIP := Vector2i(420, 620)

## name: [eyes, what is looked at, degrees up and down]
const STILLS: Dictionary[String, Array] = {
	"row_front": [Vector3(0.0, 1.30, 13.5), Vector3(0.0, 1.02, 0.0), 10.0],
	"row_back": [Vector3(0.0, 1.30, 13.5), Vector3(0.0, 1.02, 0.0), 10.0],
	"row_dark": [Vector3(0.0, 1.30, 13.5), Vector3(0.0, 1.02, 0.0), 10.0],
	"hall": [Vector3(0.35, EYES, 6.3), Vector3(-0.10, 1.32, -2.0), 58.0],
	"bids": [Vector3(0.35, EYES, 6.3), Vector3(-0.10, 1.45, -2.0), 58.0],
	"desk": [Vector3(0.05, EYES, 0.35), Vector3(0.62, 1.02, -2.0), 58.0],
}
## Where they are in the hall: place, and how far round they stand. Zero faces the crowd.
const HALL: Dictionary[int, Array] = {
	Who.MAJVOR: [Vector3(-0.55, 0.0, -1.85), 0.10], Who.CLERK: [Vector3(0.75, 0.0, -1.95), -0.22], Who.PO: [Vector3(2.65, 0.0, -2.25), -0.65],
	Who.JACKET: [Vector3(-2.60, 0.0, 0.55), 2.75], Who.HARBOUR: [Vector3(2.75, 0.0, 0.70), -2.80],
	Who.CROWD_1: [Vector3(-1.35, 0.0, 1.30), 2.98], Who.CROWD_2: [Vector3(-0.62, 0.0, 1.95), 3.25], Who.CROWD_3: [Vector3(0.95, 0.0, 1.15), 3.30],
	Who.CROWD_4: [Vector3(-3.55, 0.0, 1.75), 2.62], Who.CROWD_5: [Vector3(1.62, 0.0, 2.30), 3.40], Who.CROWD_6: [Vector3(4.10, 0.0, 1.60), 4.30],
	Who.CROWD_7: [Vector3(-2.15, 0.0, 2.65), 2.90], Who.CROWD_8: [Vector3(0.28, 0.0, 0.70), 3.10],
}

var _args: Dictionary[String, String] = {}
var _out: String = ""
var _view: SubViewport
var _camera: Camera3D
var _world: Node3D
var _front: DirectionalLight3D
var _windows: DirectionalLight3D
var _people: Dictionary[int, AuctionPeople] = {}
var _wrong: int = 0


func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		var parts: PackedStringArray = arg.split("=", true, 1)
		_args[parts[0]] = parts[1] if parts.size() > 1 else "yes"
	_run.call_deferred()


func _run() -> void:
	root.unfocusable = true
	root.position = Vector2i(-4000, -4000)
	_out = _args.get("out", "user://auction_people")
	DirAccess.make_dir_recursive_absolute(_out)
	match _args.get("part", "checks"):
		"stills":
			_build(_args.get("size", "1920x1080"))
			await _stills()
		"close":
			_build(_args.get("size", "1200x1200"))
			await _close()
		"strips":
			_build("%dx%d" % [STRIP.x, STRIP.y])
			await _strips()
		_:
			_checks()
	print("AUCTION_PEOPLE_PICTURES %s, %d wrong" % ["FAILED" if _wrong > 0 else "OK", _wrong])
	quit(1 if _wrong > 0 else 0)


# ---------------------------------------------------------------------------
# A plain hall

func _build(size: String) -> void:
	var numbers: PackedStringArray = size.split("x")
	_view = SubViewport.new()
	_view.size = Vector2i(int(numbers[0]), int(numbers[1]))
	_view.own_world_3d = true
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(_view)
	_world = Node3D.new()
	_view.add_child(_world)
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("c9d0d4")
	environment.background_energy_multiplier = 1.5
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("aeb4b6")
	environment.ambient_light_energy = 0.42
	environment.tonemap_mode = Environment.TONE_MAPPER_AGX
	environment.volumetric_fog_density = 0.003
	_camera = Camera3D.new()
	_camera.near = 0.03
	_camera.far = Places.reach(Auction.SITE)
	_camera.environment = environment
	_view.add_child(_camera)
	_camera.current = true
	GraphicsPresets.apply(_args.get("preset", "High"), environment, _view)

	var floor_look := _paint(Color("6d675e"), 0.55)
	var wall := _paint(Color("b3ada0"), 0.9)
	_box(Vector3(18.0, 0.1, 18.0), Vector3(0.0, -0.05, 5.6), floor_look)
	_box(Vector3(18.0, 0.1, 18.0), Vector3(0.0, 3.55, 5.6), wall)
	_box(Vector3(18.0, 0.95, 0.24), Vector3(0.0, 0.475, WALL), wall)
	_box(Vector3(18.0, 0.60, 0.24), Vector3(0.0, 3.20, WALL), wall)
	for side: float in [-1.0, 1.0]:
		_box(Vector3(0.2, 3.6, 18.0), Vector3(9.0 * side, 1.75, 5.6), wall)
	for i: int in 8:
		_box(Vector3(0.62, 1.95, 0.24), Vector3(-7.7 + i * 2.2, 1.925, WALL), wall)
		_box(Vector3(0.05, 1.95, 0.06), Vector3(-6.6 + i * 2.2, 1.925, WALL), _paint(Color("d6d3ca"), 0.6))
		_box(Vector3(1.6, 0.05, 0.06), Vector3(-6.6 + i * 2.2, 2.30, WALL), _paint(Color("d6d3ca"), 0.6))
	_windows = DirectionalLight3D.new()
	_windows.light_color = Color("dfe6ea")
	_windows.light_energy = 1.25
	_windows.shadow_enabled = true
	_windows.light_angular_distance = 9.0
	_windows.directional_shadow_max_distance = 25.0
	_world.add_child(_windows)
	_windows.rotation = Vector3(deg_to_rad(-27.0), PI + 0.22, 0.0)
	_front = DirectionalLight3D.new()
	_front.light_color = Color("fff3e2")
	_front.light_energy = 0.9
	_front.shadow_enabled = false
	_front.visible = false
	_world.add_child(_front)
	_front.rotation = Vector3(deg_to_rad(-35.0), -0.5, 0.0)
	for i: int in 6:
		var tube := OmniLight3D.new()
		tube.light_color = Color("fff0d6")
		tube.light_energy = 0.55
		tube.omni_range = 6.0
		tube.position = Vector3(-4.5 + (i % 3) * 4.5, 3.2, 0.4 + (i / 3) * 4.4)
		_world.add_child(tube)


func _paint(color: Color, rough: float) -> StandardMaterial3D:
	var paint := StandardMaterial3D.new()
	paint.albedo_color = color
	paint.roughness = rough
	return paint


func _box(size: Vector3, at: Vector3, material: Material) -> void:
	var shape := BoxMesh.new()
	shape.size = size
	var box := MeshInstance3D.new()
	box.mesh = shape
	box.material_override = material
	box.position = at
	_world.add_child(box)


func _person(who: int, at: Vector3, round: float) -> AuctionPeople:
	var somebody := AuctionPeople.new(who as Who)
	somebody.player = _camera
	somebody.position = at
	somebody.rotation.y = round
	(_world if _world != null else root).add_child(somebody)
	somebody.set_process(false)           # time goes on only when _advance says so
	_people[who] = somebody
	return somebody


func _clear() -> void:
	for who: int in _people:
		_people[who].free()
	_people.clear()


func _advance(seconds: float) -> void:
	for i: int in roundi(seconds / FRAME):
		for who: int in _people:
			_people[who]._process(FRAME)


func _look(from: Vector3, to: Vector3, up_and_down: float) -> void:
	_camera.look_at_from_position(from, to, Vector3.UP)
	_camera.fov = up_and_down


func _shot(frames: int = 12) -> Image:
	for i: int in frames:
		await process_frame
	await RenderingServer.frame_post_draw
	return _view.get_texture().get_image()


# ---------------------------------------------------------------------------

func _wants(view: String) -> bool:
	return not _args.has("views") or _args["views"].split(",").has(view)


func _stills() -> void:
	for view: String in STILLS:
		if not _wants(view):
			continue
		_clear()
		var size: PackedStringArray = _args.get("size", "1920x1080").split("x")
		_view.size = Vector2i(3200, 560) if view.begins_with("row") else Vector2i(int(size[0]), int(size[1]))
		_look(STILLS[view][0] as Vector3, STILLS[view][1] as Vector3, STILLS[view][2] as float)
		_front.visible = view in ["row_front", "row_back"]
		_windows.visible = not _front.visible
		_camera.environment.ambient_light_energy = 0.75 if _front.visible else 0.42
		var tables: Array[Node] = []
		if view.begins_with("row"):
			for who: int in Who.values():
				var somebody: AuctionPeople = _person(who, Vector3(-6.05 + who * 1.0 + (0.12 if who > 2 else 0.0), 0.0, 0.0), 0.0 if view != "row_back" else PI)
				if who == Who.JACKET:
					somebody.with_truck = false
		else:
			var before: int = _world.get_child_count()
			_furniture()
			for i: int in range(before, _world.get_child_count()):
				tables.append(_world.get_child(i))
			for who: int in HALL:
				_person(who, HALL[who][0] as Vector3, HALL[who][1] as float)
			for who: int in HALL:
				if who != Who.MAJVOR and who != Who.CLERK and who != Who.PO and who != Who.CROWD_6 and who != Who.CROWD_2:
					_people[who].look_at_point(_people[Who.MAJVOR].mouth())
			_advance(2.6)
			if view == "bids":
				_people[Who.JACKET].raise_hand(3.0)
				_people[Who.HARBOUR].raise_hand(3.0)
				_people[Who.MAJVOR].look_at_point(_people[Who.JACKET].mouth())
				_advance(1.0)
			elif view == "hall":
				_people[Who.MAJVOR].lift_hammer()
				_advance(0.7)
		var image: Image = await _shot(30)
		image.save_png(_out.path_join("%s_%dx%d.png" % [view, _view.size.x, _view.size.y]))
		for table: Node in tables:
			table.free()


## Her desk is a crate, his a table for a camp site.
func _furniture() -> void:
	var wood := _paint(Color("8a7358"), 0.75)
	var clerk: Array = HALL[Who.CLERK]
	var basis := Basis(Vector3.UP, clerk[1] as float)
	_box(Vector3(1.10, 0.03, 0.60), Vector3.ZERO, wood)
	var top: Node3D = _world.get_child(_world.get_child_count() - 1) as Node3D
	top.transform = Transform3D(basis, (clerk[0] as Vector3) + basis * Vector3(0.0, 0.705, 0.27 + 0.30))
	for corner: Vector3 in [Vector3(-0.5, 0.345, 0.32), Vector3(0.5, 0.345, 0.32), Vector3(-0.5, 0.345, 0.82), Vector3(0.5, 0.345, 0.82)] as Array[Vector3]:
		_box(Vector3(0.03, 0.69, 0.03), (clerk[0] as Vector3) + basis * corner, wood)


func _close() -> void:
	for who: int in [Who.MAJVOR, Who.CLERK, Who.JACKET, Who.HARBOUR, Who.PO]:
		_clear()
		var somebody: AuctionPeople = _person(who, Vector3(0.0, 0.0, -0.6), 0.0)
		somebody.look_at_player(true)
		var high: float = somebody._eyes.y
		_look(Vector3(0.42, minf(EYES, high + 0.12), 1.02), Vector3(0.02, high - 0.20, -0.6), 40.0)
		_advance(2.0)
		var image: Image = await _shot(24)
		image.save_png(_out.path_join("close_%s.png" % AuctionPeople.FILES[who].trim_prefix("auction_")))


## Moments beside each other, from left to right.
func _strips() -> void:
	await _strip("hammer", Who.MAJVOR, Vector3(0.75, 1.55, 2.0), Vector3(-0.02, 1.12, 0.0), 38.0, [0.0, 0.55, 0.14, 0.04, 0.05, 0.10, 0.9], func(her: AuctionPeople, i: int) -> void:
		if i == 1:
			her.lift_hammer()
		elif i == 2:
			her.strike())
	await _strip("mug", Who.PO, Vector3(-0.55, 1.60, 1.75), Vector3(0.0, 1.30, 0.0), 36.0, [0.0, 0.5, 0.6, 1.2, 1.0, 1.0], func(him: AuctionPeople, i: int) -> void:
		if i == 1:
			him._into_the_mug(2.6))
	await _strip("bid_jacket", Who.JACKET, Vector3(0.9, 1.6, 3.4), Vector3(0.1, 1.10, 0.0), 40.0, [0.0, 0.18, 0.2, 0.5, 0.9, 0.9], func(him: AuctionPeople, i: int) -> void:
		if i == 1:
			him.raise_hand(1.5))
	await _strip("bid_harbour", Who.HARBOUR, Vector3(-0.9, 1.6, 3.4), Vector3(0.0, 1.20, 0.0), 40.0, [0.0, 0.18, 0.2, 0.5, 0.9, 0.9], func(her: AuctionPeople, i: int) -> void:
		if i == 1:
			her.raise_hand(1.5))
	await _strip("bid_crowd", Who.CROWD_3, Vector3(-0.9, 1.6, -3.2), Vector3(0.0, 1.15, 0.0), 40.0, [0.0, 0.2, 0.4, 0.8, 0.6, 0.6], func(him: AuctionPeople, i: int) -> void:
		if i == 1:
			him.raise_hand(1.4))
	await _strip("write", Who.CLERK, Vector3(-0.75, 1.45, 1.35), Vector3(0.0, 0.92, 0.15), 40.0, [0.0, 0.6, 0.8, 0.8, 0.8], func(him: AuctionPeople, i: int) -> void:
		if i == 1:
			him.write(3.0))
	await _strip("talk_jacket", Who.JACKET, Vector3(0.6, 1.6, 2.7), Vector3(0.05, 1.15, 0.0), 42.0, [0.0, 0.8, 0.8, 0.8, 0.8, 0.8], func(him: AuctionPeople, i: int) -> void:
		if i == 1:
			him.talk(4.0))
	await _strip("talk_harbour", Who.HARBOUR, Vector3(0.6, 1.6, 2.7), Vector3(0.0, 1.20, 0.0), 42.0, [0.0, 0.8, 0.8, 0.8, 0.8, 0.8], func(her: AuctionPeople, i: int) -> void:
		if i == 1:
			her.talk(4.0))
	await _strip("talk_majvor", Who.MAJVOR, Vector3(0.6, 1.6, 2.3), Vector3(0.0, 1.05, 0.0), 42.0, [0.0, 0.6, 0.6, 0.6, 0.6, 0.6], func(her: AuctionPeople, i: int) -> void:
		if i == 1:
			her.talk(4.0))
	await _strip("turn_po", Who.PO, Vector3(1.2, 1.6, 2.9), Vector3(0.0, 0.95, 0.0), 42.0, [0.0, 0.7, 0.4, 0.4, 0.4, 1.2], func(him: AuctionPeople, i: int) -> void:
		if i == 1:
			him.look_at_point(Vector3(-2.0, 1.5, -2.0)))


func _strip(title: String, who: int, from: Vector3, to: Vector3, up_and_down: float, waits: Array, does: Callable) -> void:
	if not _wants(title):
		return
	_clear()
	_look(from, to, up_and_down)
	_front.visible = true
	_front.light_energy = 0.5
	var somebody: AuctionPeople = _person(who, Vector3.ZERO, 0.0)
	_advance(0.5)
	var strip := Image.create_empty(STRIP.x * waits.size(), STRIP.y, false, Image.FORMAT_RGB8)
	for i: int in waits.size():
		does.call(somebody, i)
		_advance(waits[i] as float)
		var image: Image = await _shot(9)
		image.convert(Image.FORMAT_RGB8)
		strip.blit_rect(image, Rect2i(Vector2i.ZERO, STRIP), Vector2i(STRIP.x * i, 0))
	strip.save_png(_out.path_join("strip_%s.png" % title))


# ---------------------------------------------------------------------------
# What can be measured

func _check(right: bool, what: String) -> void:
	print("  %s  %s" % ["ok   " if right else "WRONG", what])
	if not right:
		_wrong += 1


func _checks() -> void:
	_world = null
	for who: int in Who.values():
		_check_looks(who)
	_check_hammer()
	for who: int in Who.values():
		if who != Who.MAJVOR and who != Who.CLERK and who != Who.PO:
			_check_bid(who)
	_check_clerk()
	_check_mug()
	_check_truck()
	_check_voices()
	_check_crowd()


func _name(who: int) -> String:
	return AuctionPeople.FILES[who].trim_prefix("auction_")


## Where the face points now, round from +Z, in the room.
func _faces(somebody: AuctionPeople) -> float:
	var ahead: Vector3 = somebody.global_transform.basis * somebody._parts["Head"].basis * Vector3(sin(AuctionPeople.HOLDS[somebody.person].x), 0.0, cos(AuctionPeople.HOLDS[somebody.person].x))
	return atan2(ahead.x, ahead.z)


func _check_looks(who: int) -> void:
	var somebody: AuctionPeople = _person(who, Vector3(1.0, 0.0, 2.0), 0.4)
	_advance(0.5)
	var most: float = 0.0
	var sits: bool = not somebody._parts.has("Legs") or who == Who.JACKET
	for way: float in ([0.5, -0.8, 0.9] if sits else [0.5, -0.8, 1.9, -2.7]):
		var p: Vector3 = somebody.position + Vector3(sin(0.4 + way) * 4.0, 1.5, cos(0.4 + way) * 4.0)
		somebody.look_at_point(p)
		_advance(3.0)
		somebody._next_act = 9.0            # nothing of their own just now
		somebody._aside = 0.0
		_advance(1.5)
		var angle: float = atan2(p.x - somebody.position.x, p.z - somebody.position.z)
		most = maxf(most, absf(wrapf(_faces(somebody) - angle, -PI, PI)))
	_check(most < 0.24, "%s looks where it is said, at most %.0f degrees beside it" % [_name(who), rad_to_deg(most)])
	somebody.look_at_nobody()
	_advance(7.0)
	var shoes: float = absf(somebody._parts["ShoeL"].position.y - somebody._rest["ShoeL"].y) + absf(somebody._parts["ShoeR"].position.y - somebody._rest["ShoeR"].y) if somebody._parts.has("Legs") else 0.0
	_check(absf(wrapf(somebody.rotation.y - 0.4, -PI, PI)) < 0.02 and shoes < 0.001, "%s stands as before afterwards, both shoes on the floor" % _name(who))
	_clear()


## A thing that is part of a hand, in the coordinates of the person.
func _in_hand(somebody: AuctionPeople, side: String, marker: String) -> Vector3:
	return somebody._parts["Hand" + side].transform * (somebody._rest[marker] - somebody._rest["Hand" + side])


func _check_hammer() -> void:
	var her: AuctionPeople = _person(Who.MAJVOR, Vector3.ZERO, 0.0)
	_advance(1.0)
	var heard: Array[float] = []
	var clock: Array[float] = [0.0]
	her.struck.connect(func() -> void: heard.append(clock[0]))
	for lifted: bool in [true, false, true]:
		if lifted:
			her.lift_hammer()
			_advance(1.4)
			var up: Vector3 = _in_hand(her, "R", "HammerHead")
			_check(up.y > her._eyes.y + 0.10, "the hammer is over her eyes when it is up: %.2f m" % up.y)
		heard.clear()
		clock[0] = 0.0
		var says: float = her.strike()
		var gap: float = 9.0
		var deepest: float = 9.0
		for i: int in 60:
			clock[0] += FRAME
			var before: int = heard.size()
			her._process(FRAME)
			if heard.is_empty():
				continue
			var over: Vector3 = _in_hand(her, "R", "HammerHead") - _in_hand(her, "L", "BlockTop")
			if before == 0:
				gap = over.y
				_check(Vector2(over.x, over.z).length() < 0.05, "it hits the middle of the wood, %.0f mm from it" % (Vector2(over.x, over.z).length() * 1000.0))
			deepest = minf(deepest, over.y)
		_check(heard.size() == 1 and absf(heard[0] - says) < 0.035, "one knock after the %.2f seconds she said: %s" % [says, str(heard)])
		_check(absf(gap - 0.024) < 0.012 and deepest > 0.008, "it lies on the wood and not in it: %.0f mm, at the least %.0f" % [gap * 1000.0, deepest * 1000.0])
		_advance(2.5)
		_check(her._parts["HandR"].position.distance_to(her._rest["HandR"]) < 0.06, "and her hand is back")
	_clear()


func _check_bid(who: int) -> void:
	var somebody: AuctionPeople = _person(who, Vector3.ZERO, 0.0)
	_advance(1.0)
	somebody.raise_hand(1.5)
	var up_after: float = -1.0
	var top: float = 0.0
	for i: int in 90:
		somebody._process(FRAME)
		var tip: float = _in_hand(somebody, "R", "FingersR").y
		top = maxf(top, tip)
		if up_after < 0.0 and tip > somebody._eyes.y + 0.06:
			up_after = i * FRAME
	var body: Transform3D = somebody._parts["Torso"].transform * Transform3D(Basis.IDENTITY, -somebody._rest["Torso"])
	var arm: Vector3 = body * somebody._arms["R"].now(0)
	var short: float = arm.distance_to(somebody._parts["HandR"].position)
	# 6 has it there already, on the telephone
	_check((up_after > 0.15 or who == Who.CROWD_6) and up_after >= 0.0 and up_after < 0.75, "%s has a hand over their eyes after %.2f s, at most %.2f m" % [_name(who), up_after, top])
	_check(short < 0.06, "and the arm is long enough for it, %.0f mm" % (short * 1000.0))
	somebody._next_act = 99.0
	_advance(4.0)
	_check(somebody._parts["HandR"].position.distance_to(somebody._rest["HandR"]) < 0.05, "and it goes down again")
	_clear()


func _check_clerk() -> void:
	var him: AuctionPeople = _person(Who.CLERK, Vector3.ZERO, 0.0)
	_advance(1.0)
	var rest: Vector3 = him._rest["PenTip"]
	var low: float = 9.0
	var high: float = -9.0
	var wide: float = 0.0
	him.write(4.0)
	for i: int in 240:
		him._process(FRAME)
		var pen: Vector3 = _in_hand(him, "R", "PenTip")
		low = minf(low, pen.y - rest.y)
		high = maxf(high, pen.y - rest.y)
		wide = maxf(wide, Vector2(pen.x - rest.x, pen.z - rest.z).length())
	_check(low > -0.004 and high < 0.012, "the pen stays on the paper while he writes: %.0f to %.0f mm" % [low * 1000.0, high * 1000.0])
	_check(wide > 0.012 and wide < 0.055, "and gets somewhere, %.0f mm" % (wide * 1000.0))
	_clear()


func _check_mug() -> void:
	var him: AuctionPeople = _person(Who.PO, Vector3.ZERO, 0.0)
	_advance(1.0)
	var highest: float = 0.0
	var nearest: float = 9.0
	var tilt: float = 0.0
	him._into_the_mug(3.0)
	for i: int in 200:
		him._process(FRAME)
		var mug: Transform3D = him._parts["Mug"].transform
		var middle: Vector3 = mug * (him._rest["MugIn"] - him._rest["Mug"])
		highest = maxf(highest, mug.origin.y - him._rest["Mug"].y)
		nearest = minf(nearest, (him.transform * middle).distance_to(him.mouth()))
		tilt = maxf(tilt, rad_to_deg(mug.basis.y.angle_to(Vector3.UP)))
	_check(highest > 0.08, "he lifts the mug, %.0f mm" % (highest * 1000.0))
	_check(nearest > 0.14, "and does not drink, %.0f mm from his mouth" % (nearest * 1000.0))
	_check(tilt < 16.0, "and spills nothing, %.0f degrees" % tilt)
	# Somebody speaks to him in the middle of it.
	him._into_the_mug(3.0)
	_advance(0.8)
	him.say_started()
	_advance(2.0)
	_check(him._parts["Mug"].position.distance_to(him._rest["Mug"]) < 0.04, "he lowers it when somebody speaks to him")
	_clear()


func _check_truck() -> void:
	var him: AuctionPeople = _person(Who.JACKET, Vector3.ZERO, 0.0)
	_advance(0.5)
	var most: float = 0.0
	for i: int in 20:
		him.look_at_point(Vector3(3.0 * (1.0 if i % 2 == 0 else -1.0), 1.5, 3.0))
		if i % 5 == 0:
			him.raise_hand(0.8)
		for k: int in 40:
			him._process(FRAME)
			most = maxf(most, him._parts["HandL"].position.distance_to(him._rest["HandL"]))
	_check(most < 0.012, "his hand stays on the sack truck, %.0f mm" % (most * 1000.0))
	him.with_truck = false
	_advance(1.5)
	_check(not him._truck.visible and him._parts["HandL"].position.y < 0.95, "and hangs down without it")
	_clear()


func _check_voices() -> void:
	for who: int in AuctionPeople.VOICE:
		var sound: String = str(PlaceMix.VOICES.get(AuctionPeople.VOICE[who], [""])[0])
		var takes: int = 0
		while ResourceLoader.exists("res://assets/sounds/%s_%d.wav" % [sound, takes + 1]):
			takes += 1
		_check(takes == 7, "%s has a voice, %s, %d takes" % [_name(who), sound, takes])
	var her: AuctionPeople = _person(Who.HARBOUR, Vector3.ZERO, 0.0)
	her.talk(1.0)
	_advance(0.5)
	var talks: bool = her.is_talking()
	_advance(0.7)
	_check(talks and not her.is_talking(), "talk(1.0) is over after a second")
	_clear()


## Six minutes of all thirteen: they start things on their own, each at their own time, and the crowd moves little.
func _check_crowd() -> void:
	var starts: Dictionary[int, Array] = {}
	var heads: Dictionary[int, PackedFloat32Array] = {}
	var hands: Dictionary[int, float] = {}
	for who: int in Who.values():
		_person(who, Vector3(who * 1.0, 0.0, 0.0), 0.0)
		starts[who] = []
		heads[who] = PackedFloat32Array()
		hands[who] = 0.0
	for i: int in 10800:
		for who: int in _people:
			var somebody: AuctionPeople = _people[who]
			var before: float = somebody._next_act
			somebody._process(1.0 / 30.0)
			if somebody._next_act > before:
				starts[who].append(i / 30.0)
			if i % 3 == 0:
				heads[who].append(somebody._yaw.value + somebody._twist.value)
			hands[who] = maxf(hands[who], somebody._parts["HandR"].position.distance_to(somebody._rest["HandR"]))
	for who: int in heads:
		# how fast it moves, half a second at a time
		var moves := PackedFloat32Array()
		for i: int in range(5, heads[who].size(), 5):
			moves.append(absf(heads[who][i] - heads[who][i - 5]))
		heads[who] = moves
	var alike: float = 0.0
	var pair: String = ""
	for a: int in heads:
		for b: int in heads:
			if b > a and absf(_together(heads[a], heads[b])) > alike:
				alike = absf(_together(heads[a], heads[b]))
				pair = "%s and %s" % [_name(a), _name(b)]
	_check(alike < 0.25, "nobody turns their head when somebody else does, at most %.2f for %s" % [alike, pair])
	var crowd: Array[float] = []
	for who: int in Who.values():
		if who >= Who.CROWD_1:
			crowd.append_array(starts[who])
	crowd.sort()
	var same: int = 0
	for i: int in range(1, crowd.size()):
		if crowd[i] - crowd[i - 1] < 0.05:
			same += 1
	_check(crowd.size() > 180 and crowd.size() < 780 and same < crowd.size() * 0.09, "the eight do %d things in six minutes, %d of them together with somebody" % [crowd.size(), same])
	var line: PackedStringArray = []
	for who: int in Who.values():
		line.append("%s %d/%.0f cm" % [_name(who), starts[who].size(), hands[who] * 100.0])
	print("  each of them, things done and how far the right hand went: ", ", ".join(line))
	_clear()


func _together(a: PackedFloat32Array, b: PackedFloat32Array) -> float:
	var mean_a: float = 0.0
	var mean_b: float = 0.0
	for i: int in a.size():
		mean_a += a[i] / a.size()
		mean_b += b[i] / b.size()
	var ab: float = 0.0
	var aa: float = 0.0
	var bb: float = 0.0
	for i: int in a.size():
		ab += (a[i] - mean_a) * (b[i] - mean_b)
		aa += (a[i] - mean_a) ** 2
		bb += (b[i] - mean_b) ** 2
	return ab / sqrt(maxf(aa * bb, 0.0000001))
