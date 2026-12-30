extends Node3D
## Jocke's diesel generator, outside the garage door. It shows what it is told: start(),
## stop(), plug_in(). It never decides anything, and it is hidden until put_out().
##
## The cord has to be pulled three times. The sound generator_start_1 has the pulls at the
## same moments, and `running` is sent when the engine has caught.

signal running
signal stopped
signal gave_up   ## overloaded: the moment its switch goes over

const PULLS: Array[float] = [0.25, 1.95, 3.75]
const CAUGHT := 4.15
const STOP_SECONDS := 1.9
const LABOUR_SECONDS := 1.5     ## how long it fights a load that is too much for it
const PULL_LENGTH := 0.46
const VOLTS_ANGLE := deg_to_rad(20.0)     ## where the needle stands at 230 V
const REST_ANGLE := deg_to_rad(-48.0)
const FLAP_OPEN := deg_to_rad(-118.0)
const FOLDER := "res://assets/sounds/"

@export var lead: NodePath        ## the outdoor lead and what is at its far end
@export var door: NodePath        ## what it is heard through

var _parts: Dictionary[String, Node3D] = {}
var _rest: Dictionary[String, Transform3D] = {}
var _model: Node3D
var _model_rest: Transform3D
var _run: AudioStreamPlayer3D
var _run_wall: AudioStreamPlayer3D
var _once: AudioStreamPlayer3D
var _smoke: GPUParticles3D
var _lamp: StandardMaterial3D
var _on: bool = false
var _gives_up_after: float = LABOUR_SECONDS
var _labour: float = -1.0  # seconds since it was asked for too much, below 0 when it is not
var _speed: float = 0.0    # 0 still, 1 at its working speed
var _clock: float = 0.0
var _needle: float = REST_ANGLE
var _pull: float = 0.0
var _outlet: int = 0
var _stands: bool = false     ## on the drive, with the lead beside it
var _start_tween: Tween
var _cord: MeshInstance3D
var _open: float = 0.0


func _ready() -> void:
	_model = get_node("Model") as Node3D
	_model_rest = _model.transform
	for part: String in ["PullHandle", "Needle", "Led_Run", "Flap_1", "Flap_2", "Needle_Pivot", "Flap_Pivot_1", "Flap_Pivot_2", "Cord_Exit"]:
		_parts[part] = find_child(part, true, false) as Node3D
		_rest[part] = _parts[part].transform
	_lamp = StandardMaterial3D.new()
	_lamp.albedo_color = Color("4fe06a")
	_lamp.emission_enabled = true
	_lamp.emission = Color("4fe06a")
	_lamp.emission_energy_multiplier = 1.6
	_run = _voice("generator_run", true)
	_run_wall = _voice("generator_run_wall", true)
	_once = _voice("", false)
	_smoke = get_node("Smoke") as GPUParticles3D
	_smoke.emitting = false
	# Whoever clicks the tank or the frame means the cord. The outlets come first where they are.
	(get_node("StartGenerator") as Interactable).answer_for([_model])
	var cylinder := CylinderMesh.new()
	cylinder.top_radius = 0.0022
	cylinder.bottom_radius = 0.0022
	cylinder.height = 1.0
	cylinder.radial_segments = 6
	_cord = MeshInstance3D.new()
	_cord.mesh = cylinder
	var string := StandardMaterial3D.new()
	string.albedo_color = Color("b9b3a2")
	_cord.material_override = string
	_model.add_child(_cord)
	_turn_needle(REST_ANGLE)
	_show_pull(0.0)
	var gate: Node = get_node_or_null(door)
	if gate != null:
		gate.connect("moved", _on_door_moved)
	_on_door_moved(0.0)
	visible = false
	_show_lead(false)


## Rolled into its place, or away.
func put_out(there: bool) -> void:
	visible = there
	_stands = there
	_use("StartGenerator", there)
	_use("UseOutlet", there)
	if not there:
		_still()
		plug_in(0)


func is_running() -> bool:
	return _on


## The outdoor lead in outlet 1 or 2, or 0 for pulled out.
func plug_in(outlet: int) -> void:
	_outlet = outlet
	for n: int in [1, 2]:
		var flap: String = "Flap_%d" % n
		var pivot: Vector3 = _rest["Flap_Pivot_%d" % n].origin
		var turn := Basis(Vector3.RIGHT, FLAP_OPEN if n == outlet else 0.0)
		_parts[flap].transform = Transform3D(turn, pivot) * Transform3D(Basis.IDENTITY, -pivot) * _rest[flap]
	_show_lead(_stands)


## Pull the cord until it catches. `running` comes when it does.
func start(at_once: bool = false) -> void:
	if _on or (_start_tween != null and _start_tween.is_running()):
		return
	if at_once or not is_inside_tree():
		_catch(1.0)
		return
	_play_once("generator_start_1")
	_start_tween = create_tween()
	var at: float = 0.0
	for pull: float in PULLS:
		_start_tween.tween_interval(pull - at)
		_start_tween.tween_method(_show_pull, 0.0, 1.0, 0.24).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		_start_tween.tween_method(_show_pull, 1.0, 0.0, 0.42).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		at = pull + 0.66
	_start_tween.parallel().tween_callback(_catch.bind(0.35)).set_delay(CAUGHT - PULLS[-1] - 0.24)


func stop() -> void:
	if not _on:
		return
	_still()
	_play_once("generator_stop_1")
	stopped.emit()


