extends "res://tests/walk_office.gd"
## How we do it, in the real game: the paper on the desk, the drawings, the pages of a router and a switch at one of the homes, and the game
## left and loaded in the middle. It begins from a save that tests/make_standard_save.gd has written.
##
##   godot --path . --script res://tests/walk_standard.gd -- <folder for screenshots> 1920x1080 <part> from=<save>
##
## "paper"       the paper, somebody sent with it, and the pages and cables at the second home
## "lindvreten"  the third home by hand until everything on the list is ticked

const ONE := "sippbacken"
const THREE := "lindvreten"
const TWO := "krakvilan"


func _run() -> void:
	await wait(0.3)
	await stop_game()
	process_frame.connect(func() -> void: could_not_save = could_not_save or SaveFile.last_error != "")
	for word: String in OS.get_cmdline_user_args():
		if word.begins_with("from="):
			DirAccess.copy_absolute(word.trim_prefix("from="), SAVE)
	shot_number = 1
	await start_game()
	await wait(2.5)
	await call("_walk_" + mode)
	check("every save on the way was written", not could_not_save, SaveFile.last_error)
	print("WALK_STANDARD %s passed=%d failed=%d" % [mode, passed, failed])
	await stop_game()
	DirAccess.remove_absolute(GameSettings.path)
	clean_up()
	quit(1 if failed > 0 else 0)


func how() -> Dictionary:
	return state()["firm"]["standard"]


func home(id: String) -> Dictionary:
	return (how()["places"] as Array).filter(func(one: Dictionary) -> bool: return str(one["id"]) == id)[0]


func play() -> Object:
	return (place() as OfficePlay).get("how") as Object


func page() -> Sheet:
	return play().get("sheet") as Sheet


func paper() -> Control:
	return page().get("paper") as Control


func drawing() -> CallPaper:
	return page().get("drawing") as CallPaper


func strip() -> CallStrip:
	return page().get("strip") as CallStrip


func settle() -> void:
	while strip().has_more() or drawing().is_busy():
		strip().go_further()
		drawing().hurry()
		await process_frame
	await wait(0.3)


func to_the_paper() -> void:
	var desk: Node3D = place().room.get_node("Desk") as Node3D
	await aim("Errand_how", desk.global_basis.orthonormalized() * Vector3(0.05, 0, 0.62))


func button(key: String) -> void:
	var all: Dictionary = page().get("buttons")
	check("there is a button for " + key, all.has(key), str(all.keys()))
	if all.has(key):
		await mouse(centre_of(all[key] as Control))
		await wait(0.3)


func tab(id: String) -> void:
	await mouse(centre_of((page().get("tabs") as Dictionary)[id] as Control))
	await wait(0.2)
	await settle()


func on_drawing(spot: String) -> Vector2:
	return drawing().get_global_transform() * ((drawing().spot(spot)["rect"] as Rect2).position + Vector2(26, 9))


func port_on_drawing(spot: String) -> Vector2:
	return drawing().get_global_transform() * (drawing().spot(spot)["rect"] as Rect2).get_center()


## A line is opened, and one of its three is clicked.
func mark_line(number: int, wanted: String) -> void:
	await mouse(paper().get_global_transform() * ((paper().call("row_rect", number) as Rect2).position + Vector2(300, 30)))
	await mouse(paper().get_global_transform() * (paper().call("choice_rect", number, wanted) as Rect2).get_center())


func card() -> String:
	return str((game.get("_hud") as Object).call("step_text"))


func note() -> String:
	return str((game.get("_hud") as Object).call("facts_text"))


