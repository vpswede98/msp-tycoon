class_name LampsPlay
extends GamePart
## The night somebody calls from the clinic, in the clinic's rooms: the dark, the lamps in the cupboard, Marja-Leena, and the list that is still
## open in the reception. ClinicPlay asks it first about everything. What is done about it afterwards is in LampsAfter.
##
## It shows the state and sends commands. The state says what the lamps and the disks do, and _show_night() is the only place that passes it on.

const REC := "k_rec"
const MARJA := "marja"
const EVA := "eva_night"
const NOTE := "night_note"
const POWER := "pc_power"
const CALL := "call_eva"
const PASSAGE := "StandMarjaPassage"
const RECEPTION := "StandMarjaReception"
const SEAT := "SeatMarja"
const AJAR := 28.0
## Where somebody stands who has the passage and its wall in front of them.
const PASSAGE_FROM := Vector2(0.6, 1.0)
## The bit of wall between the treatment room and the cupboard, where the lamps in there shine.
const WALL_AT := Vector3(0.80, 1.55, -2.05)
const LOOKS_FOR := 1.2           ## seconds, before the wall has been seen
const READS_FOR := 2.5           ## seconds with what Copies says, before the whole list comes up
const OUT_OF_SIGHT := 0.25       ## how often she looks for a moment to move
const DAWN_HOUR := 7

var is_dawn: bool = false        ## the morning has come outside, and the clinic is to be left

var _clinic: PlacePlay
var _after: LampsAfter
var _words: Dictionary = {}
var _shown: bool = false         ## this visit is the night's. It stays so until the room is left, also when the night is over
var _awake: bool = false         ## somebody has touched the reception's keyboard
var _at: String = ""             ## where Marja-Leena is
var _looks_at: float = 0.0
var _list: SickListWindow
var _listed: String = ""
var _opens_at: float = INF       ## when the whole list comes up by itself
var _eva: Interactable
var _queue: Array[Callable] = [] ## what comes when nobody talks and no page is open, one at a time
var _notes: Array[String] = []   ## what the player has seen, on its way to the host
var _wall_since: float = -1.0
var _pulled: int = 0
var _told_one: bool = false


func _init(game: GarageGame, clinic: PlacePlay) -> void:
	super(game)
	_clinic = clinic
	_after = LampsAfter.new(game, clinic, self)
	_words = GarageGame._read_data("res://data/place_prompts.json")["night"]


func now_state() -> Dictionary:
	return CareLines.care_night(_state) if CareLines.is_on(_state) else {}


## The night goes on. See NightGuest for what each of its states is.
func is_on() -> bool:
	return str(now_state().get("state", "")) != ""


## What stands in the room now is the night's.
func is_shown() -> bool:
	return _shown


func dark() -> ClinicNight:
	return _clinic.room.get("night") as ClinicNight


func word(key: String, values: Dictionary = {}) -> String:
	return str(_words[key]).format(values)


func has_seen(key: String) -> bool:
	return (_firm()["seen"] as Dictionary).has(key)


## The host is told when it is not in the middle of an answer.
func note(key: String) -> void:
	if not has_seen(key) and not _notes.has(key):
		_notes.append(key)


## Do this when the talk or the page that is open has been put away.
func soon(what: Callable) -> void:
	_queue.append(what)


func has_it(id: String) -> bool:
	return (now_state().get("has", []) as Array).any(func(one: Dictionary) -> bool: return str(one["device"]) == id)


func is_off(id: String) -> bool:
	return (now_state().get("off", []) as Array).has(id)


func in_text(id: String) -> String:
	return DeviceNames.in_text(str(_state["devices"][id]["name"]))


# ---------------------------------------------------------------------------
# Coming and going

