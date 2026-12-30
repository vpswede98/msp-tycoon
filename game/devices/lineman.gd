class_name Lineman
extends Node3D
## The man from the power company, on a ladder at the pole in the corner of the garden, by the street. He is there
## from the moment the power is gone, so whoever looks up there sees a small light that moves a little. Nobody
## mentions him.
## gets_it() shows what the arc does to him: a jerk, a shout, backwards off the ladder and into the hedge. His
## helmet rolls out on the lawn with its lamp on, and in that light he gets up again and walks away. He decides
## nothing: StreetSurge says when.
##
## The model is stiff parts (tools/blender/make_lineman.py). They are put on each other here, and every part
## follows the pose of the moment, a heavy one more slowly than a light one.

signal shouts      ## the moment for each of his sounds
signal screams
signal lands
signal grumbles

## Everything is measured from the foot of the pole, with the ladder on its +X side and the garage at +Z. The
## place stands turned about, so in the garden the ladder is west of the pole and the hedge behind him.
const POLE := Vector3(-4.40, 0.35, 14.10)
const POLE_X := 0.15            ## where the ladder touches it
const LADDER_FOOT := Vector3(1.44, -0.02, 0.0)
const LADDER_LONG := 6.25
const FEET := Vector3(0.54, 5.04, 0.0)
const HIPS := 0.93              ## over his soles
const GROUND := 0.30            ## where his hips are when he lies in the hedge
const BEHIND := -0.27           ## the ground on the other side of it

## Seconds from the first strike.
const SHOUTS_AT := 0.25
const TIPS_AT := 1.12
const SCREAMS_AT := 1.36
const LETS_GO_AT := 1.62        ## his boots leave the rung, and one of them kicks it
const LADDER_GOES_AT := 1.80
const LADDER_DOWN_AT := 2.95
const GETS_UP_AT := 4.45
const WALKS_AT := 5.75
const GONE_AT := 26.0           ## far down the street, where nobody sees him any more

const TIPS_TO := deg_to_rad(36.0)
const SPIN := 1.25              ## radians a second in the air
const FALLS := 6.6              ## slower than it was. It has to be seen
const ASIDE := -0.72            ## metres a second toward the hedge
const WALK := 0.95
## The helmet, from where he landed: how long it rolls, and where it lies then, with its light on the hedge.
const ROLLS := 1.05
const RESTS := Vector3(2.55, 0.12, 0.92)
const OWN_LAYER := 1 << 14      ## the arc is an arm's length from him. He has lights of his own, see StreetSurge

## Degrees for each part. x is forward and up when negative, z is out to his left when positive.
const WORKS: Dictionary[String, Vector3] = {
	"Torso": Vector3(7, 0, 0), "Head": Vector3(-16, 0, 0), "UpperArmL": Vector3(-126, 0, 6), "ForearmL": Vector3(-34, 0, 0),
	"UpperArmR": Vector3(-98, 0, -4), "ForearmR": Vector3(-30, 0, 0), "ThighL": Vector3(-34, 0, 2), "ShinL": Vector3(44, 0, 0),
	"ThighR": Vector3(-5, 0, -2), "ShinR": Vector3(9, 0, 0)}
const GETS_A_SHOCK: Dictionary[String, Vector3] = {
	"Torso": Vector3(-13, 0, 0), "Head": Vector3(-26, 0, 0), "UpperArmL": Vector3(-118, 0, 34), "ForearmL": Vector3(-8, 0, 0),
	"UpperArmR": Vector3(-112, 0, -38), "ForearmR": Vector3(-8, 0, 0), "ThighL": Vector3(-6, 0, 3), "ShinL": Vector3(5, 0, 0),
	"ThighR": Vector3(0, 0, -3), "ShinR": Vector3(3, 0, 0)}
const TIPS: Dictionary[String, Vector3] = {
	"Torso": Vector3(22, 0, 0), "Head": Vector3(18, 0, 0), "UpperArmL": Vector3(-52, 0, 88), "ForearmL": Vector3(-16, 0, 0),
	"UpperArmR": Vector3(-46, 0, -92), "ForearmR": Vector3(-20, 0, 0), "ThighL": Vector3(-8, 0, 4), "ShinL": Vector3(6, 0, 0),
	"ThighR": Vector3(-74, 0, -4), "ShinR": Vector3(82, 0, 0)}
