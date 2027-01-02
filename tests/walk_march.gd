extends "res://tests/walk_spring.gd"
## The two Mondays in March with mouse and keyboard, in the real room.
##
##   godot --path . --script res://tests/walk_march.gd -- <folder for pictures> 1920x1080 <part>
##
## first    the first Monday: the desk, the form, the post, Zeb and the paper, the phone, and what hangs on the wall afterwards
## noon     a week later with nothing changed: three calls, the page with the way they come, one home first and then the others, and why
## early    the letter read in time: both addresses on the paper, the Monday it is quiet, the form, and the old address taken off
## ours     no Zeb: somebody of ours is sent on the phone, and the player changes the line on the whole paper while they wait
## hand     the wrong number, a number that isn't one, each home by hand, and the evening is over

const MARCH := "res://tests/case_march.gd"


func _run() -> void:
	if DisplayServer.get_name() == "headless":
		Engine.time_scale = 2.0
	await wait(0.3)
	await stop_game()
	_case = (load(MARCH) as GDScript).new()
	await call("_part_" + mode)
	print("WALK_MARCH %s, passed=%d failed=%d" % [mode, passed, failed])
	if game != null:
		await stop_game()
	DirAccess.remove_absolute(GameSettings.path)
	clean_up()
	quit(1 if failed > 0 else 0)


func its() -> Dictionary:
	return spring()["march"]


func march() -> MarchPlay:
	return (play() as OfficePlay).march


func paper() -> MarchSheet:
	return march().sheet


func _press_on(key: String) -> void:
	await wait(0.35)
	var button: Button = paper().buttons.get(key) as Button
	check("there is a button for %s" % key, is_instance_valid(button) and button.is_visible_in_tree(), str(paper().buttons.keys()))
	if is_instance_valid(button) and button.is_visible_in_tree():
		print("        [%s]" % button.text)
		await mouse(centre_of(button))
	await wait(0.6)


func _fill(field: LineEdit, text: String) -> void:
	await mouse(centre_of(field))
	await wait(0.1)
	field.select_all()
	if text == "":
		field.clear()
	else:
		await type(text)
	await wait(0.15)
	check("%s stands there" % text, field.text == text, field.text)


## One of the papers up to the eyes and back.
func _look_at(which: String, from: Vector3, wanted: String, picture: String) -> void:
	await _click_thing("thing", which, from, wanted)
	await _in_the_hand(which)
	await snap(picture)
	await click_world()
	await _is_down()


func _paper_spot() -> Interactable:
	for spot: Interactable in play().call("_spots", "how_paper") as Array[Interactable]:
		if spot.enabled and spot.is_visible_in_tree():
			return spot
	return null


## Somebody who calls is only answered.
func _call_up(who: String, from: Vector3, picture: String = "") -> void:
	if str(its()["rings"]) == "":
		await super(who, from, picture)
		return
	await _use_kind("phone", spot_phone().target, from, "Answer")
	check("%s answers" % who, await until(func() -> bool: return talk().is_open, 3.0))


func _open_paper(picture: String = "") -> void:
	var spot: Interactable = _paper_spot()
	await look(Vector3(0.95, 0, 2.99) if spot.target == "how_wall" else at_desk(-0.45, 0, 0.85), spot.global_position)
	await wait(0.3)
	check("the paper: " + prompt(), game.call("_look_target") == spot, _sees())
	await click_world()
	await wait(0.8)
	if picture != "":
		await snap(picture)


func _shut(sheet: Sheet) -> void:
	await mouse(centre_of(sheet.get("_close_button") as Control))
	await wait(0.5)


func _answer(picture: String = "") -> void:
	var who: String = its()["rings"]
	await _call_up(who, at_desk(0.3, 0, 0.80))
	await wait(0.6)
	print("        %s: %s" % [who, await hear_out()])
	if who == "lindvreten":
		check("a text message is put away, not hung up", talk()._leave.text == "Put the phone away", talk()._leave.text)
	if picture != "":
		await snap(picture)
	if talk().is_open:
		await end_talk()
	await wait(1.0)


