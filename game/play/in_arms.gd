class_name InArms
extends Node3D
## What the player carries, as it looks while it is carried: the hands round it, and the light on it.
## It hangs on the thing itself, so it goes where the thing goes. It decides nothing.
##
## A thing in the arms is seen from 60 cm. The shadow it throws on itself is made for a whole yard and comes out as black
## spots at that distance, so it throws none. What lights the ground and the houses under the open sky is in their own
## material and does not reach other things: without the light of its own a box is black on its shady side out there.

## What is long is carried broadside, against the stomach: the meta on it with how far it is turned, in radians.
const TURNED := "carry_turned"
## What is high is held by its sides, further down than the edge: the meta on it with how high up, in its own measure.
const GRIP := "carry_grip"
const LAYER := 1 << 18
const RIGHT := "res://assets/models/own_hand_right.glb"
const LEFT := "res://assets/models/own_hand_left.glb"
const FIST := "res://assets/models/own_hand_bag.glb"
const HANGING_BAG := "res://assets/models/sawmill_bag.glb"
## Indoors: what the room behind the player throws back.
const ROOM_COLOUR := Color(1.0, 0.9, 0.78)
const ROOM_LIGHT := 0.35
## And what a room with its lamps out throws back, once the eyes are used to it.
const DARK_COLOUR := Color("8fa3c4")
const DARK_LIGHT := 0.045
## The palm is this far under the edge of the box, or in the middle of a low one.
const UNDER_THE_EDGE := 0.045
const BAG_YAW := 0.72            ## how the bag hangs turned from the hand
const BAG_LENGTH := 0.30         ## metres from the hand to what is heavy in it

## How dark it is in here, 0 with the lamps lit and 1 with all of them out. Whoever puts them out says so: SeasonLight, ClinicNight and OfficeRoom.
static var dark: float = 0.0

var _thing: Node3D
var _sky := Vector3.ONE
var _open: float = 0.0
var _shown_dark: float = 0.0
var _above: OmniLight3D
var _behind: OmniLight3D
var _bag: Node3D
var _hidden: Array[Node3D] = []
var _shadowless: Dictionary[GeometryInstance3D, int] = {}
var _was := Vector3.INF
var _swing := Vector2.ZERO
var _swing_speed := Vector2.ZERO
var _hands: Array[Node3D] = []     # right and left
var _size: AABB


## Hands and light for this thing. A bag is held by its handles, everything else between two hands.
static func take(thing: Node3D, is_bag: bool = false) -> InArms:
	let_go(thing)
	var arms := InArms.new()
	arms.name = "InArms"
	arms._thing = thing
	var size: AABB = _size_of(thing)
	arms._size = size
	thing.add_child(arms)
	arms.add_to_group(OwnShadow.GROUP)
	if is_bag:
		arms._hang_bag()
	else:
		var turned := Basis(Vector3.UP, float(thing.get_meta(TURNED, 0.0)))
		arms.basis = turned.inverse()  # the arms go forward from the player, however the thing lies in them
		arms._hold_between(Transform3D(turned, Vector3.ZERO) * size)
	arms._light_it()
	return arms


## The same light without the hands, for a thing that stands on the ground out there and would be black too.
static func light(thing: Node3D) -> InArms:
	let_go(thing)
	var arms := InArms.new()
	arms.name = "InArms"
	arms._thing = thing
	thing.add_child(arms)
	arms._light_it(false)
	return arms


## It is put down again, and is as it was.
static func let_go(thing: Node3D) -> void:
	var arms: InArms = of(thing)
	if arms == null:
		return
	for part: Node3D in arms._hidden:
		part.visible = true
	for part: GeometryInstance3D in arms._shadowless:
		part.cast_shadow = arms._shadowless[part] as GeometryInstance3D.ShadowCastingSetting
	for node: Node in thing.find_children("*", "Node3D", true, false):
		if node is VisualInstance3D:
			(node as VisualInstance3D).layers &= ~LAYER
		elif node is JoinedShadow:
			(node as JoinedShadow).hold_back(false)
	thing.remove_child(arms)
	arms.queue_free()


static func of(thing: Node3D) -> InArms:
	return thing.get_node_or_null("InArms") as InArms


## The light out in the open: `sky` as the yard's own materials have it, `open` 0 indoors and 1 under the sky.
func set_sky(sky: Vector3, open: float) -> void:
	_sky = sky
	_open = open
	_shown_dark = dark
	var strong: float = maxf(maxf(sky.x, sky.y), maxf(sky.z, 0.001))
	var colour := Color(sky.x / strong, sky.y / strong, sky.z / strong)
	_above.light_color = colour.linear_to_srgb()
	_above.light_energy = strong * 0.85 * open
	_behind.light_color = ROOM_COLOUR.lerp(DARK_COLOUR, dark).lerp(colour.linear_to_srgb(), open)
	_behind.light_energy = lerpf(lerpf(ROOM_LIGHT, DARK_LIGHT, dark), strong * 0.55, open)


