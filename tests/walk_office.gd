extends "res://tests/walk_firm.gd"
## Plays the garage's side of chapter 2 and the new office with the mouse and the keyboard, in parts that can run
## side by side. Each starts from a save that somebody who follows the guide would have there: tests/story2.gd
## plays up to it through the host first.
##
##   godot --path . --script res://tests/walk_office.gd -- <folder for screenshots> 1920x1080 <part> [from=<save>]
##
## At the office: "rent" (evening 4), "desk" (evening 5), "server" (evening 6), "sign", and "micke" (evening 7),
## and "boxed" (evening 5 with a router from the shop, and an address that comes by itself).
## In the garage: "offer" (evening 2), "answers" (evening 4, in the garage), "bench" (the letter and the line),
## "shop" (a router to the new office) and "month" (the page of the 25th). With from= the story starts in a
## save of the player's own, which is only read.

const Paper := preload("res://ui/paper_theme.gd")
## Where each part begins, and what has been chosen on the way there.
const PARTS: Dictionary = {
	"offer": ["visit_invoice", {}], "answers": ["address_eva", {}], "bench": ["read_contract", {}], "line": ["office_line", {}],
	"shop": ["office_wire_order", {"brings": ["r5_attic"], "apart": "Q", "plan": "bas"}], "month": ["stage_month", {}],
	"boxed": ["office_wire_new", {"brings": ["r5_attic"], "apart": "Q", "plan": "bas", "desk": "mirrors"}],
	"hurried": ["go_desk", {}], "halfway": ["go_desk", {}], "closed": ["go_desk", {}], "left": ["go_desk", {}], "dark": ["go_desk", {}],
	"papers": ["stage_month", {}],
	"rent": ["go_office", {}], "desk": ["go_desk", {}], "server": ["office_server", {}], "sign": ["sign_there", {}], "micke": ["micke_door", {}],
}

var words: Dictionary = {}


func _run() -> void:
	await wait(0.3)
	await stop_game()
	OutWork.forced = 1
	process_frame.connect(func() -> void: could_not_save = could_not_save or SaveFile.last_error != "")
	check("the story comes to " + str(PARTS[mode][0]), _story_to(str(PARTS[mode][0]), PARTS[mode][1] as Dictionary))
	OutWork.forced = 1
	shot_number = 1
	await start_game()
	await wait(1.0)
	await call("_walk_" + mode)
	check("every save on the way was written", not could_not_save, SaveFile.last_error)
	print("WALK_OFFICE %s passed=%d failed=%d" % [mode, passed, failed])
	await stop_game()
	DirAccess.remove_absolute(GameSettings.path)
	clean_up()
	quit(1 if failed > 0 else 0)


## Let the story be played through the host, and take the save from when it first came to this step.
func _story_to(step_id: String, route: Dictionary) -> bool:
	var h := GameHost.new(3)
	for word: String in OS.get_cmdline_user_args():
		if word.begins_with("from="):
			h.load_save(SaveFile.migrate(JSON.parse_string(FileAccess.get_file_as_string(word.trim_prefix("from="))) as Dictionary))
			if Guide.step(h.get_state()) == "month_page":
				h.submit(NoteSeenCommand.new(Guide.page_key(h.get_state())))
	if int(h.get_state()["firm"]["day"]) == 0:
		h = (load("res://tests/case_firm.gd") as GDScript).new().call("after_chapter_1") as GameHost
	var folder: String = SAVE_DIR.path_join("story")
	DirAccess.make_dir_recursive_absolute(folder)
	var story: RefCounted = (load("res://tests/story2.gd") as GDScript).new()
	story.set("save_to", folder)
	(story.get("route") as Dictionary).merge(route, true)
	story.call("play_on", h)
	var found: String = ""
	for file: String in DirAccess.get_files_at(folder):
		if found == "" and file.get_basename().get_slice("_", 0).is_valid_int() and file.get_basename().substr(file.find("_") + 1) == step_id:
			found = folder.path_join(file)
	var ok: bool = found != "" and DirAccess.copy_absolute(found, SAVE) == OK
	for file: String in DirAccess.get_files_at(folder):
		DirAccess.remove_absolute(folder.path_join(file))
	DirAccess.remove_absolute(folder)
	return ok


func clinic() -> Dictionary:
	return firm()["clinic"] as Dictionary


func office() -> Dictionary:
	return firm()["office"] as Dictionary


func mark_kind() -> Dictionary:
	return Guide.targets(state())


# ---------------------------------------------------------------------------
# Evening 2: the invoice, Eva's question and the offer

func _walk_offer() -> void:
	await expect_step("visit_invoice", "900 kronor")
	check("the blank invoices are marked", Array(mark_texts()).has("blank invoices"), str(mark_texts()))
	await use_thing("InvoicePad", BENCH_FROM, "Fill in a blank invoice", "_invoice_sheet")
	await wait(0.6)
	await snap("invoice")
	check("it is the clinic's", has_label(sheet("_invoice_sheet"), "Kvarnbackens Tandvård") and has_label(sheet("_invoice_sheet"), "2 hours"))
	await mouse(centre_of(sheet("_invoice_sheet").get("_post") as Button))
	await wait(0.5)
	check("it is posted", (clinic()["due"] as Array).is_empty() and (clinic()["invoices"] as Array).size() == 1)
	check("and says when she pays", has_label(sheet("_invoice_sheet"), "She pays"))
	await snap("invoice_posted")
	await esc_closes("_invoice_sheet")
	check("the blank ones are put away", not (game.get("_things") as Dictionary)["invoice"].visible)
	await expect_step("offer", "write her an offer")
	check("the offer lies there", (game.get("_things") as Dictionary)["offer"].visible)
	check("her mail comes first", str(mark_kind()["kind"]) == "pc", str(mark_kind()))
	await sit("pc1")
	await open_mail("eva_zeb")
	await snap("eva_asks")
	await stand()
	check("now the offer", str(mark_kind().get("thing", "")) == "offer", str(mark_kind()))
	await aim("Offer", BENCH_FROM)
	await snap("offer_on_the_pc")
	await use_thing("Offer", BENCH_FROM, "Write the offer to Eva", "_offer_sheet")
	await wait(0.6)
	var offer: Sheet = sheet("_offer_sheet")
	await mouse(centre_of(offer.get("_send") as Button))
	await wait(0.4)
	check("nothing is sent before both are chosen", str(clinic()["contract"]) == "" and (offer.get("_pay_problem") as Label).text != "" and (offer.get("_bring_problem") as Label).text != "")
	await mouse(centre_of((offer.get("_pays") as Dictionary)["month"] as Control))
	await mouse(centre_of(offer.get("_drawing") as Button))
	await wait(0.6)
	check("the drawing lies over the offer", sheet("_sketch_sheet").is_open and not offer.visible and offer.is_open)
	await snap("drawing")
	await tap(KEY_ESCAPE)
	await wait(0.5)
	check("Esc leads back to the offer, with what was chosen", not sheet("_sketch_sheet").is_open and offer.visible and str(offer.get("_contract")) == "month"
			and game.get("_open_sheet") == offer)
	await wait(0.4)
	await mouse(centre_of((offer.get("_things") as Dictionary)["r8"] as Control))
	await wait(0.2)
	await snap("offer_filled_in")
	await mouse(centre_of(offer.get("_send") as Button))
	await wait(0.5)
	check("Eva has it", str(clinic()["contract"]) == "month" and str(clinic()["state"]) == ClinicJob.AGREED, str(clinic()["state"]))
	check("what we bring is ordered to the clinic", str(orders_of("r8")[-1].get("site", "")) == OutWork.CLINIC)
	check("nothing of it stands in the garage", (game.get("_room") as GarageRoom)._net_boxes_here().is_empty())
	await snap("offer_sent")
	await esc_closes("_offer_sheet")
	await expect_step("wait_clinic", "straight to the clinic")
	await use_thing("PriceList", BENCH_FROM, "Read Datorhallen's price list", "_shop_sheet")
	await wait(0.5)
	await snap("price_list_garage")
	var shop: Sheet = sheet("_shop_sheet")
	await mouse(centre_of(button_with(shop, "", "site", OutWork.CLINIC)))
	await wait(0.5)
	await snap("price_list_clinic")
	check("the R8 is on its way there", has_label(shop, "ordered, comes"))
	var order: Button = button_with(shop, "", "item", "s24v")
	check("the switch can be ordered there too", order != null)
	await mouse(centre_of(order))
	await wait(0.5)
	check("and it goes to the clinic", orders_of("s24v", "ordered").any(func(one: Dictionary) -> bool: return str(one.get("site", "")) == OutWork.CLINIC))
	await esc_closes("_shop_sheet")


# ---------------------------------------------------------------------------
# Evening 4 and 5 in the garage

