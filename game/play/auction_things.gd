class_name AuctionThings
extends GamePart
## What was bought in Gävle, in our own office for good: the coffee machine on a trolley by the wash basin, plugged in and used, the two antennas against
## the wall on the floor, the box of chargers beside them, and the server under it. The switch is ConsolePlay's.
## OfficePlay asks here, as it asks LampPlay. Everything is worked out from what the firm owns. It changes nothing.

const KIND := "gavle"
const MACHINE := "coffee"
const MUG := "mug"
const TROLLEY := Vector3(-0.62, 0.0, -3.10)
const TROLLEY_TOP := 0.842
const TRAY := Vector3(-0.115, 0.7265, 0.318)      ## where the mug waits, on the trolley
const SOCKET := Vector3(0.083, 0.975, -3.3898)    ## the left one of the two by the desk's
## Where the lead leaves the machine's own model, behind its right corner.
const LEAD_OUT := Vector3(0.230, 0.0042, -0.230)
const LEAD := Color("17181a")
## The things on the floor: a place at the foot of a wall, and which way is out of it. With the desk along the back wall they stand on the left.
const BY_THE_BACK := Transform3D(Basis.IDENTITY, Vector3(0.98, 0.0, -3.395))
const BY_THE_LEFT := Transform3D(Basis(Vector3(0, 0, -1), Vector3(0, 1, 0), Vector3(1, 0, 0)), Vector3(-2.095, 0.0, 0.36))
## The machine's sound has the mill first. What is seen follows it, in seconds.
const MUG_THERE := 0.50
const POURS_FROM := 4.0
const POURS_TO := 8.3
const MUG_BACK := 0.60
## The little display on the machine's sloping plate, and as large as it: KLAR is printed on it, and while it pours the other word lies over that.
const DISPLAY := Vector3(0.090, 0.4778, 0.1966)
const DISPLAY_SIZE := Vector2(0.080, 0.026)
const BREWS := "BRYGGER"
const SPOUT := 0.2575                              ## how high up on the machine the coffee comes out
const MUG_BOTTOM := 0.010                          ## how high up in the mug its inside begins, and where a cup ends
const MUG_FULL := 0.054
const MUG_INSIDE := 0.0384
const STREAM := 0.0016                             ## how thick each of the two is
## Drinking it, in seconds: up from the tray, a mouthful each time, and back.
const MUG_UP := 0.85
const SIPS: Array[float] = [1.05, 2.75]
const SIP := 1.05
const DRUNK := 4.0
## Where the mug is held, seen from the eyes: in the hand, and against the lip. The third is how far it is tipped then, in degrees, each time.
const IN_THE_HAND := Vector3(0.055, -0.190, -0.265)
const AT_THE_LIP := Vector3(0.0, -0.118, -0.112)
const TIPPED: Array[float] = [28.0, 62.0]
const LEFT_AFTER: Array[float] = [0.42, 0.0]       ## how much is in it after each

var _play: OfficePlay
var _from: Node3D                                  ## all of it, or null when nothing was bought
var _mug: Node3D
var _coffee: MeshInstance3D                         ## what is in the mug, as high as it stands
var _streams: Array[MeshInstance3D] = []
var _steam: GPUParticles3D
var _display: Node3D
var _machine: Node3D
var _made: float = -1.0                            ## how long ago the button was pressed, or below 0
var _runs: float = 0.0                             ## how long the sound is
var _is_full: bool = false                         ## there is a cup on the tray to drink
var _drinks: float = -1.0                          ## how long ago it was lifted, or below 0
var _lifted_from: Transform3D
var _carries: Tween
var _went_up: bool = false                         ## the antennas, when the things on the floor were put there


func _init(game: GarageGame, play: OfficePlay) -> void:
	super(game)
	_play = play


static func say(key: String) -> String:
	return AuctionPlay.say("office." + key)


func enter() -> void:
	_made = -1.0
	_is_full = false
	_from = null


func leave() -> void:
	_made = -1.0
	_stand_free()
	_is_full = false
	_from = null
	_mug = null
	_coffee = null
	_machine = null
	_steam = null
	_display = null
	_streams.clear()