func _walk_paper() -> void:
	await to_the_paper()
	await snap("desk")
	check("prompt: the paper", prompt() == "Look at the paper", prompt())
	await click_world()
	await wait(0.8)
	check("the paper is up", page() != null and page().is_open)
	check("the card is about the paper", card().begins_with("How we do it") and card().contains("each line") and not card().contains("begin"), card())
	await snap("paper")
	await tap(KEY_ESCAPE)
	await wait(0.4)
	check("then the card is about the day again", not card().begins_with("How we do it"), card())
	check("Esc puts it down, and nothing else opens", not page().is_open and not sheet("_pause").is_open and Pointer.is_held())
	await to_the_paper()
	await click_world()
	await wait(0.6)
	var wanted: Array = ["look", "same", "same", "same", "same", "leave"]
	for i: int in wanted.size():
		await mark_line(i, wanted[i])
	await button("write")
	check("paper 1", int(how()["version"]) == 1)
	check("it says what comes next", strip().shown_text().contains("Send Malin") and card().contains("Send Malin"), card())
	await tab(THREE)
	await tab("paper")
	await button("send:" + THREE)
	check("her drawing comes up by itself", str(page().get("shown")) == THREE)
	await settle()
	check("somebody has been there", bool(home(THREE)["been"]) and int(home(THREE)["faults"]) > 0)
	await snap("told")
	var why: String = str(((page().get("buttons") as Dictionary).keys() as Array).filter(func(one: String) -> bool: return one.begins_with("why:")).front())
	await button(why)
	await wait(0.6)
	check("Why opens the trace", sheet("_trace_sheet").is_open)
	var list: ScrollContainer = sheet("_trace_sheet").get("_scroll")
	var tops: Array = (sheet("_trace_sheet").get("_hops") as Control).get_children().map(func(one: Node) -> int: return int((one as Control).position.y))
	check("its list begins with a whole line", list.scroll_vertical == 0 or tops.has(list.scroll_vertical), "%d of %s" % [list.scroll_vertical, tops])
	check("and the card is still about the paper", card().begins_with("How we do it"), card())
	await snap("why")
	await tap(KEY_ESCAPE)
	await wait(0.6)
	check("and Esc leads back to the drawing", page().is_open and page().visible and not sheet("_trace_sheet").is_open and not Pointer.is_held())
	# Left and loaded.
	await tap(KEY_ESCAPE)
	await wait(0.4)
	check("put down again", not page().is_open)
	await stop_game()
	await start_game()
	await wait(2.0)
	check("the paper is still there after loading", int(how()["version"]) == 1 and bool(home(THREE)["been"]))
	await to_the_paper()
	await click_world()
	await wait(0.6)
	await tab(TWO)
	await button("go")
	await settle()
	check("the player is at the second home", str(how()["at"]) == TWO)
	check("the card is about the home", card().contains("Kråkvilan"), card())
	check("the yellow note has what nobody has said there", note().contains("255.255.255.0") and note().contains("203.0.113.1") and note().contains("192.0.2.171") and note().contains("5200"), note())
	await mouse(on_drawing("hb_box"))
	await wait(0.7)
	check("the router's own page", sheet("_router5_sheet").is_open)
	var fields: Array[Node] = sheet("_router5_sheet").find_children("*", "LineEdit", true, false).filter(func(one: Node) -> bool: return (one as LineEdit).is_visible_in_tree())
	await fill(fields[0] as LineEdit, "192.168.10.1")
	await mouse(centre_of(find_button(sheet("_router5_sheet"), "Apply")))
	await wait(0.4)
	check("what is set on the router's page counts at the home", str(state()["devices"]["hb_box"]["lan"]["ip"]) == "192.168.10.1", str(state()["devices"]["hb_box"]["lan"]))
	var stopped: Label = sheet("_router5_sheet").get("_lan_problem")
	check("what stopped by that is said, and inside of the screen", stopped.is_visible_in_tree() and stopped.text.contains("stopped handing out") and stopped.get_global_rect().end.y < root.get_visible_rect().end.y, stopped.text)
	await snap("router")
	var tabs: TabBar = sheet("_router5_sheet").get("_tabs")
	tabs.current_tab = 1
	await wait(0.3)
	await mouse(centre_of(sheet("_router5_sheet").get("_fixed") as Control))
	await wait(0.3)
	var typed: Dictionary = sheet("_router5_sheet").get("_wan")
	check("mask and gateway stand there already", (typed["mask"]["edit"] as LineEdit).text == "255.255.255.0" and (typed["gateway"]["edit"] as LineEdit).text == "203.0.113.1" and (typed["ip"]["edit"] as LineEdit).text == "")
	await fill(typed["ip"]["edit"] as LineEdit, "203.0.113.132")
	await tap(KEY_ENTER)
	await wait(0.4)
	check("and are set with the number on the fibre box", str(state()["devices"]["hb_box"]["wan"]["gateway"]) == "203.0.113.1", str(state()["devices"]["hb_box"]["wan"]))
	check("the card is about the page that is open", card().contains("this page"), card())
	await snap("internet")
	await tap(KEY_ESCAPE)
	await wait(0.6)
	check("back at the drawing from the router", page().is_open and not sheet("_router5_sheet").is_open)
	await mouse(on_drawing("hb_switch"))
	await wait(0.7)
	check("the switch's own page", sheet("_switch_sheet").is_open)
	var numbers: Array[Node] = sheet("_switch_sheet").find_children("*", "LineEdit", true, false).filter(func(one: Node) -> bool: return (one as LineEdit).is_visible_in_tree())
	await fill(numbers[0] as LineEdit, "30")
	await fill(numbers[1] as LineEdit, "Visitors")
	await mouse(centre_of(find_button(sheet("_switch_sheet"), "Add")))
	await wait(0.4)
	await mouse(centre_of(sheet("_switch_sheet").find_child("Port_08", true, false) as Control))
	await wait(0.4)
	check("a network of its own in port 8 of the home's switch", int(state()["devices"]["hb_switch"]["ports"]["8"]["vlan"]) == 30, str(state()["devices"]["hb_switch"]["ports"]["8"]))
	await snap("switch")
	await tap(KEY_ESCAPE)
	await wait(0.6)
	check("back at the drawing from the switch", page().is_open and not sheet("_switch_sheet").is_open)
	await drag(port_on_drawing("hb_switch/6"), port_on_drawing("hb_box/lan2"))
	await settle()
	check("the visitors' cable is moved from the switch to the router", str(state()["devices"]["hb_box"]["ports"]["lan2"]["peer"]) == "hb_air/lan1", str(state()["devices"]["hb_box"]["ports"]["lan2"]))
	await snap("pulled")
	await drag(port_on_drawing("hb_box/lan2"), port_on_drawing("hb_switch/5"))
	await wait(0.3)
	check("two cables are not put in one port", str(state()["devices"]["hb_box"]["ports"]["lan2"]["peer"]) == "hb_air/lan1" and strip().shown_text().contains("a cable in both"), strip().shown_text())
	await snap("taken")
	await drag(port_on_drawing("hb_box/lan2"), drawing().get_global_transform() * Vector2(1440, 480))
	await settle()
	check("pulled out to nowhere, it is loose", str(state()["devices"]["hb_box"]["ports"]["lan2"]["peer"]) == "")
	await drag(port_on_drawing("hb_air/lan1"), port_on_drawing("hb_switch/6"))
	await settle()
	check("and it goes back into the switch", str(state()["devices"]["hb_switch"]["ports"]["6"]["peer"]) == "hb_air/lan1")
	# Put down while the player is there, and taken up again.
	await tap(KEY_ESCAPE)
	await wait(0.4)
	check("it can be put down there", not page().is_open)
	check("and the card says what is not finished, and not that the player is somewhere else", card().contains("Your visit to Kråkvilan isn't over") and not card().contains("You are"), card())
	check("and names the button that ends it", card().contains("\"Back to our office\""), card())
	await to_the_paper()
	await click_world()
	await wait(0.6)
	check("and lies as it was", str(page().get("shown")) == TWO)
	await button("back")
	check("home again", str(how()["at"]) == "")
	await button("go")
	await button("back")
	await tap(KEY_ESCAPE)
	await wait(0.3)
	check("and all is put away", not page().is_open and Pointer.is_held())
	await look(Vector3(1.36, 0, 2.5), Vector3(-0.6, 1.2, -1.2))
	await wait(0.4)
	await snap("room")