## The first Monday, in a firm that wrote its paper in February and has it on the wall. `lines` are those of the last paper that are not as they should be.
func _after_february(who: String, lines: Dictionary = {}, zeb: bool = true) -> GameHost:
	var paper_says: Dictionary = (_case.get("BEST") as Dictionary).merged(lines, true)
	return _case.call("to_the_first", _case.call("after_february", who, "plain", paper_says, zeb)) as GameHost


func _part_first() -> void:
	await _begin(_after_february("malin", {"inside": "same"}))
	_where_we_are("the first Monday")
	_tag("the form")
	await look(at_desk(0.35, 0, 1.15), at_desk(0.30, 0.74, 0.05))
	await wait(0.5)
	await snap("desk")
	await look(at_desk(0.2, 0, 1.2), at_desk(-1.16, 0.95, 0.47))
	await wait(0.5)
	await snap("zeb")
	await _click_thing("thing", "march_zeb", at_desk(-0.15, 0, 1.15), "Talk to Zeb")
	await _hear_zeb()
	await _click_thing("thing", "march_form", at_desk(0.5, 0, 0.8), "Read Zeb")
	check("the form is up", await until(func() -> bool: return march().form_sheet.is_open, 2.0))
	await wait(0.5)
	await _on_paper(march().form_sheet, "the form")
	await snap("form")
	await mouse(centre_of(march().form_sheet.buttons["malin"] as Control))
	await wait(0.5)
	await snap("form_signed")
	check("Malin's name is on it", str(its()["form"]) == "malin")
	check("it is put away", await until(func() -> bool: return not march().form_sheet.is_open, 3.0))
	_where_we_are("the form has a name")
	await _look_at("march_tyres", at_desk(0.72, 0, 0.72), "Read the leaflet", "tyres")
	await _look_at("march_bill", at_desk(0.72, 0, 0.72), "Read the bill", "bill")
	await _click_thing("thing", "march", at_desk(0.72, 0, 0.75), "Pick up the letter")
	await _in_the_hand("the envelope")
	await snap("envelope")
	await click_world()
	check("it is read", await until(func() -> bool: return bool(its()["letter_read"]) and desk().hand.is_up() and str(desk().get("_doing")) == "reading", 4.0))
	await wait(0.6)
	await snap("letter")
	await click_world()
	await _is_down()
	await wait(0.8)
	await look(Vector3(0.7, 0, 2.7), Vector3(2.08, 1.45, 3.0))
	await wait(0.4)
	await snap("pinned")
	await _look_at("march", Vector3(1.0, 0, 3.0), "Read the letter from Trygglarm", "letter_again")
	_tag("Zeb")
	await _click_thing("thing", "march_zeb", at_desk(-0.15, 0, 1.15), "Talk to Zeb")
	await wait(0.6)
	await hear_out()
	await snap("send")
	await say("send_")
	if talk().is_open:
		await end_talk()
	await wait(0.8)
	check("he has gone", march().get("_zeb") == null)
	_where_we_are("Zeb has gone with the paper")
	await _call_up("march_zeb", at_desk(0.3, 0, 0.80))
	await wait(0.6)
	print("        ", await hear_out())
	await snap("he_calls")
	print("        ", await say("me"))
	await snap("he_suggests")
	print("        ", await say("his"))
	if talk().is_open:
		await end_talk()
	_where_we_are("he has had his answer")
	check("the line is changed, and it works there", str(its()["zeb"]["answer"]) == "his" and bool(its()["zeb"]["well"]))
	await wait(0.8)
	await look(Vector3(0.7, 0, 2.7), Vector3(2.08, 1.40, 3.0))
	await wait(0.4)
	await snap("wall")
	await _look_at("march_changes", Vector3(1.0, 0, 2.9), "Read what has been", "changes")
	await _saved_here()
	await look(Vector3(0.7, 0, 2.7), Vector3(2.08, 1.40, 3.0))
	await wait(0.4)
	await snap("wall_after_load")
	check("both hang there after a load", spot_of("thing", "march") != null and spot_of("thing", "march_changes") != null)


func _hear_zeb() -> void:
	await wait(0.6)
	print("        ", await hear_out())
	if talk().is_open:
		await end_talk()
	await wait(0.4)


func _second(h: GameHost) -> GameHost:
	_case.call("until_march", h, "change")
	return h