func _walk_answers() -> void:
	await expect_step("address_eva", "Answer her truthfully")
	await sit("pc1")
	await open_mail("eva_paid")
	await snap("eva_paid")
	var button: Button = (pc().get("_mail_actions") as Array).filter(func(one: Button) -> bool: return one.is_visible_in_tree())[0]
	var text: String = button.text
	await screen_click("pc1", centre_of(button))
	await wait(0.6)
	check("she has the answer: " + text, (clinic()["mails"] as Array).any(func(mail: Dictionary) -> bool: return str(mail["id"]) == "eva_paid" and str(mail["reply"]) != ""))
	await open_mail("eva_paid_answered")
	await snap("eva_answers")
	await open_mail("gittan_room")
	await snap("gittan_room")
	await stand()
	await expect_step("go_office", "empty room")
	var list: Array = (game.get("_list") as ClipboardView)._job_pages()
	await use_jobs()
	check("the job list has the clinic on it", str(list[-1]["heading"]).contains("town"), str(list[-1]["heading"]))
	await esc_closes("_jobs_sheet")


func use_jobs() -> void:
	await aim("Clipboard", BENCH_FROM)
	await snap("clipboard")
	await click_world()
	await wait(0.6)
	check("the job list opens", sheet("_jobs_sheet").is_open)
	await snap("job_list")


func _walk_line() -> void:
	await expect_step("office_line", "needs the internet")
	await use_thing("Leaflet", BENCH_FROM, "Read the leaflet from Gästrike Stadsnät", "_isp_sheet")
	await wait(0.5)
	var leaflet: Sheet = sheet("_isp_sheet")
	await snap("leaflet")
	await mouse(centre_of(button_with(leaflet, "", "site", "office")))
	await wait(0.4)
	await mouse(centre_of(button_starting(leaflet, "Företag")))
	await wait(0.3)
	await snap("leaflet_ticked")
	await mouse(centre_of(leaflet.get("_post") as Button))
	await wait(0.5)
	check("the line is ordered", str((firm()["lines"] as Dictionary).get("office", {}).get("state", "")) == "ordered", str(firm()["lines"]))
	await snap("leaflet_sent")
	await esc_closes("_isp_sheet")
	await expect_step("wait_line", "works from tomorrow")
	var card: String = await go_home("Go home", "day_card")
	check("the card says that it is in use", card.contains("works from today") and not card.contains("letter from Eva"), card)
	await expect_step("go_desk", "Come over")


func _walk_bench() -> void:
	await expect_step("read_contract", "letter from Eva")
	check("the letter is marked", Array(mark_texts()).any(func(text: String) -> bool: return text == "read this" or text == "here"), str(mark_texts()))
	await aim("EvaLetter", BENCH_FROM)
	await snap("letter_on_the_bench")
	await use_thing("EvaLetter", BENCH_FROM, "Read the letter from Eva", "_paper_sheet")
	await wait(0.6)
	await snap("letter")
	await esc_closes("_paper_sheet")
	check("it is read, and something else is next", GuideSites.unread_letter(state()) == "" and step() != "read_contract", step())


func _walk_shop() -> void:
	await expect_step("office_wire_order", "It costs 695")
	await use_thing("PriceList", BENCH_FROM, "Read Datorhallen's price list", "_shop_sheet")
	await wait(0.5)
	await snap("price_list")
	var shop: Sheet = sheet("_shop_sheet")
	await mouse(centre_of(button_with(shop, "", "site", OutWork.OFFICE)))
	await wait(0.5)
	await snap("price_list_office")
	await mouse(centre_of(button_with(shop, "", "item", "r5")))
	await wait(0.5)
	check("it is ordered to the office", str(orders_of("r5", "ordered")[-1].get("site", "")) == OutWork.OFFICE)
	await snap("price_list_ordered")
	await esc_closes("_shop_sheet")
	await expect_step("wait_office_router", "straight to the new office")
	await go_home("Go home", "day_card")
	check("no box stands in the garage", not (game.find_child("ShopBoxRouter", true, false) as Node3D).visible)
	# Eva's agreement comes the same evening: two working days after she has the address. It is read first, and then he says where to go.
	await _walk_bench()
	await expect_step("back_to_office", "more to do at the new office")


func _walk_month() -> void:
	await expect_step("stage_month", "new lines on the page")
	await use_thing("CashBook", BENCH_FROM, "Open the cash book", "_month_sheet")
	await wait(0.8)
	await snap("month")
	check("the rent and the clinic are on it", has_label(sheet("_month_sheet"), "Kvarnbackens Tandvård") and has_label(sheet("_month_sheet"), "rent for"))
	await esc_closes("_month_sheet")
	check("it is read", str(office()["page"]) == "")
	await expect_step("micke_door", "light on at the new office")
	await use_thing("CashBook", BENCH_FROM, "Open the cash book", "_cashbook_sheet")
	await wait(0.4)
	await snap("cash_book")
	await esc_closes("_cashbook_sheet")
	await use_thing("InvoiceCopy", Vector3(0.1, 0, 0.7), "Read the copies of the invoices", "_invoice_sheet")
	await wait(0.6)
	await snap("invoice_copy")
	await esc_closes("_invoice_sheet")


# ---------------------------------------------------------------------------
# At the office

## The step alone, where nothing in particular has to be said about it.
func on_step(wanted: String) -> void:
	check("the step is " + wanted, await until(func() -> bool: return step() == wanted, 6.0), step())


func place() -> PlacePlay:
	return (game.get("_places") as Places).play()


func spot_of(kind: String, target: String) -> Interactable:
	for node: Node in get_nodes_in_group("interactable"):
		var spot := node as Interactable
		if spot.kind == kind and spot.target == target and spot.enabled and spot.is_visible_in_tree():
			return spot
	return null


## Stand somewhere on the floor and look at something that can be clicked, as a player who walks up to it.
func at_spot(kind: String, target: String, from: Vector3, wanted: String) -> bool:
	var spot: Interactable = spot_of(kind, target)
	check("there is a %s %s" % [kind, target], spot != null)
	if spot == null:
		return false
	await look(from, spot.global_position)
	await wait(0.2)
	dot_is_there()
	check("prompt: " + wanted, prompt() == wanted, "[%s] from %s" % [prompt(), str(player.global_position)])
	return true


func click_spot(kind: String, target: String, from: Vector3, wanted: String) -> void:
	if await at_spot(kind, target, from, wanted):
		await click_world()
		await wait(0.7)


## Whoever walks about has a dot in the middle of the view, wherever they came from.
func dot_is_there() -> void:
	var hud: Hud = game.get("_hud") as Hud
	check("there is a dot to aim with", hud.is_visible_in_tree() and bool(hud.get("_dot_visible")))


func look_from(from: Vector3, at: Vector3, picture: String) -> void:
	await look(from, at)
	await wait(0.6)
	await snap(picture)


## Out through the door, a cross on the map, and there.
func drive_to(where: String) -> void:
	var map: MapSheet = (game.get("_places") as Places).outing.map
	if (game.get("_places") as Places).is_garage():
		await aim("GarageDoor", Vector3(-0.3, 0, -1.4))
		check("prompt: the car", prompt() == "Go out to the car", prompt())
		await click_world()
	else:
		await click_spot("leave", "office", Vector3(1.30, 0, 2.30), "Go out to the car")
	await wait(0.7)
	check("the map is up", map.is_open)
	await snap("map_to_" + where)
	await mouse(centre_of((map.get("_spots") as Dictionary)[where] as Control))
	check("driven to " + where, await until(func() -> bool: return str(state()["place"]["at"]) == where and not bool(game.get("_day_busy")), 40.0), str(state()["place"]))
	await wait(0.6)
	dot_is_there()


## Click on until the lines have been said.
func talk_through(picture: String) -> TalkSheet:
	var talk: TalkSheet = (game.get("_places") as Places).talks.sheet
	check("the conversation is up", await until(func() -> bool: return talk.is_open, 4.0))
	for i: int in 12:
		await wait(0.35)
		if i == 1:
			await snap(picture)
		var on: Button = talk.get("_go_on") as Button
		if talk.is_writing():
			await until(func() -> bool: return not talk.is_writing(), 14.0)
		if not on.is_visible_in_tree():
			break
		await mouse(centre_of(on))
	return talk


func choose(talk: TalkSheet, text: String) -> void:
	for node: Node in talk.find_children("*", "Button", true, false):
		if (node as Button).is_visible_in_tree() and (node as Button).text.contains(text):
			await mouse(centre_of(node as Button))
			await wait(0.4)
			return
	check("something to say: " + text, false)


func leave_talk(talk: TalkSheet) -> void:
	await tap(KEY_ESCAPE)
	check("the conversation is over", await until(func() -> bool: return not talk.is_open, 3.0))
	await wait(0.4)


# Evening 4: Gittan shows the room

