extends GamePart
## How we do it: the paper on the desk in our office, and the sheet it opens. OfficePlay makes one and asks it, as it asks LampPlay.
##
## When the player is at one of the homes, its router and its switch are set on their usual pages. This one opens them, and lays the drawing
## out again when they are put away. It shows the state and sends commands.

const StandardSheet := preload("res://ui/sheets/standard_sheet.gd")
const KIND := "how_paper"
const ID := "how"
## At the front of the desk, on top of what lies there, and larger than the slips that customers leave.
const TILT := 0.05                        ## its back edge rests on the clipboard and the folder
const LIES := Transform3D(Basis(Vector3(0, 1, 0), 0.11), Vector3(-0.497, 0.7443, 0.222))
const LARGE := 1.4
const HAND := 0.15                        ## metres from its middle, where it still answers

var sheet: StandardSheet
var _play: PlacePlay
var _paper: Node3D
var _told_day: int = -1
var _after: Sheet                         ## the page that was opened from the drawing. When it is put away, the drawing is back
var _router_before: String = ""
var _switch_before: String = ""
var _is_coming_back: bool = false         ## that page has been put away, and the drawing is not back yet


func _init(game: GarageGame, play: PlacePlay) -> void:
	super(game)
	_play = play


func _how() -> Dictionary:
	return _firm().get("standard", {}) as Dictionary


func _words() -> Dictionary:
	return Standard.file()["desk"]


func enter() -> void:
	_told_day = -1


func leave() -> void:
	_paper = null


func change() -> void:
	var there: bool = not _how().is_empty() and _play.room != null and str((_firm().get("office", {}) as Dictionary).get("desk", "")) != ""
	if there and _paper == null:
		_lay_out()
	if _paper != null:
		_paper.visible = there
		var spot := _paper.get_node("Use") as Interactable
		spot.enabled = there
		# When there is nothing more to do with it, the folder and the clipboard it lies on come first.
		spot.priority = 0 if there and not bool(_how()["over"]) else 1
	if there and int(_how()["version"]) == 0 and _told_day != int(_firm()["day"]):
		_told_day = int(_firm()["day"])
		_hud.say(str(_words()["lies"]), 6.0)
	if sheet != null and sheet.is_open and not _how().is_empty():
		sheet.show_how(_how())


func _lay_out() -> void:
	_paper = _game._errands._new_paper(ID, _play.room.get_node("Desk") as Node3D)
	_paper.transform = LIES * Transform3D(Basis(Vector3.RIGHT, TILT).scaled(Vector3.ONE * LARGE), Vector3.ZERO)
	((_paper.get_child(0) as MeshInstance3D).material_override as StandardMaterial3D).albedo_color = Color("d6d2c4")
	# It lies in the light of the lamp, and is still to be read there.
	for part: String in ["Heading", "Text"]:
		var written := _paper.get_node(part) as Label3D
		written.shaded = false
		written.modulate = Color("0b1230")
		written.outline_modulate = Color("0b1230")
		written.outline_size = 11
	(_paper.get_node("Heading") as Label3D).text = str(_words()["heading"])
	(_paper.get_node("Text") as Label3D).text = "\n".join(PackedStringArray((_how()["lines"] as Array).map(func(line: Dictionary) -> String: return str(line["before"]) + str(line["value"]) + str(line["after"]))))
	(_paper.get_node("Use") as Interactable).kind = KIND
	(_paper.get_node("Use") as Interactable).radius = HAND


## What the card and the yellow note are about while the paper is open, or while the player is at one of the homes. See
## PlacePlay.in_the_middle_of(). Nothing else is said meanwhile.
func card() -> Dictionary:
	if _how().is_empty():
		return {}
	var is_open: bool = _is_coming_back or sheet != null and _game._open_sheet != null and (_game._open_sheet == sheet or _game._open_sheet == _after)
	var there: String = str(_how()["at"])
	if not is_open and there == "":
		return {}
	var words: Dictionary = _words()["card"]
	var homes: Array = _how()["places"]
	var with: Dictionary = {"who": _how()["called"], "version": _how()["version"]}.merged(_how()["given"] as Dictionary)
	var where: String = "write"
	if there != "":
		with["place"] = homes.filter(func(home: Dictionary) -> bool: return str(home["id"]) == there)[0]["name"]
		where = "there_away" if not is_open else "there_page" if _after != null and _after != _game._trace_sheet else "there"
	elif bool(_how()["over"]):
		where = "over"
	elif int(_how()["version"]) > 0:
		var open: Array = homes.slice(1).filter(func(home: Dictionary) -> bool: return not bool(home["works"]))
		where = "send" if open.any(func(home: Dictionary) -> bool: return int(home["version"]) != int(_how()["version"]) or not (home["left"] as Array).is_empty()) else "change"
	var out: Dictionary = {"task": str(words["there_task"]).format(with) if there != "" else str(_words()["heading"]), "where": str(words[where]).format(with), "say": str(words["say"]).format(with), "note": ""}
	if there != "":
		out["note"] = str(words["note"]).format(with)
		out["say"] = str(words["say_there"]).format(with)
		if homes.any(func(home: Dictionary) -> bool: return str(home["id"]) == there and bool(home["works"])):
			out["say"] = str(words["say_done"]).format(with)
	return out


func prompt(target: Interactable, free_hands: String) -> Array:
	return [str(_words()["use"]), free_hands == "", free_hands] if target.kind == KIND else []


func use(target: Interactable) -> bool:
	if target.kind != KIND:
		return false
	open()
	return true


func open() -> void:
	if _how().is_empty():
		return
	if sheet == null:
		_make_sheet()
	sheet.show_how(_how(), true)
	_game._desk._show_sheet(sheet)
	_game._steps._refresh_guide()
	_sounds.play("paper", -6.0)