func _part_noon() -> void:
	await _begin(_second(_after_february("malin")))
	_where_we_are("one minute past twelve")
	await snap("noon")
	await _answer("inger")
	await _answer("ragnhild")
	await _answer("tage")
	_where_we_are("all three have called")
	_tag("the paper")
	await _open_paper("three_beep")
	await _on_paper(paper(), "the page with the number")
	await _press_on("why_krakvilan")
	check("the way they come is shown", (game.get("_trace_sheet") as Sheet).is_open)
	await snap("how_far")
	await _shut(game.get("_trace_sheet") as Sheet)
	check("and then the page again", await until(func() -> bool: return paper().is_open, 2.0))
	await _press_on("home_krakvilan")
	await _fill(paper().first, "198.51.100.77")
	await snap("typed")
	await _press_on("one_first")
	await snap("one_has_it")
	_where_we_are("one of them has it")
	await _press_on("wait")
	await snap("one_is_quiet")
	check("quiet in that one, and not in the others", (its()["off_since"] as Dictionary).size() == 2, str(its()["off_since"]))
	await _press_on("rest")
	await snap("all_quiet")
	check("all quiet", (its()["off_since"] as Dictionary).is_empty())
	var why: Button = (paper().get("_whys") as Node).get_child(0) as Button
	await mouse(centre_of(why))
	await wait(0.3)
	await snap("why")
	await _press_on("write")
	check("it stands on the wall", str((its()["changes"] as Array)[0]["text"]) == why.text if is_instance_valid(why) else not bool(its()["needs_why"]))
	await _shut(paper())
	_where_we_are("only the form is left")
	await _click_thing("thing", "march_form", at_desk(0.5, 0, 0.8), "Read Zeb")
	await wait(0.6)
	await snap("friday")
	await mouse(centre_of(march().form_sheet.buttons["player"] as Control))
	await wait(0.6)
	await snap("friday_signed")
	await wait(1.4)
	_where_we_are("the day is done")
	await look(Vector3(0.7, 0, 2.7), Vector3(2.08, 1.40, 3.0))
	await wait(0.4)
	await snap("wall")
	await _saved_here()
	_where_we_are("after a load")


## Friday 20 March: Zeb's last day of the three weeks, with the weeks that nobody has signed.
func _part_last() -> void:
	var h: GameHost = _second(_after_february("malin"))
	_case.call("roll", h, "all", h.get_state()["firm"]["spring"]["march"]["sites"])
	h._sim.firm.spring.phone = {}
	while h._sim.firm.day < GameDate.day_of(2009, 3, 20):
		h.submit(EndDayCommand.new(h._sim.firm.day + 1))
	_case.call("at_our_desk", h)
	await _begin(h)
	_where_we_are("the last Friday")
	await look(at_desk(0.2, 0, 1.2), at_desk(-1.16, 0.95, 0.47))
	await wait(0.5)
	await snap("zeb")
	await _click_thing("thing", "march_form", at_desk(0.5, 0, 0.8), "Read Zeb")
	await wait(0.6)
	await snap("form")
	await mouse(centre_of(march().form_sheet.buttons["player"] as Control))
	await wait(0.6)
	await snap("form_signed")
	await wait(1.4)
	check("all the weeks are signed", int(its()["signed"]) == March.ALL_SIGNED, str(its()["signed"]))
	_where_we_are("they are signed")


func _part_early() -> void:
	var h: GameHost = _after_february("malin")
	h.submit(ReadLetterCommand.new("march"))
	await _begin(h)
	await _open_paper("before_it_moves")
	await _fill(paper().second, "198.51.100.77")
	await _press_on("all")
	await snap("both")
	check("nobody says anything: nothing has stopped", (its()["off_since"] as Dictionary).is_empty())
	await _shut(paper())
	await stop_game()
	var file: GameHost = _case.call("host") as GameHost
	check("it is saved", file.load_save(SaveFile.read(SAVE)))
	await _begin(_second(file))
	_where_we_are("quiet on the second Monday")
	await snap("quiet_monday")
	check("nothing beeps", (its()["off_since"] as Dictionary).is_empty())
	await _click_thing("thing", "march_form", at_desk(0.5, 0, 0.8), "Read Zeb")
	await wait(0.6)
	await mouse(centre_of(march().form_sheet.buttons["player"] as Control))
	await wait(2.0)
	_where_we_are("signed")
	await _open_paper()
	await _fill(paper().first, "198.51.100.77")
	await _fill(paper().second, "")
	await _press_on("all")
	await snap("only_the_new")
	await _fill(paper().why, "They moved on 9 March")
	await _press_on("write")
	await snap("written")
	await _press_on_whole()
	_where_we_are("done")