## The third home by hand, with nothing but the mouse and the keyboard: every page of the router, and the visitors' cable on the drawing.
func _walk_lindvreten() -> void:
	await to_the_paper()
	await click_world()
	await wait(0.6)
	await tab(THREE)
	await button("go")
	await settle()
	check("the player is at the third home", str(how()["at"]) == THREE and str(page().get("shown")) == THREE)
	await button("why:apart")
	await wait(0.6)
	var open_yet: Label = sheet("_trace_sheet").get("_plain") as Label
	check("what nobody has shut is said to be open, also when the try itself stopped", open_yet.text.contains("same cables") and open_yet.text.contains("stopped this time"), open_yet.text)
	await snap("lind_open")
	await tap(KEY_ESCAPE)
	await wait(0.6)
	await tab(ONE)
	await mouse(on_drawing("ha_switch"))
	check("the first home can be read from here", str(page().get("shown")) == ONE and page().is_open and strip().shown_text().contains("S8V"), strip().shown_text())
	await tab(THREE)
	await tap(KEY_F1)
	await settle()
	check("F1 asks Jocke with the drawing up", str(strip().get("_speaker")) == "Jocke" and strip().shown_text().contains("first cross"), strip().shown_text())
	await snap("lind_jocke")
	await tab(TWO)
	check("another drawing can be read", str(page().get("shown")) == TWO and not (page().get("buttons") as Dictionary).has("go"))
	await tab(THREE)
	await open_box()
	var router: Router5Sheet = sheet("_router5_sheet") as Router5Sheet
	await router_page("Internet")
	await mouse(centre_of(router.get("_fixed") as Control))
	await wait(0.3)
	await fill(edit_of(router.get("_wan") as Dictionary, "ip"), "203.0.113.133")
	await tap(KEY_ENTER)
	await wait(0.4)
	await router_page("Inside")
	await fill(edit_of(router.get("_lan") as Dictionary, "ip"), "192.168.10.1")
	await _press_apply(router, 0)
	if not (router.get("_dhcp_box") as CheckBox).button_pressed:
		await mouse(centre_of(router.get("_dhcp_box") as Control))
	for pair: Array in [["first", "192.168.10.110"], ["last", "192.168.10.200"]]:
		await fill(edit_of(router.get("_dhcp") as Dictionary, pair[0]), pair[1])
	await tap(KEY_ENTER)
	await wait(0.4)
	await router_page("Networks")
	for pair: Array in [["name", "Visitors"], ["ip", "192.168.30.1"], ["mask", "255.255.255.0"]]:
		await fill(edit_of(router.get("_net") as Dictionary, pair[0]), pair[1])
	await mouse(centre_of(((router.get("_net") as Dictionary)["port"]["boxes"] as Dictionary)["lan2"] as Control))
	await mouse(centre_of((router.get("_net") as Dictionary)["dhcp"]["box"] as Control))
	await wait(0.2)
	for pair: Array in [["first", "192.168.30.100"], ["last", "192.168.30.200"]]:
		await fill(edit_of(router.get("_net") as Dictionary, pair[0]), pair[1])
	await mouse(centre_of(router.get("_net_go") as Control))
	await wait(0.4)
	check("the router has a network for visitors on LAN 2", (state()["devices"]["hc_box"]["nets"] as Array).size() == 2, str(state()["devices"]["hc_box"]["nets"]))
	await snap("lind_networks")
	await tap(KEY_ESCAPE)
	await wait(0.6)
	check("back at the drawing", page().is_open and str(page().get("shown")) == THREE)
	await mouse(port_on_drawing("hc_switch/6"))
	await wait(0.2)
	check("the port says whose cable it is, and how to move it", strip().shown_text().contains("visitors' box") and strip().foot_text().contains("Drag from one port"), strip().shown_text())
	await snap("lind_port")
	await drag(port_on_drawing("hc_switch/6"), port_on_drawing("hc_box/lan2"))
	await settle()
	check("the visitors' cable is in LAN 2", str(state()["devices"]["hc_box"]["ports"]["lan2"]["peer"]) == "hc_air/lan1", str(state()["devices"]["hc_box"]["ports"]["lan2"]))
	# Nothing is shut between the two yet.
	await button("why:apart")
	await wait(0.6)
	var first: String = (sheet("_trace_sheet").get("_plain") as Label).text
	check("Why? begins with who got in where", first.begins_with("A visitor's phone gets in to the ") and first.contains("shouldn't"), first)
	await snap("lind_why")
	await tap(KEY_ESCAPE)
	await wait(0.6)
	await open_box()
	await router_page("Networks")
	await mouse(centre_of(router.reach_box(2, 1)))
	await wait(0.4)
	await router_page("From outside")
	for pair: Array in [["from", "192.0.2.171"], ["port", "5200"], ["to_ip", "192.168.10.50"]]:
		await fill(edit_of(router.get("_rule") as Dictionary, pair[0]), pair[1])
	await mouse(centre_of(router.get("_rule_go") as Control))
	await wait(0.4)
	await snap("lind_rule")
	await tap(KEY_ESCAPE)
	await wait(0.6)
	await settle()
	check("everything on the list is ticked", bool(home(THREE)["works"]), str((home(THREE)["checks"] as Array).filter(func(one: Dictionary) -> bool: return not bool(one["ok"])).map(func(one: Dictionary) -> String: return str(one["id"]))))
	await tap(KEY_F1)
	await settle()
	check("and Jocke says so, with nothing more to click under it", strip().shown_text().contains("Back to our office") and strip().foot_text() == "", strip().shown_text() + strip().foot_text())
	await snap("lind_done")
	await button("back")
	await settle()
	check("home again, and it works", str(how()["at"]) == "" and bool(home(THREE)["works"]))
	await snap("lind_home")
	await tap(KEY_ESCAPE)
	await wait(0.4)
	check("all is put away", not page().is_open and Pointer.is_held())