func enter() -> void:
	_shown = is_on()
	is_dawn = false
	_awake = has_seen("night_screen")
	_at = ""
	_wall_since = -1.0
	_pulled = 0
	_told_one = false
	_opens_at = INF
	if not _shown:
		return
	dark().set_night(true, 0.0)
	if has_seen("guest_wall") and str(now_state()["state"]) != NightGuest.OVER:
		_clinic.room.call("set_door", "cupboard", true, true)
	else:
		_clinic.room.call("ajar", "cupboard", AJAR, 0.0)
	_add_switches()
	_add_telephone()
	_put_marja(_where_she_is())
	_show_night(true)
	_after.enter()
	if not has_seen("guest_wall"):
		tell("there")


func leave() -> void:
	if not _shown:
		return
	if _list != null:
		_list.detach()
	_list = null
	_listed = ""
	_eva = null
	_queue.clear()
	dark().set_night(false)
	_clinic.mix.set_disks({})
	_shown = false
	is_dawn = false


func change(before: Dictionary) -> void:
	# On the way home the room stays as it was until it is gone.
	if not _shown or not is_on():
		return
	_show_night(before.is_empty())
	if not before.is_empty():
		_say_what_stopped(before)
	if str(now_state()["state"]) in [NightGuest.HELD, NightGuest.CLEAN]:
		note("night_held")
	_after.change(before)


## The one place where the room is told how the night is. The lamps and the disks stop in the same frame as the plug comes out.
func _show_night(at_once: bool) -> void:
	var now: Dictionary = now_state()
	dark().set_busy(now["busy"] as Dictionary)
	_clinic.mix.set_disks(now["disks"] as Dictionary)
	for id: String in Care.CLINIC_PCS:
		if _game._monitors.has(id):
			_game._monitors[id].set_powered(not is_off(id) and not sleeps(id), at_once)
	dark().set_screen(_awake and not is_off(REC))
	dark().set_bag(_after.has_coffee())
	show_hour()
	_show_list()
	_show_mail()
	_eva.enabled = not CareLines.choices(_state, EVA).is_empty()


func show_hour() -> void:
	var clock: int = DAWN_HOUR * 60 if is_dawn else int(_firm()["clock"])
	@warning_ignore("integer_division")
	dark().set_hour((clock / 60) % 24, clock % 60)


## The screen in the reception has gone dark by itself, and wakes when it is touched.
func sleeps(id: String) -> bool:
	return id == REC and has_it(REC) and not _awake


func wake() -> void:
	_awake = true
	_show_night(false)


func _show_list() -> void:
	var wanted: String = "turned" if has_it(REC) else "whole" if str(now_state()["records"]) == NightGuest.BACK else ""
	var copied: int = copied_on(now_state()) if wanted == "whole" else SickListWindow.TODAY
	# Another copy has another list.
	var key: String = "" if wanted == "" else "%s %d" % [wanted, copied]
	if key == _listed:
		return
	_listed = key
	if wanted == "":
		# The program is not on it any more.
		_list.detach()
		_list = null
		return
	if _list == null:
		_list = SickListWindow.attach(_game._monitors[REC].screen)
		_list.looked.connect(func() -> void: note("night_screen"))
	_list.show_list(wanted == "turned", wanted == "whole" or has_seen("night_screen"), copied, _firm()["care"] as Dictionary)
	if wanted == "turned" or _game._seated_at != REC:
		_list.open()
		return
	# Whoever has just put them back is reading in Copies that it is done.
	_list.close()
	_opens_at = _now() + CareWindow.BUSY + READS_FOR


## The day of the copy the records have come back from.
static func copied_on(night: Dictionary) -> int:
	var from: Array = night.get("from_copy", [])
	return int(from[1]) if from.size() == 2 else SickListWindow.TODAY


## Birgitta's mail lies open behind the list for as long as nobody has installed the computer again. features_of() gives the screen the window.
func _show_mail() -> void:
	if not has_it(REC):
		return
	var page: Dictionary = CareLines.words()["pages"]["night_mail"]
	_game._monitors[REC].screen.set_mail([{"id": "night_mail", "from": word("mail_from"), "subject": page["title"],
			"date": "%s 15:50" % GameDate.short_text(int(now_state()["day"])), "lines": page["lines"]}])