## The office is another one than when the player was here last only when something was bought, or the desk went somewhere else.
func change() -> void:
	var owned: Array = (_firm().get("auction", {}) as Dictionary).get("owns", []) as Array
	if owned.is_empty() or _play.room == null:
		return
	if _from == null:
		_from = Node3D.new()
		_from.name = "FromGavle"
		_play.room.add_child(_from)
		if owned.has(Auction.COFFEE):
			_put_machine()
		if owned.has(Auction.DISHES) or owned.has(Auction.POWER_BOXES) or owned.has(AuctionPlay.HEAVY):
			_put_on_the_floor(owned)
	elif _went_up != _are_on_the_roofs():
		if _from.has_node("Floor"):
			_from.get_node("Floor").free()
		_put_on_the_floor(owned)
	var floor_things := _from.get_node_or_null("Floor") as Node3D
	var by: Transform3D = BY_THE_LEFT if str(_play.office()["desk"]) == "sink" else BY_THE_BACK
	if floor_things != null:
		floor_things.transform = by


# ---------------------------------------------------------------------------
# What stands where

func _thing(model: String, parent: Node3D, called: String, at: Transform3D) -> Node3D:
	var thing: Node3D = (load("res://assets/models/%s.glb" % model) as PackedScene).instantiate() as Node3D
	thing.name = called
	parent.add_child(thing)
	thing.transform = at
	return thing


func _spot(parent: Node3D, target: String, at: Vector3, radius: float) -> void:
	var spot := Interactable.new()
	spot.name = "Use" + target.capitalize()
	spot.kind = KIND
	spot.target = target
	spot.radius = radius
	spot.reach = 2.1
	parent.add_child(spot)
	spot.position = at


func _solid(parent: Node3D, size: Vector3, at: Vector3) -> void:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	parent.add_child(body)
	body.position = at


func _put_machine() -> void:
	var trolley: Node3D = _thing("steel_trolley", _from, "Trolley", Transform3D(Basis(Vector3.UP, deg_to_rad(-1.6)), TROLLEY))
	_machine = _thing("coffee_machine", trolley, "Machine", Transform3D(Basis(Vector3.UP, deg_to_rad(2.6)), Vector3(-0.012, TROLLEY_TOP, -0.004)))
	_mug = _thing("mug", trolley, "Mug", _on_the_tray())
	_open_the_mug()
	_solid(trolley, Vector3(0.56, 1.5, 0.66), Vector3(0.02, 0.75, 0.05))
	_spot(trolley, MACHINE, Vector3(0, TROLLEY_TOP + 0.28, 0.14), 0.26)
	_spot(trolley, MUG, TRAY + Vector3(0, 0.045, 0), 0.085)
	_plug_in()
	var out: Vector3 = (_machine.find_child("Steam", true, false) as Node3D).position
	var bottom: float = (_machine.find_child("Cup", true, false) as Node3D).position.y + MUG_BOTTOM + 0.002
	for side: float in [-1.0, 1.0]:
		var stream := MeshInstance3D.new()
		var thin := CylinderMesh.new()
		thin.top_radius = STREAM
		thin.bottom_radius = STREAM * 0.7
		thin.height = SPOUT - bottom
		thin.radial_segments = 6
		thin.material = _material_of(_mug, "Coffee")
		stream.mesh = thin
		stream.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		stream.visible = false
		_machine.add_child(stream)
		stream.position = Vector3(side * 0.021, (SPOUT + bottom) * 0.5, out.z)
		_streams.append(stream)
	_display = _make_display()
	_steam = _make_steam()
	_mug.add_child(_steam)
	_steam.position = Vector3(0, 0.082, 0)


## From behind the machine, down behind the trolley and along the wall to the socket.
func _plug_in() -> void:
	var plug: Node3D = _thing("power_plug", _from, "Plug", Transform3D(Basis.IDENTITY, SOCKET))
	var end: Vector3 = _play.room.to_local((plug.find_child("Cable_Out", true, false) as Node3D).global_position)
	var start: Vector3 = _play.room.to_local(_machine.to_global(LEAD_OUT))
	var lead := CableRun.new()
	lead.name = "Lead"
	_from.add_child(lead)
	lead.radius = 0.0040
	lead.colour = LEAD
	lead.points = PackedVector3Array([start, start + Vector3(0.028, -0.004, -0.018), Vector3(start.x + 0.046, start.y - 0.09, -3.384), Vector3(-0.255, 0.615, -3.389), Vector3(-0.085, 0.600, -3.389),
			Vector3(0.050, 0.760, -3.388), end + Vector3(-0.004, -0.055, -0.004), end])


## From that Saturday on the two antennas are on two roofs, and their power boxes are not among the chargers any more.
func _are_on_the_roofs() -> bool:
	return str((_firm().get("roofs", {}) as Dictionary).get("state", "")) in RoofThings.UP_THERE


