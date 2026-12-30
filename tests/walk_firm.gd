extends "res://tests/play_through.gd"
## Plays the firm with five customers in four short parts that can run side by side. Each
## starts from a garage where the earlier customers have been set up through the host.
##
##   godot --path . --script res://tests/walk_firm.gd -- <folder for screenshots> 1920x1080 <gittan|net|tomas|move>

const START: Dictionary = {"gittan": "micke", "net": "zeb", "tomas": "zeb", "move": "ingegerd"}
var help: RefCounted

var could_not_save: bool = false


func _run() -> void:
	await wait(0.3)
	await stop_game()
	help = (load("res://tests/case_firm.gd") as GDScript).new()
	var saved: Dictionary
	if mode == "gittan":
		# A garage that was really played to Micke's payment, on the plan with a changing address.
		saved = SaveFile.migrate(JSON.parse_string(FileAccess.get_file_as_string("res://tests/saves/v2_paid.json")) as Dictionary)
	else:
		var garage: GameHost = help.call("at", START[mode])
		if mode == "tomas":
			# The two networks are done, in another way than Jocke suggests.
			help.call("new_boxes", garage)
			help.call("office_apart", garage)
		saved = garage.to_save()
		# Played through the host without the first evening, which the guide wants done.
		saved["jobs"] = [true, true, true]
		saved["firm"]["online"] = [true, true, true, true]
		(saved["firm"]["seen"] as Array).append_array(["micke_mail", "router_full", "no_nat", "ping_out", "no_dns", "mail_reply_15"])
	process_frame.connect(func() -> void: could_not_save = could_not_save or SaveFile.last_error != "")
	check("the garage before this part can be saved", SaveFile.write(saved, SAVE))
	shot_number = 1
	await start_game()
	match mode:
		"gittan":
			await _walk_gittan()
		"net":
			await _walk_net()
		"tomas":
			await _walk_tomas()
		"move":
			await _walk_move()
	check("every save on the way was written", not could_not_save, SaveFile.last_error)
	print("WALK_FIRM %s passed=%d failed=%d" % [mode, passed, failed])
	await stop_game()
	DirAccess.remove_absolute(GameSettings.path)
	clean_up()
	quit(1 if failed > 0 else 0)


func pc() -> Control:
	return ((game.get("_monitors") as Dictionary)["pc1"] as MonitorScreen).screen as Control


func ask_text(who: String) -> String:
	return str((game.get("_letters") as Dictionary)[who]["try"])


func open_window(name_in_bar: String) -> void:
	if str(pc().get("_active")) != name_in_bar:
		await screen_click("pc1", centre_of((pc().get("_tasks") as Dictionary)[name_in_bar] as Control))
	await wait(0.3)


## The newest mail that starts with this id, opened by clicking its row.
func open_mail(id: String) -> void:
	await open_window("mail")
	var mails: Array = pc().get("_mails")
	var at: int = -1
	for i: int in mails.size():
		if str((mails[i] as Dictionary)["id"]).begins_with(id):
			at = i
	check("there is a mail " + id, at >= 0)
	if at < 0:
		return
	var rows: Array = (pc().get("_mail_rows") as Node).get_children()
	await screen_click("pc1", centre_of(rows[at] as Control))
	await wait(0.3)
	check("the click opens it", int(pc().get("_mail_at")) == at)


## Say yes to them, and see that only then they can be asked to try.
func answer(who: String) -> void:
	await expect_step(who + "_answer", {"gittan": "what it costs", "zeb": "one port", "tomas": "a price and a date", "ingegerd": "for his aunt"}[who])
	await sit("pc1")
	await open_mail(who)
	var texts: Array = (pc().get("_mail_actions") as Array).filter(func(button: Button) -> bool: return button.is_visible_in_tree()).map(func(button: Button) -> String: return button.text)
	check("the answer is the only button", texts == ["Send this answer"], str(texts))
	await snap(who + "_answer")
	await screen_press("pc1", "Send this answer")
	await wait(0.6)
	check("they are answered", int(customer(who)["answered_day"]) == int(firm()["day"]), str(customer(who)["answered_day"]))
	await open_mail(who + "_answered")
	await snap(who + "_answered")


func days_until(condition: Callable) -> void:
	while not bool(condition.call()) and int(firm()["day"]) < 200:
		_host().submit(EndDayCommand.new(-1))
		await wait(0.1)  # the garage has to see the new day before it can say what is next
	# Going home clears what was being said. This way of passing the days has to do it itself.
	(game.get("_hud") as Node).call("clear_speech")
	await wait(0.6)


