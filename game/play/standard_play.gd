extends GamePart
## How we do it: the paper on the desk in our office, and the sheet it opens. OfficePlay makes one and asks it, as it asks LampPlay.
##
## When the player is at one of the homes, its router and its switch are set on their usual pages. This one opens them, and lays the drawing
## out again when they are put away. It shows the state and sends commands.

const StandardSheet := preload("res://ui/sheets/standard_sheet.gd")
const KIND := "how_paper"
const ID := "how"
## At the front of the desk, on top of what lies there, and larger than the slips that customers leave.
const TILT := 0.016                       ## its back edge rests on the clipboard
const LIES := Transform3D(Basis(Vector3(0, 1, 0), 0.11), Vector3(-0.497, 0.7388, 0.222))
const LARGE := 1.4
const WALL := Transform3D(Basis(Vector3(0, 1, 0), -PI / 2.0) * Basis(Vector3(0, 0, 1), -0.022), Vector3(2.097, 1.50, 2.99))    ## beside the hooks, where it hangs when it holds
const SHEET := Vector2(0.210, 0.297)
const HANGS := "how_wall"
const HAND := 0.15                        ## metres from its middle, where it still answers

var sheet: StandardSheet
var _play: PlacePlay
var _paper: Node3D
var _told_day: int = -1
var _after: Sheet                         ## the page that was opened from the drawing. When it is put away, the drawing is back
var _router_before: String = ""
var _switch_before: String = ""
var hand: PaperHand                       ## the paper on its way to the wall
var _hanging: DrawnPaper
var _hanging_says: String = ""
var _wall: Interactable                   ## where it goes, while it is carried
var _is_carried: bool = false
var _is_coming_back: bool = false         ## that page has been put away, and the drawing is not back yet


func _init(game: GarageGame, play: PlacePlay) -> void:
	super(game)
	_play = play


func _how() -> Dictionary:
	return _firm().get("standard", {}) as Dictionary


func _words() -> Dictionary:
	return Standard.file()["desk"]


func _story() -> Dictionary:
	return _how().get("story", {}) as Dictionary


static func _say(key: String) -> String:
	return str(StandardDay.value("room")[key])


func enter() -> void:
	_told_day = -1


func leave() -> void:
	_paper = null
	if _is_carried:
		_player.carrying = false
	_is_carried = false
	hand = null
	_hanging = null
	_wall = null


func change() -> void:
	var there: bool = not _how().is_empty() and _play.room != null and str((_firm().get("office", {}) as Dictionary).get("desk", "")) != ""
	if there and _paper == null:
		_lay_out()
	if _paper != null:
		_paper.visible = there
		var spot := _paper.get_node("Use") as Interactable
		var hangs: bool = bool(_story().get("hangs", false))
		if there and (hangs or _is_carried) and _hanging == null:
			_make_hanging()
		if _hanging != null and not _is_carried:
			_hanging.visible = hangs
			_wall.enabled = hangs
			_hanging.transform = WALL
			_write_hanging()
		_paper.visible = there and not hangs and not _is_carried
		spot.enabled = _paper.visible
		# When there is nothing more to do with it, the folder and the clipboard it lies on come first.
		spot.priority = 0 if there and (not bool(_how()["over"]) or _story().has("hangs") and not hangs) else 1
	if there and int(_how()["version"]) == 0 and not bool(_story().get("hangs", false)) and _told_day != int(_firm()["day"]):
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
	var words: Dictionary = _words()["card"].merged(StandardDay.value("room")["alone_card"] if bool(_story().get("alone", false)) else {}, true)
	var homes: Array = _how()["places"]
	var with: Dictionary = {"who": _how()["called"], "version": _how()["version"]}.merged(_how()["given"] as Dictionary)
	var where: String = "write"
	if there != "":
		with["place"] = homes.filter(func(home: Dictionary) -> bool: return str(home["id"]) == there)[0]["name"]
		where = "there_away" if not is_open else "there_page" if _after != null and _after != _game._trace_sheet else "there"
	elif _how().has("asked"):
		where = "asked"
		with.merge(_how()["asked"] as Dictionary)
	elif bool(_how()["over"]):
		where = "over"
	elif int(_how()["version"]) > 0:
		var open: Array = homes.slice(1).filter(func(home: Dictionary) -> bool: return not bool(home["works"]))
		where = "send" if open.any(func(home: Dictionary) -> bool: return int(home["version"]) != int(_how()["version"]) or not (home["left"] as Array).is_empty()) else "change"
	var out: Dictionary = {"task": str(words["there_task"]).format(with) if there != "" else str(_words()["heading"]), "where": str(words[where]).format(with), "say": str(words["say"]).format(with), "note": ""}
	if where == "asked":
		out["say"] = str(words["asked"]).format(with)
	if there != "":
		out["note"] = str(words["note"]).format(with)
		out["say"] = str(words["say_there"]).format(with)
		if homes.any(func(home: Dictionary) -> bool: return str(home["id"]) == there and bool(home["works"])):
			out["say"] = str(words["say_done"]).format(with)
	return out


func prompt(target: Interactable, free_hands: String) -> Array:
	if _is_carried:
		return [_say("hang_here"), true, _say("back")] if target == _wall else [_say("holding"), false, _say("back")]
	return [str(_words()["use"]), free_hands == "", free_hands] if target.kind == KIND else []


func use(target: Interactable) -> bool:
	if _is_carried:
		if target == _wall:
			_hang()
		else:
			_hud.nudge_prompt()
		return true
	if target.kind != KIND:
		return false
	open()
	return true