func _make_sheet() -> void:
	sheet = StandardSheet.new()
	_game._places.add_sheet(sheet)
	sheet.written.connect(_on_written)
	sheet.went.connect(_on_went)
	sheet.why_wanted.connect(_on_why)
	sheet.thing_opened.connect(_on_thing)
	sheet.pulled.connect(_on_pulled)
	sheet.help_wanted.connect(func() -> void: sheet.jocke_says(str(card()["say"])))
	sheet.sounded.connect(func(sound: String, db: float) -> void: _sounds.play(sound, db))
	sheet.closed.connect(func() -> void: _game._save())
	for other: Sheet in [_game._trace_sheet, _game._router5_sheet, _game._switch_sheet]:
		other.closed.connect(_on_other_closed.bind(other))


func _on_written(lines: Dictionary) -> void:
	var reply: Dictionary = _host.submit(MakeStandardCommand.new(lines) if int(_how()["version"]) == 0 else ChangeStandardCommand.new(lines))
	sheet.show_result(reply)
	if bool(reply["ok"]):
		_sounds.play("pencil_write", -8.0)
		_game._save()


func _on_went(place: String, by: String) -> void:
	sheet.expect(place if by == str(_how()["who"]) else "")
	var reply: Dictionary = _host.submit(UseStandardCommand.new(place, by))
	if not bool(reply["ok"]):
		sheet.expect("")
	else:
		if by == Standard.SELF:
			_hud.clear_speech()  # what was said last was about something else
		_sounds.play("paper", -8.0)
		_game._save()
	sheet.show_result(reply)


func _on_why(result: Dictionary) -> void:
	_game._trace_sheet.show_result(result, false)
	_lay_over(_game._trace_sheet)


## The router's or the switch's own page, for the one that stands in that home.
func _on_thing(id: String) -> void:
	_router_before = _game._router_at
	_switch_before = _game._switch_at
	if str(_state["devices"][id]["kind"]) == "nat_router":
		_after = _game._router5_sheet
		# These two are the same everywhere, and nobody has to type them once more.
		_game._router5_sheet.set("given", {"mask": _how()["given"]["mask"], "gateway": _how()["given"]["gateway"]})
		(_play as PlacePlay).open_router(id)
	else:
		_after = _game._switch_sheet
		(_play as PlacePlay).open_switch(id)


func _lay_over(other: Sheet) -> void:
	_after = other
	_router_before = _game._router_at
	_switch_before = _game._switch_at
	_game._desk._show_sheet(other)


func _on_other_closed(other: Sheet) -> void:
	if _after != other:
		return
	_after = null
	_is_coming_back = true
	_game._router5_sheet.set("given", {})
	_game._router_at = _router_before
	_game._switch_at = _switch_before
	_come_back.call_deferred()


func _come_back() -> void:
	_is_coming_back = false
	if not _how().is_empty() and (_game._open_sheet == null or not _game._open_sheet.is_open):
		sheet.show_how(_how())
		_game._desk._show_sheet(sheet)
	_game._steps._refresh_guide()


# ---------------------------------------------------------------------------
# Cables on the drawing

## A line from one hole to another. With a cable in one of them it is moved: a plug in the router or the switch is pulled out and put in the
## other hole, and what hangs on the cable stays on it. A line out to nowhere pulls it out.
func _on_pulled(from: String, to: String) -> void:
	var a: String = _hole(from)
	var b: String = _hole(to) if to != "" else ""
	if a == "" or (to != "" and b == ""):
		return
	if b != "" and _cable_in(a) < 0 and _cable_in(b) >= 0:
		var first: String = a
		a = b
		b = first
	var cable: int = _cable_in(a)
	if b == "" or cable >= 0 and _cable_in(b) >= 0:
		if b != "":
			sheet.show_result({"ok": false, "text": str(_words()["taken"])})
		elif cable >= 0:
			_send_cable(DisconnectCableCommand.new(cable))
		return
	var stays: String = a
	if cable >= 0:
		if str(_state["devices"][a.get_slice("/", 0)]["kind"]) == "switch" or (_state["devices"][a.get_slice("/", 0)] as Dictionary).get("nets", []).size() > 0 and not a.contains("_air/"):
			stays = _peer(a)
		if stays.get_slice("/", 0) == b.get_slice("/", 0):
			sheet.show_result({"ok": false, "text": str(_words()["same_box"])})
			return
		var was: Array = [a, _peer(a)]
		if not _send_cable(DisconnectCableCommand.new(cable)):
			return
		if not _send_cable(ConnectCableCommand.new(stays, b)):
			_host.submit(ConnectCableCommand.new(was[0], was[1]))
		return
	_send_cable(ConnectCableCommand.new(stays, b))


func _send_cable(command: NetCommand) -> bool:
	var reply: Dictionary = _host.submit(command)
	if bool(reply["ok"]):
		_sounds.play("cable_take" if command is DisconnectCableCommand else "plug_in", -6.0)
	sheet.show_result(reply)
	return bool(reply["ok"])


## The hole itself, or the only one there is on the thing that was pointed at.
func _hole(spot: String) -> String:
	if spot.contains("/"):
		return spot
	if not (_state["devices"] as Dictionary).has(spot):
		return ""
	var ports: Array = (_state["devices"][spot]["ports"] as Dictionary).keys()
	return spot + "/" + str(ports[0]) if ports.size() == 1 else ""


func _cable_in(port_id: String) -> int:
	return int(_state["devices"][port_id.get_slice("/", 0)]["ports"][port_id.get_slice("/", 1)]["cable_id"])


func _peer(port_id: String) -> String:
	return str(_state["devices"][port_id.get_slice("/", 0)]["ports"][port_id.get_slice("/", 1)]["peer"])
