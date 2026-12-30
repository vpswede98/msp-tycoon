class_name SchoolPlay
extends PlacePlay
## The computer room at Fallåsskolan: sixteen computers, the box in the cabinet that hands out the addresses, and Agneta. In the
## evening one may look and ask. In a lesson, or when we have begun in one, things may be changed.
##
## The room draws its own cables as one picture, because there are 36 of them. One that is pulled becomes an ordinary cable, and stays one
## (_loose). Only the screen somebody sits at is a real one.

## Farther than this from their computer, and whoever has moved for the player sits down at it again, metres.
const GONE := 1.35
const LESSONS_END := 15 * 60
const MANY := 4                ## so many numbers are said one by one
const PAGES: PackedStringArray = ["board", "map", "cabinet", "rules", "turns"]
## What is brought -> the box it lies in on the floor, and what it is put up as.
const BOXES: Dictionary[String, String] = {"r8": "BoxRouter", "s24v": "BoxSwitch", "r5": "BoxR5", "r5g": "BoxR5"}
const INSTEAD: Dictionary[String, Array] = {"r8": ["s_box", "ModelR8"], "s24v": ["s_switch", "ModelV"]}

var _words: Dictionary = {}
var _loose: Dictionary[String, bool] = {}   # cables somebody has had in their hands, by their two sockets
var _drawn: String = ""
var _live: String = ""                      # the screen that is real now
var _greeted: bool = false
var _sketch: SketchSheet
var _sitters: Dictionary[int, Node3D] = {}   # who sits at which computer in a lesson
var _heard: Dictionary[String, int] = {}     # how many times each of them has been asked
var _has_opened: bool = false                # all of them have the page the teacher asked for
var _is_trying: bool = false                 # they open it just now, and nothing is said about what comes next
var _fix: FixPlay                            # the October update, on the screen that is real now
var _loading: Array[int] = []                # the screens that have not come to their page yet, while all of them open one


func _on_build() -> void:
	_words = GarageGame._read_data("res://data/place_prompts.json")["school"]
	_fix = FixPlay.new(_game, self)


func _school() -> Dictionary:
	return _firm()["school"]


func _say(key: String, values: Dictionary = {}) -> String:
	return str(_words[key]).format(values)


func _room() -> SchoolRoom:
	return room as SchoolRoom


## There is a lesson while the player is here: only on the day Agneta has been promised.
func is_lesson() -> bool:
	return int(_firm()["clock"]) < LESSONS_END and GameDate.is_working_day(int(_firm()["day"]))


# ---------------------------------------------------------------------------
# Coming and going

func _on_enter() -> void:
	_greeted = false
	_drawn = ""
	_live = ""
	var lesson: bool = is_lesson()
	_room().set_time("morning" if lesson else "evening")
	_room().set_pupils(lesson)
	_sitters.clear()
	_heard.clear()
	var agneta := AgnetaView.new()
	agneta.name = "Agneta"
	agneta.transform = _room().place_of("StandAgneta")
	room.add_child(agneta)
	add_person("agneta", agneta, _say("agneta_name"))
	agneta.key_turned.connect(func() -> void: mix.happen_at("keys", agneta.mouth() + Vector3(0, -0.55, 0)))
	if lesson:
		_let_the_class_in()
	# The whole door is the way out, and not only the part round its handle.
	for way: Interactable in _spots("leave"):
		way.answer_for([room.find_child("Door", true, false) as Node3D] as Array[Node3D])
	_computers_answer()
	mix.set_lesson(lesson)
	mix.play("school_door_shut")
	_game._places.errands.enter_school(room)
	say_aloud("agneta", _hello())


## Over a table one sees the casing, the back of a screen or the keyboard as often as the picture. They all mean the computer they belong to,
## after everything else that is there.
func _computers_answer() -> void:
	for spot: Interactable in _spots("pc"):
		var number: String = "%02d" % _number(spot.target)
		var parts: Array[Node3D] = []
		for part: String in ["Screen%s/Model", "Keyboard%s", "Pc%s"]:
			var node := room.get_node_or_null("Computers/" + part % number) as Node3D
			if node != null:
				parts.append(node)
		spot.answer_with(parts, [] as Array[Node3D])