func _walk_rent() -> void:
	await drive_to("office")
	await snap("inside_the_door")
	await expect_step("rent", "decide yourself")
	check("Gittan is there", place().people.has("gittan"))
	check("no calendar of ours before it is ours", spot_of("thing", "calendar") == null)
	await look_from(Vector3(1.36, 0, 2.5), Vector3(-0.6, 1.2, -1.2), "room")
	await click_spot("light", "office", Vector3(1.5, 0, 2.4), "Turn the light off" if bool(office()["light"]) else "Turn the light on")
	await look_from(Vector3(1.36, 0, 2.5), Vector3(-0.6, 1.2, -1.2), "room_other_light")
	if not bool(office()["light"]):
		await click_spot("light", "office", Vector3(1.5, 0, 2.4), "Turn the light on")
	await click_spot("person", "gittan", Vector3(1.2, 0, 1.9), "Talk to Gittan")
	var talk: TalkSheet = await talk_through("gittan")
	check("nobody can say yes before the paper", button_starting(talk, "I'd like") == null)
	await choose(talk, "Are the mirrors staying?")
	await talk_through("gittan_mirrors")
	await leave_talk(talk)
	await click_spot("look", "hooks", Vector3(1.2, 0, 2.2), "Look at the hooks")
	await expect_said("she tells about the hooks", "The hooks are numbered")
	await snap("hooks")
	await click_spot("look", "hood", Vector3(0.4, 0, -0.5), "Look at the thing with the hood")
	await expect_said("and about the hood", "It is for drying hair", 16.0)
	await snap("hood")
	await click_spot("look", "ovals", Vector3(-0.3, 0, 0.3), "Look at the pale marks on the wall")
	await click_spot("look", "basin", Vector3(-0.9, 0, -1.9), "Look at the sink")
	await click_spot("look", "o_fibre", Vector3(1.1, 0, 0.6), "Look at the grey box on the wall")
	await click_spot("thing", "terms", Vector3(1.05, 0, 1.2), "Read Gittan's paper")
	check("the terms are up", sheet("_paper_sheet").is_open and has_label(sheet("_paper_sheet"), "Our own figures"))
	await snap("terms")
	await esc_closes("_paper_sheet")
	await look(Vector3(1.05, 0, 1.2), (place().room.get_node("Papers/Terms") as Node3D).global_position)
	await wait(0.4)
	await snap("terms_in_the_room")
	check("our figures lie with it", ((place().room.get_node("Papers/Terms/Slip/Rows") as Label3D).text as String).contains("Our own figures"))
	check("now she waits for an answer", Array(mark_texts()).has("talk to Gittan"), str(mark_texts()))
	await click_spot("person", "gittan", Vector3(1.2, 0, 1.9), "Talk to Gittan")
	talk = await talk_through("gittan_again")
	check("she does not ask about counting", not (talk.get("_said") as Label).text.contains("counting"), (talk.get("_said") as Label).text)
	await choose(talk, "I'd like to rent it.")
	await talk_through("gittan_yes")
	check("the room is ours", str(office()["state"]) == "rented", str(office()["state"]))
	check("and there hangs a calendar", spot_of("thing", "calendar") != null)
	await leave_talk(talk)
	await on_step("office_line_out")
	await click_spot("person", "gittan", Vector3(1.2, 0, 1.9), "Talk to Gittan")
	await leave_talk(await talk_through("gittan_afterwards"))
	await drive_to("garage")
	await expect_step("office_line", "needs the internet")


# Evening 5: the desk, the router and the first ping

## Every paper as it lies in the room and as it opens, one after the other, to be looked at side by side.
func _walk_papers() -> void:
	for where: String in ["garage", "office"]:
		if str(state()["place"]["at"]) != where:
			await drive_to(where)
		for id: String in PaperLooks.PAPERS:
			var spot: Interactable = spot_of("thing", id) if id != "invoicecopy" else spot_of("thing", "invoice_copy")
			if spot == null:
				spot = spot_of(id, "")
			if spot == null and id == "office_calendar" and where == "office":
				spot = spot_of("thing", "calendar")
			if spot == null or (id == "calendar" and where == "office"):
				continue
			var front: Vector3 = spot.global_basis.z if absf(spot.global_basis.z.y) < 0.5 else Vector3.ZERO
			var room_middle := Vector3(0.2, 0, 0.0)
			var from: Vector3 = spot.global_position + (front * 1.0 if front != Vector3.ZERO else (room_middle - spot.global_position) * Vector3(1, 0, 1) * 0.35)
			await look(Vector3(from.x, 0, from.z), spot.global_position)
			await wait(0.5)
			await snap("%s_%s_room" % [where, id])
			await click_world()
			await wait(0.9)
			await snap("%s_%s_open" % [where, id])
			check("%s opens" % id, game.get("_open_sheet") != null, prompt())
			await tap(KEY_ESCAPE)
			await wait(0.5)


func _walk_desk() -> void:
	check("his chair in the garage is empty while he waits at the office", not (game.get("_friend") as Node3D).visible)
	await wait(1.0)
	check("and he talks over the phone", ((game.get("_hud") as Hud).get("_speech_name") as Label).text == "Jocke, on the phone")
	await snap("on_the_phone")
	# The whole door is a door, also with the nose to it.
	for from: Vector3 in [Vector3(-0.3, 0, 2.55), Vector3(-0.9, 0, 2.3)]:
		await look(from, Vector3(from.x, 1.5, 3.1))
		await wait(0.3)
		check("the door from close up", prompt() == "Go out to the car", "[%s] from %s" % [prompt(), from])
	await snap("garage_door_close")
	await drive_to("office")
	await expect_step("desk", "smells like my aunt")
	await snap("jocke_inside")
	await look_from(Vector3(1.3, 0, 1.2), Vector3(-1.2, 0, -0.6), "three_places")
	check("three places are marked", Array(mark_texts()).filter(func(text: String) -> bool: return text.contains("desk")).size() == 3, str(mark_texts()))
	# The wide screen takes another place than the other one, so that both have been seen.
	if window_size.x > 3000:
		await click_spot("desk", "sink", Vector3(0.6, 0, -0.9), "Put the desk at the back by the sink")
	else:
		await click_spot("desk", "window", Vector3(-0.3, 0, 1.1), "Put the desk by the window")
	check("the desk is there", await until(func() -> bool: return str(office()["desk"]) != "" and not bool(game.get("_day_busy")), 9.0))
	await _build_the_desk()
	await wait(0.6)
	check("first what he thinks of the place", not said().contains("router"), said())
	await look_from(Vector3(1.0, 0, 0.2), (place().room.get_node("Desk") as Node3D).global_position + Vector3(0, 0.9, 0), "desk")
	await _he_is_out_of_the_way("when the desk is up")
	await expect_step("office_wire_r5", "router between them")
	check("and then what is to be done", await until(func() -> bool: return said().contains("router between them"), 12.0), said())
	var once: String = said()
	await tap(KEY_F1)
	await wait(0.6)
	var twice: String = said()
	check("asked again he says something else", twice != once and twice != "", twice)
	await _clicks_on_the_computer()
	await _he_turns()
	await _the_drawing()
	await click_spot("box", "r5_attic", Vector3(0.6, 0, 0.6), "Pick up Tallnet R5")
	await look(Vector3(0.9, 0, 1.0), Vector3(1.9, 0.95, 0.8))
	await wait(0.8)
	await snap("router_in_the_hands")
	check("the counter is marked", Array(mark_texts()).has("put it here"), str(mark_texts()))
	await click_world(MOUSE_BUTTON_RIGHT)
	await wait(0.4)
	check("right click puts it back", spot_of("box", "r5_attic") != null and spot_of("put", "o_router") == null)
	await click_spot("box", "r5_attic", Vector3(0.6, 0, 0.6), "Pick up Tallnet R5")
	await click_spot("put", "o_router", Vector3(1.05, 0, 0.85), "Put the router here")
	check("it stands on the counter", bool(device("o_router")["present"]) and (place().room.get_node("Firm/Router") as Node3D).visible)
	await snap("router_on_the_counter")
	await _wire_and_ping()
	await stand()
	await look_from(Vector3(1.0, 0, -0.4), Vector3(-0.6, 1.0, 1.9), "jocke_by_the_desk")
	var jocke: Node3D = place().jocke()
	await click_spot("person", "jocke", jocke.global_position + Vector3(0.9, 0, -0.9), "Talk to Jocke")
	await leave_talk(await talk_through("jocke"))
	await _the_drawing()
	await drive_to("garage")
	check("he is back in his chair when the player is back", (game.get("_friend") as Node3D).visible)
	await wait(1.0)
	await snap("back_in_the_garage")


func show_now() -> DeskShow:
	return place().get("_show") as DeskShow


