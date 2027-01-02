extends "res://tests/story_days.gd"
## Somebody who follows the guide with everything open that is open in the game, from any save, until a given day. What they finish each day is
## written down: {"day", "slept", "jobs", "small", "comes", "steps"}. tests/days_print.gd prints it and tests/test_full_days.gd judges it.
##
## A job is something a customer, a colleague or the firm has got when it is done. "small" is what takes a minute: a call that is passed on, an
## answer, a bill. The kinds are those of tests/test_no_sameness.gd.

const MEND := "mend"
const HANDS := "hands"
const PEOPLE := "people"
const MONEY := "money"
const NEW := "new"
const PLAN := "plan"

const KINDS: Dictionary = {
	"care/xray": MEND, "care/log": NEW, "care/copy": HANDS, "care/alone": PLAN, "care/fix": MEND, "care/rest": PLAN, "care/night": NEW, "care/monday": PEOPLE, "care/lamp": HANDS, "care/watched": NEW,
	"zeb/two": PLAN, "zeb/letter": PEOPLE, "zeb/mack": PLAN, "auction/over": NEW, "zeb/boy": PEOPLE, "barbro": HANDS, "paper/ingegerd": HANDS, "paper/care_tomas": PEOPLE, "paper/tomas": PEOPLE, "lines/mill": MEND, "handed_out": PLAN,
}
## A set-piece has its day for itself.
const SET_PIECES: Array = ["auction/over", "care/night"]

## Writes everything on the paper to the sawmill, so that the order list still gets in after the update.
var careful: bool = true
## Writes down everything that is shown and said, in `lines`.
var reads: bool = false
var days: Array[Dictionary] = []
var to_day: int = 0

var _care_player: RefCounted
var _mill_player: RefCounted
var _case: RefCounted
var _had: Dictionary = {}


## What has been finished so far, by name. Small things begin with "~".
static func finished(sim: NetworkSim) -> Dictionary:
	var its: Firm = sim.firm
	var out: Dictionary = {}
	for part: Array in [["clinic", its.clinic.state, ["mended", "apart"]], ["office", its.office.state, ["rented", "online"]], ["mill", its.mill.state, ["mended"]], ["storm", its.mill.storm, ["mended"]], ["school", its.school.stage, ["daytime", "over"]]]:
		if (part[2] as Array).has(part[1]):
			out["%s/%s" % [part[0], part[1]]] = true
	if its.clinic.meter == "mended":
		out["clinic/meter"] = true
	if its.office.sign_text != "":
		out["office/sign"] = true
	if its.office.desk != "":
		out["office/desk"] = true
	for stage: String in its.care.done:
		if stage != Care.PAPERS:  # that is the three papers, and they are counted one by one
			out["care/" + stage] = true
	if str(its.care.night.get("state", "")) in [NightGuest.OVER, NightGuest.DAWN]:
		out["care/night"] = true
	for one: Dictionary in its.errands.papers:
		if str(one["state"]) == Errands.DONE and not str(one["id"]).begins_with("rest_"):
			out["paper/" + str(one["id"])] = true
		if one.get("sent", null) is Dictionary:
			out["handed_out"] = true
	if not its.care.plan.is_empty():
		out["handed_out"] = true
	for one: Dictionary in its.zeb.done:
		out["zeb/" + str(one["id"])] = true
	if its.zeb.stage == Zeb.WORKS:
		out["zeb/hired"] = true
	if str(its.zeb.mum.get("state", "")) == "done":
		out["~zeb/mum"] = true
	if str(its.zeb.boy.get("state", "")) == ZebAway.DONE:
		out["zeb/boy"] = true
	if str(its.zeb.form.get("state", "")) == ZebAway.DONE:
		out["~zeb/form"] = true
	if its.zeb.call.get("state", "") != "" and str(its.zeb.call["state"]) != Zeb.WANTS and not str(its.zeb.call["id"]) in ["league"]:
		out["~sent/" + str(its.zeb.call["id"])] = true
	if its.zeb.call.get("id", "") == "league" and int(its.zeb.call["paper"]) == ZebCall.TAKEN or out.has("zeb/league"):
		out["~drawn/league"] = true
	if its.walk_in.state == WalkIn.DONE:
		out["barbro"] = true
	if its.auction.state in [Auction.GOING, Auction.NO]:
		out["~auction/answered"] = true
	if its.auction.state == Auction.OVER:
		out["auction/over"] = true
	for part: Array in [["clinic", its.clinic.invoices], ["care", its.care.invoices], ["mill", its.mill.invoices]]:
		for sent: Dictionary in part[1]:
			out["~bill/%s/%s" % [part[0], sent["id"]]] = true
	for one: Dictionary in its.care.mails + its.clinic.mails:
		if str(one.get("reply", "")) != "":
			out["~reply/" + str(one["id"])] = true
	return out


