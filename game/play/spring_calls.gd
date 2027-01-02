class_name SpringCalls
extends GamePart
## The telephone in January, on the bench at home and on the desk in the office: the two who wrote letters are called on it, and call back for their answer. When there
## is more than one to call, the names stand in its display. Whoever rings goes first, and then this. It decides nothing.

const PHONE := "phone"
## Whose voice it is, for PlaceMix. The others have their own names there.
const VOICES: Dictionary[String, String] = {"homes": "manager", "shop": "lagerlund", "march_zeb": "zeb", "sippbacken": "manager", "krakvilan": "birgitta", "lindvreten": ""}
const ZEBS := "zeb_own"               ## what else there is to talk to Zeb about, or whoever ZebPlay calls

var list: PhoneListSheet
var _words: Dictionary = {}
var _who: String = ""                 ## who we are talking to, or ""


func build() -> void:
	_words = GarageGame._read_data("res://data/place_prompts.json")["spring"]
	list = PhoneListSheet.new()
	list.called.connect(_on_list)
	_game._places.add_sheet(list)
	_game._places.talks.ended.connect(_on_talk_ended)


func its() -> Dictionary:
	return GuideSpring.of(_state)


func calls() -> Dictionary:
	return (its().get("calls", {}) as Dictionary).merged(_bill().get("calls", {}) as Dictionary)


## The two bills nobody has paid have a man and his wife on this telephone too.
func _bill() -> Dictionary:
	return GuideBill.of(_state)


func _is_about_bill(who: String) -> bool:
	return (_bill().get("calls", {}) as Dictionary).has(who)


func _command(who: String, line: String) -> NetCommand:
	return BillCallCommand.new(who, line) if _is_about_bill(who) else SpringCallCommand.new(who, line)


## One of the two calls us. Until it is picked up nobody else is called.
func rings() -> bool:
	return caller() != ""


func caller() -> String:
	if str((its().get("march", {}) as Dictionary).get("rings", "")) != "":
		return str(its()["march"]["rings"])
	match str(its().get("stage", "")):
		SpringJob.ANSWER:
			return SpringJob.HOMES
		SpringJob.SHOP:
			if (calls().get("shop", []) as Array) == [""]:
				return "shop"
		SpringJob.OVER:
			if (calls().get(Bill.WIFE, []) as Array) == [""]:
				return Bill.WIFE      # as the card says it
			var later: String = OtherOne.caller(its().get("other", {}))
			if later == "":
				later = ThirdMonth.caller(its().get("third", {}))
			if later != "":
				return later
	return Bill.WIFE if (calls().get(Bill.WIFE, []) as Array) == [""] else ""


func _at_a_desk() -> bool:
	if _game._places.is_garage():
		return true
	var office := _game._places.play() as OfficePlay
	return office != null and str(office.office()["desk"]) != ""


## There is something to pick up the telephone for.
func is_wanted() -> bool:
	return not (calls().is_empty() and _game._places.shop.entries().is_empty()) and _at_a_desk() and _who == ""


## Somebody else is on the line, or lets it ring, and is not kept waiting for a letter.
func _is_taken() -> bool:
	return _game._zeb._rings() or (_game._places.outing._is_wanted() and not rings()) or CareLines.is_morning_call(_state)


func _has_it(target: Interactable) -> bool:
	return target.kind == PHONE and is_wanted() and not _is_taken() and not _night.is_on()


## What they are called on the phone. In March it can be whoever is employed.
func _name(who: String) -> String:
	return str(Staff.info(str(its()["march"]["finder"]))["called"]) if who == MarchTalk.OURS else str(_words["called"][who])


## Those who can be called now, as they stand in the display.
func _entries() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for who: String in calls():
		out.append({"id": who, "name": _name(who) if who == MarchTalk.OURS else str(_words["list"][who][0]), "about": str(_words["list"][who][1])})
	out.append_array(_game._places.shop.entries())
	if _game._zeb._is_wanted():
		var key: String = "frid" if _game._zeb._frid_waits() else ZEBS
		out.append({"id": ZEBS, "name": str(_words["list"][key][0]), "about": str(_words["list"][key][1])})
	return out


# ---------------------------------------------------------------------------
# What can be clicked

func prompt_for(target: Interactable, free_hands: String) -> Array:
	if not _has_it(target):
		return []
	if rings():
		return [_game._places.outing.prompt("phone_back" if _game._places.outing.has_rung_off() else "phone"), free_hands == "", free_hands]
	var there: Array[Dictionary] = _entries()
	return [str(_words["call_one"]).format({"who": str(there[0]["called"]) if there[0].has("called") else _name(str(there[0]["id"]))}) if there.size() == 1 else str(_words["call"]), free_hands == "", free_hands]


