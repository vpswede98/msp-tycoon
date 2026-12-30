extends SceneTree
## The telephone on the bench lies on the last trace. While it rings it is what a click there means, and when it is quiet the paper can be
## read. The paper is gone on another day. And Jocke keeps what he has noticed to himself until the call has been answered.
##   godot --headless --audio-driver Dummy --path . --script res://tests/phone_wins_smoke.gd
## Prints PHONE_WINS_OK and exits 0, or lists what failed and exits 1.

const SAVE := "user://phone_wins_smoke.json"
const WAIT := 60.0       ## seconds of real time at the most, for each thing that is waited for

var _failed: int = 0
var _game: GarageGame


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	if not ok:
		_failed += 1
		print("  FAILED: " + what)


func _run() -> void:
	GarageGame.save_path = SAVE
	await _start(JSON.parse_string(FileAccess.get_file_as_string("res://tests/saves/v5_two_networks.json")) as Dictionary)
	_the_phone_and_the_paper()
	await _another_day()
	await _stop()
	var story: RefCounted = (load("res://tests/case_care_c2.gd") as GDScript).new()
	await _start((story.call("at", "monday") as GameHost).to_save())
	_he_waits_for_the_call()
	await _stop()
	for left: String in [SAVE, SAVE + ".tmp"]:
		if FileAccess.file_exists(left):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(left))
	print("PHONE_WINS_OK" if _failed == 0 else "PHONE_WINS_FAILED %d" % _failed)
	quit(0 if _failed == 0 else 1)


func _start(save: Dictionary) -> void:
	SaveFile.write(save, SAVE)
	_game = (load("res://game/garage/garage.tscn") as PackedScene).instantiate() as GarageGame
	root.add_child(_game)
	for i: int in 30:
		await process_frame
	_check(await _until(func() -> bool: return not _game._intro_up and not _game._day_busy), "the evening has begun")


func _stop() -> void:
	_game.queue_free()
	await process_frame
	await process_frame


func _until(what: Callable) -> bool:
	var began: int = Time.get_ticks_msec()
	while not bool(what.call()):
		if Time.get_ticks_msec() - began > int(WAIT * 1000.0):
			return false
		await process_frame
	return true


func _freeze(on: bool) -> void:
	_game.set_process(not on)
	_game.set_physics_process(not on)
	_game._player.set_process(not on)
	_game._player.set_physics_process(not on)


func _the_phone_and_the_paper() -> void:
	_freeze(true)
	var outing: Outing = _game._places.outing
	var phone := _game.get_node("Mobile") as Node3D
	var spot := phone.get_node("UsePhone") as Interactable
	phone.visible = true
	spot.enabled = true
	_game._trace_paper.visible = true
	var paper := _game._trace_paper.get_node("ReadTrace") as Interactable
	paper.enabled = true
	outing.set("_ringing", true)
	var camera: Camera3D = _game._player.camera()
	for eye: Vector3 in [Vector3(0.0, 0.72, 0.55), Vector3(0.35, 0.72, 0.60), Vector3(-0.35, 0.72, 0.75)]:
		camera.global_position = phone.global_position + eye
		var missed: int = 0
		for x: int in range(-2, 3):
			for z: int in range(-4, 5):
				camera.look_at(phone.global_transform * Vector3(0.011 * x, 0.015, 0.012 * z))
				missed += 0 if _game._look_target() == spot else 1
		_check(missed == 0, "seen from %s, %d of 45 places on the ringing phone are not the phone" % [eye, missed])
	# Its yellow tag, that hangs over the paper.
	var marks := _game._marks as GuideMarks
	_game._marks.visible = true
	marks.show_marks([outing.mark_for_phone()] as Array[Dictionary])
	camera.look_at(phone.global_position)
	marks._process(0.016)
	var tag: Node3D = marks.call("_shown", (marks.get("_marks") as Array)[0]) as Node3D
	var seen: int = 0
	for up: int in range(-4, 9):
		camera.look_at(tag.global_position + Vector3(0, 0.01 * up, 0))
		if str(marks.aimed_at(camera).get("kind", "")) == "phone":
			seen += 1
			_check(_game._look_target() == spot, "the tag of the phone is the phone, %d cm up" % up)
	_check(seen > 0, "the tag can be aimed at")
	marks.show_marks([] as Array[Dictionary])
	outing.set("_ringing", false)
	camera.look_at(paper.global_position)
	_check(_game._look_target() == paper, "when it is quiet the paper can be read")
	_freeze(false)


func _another_day() -> void:
	_game._last_ping = {"code": "OK", "title": "It answers.", "forward": [], "target": "192.168.1.1"}
	_game._trace_paper.visible = true
	var day: int = int(_game._firm()["day"])
	Engine.time_scale = 4.0
	_game._evenings._end_day(-1)
	_check(await _until(func() -> bool: return int(_game._firm()["day"]) != day and not _game._day_busy), "it is another day")
	Engine.time_scale = 1.0
	_check(not _game._trace_paper.visible and _game._last_ping.is_empty(), "the old trace is gone")


## The Monday after the night, in the garage, when Zeb calls just then.
func _he_waits_for_the_call() -> void:
	_freeze(true)
	var talk: Talk = _game._talk
	var state: Dictionary = _game._state
	state["place"]["at"] = "garage"
	state["firm"]["care"]["done"][Care.MONDAY] = int(state["firm"]["day"])
	(state["firm"]["seen"] as Dictionary).erase("remark_light_out")
	_check(CareLines.remarks(state).has("light_out"), "he has something to say about the lamps")
	if not state["firm"].has("zeb"):
		state["firm"]["zeb"] = {}
	state["firm"]["zeb"]["rings"] = true
	_game._remark = ""
	_game._pending_line = ""
	_game._remarks_at = 0.0
	_check(_game._places.is_garage() and _game._zeb.call("_rings"), "Zeb calls the garage")
	talk._note_site_remark()
	_check(_game._remark == "" and not (_game._firm()["seen"] as Dictionary).has("remark_light_out"), "he says nothing while somebody is calling, and it is not noted as said")
	state = _game._state
	state["firm"]["zeb"]["rings"] = false
	# Whatever else he has noticed comes before it, one thing at a time.
	var said: Array[String] = []
	for i: int in 8:
		_game._remarks_at = 0.0
		_game._remark = ""
		# The host sends the state again when a line is noted, so what this test has changed is put back.
		_game._state["firm"]["care"]["done"][Care.MONDAY] = int(_game._firm()["day"])
		_game._state["place"]["at"] = "garage"
		_game._pending_line = ""
		talk._note_site_remark()
		if _game._remark != "":
			said.append(_game._remark)
	var line: String = CareLines.remark(_game._state, "light_out")
	_check(said.count(line) == 1, "after the call it comes, once: %s" % [said])
	_freeze(false)