func customer(id: String) -> Dictionary:
	return firm()["customers"][id] as Dictionary


func make_machine(who: String, shown: String, ip: String) -> void:
	await open_window("server")
	var window: Control = pc().get("_server") as Control
	if str(window.get("_connected_ip")) == "":
		await screen_edit(window.get("_address") as LineEdit, str(device("server")["ports"]["eth0"]["ip"]))
		await screen_press("pc1", "Connect")
		await wait(0.6)
	await screen_press("pc1", "New machine")
	await wait(0.3)
	await screen_click("pc1", centre_of(window.get("_for") as Control))
	await wait(0.2)
	await snap(who + "_for_list")
	for row: Button in (window.get("_for") as Object).get("_rows"):
		if row.text.strip_edges().trim_prefix("> ") == shown:
			await screen_click("pc1", centre_of(row))
			break
	await wait(0.2)
	check("the machine is for " + shown, str(window.get("_customer")) == who, str(window.get("_customer")))
	var edits: Dictionary = window.get("_edits") as Dictionary
	for pair: Array in [["name", who], ["ip", ip], ["mask", "255.255.255.0"], ["gateway", "192.168.1.1"]]:
		await screen_edit(edits[pair[0]] as LineEdit, pair[1])
	for key_name: String in ["memory", "disk"]:
		var slider: HSlider = (window.get("_sliders") as Dictionary)[key_name]
		var presses: int = 0
		while slider.value < float(customer(who)[key_name]) and presses < 80:
			await screen_click("pc1", centre_of(((window.get("_slider_steps") as Dictionary)[key_name] as Array)[1] as Button))
			presses += 1
	await snap(who + "_machine")
	await screen_press("pc1", "Make it")
	await wait(0.4)
	await screen_press("pc1", "Start")
	await wait(0.4)
	var made: Dictionary = Guide.machine_of(state(), who)
	check("their machine runs", not made.is_empty() and bool(made["on"]), str(made))


## A new rule, or a copy of the rule `copy_of` with only the given fields changed.
func add_rule(fields: Dictionary, second: bool, copy_of: int = -1) -> void:
	var s: Sheet = sheet("_router5_sheet")
	if copy_of >= 0:
		await mouse(centre_of(s.call("row_button", copy_of, "Copy") as Control))
		await wait(0.3)
	var form: Dictionary = s.get("_rule")
	if (form["outside"]["boxes"][2] as Control).is_visible_in_tree():
		await mouse(centre_of(form["outside"]["boxes"][2 if second else 1] as Control))
	for key_name: String in fields:
		await fill(edit_of(form, key_name), str(fields[key_name]))
	var before: int = (device("router5")["rules"] as Array).size()
	await mouse(centre_of(s.get("_rule_go") as Control))
	await wait(0.6)
	check("the rule is there", (device("router5")["rules"] as Array).size() == before + 1, str(device("router5")["rules"]))


func rule_id(port_number: int) -> int:
	for rule: Dictionary in device("router5")["rules"]:
		if int(rule["port"]) == port_number:
			return int(rule["id"])
	return -1


func send_invoice(who: String) -> void:
	await until(func() -> bool: return step() == who + "_invoice", 5.0)
	check("the step is the invoice", step() == who + "_invoice", step())
	await use_thing("InvoicePad", BENCH_FROM, "Fill in a blank invoice", "_invoice_sheet")
	await wait(0.4)
	await snap(who + "_invoice")
	if who == "tomas":
		await fill(sheet("_invoice_sheet").get("_note") as LineEdit, "copy")
	await mouse(centre_of(button_starting(sheet("_invoice_sheet"), "Post")))
	await wait(0.5)
	await snap(who + "_posted")
	check("the invoice is posted", str(customer(who)["state"]) == "invoiced", str(customer(who)["state"]))
	if sheet("_invoice_sheet").is_open:
		await esc_closes("_invoice_sheet")
	check("the blank invoices are put away", not (game.find_child("InvoicePad", true, false) as Node3D).visible)


# ---------------------------------------------------------------------------

