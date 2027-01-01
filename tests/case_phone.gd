extends "res://tests/case_february.gd"
## Base for the tests of the week with the phone. week(who_first) gives a host on the day the letter about the street has come, friday() one on the evening of the night, and
## night() one with the first call ringing. "homes" is played there from the first home being done, "shop" from January with Barometerboden told that he gets us first.

const WAITED := 60


func phone(h: GameHost) -> Dictionary:
	return h._sim.firm.spring.phone


func seen(h: GameHost) -> Dictionary:
	return its(h)["phone"]["night"]


func time(h: GameHost) -> String:
	return GameDate.time_text(h._sim.firm.clock)


## One evening at a time, whatever comes.
func evenings_until(h: GameHost, there: Callable, what: String, most: int = WAITED) -> void:
	for _day: int in most:
		if there.call():
			return
		if ShopDay.is_today(h._sim.firm) and not bool(ShopDay.of(h._sim.firm)["begun"]):
			# The two shops move first. We are there and touch nothing, and Jocke does it on the second day.
			does(h, ShopDriveCommand.new(ShopDay.TABLE))
			does(h, ShopWorkCommand.new("five", "", ShopWork.YOU))
			does(h, EndDayCommand.new())
			continue
		if not Sites.is_ours(h._sim, h._sim.place):
			go(h, "garage")
		does(h, EndDayCommand.new(h._sim.firm.day + 1))
	check(false, "%s never comes: %s" % [what, firm(h)["date"]["text"]])


func week(first: String = "homes", who: String = "malin") -> GameHost:
	var key: String = "phone_%s_%s" % [first, who]
	if not _kept.has(key):
		var h: GameHost
		if first == "homes":
			h = done(who)
		else:
			h = on("letters", who)
			answers_letters(h, "no", "wait")
			if who == "nobody":
				does(h, SkipNoteCommand.new())
			else:
				does(h, HangNoteCommand.new())
				until(h, "chairs")
				go(h, "office")
				does(h, MeetCommand.new(who))
				does(h, HireCommand.new(who))
			until(h, "shop", 20)
			calls_up(h, "shop")
			calls_up(h, "shop", "first")
		evenings_until(h, func() -> bool: return PhoneWeek.is_on(h._sim.firm), "the letter")
		_kept[key] = JSON.stringify(h.to_save())
	spring_opened()
	var out: GameHost = host()
	check(out.load_save(JSON.parse_string(_kept[key]) as Dictionary), "%s loads" % key)
	return out


func friday(first: String = "homes", who: String = "malin", reads: bool = false) -> GameHost:
	var h: GameHost = week(first, who)
	if reads:
		go(h, "office")
		does(h, ReadLetterCommand.new("street"))
	evenings_until(h, func() -> bool: return h._sim.firm.day == int(phone(h)["night_day"]), "the Friday")
	return h


func night(first: String = "homes", who: String = "malin", reads: bool = false) -> GameHost:
	var h: GameHost = friday(first, who, reads)
	if not PhoneNight.is_on(h._sim.firm):
		does(h, EndDayCommand.new())
	return h


func act(h: GameHost, what: String) -> Dictionary:
	return does(h, PhoneNightCommand.new(what))


## Says each of these, and gives back all that is heard.
func tells(h: GameHost, lines: Array) -> String:
	var out: PackedStringArray = []
	for line: String in lines:
		for one: Dictionary in does(h, PhoneSayCommand.new(line))["says"]:
			out.append(str(one["text"]))
	return " ".join(out)


func can_say(h: GameHost) -> Array:
	return (seen(h)["choices"] as Array).map(func(one: Dictionary) -> String: return str(one["id"]))


## To the first call from whoever it is about, with the old man told what he dialled.
func to_first(h: GameHost) -> void:
	act(h, "answer")
	tells(h, ["wrong"])
	act(h, "wait")
	act(h, "answer")
	tells(h, ["swapped"])
	act(h, "wait")


## To a quarter to four, with the phone ringing.
func to_third(h: GameHost) -> void:
	to_first(h)
	act(h, "answer")
	tells(h, ["ask", "night"])
	act(h, "wait")


func down(h: GameHost) -> void:
	act(h, "rise")
	act(h, "street")


## Home from the night, to the next evening with something in it: the Monday or later.
func to_monday(h: GameHost) -> Array:
	return does(h, EndDayCommand.new())["events"]