func features_of(id: String) -> Dictionary:
	return {"mail": true} if _shown and id == REC and has_it(REC) else {}


# ---------------------------------------------------------------------------
# What can be reached for

## Each computer has its own power button, on the front of the case.
func _add_switches() -> void:
	for id: String in Care.CLINIC_PCS:
		var view: DeviceView = _devices[id]
		var box: AABB = view.case_box()
		var spot := _spot(view, POWER, id, 0.06, 2.1)
		spot.position = Vector3(box.get_center().x, box.end.y - 0.05, box.end.z)


## The telephone on the reception desk, for whoever thinks that Eva should know.
func _add_telephone() -> void:
	var receiver: Node3D = _clinic.room.get_node("Reception/DeskThings").find_child("HandsetOn", true, false) as Node3D
	_eva = _spot(receiver, CALL, "", 0.11, 1.9)
	_eva.position = CarePlay._middle_of(receiver)
	_eva.enabled = false


func _spot(parent: Node3D, kind: String, target: String, radius: float, reach: float) -> Interactable:
	var spot := Interactable.new()
	spot.name = "Night" + kind.to_pascal_case()
	spot.kind = kind
	spot.target = target
	spot.radius = radius
	spot.reach = reach
	spot.priority = 0
	parent.add_child(spot)
	return spot


func prompt(target: Interactable, free_hands: String) -> Array:
	if not _shown:
		return []
	var outing: Outing = _game._places.outing
	var may: bool = free_hands == ""
	match target.kind:
		"light":
			return [outing.prompt("light_out" if dark().has_room_lights() else "light"), may, free_hands]
		"paper":
			return [outing.prompt(NOTE), may, free_hands] if target.target == NOTE else []
		POWER:
			return [outing.prompt("power_on" if is_off(target.target) else "power_off", {"device": in_text(target.target)}), may, free_hands]
		CALL:
			return [outing.prompt(CALL), may, free_hands]
		"pc":
			var words: String = _after.prompt_pc(target.target)
			return [words, may, free_hands] if words != "" else []
		"leave":
			return [outing.prompt("leave_night"), may, free_hands]
	return []


func use(target: Interactable) -> bool:
	if not _shown:
		return false
	match target.kind:
		"light":
			_switch_light()
		"paper":
			if target.target != NOTE:
				return false
			_show_note()
		POWER:
			set_power(target.target, is_off(target.target))
		CALL:
			_call_eva()
		"person":
			if target.target != MARJA:
				return false
			_after.talk()
		"pc":
			return _after.use_pc(target.target)
		"leave":
			_after.leave_clinic()
		_:
			return false
	return true


func _switch_light() -> void:
	dark().set_room_lights(not dark().has_room_lights())
	_clinic.mix.play("clinic_switch")
	if _clinic.people.has(MARJA):
		(_clinic.people[MARJA] as MarjaView).set_lamps(dark().has_room_lights())
	# The card asks for the light only while it is on.
	_game._steps._refresh_guide()


func set_power(id: String, on: bool) -> void:
	var reply: Dictionary = _host.submit(PcPowerCommand.new(id, on))
	if not bool(reply["ok"]):
		_hud.say(str(reply["text"]), 5.0)
		return
	_sounds.play_at("mouse_click", _devices[id].global_position, -4.0)


func _show_note() -> void:
	_game._paper_sheet.call("show_paper", (CareLines.words()["pages"]["keyboard_note"] as Dictionary).merged({"kind": "hand"}), {})
	_game._desk._show_sheet(_game._paper_sheet)


func _call_eva() -> void:
	var has_called: bool = (_firm()["care"]["said"] as Array).any(func(one: String) -> bool: return one.begins_with(EVA + "/"))
	_sounds.play("phone_pick_up", -6.0)
	_game._on_phone = true
	_game._places.talks.begin_lines(EVA, null, str(CareLines.words()["phone_eva_night"]["who"]), "eva",
			[word("eva_again")] if has_called else CareLines.call_opening(_state, EVA), func() -> Array[Dictionary]: return CareLines.choices(_state, EVA))