func _walk_gittan() -> void:
	print("== after Micke")
	await wait(2.5)
	check("the loaded garage says who is next", step() in ["first_done", "next_customer"], step())
	print("== the ISP moves the address")
	var card: String = await go_home("Go home", "address_card")
	check("the card says that Micke has written", card.contains("Micke has written"), card)
	await expect_step("address_moved", "Micke")
	check("he does not say what is in it", not said().contains("our address") and not said().contains("Our address"), said())
	await sit("pc1")
	await open_mail("micke_trouble")
	await snap("micke_site_is_gone")
	await expect_said("read, and Jocke knows what it is", "Our address is", 18.0)
	var now_ip: String = str(device("router5")["wan"]["ip"])
	await mouse_on_screen_button(now_ip)
	await wait(0.4)
	await screen_press("pc1", ask_text("micke"))
	await wait(0.8)
	check("Micke is in again", last_code() == "OK" and (customer("micke")["trouble"] as Dictionary).is_empty(), last_code())
	await stand()
	print("== Gittan")
	await days_until(func() -> bool: return str(customer("gittan")["state"]) == "asked")
	await expect_step("gittan_read", "isn't from Micke")
	await sit("pc1")
	await open_mail("gittan")
	await snap("gittan_mail")
	check("reading it is noted", (firm()["seen"] as Dictionary).has("mail_gittan"))
	await stand()
	await answer("gittan")
	await screen_press("pc1", ask_text("gittan"))
	await wait(0.8)
	check("she cannot get in yet", last_code() != "OK" and str(customer("gittan")["state"]) == "asked", last_code())
	await screen_press("pc1", "Why?")
	await wait(0.5)
	check("Why? opens the trace", sheet("_trace_sheet").is_open)
	await snap("gittan_trace")
	await esc_closes("_trace_sheet")
	await stand()
	await expect_step("gittan_plan", "Changing plan costs")
	_host().submit(ChangePlanCommand.new("foretag"))
	_host().submit(EndDayCommand.new(-1))
	await wait(1.0)
	await expect_step("address_stays", "has picked it up by itself")
	await sit("pc1")
	await open_mail("micke")  # the last thing Micke wrote has the button
	await snap("micke_new_address")
	await mouse_on_screen_button("203.0.113.58")
	await wait(0.9)  # a second click right after the first is taken for the same one
	check("Micke has the address that stays", str(customer("micke")["name_ip"]) == "203.0.113.58", str(customer("micke")["name_ip"]))
	await stand()
	await expect_step("gittan_address", "60 kronor a month")
	await use_thing("Leaflet", BENCH_FROM, "Read the leaflet from Gästrike Stadsnät", "_isp_sheet")
	await snap("leaflet_extra")
	await mouse(centre_of(button_starting(sheet("_isp_sheet"), "Phone it in")))
	await wait(0.4)
	check("the second address is ours the same evening", str(firm()["fibre"]["extra"]["state"]) == "active", str(firm()["fibre"]["extra"]))
	await esc_closes("_isp_sheet")
	await _second_address_and_gittan()


func _second_address_and_gittan() -> void:
	await expect_step("gittan_second", "address is ours")
	await use_router5()
	await open_tab(1)
	await fill(edit_of(sheet("_router5_sheet").get("_second"), "ip"), "203.0.113.59")
	await press(sheet("_router5_sheet"), "Reality note")
	await wait(0.5)
	check("the note lies on top", sheet("_note_sheet").is_open and not sheet("_router5_sheet").visible)
	await back_from_note("_router5_sheet")
	check("what was typed before the note is still there", edit_of(sheet("_router5_sheet").get("_second"), "ip").text == "203.0.113.59")
	await snap("router_second")
	await mouse(centre_of(button_with_field(sheet("_router5_sheet").get("_second_part") as Node, "Apply")))
	await wait(0.4)
	check("the router has it", str(device("router5")["wan"]["extra_ip"]) == "203.0.113.59")
	await open_tab(2)
	await add_rule({"to_ip": "192.168.1.31"}, true, rule_id(80))
	await snap("router_two_addresses")
	await esc_closes("_router5_sheet")
	await sit("pc1")
	await make_machine("gittan", "Gittan", "192.168.1.31")
	await open_mail("gittan_answered")
	var offered: Array = Guide.name_choices(state(), "gittan")
	check("Micke's address is not offered to her", not offered.has("203.0.113.58") and offered.has("203.0.113.59"), str(offered))
	await mouse_on_screen_button("203.0.113.59")
	await wait(0.9)  # a second click right after the first is taken for the same one
	await screen_press("pc1", ask_text("gittan"))
	await wait(0.8)
	check("Gittan gets in", str(customer("gittan")["state"]) == "reached", last_code())
	await snap("gittan_in")
	await stand()
	await send_invoice("gittan")
	measure("the garage with two customers")


