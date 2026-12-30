extends "res://tests/case_zeb.gd"
## The drawing while Zeb is on the phone, measured without a window: no line goes through a word, no word lies on another or outside the
## paper, nothing is written too small, and the slip with a suggestion never covers what the suggestion is about. Not only for the right
## answers: every suggestion a player can make is tried, at the beginning, when everything has been asked, and when it works.

const SMALLEST := 27             ## the numbers on the yellow note are this large
const LONGEST := 2.6             ## a cable is no longer than this many times the straight way

var _faults: Dictionary = {}


func sheet_for(h: GameHost) -> CallSheet:
	var sheet := CallSheet.new()
	sheet.set_anchors_preset(Control.PRESET_TOP_LEFT)
	sheet.size = Vector2(1920, 1080)
	put(sheet, h)
	return sheet


func put(sheet: CallSheet, h: GameHost) -> void:
	var call: Dictionary = call_of(h)
	sheet.show_call(call, Zeb.file()["you"], Zeb.info(str(call["id"])), [], false)


func ask_all(h: GameHost) -> void:
	for turn: int in 3:
		for one: Dictionary in call_of(h)["can_ask"]:
			if not bool(one["asked"]):
				h.submit(AskZebCommand.new(str(one["about"]), str(one["what"]), str(one["to"])))


## The same fault in many places is one line, with the first place it was seen in.
func fault(what: String) -> void:
	var kind: String = what
	for word: String in ["goes through", "goes a long way", "the slip", "is written on", "lies on", "too small", "outside the paper"]:
		if what.contains(word):
			kind = what.substr(what.find(word)).get_slice(",", 0)
	if not _faults.has(kind):
		_faults[kind] = [0, what]
	_faults[kind][0] += 1


func all_faults() -> String:
	return "\n".join(PackedStringArray(_faults.values().map(func(one: Array) -> String: return "%5d  %s" % one)))


## The words on the paper: [{"of": key, "rect"}].
func words_on(sheet: CallSheet) -> Array:
	var out: Array = []
	for mark: PencilMark in sheet.paper.layout._last:
		for rect: Rect2 in mark.written():
			out.append({"of": mark.key, "rect": rect})
	return out


func crosses(points: PackedVector2Array, rect: Rect2) -> bool:
	var inner: Rect2 = rect.grow(-3.0)
	for i: int in points.size() - 1:
		var steps: int = maxi(1, ceili(points[i].distance_to(points[i + 1])))
		for s: int in steps + 1:
			if inner.has_point(points[i].lerp(points[i + 1], float(s) / float(steps))):
				return true
	return false


func look_at(sheet: CallSheet, where: String) -> void:
	var words: Array = words_on(sheet)
	var layout: CallLayout = sheet.paper.layout
	var paper := Rect2(Vector2.ZERO, CallLayout.SIZE)
	for mark: PencilMark in layout._last:
		for part: Dictionary in mark.parts:
			if part.has("text") and int(part["size"]) < SMALLEST:
				fault("%s: too small: %s" % [where, part["text"]])
	for i: int in words.size():
		var rect: Rect2 = words[i]["rect"]
		if not paper.grow(-8.0).encloses(rect):
			fault("%s: outside the paper: %s" % [where, words[i]["of"]])
		for j: int in range(i + 1, words.size()):
			if rect.grow(-3.0).intersects((words[j]["rect"] as Rect2).grow(-3.0)):
				fault("%s: %s lies on %s" % [where, words[j]["of"], words[i]["of"]])
		for id: String in layout.bodies:
			if not str(words[i]["of"]).begins_with("hole:") and not str(words[i]["of"]).begins_with("printed:") and (layout.bodies[id] as Rect2).intersects(rect.grow(-2.0)):
				fault("%s: %s lies on the thing %s" % [where, words[i]["of"], id])
	for mark: PencilMark in layout._last:
		if mark.key.begins_with("line:") or mark.key.begins_with("wall:"):
			look_along(mark.parts[0]["points"], words, layout, "%s: %s" % [where, mark.key], mark.key.begins_with("line:"))


