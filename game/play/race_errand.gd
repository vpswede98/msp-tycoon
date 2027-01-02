class_name RaceErrand
extends GamePart
## Race day outside the gravel pit: the lamp that has turned yellow on the switch in the garage, the start lamp on its nail in the office window, the two
## drums that wait by the garage door, and the light in the garage on that Saturday morning. The day itself is RacePlay.
##
## It is asked before the place is, as SpringCalls is. It shows the state and sends commands.

const LAMP := "race_lamp"
const YELLOW := "race_yellow"
const DRUM := "res://assets/models/race_drum.glb"
## Inside the garage door, beside where the parcels are put down. Nobody has lined them up.
const DRUMS_AT: Array[Transform3D] = [
	Transform3D(Basis(Vector3(0.921, 0, -0.389), Vector3.UP, Vector3(0.389, 0, 0.921)), Vector3(0.58, 0, 2.52)),
	Transform3D(Basis(Vector3(0.643, 0, 0.766), Vector3.UP, Vector3(-0.766, 0, 0.643)), Vector3(0.95, 0, 2.31)),
]

var _drums: Array[Node3D] = []


func its() -> Dictionary:
	return _firm().get("race", {}) as Dictionary


static func metres(count: int) -> String:
	return "1 metre" if count == 1 else "%d metres" % count


static func say(key: String, values: Dictionary = {}) -> String:
	var found: Variant = RaceDay.words()["play"]
	for part: String in key.split("."):
		found = (found as Dictionary)[part]
	return str(found).format(values)


## It begins at seven, and the garage door has light round it.
func is_morning() -> bool:
	return str(its().get("state", "")) == RaceDay.READY


## Bengan has it, and there is an empty nail in the window.
static func is_lamp_out(state: Dictionary) -> bool:
	return str(((state["firm"] as Dictionary).get("race", {}) as Dictionary).get("lamp", "")) == RaceDay.TAKEN


func on_state() -> void:
	if not _game._places.is_garage():
		_lamp_spot()
		return
	var wait: bool = str(its().get("state", "")) == RaceDay.TOLD and _firm()["orders"].any(func(order: Dictionary) -> bool:
		return str(order["item"]) == str(RaceDay.value("item")) and str(order["state"]) == "placed")
	if wait and _drums.is_empty() and ResourceLoader.exists(DRUM):
		for at: Transform3D in DRUMS_AT:
			var drum: Node3D = (load(DRUM) as PackedScene).instantiate() as Node3D
			_game.get_node("Firm").add_child(drum)
			drum.global_transform = at
			_drums.append(drum)
	for drum: Node3D in _drums:
		drum.visible = wait


# ---------------------------------------------------------------------------
# The start lamp in the window

func _window_lamp() -> StartLampView:
	var office := _game._places.play() as OfficePlay
	var room: Node = office.room if office != null else null
	return room.get_node_or_null("Firm/StartLamp") as StartLampView if room != null else null


## It can be taken down while Micke waits for it, by the lamp itself.
func _lamp_spot() -> void:
	var lamp: StartLampView = _window_lamp()
	if lamp == null:
		return
	var wanted: bool = _is_asked_for()
	var spot := lamp.get_node_or_null("TakeForRace") as Interactable
	if spot == null and wanted:
		spot = Interactable.new()
		spot.name = "TakeForRace"
		spot.kind = LAMP
		spot.target = LAMP
		spot.radius = 0.24
		spot.reach = 2.4
		lamp.add_child(spot)
		spot.position = (lamp.get_node("LampPickUp") as Node3D).position
	if spot != null:
		spot.enabled = wanted


func _is_asked_for() -> bool:
	return str(its().get("state", "")) == RaceDay.TOLD and bool(its()["has_lamp"]) and str(its()["lamp"]) == ""


func _take_down() -> void:
	var lamp: StartLampView = _window_lamp()
	var at: Vector3 = lamp.global_position
	var reply: Dictionary = _host.submit(TakeLampCommand.new())
	if not bool(reply["ok"]):
		_hud.say(str(reply["text"]), 5.0)
		return
	_sounds.play_at("lamp_hang", at, -4.0)
	_hud.say(say("lamp_down"), 5.0)


# ---------------------------------------------------------------------------
# What can be clicked. [] and {} for what is not about this.

## While Jocke tells what the yellow lamp is, the port under it is looked at and not pulled out.
func _is_the_yellow(target: Interactable) -> bool:
	return _game._guide_step == YELLOW and _game._held == null and target.kind == "port" and target.target == GuideRace.yellow_port(_state)


func prompt_for(target: Interactable, free_hands: String) -> Array:
	if target.kind == LAMP:
		return [say("lamp"), free_hands == "", free_hands]
	return [say("yellow"), free_hands == "", free_hands] if _is_the_yellow(target) else []


func use(target: Interactable) -> bool:
	if target.kind == LAMP:
		_take_down()
		return true
	if not _is_the_yellow(target):
		return false
	_host.submit(NoteSeenCommand.new(GuideRace.YELLOW))
	return true


func mark(target: Dictionary) -> Dictionary:
	if str(target["kind"]) != "thing":
		return {}
	match str(target.get("thing", "")):
		LAMP when _window_lamp() != null:
			var lamp: StartLampView = _window_lamp()
			return {"text": say("mark_lamp"), "at": (lamp.get_node("LampPickUp") as Node3D).global_position + Vector3(0, 0.12, 0), "around": _game._steps._around(lamp), "kind": LAMP, "targets": [LAMP]}
		YELLOW when _game._places.is_garage():
			var port: String = GuideRace.yellow_port(_state)
			if port != "" and _game._has_socket(port):
				return {"text": say("mark_yellow"), "mouths": _game._steps._mouths([port]), "around": _game._steps._around_port([port]), "kind": "port", "targets": [port]}
	return {}