func button_with_field(under: Node, text: String) -> Button:
	return find_button(under, text)


func use_switch() -> void:
	await aim("UseSwitch", Vector3(0.0, 0, 0.7))
	check("prompt: the switch's settings", prompt() == "Tallnet S24V settings", prompt())
	await click_world()
	await wait(0.5)
	check("the switch's sheet opens", sheet("_switch_sheet").is_open, prompt())


func into_vlan(id: int, ports: Array) -> void:
	var s: Sheet = sheet("_switch_sheet")
	await mouse(centre_of(s.get("_rows")[id] as Control))
	await wait(0.2)
	for port_name: String in ports:
		await mouse(centre_of(s.get("_ports")[port_name] as Control))
		await wait(0.3)
		check("port %s is in VLAN %d" % [port_name, id], int(device("switch")["ports"][port_name]["vlan"]) == id, str(device("switch")["ports"][port_name]))


## Phone in orders from the paper on the bench. Never through the host: what is not on the
## list cannot be bought.
func order_by_hand(items: Array) -> void:
	await use_thing("PriceList", BENCH_FROM, "Read Datorhallen's price list", "_shop_sheet")
	await snap("shop")
	var page: Rect2 = (sheet("_shop_sheet").get("_paper") as Control).get_global_rect()
	var written: Rect2 = (sheet("_shop_sheet").get("_status") as Control).get_global_rect()
	check("the whole list is on the paper, and the paper on the screen", root.get_visible_rect().encloses(page) and page.encloses(written), "%s %s" % [page, written])
	for item: String in items:
		var button: Button = button_with(sheet("_shop_sheet"), "Phone it in", "item", item)
		check(item + " is on the price list", button != null)
		if button == null:
			continue
		var at: Vector2 = centre_of(button)
		check(item + "'s button is on the screen", Rect2(Vector2.ZERO, root.get_visible_rect().size).has_point(at), str(at))
		await mouse(at)
		await wait(0.9)
		check(item + " is ordered", (firm()["orders"] as Array).any(func(order: Dictionary) -> bool: return str(order["item"]) == item))
	await snap("shop_ordered")
	if bool(sheet("_shop_sheet").is_open):
		await esc_closes("_shop_sheet")