func look_along(way: PackedVector2Array, words: Array, layout: CallLayout, what: String, is_cable: bool = true, may_go_round: bool = false) -> void:
	for word: Dictionary in words:
		if not str(word["of"]).begins_with("hole:") and not str(word["of"]).begins_with("ask:") and crosses(way, word["rect"]):
			fault("%s goes through %s" % [what, word["of"]])
	if not is_cable:
		return
	for id: String in layout.bodies:
		var box: Rect2 = (layout.bodies[id] as Rect2).grow(-4.0)
		if crosses(way, box):
			fault("%s goes through the thing %s" % [what, id])
	var far: float = 0.0
	for i: int in way.size() - 1:
		far += way[i].distance_to(way[i + 1])
	if not may_go_round and far > LONGEST * way[0].distance_to(way[-1]) + 160.0:
		fault("%s goes a long way round, %d for %d" % [what, far, way[0].distance_to(way[-1])])


## A line drawn to the other side of the concrete goes round it. Zeb says that there is no such cable.
func through_stone(sheet: CallSheet, from: String, to: String) -> bool:
	var layout: CallLayout = sheet.paper.layout
	var one: String = sheet._thing_of(from)
	var other: String = sheet._thing_of(to)
	return (layout._drawing["rooms"] as Array).any(func(room: Dictionary) -> bool: return room.has("stone")) and layout.things.has(one) and layout.things.has(other) and layout.things[one]["room"] != layout.things[other]["room"]


var _covers: int = 0


## Every suggestion there is now: what it draws, and where the slip lies.
func try_all(sheet: CallSheet, h: GameHost, where: String) -> int:
	var tried: int = 0
	var words: Array = words_on(sheet)
	for one: Dictionary in call_of(h)["can_suggest"]:
		for to: String in (one["to"] if not (one["to"] as Array).is_empty() else [""]):
			var what: Dictionary = {"kind": one["kind"], "from": one["from"], "to": to}
			if str(one["kind"]) == "cable" and not sheet.paper.layout.way_of(sheet._end_of(str(one["from"])), sheet._end_of(to)).is_empty():
				continue   # that cable is there already, and is drawn
			var name: String = "%s: %s %s>%s" % [where, what["kind"], what["from"], to]
			# The pencil is where the line ended.
			var spot: String = sheet._end_of(to if to != "" and to != "itself" else str(one["from"]))
			var at: Dictionary = sheet.paper.spot(spot)
			sheet.mouse_at = (at["rect"] as Rect2).get_center() * sheet._table.scale + sheet._table.position if not at.is_empty() else Vector2(1700, 700)
			sheet._make_wish(what)
			tried += 1
			var slip := Rect2(sheet.scrap.position, sheet.scrap.size)
			if not Rect2(Vector2.ZERO, CallLayout.SIZE).encloses(slip):
				fault(name + ": the slip hangs over the edge")
			for rect: Rect2 in sheet.must_see(what):
				if slip.intersects(rect.grow(-1.0)):
					fault(name + ": the slip covers what it is about")
					break
			# It lies beside the hand, and for that it may cover a bit of the line when there is no other room.
			if sheet.about_wish(what).any(func(rect: Rect2) -> bool: return slip.intersects(rect.grow(-1.0))):
				_covers += 1
			if slip.intersects(sheet.pencil_rect()):
				fault(name + ": the slip lies under the pencil")
			for mark: PencilMark in sheet._marks_for(what):
				for part: Dictionary in mark.parts:
					if part.has("text"):
						if int(part["size"]) < SMALLEST:
							fault(name + ": too small")
						continue
					if bool(part["dashed"]):
						look_along(part["points"], words, sheet.paper.layout, name, true, through_stone(sheet, str(what["from"]), to))
				for rect: Rect2 in mark.written():
					for word: Dictionary in words:
						if str(what["kind"]) != "take_back" and rect.grow(-3.0).intersects((word["rect"] as Rect2).grow(-3.0)):
							fault("%s is written on %s" % [name, word["of"]])
			sheet._drop_everything()
	return tried