func _put_on_the_floor(owned: Array) -> void:
	var here := Node3D.new()
	here.name = "Floor"
	_from.add_child(here)
	_went_up = _are_on_the_roofs()
	if owned.has(Auction.DISHES) and not _went_up:
		# Their backs to the wall, as they were put down: the second one a hand's width from the first, and not as steep.
		_thing("radio_dish", here, "Dish", Transform3D(Basis.from_euler(Vector3(deg_to_rad(-9.0), deg_to_rad(4.0), 0)), Vector3(-0.53, 0.166, 0.085)))
		_thing("radio_dish_dent", here, "DishDent", Transform3D(Basis.from_euler(Vector3(deg_to_rad(-14.0), deg_to_rad(-7.0), deg_to_rad(1.2))), Vector3(-0.16, 0.166, 0.115)))
		_spot(here, "dishes", Vector3(-0.35, 0.18, 0.12), 0.26)
	var high: float = 0.0
	if owned.has(AuctionPlay.HEAVY):
		_thing("rack_server_empty", here, "Server", Transform3D(Basis(Vector3.UP, deg_to_rad(-3.0)), Vector3(0.45, 0.0, 0.660)))
		_spot(here, "server", Vector3(0.45, 0.05, 0.60), 0.16)
		high = 0.088
	if owned.has(Auction.POWER_BOXES):
		_thing("charger_box", here, "Box", Transform3D(Basis(Vector3.UP, deg_to_rad(5.0)), Vector3(0.40, high, 0.235)))
		_spot(here, "box", Vector3(0.40, high + 0.16, 0.24), 0.32)
	if owned.has(Auction.POWER_BOXES) or owned.has(AuctionPlay.HEAVY):
		_solid(here, Vector3(0.52, 0.30, 0.62 if owned.has(AuctionPlay.HEAVY) else 0.42), Vector3(0.43, 0.15, 0.34 if owned.has(AuctionPlay.HEAVY) else 0.22))


# ---------------------------------------------------------------------------
# What can be clicked

func prompt(target: Interactable, free_hands: String) -> Array:
	if target.kind != KIND:
		return []
	if target.target in [MACHINE, MUG]:
		if _made >= 0.0:
			return [say("coffee_wait"), false, ""]
		return [say("coffee_drink" if _is_full else MACHINE), free_hands == "", free_hands]
	return [say(target.target), free_hands == "", free_hands]


func use(target: Interactable) -> bool:
	if target.kind != KIND:
		return false
	if target.target in [MACHINE, MUG]:
		if _is_full:
			_drink_it()
		else:
			_make_a_cup()
		return true
	if _went_up and target.target == "box":
		_hud.say(RoofThings.say("box_after"), 6.0)
		return true
	var owned: Array = (_firm()["auction"] as Dictionary)["owns"] as Array
	var both: bool = owned.has(Auction.DISHES) and owned.has(Auction.POWER_BOXES)
	_hud.say(say(target.target + ("_with" if both and target.target != "server" else "_say")), 6.0)
	return true


# ---------------------------------------------------------------------------
# A cup of coffee

func _on_the_tray() -> Transform3D:
	return Transform3D(Basis(Vector3.UP, deg_to_rad(38.0)), TRAY)


func _under_the_spout() -> Transform3D:
	var cup: Vector3 = _machine.transform * (_machine.find_child("Cup", true, false) as Node3D).position
	return Transform3D(Basis(Vector3.UP, deg_to_rad(-24.0)), cup)


func _make_a_cup() -> void:
	if _made >= 0.0 or _drinks >= 0.0:
		return
	_made = 0.0
	_steam.emitting = false
	_display.visible = true
	_fill(0.0)
	_carry_mug(_under_the_spout(), MUG_THERE)
	_runs = _play_it()


## It is heard from the machine itself, so it is not heard any more by somebody who has gone.
func _play_it() -> float:
	var player := AudioStreamPlayer3D.new()
	player.stream = _sounds.take("coffee_machine")
	player.volume_db = -7.0
	player.unit_size = 2.5
	player.max_distance = 14.0
	_machine.add_child(player)
	player.position = Vector3(0, 0.35, 0.1)
	player.finished.connect(player.queue_free)
	player.play()
	return player.stream.get_length()


## By hand: up first, over, and down with a little care at the end.
func _carry_mug(to: Transform3D, seconds: float) -> void:
	var from: Transform3D = _mug.transform
	_carries = _mug.create_tween()
	_carries.tween_method(func(share: float) -> void:
		var there: Transform3D = from.interpolate_with(to, smoothstep(0.12, 0.88, share))
		there.origin.y = lerpf(from.origin.y, to.origin.y, smoothstep(0.0, 0.55, share) if to.origin.y > from.origin.y else smoothstep(0.45, 1.0, share)) + sin(share * PI) * 0.035
		there.origin.z += sin(share * PI) * 0.09
		_mug.transform = there, 0.0, 1.0, seconds).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


