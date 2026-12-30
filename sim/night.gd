class_name NightCall
extends RefCounted
## The night the power goes out: how far the player has come with Jocke's generator, which
## plugs are in, and whether what hangs on it is more than it gives. The values are in
## data/night.json.
##
## Firm owns one of these. It knows nothing about the network: NetworkSim asks it who has
## power, and works out who needs what.
##
## The night belongs to the evening before it. The day in the calendar does not change until
## the player goes home the second time, so all that falls on the next day happens then, once.

const DATA_PATH := "res://data/night.json"
const NONE := "none"
const ON := "on"
const DONE := "done"
const STATES: PackedStringArray = [NONE, ON, DONE]
const RADIATOR := "radiator"
const LIGHT_SWITCH := "light_switch"
const STREET := "street"  # what is seen past the open door
const FLAGS: PackedStringArray = ["looked", "door", "rolled", "running", "tripped", "told"]
## Why the customers lost their way in again: it was switched off, there was too much on it, a plug
## they need came out, the lead came out, the strip was plugged into the wall again, or it is a cable
## or a setting.
const STOPPED := "stopped"
const TOO_MUCH := "too_much"
const PLUG := "plug"
const LEAD := "lead"
const WALL := "wall"  # the strip's own plug went back in the wall
const OTHER := "other"
const REASONS: PackedStringArray = [STOPPED, TOO_MUCH, PLUG, LEAD, WALL, OTHER]
## How it went when the generator came to feed the strip: "" for well. It stopped at once because too much
## was plugged in, or because the strip still sits in the wall, for the first time or once more.
const TRIP := "trip"
const SURGE := "surge"
const SURGE_AGAIN := "surge_again"

var state: String = NONE
## The evening before it, or -1.
var day: int = -1
var looked: bool = false
var door: bool = false  # the garage door is open
var rolled: bool = false  # the generator stands outside the door
var outlet: int = 0  # which of its outlets the lead from the power strip is in, 0 for none
var running: bool = false
var tripped: bool = false  # it stopped because too much was plugged in, and has not run since
var plugs: Dictionary = {}  # thing -> whether its plug is in the power strip
## The strip has two cords: its own, and the one Jocke put on for his lead. While its own plug is in the
## wall, the generator's current goes out on the street.
var wall: bool = true
## That has happened tonight. It never does when the plug is pulled in time.
var surged: bool = false
## The player has pulled the strip's own plug, and it is still out. It can also be out in a file from before it
## counted, and then nobody has done anything.
var pulled: bool = false
var spared_told: bool = false  # Jocke has said what that was worth
## The player's last pull at the strip's own plug put it back. What then feeds the street is their doing, and he
## says so, also after the game has been saved and loaded.
var put_it_back: bool = false
var told: bool = false  # Micke knows that it works
var tells: int = 0  # how many times he has been told that
## It worked, and then it did not. Micke sees that at home and rings: note_who() knows when.
var worked: bool = false  # everybody has got in at least once tonight
var why: String = ""  # what took them out the last time, one of REASONS, or "" when nothing has
var why_thing: String = ""  # the thing whose plug it was
var ringing: bool = false  # the phone rings now
var rings: int = 0  # how often he has rung about this time
var calls: int = 0  # how many times it has gone down and he has rung about it
var talks: int = 0  # how many of his calls were answered
## The cables that led the customers in when the lights went out: port -> port.
var wires: Dictionary = {}

var _data: Dictionary = {}
var _all_in: bool = false  # what note_who() was told the last time


func _init() -> void:
	_data = OutWork.read_file(DATA_PATH)


func reset() -> void:
	state = NONE
	day = -1
	wires = {}
	plugs = {}
	outlet = 0
	for flag: String in FLAGS:
		set(flag, false)
	wall = true
	surged = false
	pulled = false
	put_it_back = false
	_forget_calls()


func _forget_calls() -> void:
	tells = 0
	worked = false
	why = ""
	why_thing = ""
	ringing = false
	rings = 0
	calls = 0
	talks = 0
	spared_told = false
	_all_in = false


# ---------------------------------------------------------------------------
# Reading

func is_on() -> bool:
	return state == ON


## True when the generator feeds the power strip.
func is_live() -> bool:
	return running and outlet > 0


## Whether this thing has power. Outside the night everything has, and so has a thing without a plug.
func powers(thing: String) -> bool:
	return not is_on() or not plugs.has(thing) or (is_live() and bool(plugs[thing]))


## What the things with their plug in draw together.
func watts() -> int:
	var sum: int = 0
	for thing: String in plugs:
		if bool(plugs[thing]):
			sum += watts_of(thing)
	return sum


func capacity() -> int:
	return int(_data.get("capacity_w", 0))


func watts_of(thing: String) -> int:
	return int(_thing(thing).get("watts", 0))


func label(thing: String) -> String:
	return str(_thing(thing).get("label", thing))