func all_of(id: String) -> void:
	_faults.clear()
	var h: GameHost = on_phone(id)
	if bool(call_of(h).get("paper", false)):
		all_on_paper(id)
		return
	var sheet: CallSheet = sheet_for(h)
	look_at(sheet, "beginning")
	var tried: int = try_all(sheet, h, "beginning")
	ask_all(h)
	put(sheet, h)
	look_at(sheet, "all asked")
	tried += try_all(sheet, h, "all asked")
	for i: int in (WAYS[id] as Array).size():
		h = on_phone(id)
		ask_all(h)
		put(sheet, h)
		for step: Array in WAYS[id][i]:
			tell(h, step)
			put(sheet, h)
			look_at(sheet, "way %d after %s" % [i, step])
		ask_all(h)
		put(sheet, h)
		look_at(sheet, "way %d, it works" % i)
		tried += try_all(sheet, h, "way %d, it works" % i)
	check(tried > 100, "%s: only %d suggestions were tried" % [id, tried])
	check(_covers * 3 < tried, "%s: the slip covers some of what is drawn in %d of %d" % [id, _covers, tried])
	_covers = 0
	check(_faults.is_empty(), "%s, %d suggestions, %d kinds of faults:\n%s" % [id, tried, _faults.size(), all_faults()])
	sheet.free()


## The same for a call that begins with an empty paper: every step while it is drawn, then what he has built.
func all_on_paper(id: String) -> void:
	var tried: int = 0
	var ways: Array = (WAYS[id] as Array) + [(GUESSES[id] as Array).slice(0, (GUESSES[id] as Array).find(["take", "", ""]))]
	for i: int in ways.size():
		for asked: bool in [false, true]:
			var h: GameHost = on_phone(id)
			var sheet: CallSheet = sheet_for(h)
			if asked:
				ask_all(h)
				put(sheet, h)
			look_at(sheet, "empty")
			for step: Array in ways[i]:
				tell(h, step)
				put(sheet, h)
				look_at(sheet, "way %d after %s" % [i, step])
			send(h)
			put(sheet, h)
			look_at(sheet, "way %d, built" % i)
			ask_all(h)
			put(sheet, h)
			look_at(sheet, "way %d, built and all asked" % i)
			if asked:
				tried += try_all(sheet, h, "way %d, built" % i)
			sheet.free()
	check(tried > 100, "%s: only %d suggestions were tried" % [id, tried])
	check(_covers * 3 < tried, "%s: the slip covers some of what is drawn in %d of %d" % [id, _covers, tried])
	_covers = 0
	check(_faults.is_empty(), "%s, %d suggestions, %d kinds of faults:\n%s" % [id, tried, _faults.size(), all_faults()])


## Two places, and only the paper of the one where he is can be worked on. The other stays as it was.
func test_the_petrol_station_and_the_bakery() -> void:
	var id := "two"
	_faults.clear()
	var tried: int = 0
	var ways: Array = (WAYS[id] as Array) + [GUESSES[id]]
	for i: int in ways.size():
		for asked: bool in [false, true]:
			var h: GameHost = on_phone(id)
			var sheet: CallSheet = sheet_for(h)
			check(sheet.go_rows.size() == 2, "he can be sent to both")
			if asked:
				ask_all(h)
			put(sheet, h)
			look_at(sheet, "on the road")
			for step: Array in ways[i]:
				tell(h, step)
				put(sheet, h)
				look_at(sheet, "way %d after %s" % [i, step])
				if asked:
					ask_all(h)
					put(sheet, h)
					look_at(sheet, "way %d after %s, all asked" % [i, step])
					if str(step[0]) != "pack":
						tried += try_all(sheet, h, "way %d after %s" % [i, step])
			for row: CallRow in sheet.go_rows:
				fault("way %d: he is still sent somewhere: %s" % [i, row.text])
			sheet.free()
	check(tried > 100, "only %d suggestions were tried" % tried)
	check(_faults.is_empty(), "two, %d suggestions, %d kinds of faults:\n%s" % [tried, _faults.size(), all_faults()])