func use(target: Interactable) -> bool:
	if not _has_it(target):
		return false
	if rings():
		_game._places.outing._ring(false)
		_call(caller())
		return true
	var there: Array[Dictionary] = _entries()
	if there.size() == 1:
		_on_list(str(there[0]["id"]))
	else:
		_sounds.play("bed_take_phone", -8.0)
		list.show_list(there)
	return true


## As in PlacePlay._mark(): {} when it is not about this.
func mark(target: Dictionary) -> Dictionary:
	if str(target.get("kind", "")) != "thing" or str(target.get("thing", "")) != PHONE or not is_wanted() or _is_taken():
		return {}
	var phone: Node3D = _game._places.outing._phone()
	if phone == null:
		return {}
	var outing: Outing = _game._places.outing
	return {"text": outing.mark("phone_back" if outing.has_rung_off() else "phone") if rings() else str(_words["mark_call"]), "at": phone.global_position + Vector3(0, 0.06, 0),
			"around": _game._steps._around(phone), "kind": PHONE, "targets": [""]}


func _on_list(id: String) -> void:
	_game._desk._close_sheet()
	if ShopPhone.owns(id):
		_game._places.shop.open_talk(id)
		return
	if id != ZEBS:
		_call(id)
		return
	var spot := Interactable.new()      # as when the telephone is clicked, and he is the only one to call
	spot.kind = PHONE
	_game._zeb.use(spot)
	spot.free()


# ---------------------------------------------------------------------------
# The call

## Somebody who has been called this evening already is not said hello to twice.
func _call(who: String) -> void:
	var opening: Array = []
	if (calls()[who] as Array).has(""):
		var reply: Dictionary = _host.submit(_command(who, ""))
		if not bool(reply["ok"]):
			_hud.say(str(reply["text"]), 5.0)
			return
		opening = BillPlay._texts(reply) if reply.has("says") else [str(reply["text"])]
	elif (_words["again"] as Dictionary).has(who):
		opening = [str(_words["again"][who if str(its()["stage"]) != SpringJob.SHOP else "shop_evening"])]
	else:
		opening = [str(_words["hello"]["march_send" if calls()[who] == [MarchTalk.SEND] else who])]
	_who = who
	_game._on_phone = true
	_sounds.play("phone_pick_up", -4.0)
	if who == Customers.TOMAS:
		_sounds.play("drill", -19.0)     # he puts it down to answer
	var voice: String = VOICES.get(who, who) if who != MarchTalk.OURS else str(its()["march"]["finder"])
	_game._places.talks.begin_lines("call_" + voice, null, _name(who), voice, opening, func() -> Array[Dictionary]: return _choices(who), true,
			str(TalkSheet.Loose.page_words("talk")["put_away"]) if voice == "" else "")     # he only writes
	_game._save()


## From the paper on the hook, where his number is.
func call_up(who: String) -> void:
	if _who == "" and calls().has(who) and not _game._places.talks.is_on():
		_call(who)


## Something was said to him on the telephone that was not chosen there, and this is all he had to say about it.
func say_no_more(who: String, lines: Array) -> void:
	_who = who
	_game._on_phone = true
	_sounds.play("phone_pick_up", -4.0)
	_game._places.talks.begin_lines("call_" + who, null, str(_words["called"][who]), who, lines, func() -> Array[Dictionary]: return [] as Array[Dictionary])


func _choices(who: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for line: String in calls().get(who, []) as Array:
		if line != "":
			var says: Dictionary = _bill() if _is_about_bill(who) else its()
			out.append({"id": line, "text": str(says["say"][who][line]), "command": _command(who, line).to_dict()})
			if _is_about_bill(who):
				out[-1]["after"] = func() -> Array: return BillPlay._texts(_game._places.talks.answer)
	return out


func _on_talk_ended(_was: String) -> void:
	if _who == "":
		return
	# The race can take a Saturday that was agreed for something else. Jocke hears that.
	var jocke: String = str(_game._places.talks.answer.get("jocke", "")) if _who == Customers.MICKE else ""
	_who = ""
	_game._on_phone = false      # ErrandPlay lets it be heard that it is put down
	_game._line_ready_at = maxf(_game._line_ready_at, _now() + 0.8)
	_game._save()
	if _game._places.is_garage():
		_game._places.outing.on_state()
	elif _game._places.play() is OfficePlay:
		(_game._places.play() as OfficePlay).lamp._show_phone()
	_game._steps._refresh_guide()
	_game._talk._say_first(jocke)