## Take one of the desk's things from where it stands on the floor.
func take(id: String, wanted: String) -> void:
	var spot: Interactable = spot_of("piece", id)
	check("there is a piece " + id, spot != null)
	if spot == null:
		return
	var at: Vector3 = spot.global_position
	for away: Vector3 in [Vector3(0.9, 0, 0.9), Vector3(0.9, 0, -0.9), Vector3(1.2, 0, 0), Vector3(-0.9, 0, 0.9), Vector3(-0.9, 0, -0.9), Vector3(0, 0, 1.2), Vector3(0, 0, -1.2)] as Array[Vector3]:
		var from := Vector3(clampf(at.x + away.x, -1.6, 1.25), 0, clampf(at.z + away.z, -2.7, 2.8))
		await look(from, at)
		await wait(0.12)
		if prompt() == wanted:
			break
	check("prompt: " + wanted, prompt() == wanted, "[%s] at %s" % [prompt(), at])
	await click_world()


## Set down what is in the hands, at the yellow tag.
func put(wanted: String) -> void:
	var spot: Interactable = spot_of("piece", DeskShow.HERE)
	check("there is a place for it", spot != null)
	if spot == null:
		return
	var at: Vector3 = spot.global_position
	for away: Vector3 in [Vector3(0.9, 0, 0.9), Vector3(1.3, 0, 0), Vector3(0, 0, 1.3), Vector3(0.9, 0, -0.9), Vector3(-0.9, 0, 0.9), Vector3(-0.9, 0, -0.9)] as Array[Vector3]:
		await look(Vector3(clampf(at.x + away.x, -1.6, 1.25), 0, clampf(at.z + away.z, -2.4, 2.8)), at)
		await wait(0.12)
		if prompt() == wanted:
			break
	check("prompt: " + wanted, prompt() == wanted, "[%s] at %s" % [prompt(), at])
	await click_world()


## Where the two of them are with it, for when it does not go on.
func _how_far() -> String:
	var show: DeskShow = show_now()
	if show == null:
		return "no show"
	return "stage %d, in hand %s, Jocke %d for %.2f s, he is at %s, %d frames a second" % [show.stage, show.is_carrying(), show.get("_his_part"), show.get("_his_clock"), (place().call("jocke") as Node3D).position, Engine.get_frames_per_second()]


func stage_is(stage: DeskShow.Stage) -> bool:
	return show_now() != null and show_now().stage == stage


## Jocke on the way with his share, from where the player stands.
func _see_him_carry(picture: String) -> void:
	# On a slow computer the clicks before this take so long that he has already set it down. Then there is no picture of it.
	var done: Callable = func() -> bool: return stage_is(DeskShow.Stage.LEAF) or (show_now() != null and int(show_now().get("_his_part")) in [4, 5])
	check("Jocke carries", await until(func() -> bool: return done.call() or (show_now() != null and int(show_now().get("_his_part")) == 3), 12.0), _how_far())
	if done.call():
		print("        he was quicker than the walk: ", _how_far())
		return
	var he: Transform3D = (place().call("jocke") as Node3D).transform
	var from: Vector3 = he.origin + (he.basis.z + he.basis.x * 0.7).normalized() * 2.6
	await look(Vector3(clampf(from.x, -1.5, 1.2), 0, clampf(from.z, -2.4, 2.6)), he.origin + Vector3(0, 0.95, 0))
	await snap(picture)


## What one gets for aiming at a part.
func _asked(id: String) -> String:
	var spot: Interactable = spot_of("piece", id)
	if spot == null:
		return "nothing there"
	await look(Vector3(clampf(spot.global_position.x + 0.9, -1.6, 1.25), 0, clampf(spot.global_position.z + 0.9, -2.7, 2.8)), spot.global_position)
	await wait(0.2)
	return prompt()


## With the player's own hands: a trestle, one end of the door, and three of the four things. Jocke takes the rest.
func _build_the_desk() -> void:
	var began: int = Time.get_ticks_msec()
	check("it is to be put together", show_now() != null)
	check("and nothing of what comes after is asked for", _hud_step() == "Build the desk with Jocke", _hud_step())
	# Without a step or a turn: whoever has said where is shown what there is to build with.
	await until(func() -> bool: return in_view("trestle") == 2, 6.0)
	await snap("show_after_the_choice")
	check("both trestles are in view", in_view("trestle") == 2, "%d" % in_view("trestle"))
	check("and so are the places they go to", _homes_in_view(), str(player.global_position))
	await look_from(Vector3(0.9, 0, -1.6) if str(office()["desk"]) != "sink" else Vector3(0.3, 0, 2.4), Vector3(0.3, 0.4, 0.7), "show_trestles")
	check("the trestles are marked", Array(mark_texts()).count("trestle") == 2, str(mark_texts()))
	var answer: String = await _asked("lamp")
	check("what is not to be used yet says so", answer == "The two trestles go first, then the door on top of them.", answer)
	await take("trestle_a", "Pick up this trestle")
	await wait(0.9)
	check("it is in the hands", player.carrying and show_now().is_carrying())
	check("in the player's own hands", _own_hands())
	await snap("show_trestle_in_the_hands")
	await click_world(MOUSE_BUTTON_RIGHT)
	await wait(0.3)
	check("right click puts it back", not player.carrying and spot_of("piece", "trestle_a") != null)
	await take("trestle_a", "Pick up this trestle")
	await wait(0.9)
	await put("Put the trestle here")
	await wait(0.4)
	await snap("show_trestle_on_its_way")
	await _see_him_carry("show_jocke_carries")
	check("Jocke puts up the other one", await until(func() -> bool: return stage_is(DeskShow.Stage.LEAF), 14.0), _how_far())
	await look_from(Vector3(0.1, 0, 1.0), Vector3(1.45, 0.5, 1.0), "show_the_door")
	await take("leaf", "Take one end of the door")
	for i: int in 9:
		await wait(1.0)
		if stage_is(DeskShow.Stage.CARRY):
			if i in [2, 3, 4]:
				check("with a hand on each side of the door", _own_hands(), "%d" % i)
			await snap("show_carry_%d" % i)
	check("the door lies on the trestles", await until(func() -> bool: return stage_is(DeskShow.Stage.THINGS), 8.0))
	check("and the player can walk again", player.can_walk and not bool(game.get("_lifting")))
	await wait(0.4)
	await snap("show_things")
	await look_from(Vector3(1.0, 0, 0.9) if str(office()["desk"]) != "sink" else Vector3(0.9, 0, 0.6), (place().room.get_node("Desk") as Node3D).global_position + Vector3(0, 0.4, 0), "show_things_wide")
	_things_on_the_floor()
	check("the small things are somewhere all the time", _small_things_are_seen())
	_asked_for_goes_first()
	check("the card names all four", _show_card().contains("the computer") and _show_card().contains("the lamp"), _show_card())
	var power: MeshInstance3D = (place().room.get_node("Desk/Pc") as Node3D).find_child("Led_Power", true, false) as MeshInstance3D
	check("its light is out on the floor", power.material_override == null)
	await take("pc", "Pick up the computer")
	await wait(1.2)
	check("and in the hands", power.material_override == null and _own_hands())
	await snap("show_computer_in_the_hands")
	await put("Put the computer here")
	await wait(1.6)
	check("and lit when it is plugged in", power.material_override != null)
	check("the hands are gone", not _own_hands())
	await snap("show_two_there")
	check("the card names only what is left", not _show_card().contains("computer") and _show_card().contains("the lamp"), _show_card())
	await take("lamp", "Pick up the lamp")
	await wait(0.9)
	await snap("show_lamp_in_the_hand")
	await put("Put the lamp here")
	await wait(0.2)
	await click_world()   # and hurried
	await wait(0.2)
	await take("keyboard", "Pick up the keyboard and the mouse")
	await wait(0.9)
	await snap("show_keyboard_in_the_hands")
	await put("Put the keyboard and the mouse here")
	await look(Vector3(0.9, 0, 0.9) if str(office()["desk"]) != "sink" else Vector3(0.0, 0, -0.6), (place().room.get_node("Desk") as Node3D).global_position + Vector3(0, 0.6, 0))
	var stood: Vector3 = player.global_position
	check("the small things are still seen", _small_things_are_seen())
	await wait(1.0)
	await snap("show_jocke_and_the_last")
	await wait(2.5)
	await snap("show_jocke_and_the_chair")
	check("it is finished", await until(func() -> bool: return show_now() == null, 22.0), _how_far())
	check("the player is where they were", player.global_position.distance_to(stood) < 0.05, "%s to %s" % [stood, player.global_position])
	print("  the desk took %.0f s with the mouse of a test" % [float(Time.get_ticks_msec() - began) / 1000.0])
	_desk_as_built()


## How many of the tags with this text are inside the picture.
func in_view(text: String) -> int:
	var camera: Camera3D = player.camera()
	var count: int = 0
	for node: Node in (game.get("_marks") as Node3D).find_children("*", "Label3D", true, false):
		var label := node as Label3D
		if label.text == text and not label.is_queued_for_deletion() and label.is_visible_in_tree() and camera.is_position_in_frustum(label.global_position):
			count += 1
	return count