## Another customer is another sheet. Nothing of the last one shows on it, whatever was rubbed out, and whichever comes after which.
func test_a_new_customer_is_a_new_sheet() -> void:
	var games: Dictionary = {}
	for id: String in ["florist", "driving", "bowling", "sewing", "two"]:
		games[id] = on_phone(id)
	for one: String in games:
		for other: String in games:
			var sheet: CallSheet = sheet_for(on_phone(one))
			var h: GameHost = on_phone(one)
			ask_all(h)
			put(sheet, h)
			for step: Array in (GUESSES[one] as Array).slice(0, 5):
				tell(h, step)
				# As after an answer: the hand rubs out what is no longer so.
				sheet.paper.show_drawing(call_of(h)["drawing"])
				sheet.paper.hurry()
			check(one == "sewing" or not sheet.paper._ghosts.is_empty(), "%s: something was rubbed out" % one)
			# Taken up again, from here or from a save: as it is now.
			var again: GameHost = games[other]
			sheet.show_call(call_of(again), Zeb.file()["you"], Zeb.info(other), [], one != other)
			sheet.paper.hurry()
			check(sheet.paper._ghosts.is_empty(), "%s after %s: %d ghosts" % [other, one, sheet.paper._ghosts.size()])
			var fresh: CallSheet = sheet_for(again)
			fresh.paper.hurry()
			check(sheet.paper._order.size() == fresh.paper._order.size() and sheet.paper._order.all(func(key: String) -> bool: return fresh.paper._order.has(key)), "%s after %s: the same drawing as on a clean paper" % [other, one])
			fresh.free()
			sheet.free()


## He is let go home with one click, whatever he is in the middle of.
func test_one_click_lets_him_go() -> void:
	for turn: int in 3:
		var h: GameHost = on_phone("florist")
		for step: Array in WAYS["florist"][0]:
			tell(h, step)
		var sheet: CallSheet = sheet_for(h)
		sheet.is_open = true
		var ended: Array = []
		sheet.ended.connect(func(how: String) -> void: ended.append(how))
		if turn == 0:
			sheet.strip.say("", ["one", "two", "three", "four", "five", "six", "seven", "eight", "nine"])
			check(sheet.strip.has_next_page(), "he has much to say")
		elif turn == 1:
			sheet.answer(call_of(h), "What has to work?", ["everything"], "goes")
			check(sheet.is_waiting(), "he is looking")
		sheet._clicked_at = -100000
		sheet._on_ended("done")
		check(ended == ["done"], "turn %d: one click: %s" % [turn, ended])
		sheet.free()


