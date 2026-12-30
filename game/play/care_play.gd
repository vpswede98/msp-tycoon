class_name CarePlay
extends GamePart
## The evenings of the clinic's autumn, in the clinic's rooms: Stellan on the telephone that lies on the reception desk, the two papers on the
## inside of the cupboard's door, the programs that copy, and the label with our number. ClinicPlay asks it first about everything. It shows
## the state and sends commands. What anybody says is in CareLines.

const RECEIVER := "stellan"
const PAPER := "care_paper"
const LABEL := "care_label"
const NOTE := "delivery_note"
const RECEPTION_PC := "k_rec"
const TREATMENT_PC := "k_treat"
## On the inside of the cupboard's door, measured from its hinge: the delivery note lies half under the old list of sockets.
const NOTE_AT := Vector3(-0.41, 1.215, -0.0180)
const NOTE_TURN := 3.5
const LABEL_AT := Vector3(-0.330, 1.032, -0.0190)
const TREATMENT_DOOR := Vector3(0.75, 0, -1.03)
const LABEL_SIZE := Vector2(0.17, 0.024)
## A disk on the reception's worktop, between the keyboard and the PC, with its lamp towards whoever sits there.
const DISK_AT := Vector3(-1.765, 0.72, 1.335)
const DISK_TURN := 176.0
const DISK_LAMP := Color("6fb7ff")
const LEAD := Color(0.075, 0.075, 0.08)
const HOLE := Vector3(-1.74, 0.72, 1.715)

var _clinic: PlacePlay
var _label_sheet: LabelSheet
var _receiver: Interactable
var _note: Node3D
var _label: Node3D
var _disk: Node3D
var _copies: CareWindow
var _pictures: PictureWindow


func build(clinic: PlacePlay) -> void:
	_clinic = clinic
	_label_sheet = LabelSheet.new()
	_label_sheet.label_requested.connect(_on_label)
	_game._places.add_sheet(_label_sheet)
	_game._router5_sheet.connect("password_requested", func() -> void:
		_game._router5_sheet.call("show_result", _host.submit(SetPasswordCommand.new(_game._router_at))))
	_game._router5_sheet.connect("reach_ports_requested", func(from_id: int, to_id: int, ports: Array) -> void:
		_game._router5_sheet.call("show_result", _host.submit(SetReachPortsCommand.new(_game._router_at, from_id, to_id, ports))))


func _care() -> Dictionary:
	return _firm().get("care", {}) as Dictionary


func _has_come_to(evening: String) -> bool:
	return Care.STAGES.find(str(_care().get("stage", ""))) >= Care.STAGES.find(evening)


func is_on() -> bool:
	return CareLines.is_on(_state)


# ---------------------------------------------------------------------------
# Coming and going

func enter() -> void:
	var by_the_pictures := Marker3D.new()
	by_the_pictures.name = "StandEvaPictures"
	by_the_pictures.transform = Transform3D(Basis(Vector3.UP, deg_to_rad(125.0)), Vector3(-0.60, 0, -2.72))
	_clinic.room.get_node("Places").add_child(by_the_pictures)
	var receiver: Node3D = _clinic.room.get_node("Reception/DeskThings").find_child("HandsetOff", true, false) as Node3D
	_receiver = _spot(receiver, RECEIVER, "", 0.11, 1.9)
	_receiver.priority = 0
	_receiver.position = _middle_of(receiver)
	var door: Node3D = _clinic.room.get_node("Room/CupboardDoor") as Node3D
	_note = _hang_note(door)
	_label = _hang_label(door)
	_disk = _lay_disk(_clinic.room.get_node("Reception") as Node3D)
	_show()


func leave() -> void:
	if _copies != null:
		_copies.detach()
	if _pictures != null:
		_pictures.detach()
	_pictures = null
	_copies = null
	_receiver = null
	_note = null
	_label = null
	_disk = null


func change(_before: Dictionary) -> void:
	_show()


## The black comes back while somebody is in the treatment room to see it.
func on_process() -> void:
	if _pictures == null or not _pictures.waits:
		return
	var here: Vector3 = _player.camera().global_position
	if here.z < TREATMENT_DOOR.z and here.x < TREATMENT_DOOR.x:
		_pictures.clear_up()