func _let_the_class_in() -> void:
	for number: int in SchoolRoom.PUPILS:
		var called: String = str(SchoolRoom.PUPILS[number][0])
		var pupil: PupilView = PupilView.new()
		if called != "pupil":
			pupil = ClassmateView.new()
			(pupil as ClassmateView).named = called
		pupil.name = called.capitalize()
		pupil.transform = _room().seat_of(number)
		room.add_child(pupil)
		_sitters[number] = pupil
		add_person(called, pupil, str(_words["class"][called]["name"]))
	var teacher := TeacherView.new()
	teacher.name = "Teacher"
	teacher.transform = _room().place_of("StandTeacher")
	room.add_child(teacher)
	add_person("teacher", teacher, str(_words["class"]["teacher"]["name"]))


func _on_leave() -> void:
	_loading.clear()
	_has_opened = false
	_is_trying = false
	_rest_screen()
	_fix.leave()


## What she says when the player comes in, from what is true now.
func _hello() -> String:
	var care: String = _game._places.errands.agneta_hello()
	if care != "":
		return care
	var stage: String = str(_school()["stage"])
	if stage == SchoolJob.MAIL:
		return _say("hello_first")
	if is_lesson():
		return _say("hello_lesson")
	if stage == SchoolJob.AGAIN and bool(_school()["mended"]) and not (_school().get("later", {}) as Dictionary).is_empty():
		return _say("hello_later")
	if stage in [SchoolJob.AGAIN, SchoolJob.RINGS] and not bool(_school()["mended"]):
		return _say("hello_again")
	return _say("hello_works" if bool(_school()["mended"]) else "hello_more")


# ---------------------------------------------------------------------------
# What the state shows

func _on_change(before: Dictionary) -> void:
	for pair: Array in INSTEAD.values():
		var box: Node3D = _devices[str(pair[0])]
		var is_new: bool = str(_state["devices"][pair[0]].get("model", "")) in ["r8", "s24v"]
		(box.get_node("Model") as Node3D).visible = not is_new
		(box.get_node(str(pair[1])) as Node3D).visible = is_new
	var here: Dictionary[String, String] = {}
	for order: Dictionary in arrived():
		here[str(BOXES.get(str(order["item"]), ""))] = str(order["item"])
	for box_name: String in ["BoxRouter", "BoxSwitch", "BoxR5"]:
		var parcel: Node3D = room.get_node("Brought/" + box_name) as Node3D
		parcel.visible = here.has(box_name)
		var spot: Interactable = parcel.get_node("OpenBox") as Interactable
		spot.enabled = here.has(box_name)
		if here.has(box_name):
			spot.target = here[box_name]
	CableMath.look_round(room)
	_show_pages()
	_draw_cables()
	_fix.change(before)
	var saw: Array[String] = CareLines.agneta_saw(before, _state)
	if not saw.is_empty():
		_fix.note_seen.call_deferred(CareTalk.SAW)
		for line: String in saw:
			say_aloud("agneta", line)


## Who is without stands on the screens, for whoever walks past. In the evening they are all off.
func _show_pages() -> void:
	for id: String in _pcs():
		var number: int = _number(id)
		var holder: Node = room.get_node_or_null("Computers/Screen%02d" % number)
		if holder == null or not is_lesson():
			continue
		var page: String = str(holder.get_meta("page"))
		if not _has_internet(id) or _loading.has(number):
			page = "none"
		elif page == "none" or _has_opened:
			page = "web"
		if _room().page_of(number) != page:
			_room().set_page(number, page)


func _pcs() -> Array:
	return _facts()["room"] as Array


static func _number(id: String) -> int:
	return id.trim_prefix("s_pc").to_int()


## As it stands on the screen: an address that somebody has given it, or has typed in.
func _has_internet(id: String) -> bool:
	for one: Dictionary in _school().get("room", []):
		if str(one["id"]) == id:
			return bool(one["ok"])
	return true


# ---------------------------------------------------------------------------
# The cables

static func _pair(a: String, b: String) -> String:
	return "%s %s" % ([a, b] if a < b else [b, a])


## True for a cable that is only part of the room's own picture.
func draws(cable: Dictionary) -> bool:
	return is_here() and str(cable["a"]).begins_with("s_") and not _loose.has(_pair(str(cable["a"]), str(cable["b"])))