## The box he has taken away stays crossed out, on the sheet and on the drawing in the folder. A drawing without the word has no cross.
func test_the_box_that_is_gone() -> void:
	var h: GameHost = on_phone("two")
	tell(h, ["go", "bakery", ""])
	var sheet: CallSheet = sheet_for(h)
	var keys: Callable = func(layout: CallLayout) -> Array: return layout._last.map(func(mark: PencilMark) -> String: return mark.key)
	check(not keys.call(sheet.paper.layout).has("gone:bun_old"), "it hangs there")
	tell(h, ["box", "s8", "bun_old"])
	put(sheet, h)
	check(keys.call(sheet.paper.layout).has("gone:bun_old"), "it is crossed out")
	sheet._clicked_at = -100000
	for spot: String in ["bun_old", "bun_old/2"]:
		sheet._drop_everything()
		sheet._show_questions(spot)
		check(sheet.scrap.rows.size() == 1 and sheet.scrap._small[0].begins_with("Zeb has taken"), "%s: a click there says where it went: %s" % [spot, sheet.scrap._small])
	var drawing: Dictionary = (call_of(h)["drawing"] as Dictionary).duplicate(true)
	for thing: Dictionary in drawing["things"]:
		thing.erase("gone")
	var layout := CallLayout.new()
	layout.setup(Zeb.info("two")["things"] as Dictionary)
	layout.marks(drawing)
	check(not keys.call(layout).has("gone:bun_old") and layout.bodies.has("bun_old"), "an old drawing is drawn as it was")
	tell(h, ["take_back", "bun_s8", ""])
	put(sheet, h)
	check(keys.call(sheet.paper.layout).has("gone:bun_old"), "it stays crossed out when the new one is taken out")
	try_all(sheet, h, "with nothing there")
	check(_faults.is_empty(), all_faults())
	sheet.free()


## A save from before he mended the petrol station by himself. He stands there, it does not work, and the player can go on from the sheet.
func test_an_old_save_at_the_petrol_station() -> void:
	for asked: bool in [false, true]:
		_faults.clear()
		var h: GameHost = on_phone("two")
		h._sim.firm.zeb.call["told"].merge({"at": "petrol", "been:petrol": "", "thing:pump_fibre": "", "thing:pump_box": "", "thing:pump_pump": "", "thing:pump_till": ""})
		var again: GameHost = host()
		check(again.load_save(JSON.parse_string(JSON.stringify(h.to_save()))), "it loads")
		h = again
		if asked:
			ask_all(h)
		var sheet: CallSheet = sheet_for(h)
		look_at(sheet, "an old save")
		check(try_all(sheet, h, "an old save") > 5, "there is something to do")
		check(not sheet.note.is_mended and sheet.go_rows.size() == 1, "nothing says that it is mended, and he can go to the bakery")
		for spot: String in ["pump_box", "pump_fibre", "pump_fibre/lan", "pump_pump", "pump_till", "pump_box/wan"]:
			sheet._drop_everything()
			sheet._show_questions(spot)
			check(sheet.scrap.rows[0].text != "Never mind.", "%s: something can be said about it" % spot)
		sheet._drop_everything()
		for step: Array in [["take_out", "pump_pump", ""], ["cable", "pump_fibre", "pump_box/wan"], ["cable", "pump_pump", "pump_box/lan3"]]:
			tell(h, step)
			put(sheet, h)
			look_at(sheet, "an old save after %s" % str(step))
		check(ZebCall.room_works(h._sim, "petrol"), "the player mends it from the sheet")
		check(sheet.go_rows.size() == 1, "and sends him on")
		for step: Array in [["pack", "r5", ""], ["go", "bakery", ""], ["box", "r5", "bun_old"]]:
			tell(h, step)
			put(sheet, h)
			look_at(sheet, "an old save after %s" % str(step))
		check(bool(call_of(h)["works"]), "and the call can be finished")
		check(_faults.is_empty(), all_faults())
		sheet.free()