## He stands where he is while he drinks, and can look round.
func _drink_it() -> void:
	if _drinks >= 0.0 or _made >= 0.0:
		return
	if _carries != null:
		_carries.kill()
	_lifted_from = _mug.transform
	_drinks = 0.0
	_is_full = false
	_game._lifting = true
	_player.can_walk = false


func _stand_free() -> void:
	if _drinks < 0.0:
		return
	_drinks = -1.0
	_game._lifting = false
	_player.can_walk = true


func _drink(delta: float) -> void:
	var before: float = _drinks
	_drinks += delta
	var lip: float = 0.0
	var tipped: float = 0.0
	var left: float = 1.0
	for i: int in SIPS.size():
		var at: float = (_drinks - SIPS[i]) / SIP
		var is_there: float = smoothstep(0.0, 0.30, at) * (1.0 - smoothstep(0.74, 1.0, at))
		lip = maxf(lip, is_there)
		tipped = maxf(tipped, TIPPED[i] * is_there * (0.72 + 0.28 * smoothstep(0.25, 0.70, at)))
		left = lerpf(left, LEFT_AFTER[i], smoothstep(0.30, 0.72, at))
		if before < SIPS[i] + SIP * 0.27 and _drinks >= SIPS[i] + SIP * 0.27:
			_sounds.play("coffee_sip", -13.0)
	_fill(left)
	_lie_level(tipped)
	if left <= 0.0:
		_steam.emitting = false
	var tray: Transform3D = (_mug.get_parent() as Node3D).global_transform * (_lifted_from if _drinks < DRUNK else _on_the_tray())
	var hand := Transform3D(Basis(Vector3.RIGHT, deg_to_rad(tipped)) * Basis(Vector3.UP, deg_to_rad(-12.0)), IN_THE_HAND.lerp(AT_THE_LIP, lip))
	var share: float = smoothstep(0.0, MUG_UP, _drinks) * (1.0 - smoothstep(DRUNK, DRUNK + MUG_UP, _drinks))
	var there: Transform3D = tray.interpolate_with(_player.camera().global_transform * hand, share)
	there.origin.y += sin(share * PI) * 0.03
	_mug.global_transform = there
	if _drinks >= DRUNK + MUG_UP:
		_mug.transform = _on_the_tray()
		_sounds.play_at("desk_thing", _mug.global_position, -14.0)
		_stand_free()


func process(delta: float) -> void:
	if _from == null:
		return
	if _drinks >= 0.0:
		_drink(delta)
	if _made < 0.0:
		return
	var before: float = _made
	_made += delta
	var pours: bool = _made > POURS_FROM and _made < POURS_TO
	for i: int in _streams.size():
		_streams[i].visible = pours
		# Never quite still, and thinner when it is nearly over.
		var thick: float = (1.0 + 0.18 * sin(_made * (31.0 + 7.0 * i)) + 0.12 * sin(_made * 13.0 + i)) * smoothstep(POURS_TO, POURS_TO - 0.9, _made)
		_streams[i].scale = Vector3(thick, 1.0, thick)
	_fill(clampf((_made - POURS_FROM) / (POURS_TO - POURS_FROM), 0.0, 1.0))
	if before < POURS_TO - 1.6 and _made >= POURS_TO - 1.6:
		_steam.emitting = true
	if _made >= maxf(_runs, POURS_TO + 0.6):
		_made = -1.0
		_display.visible = false
		_is_full = true
		_carry_mug(_on_the_tray(), MUG_BACK)
		_sounds.play_at("desk_thing", _mug.global_position, -16.0)


## The model has its coffee halfway up, for mugs that are never empty, and nothing under it. This one is seen empty, and is filled.
func _open_the_mug() -> void:
	var away := StandardMaterial3D.new()
	away.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	away.albedo_color = Color(0, 0, 0, 0)
	for node: Node in [_mug] + _mug.find_children("*", "MeshInstance3D", true, false):
		var part := node as MeshInstance3D
		if part == null or part.mesh == null:
			continue
		for i: int in part.mesh.get_surface_count():
			var own: Material = part.mesh.surface_get_material(i)
			if own != null and _is_called(own, "Coffee"):
				part.set_surface_override_material(i, away)
	var enamel := _material_of(_mug, "MugEnamel").duplicate() as BaseMaterial3D
	enamel.cull_mode = BaseMaterial3D.CULL_DISABLED
	var wall: MeshInstance3D = _round_in_the_mug(MUG_FULL - MUG_BOTTOM, enamel)
	(wall.mesh as CylinderMesh).cap_top = false
	wall.position.y = (MUG_FULL + MUG_BOTTOM) * 0.5
	_coffee = _round_in_the_mug(0.0008, _material_of(_mug, "Coffee"))
	_fill(0.0)


