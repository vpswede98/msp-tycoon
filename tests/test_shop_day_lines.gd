extends "res://tests/case_shop_day.gd"
## The lines of the Wednesday at Barometerboden: each of them can be heard or read by somebody, and each is said by the one it was written for.
## A line that the code never asks for is silence for the player, and nothing else notices it.

const SOURCES: PackedStringArray = ["res://sim/shop_day.gd", "res://sim/shop_clock.gd", "res://sim/shop_end.gd", "res://sim/shop_work.gd", "res://sim/shop_names.gd", "res://sim/guide_shop.gd",
		"res://net/shop_hands.gd", "res://game/play/shop_phone.gd", "res://game/play/baro_play.gd", "res://game/play/shop_evening.gd", "res://ui/sheets/baro_sheet.gd", "res://ui/pc_screen/server_window.gd"]
## The same work can end in another way, and then something else is said.
const OTHER_END: Dictionary[String, String] = {"in_nowhere": "in", "last_twice": "last", "off_line": "off", "carry_full": "carry", "open_both": "open", "open_only": "open", "nightly_same": "nightly",
		"machines_no_room": "machines", "ways_not": "ways", "lamps_not": "lamps"}
## These have their words somewhere else, or need none.
const SILENT: PackedStringArray = ["say", "coffee", "test", "wait", "five"]
const AT := 14 * 60

var _code: String = ""


func _source() -> String:
	if _code == "":
		for path: String in SOURCES:
			_code += FileAccess.get_file_as_string(path)
	return _code


func _all_words() -> Dictionary:
	return OutWork.read_file(ShopDay.WORDS)


## The way to every text: ["done", "malin", "out"]. A list is one thing, for it is read from its beginning to its end.
func _ways_to(value: Variant, way: Array, out: Array) -> Array:
	if value is Dictionary:
		for key: String in value:
			_ways_to(value[key], way + [key], out)
	else:
		out.append(way)
	return out


func _stands(key: String) -> bool:
	return _source().contains("\"%s\"" % key)


func _can(what: String, by: String) -> bool:
	return (ShopWork.info(what).get("who", []) as Array).has(by)


## Why nobody can ever hear or read this, or "".
func _lost(way: Array) -> String:
	var part: String = way[0]
	if not _source().contains("words(\"%s\")" % part):
		return "nothing asks for \"%s\"" % part
	if way.size() == 1:
		return ""
	var key: String = way[1]
	match part:
		"works":
			var is_on_page: bool = _can(key, ShopWork.YOU) and (BaroSheet.AT_TABLE + BaroSheet.AT_OURS).has(key)
			if not is_on_page and not _can(key, ShopWork.HELPER) and not _can(key, ShopDay.SIXTEN):
				return "its name is never shown"
			return "" if way[2] != "hows" or ShopWork.hows(key).has(way[3]) else "it can't be done that way"
		"done":
			return _lost_done(key, way[2])
		"remarks":
			return "" if Staff.PEOPLE.has(key) and _can(way[2], ShopWork.HELPER) else "nobody of ours does that"
		"owners", "owners_long", "machine_names":
			return "" if ShopDay.OWNERS.has(key) else "there's no such machine"
		"lamp_names":
			return "" if ShopDay.SHOPS.has(key) else "there's no such shop"
		"people":
			return "" if not ShopClock.order_info(key).is_empty() else "they never buy anything"
		"lost":
			return "" if _source().contains("\"why\": \"%s\"" % key) else "nothing is lost that way"
		"looks":
			if not BaroPlay.LOOKS.values().has(key):
				return "there's nothing like that to click"
		"guide":
			if key == "here":
				if not (_all_words()["faults"] as Dictionary).has(way[2]):
					return "nothing is ever wrong with that"
				return "" if way.size() == 3 or way[3] in [ShopDay.OURS, ShopDay.TABLE] else "nobody is ever there"
		"pad":
			if key == "causes" and str(way[2]).begins_with("lost_"):
				return "" if (_all_words()["lost"] as Dictionary).has(str(way[2]).trim_prefix("lost_")) else "nothing is lost that way"
	for one: String in way.slice(1):
		if not _stands(one) and not (part == "looks" and one == key):
			return "\"%s\" stands nowhere in the code" % one
	return ""


func _lost_done(who: String, key: String) -> String:
	var what: String = OTHER_END.get(key, key)
	if not _stands(key):
		return "\"%s\" stands nowhere in the code" % key
	if who == ShopDay.SIXTEN:
		return "" if _can(what, ShopDay.SIXTEN) or what == "say" else "he never does that"
	if who == "plain":
		return "" if _can(what, ShopWork.YOU) and not SILENT.has(what) else "the player never does that"
	return "" if Staff.PEOPLE.has(who) and _can(what, ShopWork.HELPER) else "they never do that"