func _draw_cables() -> void:
	var colours: Dictionary[String, String] = {}
	for entry: Array in _room().net_cables():
		colours[_pair(str(entry[0]), str(entry[1]))] = str(entry[2])
	var list: Array = []
	var now: String = ""
	for cable: Dictionary in _state["cables"]:
		var key: String = _pair(str(cable["a"]), str(cable["b"]))
		if not colours.has(key):
			# Nobody drew it there: one of ours, from an earlier evening.
			_loose[key] = true
		if draws(cable) and _game._has_socket(str(cable["a"])) and _game._has_socket(str(cable["b"])):
			list.append([cable["a"], cable["b"], colours[key]])
			now += key + ";"
	if now != _drawn:
		_drawn = now
		_room().draw_net_cables(list)
		_game._hands._show_cables()


func _colour_of(port_a: String, port_b: String) -> Color:
	for entry: Array in _room().net_cables():
		if _pair(str(entry[0]), str(entry[1])) == _pair(port_a, port_b):
			return Color(str(entry[2]))
	return Color.TRANSPARENT


## The one that is clicked is taken out of the picture first. The rest is as everywhere.
## The cabinet is a steel box that is open towards the room. Nothing in it is reached through its sides or its door.
func is_behind_a_wall(item: Interactable, eye: Vector3) -> bool:
	if room != null and room.is_ancestor_of(item):
		var rack := room.get_node("Cabinet/Rack") as Node3D
		var at: Vector3 = rack.to_local(item.global_position)
		if absf(at.x) < 0.30 and at.y > 0.0 and at.y < 0.56 and at.z < 0.45 and rack.to_local(eye).z < 0.46:
			return true
	return super(item, eye)


func click_port(port_id: String) -> bool:
	if _game._held != null:
		return false
	for cable: Dictionary in _state["cables"]:
		if [str(cable["a"]), str(cable["b"])].has(port_id) and draws(cable):
			if not bool(_school()["may_change"]):
				_hud.say(_say("not_tonight"), 6.0)
				return true
			_loose[_pair(str(cable["a"]), str(cable["b"]))] = true
			_draw_cables()
			_game._hands._show_cables()
			if _game._cables.has(int(cable["id"])):
				_game._cables[int(cable["id"])].colour = _colour_of(str(cable["a"]), str(cable["b"]))
			return false
	return false


# ---------------------------------------------------------------------------
# The screens

func _wake_screen(id: String) -> void:
	if _live == id:
		return
	_rest_screen()
	var monitor: MonitorScreen = _room().live_screen(id)
	if monitor == null:
		return
	_live = id
	_take_screen(monitor)
	show_on_screen(id, true)
	_fix.change({})


func _rest_screen() -> void:
	if _live == "" or room == null:
		return
	_fix.drop(_live)
	_game._monitors.erase(_live)
	_own_screens.erase(_live)
	_room().rest_screen(_live)
	_live = ""


func _on_process(delta: float) -> void:
	_fix.on_process(delta)
	if _live != "" and _game._mode == GarageGame.Mode.WALK and _game._open_sheet == null and _game._seated_at != _live:
		_rest_screen()
	for number: int in _sitters:
		if _room().is_aside(number) and _live == "" and _game._mode == GarageGame.Mode.WALK and _away_from(number) > GONE:
			_room().set_aside(number, false, _sitters[number])
			mix.happen_at("chair_scrape", _sitters[number].global_position, -14.0)


func _away_from(number: int) -> float:
	var seat: Vector3 = room.to_global(_room().seat_of(number).origin)
	return Vector2(seat.x - _player.global_position.x, seat.z - _player.global_position.z).length()


## Somebody else needs the computer for a moment.
func _make_room(number: int) -> void:
	if not _sitters.has(number) or _room().is_aside(number):
		return
	_room().set_aside(number, true, _sitters[number])
	mix.happen_at("chair_scrape", _sitters[number].global_position, -11.0)
	var called: String = str(SchoolRoom.PUPILS[number][0])
	say_aloud(called, str(_words["class"][called]["moves"]))


## It goes on the player's drawing, with the address it has now.
func _look_at(id: String) -> void:
	if (_state["devices"] as Dictionary).has(id):
		_host.submit(LookCommand.new(id))


## One that had given up has an address again. Whoever has seen how it was done does the same on the others, a moment later.
func _after_renew(id: String, reply: Dictionary) -> void:
	var others: Array = reply.get("followed", []) as Array
	if others.is_empty():
		return
	var numbers: String = GuideCare._join(others.map(func(one: String) -> String: return str(_number(one))))
	var who: String = "sara" if people.has("sara") else "agneta"
	var here: Node3D = room
	await _game.get_tree().create_timer(2.6).timeout
	if room == here and people.has(who):
		say_aloud(who, _say("followed", {"n": _number(id), "others": _say("followed_one" if others.size() == 1 else "followed_rest" if others.size() > MANY else "followed_more", {"others": numbers})}))