func open_box() -> void:
	await mouse(on_drawing("hc_box"))
	await wait(0.7)
	check("the router's own page is up", sheet("_router5_sheet").is_open)


## One of the router's pages, by the name on its tab.
func router_page(title: String) -> void:
	var tabs: TabBar = sheet("_router5_sheet").get("_tabs")
	for i: int in tabs.tab_count:
		if tabs.get_tab_title(i) == title:
			await mouse(tabs.get_global_transform() * tabs.get_tab_rect(i).get_center())
			await wait(0.3)
			check("the page " + title, tabs.current_tab == i)
			return
	check("there is a page " + title, false)


func drag(from: Vector2, to: Vector2) -> void:
	var a: Vector2 = root.get_final_transform() * from
	var b: Vector2 = root.get_final_transform() * to
	for i: int in 10:
		var motion := InputEventMouseMotion.new()
		motion.position = a if i == 0 else a.lerp(b, float(i) / 9.0)
		motion.global_position = motion.position
		motion.button_mask = MOUSE_BUTTON_MASK_LEFT if i > 0 else 0 as MouseButtonMask
		Input.parse_input_event(motion)
		await process_frame
		if i == 0 or i == 9:
			var press_event := InputEventMouseButton.new()
			press_event.button_index = MOUSE_BUTTON_LEFT
			press_event.pressed = i == 0
			press_event.position = motion.position
			press_event.global_position = motion.position
			Input.parse_input_event(press_event)
			await process_frame