const IN_THE_AIR: Dictionary[String, Vector3] = {
	"Torso": Vector3(4, 0, 0), "Head": Vector3(24, 0, 0), "UpperArmL": Vector3(-30, 0, 118), "ForearmL": Vector3(-10, 0, 0),
	"UpperArmR": Vector3(-24, 0, -104), "ForearmR": Vector3(-24, 0, 0), "ThighL": Vector3(-46, 0, 12), "ShinL": Vector3(38, 0, 0),
	"ThighR": Vector3(-66, 0, -8), "ShinR": Vector3(4, 0, 0)}
const STANDS: Dictionary[String, Vector3] = {
	"Torso": Vector3(12, 0, 5), "Head": Vector3(-4, 0, 4), "UpperArmL": Vector3(8, 0, 10), "ForearmL": Vector3(-14, 0, 0),
	"UpperArmR": Vector3(28, 0, -24), "ForearmR": Vector3(-96, 0, 0), "ThighL": Vector3(-6, 0, 3), "ShinL": Vector3(12, 0, 0),
	"ThighR": Vector3(-4, 0, -3), "ShinR": Vector3(8, 0, 0)}
## How fast a part gets where it wants, in parts of the way for each second.
const QUICK: Dictionary[String, float] = {
	"Torso": 7.0, "Head": 9.0, "UpperArmL": 10.0, "UpperArmR": 11.0, "ForearmL": 13.0, "ForearmR": 13.0,
	"ThighL": 8.0, "ThighR": 12.0, "ShinL": 9.0, "ShinR": 15.0}
const ON_WHAT: Dictionary[String, String] = {
	"Torso": "Pelvis", "Head": "Torso", "UpperArmL": "Torso", "UpperArmR": "Torso", "ForearmL": "UpperArmL", "ForearmR": "UpperArmR",
	"ThighL": "Pelvis", "ThighR": "Pelvis", "ShinL": "ThighL", "ShinR": "ThighR"}

const LAMP := Color("ffe3b0")

var _body: Node3D               ## turns round his hips
var _ladder: Node3D
var _parts: Dictionary[String, Node3D] = {}
var _angles: Dictionary[String, Vector3] = {}
var _lamp: Node3D
var _helmet: Node3D
var _helmet_on: Transform3D     ## on his head
var _came_off: Transform3D
var _rolled: float = -1.0       ## seconds since it came off
var _beam: SpotLight3D
var _glass: StandardMaterial3D
var _glow: StandardMaterial3D
var _glow_card: MeshInstance3D
var _clock: float = -1.0        ## from the first strike, below 0 when nothing has happened to him
var _idle: float = 0.0
var _down: bool = false          ## he has landed
var _facing: float = deg_to_rad(-90.0)
var _speed := Vector3.ZERO
var _turned: float = 0.0
var _spin: float = 0.0


func _ready() -> void:
	transform = Transform3D(Basis(Vector3.UP, PI), POLE)
	_ladder = (load("res://assets/models/lineman_ladder.glb") as PackedScene).instantiate() as Node3D
	add_child(_ladder)
	_body = Node3D.new()
	add_child(_body)
	var model: Node3D = (load("res://assets/models/lineman.glb") as PackedScene).instantiate() as Node3D
	_body.add_child(model)
	model.position.y = -HIPS
	for part: String in ON_WHAT.keys() + ["Pelvis"]:
		_parts[part] = model.find_child(part, true, false) as Node3D
	for part: String in ON_WHAT:
		_parts[part].reparent(_parts[ON_WHAT[part]], true)
		_angles[part] = WORKS[part]
	for mesh: Node in find_children("*", "MeshInstance3D", true, false):
		(mesh as MeshInstance3D).layers = OWN_LAYER
	_lamp = model.find_child("Lamp", true, false) as Node3D
	_helmet = model.find_child("Helmet", true, false) as Node3D
	_helmet.reparent(_parts["Head"], true)
	_lamp.reparent(_helmet, true)
	_helmet_on = _helmet.transform
	_make_lamp()
	set_there(false)


