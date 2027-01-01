extends "res://tests/case_shop_day.gd"
## A save in the middle of the day at Barometerboden, wherever the player is, goes on as if nothing had been saved. What does not hang together is refused.


func _again(h: GameHost) -> GameHost:
	var text: String = JSON.stringify(h.to_save())
	var out: GameHost = host()
	check(out.load_save(JSON.parse_string(text) as Dictionary), "it loads")
	equal(JSON.stringify(out.to_save()), text, "and saves the same")
	return out


func test_saved_after_every_step() -> void:
	for who: String in ["malin", "nobody"]:
		var straight: GameHost = shop(who)
		var saved: GameHost = shop(who)
		for step: Callable in [
				func(h: GameHost) -> void: keeps(h, 60), func(h: GameHost) -> void: does(h, ShopDriveCommand.new("table")), func(h: GameHost) -> void: if who != "nobody": built(h), func(h: GameHost) -> void: works(h, "out"),
				func(h: GameHost) -> void: does(h, ShopDriveCommand.new("ours")), func(h: GameHost) -> void: if who == "nobody": built(h), func(h: GameHost) -> void: works(h, "in"),
				func(h: GameHost) -> void: works(h, "last", "sixten" if who == "nobody" else "ours"), func(h: GameHost) -> void: works(h, "wait", "you", "quarter"),
				func(h: GameHost) -> void: works(h, "open"), func(h: GameHost) -> void: name_all(h), func(h: GameHost) -> void: works(h, "test", "you", "shop_clocks"),
				func(h: GameHost) -> void: works(h, "five"), func(h: GameHost) -> void: does(h, EndDayCommand.new()), func(h: GameHost) -> void: does(h, EndDayCommand.new()), func(h: GameHost) -> void: does(h, EndDayCommand.new())]:
			step.call(straight)
			saved = _again(saved)
			step.call(saved)
			equal(JSON.stringify(saved.to_save()), JSON.stringify(straight.to_save()), "the same as without saving, %s" % who)


## Nobody goes there at all. It is saved every time a new day has come: when he expects us again, when Jocke has been there, and twice after that.
func test_saved_every_day_when_nobody_goes_there() -> void:
	for who: String in ["malin", "nobody"]:
		var straight: GameHost = shop(who)
		var saved: GameHost = shop(who)
		for evening: int in 4:
			does(straight, EndDayCommand.new())
			does(saved, EndDayCommand.new())
			saved = reloaded(saved)
			equal(JSON.stringify(saved.to_save()), JSON.stringify(straight.to_save()), "%s, evening %d: the same as without saving" % [who, evening + 1])
		equal([day(saved)["stage"], day(saved)["missed"]], ["over", 2], who + ": and Jocke has been there")


func test_what_does_not_hang_together() -> void:
	var h: GameHost = shop()
	does(h, ShopDriveCommand.new("table"))
	works(h, "out")
	var good: String = JSON.stringify(h.to_save())
	var breaks: Dictionary = {
		"no names": func(data: Dictionary) -> void: data.erase("names"),
		"names in pieces": func(data: Dictionary) -> void: data["names"]["names"] = {"a": 3},
		"another stage": func(data: Dictionary) -> void: data["firm"]["spring"]["shop_day"]["stage"] = "soon",
		"an order nobody knows": func(data: Dictionary) -> void: data["firm"]["spring"]["shop_day"]["orders"] = [{"id": "nobody", "at": 5, "where": "old", "why": "", "twice": false, "paper": false}],
		"the homes got us first": func(data: Dictionary) -> void: data["firm"]["spring"]["first"] = "",
		"no computer": func(data: Dictionary) -> void: data["firm"]["spring"]["shop_day"]["old"]["here"] = false,
		"a word too little": func(data: Dictionary) -> void: data["firm"]["spring"]["shop_day"].erase("copy"),
		"text for a number": func(data: Dictionary) -> void: data["firm"]["spring"]["shop_day"]["line"] = "x",
		"somebody who does not work here": func(data: Dictionary) -> void: data["firm"]["spring"]["shop_day"]["with"] = "rolf",
		"the day without the place": func(data: Dictionary) -> void: data["firm"]["spring"].erase("shop_day"),
	}
	for name: String in breaks:
		var data: Dictionary = JSON.parse_string(good)
		(breaks[name] as Callable).call(data)
		check(not host().load_save(data), "refused: %s" % name)
	check(host().load_save(JSON.parse_string(good) as Dictionary), "and the good one is taken")