# ---------------------------------------------------------------------------
# Marja-Leena

func tell(key: String) -> void:
	for text: String in CareLines.marja(_state, key):
		_clinic.say_aloud(MARJA, text)


func marja() -> Node3D:
	return _clinic.people.get(MARJA) as Node3D


func marja_name() -> String:
	return word("marja")


func _where_she_is() -> String:
	if str(now_state()["state"]) in [NightGuest.OVER, NightGuest.DAWN]:
		return RECEPTION
	return SEAT if _after.has_coffee() else PASSAGE


## She is put there at once: only behind the black card, or while nobody sees it.
func _put_marja(spot: String) -> void:
	if marja() != null:
		var old: Node3D = marja()
		_clinic.people.erase(MARJA)
		old.queue_free()
	_at = spot
	var view := MarjaView.new(spot == SEAT)
	view.name = "MarjaLeena"
	_clinic.room.add_child(view)
	var place: Transform3D = (_clinic.room.get_node("Places/" + spot) as Node3D).global_transform
	place.origin.y = 0.0  # a seat's marker lies as high as the seat
	view.global_transform = place
	view._home = view.rotation.y
	view.beside = _clinic.room.get_node("Room/CupboardDoor") as Node3D
	view.set_lamps(dark().has_room_lights())
	_clinic.add_person(MARJA, view, marja_name())


func move_marja() -> void:
	if _at != _where_she_is():
		_put_marja(_where_she_is())


func _move_unseen() -> void:
	if _now() < _looks_at:
		return
	_looks_at = _now() + OUT_OF_SIGHT
	var wanted: String = _where_she_is()
	if wanted == _at or _game._places.talks.who == MARJA or _clinic._speaking == MARJA:
		return
	var there: Vector3 = (_clinic.room.get_node("Places/" + wanted) as Node3D).global_position
	if not (_clinic as ClinicPlay)._can_be_seen(marja().global_position) and not (_clinic as ClinicPlay)._can_be_seen(Vector3(there.x, 0, there.z)):
		_put_marja(wanted)


## What she sees on the wall when a plug comes out, or goes back in.
func _say_what_stopped(before: Dictionary) -> void:
	var was: Dictionary = before["firm"]["care"]["night"]
	if str(was.get("state", "")) == "":
		return
	var before_busy: bool = not (was.get("busy", {}) as Dictionary).is_empty()
	var is_busy: bool = not (now_state()["busy"] as Dictionary).is_empty()
	if is_busy and not before_busy:
		if has_seen("night_held"):
			tell("again")
		return
	if (_state["cables"] as Array).size() >= (before["cables"] as Array).size():
		return
	_pulled += 1
	if before_busy and not is_busy:
		tell("all_out" if _nobody_has_a_cable() else "first_plug" if _pulled == 1 else "right_plug")
	elif is_busy and not _told_one and _count(now_state()["busy"]) < _count(was["busy"]):
		_told_one = true
		tell("one_lamp")


func _nobody_has_a_cable() -> bool:
	return Array(Care.CLINIC_PCS).all(func(id: String) -> bool: return not bool(_state["devices"][id]["ports"]["eth0"]["link"]))


func _count(busy: Dictionary) -> int:
	var out: int = 0
	for id: String in busy:
		out += (busy[id] as Array).size()
	return out


# ---------------------------------------------------------------------------
# While the player is there

func on_process(_delta: float) -> void:
	if not _shown or not is_on():
		return
	if not _notes.is_empty():
		_host.submit(NoteSeenCommand.new(_notes.pop_front()))
	if _list != null:
		_list.set_running(_game._seated_at == REC and not is_off(REC))
		if _now() >= _opens_at:
			_opens_at = INF
			_list.open()
	_move_unseen()
	_look_at_wall()
	_after.on_process()
	if _queue.is_empty() or _game._places.talks.is_on() or _game._open_sheet != null or _game._day_busy or _game._mode != GarageGame.Mode.WALK:
		return
	(_queue.pop_front() as Callable).call()