func _show() -> void:
	if _receiver == null:
		return
	var calling: bool = _on_phone()
	_clinic.room.call("set_handset", calling)
	_receiver.enabled = calling
	_set_there(_note, is_on())
	_set_there(_label, _has_come_to(Care.COPY))
	var label: Dictionary = _care().get("label", {})
	(_label.get_node("Tape") as Node3D).visible = not label.is_empty()
	if not label.is_empty():
		(_label.get_node("Tape/Text") as Label3D).text = "%s  %s" % [str(label["name"]), str(label["phone"])]
	if _label_sheet.is_open:
		_label_sheet.show_label(_state)
	_show_disk()
	_show_copies()
	_show_pictures()


func _set_there(thing: Node3D, there: bool) -> void:
	thing.visible = there
	(thing.find_child("Use", true, false) as Interactable).enabled = there


func _on_phone() -> bool:
	return is_on() and bool((_care()["door"] as Dictionary)["on_phone"])


func _spot(parent: Node3D, kind: String, target: String, radius: float, reach: float) -> Interactable:
	var spot := Interactable.new()
	spot.name = "Use"
	spot.kind = kind
	spot.target = target
	spot.radius = radius
	spot.reach = reach
	spot.priority = 0
	parent.add_child(spot)
	return spot


static func _middle_of(thing: Node3D) -> Vector3:
	var out := AABB()
	for node: Node in [thing] + thing.find_children("*", "MeshInstance3D", true, false):
		var part := node as MeshInstance3D
		if part != null:
			var box: AABB = (Transform3D.IDENTITY if part == thing else thing.global_transform.affine_inverse() * part.global_transform) * part.get_aabb()
			out = box if out.size == Vector3.ZERO else out.merge(box)
	return out.get_center()


# ---------------------------------------------------------------------------
# On the desk

## Out of the drawer when Birgitta has been asked for it, and back in it by the next day unless it is used again.
func _which_disk() -> String:
	if not _has_come_to(Care.COPY):
		return ""
	var kinds: Array = (_care()["copies"] as Array).map(func(one: Dictionary) -> String: return str(one["kind"]))
	if kinds.has("disk1") or kinds.has("disk2"):
		return "new"
	if kinds.has("viktor"):
		return "viktor"
	return "viktor" if (_care()["said"] as Array).has("birgitta/copy/disk") and int((_care()["done"] as Dictionary).get(Care.COPY, _firm()["day"])) == int(_firm()["day"]) else ""


func _show_disk() -> void:
	var which: String = _which_disk()
	if which != "" and not _disk.visible and _disk.has_meta("shown"):
		_sounds.play_at("paper", _disk.global_position, -10.0)
	_disk.set_meta("shown", true)
	_disk.visible = which != ""
	(_disk.find_child("Tape", true, false) as Node3D).visible = which == "viktor"
	(_disk.get_node("TapeText") as Node3D).visible = which == "viktor"


func _lay_disk(desk: Node3D) -> Node3D:
	var disk: Node3D = (load("res://assets/models/usb_disk.glb") as PackedScene).instantiate() as Node3D
	disk.name = "CopyDisk"
	desk.add_child(disk)
	disk.position = DISK_AT
	disk.rotation.y = deg_to_rad(DISK_TURN)
	disk.visible = false
	var lit := StandardMaterial3D.new()
	lit.albedo_color = DISK_LAMP
	lit.emission_enabled = true
	lit.emission = DISK_LAMP
	lit.emission_energy_multiplier = 1.6
	(disk.find_child("Lamp", true, false) as MeshInstance3D).material_override = lit
	var text := Label3D.new()
	text.name = "TapeText"
	text.font = PaperTheme.spaced_hand(true, 6)
	text.font_size = 96
	text.pixel_size = 0.0115 / 96.0
	text.modulate = Color("1d1c1a")
	text.outline_size = 4
	text.outline_modulate = Color("1d1c1a")
	text.shaded = true
	text.text = str((CareLines.words()["pages"]["viktor_disk"] as Dictionary)["title"])
	disk.add_child(text)
	var tape: Node3D = disk.find_child("Label_Tape", true, false) as Node3D
	text.global_transform = tape.global_transform.orthonormalized() * Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(0, 0.0004, 0))
	var from: Vector3 = (disk.find_child("Cable_Usb", true, false) as Node3D).global_position
	var behind: Transform3D = (desk.get_node("RecPc").find_child("Port_01", true, false) as Node3D).global_transform.orthonormalized()
	var tower: Transform3D = (desk.get_node("RecPc") as Node3D).global_transform
	var socket: Vector3 = tower * (tower.affine_inverse() * behind.origin + Vector3(0.052, 0, -0.004))
	var out: Vector3 = -tower.basis.z
	_lead(disk, [from, from + Vector3(0, -0.004, 0.028), Vector3(from.x - 0.055, 0.7235, from.z + 0.035), Vector3(-1.93, 0.7235, 1.395), Vector3(-2.08, 0.7235, 1.265), Vector3(-2.19, 0.7235, 1.215),
			socket + out * 0.07 + Vector3(0, -0.05, 0), socket + out * 0.035, socket], 0.0024)
	var power: Vector3 = (disk.find_child("Cable_Power", true, false) as Node3D).global_position
	_lead(disk, [power, power + Vector3(0, -0.008, 0.030), Vector3(power.x + 0.03, 0.7225, 1.55), Vector3(-1.66, 0.7225, 1.67), HOLE + Vector3(0, 0.004, 0), HOLE + Vector3(0, -0.05, 0)], 0.0019)
	return disk


