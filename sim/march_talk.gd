class_name MarchTalk
extends RefCounted
## What is said in March: Zeb on the phone, or whoever went instead of him, the three who call on the second Monday, the form, and what stands beside the paper on
## the wall. The words are in data/march_words.json. See March.

const ZEB := "march_zeb"
const OURS := "march_ours"
const ME := "me"
const SOMEBODY := "somebody"
const HELLO := "hello"
const SEND := "send"


## Who it is on the phone about the paper, as the telephone knows them.
static func asker(firm: Firm) -> String:
	return ZEB if str(March.of(firm)["finder"]) == Zeb.WHO else OURS


static func owns(who: String) -> bool:
	return who in [ZEB, OURS] or Standard.is_place(who)


static func _said(firm: Firm) -> Array:
	return March.of(firm)["zeb"]["said"]


## Those who have not been answered yet on the second Monday, one after the other.
static func _callers(firm: Firm) -> Array:
	var its: Dictionary = March.of(firm)
	return (its["sites"] as Array).filter(func(site: String) -> bool: return (its["off_since"] as Dictionary).has(site) and not (its["heard"] as Array).has(site))


## Whoever is calling us now, or "".
static func rings(firm: Firm) -> String:
	if not March.is_on(firm):
		return ""
	if March.is_asked(firm):
		return asker(firm) if not _said(firm).has(HELLO) else ""
	var callers: Array = _callers(firm)
	return str(callers[0]) if not callers.is_empty() and March.stage(firm) in [March.BETWEEN, March.CHANGE] and (March.of(firm)["jobs"] as Array).is_empty() else ""


## For SpringJob.calls(): {who: [lines]}.
static func calls(firm: Firm) -> Dictionary:
	if not March.is_on(firm):
		return {}
	if March.is_asked(firm):
		var said: Array = _said(firm)
		if not said.has(HELLO):
			return {asker(firm): [""]}
		return {asker(firm): [ME, SOMEBODY] if not said.has(ME) and not said.has(SOMEBODY) else [March.HIS, March.KEEP] + ([March.OWN] if not said.has(March.OWN) else [])}
	if March.can_send(firm) and asker(firm) == OURS:
		return {OURS: [SEND]}      # Zeb is in the room, and is told there
	return {rings(firm): [""]} if rings(firm) != "" else {}


static func _voice(firm: Firm) -> Dictionary:
	return March.words("zeb" if asker(firm) == ZEB else "ours")


## What the player says to it.
static func say(sim: NetworkSim, line: String) -> String:
	var texts: Dictionary = March.words("say")
	if line == SEND and MarchPaper.has_been(sim, MarchPaper.third(sim)):
		line = "send_been"
	return str(texts["his_why" if line == March.HIS and str(March.of(sim.firm)["zeb"]["kind"]) == MarchPaper.WHY else line]).format({"place": Sites.called(sim, MarchPaper.third(sim))})


static func call_them(sim: NetworkSim, who: String, line: String) -> Dictionary:
	var firm: Firm = sim.firm
	if Standard.is_place(who):
		(March.of(firm)["heard"] as Array).append(who)
		var part: String = "calls" if March.stage(firm) == March.CHANGE and int(March.of(firm)["nights"]) == 0 else "again"
		return {"text": str(March.words("homes")[who][part]).format({"watch": SchoolWork.kr(int(March.value("watch")))}), "topic": part}
	var texts: Dictionary = _voice(firm)
	var its: Dictionary = March.of(firm)["zeb"]
	match line:
		SEND:
			return March.send(sim, "").merged({"topic": line})
		"":
			_said(firm).append(HELLO)
			return {"text": " ".join(PackedStringArray([_doubt(sim), str(texts["who_wrote_been" if who == OURS and MarchPaper.has_been(sim, str(its["place"])) else "who_wrote"])])), "topic": HELLO}
		ME, SOMEBODY:
			_said(firm).append(line)
			return {"text": " ".join(PackedStringArray([str(texts[line]), suggests(firm)])), "topic": line}
		March.OWN:
			_said(firm).append(line)
			return {"text": str(texts["waits"]).format({"n": Standard.LINES.find(str(its["line"])) + 1}), "topic": line}
	return March.judge(sim, str(its["line"]), line).merged({"topic": line})


## What he has read, and what he sees. All of it is so in that home.
static func _doubt(sim: NetworkSim) -> String:
	var asked: Dictionary = MarchPaper.question(sim, str(March.of(sim.firm)["zeb"]["place"]), sim.firm.standard.papers[-1])
	return str(_voice(sim.firm)["asks"][asked["says"]]).format(asked["values"])


static func suggests(firm: Firm) -> String:
	var its: Dictionary = March.of(firm)["zeb"]
	var texts: Dictionary = _voice(firm)["suggests"]
	return str(texts[MarchPaper.WHY if str(its["kind"]) == MarchPaper.WHY else MarchPaper.SUGGESTS[its["line"]]]).format({"n": Standard.LINES.find(str(its["line"])) + 1, "reason": reason(str(its["line"]))})


## Why a line is there, for whoever asks: the number of the visitors' network, or that they are kept apart from the rest.
static func reason(line: String) -> String:
	return str(March.words("reason_apart" if line == "apart" else "reason"))


## What he says when it is done.
static func after(firm: Firm) -> String:
	var its: Dictionary = March.of(firm)["zeb"]
	var texts: Dictionary = _voice(firm)["after"]
	var key: String = "%s_%s" % [its["answer"], "right" if bool(its["right"]) else "wrong"]
	return " ".join(PackedStringArray([str(texts[key]), str(texts["well" if bool(its["well"]) else "looked_up"])])).format({"n": Standard.LINES.find(str(its["line"])) + 1})


## Beside the paper on the wall, the last one first: [{"version", "date", "by", "line", "text"}].
static func changes(firm: Firm) -> Array:
	var out: Array = []
	for one: Dictionary in March.of(firm)["notes"]:
		var by: String = "" if str(one["by"]) == March.PLAYER else "zeb" if str(one["by"]) == Zeb.WHO else str(Staff.info(str(one["by"]))["called"])
		out.push_front({"version": one["version"], "date": GameDate.short_text(int(one["day"])), "by": by, "line": Standard.LINES.find(str(one["line"])) + 1, "text": one["why"]})
	return out


## What stands on the form when the first week is signed, in his hand.
static func friday(sim: NetworkSim) -> Array:
	var firm: Firm = sim.firm
	var its: Dictionary = March.of(firm)
	if not March.has_zeb(firm) or str(its["stage"]) != March.CHANGE and not March.is_last_day(firm):
		return []
	var texts: Dictionary = March.words("friday")
	var out: Array = []
	if str(its["zeb"]["place"]) != "":
		out.append(str(texts["went"]).format({"place": Sites.called(sim, str(its["zeb"]["place"]))}))
		if str(its["zeb"]["answer"]) == March.HIS:
			out.append(str(texts["line"]))
		elif str(its["zeb"]["answer"]) == March.NOBODY:
			out.append(str(texts["nobody"]))
	return out + (texts["rest"] as Array)


## The same for the two weeks after it, on the last Friday: [the second week, the third].
static func last_weeks(firm: Firm) -> Array:
	if not March.is_last_day(firm):
		return []
	var texts: Dictionary = March.words("friday")
	var at_shop: bool = firm.spring.first == "shop" and int(March.of(firm)["change_day"]) < 0
	return [texts["second_shop" if at_shop else "second"], texts["third"]]
