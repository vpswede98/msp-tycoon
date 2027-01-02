class_name MarchRoll
extends RefCounted
## How a changed number goes out: by hand to one home at a time, by the paper to all of them at once, or by the paper to one of them first. What is typed is what
## goes in to the routers. Nobody corrects it: whether it beeps in a home afterwards follows from what stands in its router. See March.

const HAND := "hand"
const ALL := "all"
const ONE_FIRST := "one_first"
const REST := "rest"      ## the first one has said how it went, and the others get the same
const WAIT := "wait"      ## until somebody is there, or until the first one has tried
const WAYS: PackedStringArray = ["hand", "all", "one_first", "rest", "wait"]
const OURS := "ours"


## Who can drive to one of them now. Whoever is on their way to one is not here.
static func can_go(firm: Firm) -> Array:
	var out: Array = March.can_sign(firm) + ([Zeb.WHO] if March.has_zeb(firm) else [])
	return out.filter(func(who: String) -> bool: return not (March.of(firm)["jobs"] as Array).any(func(job: Dictionary) -> bool: return str(job["who"]) == who))


static func minutes_for(who: String) -> int:
	return int(March.value("minutes")[who if who in [March.PLAYER, Zeb.WHO] else OURS])


static func is_open(firm: Firm) -> bool:
	return March.is_on(firm) and int(March.of(firm)["change_day"]) >= 0 and March.stage(firm) != March.OVER


static func check(sim: NetworkSim, way: String, sites: Array, numbers: Array, who: String) -> Dictionary:
	var firm: Firm = sim.firm
	if not Sites.is_ours(sim, sim.place):
		return March.refuse(sim, "AT_OUR_DESK")
	if not is_open(firm) or MarchPaper.is_busy(firm):
		return March.refuse(sim, "MARCH_NOT_NOW")
	if not WAYS.has(way):
		return March.refuse(sim, "MARCH_NOT_NOW", {}, "way")
	var its: Dictionary = March.of(firm)
	var jobs: Array = its["jobs"]
	if way == WAIT:
		return NetCommand.accept() if not jobs.is_empty() else March.refuse(sim, "MARCH_NOT_NOW", {}, "way")
	if firm.clock >= March.minutes("latest"):
		return March.refuse(sim, "MARCH_LATE")
	if way == REST:
		return NetCommand.accept() if str(its["way"]) == ONE_FIRST and jobs.is_empty() else March.refuse(sim, "MARCH_NOT_NOW", {}, "way")
	if not _are_sites(its, sites) or way == ALL and sites.size() != (its["sites"] as Array).size() or way != ALL and sites.size() != 1:
		return March.refuse(sim, "MARCH_PLACES", {}, "sites")
	if not are_numbers(numbers):
		return March.refuse(sim, "MARCH_NUMBER", {}, "numbers")
	if way != HAND:
		return NetCommand.accept() if jobs.is_empty() else March.refuse(sim, "MARCH_ON_THE_WAY")
	if jobs.any(func(job: Dictionary) -> bool: return str(job["site"]) == str(sites[0])):
		return March.refuse(sim, "MARCH_ON_THE_WAY")
	return NetCommand.accept() if can_go(firm).has(who) else March.refuse(sim, "MARCH_WHO", {}, "who")


static func _are_sites(its: Dictionary, sites: Array) -> bool:
	return not sites.is_empty() and sites.all(func(site: Variant) -> bool: return site is String and (its["sites"] as Array).has(site) and sites.count(site) == 1)


static func are_numbers(numbers: Array) -> bool:
	return numbers.size() in [1, 2] and numbers.all(func(number: Variant) -> bool: return number is String and Ip.parse(str(number)) > 0 and numbers.count(number) == 1)


## The reply has "says": [{"site", "text"}], what each home says of it.
static func roll(sim: NetworkSim, way: String, sites: Array, numbers: Array, who: String) -> Dictionary:
	var firm: Firm = sim.firm
	var its: Dictionary = March.of(firm)
	var out: Array = []
	var took: Dictionary = March.value("minutes")
	for number: String in numbers if way in [HAND, ALL, ONE_FIRST] else []:
		if not (its["put"] as Array).has(number):
			(its["put"] as Array).append(number)
	match way:
		WAIT:
			var next: int = (its["jobs"] as Array).map(func(job: Dictionary) -> int: return int(job["at"])).min()
			_time_goes(sim, maxi(0, next - firm.clock), out)
		HAND:
			if who == March.PLAYER:
				_time_goes(sim, minutes_for(who), out)
				_put(sim, sites, numbers, out)
			else:
				(its["jobs"] as Array).append({"site": sites[0], "who": who, "at": firm.clock + minutes_for(who), "numbers": numbers.duplicate()})
			if str(its["way"]) in ["", HAND]:
				its["way"] = HAND
		REST:
			_time_goes(sim, int(took["rest"]), out)
			var others: Array = (its["sites"] as Array).filter(func(site: String) -> bool: return site != str(its["first"]))
			_put(sim, others, March.on_paper(firm), out)
			its["way"] = ALL
		_:
			_on_the_paper(firm, numbers)
			_time_goes(sim, int(took["office"]), out)
			its["way"] = way
			if way == ALL:
				_put(sim, sites, numbers, out)
			else:
				its["first"] = sites[0]
				_put(sim, sites, numbers, [])
				(its["jobs"] as Array).append({"site": sites[0], "who": "", "at": firm.clock + int(took["answer"]), "numbers": []})
	return {"says": out}