## The button on a paper, the box in the bag, and the line he has mended himself.
func test_the_two_papers_answer() -> void:
	var h: GameHost = on_phone("two")
	var sheet: CallSheet = sheet_for(h)
	sheet.pace = 100.0
	var sent: Array = []
	sheet.suggested.connect(func(kind: String, from: String, _to: String, _sure: bool) -> void: sent.append([kind, from]))
	sheet._on_bag_taken("r5")
	check(sent == [["pack", "r5"]], "the box is changed at once while he is on the road: %s" % str(sent))
	sheet._clicked_at = -100000
	sheet._go("petrol")
	check(sent.size() == 2 and sent[1] == ["go", "petrol"], "and he goes: %s" % str(sent))
	tell(h, ["go", "petrol", ""])
	put(sheet, h)
	check(sheet.go_rows.size() == 1 and sheet.paper.layout.zeb_at == "petrol", "one place is left to go to")
	sheet._on_bag_taken("s8" if (call_of(h)["bag"] as Array).any(func(one: Dictionary) -> bool: return str(one["item"]) == "s8" and not bool(one["carried"])) else "r5")
	check(sheet.scrap.visible and sent.size() == 2, "from there it is a long way back for the other box, and that is asked about")
	sheet._drop_everything()
	var keys: Array = sheet.paper.layout._last.map(func(mark: PencilMark) -> String: return mark.key)
	check(keys.has("alone:petrol") and keys.has("here:petrol"), "it says that he did it himself: %s" % str(keys))
	check(keys.filter(func(key: String) -> bool: return key.begins_with("tick:")).size() == 2, "and ticks the two cables he moved: %s" % str(keys))
	check(sheet.note.is_mended, "nothing is left to do there")
	sheet._clicked_at = -100000
	sheet._on_clicked("pump_box")
	check(sheet.scrap.rows.size() == 1 and sheet.scrap.rows[0].text == "Never mind.", "and a click there says so")
	sheet.free()


func test_the_sewing_machines() -> void:
	all_of("sewing")


## A thing is pulled into a room, and everything on the paper is done without being asked about.
func test_the_paper_forgives() -> void:
	var h: GameHost = on_phone("sewing")
	var sheet: CallSheet = sheet_for(h)
	sheet.pace = 100.0
	var sent: Array = []
	sheet.suggested.connect(func(kind: String, from: String, to: String, _sure: bool) -> void: sent.append([kind, from, to]))
	check(sheet.is_on_paper() and sheet.paper.can_carry.has("sew_box"), "the router can be pulled about")
	check(sheet.paper.layout.holes.keys().all(func(end: String) -> bool: return not end.begins_with("sew_box/")), "nothing can be put in it before it stands in a room")
	sheet._on_carried("sew_box", Vector2(500, 400))
	check(sent == [["stand", "sew_box", "shop"]], "it stands in the shop: %s" % str(sent))
	sheet._on_carried("sew_box", Vector2(890, 400))
	check(sent.size() == 1 and sheet.scrap.visible, "in the middle of the wall it can stand nowhere, and that is said")
	tell(h, ["stand", "sew_box", "shop"])
	tell(h, ["cable", "sew_till", "sew_box/lan1"])
	put(sheet, h)
	sheet._on_carried("sew_box", Vector2(300, 700))
	check(sent.size() == 1, "in its own room it stays where it is")
	var way: PackedVector2Array = sheet.paper.layout.way_of("sew_till/eth0", "sew_box/lan1")
	@warning_ignore("integer_division")
	var spot: String = sheet.paper.spot_at(way[way.size() / 2])
	check(spot.begins_with("line:"), "the line itself can be clicked: " + spot)
	sheet._on_clicked(spot)
	check(sheet.scrap.rows.size() == 1 and sheet.scrap.rows[0].text == "Take it off.", "and rubbed out")
	sheet._clicked_at = -100000
	sheet._on_said({"suggests": {"kind": "take_out", "from": sheet._loose_end(spot), "to": ""}})
	check(sent.size() == 2 and str(sent[1][0]) == "take_out" and bool(tell(h, ["take_out", str(sent[1][1]), ""]).get("ok", true)), "without a question: %s" % str(sent))
	check((call_of(h)["drawing"]["lines"] as Array).is_empty(), "it is gone")
	# What Jocke could have seen stands on a slip, and Zeb can take it anyway.
	tell(h, ["cable", "sew_till", "sew_box/lan1"])
	put(sheet, h)
	var ended: Array = []
	sheet.ended.connect(func(how: String) -> void: ended.append(how))
	sheet._warn("take", str((call_of(h)["can_end"] as Array)[0]["warns"]))
	check(str((call_of(h)["can_end"] as Array)[0]["warns"]) != "" and sheet.scrap.rows.size() == 2 and ended.is_empty(), "he warns first")
	sheet._clicked_at = -100000
	sheet._on_said({"ends": "take"})
	check(ended == ["take"], "and then it is taken")
	sheet.free()