## Which sockets of the strip its plugs sit in, counted from the switch.
func sockets(thing: String) -> Array:
	return (_thing(thing).get("sockets", []) as Array).map(func(number: Variant) -> int: return int(number))


func socket_count() -> int:
	return int(_data["sockets"])


func _thing(thing: String) -> Dictionary:
	return (_data["things"] as Dictionary).get(thing, {}) as Dictionary


func outlets() -> int:
	return int(_data.get("outlets", 0))


## Everything that can have a plug, in the order of the power strip.
func things() -> Array:
	return (_data["things"] as Dictionary).keys()


func minutes_for(type: String) -> int:
	return int((_data["minutes"] as Dictionary).get(type, 0))


## The time the phone rings, and the latest it gets that night, in minutes after midnight.
func wakes_at() -> int:
	return GameDate.minutes_of(str(_data["wakes_at"]))


func latest() -> int:
	return GameDate.minutes_of(str(_data["latest"]))


## Whether Micke rings if nobody gets in for a while longer. How long that is, the picture decides.
func is_call_due() -> bool:
	if not is_on() or not worked or _all_in or ringing:
		return false
	return calls < int(_data["calls"]) if rings == 0 else rings < int(_data["rings"])


## The last time he rings, he says that he will not do it again.
func is_last_call() -> bool:
	return calls >= int(_data["calls"])


## The player thought of the plug in time, so that nothing goes out on the street.
static func is_spared(night: Dictionary) -> bool:
	return bool(night["pulled"]) and not bool(night["surged"])


## The "night" part of the state, without what only NetworkSim knows.
func snapshot() -> Dictionary:
	var out: Dictionary = to_save()
	out.erase("wires")
	out["date"] = GameDate.of(day + 1) if is_on() else {}
	out["watts"] = watts() if is_on() else 0
	out["capacity"] = capacity()
	out["call_due"] = is_call_due()
	return out


# ---------------------------------------------------------------------------
# Changing. Only NetworkSim and the night's commands call these, after validation.

## The power goes. Everything in `present` was plugged in.
func begin(today: int, present: Array, led_in: Dictionary) -> void:
	reset()
	state = ON
	day = today
	wires = led_in
	wires.sort()
	for thing: String in present:
		plugs[thing] = true


## The power is back in the morning. Jocke has taken the generator home.
func end() -> void:
	state = DONE
	door = false
	rolled = false
	outlet = 0
	running = false
	tripped = false
	wall = true
	surged = false
	pulled = false
	put_it_back = false
	wires = {}
	_forget_calls()
	for thing: String in plugs:
		plugs[thing] = true


func note_looked() -> void:
	looked = true


func open_door() -> void:
	door = true


func roll() -> void:
	looked = true
	rolled = true


## Put the lead in this outlet, or take it out with 0. Returns how that went, as the next three do.
func lead(to: int) -> String:
	outlet = to
	return _feed()


## Pull the cord.
func start() -> String:
	running = true
	tripped = false
	return _feed()


func stop() -> void:
	running = false


func plug(thing: String, on: bool) -> String:
	plugs[thing] = on
	looked = true
	return _feed()


## The strip's own plug, in the socket on the wall.
func plug_in_wall(on: bool) -> String:
	wall = on
	pulled = not on
	put_it_back = on
	return _feed()


## Nothing breaks. It only stops, until less is plugged in and somebody starts it again.
func _feed() -> String:
	if not is_live():
		return ""
	if watts() > capacity():
		running = false
		tripped = true
		return TRIP
	if not wall:
		return ""
	running = false
	var how: String = SURGE_AGAIN if surged else SURGE
	surged = true
	return how


func note_told() -> void:
	told = true
	tells += 1


## Said when it works and the plug is out in time, and not before.
func note_spared() -> void:
	spared_told = spared_told or (_all_in and is_live() and pulled and not surged)


## Whether everybody gets in now, after every change. `needed` is what has no plug in and should.
func note_who(all_in: bool, needed: Array) -> void:
	if not all_in and (_all_in or (worked and why == "")):
		why = TOO_MUCH if tripped else WALL if wall else STOPPED if not running else LEAD if outlet == 0 else PLUG if not needed.is_empty() else OTHER
		why_thing = str(needed[0]) if why == PLUG else ""
	_all_in = all_in
	worked = worked or all_in
	_settle()


## It works, and he is not on the line. The next time it goes down is another time.
func _settle() -> void:
	if _all_in and not ringing:
		rings = 0
		why = ""
		why_thing = ""


## He has seen it go down, so what he was told is no longer true.
func ring() -> void:
	if rings == 0:
		calls += 1
	rings += 1
	ringing = true
	told = false


## The player takes the call. Returns what it is about: {"why", "thing", "works": whether everybody gets in
## again by now, "told_before", "missed": he has rung about this before, "first", "last"}.
func answer() -> Dictionary:
	var out: Dictionary = {"why": why, "thing": why_thing, "works": _all_in, "told_before": tells > 0, "missed": rings > 1,
			"first": talks == 0, "last": is_last_call()}
	talks += 1
	ringing = false
	rings = int(_data["rings"])  # he knows, and waits
	if _all_in:
		note_told()
	_settle()
	return out