## Is he up there? When he has fallen he is not, and his ladder lies where it fell. While he is on his way
## nothing changes.
func set_there(up: bool, ladder_down: bool = false) -> void:
	if (_clock >= 0.0 and not up and ladder_down) or (up and is_up_there()):
		return
	_clock = -1.0
	_down = false
	_facing = deg_to_rad(-90.0)
	_speed = Vector3.ZERO
	_turned = 0.0
	_spin = 0.0
	visible = up or ladder_down
	_body.visible = up
	set_process(visible)
	_stand_ladder(1.0 if ladder_down else 0.0)
	_wear_the_helmet(not ladder_down)
	if up:
		for part: String in ON_WHAT:
			_angles[part] = WORKS[part]
		_put(FEET, 0.0)
		_show_pose()
	_show_lamp(1.0 if visible else 0.0)


func gets_it() -> void:
	if not _body.visible:
		set_there(true)
	_clock = 0.0
	_down = false


## Where his mouth is: what he says comes from there.
func mouth() -> Vector3:
	return _parts["Head"].global_position


func is_up_there() -> bool:
	return visible and _body.visible and _clock < 0.0


## Where he is now.
func hips() -> Vector3:
	return _body.global_position


func _process(delta: float) -> void:
	_idle += delta
	if _clock < 0.0:
		if _body.visible:
			_works(delta)
		else:
			_show_lamp(1.0)
		return
	var before: float = _clock
	_clock += delta
	for moment: Array in [[SHOUTS_AT, shouts], [SCREAMS_AT, screams], [GETS_UP_AT, grumbles]]:
		if before < float(moment[0]) and _clock >= float(moment[0]):
			(moment[1] as Signal).emit()
	if _clock < LETS_GO_AT:
		_hangs_on(delta)
	elif not _down:
		_falls(delta)
	elif _clock >= GETS_UP_AT:
		_walks_off(delta)
	if _rolled >= 0.0:
		_rolled += delta
		_roll_the_helmet(minf(_rolled / ROLLS, 1.0))
		_show_lamp(1.0)
	if _clock > LADDER_GOES_AT:
		_stand_ladder(clampf((_clock - LADDER_GOES_AT) / (LADDER_DOWN_AT - LADDER_GOES_AT), 0.0, 1.0))
	if _clock > GONE_AT:
		_clock = -1.0
		set_there(false, true)


## Before: he screws something, looks at it, and looks down for the next thing. Never the same twice in a row.
func _works(delta: float) -> void:
	var pose: Dictionary[String, Vector3] = WORKS.duplicate()
	var t: float = _idle
	var looks_down: float = smoothstep(0.80, 0.95, sin(t * 0.37) * 0.6 + sin(t * 0.23 + 1.3) * 0.5)
	var turns_it: float = sin(t * 5.1) * smoothstep(-0.1, 0.5, sin(t * 0.61)) * (1.0 - looks_down)
	pose["Head"] += Vector3(46.0 * looks_down + 3.0 * sin(t * 0.9), -30.0 + 24.0 * sin(t * 0.31 + 0.6) - 12.0 * looks_down, 0)
	pose["UpperArmL"] += Vector3(62.0 * looks_down, 0, 5.0 * turns_it)
	pose["ForearmL"] += Vector3(-34.0 * looks_down, 24.0 * turns_it, 0)
	pose["Torso"] += Vector3(3.0 * looks_down, 5.0 * looks_down, 1.2 * sin(t * 0.53))
	_toward(pose, delta, 0.35)
	_show_lamp(1.0)


## He is stiff and shakes for as long as the arc holds, and then his weight goes backwards over his heels.
func _hangs_on(delta: float) -> void:
	var tips: float = maxf(_clock - TIPS_AT, 0.0) / (LETS_GO_AT - TIPS_AT)
	var pose: Dictionary[String, Vector3] = GETS_A_SHOCK.duplicate() if tips <= 0.0 else TIPS.duplicate()
	if tips <= 0.0:
		for part: String in pose:
			pose[part] += Vector3(sin(_clock * 71.0 + part.length()), 0, sin(_clock * 83.0 + part.length() * 2.0)) * 7.0
	else:
		# The arms go round, both the same way, as they do.
		var round_and_round: float = _clock * 15.0
		pose["UpperArmL"] += Vector3(38.0 * sin(round_and_round), 0, 26.0 * cos(round_and_round))
		pose["UpperArmR"] += Vector3(38.0 * sin(round_and_round + 0.7), 0, -26.0 * cos(round_and_round + 0.7))
		if tips > 0.78:
			pose["ThighR"] = Vector3(-66, 0, -4)  # and there is the kick
			pose["ShinR"] = Vector3(2, 0, 0)
	_toward(pose, delta, 2.2 if tips <= 0.0 else 1.3)
	_turned = TIPS_TO * pow(tips, 2.2)
	_put(FEET + Vector3(0, 0, -0.10 * tips * tips), _turned)
	_spin = TIPS_TO * 2.2 / (LETS_GO_AT - TIPS_AT)
	_speed = Vector3(cos(TIPS_TO), -sin(TIPS_TO), 0) * _spin * (HIPS - 0.05) + Vector3(0, 0, ASIDE)
	_show_lamp(1.0)