## No question of the player's is cut off, on either shape of screen.
func test_the_players_words_have_room() -> void:
	for room: Vector2 in [Vector2(1920, 1080), Vector2(2580, 1080), Vector2(1920, 1200)]:
		var strip := CallStrip.new()
		strip.fit((CallSheet.places_for(room)["strip"] as Rect2).size)
		for id: String in Zeb.order():
			strip.set_who("Zeb", "at " + str(Zeb.info(id)["place"]))
			for text: String in (Zeb.info(id)["customer_asks"] as Dictionary).values().map(func(one: Dictionary) -> String: return str(one["you"])) + ["Take the tallnet s8 out again, and put the cable back as it was.", "Give the computer in the back room an address like the one the computer in the shop has.", "Leave it for today. Go home, and call me when you're back there."]:
				strip.show_doing(text, "")
				check(strip.own_lines().size() <= 2, "%s: %s" % [room, text])
				check(strip._rows() >= 3, "%s: what he says has room" % room)
		strip.free()


## Nothing he says is cut off, not even under a question of two lines: what is too long goes on over the next page, and no word is lost.
func test_what_he_says_has_room() -> void:
	for room: Vector2 in [Vector2(1920, 1080), Vector2(2580, 1080), Vector2(1920, 1200)]:
		var strip := CallStrip.new()
		strip.fit((CallSheet.places_for(room)["strip"] as Rect2).size)
		strip.show_doing("Give the computer in the back room an address like the one the computer in the shop has.", "")
		for id: String in Zeb.order():
			for text: String in _all_texts(Zeb.info(id)):
				var line: String = text.format({"s8": 249, "r5": 695, "waits": 10})
				var pages: Array[Array] = strip._in_pages([line])
				for page: Array in pages:
					var rows: int = 0
					for piece: String in page:
						rows += strip._rows_of(piece)
					check(rows <= strip._rows(), "%s, %s: %d rows for %d: %s" % [room, id, rows, strip._rows(), page])
				check(" ".join(PackedStringArray(pages.map(func(page: Array) -> String: return " ".join(PackedStringArray(page))))) == line, "%s, %s: words are lost: %s" % [room, id, line])
		strip.free()


func _all_texts(what: Variant) -> Array[String]:
	var out: Array[String] = []
	if what is String:
		out.append(what)
	elif what is Array or what is Dictionary:
		for one: Variant in (what if what is Array else (what as Dictionary).values()):
			out.append_array(_all_texts(one))
	return out


func test_the_florist() -> void:
	all_of("florist")


func test_the_driving_school() -> void:
	all_of("driving")


func test_the_bowling_hall() -> void:
	all_of("bowling")


## What somebody does who pulls cables about without a plan. The same games every time.
func test_cables_pulled_about() -> void:
	for id: String in ["florist", "driving", "bowling", "sewing"]:
		_faults.clear()
		for game: int in 4:
			var rng := RandomNumberGenerator.new()
			rng.seed = 100 + game
			var h: GameHost = on_phone(id)
			ask_all(h)
			var sheet: CallSheet = sheet_for(h)
			for turn: int in 7 if id != "sewing" else 16:
				if id == "sewing" and turn == 11:
					send(h)
				var can: Array = (call_of(h).get("can_suggest", []) as Array).filter(func(one: Dictionary) -> bool: return str(one["kind"]) in ["cable", "box", "take_out", "stand"])
				if can.is_empty():
					break
				var one: Dictionary = can[rng.randi_range(0, can.size() - 1)]
				var to: String = str(one["to"][rng.randi_range(0, (one["to"] as Array).size() - 1)]) if not (one["to"] as Array).is_empty() else ""
				h.submit(SuggestZebCommand.new(str(one["kind"]), str(one["from"]), to, true))
				if call_of(h).is_empty():
					break
				put(sheet, h)
				look_at(sheet, "game %d, turn %d" % [game, turn])
			sheet.free()
		check(_faults.is_empty(), "%s, %d kinds of faults:\n%s" % [id, _faults.size(), all_faults()])