## The way Jocke suggests, with the player's own hands. What he suggests is read from what he
## says, so a wrong number in his lines stops this walk.
func _walk_net() -> void:
	print("== two networks")
	await days_until(func() -> bool: return str(firm()["net"]["state"]) == "asked")
	await expect_step("net_read", "Zeb has written again")
	await sit("pc1")
	await open_mail("zeb_net")
	await snap("zeb_mail")
	await stand()
	await expect_step("net_look", "Don't take his word")
	await sit("pc1")
	await open_mail("zeb_net")
	await screen_press("pc1", "Show how far Zeb gets")
	await wait(0.8)
	await snap("zeb_gets_through")
	await tap(KEY_ESCAPE)  # puts the trace away
	await wait(0.6)
	await stand()
	await expect_step("net_order", "He's right")
	await order_by_hand(["s24v", "r8"])
	await wait(0.5)
	await expect_step("net_wait", "Ordered")
	await go_home("Go home", "boxes_card")
	await expect_step("net_fit", "Both boxes are here")
	await aim("NetBoxes", Vector3(1.3, 0, 0.1))
	await snap("boxes")
	await use_thing("NetBoxes", Vector3(1.3, 0, 0.1), "Change the switch and the router", "_stop_sheet")
	var s: Sheet = sheet("_stop_sheet")
	await mouse(centre_of(s.get("_when")["now"] as Control))
	await mouse(centre_of(s.get("_tell") as Control))
	await snap("stop")
	await mouse(centre_of(s.get("_go") as Control))
	await wait(1.5)
	await snap("stop_card")
	await until(func() -> bool: return not bool(game.get("_day_busy")), 12.0)
	check("the boxes are gone", not (game.find_child("NetBoxes", true, false) as Node3D).visible)
	check("the new boxes stand there", str(_devices_view("switch").call("shown_model")) == "s24v" and str(_devices_view("router5").call("shown_model")) == "r8")
	await expect_step("net_vlan", "haven't told them to do anything yet")
	await aim("UseSwitch", Vector3(0.0, 0, 0.7))
	await snap("new_switch")
	await use_switch()
	await snap("switch_sheet")
	s = sheet("_switch_sheet")
	await fill(s.get("_number") as LineEdit, "10")
	await fill(s.get("_name") as LineEdit, "Servers")
	await mouse(centre_of(s.get("_add") as Control))
	await wait(0.5)
	check("the VLAN is there", (device("switch")["vlans"] as Array).size() == 2)
	await esc_closes("_switch_sheet")
	await expect_step("net_router", "has no addresses of its own")
	var v: Dictionary = Guide.net_values(state())
	await use_router5()
	await open_tab(3)
	s = sheet("_router5_sheet")
	for pair: Array in [["name", "Servers"], ["ip", v["new_ip"]], ["mask", "255.255.255.0"]]:
		await fill(edit_of(s.get("_net"), pair[0]), pair[1])
	await mouse(centre_of(s.get("_net")["port"]["boxes"]["lan" + str(v["free_lan"])] as Control))
	await snap("router_new_net")
	await mouse(centre_of(s.get("_net_go") as Control))
	await wait(0.6)
	check("the network is there", (device("router5")["nets"] as Array).size() == 2, str(device("router5")["nets"]))
	await esc_closes("_router5_sheet")
	await expect_step("net_cable", "two cables between")
	await cable("router5/lan" + str(v["free_lan"]), "switch/" + str(v["free_port"]))
	await expect_step("net_server", "do the rest in one go")
	await use_switch()
	await into_vlan(10, [str(v["server_port"]), str(v["free_port"])])
	await snap("switch_ports")
	await esc_closes("_switch_sheet")
	await expect_step("net_page", "still has its old address")
	v = Guide.net_values(state())
	await aim("Server", Vector3(1.0, 0, 0.4))
	await click_world()
	await wait(0.5)
	s = sheet("_server_sheet")
	check("the server's sheet opens", s.is_open, prompt())
	for pair: Array in [["ip", v["suggest_ip"]], ["mask", "255.255.255.0"], ["gateway", v["net_ip"]]]:
		await fill(edit_of(s.get("_edits") if s.get("_edits") != null else s.get("_fields"), pair[0]), pair[1])
	await snap("server_address")
	await press(s, "Apply")
	await wait(0.5)
	await esc_closes("_server_sheet")
	await expect_step("net_address", "need new addresses too")
	await sit("pc1")
	await open_window("server")
	await screen_edit((pc().get("_server") as Control).get("_address") as LineEdit, str(v["suggest_ip"]))
	await screen_press("pc1", "Connect")
	await wait(0.6)
	await snap("server_window")
	var tries: int = 0
	while step() == "net_address" and tries < 6:
		v = Guide.net_values(state())
		for machine: Dictionary in device("server")["machines"]:
			if str(machine["ip"]) == str(v["machine_ip"]):
				check("%s to %s" % [machine["name"], v["suggest_ip"]], bool(_host().submit(SetMachineCommand.new(str(machine["id"]), int(machine["memory"]), int(machine["disk"]),
						str(v["suggest_ip"]), "255.255.255.0", str(v["net_ip"]), str(machine["customer"])))["ok"]))
		tries += 1
		await wait(0.4)
	await stand()
	await expect_step("net_rules", "nothing answers there")
	await use_router5()
	await open_tab(2)
	s = sheet("_router5_sheet")
	tries = 0
	while step() == "net_rules" and tries < 8:
		v = Guide.net_values(state())
		await mouse(centre_of(s.call("row_button", int(v["rule_id"]), "Edit") as Control))
		await wait(0.2)
		await fill(edit_of(s.get("_rule"), "to_ip"), str(v["rule_should"]))
		await mouse(centre_of(s.get("_rule_go") as Control))
		await wait(0.5)
		tries += 1
	await snap("rules_moved")
	await open_tab(3)
	await wait(1.0)
	check("what is left is the router itself", step() == "net_reach", step())
	await snap("reach")
	var row: Dictionary = (firm()["net"]["reaches"] as Array)[0]
	check("a machine still gets to a PC through the router", str(row["way"]) == "router", str(row))
	await mouse(centre_of(s.call("reach_box", 2, 1) as Control))
	await wait(0.6)
	check("it is done", str(firm()["net"]["state"]) == "done", str(firm()["net"]))
	await esc_closes("_router5_sheet")
	await expect_said("Jocke says so", "exactly like yesterday")
	for who: String in ["micke", "gittan", "zeb"]:
		check(who + " still gets in", (_host().submit(AskCustomerCommand.new(who))["tries"] as Array).all(func(one: Dictionary) -> bool: return str(one["code"]) == "OK"))
	await sit("pc1")
	await open_mail("zeb_net_done")
	await snap("zeb_boring")
	await stand()
	await look(Vector3(0.3, 0, -0.6), Vector3(-0.35, 1.1, -2.8))
	await snap("bench_after")
	await measure("the bench with two networks")
	for line: String in fps_lines:
		print("fps  ", line)