func _round_in_the_mug(height: float, material: Material) -> MeshInstance3D:
	var shape := CylinderMesh.new()
	shape.top_radius = MUG_INSIDE
	shape.bottom_radius = MUG_INSIDE
	shape.height = height
	shape.radial_segments = 28
	shape.rings = 1
	shape.material = material
	var node := MeshInstance3D.new()
	node.mesh = shape
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mug.add_child(node)
	return node


## How full it is, 0 to 1.
func _fill(share: float) -> void:
	_coffee.visible = share > 0.0
	_coffee.position.y = lerpf(MUG_BOTTOM + 0.002, MUG_FULL - 0.001, share)


## The mug is tipped and what is in it is not: it lies slanting in the mug, and is longer that way.
func _lie_level(tipped: float) -> void:
	var slants: float = minf(deg_to_rad(tipped), 0.75)
	_coffee.basis = Basis(Vector3.UP, deg_to_rad(12.0)) * Basis(Vector3.RIGHT, -slants) * Basis.from_scale(Vector3(1.0, 1.0, 1.0 / cos(slants)))


static func _material_of(thing: Node3D, called: String) -> Material:
	for node: Node in [thing] + thing.find_children("*", "MeshInstance3D", true, false):
		var part := node as MeshInstance3D
		if part == null or part.mesh == null:
			continue
		for i: int in part.mesh.get_surface_count():
			var own: Material = part.mesh.surface_get_material(i)
			if own != null and _is_called(own, called):
				return own
	return null


## A material of the project is known by its file, one that came with the model by its name.
static func _is_called(material: Material, called: String) -> bool:
	return material.resource_name == called or material.resource_path.get_file().get_basename() == called


func _make_display() -> Node3D:
	var pane := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = DISPLAY_SIZE
	quad.material = _material_of(_machine, "KvartLcd")
	pane.mesh = quad
	pane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pane.visible = false
	_machine.add_child(pane)
	pane.transform = Transform3D(Basis(Vector3.RIGHT, deg_to_rad(-7.0)), DISPLAY)
	var word := Label3D.new()
	word.text = BREWS
	word.font_size = 48
	word.pixel_size = 0.0118 / 48.0
	word.outline_size = 0
	word.modulate = Color("1d1c1a")
	pane.add_child(word)
	word.position = Vector3(0, 0, 0.0006)
	return pane


## Hardly anything: what is seen of a hot mug against a dark wall.
func _make_steam() -> GPUParticles3D:
	var rises := ParticleProcessMaterial.new()
	rises.direction = Vector3(0, 1, 0)
	rises.spread = 9.0
	rises.gravity = Vector3(0, 0.03, 0)
	rises.initial_velocity_min = 0.045
	rises.initial_velocity_max = 0.075
	rises.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	rises.emission_sphere_radius = 0.022
	rises.turbulence_enabled = true
	rises.turbulence_noise_strength = 0.25
	rises.turbulence_noise_scale = 3.0
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.25, 1.0])
	fade.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
	var fading := GradientTexture1D.new()
	fading.gradient = fade
	rises.color_ramp = fading
	var edge := Gradient.new()
	edge.offsets = PackedFloat32Array([0.0, 1.0])
	edge.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
	var soft := GradientTexture2D.new()
	soft.gradient = edge
	soft.fill = GradientTexture2D.FILL_RADIAL
	soft.fill_from = Vector2(0.5, 0.5)
	soft.fill_to = Vector2(1.0, 0.5)
	var white := StandardMaterial3D.new()
	white.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	white.albedo_color = Color(0.86, 0.86, 0.84, 0.10)
	white.albedo_texture = soft
	white.vertex_color_use_as_albedo = true
	white.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	var quad := QuadMesh.new()
	quad.size = Vector2(0.055, 0.075)
	quad.material = white
	var steam := GPUParticles3D.new()
	steam.amount = 9
	steam.lifetime = 2.2
	steam.process_material = rises
	steam.draw_pass_1 = quad
	steam.emitting = false
	steam.visibility_aabb = AABB(Vector3(-0.2, -0.05, -0.2), Vector3(0.4, 0.6, 0.4))
	return steam
