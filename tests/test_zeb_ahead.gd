extends "res://tests/case_zeb.gd"
## What somebody found who played all of Zeb's calls and ran ahead: slips that jumped about, questions about what had been mended, words that
## came back, and a cash book that said something else than the folder.


func sheet_for(h: GameHost) -> CallSheet:
	var sheet := CallSheet.new()
	sheet.set_anchors_preset(Control.PRESET_TOP_LEFT)
	sheet.size = Vector2(1920, 1080)
	sheet.show_call(call_of(h), Zeb.file()["you"], Zeb.info(str(call_of(h)["id"])), [], false)
	return sheet


func gap(a: Rect2, b: Rect2) -> float:
	return Vector2(maxf(maxf(b.position.x - a.end.x, a.position.x - b.end.x), 0.0), maxf(maxf(b.position.y - a.end.y, a.position.y - b.end.y), 0.0)).length()


func pick(sheet: CallSheet, spot: String) -> void:
	sheet.mouse_at = (sheet.paper.spot(spot)["rect"] as Rect2).get_center() * sheet._table.scale + sheet._table.position
	sheet._on_clicked(spot)


func slip(sheet: CallSheet) -> Rect2:
	return Rect2(sheet.scrap._rest, sheet.scrap.size)


## The slip always lies right beside what was clicked, and what follows on a choice on it lies where the choice was.
func test_the_slip_stays_with_the_hand() -> void:
	for id: String in ["florist", "driving", "bowling"]:
		var h: GameHost = on_phone(id)
		ask_all(h)
		var sheet: CallSheet = sheet_for(h)
		for spot: String in sheet.paper.layout.holes.keys() + sheet.paper.layout.bodies.keys():
			sheet._drop_everything()
			pick(sheet, spot)
			if not sheet.scrap.visible:
				continue
			var menu: Rect2 = slip(sheet)
			var far: float = gap(menu, sheet.paper.spot(spot)["rect"])
			# By the fibre box, in its corner, the slip would lie on the box itself if it lay nearer.
			check(far <= (240.0 if spot.begins_with("f_fibre") else 210.0), "%s, %s: the slip lies %d away from it" % [id, spot, far])
			var choices: Array = []
			for one: Dictionary in sheet._suggestions(sheet._meant(spot)):
				choices.append(one)
			for one: Dictionary in choices:
				if str(one["kind"]) != "cable":
					continue
				sheet._start_pointing(one, true)
				var room: Rect2 = slip(sheet)
				# On the edge of the sheet a wider slip is pushed in just as far as it must.
				var held: Vector2 = menu.position.min(CallLayout.SIZE - Vector2(10, 10) - room.size)
				var moved: float = room.position.distance_to(held)
				var on_choices: bool = false
				for to: String in one["to"]:
					for other: String in sheet._spots_for(to):
						on_choices = on_choices or Rect2(menu.position, room.size).intersects(sheet._rect_of(other).grow(12.0))
				check(moved < 1.5 or on_choices, "%s, %s: asked for the other end the slip moves %d" % [id, spot, moved])
				var to: String = str(one["to"][0])
				pick(sheet, sheet._end_of(to))
				check(gap(slip(sheet), sheet._rect_of(sheet._end_of(to))) <= 210.0, "%s, %s to %s: the suggestion lies beside where it ended" % [id, spot, to])
				break
		sheet.free()


## He asks whether he really should where he was told to, and a click on nothing throws nothing away.
func test_a_click_beside_it() -> void:
	var h: GameHost = on_phone("florist")
	ask_all(h)
	var sheet: CallSheet = sheet_for(h)
	sheet._make_wish({"kind": "cable", "from": "f_till", "to": "f_box/lan3"})
	var at: Vector2 = sheet.scrap._rest
	sheet._on_clicked("")
	check(sheet.scrap.visible and not sheet._wish.is_empty(), "a click on nothing leaves the suggestion where it is")
	sheet.mouse_at = Vector2(900, 500)
	sheet._wish = sheet._wish.duplicate()
	sheet._show_wish_scrap(true)
	equal(sheet.scrap._rest, at, "and his question lies in the same place")
	sheet.free()