func _falls(delta: float) -> void:
	var t: float = _clock - LETS_GO_AT
	var pose: Dictionary[String, Vector3] = IN_THE_AIR.duplicate()
	pose["UpperArmL"] += Vector3(44.0 * sin(t * 17.0), 0, 20.0 * cos(t * 17.0))
	pose["UpperArmR"] += Vector3(44.0 * sin(t * 15.0 + 1.0), 0, -20.0 * cos(t * 15.0 + 1.0))
	pose["ThighL"] += Vector3(26.0 * sin(t * 12.0), 0, 0)
	pose["ThighR"] += Vector3(26.0 * sin(t * 12.0 + PI) * smoothstep(0.1, 0.3, t), 0, 0)
	_toward(pose, delta, 1.0)
	_speed.y -= FALLS * delta
	_spin = lerpf(_spin, SPIN, 1.0 - exp(-delta * 9.0))
	_turned += _spin * delta
	_facing -= 0.4 * delta
	_body.position += _speed * delta
	_body.basis = Basis(Vector3.BACK, -_turned) * Basis(Vector3.UP, _facing)
	_show_lamp(1.0)
	if _body.position.y <= GROUND:
		_body.position.y = GROUND
		_down = true
		_wear_the_helmet(false)
		_rolled = 0.0
		lands.emit()


## Up on his knees and then on his feet, in the middle of the hedge. A look at the garage that did it, and away
## along the street without his helmet. He has hurt his pride and one knee.
func _walks_off(delta: float) -> void:
	var up: float = smoothstep(0.0, 1.0, (_clock - GETS_UP_AT) / 0.85)
	var goes: float = maxf(_clock - WALKS_AT, 0.0)
	var from: Vector3 = _body.position
	var step: float = goes * 5.6
	var limp: float = absf(sin(step * 0.5)) * 0.05 + 0.05 * maxf(sin(step), 0.0)
	var pose: Dictionary[String, Vector3] = STANDS.duplicate()
	if goes > 0.0:
		pose["ThighL"] += Vector3(-24.0 * sin(step), 0, 0)
		pose["ThighR"] += Vector3(16.0 * sin(step), 0, 0)
		pose["Torso"] += Vector3(0, 0, 6.0 * sin(step))
		if fmod(goes, 3.1) > 2.2:
			pose["Head"] += Vector3(0, 58, 0)  # he looks back over the hedge at them once more
	else:
		pose["Head"] += Vector3(4.0 * sin(_clock * 9.0), 13.0 * sin(_clock * 4.3), 0)
	_toward(pose, delta, 0.8)
	var ahead := Vector3(1.0, 0, -0.16).normalized()
	from += ahead * WALK * delta * smoothstep(0.0, 0.7, goes) * (0.6 + 0.4 * absf(sin(step)))
	from.y = lerpf(GROUND, HIPS + BEHIND - 0.03 - limp, up)
	_body.position = from
	# First toward the garage, then the way he goes.
	var at_them: float = atan2(-6.8, 7.2)
	_facing = lerp_angle(at_them, atan2(ahead.x, ahead.z), smoothstep(0.0, 0.9, goes))
	_body.basis = Basis(Vector3.UP, _facing) * Basis(Vector3.RIGHT, lerpf(deg_to_rad(62.0), 0.0, up))


## With his soles at `feet`, leaning back by `turned` round them.
func _put(feet: Vector3, turned: float) -> void:
	var leans := Basis(Vector3.BACK, -turned)
	_body.position = feet + leans * Vector3(0, HIPS - 0.05, 0)
	_body.basis = leans * Basis(Vector3.UP, _facing)