## True when the wall in the passage has been in front of the player for a moment.
func has_looked() -> bool:
	var camera: Camera3D = _player.camera()
	var at: Vector3 = camera.global_position
	var forward: Vector3 = -camera.global_basis.z
	var to_wall: Vector3 = (WALL_AT - at).normalized()
	if at.x < PASSAGE_FROM.x or (forward.z > -0.75 and forward.dot(to_wall) < 0.75) or _game._day_busy or _game._mode != GarageGame.Mode.WALK:
		_wall_since = -1.0
		return false
	if _wall_since < 0.0:
		_wall_since = _now()
	return _now() > _wall_since + LOOKS_FOR


## She has asked for that: the wall first. The door is the player's to open, and what she says about it is only for as long as it stands ajar.
func is_wall_done() -> bool:
	return has_seen("guest_wall") or _notes.has("guest_wall") or bool(_clinic.room.call("is_door_open", "cupboard"))


func _look_at_wall() -> void:
	if has_seen("guest_wall") or _notes.has("guest_wall"):
		return
	if has_looked() and _player.camera().global_position.z < PASSAGE_FROM.y:
		note("guest_wall")


# ---------------------------------------------------------------------------
# The card and the tags

## Where the step is done as the room is now, or "" for the step's own line. The host does not know of the light.
func step_where(step: String) -> String:
	return where_to_look(step, dark().has_room_lights()) if _shown else ""


static func where_to_look(step: String, is_lit: bool) -> String:
	return "" if step != LampsAfter.LOOKED or is_lit else str(GuideCareC2.file()["steps"][step]["dark_where"])


func mark(target: Dictionary) -> Dictionary:
	if not _shown:
		return {}
	if str(target["kind"]) == "cable":
		var next: Array = target["to"] if (target["from"] as Array).has(_game._held_fixed_port) and _game._held != null else target["from"]
		return _cupboard_mark() if not next.is_empty() and is_in_cupboard(str(next[0])) else {}
	if str(target["kind"]) != "thing":
		return {}
	var outing: Outing = _game._places.outing
	match str(target["thing"]):
		"light" when not dark().has_room_lights():
			# It is out already, so what is left is to look. The wall cannot be clicked.
			return {"text": outing.mark("wall"), "at": _clinic.room.to_global(WALL_AT)}
		"light":
			for spot: Interactable in _clinic._spots("light"):
				return {"text": outing.mark("light"), "at": spot.global_position + Vector3(0, 0.12, 0), "kind": "light", "targets": [spot.target]}
		"cupboard", "lamps":
			var door: Dictionary = _cupboard_mark()
			if not door.is_empty():
				return door
			# The lamps are only spoken of when they are what is to be looked at. Otherwise it is the cables.
			var box: String = "k_switch" if bool(_state["devices"]["k_switch"].get("present", true)) else "k_s24v"
			return {"text": outing.mark("lamps" if str(target["thing"]) == "lamps" else "device"), "at": _devices[box].flag_position(), "kind": _clinic._kind_of_device(box), "targets": [box]}
	return {}


## The sockets behind the cupboard's door. The other ends of the wall sockets are out in the rooms.
static func is_in_cupboard(port_id: String) -> bool:
	return port_id.begins_with("k_panel/c") or port_id.get_slice("/", 0) in ["k_switch", "k_s24v", "k_router", "k_r5", "k_r8", "k_fibre"]


## The door comes first for as long as it is shut, or only ajar. {} when it is open.
func _cupboard_mark() -> Dictionary:
	if not bool(_clinic.room.call("is_door_open", "cupboard")):
		for spot: Interactable in _clinic._spots("door"):
			if spot.target == "cupboard":
				return {"text": _game._places.outing.mark("cupboard"), "at": spot.global_position + Vector3(0, 0.45, 0), "kind": "door", "targets": ["cupboard"]}
	return {}