func _homes_in_view() -> bool:
	var desk: Node3D = place().room.get_node("Desk") as Node3D
	return [-0.6, 0.6].all(func(x: float) -> bool: return player.camera().is_position_in_frustum(desk.global_transform * Vector3(x, 0.4, 0)))


func _show_card() -> String:
	return str(show_now().card()["where"])


## Nothing hangs over the floor or is sunk into it.
func _things_on_the_floor() -> void:
	for part: String in ["Pc", "Monitor", "Keyboard", "Lamp"]:
		var node: Node3D = place().room.get_node("Desk/" + part) as Node3D
		var low: float = INF
		var high: float = -INF
		for mesh: Node in [node] + node.find_children("*", "MeshInstance3D", true, false):
			if mesh is MeshInstance3D and (mesh as MeshInstance3D).mesh != null and (mesh as MeshInstance3D).is_visible_in_tree():
				for point: Vector3 in (mesh as MeshInstance3D).mesh.get_faces():
					var y: float = ((mesh as MeshInstance3D).global_transform * point).y
					low = minf(low, y)
					high = maxf(high, y)
		check("%s lies on the floor" % part, absf(low) < 0.012, "%.3f to %.3f" % [low, high])


func _small_things_are_seen() -> bool:
	return ["Desk/Mug", "Desk/Clipboard", "Desk/Plugs", "Firm/Chair"].all(func(path: String) -> bool: return (place().room.get_node(path) as Node3D).is_visible_in_tree())


## Jocke stands in front of what the step asks for, and a click there still means that. Beside him it is not him.
func _asked_for_goes_first() -> void:
	var he: Node3D = place().jocke()
	var spot: Interactable = spot_of("piece", "monitor")
	if he == null or spot == null:
		check("he and the screen are there", false)
		return
	var stood: Transform3D = he.global_transform
	var eye: Vector3 = player.camera().global_position
	var at: Vector3 = spot.global_position
	var way: Vector3 = (at - eye).normalized()
	he.global_position = Vector3(at.x, stood.origin.y, at.z) - Vector3(way.x, 0, way.z).normalized() * 0.25
	player.camera().look_at(at)
	var got := game.call("_look_target") as Interactable
	check("what is asked for goes before him", got != null and got.kind == "piece", got.kind if got != null else "nothing")
	he.global_transform = stood


func _own_hands() -> bool:
	var hands := place().room.get_node_or_null("OwnHands") as DeskHands
	return hands != null and hands.is_holding()


## Everything stands where the room was built with it, whatever way it came there.
func _desk_as_built() -> void:
	var desk: Node3D = place().room.get_node("Desk") as Node3D
	var fresh: Node = (load("res://game/places/office.tscn") as PackedScene).instantiate()
	var built: Node3D = fresh.get_node("Desk") as Node3D
	for part: String in ["Pc", "Monitor", "Keyboard", "Mouse", "Lamp", "Mug", "Clipboard", "Plugs", "Strip", "VgaCable", "LampLead"]:
		var now: Node3D = desk.get_node(part) as Node3D
		check("%s stands where it belongs" % part, now.is_visible_in_tree() and now.transform.is_equal_approx((built.get_node(part) as Node3D).transform), str(now.transform))
	for part: String in ["Leaf", "TrestleA", "TrestleB"]:
		check(part + " too", (desk.find_child(part, true, false) as Node3D).transform.is_equal_approx((built.find_child(part, true, false) as Node3D).transform))
	fresh.free()
	check("nothing of it is left to be clicked", spot_of("piece", "pc") == null and spot_of("piece", "leaf") == null)
	check("the computer can be used", spot_of("pc", "o_pc") != null)
	check("the player walks and nothing is held", player.can_walk and not player.carrying and not bool(game.get("_lifting")))


func _hud_step() -> String:
	for label: Node in (game.get("_hud") as Hud).find_children("*", "Label", true, false):
		if (label as Label).text == "Build the desk with Jocke":
			return (label as Label).text
	return ""


## Evening 5 again, for somebody in a hurry: clicks all the way, then Esc in the middle, then the game is
## closed in the middle and opened again.
func _walk_hurried() -> void:
	await drive_to("office")
	await click_spot("desk", "mirrors", Vector3(0.0, 0, 0.1), "Put the desk where the mirrors were")
	check("it begins", await until(func() -> bool: return show_now() != null and not bool(game.get("_day_busy")), 9.0))
	await take("trestle_a", "Pick up this trestle")
	await wait(0.4)
	await put("Put the trestle here")
	await wait(0.2)
	await click_world()
	check("both stand", await until(func() -> bool: return stage_is(DeskShow.Stage.LEAF), 14.0), _how_far())
	await take("leaf", "Take one end of the door")
	await wait(0.5)
	var began: int = Time.get_ticks_msec()
	await click_world()
	check("a click hurries the door", await until(func() -> bool: return show_now() != null and int(show_now().stage) == DeskShow.Stage.THINGS, 4.0), "%d ms" % [Time.get_ticks_msec() - began])
	await take("pc", "Pick up the computer")
	await wait(0.3)
	await tap(KEY_ESCAPE)
	await wait(0.4)
	check("Esc finishes it", show_now() == null and str(office()["desk"]) == "mirrors")
	check("and does nothing else", game.get("_open_sheet") == null and int(game.get("_mode")) == GarageGame.Mode.WALK)
	_desk_as_built()
	await look_from(Vector3(0.6, 0, 1.0), (place().room.get_node("Desk") as Node3D).global_position + Vector3(0, 0.8, 0), "hurried_mirrors")
	await on_step("office_wire_r5")


func _walk_halfway() -> void:
	await drive_to("office")
	await click_spot("desk", "window", Vector3(-0.3, 0, 1.1), "Put the desk by the window")
	check("it begins", await until(func() -> bool: return show_now() != null and not bool(game.get("_day_busy")), 9.0))
	await take("trestle_a", "Pick up this trestle")
	await wait(0.4)
	await put("Put the trestle here")
	check("both stand", await until(func() -> bool: return stage_is(DeskShow.Stage.LEAF), 14.0), _how_far())
	await take("leaf", "Take one end of the door")
	await wait(2.5)
	await tap(KEY_ESCAPE)
	await wait(0.4)
	check("Esc with the door in the hands", show_now() == null)
	_desk_as_built()
	await stop_game()
	await start_game()
	await wait(1.0)
	check("opened again there is a desk, and no show", str(office()["desk"]) == "window" and show_now() == null)
	_desk_as_built()
	await on_step("office_wire_r5")


## The same closed in the middle of it, with a trestle in the hands: it is on the floor again, and the building goes on.
func _walk_closed() -> void:
	await drive_to("office")
	await click_spot("desk", "sink", Vector3(0.6, 0, -0.9), "Put the desk at the back by the sink")
	check("it begins", await until(func() -> bool: return show_now() != null and not bool(game.get("_day_busy")), 9.0))
	await take("trestle_a", "Pick up this trestle")
	await stop_game()
	await start_game()
	await wait(1.0)
	check("opened again it is still to be built", str(office()["desk"]) == "sink" and stage_is(DeskShow.Stage.TRESTLES), _how_far())
	check("and the hands are empty", not player.carrying and spot_of("piece", "trestle_a") != null)
	check("the card is about it", _hud_step() == "Build the desk with Jocke", _hud_step())
	await tap(KEY_ESCAPE)
	await wait(0.5)
	check("Esc finishes it here too", show_now() == null and (office()["desk_left"] as Array).is_empty())
	_desk_as_built()


## The desk in the dark: he begins with the light, and it can be built all the same.
func _walk_dark() -> void:
	await drive_to("office")
	if bool(office()["light"]):
		(game.get("_host") as GameHost).submit(SetLightCommand.new(false))
		await wait(0.4)
	await click_spot("desk", "sink", Vector3(0.6, 0, -0.9), "Put the desk at the back by the sink")
	check("it begins", await until(func() -> bool: return show_now() != null and not bool(game.get("_day_busy")), 9.0))
	check("he has told about the light, now or a moment ago", said().contains("The light switch is by the street door")
			or ((state()["firm"] as Dictionary)["seen"] as Dictionary).has("remark_room_dark"), said())
	await snap("dark_trestles")
	await _build_the_desk()


