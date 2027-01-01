class_name ShopPhone
extends GamePart
## The telephone on the day at Barometerboden: whoever is with us at the other end, and Sixten Lagerlund when nobody else is by the computer. What they are asked is a
## command, and what they say when they are done is in the state's "says", which is told here wherever the player is. The page for his shops is opened from here too.
## It decides nothing.

const WITH := "shop_with"
const HIM := "shop_sixten"
const LAGERLUND := "lagerlund"         ## his voice
const FACE := "sixten"
const BETWEEN := 0.8                   ## seconds from one line to the next
const FACE_TO_FACE: PackedStringArray = ["say", "sort", "coffee", "tall", "test", "wait", "five"]

static var _texts: Dictionary = {}

var page: BaroSheet
var _works: Dictionary = {}
var _queue: Array[Dictionary] = []     ## what has been said and not been heard: {"n", "who", "text", "at"}
var _heard: int = -1                   ## the last one that was put there, or -1 while the day is not on
var _until: float = 0.0
var _voice: String = ""                ## whose turn it is now, "" for nobody
var _talks_to: String = ""             ## who is on the telephone, or ""
var _next: Callable = Callable()       ## what is done when the page of the talk is away


func build() -> void:
	_works = ShopDay.words("works")
	page = BaroSheet.new()
	page.work_requested.connect(_on_work)
	page.name_requested.connect(_on_name)
	_game._places.add_sheet(page)
	_game._places.talks.ended.connect(_on_talk_ended)


## The words of the day as it is played: data/shop_day_play.json.
static func texts() -> Dictionary:
	if _texts.is_empty():
		_texts = JSON.parse_string(FileAccess.get_file_as_string("res://data/shop_day_play.json")) as Dictionary
	return _texts


## "a quarter of an hour", "half an hour", "75 minutes".
static func time_words(minutes: int) -> String:
	return str((texts()["hours"] as Dictionary).get(str(minutes), str(texts()["minutes"]).format({"minutes": minutes})))


static func called(who: String) -> String:
	return str(texts()["called"][who]) if (texts()["called"] as Dictionary).has(who) else str(Staff.info(who)["called"])


func its() -> Dictionary:
	return GuideShop.of(_state)


func is_today() -> bool:
	return GuideShop.is_today(_state)


func room() -> BaroPlay:
	return _game._places.play() as BaroPlay


func _with() -> String:
	return str(its()["with"])


# ---------------------------------------------------------------------------
# What is said

func on_state() -> void:
	var now: Dictionary = its()
	if now.is_empty():
		_heard = -1
		_queue.clear()
		return
	if _heard < 0:
		# A game that has been opened again does not say what was said before. On the morning itself there is nothing to say yet.
		_heard = int(now["said"])
		return
	for line: Dictionary in now["says"] as Array:
		if int(line["n"]) > _heard:
			_queue.append(line)
			_heard = int(line["n"])
	if page.is_open and is_today():
		page.show_shop(now, _firm())


## What this one has said since the last time, for a page that is open: it is not said once more after it.
func take(who: String) -> Array:
	var out: Array = []
	for line: Dictionary in _queue.duplicate():
		if str(line["who"]) == who:
			out.append(str(line["text"]))
			_queue.erase(line)
	return out


func is_quiet() -> bool:
	return _queue.is_empty() and _now() >= _until


func _can_be_heard() -> bool:
	if _queue.is_empty() or _now() < _until or not _hud.visible or _game._day_busy or _game._open_sheet != null or _game._places.talks.is_on() or _game._places.is_changing() or _night.is_on():
		return false
	return room() == null or room().can_be_told(str(_queue[0]["who"]))