## The teacher lets the whole class open a page. The screens go empty, and the maps come up one after another, as they do when sixteen ask at once.
## It begins when the player has put her words away and can look round. What she sees she says afterwards.
func _all_at_once(seen: String) -> void:
	if _is_trying:
		return
	var here: Node3D = room
	_is_trying = true
	_has_opened = true
	_loading.clear()
	for id: String in _pcs():
		_loading.append(_number(id))
	_show_pages()
	while _game._places.talks.is_on():
		await _game.get_tree().process_frame
		if room != here:
			return
	mix.happen_at("chair_scrape", people["teacher"].global_position, -18.0)
	_game._steps._refresh_guide()
	var order: Array[int] = _loading.duplicate()
	order.sort_custom(func(a: int, b: int) -> bool: return (a * 7) % 17 < (b * 7) % 17)
	await _game.get_tree().create_timer(3.0).timeout
	for number: int in order:
		if room != here:
			return
		_loading.erase(number)
		_show_pages()
		await _game.get_tree().create_timer(0.25 + 0.1 * float(number % 5)).timeout
	await _game.get_tree().create_timer(1.0).timeout
	if room != here:
		return
	say_aloud("teacher", seen)
	_is_trying = false
	_game._talk._friend_check()
	_game._steps._refresh_guide()


func in_the_middle_of() -> Dictionary:
	return _words["trying"] as Dictionary if _is_trying else {}


func key(code: Key) -> bool:
	if code != KEY_TAB:
		return false
	_sketch = _game._sketch_sheet
	_sketch.show_sketch(place, _state)
	return true


# ---------------------------------------------------------------------------
# Agneta, the class and their teacher

func talk_to(who: String) -> void:
	if not people.has(who):
		return
	if (_words["class"] as Dictionary).has(who):
		_game._places.talks.begin_lines(who, people[who], _names[who], who, [_class_says(who)], _teachers_lines if who == "teacher" else func() -> Array[Dictionary]: return [])
		return
	_aloud.clear()
	var care: Array = _game._places.errands.agneta_says()
	if not care.is_empty():
		_game._places.talks.begin_lines(who, people[who], _names[who], who, care, _game._places.errands.agneta_lines)
		return
	_game._places.talks.begin_lines(who, people[who], _names[who], who, [_opening()], _her_lines)


func _teachers_lines() -> Array[Dictionary]:
	var out: Array[Dictionary] = ErrandPlay.said_lines("teacher", _school()["teacher_lines"] as Array)
	for one: Dictionary in out:
		one["after"] = func() -> Array:
			_all_at_once(str(_game._places.talks.answer.get("seen", "")))
			return []
	return out


func _her_lines() -> Array[Dictionary]:
	return ErrandPlay.said_lines("agneta", _school()["lines"] as Array, SchoolWork.says(int(_firm()["day"])))


func _opening() -> String:
	if bool(_school()["may_change"]):
		if bool(_school()["mended"]):
			return _say("agneta_mended")
		return _say("agneta_mend" if is_lesson() else "agneta_evening")
	if str(_school()["stage"]) != SchoolJob.MAIL or (_school()["said"] as Array).any(func(line: String) -> bool: return line.begins_with("agneta/")):
		return _say("agneta_more")
	return _say("agneta_first")


## What is true for this one now. Whoever is asked again says the next thing.
func _class_says(who: String) -> String:
	var about: String = "works"
	var values: Dictionary = {"who": _turn_at("6")}
	if who == "teacher":
		about = "tested" if (_school()["said"] as Array).has("teacher/all") else "mended" if bool(_school()["mended"]) else "without" if _pcs().all(func(id: String) -> bool: return not _has_internet(id)) else "works"
	else:
		for number: int in SchoolRoom.PUPILS:
			if str(SchoolRoom.PUPILS[number][0]) == who and not _has_internet("s_pc%02d" % number):
				about = "without"
		if about == "works" and bool(_school()["mended"]):
			about = "mended"
		for bad: String in _words["turns"]:
			if about == "works" and _turn_at(bad) == _names[who] and not _has_internet("s_pc%02d" % bad.to_int()):
				about = "turn"
				values["n"] = bad
	var lines: Array = _words["class"][who][about]
	var next: int = _heard.get(who + about, 0)
	_heard[who + about] = next + 1
	return str(lines[next % lines.size()]).format(values)