## On his head, or by itself on the lawn.
func _wear_the_helmet(yes: bool) -> void:
	if yes:
		_helmet.reparent(_parts["Head"], false)
		_helmet.transform = _helmet_on
		_rolled = -1.0
	else:
		_helmet.reparent(self, true)
		_came_off = _helmet.transform
		if _clock < 0.0:
			_roll_the_helmet(1.0)


## Out of the hedge in two hops and over the grass, round and round, until it lies on its side.
func _roll_the_helmet(part: float) -> void:
	var goes: float = 1.0 - pow(1.0 - part, 2.0)
	var at: Vector3 = _came_off.origin.lerp(RESTS, goes)
	at.y = lerpf(maxf(_came_off.origin.y, 0.75), RESTS.y, smoothstep(0.0, 0.30, part)) + 0.16 * absf(sin(part * TAU)) * maxf(0.62 - part, 0.0)
	# It lies with the lamp toward the hedge where he is, and looks up a little.
	var rest := Basis(Vector3.UP, deg_to_rad(168.0)) * Basis(Vector3.RIGHT, deg_to_rad(-16.0)) * Basis(Vector3.BACK, deg_to_rad(24.0))
	var left: float = pow(1.0 - part, 1.6)
	_helmet.transform = Transform3D(Basis(Vector3.UP, 5.5 * left) * Basis(Vector3.RIGHT, 9.0 * left) * rest, at)


func _toward(pose: Dictionary[String, Vector3], delta: float, haste: float) -> void:
	for part: String in ON_WHAT:
		_angles[part] = _angles[part].lerp(pose[part], 1.0 - exp(-delta * QUICK[part] * haste))
	_show_pose()


func _show_pose() -> void:
	for part: String in ON_WHAT:
		_parts[part].basis = Basis.from_euler(_angles[part] * (PI / 180.0))


## 0 as he left it against the pole, 1 on the ground. Its foot goes out and its top comes down along the pole.
func _stand_ladder(down: float) -> void:
	var stands: float = asin((LADDER_FOOT.x - POLE_X) / LADDER_LONG)
	var leans: float = lerpf(stands, deg_to_rad(89.0), pow(down, 2.3))
	var foot := Vector3(POLE_X + sin(leans) * LADDER_LONG, LADDER_FOOT.y + 0.05 * down, LADDER_FOOT.z)
	_ladder.transform = Transform3D(Basis(Vector3.BACK, leans) * Basis(Vector3.UP, PI / 2.0), foot)


func _make_lamp() -> void:
	_glass = StandardMaterial3D.new()
	_glass.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var pane := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.05, 0.036, 0.012)
	pane.mesh = box
	pane.material_override = _glass
	pane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_lamp.add_child(pane)
	_glow = StreetSurge.glow_material(true)
	_glow_card = MeshInstance3D.new()
	var card := QuadMesh.new()
	card.size = Vector2.ONE * 0.7
	_glow_card.mesh = card
	_glow_card.material_override = _glow
	_glow_card.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_lamp.add_child(_glow_card)
	_beam = SpotLight3D.new()
	_beam.light_color = LAMP
	_beam.spot_range = 7.5
	_beam.spot_angle = 40.0
	_beam.spot_attenuation = 1.2
	_beam.light_volumetric_fog_energy = 0.6
	_beam.light_indirect_energy = 0.0
	_lamp.add_child(_beam)
	_beam.rotation.y = PI  # a light shines along -Z and he looks along +Z


## How bright the lamp is, and how much of it goes toward whoever looks.
func _show_lamp(level: float) -> void:
	_beam.visible = level > 0.01
	_beam.light_energy = 7.0 * level
	var camera: Camera3D = get_viewport().get_camera_3d() if is_inside_tree() else null
	var at_us: float = 1.0
	if camera != null:
		var toward: Vector3 = (camera.global_position - _lamp.global_position).normalized()
		_glow_card.global_position = _lamp.global_position + toward * 0.22  # in front of his helmet
		at_us = clampf(0.70 + 0.60 * _lamp.global_basis.z.normalized().dot(toward), 0.25, 1.0)
	_glass.albedo_color = Color(LAMP.r, LAMP.g, LAMP.b) * (0.2 + 4.0 * level)
	_glow.albedo_color = Color(LAMP.r, LAMP.g, LAMP.b) * (1.4 * level * at_us)
	_glow_card.visible = level > 0.01