func test_every_line_can_be_reached() -> void:
	var ways: Array = _ways_to(_all_words(), [], [])
	check(ways.size() > 200, "the words are read: %d" % ways.size())
	for way: Array in ways:
		var why: String = _lost(way)
		check(why == "", "%s is never heard or read: %s" % ["/".join(PackedStringArray(way)), why])


## Whoever does something says so themselves. The plain line is what the player sees of their own work, and is never put in anybody's mouth.
func test_everybody_says_what_they_did_in_their_own_way() -> void:
	var h: GameHost = shop()
	var ends: Dictionary = OTHER_END.duplicate()
	for what: String in ShopDay.value("works"):
		if not SILENT.has(what):
			ends[what] = what
	for who: String in Array(Staff.PEOPLE) + [ShopDay.SIXTEN, ShopWork.YOU]:
		var by: String = who if who in [ShopDay.SIXTEN, ShopWork.YOU] else ShopWork.HELPER
		day(h)["remarked"] = []
		for key: String in ends:
			# The player can't begin to copy to machines that aren't there. Somebody who has begun can lose them meanwhile.
			if not _can(ends[key], by) or by == ShopWork.YOU and key == "in_nowhere":
				continue
			day(h)["says"] = []
			ShopWork._tell(h._sim, ends[key], key, who, AT)
			var says: Array = day(h)["says"]
			if says.is_empty():
				check(false, "%s says nothing after %s" % [who, key])
				continue
			equal(says[0]["who"], "" if who == ShopWork.YOU else who, "who is heard after %s by %s" % [key, who])
			check(str(says[0]["text"]) != "" and not str(says[0]["text"]).contains("{"), "%s after %s: %s" % [who, key, says[0]["text"]])
	day(h)["says"] = []
	works(h, "say", "you", "15:00")
	equal([day(h)["says"].size(), day(h)["says"][0]["who"]], [1, ShopDay.SIXTEN], "he answers when he is told a time")


func test_the_lamp_is_told_by_whoever_is_there() -> void:
	var told: Array = (ShopDay.words("test")["lamp"] as Array).filter(func(line: Dictionary) -> bool: return str(line["who"]) == "ours")
	equal(told.size(), 1, "one of ours says it")
	check(told[0]["text"] is Dictionary, "each in their own way")
	if not told[0]["text"] is Dictionary:
		return
	var texts: Dictionary = told[0]["text"]
	for who: String in Array(Staff.PEOPLE) + [ShopWork.YOU]:
		check(texts.has(who) and str(texts.get(who, "")).contains("{firm}") and str(texts.get(who, "")).contains("{which}"), "%s says where from, and which" % who)
	equal(texts.size(), Staff.PEOPLE.size() + 1, "and nobody else")
	var all: Dictionary = {}
	for text: String in texts.values():
		all[text] = true
	equal(all.size(), texts.size(), "no two of them alike")


## Malin writes and talks without capitals, and Dragan says every word in full.
func test_each_keeps_their_way_of_speaking() -> void:
	var lamp: Variant = ShopDay.words("test")["lamp"][0]["text"]
	for who: String in ["malin", "dragan"]:
		var texts: Array = (ShopDay.words("done")[who] as Dictionary).values() + (ShopDay.words("remarks")[who] as Dictionary).values() + [lamp[who] if lamp is Dictionary else lamp]
		for text: String in texts:
			if who == "malin":
				equal(text, text.to_lower(), "Malin has no capitals")
			else:
				check(not text.contains("'"), "Dragan says it in full: %s" % text)
	var h: GameHost = shop()
	ShopClock.say(h._sim, "malin", "it's {who} at {firm}", {"who": "Malin", "firm": "Norrsken IT"})
	equal((day(h)["says"] as Array).back()["text"], "it's malin at norrsken it", "not even in names")


## He has something to tell once each day, when the post van has been.
func test_coffee_with_sixten() -> void:
	var h: GameHost = shop()
	var told: Array = ShopDay.words("coffee")
	for nth: int in told.size():
		equal(day(h)["nth"], nth + 1, "day %d" % (nth + 1))
		does(h, ShopDriveCommand.new("table"))
		stops(h, "coffee", "SHOP_NO_WORK")
		while h._sim.firm.clock < ShopDay.minutes("post"):
			works(h, "wait", "you", "hour")
		day(h)["says"] = []
		works(h, "coffee")
		check((day(h)["says"] as Array).any(func(one: Dictionary) -> bool: return str(one["who"]) == ShopDay.SIXTEN and str(one["text"]) == str(told[nth])), "he tells it: %s" % told[nth])
		stops(h, "coffee", "SHOP_NO_WORK")
		if nth + 1 < told.size():
			works(h, "five")
			does(h, EndDayCommand.new())