## The paper has these numbers from now on, and a new number of its own.
static func _on_the_paper(firm: Firm, numbers: Array) -> void:
	if March.on_paper(firm) == numbers:
		return
	March.of(firm)["numbers"] = numbers.duplicate()
	March.note(firm, MarchPaper.write_again(firm), March.PLAYER, MarchPaper.ALARM, "")


## The routers in these homes have the numbers now. Each home says how it is there, when it isn't as it was.
static func _put(sim: NetworkSim, sites: Array, numbers: Array, out: Array) -> void:
	var its: Dictionary = March.of(sim.firm)
	for site: String in sites:
		var was_off: bool = (its["off_since"] as Dictionary).has(site)
		MarchPaper.let_in(sim, site, numbers)
		March.look(sim)
		_say(sim.firm, site, was_off, out)


static func _say(firm: Firm, site: String, was_off: bool, out: Array) -> void:
	var its: Dictionary = March.of(firm)
	var is_off: bool = (its["off_since"] as Dictionary).has(site)
	if not is_off and not was_off:
		return
	var texts: Dictionary = March.words("homes")[site]
	var text: String = str(texts[("still" if was_off else "own") if is_off else "quiet"])
	if not is_off and March.is_all_quiet(firm) and str(its["stage"]) == March.CHANGE:
		text = str(texts["last"])
	out.append({"site": site, "text": text.format({"count": its["beeps"], "watch": SchoolWork.kr(int(March.value("watch")))})})


## The clock goes on, and those who get there meanwhile do what they went for.
static func _time_goes(sim: NetworkSim, minutes: int, out: Array) -> void:
	var its: Dictionary = March.of(sim.firm)
	var until: int = sim.firm.clock + minutes
	var jobs: Array = its["jobs"]
	jobs.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["at"]) < int(b["at"]))
	while not jobs.is_empty() and int(jobs[0]["at"]) <= until:
		var job: Dictionary = jobs.pop_front()
		sim.firm.clock = maxi(sim.firm.clock, int(job["at"]))
		if str(job["who"]) == "":
			_say(sim.firm, str(job["site"]), true, out)  # it has tried, and says how it went
		else:
			_put(sim, [job["site"]], job["numbers"], out)
	sim.firm.clock = maxi(sim.firm.clock, until)


## The evening is over, and whoever was on their way has got there.
static func finish_jobs(sim: NetworkSim) -> void:
	var its: Dictionary = March.of(sim.firm)
	var clock: int = sim.firm.clock
	while not (its["jobs"] as Array).is_empty():
		_time_goes(sim, maxi(0, int((its["jobs"] as Array)[0]["at"]) - sim.firm.clock), [])
	sim.firm.clock = clock


static func is_a_job(raw: Variant, its: Dictionary) -> bool:
	return Care._same_shape(raw, {"site": "", "who": "", "at": 0, "numbers": []}) and (its["sites"] as Array).has(raw["site"]) \
			and (str(raw["who"]) in ["", Zeb.WHO] or Staff.PEOPLE.has(str(raw["who"]))) and (raw["numbers"] as Array).all(func(number: Variant) -> bool: return number is String and Ip.parse(str(number)) >= 0)


# ---------------------------------------------------------------------------

## "homes": [{"id", "name", "off", "lets_in": the numbers in its router, "log": what the router has written, "why": the way it went, "on_the_way", "asked"}], and "ways":
## {way: what it takes, as text}. Whether it beeps in the first one that was tried isn't known before it has said so.
static func snapshot(sim: NetworkSim) -> Dictionary:
	var firm: Firm = sim.firm
	var its: Dictionary = March.of(firm)
	var out: Dictionary = {"open": is_open(firm), "homes": [], "ways": {}, "can_go": {}, "late": firm.clock >= March.minutes("latest"), "clock_text": GameDate.time_text(firm.clock)}
	if not bool(out["open"]):
		return out
	for site: String in its["sites"]:
		var on_the_way: Array = (its["jobs"] as Array).filter(func(job: Dictionary) -> bool: return str(job["site"]) == site)
		var trying: bool = not on_the_way.is_empty() and str(on_the_way[0]["who"]) == ""
		var off: bool = (its["off_since"] as Dictionary).has(site)
		var home: Dictionary = {"id": site, "name": Sites.called(sim, site), "off": off and not trying, "trying": trying, "lets_in": MarchPaper.lets_in(sim, site), "log": "", "why": {},
				"on_the_way": str(on_the_way[0]["who"]) if not on_the_way.is_empty() else "", "until": GameDate.time_text(int(on_the_way[0]["at"])) if not on_the_way.is_empty() else ""}
		if home["off"]:
			home["log"] = str(March.words("log")).format({"at": GameDate.time_text(int(its["off_since"][site])), "from": March.here_now(firm), "port": MarchPaper.port()})
			home["why"] = MarchPaper.way_in(sim, site).duplicate(true)
		(out["homes"] as Array).append(home)
	for who: String in can_go(firm):
		out["can_go"][who] = minutes_for(who)
	return out