func play_to(from: GameHost, last: int) -> void:
	h = from
	to_day = last
	who = "alone"
	route["zeb_deal"] = deal
	_care_player = (load("res://tests/story_care.gd") as GDScript).new()
	_mill_player = (load("res://tests/story_mill.gd") as GDScript).new()
	_case = (load("res://tests/case_care_c3.gd") as GDScript).new()
	if str(h.get_state()["place"]["at"]) != "garage":
		h.submit(GoCommand.new("garage"))
	_begin({})
	problems.clear()
	_had = finished(h._sim)
	days = [{"day": int(firm(h)["day"]), "slept": 0, "jobs": [], "small": [], "comes": [], "steps": []}]
	for turn: int in 1500:
		var step: String = _settle()
		if int(firm(h)["day"]) >= to_day or bool(firm(h)["rest"]["over"]) and Guide.is_idle(step):
			return
		var before: String = JSON.stringify(h.to_save())
		var goes: bool = _is_free(step) and not step in ["alone_parts"] or step in ["box_here", "month_page"]
		if not goes:
			_note_step(step)
			_act(step)
			_new_day({})
			_note()
			goes = JSON.stringify(h.to_save()) == before
			if goes and not step in ["alone_parts", "log_do"]:
				_problem("stuck at " + step)
				return
		if goes:
			if GuideSites.is_away(h.get_state()):
				_go("garage")
			else:
				_sleep()


## The list for a reader, with the sums from the end of August on under it.
func table() -> PackedStringArray:
	var out: PackedStringArray = []
	var count: int = 0
	var jobs: int = 0
	var small: int = 0
	var slept: int = 0
	var thin: int = 0
	for one: Dictionary in days:
		var told: String = ", ".join(PackedStringArray(one["jobs"]))
		out.append("%-26s +%-3d %d jobs %d small | %s%s | came: %s | %s" % [GameDate.of(int(one["day"]))["text"], one["slept"], (one["jobs"] as Array).size(), (one["small"] as Array).size(), told,
				"" if (one["small"] as Array).is_empty() else " (" + ", ".join(PackedStringArray(one["small"])) + ")", " ".join(PackedStringArray(one["comes"])), " ".join(PackedStringArray(one["steps"]))])
		if int(one["day"]) >= Zeb.day_named("2008-08-25") and int(one["day"]) != int(days[0]["day"]) and int(one["day"]) < to_day:
			count += 1
			jobs += (one["jobs"] as Array).size()
			small += (one["small"] as Array).size()
			slept += int(one["slept"])
			thin += int((one["jobs"] as Array).size() + (one["small"] as Array).size() < 2 and not SET_PIECES.any(func(set_piece: String) -> bool: return (one["jobs"] as Array).has(set_piece)))
	if count > 0:
		out.append("SUM from 25 August: %d days at work, %d jobs and %d small ones, %.1f a day in all, %.1f days between, %d days with less than two" % [count, jobs, small, float(jobs + small) / count, float(slept) / count, thin])
	return out


## Nothing is written down unless somebody is going to read it.
func _write(text: String) -> void:
	if reads:
		super(text)


func _show(step_now: String) -> void:
	if reads:
		super(step_now)


func _go(place: String) -> void:
	if str(h.get_state()["place"]["at"]) != place:
		super(place)


func _note_step(step: String) -> void:
	if not (days[-1]["steps"] as Array).has(step):
		(days[-1]["steps"] as Array).append(step)


func _note() -> void:
	var now: Dictionary = finished(h._sim)
	for one: String in now:
		if not _had.has(one):
			(days[-1]["small" if one.begins_with("~") else "jobs"] as Array).append(one.trim_prefix("~"))
			_had[one] = true


func _sleep() -> void:
	var from: int = int(firm(h)["day"])
	var rest: Dictionary = firm(h)["rest"]
	var reply: Dictionary = does(h, EndDayCommand.new())
	var now: int = int(firm(h)["day"])
	for one: String in finished(h._sim):
		_had[one] = true  # what others did meanwhile is nobody's job here
	if now > from:
		_new_day(reply)
		days[-1].merge({"button": int(rest["day"]), "known": bool(rest["known"])})
		reply["days"] = now - from
		_begin(reply)
	elif Guide.is_idle(_step()):
		_problem("going home leads nowhere")
		to_day = 0