## Nobody took it.
func ring_out() -> void:
	ringing = false
	_settle()


# ---------------------------------------------------------------------------
# Saving

func to_save() -> Dictionary:
	var out: Dictionary = {"state": state, "day": day, "looked": looked, "door": door, "rolled": rolled, "outlet": outlet, "running": running,
			"tripped": tripped, "wall": wall, "surged": surged, "pulled": pulled, "plugs": plugs.duplicate(), "told": told, "wires": wires.duplicate(), "tells": tells, "worked": worked, "why": why,
			"why_thing": why_thing, "ringing": ringing, "rings": rings, "calls": calls, "talks": talks, "spared_told": spared_told}
	# Written only when it is so: a file without it is a plug that nobody has put back.
	if put_it_back:
		out["put_it_back"] = true
	return out


## Take over what to_save() gave. `today` is the day of the save. Returns false, with nothing
## changed, when it cannot be used.
func load_save(data: Dictionary, today: int) -> bool:
	if not STATES.has(str(data.get("state", ""))) or not Firm._is_number(data.get("day", null)) or not Firm._is_number(data.get("outlet", null)) \
			or not data.get("plugs", null) is Dictionary or not data.get("wires", null) is Dictionary:
		return false
	for flag: String in FLAGS:
		if not data.get(flag, null) is bool:
			return false
	for thing: Variant in data["plugs"] as Dictionary:
		if not things().has(str(thing)) or not data["plugs"][thing] is bool:
			return false
	for port: Variant in data["wires"] as Dictionary:
		if not data["wires"][port] is String:
			return false
	var read := NightCall.new()
	read.state = str(data["state"])
	read.day = int(data["day"])
	read.outlet = int(data["outlet"])
	for thing: String in things():
		# A file has them in the order of the alphabet.
		if (data["plugs"] as Dictionary).has(thing):
			read.plugs[thing] = data["plugs"][thing]
	for flag: String in FLAGS:
		read.set(flag, data[flag])
	# A file without it is from before the plug counted. When the generator has run that night it is taken as
	# out, so that nobody is thrown back. Nothing went out on the street, so nobody has fallen either.
	read.wall = not read.is_on() or not (read.running or read.tripped or read.told or data.get("worked", false) == true)
	for flag: String in ["wall", "surged", "pulled", "put_it_back"]:
		if data.has(flag):
			if not data[flag] is bool:
				return false
			read.set(flag, data[flag])
	if not read._makes_sense(today) or float(data["outlet"]) != float(read.outlet) or not read._load_calls(data):
		return false
	for key: String in ["state", "day", "outlet", "plugs", "wall", "surged", "pulled", "put_it_back"]:
		set(key, read.get(key))
	for flag: String in FLAGS:
		set(flag, data[flag])
	wires = (data["wires"] as Dictionary).duplicate()
	_load_calls(data)
	return true


## What came later than the night itself. A save without it is from before Micke rang by himself:
## he has not, and it has worked if he was told so. When the night is over nothing of it is kept.
func _load_calls(data: Dictionary) -> bool:
	_forget_calls()
	tells = int(told and is_on())
	worked = told and is_on()
	for key: String in ["tells", "worked", "why", "why_thing", "ringing", "rings", "calls", "talks", "spared_told"]:
		if not data.has(key):
			continue
		var value: Variant = data[key]
		if get(key) is int:
			if not Firm._is_number(value) or float(value) != floorf(float(value)) or float(value) < 0.0:
				return false
			value = int(value)
		elif typeof(value) != typeof(get(key)):
			return false
		set(key, value)
	if not data.has("spared_told"):
		# From the one build that knew of the plug and not of this: there he had told when everybody had been in.
		spared_told = pulled and worked and not surged
	if not is_on():
		return not worked and not spared_told and not ringing and rings + calls + talks + tells == 0 and why == ""
	return (why == "" or REASONS.has(why)) and (why_thing != "") == (why == PLUG) and (why_thing == "" or plugs.has(why_thing)) \
			and rings <= int(_data["rings"]) and calls <= int(_data["calls"]) and talks <= calls and (rings == 0 or calls > 0) \
			and (not ringing or (rings > 0 and why != "" and not told)) and (worked or (tells == 0 and calls == 0 and why == "" and not spared_told)) and (tells > 0 or not told)


func _makes_sense(today: int) -> bool:
	if outlet < 0 or outlet > outlets():
		return false
	if not is_on():
		return wall and not (surged or pulled or put_it_back or door or rolled or outlet > 0 or running or tripped)
	return day == today and (door or not rolled) and (rolled or not (running or tripped or outlet > 0)) \
			and not (running and tripped) and not (is_live() and (watts() > capacity() or wall)) and (rolled or not surged) and not (pulled and wall) and (wall or not put_it_back)