## The player goes out in the middle of it, twice. Jocke waits, and what is in place stays there.
func _walk_left() -> void:
	await drive_to("office")
	await click_spot("desk", "window", Vector3(-0.3, 0, 1.1), "Put the desk by the window")
	check("it begins", await until(func() -> bool: return show_now() != null and not bool(game.get("_day_busy")), 9.0))
	await take("trestle_a", "Pick up this trestle")
	await wait(0.6)
	await put("Put the trestle here")
	check("both stand", await until(func() -> bool: return stage_is(DeskShow.Stage.LEAF), 14.0), _how_far())
	await drive_to("garage")
	check("the way back is on the card", step() == "go_desk_rest", step())
	check("what he said over there is not heard here", not said().contains("Take one end"), said())
	await expect_step("go_desk_rest", "wait at the new office")
	await snap("left_in_the_garage")
	await drive_to("office")
	check("he goes on from there", await until(func() -> bool: return said().contains("just as you left it"), 8.0), said())
	check("with the two trestles in place", stage_is(DeskShow.Stage.LEAF) and (office()["desk_left"] as Array).size() == 5, _how_far())
	await snap("left_and_back")
	await take("leaf", "Take one end of the door")
	await wait(0.5)
	await click_world()
	check("the door lies there", await until(func() -> bool: return stage_is(DeskShow.Stage.THINGS), 8.0), _how_far())
	await take("lamp", "Pick up the lamp")
	await wait(0.4)
	await put("Put the lamp here")
	check("Jocke has put up the screen", await until(func() -> bool: return not (office()["desk_left"] as Array).has("monitor"), 14.0), _how_far())
	await take("pc", "Pick up the computer")
	await drive_to_with_hands("garage")
	await drive_to("office")
	check("the computer is on the floor again", spot_of("piece", "pc") != null and not player.carrying and stage_is(DeskShow.Stage.THINGS), str(office()["desk_left"]))
	check("and the lamp is lit", (place().room.get_node("Desk/DeskLight") as OmniLight3D).visible)
	await look_from(Vector3(1.0, 0, 0.9), (place().room.get_node("Desk") as Node3D).global_position + Vector3(0, 0.6, 0), "left_with_two_there")
	await take("pc", "Pick up the computer")
	await wait(0.4)
	await put("Put the computer here")
	await wait(1.4)
	await take("keyboard", "Pick up the keyboard and the mouse")
	await wait(0.4)
	await put("Put the keyboard and the mouse here")
	check("it is finished", await until(func() -> bool: return show_now() == null, 22.0), _how_far())
	_desk_as_built()
	await _the_desk_lamp()


## Whoever has something in the hands puts it down before the door. The way out is asked for by the game itself here.
func drive_to_with_hands(where: String) -> void:
	await (game.get("_places") as Places).outing.go(where)
	await until(func() -> bool: return not bool(game.get("_day_busy")), 9.0)
	await wait(0.5)


## Lit when the desk is done, and off and on again by itself.
func _the_desk_lamp() -> void:
	var light: OmniLight3D = place().room.get_node("Desk/DeskLight") as OmniLight3D
	var lamp: Node3D = place().room.get_node("Desk/Lamp") as Node3D
	check("the lamp is lit", light.visible)
	var from: Vector3 = (place().room.get_node("Desk") as Node3D).global_transform * Vector3(-0.45, 0, 1.0)
	from.y = 0.0
	await snap("lamp_on")
	await click_spot("light", "desk_lamp", from, "Turn the desk lamp off")
	check("off", not light.visible and not bool(office()["desk_lamp"]) and bool(office()["light"]))
	await snap("lamp_off")
	await click_spot("light", "desk_lamp", from, "Turn the desk lamp on")
	check("and on", light.visible and lamp.visible)


## The drying hood with Micke under it: in, heard and seen, heard at the door, and out.
func _the_hood() -> void:
	var bank: SoundBank = game.get("_sounds") as SoundBank
	var it: OfficeRoom = place().room as OfficeRoom
	var here := Vector3(0.95, 0, 0.15)
	await click_spot("hood", "hood", Vector3(0.7, 0, 0.0), "Plug in the drying hood")
	check("it is on", bool((office()["hood"] as Dictionary)["on"]) and it.hood)
	check("and Micke's hair with it", bool((place().get("_seated") as Node3D).call("is_blown")))
	await snap("hood_begins")
	await expect_said("he has noticed", "that's loud", 8.0)
	check("it hums", bool((place().mix.get("_loops") as Dictionary).has("hood_run")))
	await look_from(Vector3(0.5, 0, 0.2), Vector3(1.66, 1.1, -0.74), "hood_on")
	await look_from(here, Vector3(2.0, 0.4, -0.5), "hood_plug")
	await look(Vector3(1.30, 0, 2.30), Vector3(1.36, 1.2, 3.4))
	await wait(0.5)
	check("its bell rings at the door", int((bank.get("played") as Dictionary).get("hood_bell", 0)) > 0 if "played" in bank else bool(place().get("_by_the_door")))
	await drive_to("garage")
	await drive_to("office")
	check("it is still on", (place().room as OfficeRoom).hood and bool((place().mix.get("_loops") as Dictionary).has("hood_run")))
	await click_spot("hood", "plug", here, "Unplug the drying hood")
	await wait(1.2)
	check("it is off", not bool((office()["hood"] as Dictionary)["on"]) and not bool((place().mix.get("_loops") as Dictionary).has("hood_run")))
	await snap("hood_off")
	await _the_calendar()


func _the_calendar() -> void:
	await at_spot("thing", "calendar", Vector3(-0.1, 0, -2.0), "Look at the calendar")
	await snap("calendar")
	await click_world()
	await wait(0.7)
	check("its page is up", sheet("_calendar_sheet").is_open)
	await snap("calendar_page")
	await esc_closes("_calendar_sheet")


## Jocke turns to whoever he talks to.
func _he_turns() -> void:
	var he: Node3D = place().jocke()
	for from: Vector3 in [Vector3(1.0, 0, -0.6), Vector3(0.9, 0, 1.4)]:
		await look(from, he.global_position + Vector3(0, 1.45, 0))
		await tap(KEY_F1)
		await wait(2.6)
		var to: Vector3 = player.global_position - he.global_position
		var off: float = rad_to_deg(absf(angle_difference(he.global_rotation.y, atan2(to.x, to.z))))
		check("he faces the player while he talks", off < 45.0, "%.0f degrees off, from %s" % [off, from])
		await snap("jocke_turned")


## Tab, and the clipboard on the desk: the same drawing of this room.
func _the_drawing() -> void:
	var drawing: Control = game.get("_sketch_sheet") as Control
	await tap(KEY_TAB)
	await wait(0.7)
	check("Tab shows the drawing of the office", drawing.is_visible_in_tree())
	await snap("drawing")
	await esc_closes("_sketch_sheet")
	var clip: Interactable = spot_of("thing", "drawing")
	check("the clipboard can be clicked", clip != null)
	if clip != null:
		var desk: Transform3D = (place().room.get_node("Desk") as Node3D).global_transform
		var front: Vector3 = desk * Vector3(-0.35, 0, 0.95)
		front.y = 0
		await at_spot("thing", "drawing", front, "Look at your drawing of the room")
		await snap("clipboard_on_the_desk")
		var lying: SketchPaper = place().room.get_node("Desk/Clipboard/Drawing") as SketchPaper
		check("what lies there is the drawing itself", (lying.get_node("Page") as Node3D).visible and lying.words() == (game.get("_sketch_sheet") as SketchSheet).words_on_it(), str(lying.words()))
		await click_world()
		await wait(0.7)
		check("and is the same drawing", drawing.is_visible_in_tree())
		await esc_closes("_sketch_sheet")


## He has gone to the place that is his with the desk where it is, and not stayed in front of it.
func _he_is_out_of_the_way(when: String) -> void:
	var he: Node3D = place().jocke()
	var own: Vector3 = (place().call("_beside_desk") as Transform3D).origin
	check("Jocke is out of the way " + when, await until(func() -> bool: return he.position.distance_to(own) < 0.1, 5.0), "he stands at %s, his place is %s" % [he.position, own])


## Before the first cable the case, the keyboard and the screen all answer a click, near and far.
func _clicks_on_the_computer() -> void:
	var hud: Hud = game.get("_hud") as Hud
	var line: Label = hud.get("_line_label") as Label
	var desk: Transform3D = (place().room.get_node("Desk") as Node3D).global_transform
	for thing: String in ["Pc", "Keyboard", "Monitor/Model"]:
		for steps: float in [0.95, 2.4, 3.4]:
			var from: Vector3 = desk * Vector3(0.2, 0, steps)
			from.y = 0
			var it: Node3D = place().room.get_node("Desk/" + thing) as Node3D
			var box: AABB = it.global_transform * InArms._size_of(it)
			await look(from, box.get_center())
			await wait(0.3)
			var stood: Vector3 = player.global_position
			var before: String = prompt()
			line.text = ""
			await click_world()
			await wait(1.4)
			var seated: bool = not (game.get("_hud") as Hud).visible or int(game.get("_mode")) != 0
			var answered: bool = line.text != "" or seated or player.global_position.distance_to(stood) > 0.2 or prompt() != before
			check("%s answers a click from %.1f m" % [thing, from.distance_to(box.get_center())], answered, "[%s] then [%s] line [%s]" % [before, prompt(), line.text])
			print("        %s %.1f: [%s] line [%s] seated %s" % [thing, steps, before, line.text, seated])
			if seated:
				await tap(KEY_ESCAPE)
				await wait(1.2)