## More is asked of it than it can give: it goes down in speed, shakes, smokes black, and then
## its switch goes over and it is still.
func overload(seconds: float = LABOUR_SECONDS) -> void:
	if not _on or _labour >= 0.0:
		return
	_labour = 0.0
	_gives_up_after = seconds
	_smoke.amount_ratio = 1.0
	_smoke.speed_scale = 1.7
	(_smoke.get_node("Black") as GPUParticles3D).restart()


func is_overloaded() -> bool:
	return _labour >= 0.0


func _catch(speed: float) -> void:
	_on = true
	_speed = speed
	_smoke.emitting = true
	for loop: AudioStreamPlayer3D in [_run, _run_wall]:
		loop.play()
	(_parts["Led_Run"] as MeshInstance3D).material_override = _lamp
	running.emit()


func _still() -> void:
	_on = false
	_labour = -1.0
	_smoke.speed_scale = 1.0
	if _start_tween != null:
		_start_tween.kill()
	_show_pull(0.0)
	_once.stop()
	_run.stop()
	_run_wall.stop()
	_smoke.emitting = false
	(_parts["Led_Run"] as MeshInstance3D).material_override = null


func _process(delta: float) -> void:
	if not visible:
		return
	_clock += delta
	if _labour >= 0.0:
		_labour += delta
		_speed = move_toward(_speed, 0.30, delta / (_gives_up_after + 0.2))
		(_parts["Led_Run"] as MeshInstance3D).material_override = _lamp if fmod(_labour, 0.17) < 0.10 else null
		if _labour > _gives_up_after:
			gave_up.emit()
			stop()
			return
	else:
		_speed = move_toward(_speed, 1.0 if _on else 0.0, delta / (1.6 if _on else STOP_SECONDS))
	# One cylinder on two rubber feet: it hops, and most of all when it is slow.
	var shake: float = _speed * (1.0 - 0.6 * _speed) * 4.0 if _speed > 0.0 else 0.0
	var beat: float = _clock * TAU * 11.0
	_model.transform = _model_rest * Transform3D(Basis(Vector3(0, 0, 1), sin(beat) * 0.0011 * shake),
			Vector3(sin(beat * 0.73) * 0.0004, absf(sin(beat * 0.5)) * 0.0011, 0) * shake)
	if _on:
		_show_loudness()
	var volts: float = lerpf(REST_ANGLE, VOLTS_ANGLE, _speed * _speed) + sin(_clock * 9.0) * 0.012 * _speed
	_needle = lerpf(_needle, volts, 1.0 - exp(-delta * 7.0))
	_turn_needle(_needle)


func _turn_needle(angle: float) -> void:
	# Seen from the front, more volts is to the right.
	var pivot: Vector3 = _rest["Needle_Pivot"].origin
	_parts["Needle"].transform = Transform3D(Basis(Vector3(0, 0, 1), -angle), pivot) * Transform3D(Basis.IDENTITY, -pivot) * _rest["Needle"]


## The handle comes out toward whoever pulls, up and away from the engine.
func _show_pull(out: float) -> void:
	_pull = out
	var way := Vector3(-0.38, 0.55, 0.74).normalized() * PULL_LENGTH * out
	_parts["PullHandle"].transform = Transform3D(Basis.IDENTITY, way) * _rest["PullHandle"]
	_cord.visible = out > 0.01
	if out > 0.01:
		var up: Vector3 = way.normalized()
		var side: Vector3 = up.cross(Vector3.RIGHT).normalized()
		_cord.transform = Transform3D(Basis(side.cross(up) * -1.0, up * way.length(), side), _rest["Cord_Exit"].origin + way * 0.5)


func _show_lead(there: bool) -> void:
	var node: Node3D = get_node_or_null(lead) as Node3D
	if node == null:
		return
	node.visible = there
	for n: int in [0, 1, 2]:
		var end: Node3D = node.get_node_or_null("End_%d" % n) as Node3D
		if end != null:
			end.visible = n == _outlet


func _use(spot: String, on: bool) -> void:
	var node: Node = get_node_or_null(spot)
	if node != null:
		node.set("enabled", on)


## Behind the shut door only the dull half of the noise comes through.
func _on_door_moved(open: float) -> void:
	_open = open
	_show_loudness()
	_once.volume_db = lerpf(-11.0, 0.0, open)


## The loop comes up from the first strokes: slower, lower and weaker until it has its speed.
func _show_loudness() -> void:
	var level: float = lerpf(0.55, 1.0, _speed)
	_run.volume_db = linear_to_db(maxf(sqrt(_open) * level, 0.0001))
	_run_wall.volume_db = linear_to_db(maxf(sqrt(1.0 - _open) * level, 0.0001))
	for loop: AudioStreamPlayer3D in [_run, _run_wall]:
		loop.pitch_scale = lerpf(0.42, 1.0, _speed)


func _voice(sound: String, loop: bool) -> AudioStreamPlayer3D:
	var player := AudioStreamPlayer3D.new()
	if sound != "":
		var stream: AudioStreamWAV = (load(FOLDER + sound + ".wav") as AudioStreamWAV).duplicate() as AudioStreamWAV
		if loop:
			stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
			stream.loop_end = int(stream.get_length() * float(stream.mix_rate)) - 1  # the last sample played, not the one after it
		player.stream = stream
	player.unit_size = 5.0
	player.max_distance = 30.0
	add_child(player)
	player.position = Vector3(0, 0.35, 0)
	return player


func _play_once(sound: String) -> void:
	_once.stream = load(FOLDER + sound + ".wav") as AudioStream
	_once.play()