## In the room's own measures, whatever it belongs to.
func _lead(disk: Node3D, points: Array, thick: float) -> void:
	var lead := CableRun.new()
	disk.add_child(lead)
	lead.global_transform = Transform3D.IDENTITY
	lead.radius = thick
	lead.colour = LEAD
	lead.points = PackedVector3Array(points)


# ---------------------------------------------------------------------------
# On the cupboard's door

func _hang_note(door: Node3D) -> Node3D:
	var words: Dictionary = CareLines.words()["pages"][NOTE]
	var paper: Node3D = (load("res://assets/models/socket_list.glb") as PackedScene).instantiate() as Node3D
	paper.name = "DeliveryNote"
	door.add_child(paper)
	paper.transform = Transform3D(Basis(Vector3.UP, PI) * Basis(Vector3.BACK, deg_to_rad(NOTE_TURN)), NOTE_AT)
	var text := Label3D.new()
	text.font = PaperTheme.typewriter_font()
	text.font_size = 40
	text.pixel_size = 0.000165
	text.modulate = Color("2b2b2f")
	text.outline_size = 0
	text.shaded = true
	text.width = 1060.0
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	text.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	text.text = "%s\n\n%s" % [str(words["title"]).to_upper(), "\n".join(PackedStringArray(words["lines"] as Array))]
	text.position = Vector3(-0.086, 0.108, 0.0012)  # text to the left begins in the middle of a Label3D
	paper.add_child(text)
	var spot: Interactable = _spot(paper, PAPER, NOTE, 0.12, 1.8)
	spot.position = Vector3(0, 0, 0.01)
	spot.faces_out = true
	return paper


func _hang_label(door: Node3D) -> Node3D:
	var place := Node3D.new()
	place.name = "Label"
	door.add_child(place)
	place.transform = Transform3D(Basis(Vector3.UP, PI), LABEL_AT)
	var tape := MeshInstance3D.new()
	tape.name = "Tape"
	var strip := BoxMesh.new()
	strip.size = Vector3(LABEL_SIZE.x, LABEL_SIZE.y, 0.0006)
	tape.mesh = strip
	var white := StandardMaterial3D.new()
	white.albedo_color = Color("ece9df")
	white.roughness = 0.38
	tape.material_override = white
	tape.rotation.z = deg_to_rad(-1.2)
	place.add_child(tape)
	var text := Label3D.new()
	text.name = "Text"
	text.font = PaperTheme.ui_font()
	text.font_size = 48
	text.pixel_size = 0.00020
	text.modulate = Color("1b1a18")
	text.outline_size = 0
	text.shaded = true
	text.position.z = 0.0006
	tape.add_child(text)
	_spot(place, LABEL, "", 0.10, 1.8).faces_out = true
	return place


# ---------------------------------------------------------------------------
# The programs on Birgitta's computer

func _show_copies() -> void:
	if not _has_come_to(Care.COPY):
		return
	if _copies == null:
		_copies = CareWindow.attach(_game._monitors[RECEPTION_PC].screen)
		_copies.set_requested.connect(func(to: String, keeps: int) -> void: _send(SetCopyCommand.new(RECEPTION_PC, to, keeps)))
		_copies.stop_requested.connect(func(id: int) -> void: _send(StopCopyCommand.new(id)))
		_copies.now_requested.connect(func(id: int) -> void: _send(CopyNowCommand.new(id)))
		_copies.back_requested.connect(func(id: int) -> void: _send(TryCopyBackCommand.new(id)))
		_copies.restore_requested.connect(func(copy_id: int, night: int) -> void: _send(PutBackCommand.new(RECEPTION_PC, copy_id, night)))
		_copies.why_requested.connect(_on_why)
	_copies.show_state(_care(), int(_firm()["day"]))