func process() -> void:
	if _voice != "" and _now() >= _until:
		if room() != null:
			room().somebody_speaks(_voice, 0.0)
		_voice = ""
	if not _can_be_heard():
		return
	var line: Dictionary = _queue.pop_front()
	var who: String = str(line["who"])
	var text: String = str(line["text"])
	var time: String = GameDate.time_text(int(line["at"]) % NameMemory.DAY)
	var seconds: float = Hud.reading_time(text) * 0.85
	_until = _now() + seconds + BETWEEN
	if who == "":
		_hud.say(str(texts()["plain"]).format({"time": time, "text": text}), seconds)
	else:
		_voice = who
		_hud.speak(str(texts()["spoken"]).format({"who": called(who), "time": time}), text, seconds)
		if room() != null:
			room().somebody_speaks(who, seconds)
	# Jocke on the phone waits until it has been said.
	_game._line_ready_at = maxf(_game._line_ready_at, _until)
	_game._line_ends_at = maxf(_game._line_ends_at, _until)


## A syllable of what stands in the speech box. True when it is one of these who speaks.
func syllable() -> bool:
	if _voice == "":
		return false
	if _voice == ShopWork.YOU:
		return true
	if room() != null and _voice == FACE:
		room().mix.say(LAGERLUND, room().mouth_of(FACE))
	else:
		_sounds.play(PlaceMix.voice_of(LAGERLUND if _voice == FACE else _voice, true), PlaceMix.PHONE_DB)
	return true


# ---------------------------------------------------------------------------
# Who can be called

## For the telephone in the garage and in the office: see SpringCalls.
func entries() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not is_today() or str(its()["end"]) != ShopDay.OURS:
		return out
	if _with() != "":
		out.append({"id": WITH, "name": called(_with()), "about": str(texts()["about"]["ours_table" if str(its()["other"]) == ShopDay.TABLE else "ours_ours"]), "called": called(_with())})
	if bool(its()["begun"]):
		out.append({"id": HIM, "name": called(FACE), "about": str(texts()["about"][FACE]), "called": called(FACE)})
	return out


static func owns(id: String) -> bool:
	return id in [WITH, HIM]


func open_talk(id: String) -> void:
	var who: String = _with() if id == WITH else FACE
	var voice: String = who if id == WITH else LAGERLUND
	var opening: Array = take(who)
	if opening.is_empty():
		opening = [_opening(who)]
	_talks_to = who
	_game._on_phone = true
	_sounds.play("phone_pick_up", -4.0)
	_game._places.talks.begin_lines("call_" + voice, null, called(who), voice, opening, choices_for.bind(who))


func _opening(who: String) -> String:
	var its_words: Dictionary = texts()["opening"][who]
	if who == FACE:
		return str(its_words["phone" if room() == null else "packs" if int(_firm()["clock"]) < ShopDay.minutes("post") else "free"])
	var own: Dictionary = its()["own"]
	return str(its_words["free" if own.is_empty() else "busy"]).format({"time": GameDate.time_text(int(own.get("until", 0)) % NameMemory.DAY)})


func open_face(person: Node3D) -> void:
	var opening: Array = take(FACE)
	_game._places.talks.begin_lines(FACE, person, called(FACE), LAGERLUND, opening if not opening.is_empty() else [_opening(FACE)], choices_for.bind(FACE))