## Who has that number today, as on the list on the wall.
func _turn_at(number: String) -> String:
	var turns: Array = _words["turns"][number]
	return str(turns[mini(int(GameDate.of(int(_firm()["day"]))["weekday"]), turns.size() - 1)])


# ---------------------------------------------------------------------------
# What can be clicked

func _prompt(target: Interactable, free_hands: String) -> Array:
	match target.kind:
		"look":
			return [_say("look_" + target.target), free_hands == "", free_hands]
		"pc":
			var number: int = _number(target.target)
			var second: String = free_hands
			if second == "" and is_lesson() and _room().page_of(number) == "none":
				second = _say("no_page")
			var pc: String = str(_state["devices"][target.target]["name"])
			if _sitters.has(number) and not _room().is_aside(number):
				return [_say("move", {"who": _names[str(SchoolRoom.PUPILS[number][0])], "pc": pc}), free_hands == "", second]
			return ["Sit down at %s" % pc, free_hands == "", second]
	return []


func _use(target: Interactable) -> bool:
	match target.kind:
		"look":
			_look_closely(target.target)
			return true
		"pc":
			_make_room(_number(target.target))
			_wake_screen(target.target)
			return false
		"box":
			_put_up(target.target)
			return true
	return false


func _look_closely(what: String) -> void:
	if not PAGES.has(what):
		_look_at(what)
		_hud.say(_say("fibre"), 6.0)
		return
	_game._paper_sheet.call("show_paper", _words["pages"][what], {})
	_game._desk._show_sheet(_game._paper_sheet)


## A better box takes the old one's place and has its settings. Anything else gets a place of its own.
func _put_up(item: String) -> void:
	if not bool(_school()["may_change"]):
		_hud.say(_say("not_tonight"), 6.0)
		return
	var thing: String = str(order_of_item(item).get("name", ""))
	var old: String = str((INSTEAD.get(item, [""]) as Array)[0])
	if old == "":
		_unpack(item, thing, false)
		return
	var page: Dictionary = {"title": thing, "lines": [_say("where", {"old": str(_state["devices"][old]["name"])})],
			"buttons": [{"id": "instead", "text": _say("instead", {"old": str(_state["devices"][old]["name"])})}, {"id": "beside", "text": _say("beside")}]}
	_game._errands.ask(page, func(answer: String) -> void:
		_game._desk._close_sheet()
		_unpack(item, thing, answer == "instead"))


func _unpack(item: String, thing: String, instead: bool) -> void:
	if bool(unpack_item(item, instead)["ok"]):
		_hud.say(str(_game._places.outing.words["swapped" if instead else "placed"]).format({"thing": thing}), 6.0)


## Which of the computers in the room the step can be done at.
func _any_of_them() -> Array:
	if Guide.step(_state) == "rest_here":
		return GuideCareC2._left_at(_state, SchoolDay.SITE).filter(func(id: String) -> bool: return _pcs().has(id))
	return (_school()["can_ask"] as Array).duplicate()


func _mark(target: Dictionary) -> Dictionary:
	if str(target["kind"]) == "device" and str(target["device"]) == "s_box":
		# The switch is right above it in the cabinet, and a tag over the box would lie on that. It hangs under Agneta's strip of tape,
		# which is there to be read.
		var around: PackedVector3Array = _game._steps._around(_devices["s_box"])
		around.append_array(_game._steps._around(_room().get_node("Cabinet/BoxNote") as Node3D))
		return {"text": _say("mark_box"), "at": _devices["s_box"].flag_position(), "around": around, "below": true, "kind": "router5", "targets": ["s_box"]}
	if str(target["kind"]) == "device" and str(target["device"]).begins_with("s_pc"):
		for spot: Interactable in _spots("pc"):
			if spot.target == str(target["device"]):
				return {"text": _say("mark_update" if Guide.step(_state) == "rest_here" else "mark_pc"), "at": spot.global_position + Vector3(0, 0.32, 0), "kind": "pc", "targets": _any_of_them()}
	if str(target["kind"]) == "person" and str(target["who"]) == "agneta":
		return {"text": _say("mark_agneta"), "at": over_head("agneta"), "kind": "person", "targets": ["agneta"]}
	return {}