## The drawing has the height of the screen, or all of it that what he says leaves, and nothing lies outside or on something else.
func test_it_fills_the_screen() -> void:
	for room: Vector2 in [Vector2(1920, 1080), Vector2(1920, 1200), Vector2(2580, 1080), Vector2(2614, 1080), Vector2(1920, 1440)]:
		var places: Dictionary = CallSheet.places_for(room)
		var papers: Array = ["paper", "strip", "note", "pad"]
		check(float(places["scale"]) >= 0.999, "%s: the drawing is made smaller, %s" % [room, places["scale"]])
		for i: int in 4:
			check(Rect2(Vector2.ZERO, room).encloses(places[papers[i]]), "%s: %s is outside, %s" % [room, papers[i], places[papers[i]]])
			for j: int in range(i + 1, 4):
				check(not (places[papers[i]] as Rect2).intersects(places[papers[j]]), "%s: %s lies on %s" % [room, papers[i], papers[j]])
	check((CallSheet.places_for(Vector2(2580, 1080))["paper"] as Rect2).size.y > 1050.0, "on a wide screen it has the whole height")


## Everything on the pad has room, in every call and on both shapes of screen.
func test_the_pad_has_room() -> void:
	for id: String in ["florist", "driving", "bowling", "sewing", "two"]:
		var h: GameHost = on_phone(id)
		ask_all(h)
		for room: Vector2 in [Vector2(1920, 1080), Vector2(2580, 1080)]:
			var pad := CallPad.new()
			pad.words = CallSheet.words()["pad"]
			pad.fit((CallSheet.places_for(room)["pad"] as Rect2).size)
			pad.show_call(call_of(h))
			check(pad.room_left() >= 0.0, "%s at %s: %d too much on the pad" % [id, room, -pad.room_left()])
			pad.free()


## Jocke says something of its own in every call, a new thing each time, and not at once what to do.
func test_jocke_helps_with_this_call() -> void:
	for id: String in ["florist", "driving", "bowling", "sewing", "two"]:
		var h: GameHost = on_phone(id)
		if id == "sewing":
			for step: Array in GUESSES[id].slice(0, 8):
				tell(h, step)
			send(h)
		var state: Dictionary = h.get_state()
		var step: String = GuideZeb.step(state)
		var heard: Array[String] = []
		for turn: int in 3:
			var line: String = SiteLines.hint(state, {}, step, turn)
			check(line != "" and not heard.has(line), "%s, %d: he says the same again: %s" % [id, turn, line])
			check(line != SiteLines.step(state, {}, step, "ask"), "%s, %d: he says what he would say in any call" % [id, turn])
			heard.append(line)


## The short sum under each answer adds up, and says the same as the rules do.
func test_the_sum_of_a_month() -> void:
	for deal: String in ["both", "pay", "free"]:
		var sum: Dictionary = Zeb.month_of(deal)
		var number: Callable = func(key: String) -> int: return int(str(sum[key]).replace(" ", ""))
		check(int(number.call("in")) - int(number.call("pay")) - int(number.call("server")) == int(number.call("left")), "%s: %s" % [deal, sum])
		check(int(number.call("in")) == Zeb.own_hours(deal) * int(Zeb.value("sold")), "%s: %s" % [deal, sum])
	check(Zeb.month_of("both")["left"] != Zeb.month_of("pay")["left"], "the server is worth something")