func _devices_view(id: String) -> Node3D:
	return (game.get("_devices") as Dictionary)[id] as Node3D


func _walk_tomas() -> void:
	print("== Tomas")
	await days_until(func() -> bool: return str(customer("tomas")["state"]) == "asked")
	await sit("pc1")
	await open_mail("tomas")
	await snap("tomas_mail")
	await stand()
	await answer("tomas")
	await make_machine("tomas", "Tomas", "192.168.1.33")
	await stand()
	await use_router5()
	await open_tab(2)
	await add_rule({"to_ip": "192.168.1.33"}, true, rule_id(22))
	await snap("router_tomas")
	await esc_closes("_router5_sheet")
	await sit("pc1")
	await open_mail("tomas")
	await screen_press("pc1", ask_text("tomas"))
	await wait(0.8)
	check("he does not reach his own machine by the first address", last_code() != "OK", last_code())
	await snap("tomas_failed")
	await mouse_on_screen_button("203.0.113.59")
	await wait(0.9)  # a second click right after the first is taken for the same one
	check("his name leads to the second address", str(customer("tomas")["name_ip"]) == "203.0.113.59", str(customer("tomas")["name_ip"]))
	await screen_press("pc1", ask_text("tomas"))
	await wait(0.8)
	check("a stranger gets in as well", last_code() == "OPEN_TO_STRANGERS", last_code())
	await snap("tomas_stranger")
	await stand()
	await use_router5()
	await open_tab(2)
	var router: Sheet = sheet("_router5_sheet")
	var his: int = -1
	for rule: Dictionary in device("router5")["rules"]:
		if str(rule["to_ip"]) == "192.168.1.33":
			his = int(rule["id"])
	await mouse(centre_of(router.call("row_button", his, "Edit") as Control))
	await wait(0.3)
	await fill(edit_of(router.get("_rule"), "from"), str(customer("tomas")["only_from"]))
	await snap("rule_edit")
	await mouse(centre_of(router.get("_rule_go") as Control))
	await wait(0.6)
	await esc_closes("_router5_sheet")
	await sit("pc1")
	await open_mail("tomas")
	await screen_press("pc1", ask_text("tomas"))
	await wait(0.8)
	check("only Tomas gets in", str(customer("tomas")["state"]) == "reached", last_code())
	check("nothing about the rule is left to be said", not str(game.get("_remark")).contains("lets in anybody"), str(game.get("_remark")))
	await stand()
	await send_invoice("tomas")
	print("== Ingegerd")
	await days_until(func() -> bool: return str(customer("ingegerd")["state"]) == "asked")
	await expect_step("ingegerd_read", "an actual letter")
	await use_thing("Letter", BENCH_FROM, "Read the letter", "_paper_sheet")
	await snap("letter")
	await esc_closes("_paper_sheet")
	await wait(0.4)
	if not (firm()["seen"] as Dictionary).has("letter_ingegerd"):
		check("reading the letter counts as reading it", false)
		_host().submit(NoteSeenCommand.new("letter_ingegerd"))
	await sit("pc1")
	await open_mail("ingegerd")
	await stand()
	await answer("ingegerd")
	await stand()
	await expect_step("full_order", "server's full")
	await order_by_hand(["mem2", "disk146"])
	await days_until(func() -> bool: return not (firm()["orders"] as Array).any(func(order: Dictionary) -> bool: return str(order["state"]) == "ordered"))
	await wait(1.0)
	await _fit_parts()