## Eva has them open while she waits for Stellan.
func _show_pictures() -> void:
	if not is_on():
		return
	var is_pale: bool = str(_care()["stage"]) == Care.XRAY and int((_care()["door"] as Dictionary)["served"]) < 0
	if _pictures == null:
		_pictures = PictureWindow.attach(_game._monitors[TREATMENT_PC].screen)
		_pictures.address_requested.connect(func(ip: String) -> void: _pictures.show_result(_host.submit(SetPictureAddressCommand.new(ip))))
		_pictures.visible = is_pale
	var ip: String = str(_care()["pictures"])
	_pictures.show_state(OutWork.is_ok(_firm()["clinic"], "pictures"), is_pale, ip if ip != "" else str(_state["devices"]["k_xray"]["ports"]["eth0"]["ip"]), _has_come_to(Care.ALONE))


func _send(command: NetCommand) -> void:
	var reply: Dictionary = _host.submit(command)
	if _copies != null:
		_copies.show_result(reply)
	_game._steps._refresh_guide()


func _on_why(way: Dictionary) -> void:
	_game._last_ping = way
	_game._traces._note_trace(str(way.get("from", RECEPTION_PC)))
	_game._desk._open_trace()


func _on_label(called: String, phone: String) -> void:
	var reply: Dictionary = _host.submit(PutLabelCommand.new(called, phone))
	_label_sheet.show_label(_state)
	_label_sheet.show_result(reply)
	if bool(reply["ok"]):
		_sounds.play("paper", -8.0)


# ---------------------------------------------------------------------------
# What ClinicPlay asks

func prompt(target: Interactable, free_hands: String) -> Array:
	match target.kind:
		RECEIVER, LABEL:
			var is_up: bool = target.kind == LABEL and not (_care()["label"] as Dictionary).is_empty()
			return [_game._places.outing.prompt("care_label_up" if is_up else target.kind), free_hands == "", free_hands]
		PAPER:
			return [_game._places.outing.prompt(target.target), free_hands == "", free_hands]
	return []


func use(target: Interactable) -> bool:
	match target.kind:
		RECEIVER:
			_sounds.play("phone_pick_up", -8.0)
			_game._places.talks.begin_far(CareLines.STELLAN, str(CareLines.words()[CareLines.STELLAN]["name"]), _receiver.global_position)
		LABEL:
			_label_sheet.show_label(_state)
		PAPER:
			var page: Dictionary = (CareLines.words()["pages"][target.target] as Dictionary).merged({"kind": "typed"})
			_game._paper_sheet.call("show_paper", page, {})
			_game._desk._show_sheet(_game._paper_sheet)
		_:
			return false
	return true


func mark(target: Dictionary) -> Dictionary:
	var outing: Outing = _game._places.outing
	if str(target["kind"]) == "person" and str(target["who"]) == CareLines.STELLAN and _on_phone():
		return {"text": outing.mark(RECEIVER), "at": _receiver.global_position + Vector3(0, 0.10, 0), "kind": RECEIVER, "targets": [""]}
	if str(target["kind"]) == "thing" and str(target["thing"]) == "cupboard":
		if bool(_clinic.room.call("is_door_open", "cupboard")):
			return {"text": outing.mark(LABEL), "at": _label.global_position + Vector3(0, 0.05, 0), "kind": LABEL, "targets": [""]}
		for spot: Interactable in _clinic._spots("door"):
			if spot.target == "cupboard":
				return {"text": outing.mark("cupboard"), "at": spot.global_position + Vector3(0, 0.45, 0), "kind": "door", "targets": ["cupboard"]}
	return {}


## Where Eva is, or "" when nothing of this decides it. Until Stellan is through she stands by the screen with the pictures.
func where_eva_is() -> String:
	if not is_on() or int((_care()["done"] as Dictionary).get(Care.XRAY, _firm()["day"])) != int(_firm()["day"]):
		return ""
	return "StandEvaPictures" if str(_care()["stage"]) == Care.XRAY else ""