## The computer's cable, from where somebody stands in front of the desk. Behind it is a wall.
func _cable_from_the_desk() -> void:
	var desk: Transform3D = (place().room.get_node("Desk") as Node3D).global_transform
	var front: Vector3 = desk * Vector3(0.45, 0, 0.85)
	front.y = 0
	var socket: Vector3 = ((game.get("_devices") as Dictionary)["o_pc"].call("hand", "eth0") as Transform3D).origin
	# From two steps and from three the case answers, wherever on it somebody looks.
	var tower: DeviceView = (game.get("_devices") as Dictionary)["o_pc"]
	var box: AABB = tower.case_box()
	for steps: float in [1.75, 2.5]:
		var back_from: Vector3 = desk * Vector3(0.30, 0, steps)
		back_from.y = 0
		for part: Vector3 in [Vector3(0.5, 0.5, 0.5), Vector3(0.5, 0.15, 0.1), Vector3(0.5, 0.9, 0.1)]:
			await look(back_from, tower.global_transform * (box.position + box.size * part))
			await wait(0.2)
			check("the case answers from %.1f m" % player.global_position.distance_to(tower.global_position), prompt() == "Step closer" or prompt().contains("computer"), "[%s] at %s" % [prompt(), part])
	await _he_is_out_of_the_way("when the computer gets its cable")
	await snap("case_from_afar")
	check("the tag says where it is", Array(mark_texts()).any(func(text: String) -> bool: return text.contains("at the back")), str(mark_texts()))
	await click_world()
	await wait(1.6)
	check("and one click goes up to it", prompt() != "Step closer" and prompt() != "", "[%s] %.2f m away, at %s, looking %s" % [prompt(), player.camera().global_position.distance_to(tower.global_position), player.global_position, player.looks()])
	await snap("case_after_the_click")
	await look(front, socket + Vector3(0, 0.06, 0))
	await wait(0.4)
	await snap("socket_from_the_front")
	await click_world()
	await wait(0.4)
	check("the cable begins at the back of the computer", str(game.get("_held_fixed_port")) == "o_pc/eth0", prompt())
	await click_world(MOUSE_BUTTON_RIGHT)
	await wait(0.4)
	check("right click puts the cable away", game.get("_held") == null)
	await look_at_port("o_router/lan1")
	await click_world()
	await wait(0.4)
	await look(front, spot_of("pc", "o_pc").global_position)
	await wait(0.4)
	check("a cable in the hand goes into the computer that is looked at", not prompt().begins_with("Sit down"), prompt())
	await snap("cable_to_the_computer")
	await click_world()
	await wait(0.6)
	check("it is in, from the front of the desk", bool(port("o_pc", "eth0")["link"]), prompt())


## The two cables, the letter, the router's pages and the first ping, whichever router it is.
## A cable that is taken up is held by a hand, and the hand goes when the cable is in.
func _hand_on_the_plug() -> void:
	await click_spot("port", "o_fibre/lan", Vector3(0.75, 0, 0.6), "Plug in a new cable: " + _port_name("o_fibre/lan"))
	await wait(0.6)
	var hand := game.get_node_or_null("OwnHand") as DeskHands
	check("a hand holds the plug", hand != null and hand.is_holding() and hand.visible)
	await snap("hand_on_the_plug")
	await look_from(Vector3(0.6, 0, -0.4), Vector3(-0.4, 0.8, 1.6), "hand_on_the_plug_across")
	await click_world(MOUSE_BUTTON_RIGHT)
	await wait(0.6)
	check("and is gone with it", hand == null or not hand.is_holding())


func _port_name(id: String) -> String:
	return str(game.call("_port_label", id))


func _wire_and_ping(opened_before: bool = false) -> void:
	await _hand_on_the_plug()
	await cable("o_fibre/lan", "o_router/wan")
	await _cable_from_the_desk()
	check("both cables are in", bool(port("o_router", "wan")["link"]) and bool(port("o_pc", "eth0")["link"]))
	await wait(0.8)
	await look_from(Vector3(0.6, 0, 0.3), Vector3(1.9, 1.0, 0.8), "wired")
	await expect_step("office_online_fixed" if GuideSites._is_fixed(state()) else "office_online", "cables are in")
	# Whoever put up the desk the evening before has opened the letter then, and it hangs there when they come back.
	if opened_before:
		check("the letter has been opened the evening before", (firm()["seen"] as Dictionary).has("read_isp_office"))
	else:
		check("the letter is not on the wall yet", spot_of("thing", "letter_isp") == null)
		await click_spot("thing", "letter_isp_new", Vector3(0.75, 0, 2.1), "Open the letter from Gästrike Stadsnät")
		await snap("isp_letter")
		await esc_closes("_paper_sheet")
		await wait(0.8)
	check("the letter is in one place", spot_of("thing", "letter_isp_new") == null and spot_of("thing", "letter_isp") != null)
	await look_from(Vector3(1.05, 0, 1.33), Vector3(2.09, 1.40, 1.25), "isp_letter_on_the_wall")
	await click_spot("thing", "letter_isp", Vector3(1.05, 0, 1.4), "Read the letter from Gästrike Stadsnät")
	await esc_closes("_paper_sheet")
	await click_spot("router5", "o_router", Vector3(1.05, 0, 0.85), "Tallnet R5 settings")
	var router: Router5Sheet = sheet("_router5_sheet") as Router5Sheet
	check("the router's page is up", router.is_open)
	var tabs: TabBar = router.get("_tabs")
	var places: Dictionary = {}
	for index: int in tabs.tab_count:
		tabs.current_tab = index
		await wait(0.5)
		places[tabs.get_global_rect().position.round()] = true
	tabs.current_tab = 0
	await wait(0.4)
	check("the tabs stay where they are, whichever is open", places.size() == 1, str(places.keys()))
	await _internet_side(router)
	await snap("router_internet")
	await _hand_out(router)
	check("it hands out addresses", bool(device("o_router")["dhcp"]["on"]))
	await snap("router_inside")
	await esc_closes("_router5_sheet")
	check("it is not finished before somebody has tried it", str(office()["state"]) == "rented", str(office()["state"]))
	await expect_step("office_online_try", "Sit down at it")
	await sit("o_pc")
	await wait(0.4)
	await snap("pc")
	await console("o_pc", "ping stadsnat.example")
	await ping_done("o_pc")
	await snap("ping")
	check("the computer is online", str(office()["state"]) == "online", str(office()["state"]))


func _walk_boxed() -> void:
	if str(state()["place"]["at"]) != "office":
		await drive_to("office")
	await on_step("office_wire_new")
	await look_from(Vector3(0.6, 0, 0.6), Vector3(1.4, 0.2, 2.2), "box_from_the_shop")
	var id: String = str((place().call("_brought") as Dictionary).get("item", ""))
	await click_spot("box", id, Vector3(0.6, 0, 0.6), "Pick up " + str((place().call("_brought") as Dictionary).get("name", "")))
	await click_spot("put", "o_router", Vector3(1.05, 0, 0.85), "Put the router here")
	check("it stands on the counter", bool(device("o_router")["present"]) and (place().room.get_node("Firm/Router") as Node3D).visible)
	await _wire_and_ping(true)
	await stand()
	await look_from(Vector3(1.0, 0, 1.6), (place().room.get_node("Desk") as Node3D).global_position + Vector3(0, 0.9, 0), "desk_at_the_mirrors")


func _press_apply(router: Router5Sheet, page: int) -> void:
	for button: Node in (router.get("_pages") as Array)[page].find_children("*", "Button", true, false):
		if (button as Button).is_visible_in_tree() and (button as Button).text == "Apply":
			await mouse(centre_of(button as Control))
			break
	await wait(0.5)


func _internet_side(router: Router5Sheet) -> void:
	(router.get("_tabs") as TabBar).current_tab = 1
	await wait(0.4)
	if not GuideSites._is_fixed(state()):
		await mouse(centre_of(router.get("_auto") as Control))
	else:
		await mouse(centre_of(router.get("_fixed") as Control))
		await wait(0.3)
		var numbers: Dictionary = SiteLines.values(state(), game.get("_isp") as Dictionary, "office_online_fixed")
		for pair: Array in [["ip", "address"], ["mask", "mask"], ["gateway", "gateway"]]:
			await fill(edit_of(router.get("_wan") as Dictionary, pair[0]), str(numbers[pair[1]]))
	await wait(0.2)
	await _press_apply(router, 1)


func _hand_out(router: Router5Sheet) -> void:
	(router.get("_tabs") as TabBar).current_tab = 0
	await wait(0.4)
	if not (router.get("_dhcp_box") as CheckBox).button_pressed:
		await mouse(centre_of(router.get("_dhcp_box") as Control))
	var net: String = str(device("o_router")["lan"]["ip"]).get_basename()
	for pair: Array in [["first", net + ".100"], ["last", net + ".150"]]:
		await fill(edit_of(router.get("_dhcp") as Dictionary, pair[0]), pair[1])
	await tap(KEY_ENTER)
	await wait(0.5)