## At eleven, with the server open.
func _fit_parts() -> void:
	await expect_step("full_fit", "parts are here")
	await use_thing("ShopBoxParts", Vector3(0.1, 0, -0.9), "Fit the parts from Datorhallen", "_stop_sheet")
	var s: Sheet = sheet("_stop_sheet")
	for part: String in (s.get("_boxes") as Dictionary):
		var box: Button = s.get("_boxes")[part]
		if not box.button_pressed and box.toggle_mode:
			await mouse(centre_of(box))
	await mouse(centre_of(s.get("_when")["tonight"] as Control))
	await mouse(centre_of(s.get("_tell") as Control))
	await snap("stop_tonight")
	await mouse(centre_of(s.get("_go") as Control))
	await wait(1.5)
	await snap("stop_card")
	await until(func() -> bool: return not bool(game.get("_day_busy")), 12.0)
	await expect_step("fit_off", "Switch the server off first")
	await look(Vector3(0.3, 0, 0.6), Vector3(-1.6, 1.1, -1.4))
	await snap("eleven")
	await press_server()
	check("off, and the sheet has closed", not bool(device("server")["power"]) and not sheet("_server_sheet").is_open)
	await expect_step("fit_in", "The lid comes off")
	await aim("Server", Vector3(1.0, 0, 0.4))
	check("prompt: open the server", prompt() == "Open the server and put the parts in", prompt())
	await click_world()
	await wait(1.2)
	await snap("fit_card")
	await until(func() -> bool: return not bool(game.get("_day_busy")), 12.0)
	await expect_step("fit_on", "the lid's on")
	await press_server()
	await snap("started_again")
	check("the server is bigger and running", int(device("server")["memory"]["total"]) == 2048 and int(device("server")["disk"]["total"]) == 146
			and bool(device("server")["power"]))
	check("nobody minded", (firm()["stops"][-1]["minded"] as Array).is_empty())
	await expect_step("stop_tonight", "second one goes in")
	await go_home("Go home", "after_parts")
	await expect_step("ingegerd_work", "Per wrote about two of them")


## The power button on the server's own screen, and yes to the question when it is running.
func press_server() -> void:
	await use_thing("Server", Vector3(1.0, 0, 0.4), "The server", "_server_sheet")
	var s: Sheet = sheet("_server_sheet")
	var was: bool = bool(device("server")["power"])
	await mouse(centre_of(s.get("_power") as Control))
	await wait(0.4)
	if was:
		await press(s, "Switch off")
	await wait(1.0)


func mouse_on_screen_button(part: String) -> void:
	for button: Button in pc().get("_mail_actions"):
		if button.is_visible_in_tree() and button.text.contains(part):
			await screen_click("pc1", centre_of(button))
			return
	check("a button with " + part, false)