func _home_from_bed() -> void:
	_sleep()


## One line for each day at work, also when a job goes on the day after and whoever plays it has gone home by themselves.
func _new_day(reply: Dictionary) -> void:
	var now: int = int(firm(h)["day"])
	var last: int = int(days[-1]["day"])
	if now > last:
		days.append({"day": now, "slept": now - last, "jobs": [], "small": [], "comes": _comes(reply) if reply.has("events") else [], "steps": []})


static func _comes(reply: Dictionary) -> Array:
	return (reply["events"] as Array).map(func(event: Dictionary) -> String:
		return "%s/%s%s" % [event["type"], event["errand"], "" if bool(event.get("done", true)) else "/NOT"] if event.has("errand") else "care/" + str(event["evening"]) if str(event["type"]) == "care" else str(event["type"]))


func _act(step: String) -> void:
	var stage: String = h._sim.firm.care.stage if h._sim.firm.care.is_on() else ""
	if GuideCare.owns(step) and not GuideConsole.owns(step):
		if Care.C2.has(stage) or Care.C3.has(stage):
			_later(step, stage)
		else:
			_care_player.set("h", h)
			(_care_player.get("plan") as Dictionary)["micke"] = "leave"
			_care_player.call("_act", step, h.get_state())
			h = _care_player.get("h")
			_take_over(_care_player)
		return
	if GuideConsole.owns(step):
		_go("garage")
		return
	if step in ["go_mill_broken", "mill_shut", "mill_tell", "mill_broken"] and h._sim.firm.mill.sent_on >= 0:
		_orders_again()
		return
	if MillGuide.owns(step):
		_mill_player.set("h", h)
		_mill_player.call("_act", step)
		h = _mill_player.get("h")
		_take_over(_mill_player)
		return
	super(step)


## What Zeb asks about is answered, and the evening goes on: when there is a drawing to build, something else can come before he calls again.
func _with_zeb(step: String) -> void:
	if step != "zeb_his_drawing" or str(h._sim.firm.zeb.call["id"]) != "league":
		super(step)
		return
	var by_phone: RefCounted = (load("res://tests/case_zeb.gd") as GDScript).new()
	by_phone.call("look_around", h)
	for one: Array in ((by_phone.get("WAYS") as Dictionary)["league"] as Array)[0]:
		if str(one[0]) != "take":
			by_phone.call("tell", h, one)
	for line: String in by_phone.get("failures") as PackedStringArray:
		_problem("Zeb: " + line)
	does(h, HangUpZebCommand.new("take"))


## The order list that stopped at the sawmill when Rolf's computer got a firewall.
func _orders_again() -> void:
	if str(h.get_state()["place"]["at"]) != "mill":
		_go("mill")
	var open: Array = (h._sim.dev("m_pc").guard.get("open", []) as Array).duplicate()
	if Guide.step(h.get_state()) != "mill_tell":
		does(h, SetGuardCommand.new("m_pc", true, open + [{"proto": "tcp", "port": 5150, "from": "near"}]))
	if Guide.step(h.get_state()) == "mill_tell":
		does(h, ShowWorkCommand.new("mill"))
	if MillWork.off(h._sim).is_empty():
		(days[-1]["jobs"] as Array).append("lines/mill")
	_go("garage")


func _take_over(from: RefCounted) -> void:
	for line: String in from.get("failures") as PackedStringArray:
		_problem(line)
	# The evening before the X-ray computer gets its own room is for choosing what to bring. The guide says so, and it is no fault.
	if from.get("problems") != null:
		from.set("problems", PackedStringArray(Array(from.get("problems") as PackedStringArray).filter(func(line: String) -> bool: return not line.contains("alone_parts: an evening with nothing in it") and not line.contains(" pieces at "))))  # nor how long the planks are on Rolf's screen
	(from.get("failures") as PackedStringArray).clear()
	from.set("failures", PackedStringArray())
	if from.get("problems") != null:
		for line: String in from.get("problems") as PackedStringArray:
			_problem(line)
		from.set("problems", PackedStringArray())