## Where they are, for the shadow of who carries it. A bag hangs from the right one.
func own_hands() -> Array:
	if not is_visible_in_tree():
		return [Vector3.INF, Vector3.INF]
	return [_hands[0].global_position, _hands[1].global_position] if _bag == null else [global_position, Vector3.INF]


## And what they hold.
func carried_box() -> Array:
	if not is_visible_in_tree():
		return []
	return [(_thing if _bag == null else _bag).global_transform, _size]


# ---------------------------------------------------------------------------

func _hold_between(size: AABB) -> void:
	var high: float = float(_thing.get_meta(GRIP, size.end.y - minf(UNDER_THE_EDGE, size.size.y * 0.5)))
	# Nearer to the player than its middle: the arms are bent.
	var along: float = size.get_center().z + minf(size.size.z * 0.12, 0.05)
	for pair: Array in [[RIGHT, size.end.x], [LEFT, size.position.x]]:
		var hand: Node3D = (load(pair[0] as String) as PackedScene).instantiate() as Node3D
		add_child(hand)
		hand.position = Vector3(float(pair[1]), high, along)
		_hands.append(hand)


func _hang_bag() -> void:
	for child: Node in _thing.get_children():
		if child is Node3D and child != self and not child is Interactable and (child as Node3D).visible:
			_hidden.append(child as Node3D)
			(child as Node3D).visible = false
	if _thing is MeshInstance3D:
		push_warning("InArms: the bag has its shape on its root")
	_bag = (load(HANGING_BAG) as PackedScene).instantiate() as Node3D
	add_child(_bag)
	add_child((load(FIST) as PackedScene).instantiate())
	_bag.rotation.y = BAG_YAW
	_size = _size_of(_bag)


func _light_it(is_held: bool = true) -> void:
	for node: Node in [_thing] + _thing.find_children("*", "Node3D", true, false):
		if node is JoinedShadow:
			(node as JoinedShadow).hold_back(is_held)
		elif node is GeometryInstance3D:
			var part := node as GeometryInstance3D
			part.layers |= LAYER
			if not is_held:
				continue
			_shadowless[part] = part.cast_shadow
			part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_above = _lamp(Vector3(-0.35, 1.5, -0.55))
	_behind = _lamp(Vector3(0.25, 0.55, 0.95))
	set_sky(Vector3.ONE, 0.0)


## A light for what is in the hands and for nothing else. The layer keeps it off the walls, but bounced light and mist do not ask for layers:
## with a share in those it lights up a dark room as a ceiling lamp would.
static func own_light() -> OmniLight3D:
	var light := OmniLight3D.new()
	light.light_cull_mask = LAYER
	light.light_specular = 0.1
	light.light_indirect_energy = 0.0
	light.light_volumetric_fog_energy = 0.0
	light.omni_range = 3.5
	light.omni_attenuation = 0.0
	return light


func _lamp(at: Vector3) -> OmniLight3D:
	var light: OmniLight3D = own_light()
	light.light_energy = 0.0
	add_child(light)
	light.position = at
	return light


## It hangs from the hand and comes a little after it.
func _process(delta: float) -> void:
	if _shown_dark != dark:
		set_sky(_sky, _open)   # a lamp was lit or put out meanwhile
	if _bag == null or delta <= 0.0:
		return
	delta = minf(delta, 0.05)
	var hand: Vector3 = global_position
	if _was != Vector3.INF and hand.distance_to(_was) < 0.5:
		var moved: Vector3 = global_basis.inverse() * (hand - _was) / BAG_LENGTH
		_swing -= Vector2(moved.x, moved.z)
		_swing_speed += (-_swing * (9.81 / BAG_LENGTH) - _swing_speed * 2.6) * delta
		_swing = (_swing + _swing_speed * delta).limit_length(0.30)
	_was = hand
	_bag.basis = Basis.from_euler(Vector3(-_swing.y, 0.0, _swing.x)) * Basis(Vector3.UP, BAG_YAW)


## How large it is, in its own measure, without what lies round it on the floor.
static func _size_of(thing: Node3D) -> AABB:
	var size := AABB()
	var is_first: bool = true
	for node: Node in [thing] + thing.find_children("*", "MeshInstance3D", true, false):
		var part := node as MeshInstance3D
		if part == null or part.mesh == null or str(part.name) == "Drift":
			continue
		var place := Transform3D.IDENTITY
		var up: Node = part
		while up != thing and up is Node3D:
			place = (up as Node3D).transform * place
			up = up.get_parent()
		var box: AABB = place * part.mesh.get_aabb()
		size = box if is_first else size.merge(box)
		is_first = false
	return size