## From the line to the whole paper, and back out.
func _press_on_whole() -> void:
	var whole: Button = (paper().get("_header_buttons") as Node).get_child(0) as Button
	await mouse(centre_of(whole))
	await wait(0.8)
	var how: Sheet = (play() as OfficePlay).how.sheet
	check("the whole paper lies there", how != null and how.is_open)
	await snap("whole_paper")
	how.close_sheet()
	await wait(0.4)


func _part_ours() -> void:
	await _begin(_after_february("dragan", {"outside": "same"}, false))
	_where_we_are("no Zeb")
	await snap("desk")
	await _call_up("march_ours", at_desk(0.3, 0, 0.80))
	await wait(0.6)
	print("        ", await hear_out())
	await snap("sends")
	print("        ", await say("send"))
	if talk().is_open:
		await end_talk()
	await wait(1.2)
	_where_we_are("on the way")
	await _call_up("march_ours", at_desk(0.3, 0, 0.80))
	await wait(0.6)
	print("        ", await hear_out())
	print("        ", await say("somebody"))
	await snap("own")
	print("        ", await say("own"))
	if talk().is_open:
		await end_talk()
	await wait(1.0)
	_where_we_are("the line is changed by the player")
	_tag("the paper")
	await _open_paper("whole")
	var how: Sheet = (play() as OfficePlay).how.sheet
	check("the whole paper, for the line", how != null and how.is_open)
	check("it says who waits for which line", how.call("_about_the_paper")[0].contains("line 1"), str(how.call("_about_the_paper")))
	(how.get("paper") as Object).call("choose", "outside", "look")
	await wait(0.8)
	await snap("changed")
	var version: int = _host_version()
	var write: Button = (how.get("buttons") as Dictionary).get("write") as Button
	check("it can be written out, although every home works", is_instance_valid(write) and write.is_visible_in_tree() and not write.disabled)
	if is_instance_valid(write):
		await mouse(centre_of(write))
	await wait(0.8)
	await snap("written_out")
	check("it is written down, and that was the answer", _host_version() >= version and str(its()["zeb"]["answer"]) == "own", str(its()["zeb"]))
	how.close_sheet()
	await wait(0.6)
	await look(Vector3(0.7, 0, 2.7), Vector3(2.08, 1.45, 3.0))
	await wait(0.4)
	await snap("wall")
	_where_we_are("done")


func _host_version() -> int:
	return int(firm()["standard"]["version"])


func _part_hand() -> void:
	await _begin(_second(_after_february("malin")))
	for i: int in 3:
		await _answer()
	await _click_thing("thing", "march_zeb", at_desk(-0.15, 0, 1.15), "Talk to Zeb")
	await _hear_zeb()
	await _open_paper()
	await _fill(paper().first, "198.51.100")
	await _press_on("player")
	check("that is no address", (paper().get("_problem") as Label).text != "")
	await snap("no_address")
	await _fill(paper().first, "198.15.100.77")
	await _press_on("player")
	await snap("wrong_number")
	check("it still beeps there", (its()["off_since"] as Dictionary).has(paper().on))
	await _fill(paper().first, "198.51.100.77")
	await _press_on("home_krakvilan")
	await _press_on("ours")
	await _press_on("home_lindvreten")
	await _press_on("zeb")
	await snap("both_on_the_way")
	check("Zeb has left", march().get("_zeb") == null or march().call("_is_out"))
	await _press_on("wait")
	await _press_on("wait")
	await _press_on("home_sippbacken")
	await _press_on("player")
	await snap("all_by_hand")
	check("all quiet", (its()["off_since"] as Dictionary).is_empty())
	await _shut(paper())
	_where_we_are("by hand")