## Everything that this one can be asked now, and what is said to them about one's own work.
func choices_for(who: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not is_today():
		return out
	var by: String = ShopDay.SIXTEN if who == FACE else ShopWork.HELPER
	for one: Dictionary in its()["works"] as Array:
		if not bool(one["ok"]) or not _belongs(one, who, by):
			continue
		var what: String = str(one["what"])
		var how: String = str(one["how"])
		var mine: bool = str(one["by"]) == ShopWork.YOU
		var choice: Dictionary = {"id": "/".join(PackedStringArray([what, how, one["by"]])), "text": _my_words(what, how) if mine else _ask_words(one)}
		if what == "five" or mine and int(one["minutes"]) > 0:
			choice["then"] = func() -> void: _next = do_it.bind(what, how)
		else:
			choice["command"] = ShopWorkCommand.new(what, how, str(one["by"])).to_dict()
			choice["after"] = _said_now.bind(who)
		out.append(choice)
	return out


func _belongs(one: Dictionary, who: String, by: String) -> bool:
	if str(one["by"]) == by:
		return true
	if str(one["by"]) != ShopWork.YOU:
		return false
	if who != FACE:
		return str(one["what"]) == "wait" and str(one["how"]) == "them"
	return FACE_TO_FACE.has(str(one["what"])) and not (str(one["how"]) == "them" and room() == null)


## What they answer. Somebody who has begun with something says when it will be done. What others say meanwhile, and what is only seen, waits until the talk is
## over: on this page it would be theirs.
func _said_now(who: String) -> Array:
	_game._save()
	var out: Array = take(who)
	return out if not out.is_empty() else [_opening(who)]


func _ask_words(one: Dictionary) -> String:
	var info: Dictionary = _works[one["what"]]
	var how: String = str((info.get("hows", {}) as Dictionary).get(str(one["how"]), ""))
	return str(texts()["ask"]).format({"name": info["name"], "how": str(texts()["how"]).format({"how": how.left(1).to_lower() + how.substr(1)}) if how != "" else "",
			"cost": str(texts()["cost"]).format({"cost": time_words(int(one["minutes"]))}) if int(one["minutes"]) > 0 else ""})


func _my_words(what: String, how: String) -> String:
	var its_words: Dictionary = texts()["say"]
	match what:
		"test":
			return str(its_words["test"]).format({"what": texts()["tests"][how]})
		"five":
			return str(its_words["five_done" if (its()["faults"] as Array).is_empty() else "five_left" if int(its()["nth"]) == 1 else "five_last"])
		"say", "wait":
			return str(its_words[how]).format({"who": called(_with()) if _with() != "" else ""})
	return str(its_words[what])


func _on_talk_ended(was: String) -> void:
	if _talks_to == "" and was != FACE:
		return
	if _talks_to != "":
		_talks_to = ""
		_game._on_phone = false
		if _game._places.is_garage():
			_game._places.outing.on_state()
		elif _game._places.play() is OfficePlay:
			(_game._places.play() as OfficePlay).lamp._show_phone()
	_until = maxf(_until, _now() + BETWEEN)
	_game._line_ready_at = maxf(_game._line_ready_at, _until)
	if _next.is_valid():
		var next: Callable = _next
		_next = Callable()
		next.call_deferred()
	_game._save()
	_game._steps._refresh_guide()


# ---------------------------------------------------------------------------
# The player's own work

func do_it(what: String, how: String) -> void:
	if room() != null:
		room().work(what, how)
		return
	var reply: Dictionary = _host.submit(ShopWorkCommand.new(what, how, ShopWork.YOU))
	if not bool(reply["ok"]):
		_hud.say(str(reply["text"]), Hud.reading_time(str(reply["text"])))
	_game._save()
	_game._steps._refresh_guide()


func open_page(tab: String = "") -> void:
	if is_today():
		page.show_shop(its(), _firm(), tab)
		_game._desk._show_sheet(page)


func _on_work(what: String, how: String) -> void:
	if room() != null:
		page.close_sheet()
		room().work(what, how)
		return
	var reply: Dictionary = _host.submit(ShopWorkCommand.new(what, how, ShopWork.YOU))
	page.show_answer(" ".join(PackedStringArray(take(""))) if bool(reply["ok"]) else str(reply["text"]))
	if bool(reply["ok"]):
		_game._save()
		_game._steps._refresh_guide()


func _on_name(owner_id: String, ip: String, minutes: int) -> void:
	var reply: Dictionary = _host.submit(ShopNameCommand.new(owner_id, ip, minutes))
	page.show_answer(str(texts()["page"]["saved"]) if bool(reply["ok"]) else str(reply["text"]))
	if bool(reply["ok"]):
		_game._save()
		_game._steps._refresh_guide()