func _later(step: String, stage: String) -> void:
	match stage:
		"fix":
			if step == "care_go":
				_go("clinic")
				return
			_go("clinic")
			_case.call("finish_fix", h)
			if not h._sim.firm.care.is_done("fix"):
				# Where the treatment room is on a network of its own "near" is not enough.
				(_case.get("failures") as PackedStringArray).clear()
				_case.set("failures", PackedStringArray())
				does(h, SetGuardCommand.new("k_rec", true, [{"proto": "tcp", "port": 8400, "from": "any"}]))
				does(h, SetGuardCommand.new("k_treat", true, [{"proto": "tcp", "port": 445, "from": "any"}]))
				if not h._sim.firm.care.is_done("fix"):
					_problem("the update at the clinic: %s" % str(OutWork.works(h._sim)))
			_note()
			_go("garage")
		"rest":
			_hand_out(step)
		"night":
			_the_night(step)
		"monday":
			if step == "monday_bill":
				does(h, InvoiceCareCommand.new("night"))
				return
			if str(h.get_state()["place"]["at"]) != "clinic":
				_go("clinic")
			_case.call("say", h, "eva", "monday/mail")
			_note()
			_go("garage")
		"lamp":
			_case.call("finish_lamp", h)
			_note()
			_go("garage")
		"watched":
			if step == "lamp_red":
				_go("office")
			elif GuideCareC3.is_seen(h.get_state()):
				does(h, CallClinicCommand.new(""))
				does(h, CallClinicCommand.new("plug"))
			else:
				for line: String in CareTalk.lines(h._sim, "birgitta"):
					if line.begins_with("lamp") or line.begins_with("watched"):
						does(h, CareSayCommand.new("birgitta", line))
						break
	_take_over(_case)


## One goes to the sawmill, and the school's get it by themselves in the middle of a school day.
func _hand_out(_step_now: String) -> void:
	if str(h.get_state()["place"]["at"]) != "office":
		_go("office")
		return
	does(h, NoteSeenCommand.new(GuideCareC2.list_key(int(firm(h)["day"]))))
	var at_night: Array = []
	for one: Dictionary in h._sim.firm.errands.open_papers():
		var id: String = str(one["id"])
		if id.begins_with("rest_") and not one.get("sent", null) is Dictionary and not bool(h.submit(SendErrandCommand.new(id, CareErrand.REST_LINES[id] if careful else ["update_rest", "restart_rest"]))["ok"]):
			at_night.append(str(Care.c2("papers")[id]["place"]))
	if not at_night.is_empty() and h._sim.firm.care.plan.is_empty():
		var day: int = int(firm(h)["day"]) + 1
		while not UpdatePlan._is_school_on(h._sim, day, "12:00"):  # the computer room is off in the night
			day += 1
		does(h, PlanUpdatesCommand.new(at_night, day, "12:00"))
	_note()
	_go("garage")


func _the_night(step: String) -> void:
	if step == "night_phone":
		_case.call("drive_there", h)
		_case.call("hold", h)
		_clean_up()
		if str(_at_clinic_night()["state"]) == NightGuest.OVER:
			_note()
			does(h, NightDriveCommand.new("churchyard"))
			does(h, PutCandleCommand.new("low"))
		return
	if str(h.get_state()["place"]["at"]) != "garage":
		var gone: Dictionary = h.submit(GoCommand.new("garage"))
		if bool(gone["ok"]):
			return
	_sleep()


func _at_clinic_night() -> Dictionary:
	return firm(h)["care"]["night"]


## What the guide says once it is held: install them again, connect them, update them, and put the newest good copy back.
func _clean_up() -> void:
	for id: String in ["k_rec", "k_treat"]:
		if h._sim.dev(id).ill:
			does(h, WipePcCommand.new(id))
	for id: String in ["k_rec", "k_treat"]:
		if (_at_clinic_night()["off"] as Array).has(id):
			does(h, PcPowerCommand.new(id, true))
	for id: String in ["k_rec", "k_treat"]:
		if bool(h.submit(InstallUpdateCommand.new(id))["ok"]) or h._sim.dev(id).restart:
			h.submit(RestartPcCommand.new(id))
	h.submit(SetGuardCommand.new("k_rec", true, [{"proto": "tcp", "port": 8400, "from": "any"}]))
	h.submit(SetGuardCommand.new("k_treat", true, [{"proto": "tcp", "port": 445, "from": "any"}]))  # the copy goes there
	var best: Dictionary = {}
	for one: Dictionary in _at_clinic_night()["nights"]:
		if bool(one["good"]) and (best.is_empty() or int(one["night"]) > int(best["night"])):
			best = one
	if not best.is_empty() and str(_at_clinic_night()["records"]) != NightGuest.BACK:
		does(h, PutBackCommand.new("k_rec", int(best["copy_id"]), int(best["night"])))
	if str(_at_clinic_night()["state"]) != NightGuest.OVER:
		_problem("the night is not over: %s, %s" % [_at_clinic_night()["state"], _at_clinic_night()["records"]])
