extends "res://tests/story_school.gd"
## Somebody who follows the guide from the day the sawmill has paid until nothing more is on its way, with Zeb and the school. `deal` is
## what Zeb is answered. It keeps every time they went home: {"day", "step", "button", "known", "to", "comes", "empty"}. tests/test_days_ahead.gd asks about it.

const DAYS: int = 200

var deal: String = "both"
var only_to_the_end: bool = false  # stops on the first evening the story goes no further
var puts_off: String = ""          # the call that is not taken the first evenings: once nobody answers, and twice he is sent home
var homes: Array[Dictionary] = []

var _put_off: int = 0


func play_days(from: GameHost) -> void:
	route["zeb_deal"] = deal
	h = from
	for part: Variant in [OutWork, MillWork, Errands, Zeb]:
		(part as Object).set("forced", 1)
	Care.forced = 0
	Staff.forced = 0 if who == "alone" else 1
	if str(h.get_state()["place"]["at"]) != "garage":
		does(h, GoCommand.new("garage"))
	_begin({})
	problems.clear()
	var last: int = int(firm(h)["day"]) + DAYS
	for turn: int in 900:
		var step: String = _settle()
		if int(firm(h)["day"]) >= last or _is_at_the_end() or (only_to_the_end and Guide.is_idle(step) and bool(firm(h)["rest"]["over"])):
			break
		if Guide.is_idle(step) or step in ["box_here", "month_page"]:
			if GuideSites.is_away(h.get_state()):
				_go("garage")
			else:
				_go_home()
			continue
		var before: Dictionary = h.to_save()
		_act(step)
		if h.to_save() == before:
			_problem("stuck at " + step)
			break
	for part: Variant in [OutWork, MillWork, Errands, Zeb, Staff, Care]:
		(part as Object).set("forced", -1)


func _is_at_the_end() -> bool:
	return homes.size() >= 5 and homes.slice(-5).all(func(one: Dictionary) -> bool: return bool(one["empty"]) or bool(one["over"]))


func _go_home() -> bool:
	var before: Dictionary = h.get_state()
	var rest: Dictionary = before["firm"]["rest"]
	var reply: Dictionary = does(h, EndDayCommand.new())
	var now: Dictionary = h.get_state()
	var step: String = Guide.step(now)
	# An evening is empty when nothing is asked of the player and nobody has written.
	var written: bool = types(reply).any(func(type: String) -> bool: return DayCard.MAILS.has(type) or type.begins_with("asked_") or type in ["zeb_mail", "zeb_lost"])
	homes.append({"day": int(before["firm"]["day"]), "step": Guide.step(before), "button": int(rest["day"]), "known": bool(rest["known"]), "to": int(now["firm"]["day"]),
			"comes": types(reply), "now": step, "empty": Guide.is_idle(step) and not written, "over": bool(rest.get("over", false)), "why": str(rest.get("why", "")),
			"ending": tells_the_ending(now)})
	reply["days"] = int(now["firm"]["day"]) - int(before["firm"]["day"])
	_begin(reply)
	return true


static func tells_the_ending(state: Dictionary) -> bool:
	var step: String = Guide.step(state)
	if not GuideSites.STEPS.has(step):
		return false
	return ["say", "ask", "task", "where"].any(func(key: String) -> bool: return SiteLines.step(state, {}, step, key).contains("as far as the story goes"))


## The list for a reader: from when, what the button said, and what came.
func listed() -> PackedStringArray:
	var out: PackedStringArray = []
	for one: Dictionary in homes:
		out.append("%s%s: %s, button %s%s -> %s: %s [%s]" % ["EMPTY " if one["empty"] else "", GameDate.of(one["day"])["text"], one["step"], "" if one["known"] else "until something happens, ",
				GameDate.short_text(one["button"]), GameDate.of(one["to"])["text"], ", ".join(PackedStringArray(one["comes"])), one["now"]])
	return out


func _with_zeb(step: String) -> void:
	if step == "zeb_rings" and puts_off != "" and str(h._sim.firm.zeb.call["id"]) == puts_off and _put_off < 3:
		_put_off += 1
		if _put_off == 1:
			does(h, EndDayCommand.new())
			return
		does(h, AnswerZebCommand.new())
		does(h, HangUpZebCommand.new("tomorrow"))
		return
	super(step)