## What is mended is not asked about any more.
func test_no_question_outlives_what_it_is_about() -> void:
	var h: GameHost = on_phone("two")
	var asks: Callable = func() -> Array: return (call_of(h)["customer_asks"] as Array).map(func(one: Dictionary) -> String: return str(one["what"]))
	check((asks.call() as Array).has("petrol_now"), "before anybody has been there both are asked about")
	tell(h, ["pack", "s8", ""])
	tell(h, ["go", "petrol", ""])
	equal(asks.call(), ["bakery_now", "bakery_looks", "bakery_box", "bakery_pay", "need"], "it works at the petrol station")
	check(not bool(h.submit(AskZebCommand.new("customer", "petrol_now", ""))["ok"]), "nor can it be asked")
	for step: Array in [["go", "bakery", ""], ["box", "s8", "bun_old"], ["address", "bun_oven", "bun_print"]]:
		tell(h, step)
	check((asks.call() as Array).has("bakery_now"), "half of it is mended there")
	tell(h, ["address", "bun_shop", "bun_print"])
	equal(asks.call(), [], "and now it works at both, so there is nothing more to ask")


## Half of it was mended, so something did happen.
func test_half_a_mend_is_something() -> void:
	var h: GameHost = on_phone("two")
	for step: Array in [["pack", "s8", ""], ["go", "bakery", ""], ["box", "s8", "bun_old"]]:
		tell(h, step)
	var text: String = str(tell(h, ["address", "bun_oven", "bun_print"])["text"])
	check(not text.contains("nothing else happened") and not text.contains("tried everything again") and text.contains("the computer by the ovens reaches the printer now"), "he says what it did: " + text)
	var shown: Array = (call_of(h)["drawing"]["things"] as Array).filter(func(one: Dictionary) -> bool: return one["id"] == "bun_print")
	check(str(shown[0]["address"]["text"]) != "", "the address he copied from stands by the printer")
	# What changes nothing is still said to change nothing.
	text = str(tell(h, ["restart", "bun_s8", ""])["text"])
	check(not text.contains("reaches the printer now"), "and that is said once: " + text)


## Where he is sent stands in what Jocke says, and after the first call he does not explain the telephone again.
func test_what_jocke_says_when_it_rings() -> void:
	var isp: Dictionary = Firm._read_json("res://data/isp.json")
	var said: Dictionary = {}
	for id: String in Zeb.order():
		var h: GameHost = written()
		does(h, SettleZebCommand.new("both"))
		for earlier: String in Zeb.order():
			until(h, func() -> bool: return bool(z(h)["rings"]))
			if earlier == id:
				break
			does(h, AnswerZebCommand.new())
			solve(h, WAYS[earlier][0])
			does(h, HangUpZebCommand.new("done"))
		said[id] = SiteLines.step(h.get_state(), isp, "zeb_rings", "say") + " " + SiteLines.step(h.get_state(), isp, "zeb_rings", "ask")
	check(str(said["two"]).contains("from the petrol station and the bakery."), "both places have a name: " + str(said["two"]))
	for id: String in said:
		equal(str(said[id]).contains("ask him before you tell him"), id == "florist", id + ": how it is done is explained once")


## No two calls end with the same words, however many tries it took.
func test_every_call_has_an_end_of_its_own() -> void:
	for how: String in ["first", "few", "many", "bill", "bill_most", "bill_quick"]:
		var words: Array = Zeb.file()["ends"][how]
		equal(words.size(), Zeb.all_order().size(), how + ": one for each")
		for i: int in words.size():
			equal(words.find(words[i]), i, how + ": not the same twice")


## The box stands at the bakery, and the bakery pays for it. The hours agreed and the hours worked are told apart.
func test_the_cash_book() -> void:
	var h: GameHost = on_phone("two")
	solve(h, WAYS["two"][2])
	does(h, HangUpZebCommand.new("done"))
	for day: int in 40:
		does(h, EndDayCommand.new(h._sim.firm.day + 1))
	var book: Array = (firm(h)["book"] as Array).map(func(line: Dictionary) -> String: return str(line["text"]))
	check(book.has("Tallnet S8, used at Lundins Bageri"), "the box is used at one place: %s" % [book.slice(-14)])
	check(book.any(func(line: String) -> bool: return line.begins_with("Frids Trafikskola, Zeb, ") and line.ends_with(" h as agreed")), "what was agreed")
	for line: Dictionary in firm(h)["book"]:
		check(line["amount"] is int or float(line["amount"]) == roundf(float(line["amount"])), "whole kronor: %s" % [line])


## The mail of Midsummer Eve knows what evening it is.
func test_midsummer() -> void:
	var zeb: Zeb = written()._sim.firm.zeb
	for day: int in range(zeb.asked[-1] - 400, zeb.asked[-1] + 400):
		zeb.asked = [day]
		var eve: Dictionary = GameDate.of(day - 1)
		var is_it: bool = int(eve["month"]) == 6 and int(eve["day"]) >= 19 and int(eve["day"]) <= 25 and int(eve["weekday"]) == 4
		equal(str(Zeb.mail(zeb)["lines"]).contains("midsummer"), is_it, str(eve["text"]))