## In March the line about the alarm centre is taken out by itself, and `is_whole` is the way from there to all of it.
func open(is_whole: bool = false) -> void:
	if _how().is_empty():
		return
	var march: MarchPlay = (_play as OfficePlay).march if _play is OfficePlay else null
	if march != null and not is_whole and march.wants_paper():
		march.open()
		return
	if sheet == null:
		_make_sheet()
	sheet.show_how(_how(), true)
	_game._desk._show_sheet(sheet)
	_game._steps._refresh_guide()
	_sounds.play("paper", -6.0)


# ---------------------------------------------------------------------------
# Up on the wall

func _on_the_wall() -> Dictionary:
	var lines: Array = (_how()["lines"] as Array).map(func(line: Dictionary) -> Dictionary: return {"text": str(line["before"]) + str(line["value"]) + str(line["after"]), "how": str((_how()["paper"] as Dictionary).get(line["id"], ""))})
	return {"heading": str(_words()["heading"]), "lines": lines, "how": {"look": Standard.file()["sheet"]["look"], "leave": Standard.file()["sheet"]["leave"]}}


## A line has been changed since it was hung there.
func _write_hanging() -> void:
	var words: Dictionary = _on_the_wall()
	if JSON.stringify(words) == _hanging_says:
		return
	_hanging_says = JSON.stringify(words)
	(_hanging.face as SpringDrawing).words = words
	_hanging.draw_again()


func _make_hanging() -> void:
	var words: Dictionary = _on_the_wall()
	_hanging_says = JSON.stringify(words)
	var colour := Color("e6e1d1")
	_hanging = DrawnPaper.make(SHEET, HowPaperDrawing.of(SHEET * 1000.0, words, colour), null, false, colour)
	_hanging.name = "HowOnTheWall"
	_play.room.add_child(_hanging)
	_hanging.transform = WALL
	_wall = Interactable.new()
	_wall.name = "HowWall"
	_wall.kind = KIND
	_wall.target = HANGS
	_wall.radius = 0.16
	_wall.reach = 2.2
	_play.room.add_child(_wall)
	_wall.transform = WALL
	_wall.rest_box = AABB(Vector3(-0.13, -0.17, -0.02), Vector3(0.26, 0.34, 0.05))


func is_held() -> bool:
	return _is_carried


## From the desk, low in the hand, so that the way there is seen over it.
func _take_it() -> void:
	_game._desk._close_sheet()
	if hand == null:
		hand = PaperHand.new()
		hand.name = "HowHand"
		_play.room.add_child(hand)
		hand.setup(_player.camera())
		hand.put_down.connect(_on_put_down)
	_is_carried = true
	change()
	_hanging.visible = true
	_hanging.global_transform = _paper.global_transform.orthonormalized() * Transform3D(Basis(Vector3(1, 0, 0), Vector3(0, 0, -1), Vector3(0, 1, 0)), Vector3(0, 0.004, 0))
	hand.take(_hanging, SHEET, _hanging.transform, 0.40, -0.27, 0.0)
	_wall.enabled = true
	_sounds.play("paper", -5.0)
	_game._steps._refresh_guide()


## True when it was in the hands.
func put_back() -> bool:
	if not _is_carried:
		return false
	if not hand.is_on_its_way_down():
		hand.put_back()
		_sounds.play("paper", -7.0)
	return true


func _on_put_down() -> void:
	_is_carried = false
	change()
	_game._steps._refresh_guide()


func _hang() -> void:
	var from: Transform3D = _hanging.global_transform
	var reply: Dictionary = _host.submit(HangStandardCommand.new())
	if not bool(reply["ok"]):
		_hud.say(str(reply["text"]), 5.0)
		return
	hand.let_go()
	_is_carried = false
	change()
	var to: Transform3D = _hanging.global_transform
	_hanging.create_tween().tween_method(func(at: float) -> void: _hanging.global_transform = from.orthonormalized().interpolate_with(to, at), 0.0, 1.0, 0.36).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_sounds.play_at("paper", to.origin, -3.0)
	_hud.say(_say("hung"), 6.5)
	_game._save()
	_game._steps._refresh_guide()


func on_process(delta: float) -> void:
	if hand != null and (_is_carried or hand.is_holding()):
		hand.process(delta)


func step_where(step: String) -> String:
	return _say("carried") if _is_carried and step == "way_hang" else ""


## As in PlacePlay._mark(), or {}.
func mark(target: Dictionary) -> Dictionary:
	if str(target.get("kind", "")) != "thing" or str(target.get("thing", "")) != "how_paper" or _paper == null:
		return {}
	if _is_carried:
		return {"text": _say("mark_hang"), "at": WALL.origin + Vector3(0, 0.20, 0), "kind": KIND, "targets": [HANGS]}
	return {"text": _say("mark_paper"), "at": _paper.global_position + Vector3(0, 0.10, 0), "around": _game._steps._around(_paper), "kind": KIND, "targets": [ID, ""]}


func _make_sheet() -> void:
	sheet = StandardSheet.new()
	_game._places.add_sheet(sheet)
	sheet.written.connect(_on_written)
	sheet.went.connect(_on_went)
	sheet.why_wanted.connect(_on_why)
	sheet.hang_wanted.connect(_take_it)
	sheet.thing_opened.connect(_on_thing)
	sheet.pulled.connect(_on_pulled)
	sheet.help_wanted.connect(func() -> void: sheet.jocke_says(str(card()["say"])))
	sheet.sounded.connect(func(sound: String, db: float) -> void: _sounds.play(sound, db))
	sheet.closed.connect(func() -> void:
		_game._save()
		_look_again.call_deferred())
	for other: Sheet in [_game._trace_sheet, _game._router5_sheet, _game._switch_sheet]:
		other.closed.connect(_on_other_closed.bind(other))


## What is next was not asked while the paper lay open.
func _look_again() -> void:
	_game._talk._friend_check()
	_game._steps._refresh_guide()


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