func _walk_move() -> void:
	print("== off the tyres")
	await wait(2.0)
	await days_until(func() -> bool: return str(firm()["move"]["state"]) == "note")
	await expect_step("tyres_read", "note on the tyres")
	await use_thing("TyreNote", Vector3(0.75, 0, 0.35), "Read the note on the tyres", "_paper_sheet")
	await snap("tyre_note")
	await esc_closes("_paper_sheet")
	await expect_step("shelf_order", "Look in Datorhallen's price list")
	await order_by_hand(["shelf"])
	await wait(1.0)
	await expect_step("shelf_up", "had a shelf in the car")
	await aim("ShelfBox", Vector3(0.05, 0, -0.9))
	await snap("shelf_box")
	await click_world()
	await wait(0.4)
	check("carrying the shelf", player.carrying, prompt())
	var spot: Interactable = (game.get("_place_spots") as Dictionary)["shelf"]
	await look(spot.global_position + Vector3(1.0, 0, 0.6), spot.global_position)
	check("prompt: put the shelf up", prompt() == "Put the shelf up here", prompt())
	await snap("shelf_carried")
	await click_world()
	await wait(1.6)
	await snap("shelf_drilled")
	await until(func() -> bool: return not bool(game.get("_lifting")), 12.0)
	check("the shelf is up", str(firm()["move"]["state"]) == "shelf_up")
	await expect_step("move_server", "nearly level")
	await look(Vector3(-0.2, 0, 0.6), Vector3(-1.6, 1.1, -0.55))
	await snap("shelf_up")
	await aim_at_shelf()
	await click_world()
	await wait(0.5)
	check("the note for the stop opens", sheet("_stop_sheet").is_open, prompt())
	var s: Sheet = sheet("_stop_sheet")
	await mouse(centre_of(s.get("_when")["tonight"] as Control))
	await mouse(centre_of(s.get("_tell") as Control))
	await snap("stop_tonight")
	await mouse(centre_of(s.get("_go") as Control))
	await wait(0.6)
	check("it is planned", not (firm()["stop"] as Dictionary).is_empty(), step())
	await aim_at_shelf()
	await click_world()
	await wait(0.5)
	await snap("stop_planned")
	await press(s, "Not tonight")
	await wait(0.4)
	check("it can be called off", (firm()["stop"] as Dictionary).is_empty())
	await aim_at_shelf()
	await click_world()
	await wait(0.5)
	await mouse(centre_of(s.get("_when")["now"] as Control))
	await mouse(centre_of(s.get("_tell") as Control))
	await mouse(centre_of(s.get("_go") as Control))
	await expect_step("move_off", "the network cable comes out")
	await press_server()
	await expect_step("move_pull", "out of the back of the server")
	var in_switch: String = str(port("server", "eth0")["peer"])
	await look_at_port("server/eth0")
	await snap("pull_plug")
	await click_world()
	await wait(0.5)
	check("the cable is out", str(port("server", "eth0")["peer"]) == "", prompt())
	await click_world(MOUSE_BUTTON_RIGHT)
	await wait(0.4)
	await aim_at_shelf("Lift the server onto the shelf")
	await click_world()
	await wait(1.6)
	await snap("lifting")
	await until(func() -> bool: return not bool(game.get("_lifting")), 12.0)
	check("the server is on the shelf", str(device("server")["place"]) == "shelf")
	await expect_step("move_plug", "needs its network cable")
	# Behind it is no room for a person: from the window's side, with an arm.
	var hand: Vector3 = _devices_view("server").call("hand", "eth0").origin
	await look(Vector3(-0.95, 0, -1.35), hand)
	await snap("plug_back")
	await click_world()
	await wait(0.4)
	check("a cable in the hand", str(game.get("_held_fixed_port")) == "server/eth0", prompt())
	await look_at_port(in_switch)
	await click_world()
	await wait(0.6)
	check("the cable is back where it was", str(port("server", "eth0")["peer"]) == in_switch, str(port("server", "eth0")["peer"]))
	await expect_step("move_on", "power")
	await press_server()
	check("it runs again", bool(device("server")["power"]))
	await wait(6.0)
	await look(Vector3(-0.2, 0, 0.6), Vector3(-1.6, 1.1, -0.55))
	await snap("server_on_shelf")
	check("the tyres are gone", not (game.find_child("TyreStack", true, false) as Node3D).visible)
	await look(Vector3(0.9, 0, 1.6), Vector3(-1.4, 1.0, -1.4))
	await snap("room_after")
	measure("the garage after the move")
	print("== the month")
	if step() == "month_page":
		await use_thing("CashBook", BENCH_FROM, "Open the cash book", "_month_sheet")
		await esc_closes("_month_sheet")
	await days_until(func() -> bool: return step() == "chapter_end")
	await expect_step("chapter_end", "month's added up")
	await use_thing("CashBook", BENCH_FROM, "Open the cash book", "_month_sheet")
	await snap("month_page")
	await press(sheet("_month_sheet"), "Not yet")
	await wait(0.4)
	await use_thing("CashBook", BENCH_FROM, "Open the cash book", "_month_sheet")
	await press(sheet("_month_sheet"), "Yes, go home for the night")
	await wait(0.6)
	check("the chapter is closed and the garage goes on", bool(firm()["chapter"]["seen"]) and not sheet("_month_sheet").is_open)
	await wait(2.0)
	check("the night of the power cut comes after the end", step() == "night_look", step())
	# That night has a walk of its own: tests/walk_night.gd.
	(_host().get("_sim") as NetworkSim).end_night()
	var after: Dictionary = _host().to_save()
	await stop_game()
	check("the garage after the night can be saved", SaveFile.write(after, SAVE))
	await start_game()
	await days_until(func() -> bool: return str(customer("micke")["want"]) == "more")
	await expect_step("micke_more", "new mail from Micke")
	await sit("pc1")
	await open_mail("micke_more")
	await snap("micke_more")
	await stand()


func aim_at_shelf(wanted: String = "Move the server to the shelf") -> void:
	var spot: Interactable = spot_under(game.get_node("Firm/WallShelf"))
	await look(spot.global_position + Vector3(0.8, 0, 0.5), spot.global_position)
	check("prompt: move the server", prompt() == wanted, prompt())