# Evening 6: the Server window from outside, and a rule on the phone

func open_office_window(title: String) -> void:
	var screen: PcScreen = (game.get("_monitors") as Dictionary)["o_pc"].screen
	for node: Node in screen.find_children("*", "Button", true, false):
		if (node as Button).is_visible_in_tree() and (node as Button).text.strip_edges() == title:
			await screen_click("o_pc", centre_of(node as Button))
			await wait(0.5)
			return
	check("the bar has " + title, false)


func connect_from_office(address: String) -> void:
	var window: Control = (game.get("_monitors") as Dictionary)["o_pc"].screen.get("_server") as Control
	await screen_click("o_pc", centre_of(window.get("_address") as Control))
	await tap(KEY_A, 0, true)
	await tap(KEY_DELETE)
	await type(address)
	await screen_click("o_pc", centre_of(window.get("_connect") as Control))
	await wait(3.0)


func _tell_rule(tell: TellRuleSheet, fields: Dictionary) -> void:
	for key: String in fields:
		await fill(edit_of(tell.get("_rule") as Dictionary, key), str(fields[key]))
	await mouse(centre_of(tell.get("_rule_go") as Control))
	await wait(0.5)


func _walk_server() -> void:
	check("the game opens at the office", str(state()["place"]["at"]) == "office" and place() != null)
	await expect_step("office_server", "Tomas")
	await snap("evening")
	await sit("o_pc")
	await open_office_window("Server")
	await snap("server_window")
	var values: Dictionary = GuideSites.values(state(), "office_server")
	await connect_from_office(str(values["server"]))
	await snap("not_from_here")
	check("the server's own address does not answer from here", not bool(office()["reached"]))
	await stand()
	# The router on the counter is the one that was looked at last. The rules on the phone are about the one in the garage all the same.
	game.set("_router_at", OutWork.OFFICE_ROUTER)
	await tap(KEY_F1)
	await wait(0.8)
	var tell: TellRuleSheet = place().get("_tell_sheet") as TellRuleSheet
	check("F1 rings him, and the page comes up", tell.is_open)
	await wait(0.6)
	await snap("telling_jocke")
	var second: String = str(device("router5")["wan"]["extra_ip"])
	check("a rule for the garage's second address says that address", second != "" and str(tell.call("_address_of", 2)) == second, "%s, and the page says %s" % [second, tell.call("_address_of", 2)])
	await tap(KEY_ESCAPE)
	await wait(0.4)
	check("Esc puts it away", not tell.is_open)
	await tap(KEY_F1)
	await wait(0.8)
	await _tell_rule(tell, {"from": str(values["office_ip"]), "port": "443", "to_ip": "10.9.9.9"})
	check("a wrong address is refused, and says why", tell.is_open and (tell.get("_rule_problem") as Label).text != "", (tell.get("_rule_problem") as Label).text)
	await snap("telling_wrong")
	await _tell_rule(tell, {"from": str(values["office_ip"]), "port": "444", "to_ip": str(values["server"])})
	await expect_said("he reads back exactly that", "port 444")
	await snap("read_back")
	await wait(1.0)
	await tap(KEY_F1)
	await wait(0.8)
	check("the page is up again", tell.is_open)
	await snap("telling_change")
	await mouse(centre_of(tell.row_button(int((device("router5")["rules"] as Array)[-1]["id"]), "Edit")))
	await wait(0.3)
	await _tell_rule(tell, {"port": "443"})
	await expect_said("and the change", "port 443")
	check("the rule is right now", str(office()["open_to"]) == "us", str(office()["open_to"]))
	await on_step("office_server_there")
	await sit("o_pc")
	await open_office_window("Server")
	await connect_from_office(str(values["wan"]))
	check("the server answers", bool(office()["reached"]), str(office()["tried"]))
	await snap("server_from_outside")
	await stand()


# The window

## Before Gittan has asked for a line on the window, a click on the brown paper does nothing.
func _the_paper_can_stay() -> void:
	var seen: Dictionary = firm()["seen"]
	check("her mail about the window has been read", seen.has("mail_gittan_sign"), str(seen.keys()))
	var kept: Variant = seen.get("mail_gittan_sign")
	seen.erase("mail_gittan_sign")
	await at_spot("paper", "window", Vector3(-0.6, 0, 1.7), str((place().get("_words") as Dictionary)["paper_later"]))
	await click_world()
	await wait(0.5)
	check("an early click leaves the paper up", (place().room as OfficeRoom).paper and ((place().room as OfficeRoom).get_node("Room/WindowPaper") as Node3D).visible)
	seen["mail_gittan_sign"] = kept
	await wait(0.3)


func _walk_sign() -> void:
	await expect_step("sign_there", "inside of the window")
	await look_from(Vector3(0.6, 0, 1.4), Vector3(0.0, 1.4, 3.4), "paper_on_the_window")
	var it: OfficeRoom = place().room as OfficeRoom
	check("the brown paper is up", it.paper)
	await _the_paper_can_stay()
	await click_spot("paper", "window", Vector3(-0.6, 0, 1.7), "Take down the brown paper")
	check("it rolls down before the eyes", (it.get_node("Room/WindowPaper") as Node3D).visible and not (it.get_node("Room/PaperRests") as Node3D).visible)
	await wait(0.2)
	check("on its way down it can't be clicked again", not (place().call("_spots", "paper") as Array).any(func(one: Interactable) -> bool: return one.enabled))
	await snap("paper_comes_down")
	await wait(1.6)
	check("and down", not it.paper and not (it.get_node("Room/WindowPaper") as Node3D).visible and (it.get_node("Room/PaperRests") as Node3D).visible)
	await look_from(Vector3(-0.4, 0, 0.2), Vector3(-0.5, 1.5, 3.4), "paper_is_down")
	await click_spot("thing", "sign", Vector3(0.75, 0, 2.1), "Write the line for the window")
	var paper: SignSheet = place().get("_sign_sheet") as SignSheet
	check("the paper is up", paper.is_open)
	await snap("sign_empty")
	await mouse(centre_of(paper.get("_give") as Control))
	await wait(0.4)
	check("an empty line is not painted", str(office()["sign"]) == "")
	await type("Computers and coffee")
	await wait(0.3)
	await snap("sign_written")
	await mouse(centre_of(paper.get("_give") as Control))
	await wait(0.5)
	check("she has it", str(office()["sign"]) == "Computers and coffee", str(office()["sign"]))
	await snap("sign_given")
	await tap(KEY_ESCAPE)
	await wait(0.5)
	await at_spot("thing", "sign", Vector3(0.75, 0, 2.1), "Change the line for the window")
	await snap("while_it_is_painted")
	await drive_to("garage")
	await snap("wait_sign_in_the_garage")
	await go_home("Go home", "day_card")
	await expect_step("see_window", "Computers and coffee")
	await snap("see_window")
	await drive_to("office")
	await on_step("window_there")
	check("the paper is off the glass", not (place().room as OfficeRoom).paper)
	await look_from(Vector3(0.4, 0, -0.6), Vector3(-0.5, 1.5, 3.4), "painted")
	await click_spot("person", "gittan", (place().people["gittan"] as Node3D).global_position + Vector3(-0.8, 0, -1.0), "Talk to Gittan")
	await leave_talk(await talk_through("gittan_and_the_window"))
	check("and then it has been seen", step() != "window_there", step())


# Evening 7: Micke

func _walk_micke() -> void:
	await expect_step("micke_door", "baggy trousers")
	await drive_to("office")
	await expect_step("micke_here", "That's Micke")
	await snap("micke_at_the_door")
	await click_spot("person", "micke", (place().people["micke"] as Node3D).global_position + Vector3(0.7, 0, 1.1), "Talk to Micke")
	var talk: TalkSheet = await talk_through("micke_asks")
	await choose(talk, "You could start by asking")
	await talk_through("micke_answers")
	await choose(talk, "Fine. We've got")
	await talk_through("micke_answers_again")
	await choose(talk, "Take the chair under the hood")
	await talk_through("micke_takes_it")
	await leave_talk(talk)
	check("he sits down and goes on", await until(func() -> bool: return talk.is_open and not bool(game.get("_day_busy")), 6.0))
	await talk_through("micke_under_the_hood")
	await leave_talk(talk)
	check("he is let in", bool(office()["micke"]))
	await on_step("stage_end")
	await look_from(Vector3(-0.6, 0, -0.2), Vector3(1.66, 0.8, -0.74), "stage_end")
	await look_from(Vector3(0.5, 0, 0.5), Vector3(1.66, 0.9, -0.74), "stage_end_near")
	await look_from(Vector3(0.6, 0, -1.7), Vector3(1.5, 0.8, -0.74), "stage_end_side")
	await _the_hood()
	await click_spot("person", "micke", Vector3(0.4, 0, 0.2), "Talk to Micke")
	await leave_talk(await talk_through("micke_afterwards"))
	await drive_to("garage")
