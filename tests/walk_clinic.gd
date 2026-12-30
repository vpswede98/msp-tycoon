extends "res://tests/walk_office.gd"
## Plays the visits to the dentist's in the real rooms, with mouse and keyboard.
##
##   godot --path . --script res://tests/walk_clinic.gd -- <folder for pictures> 1920x1080 visit_A [save]
##
## visit_A to visit_E  the first evening, from the phone to the way home, mended in that way
## late_A             the same, a year after the power cut: Eva has another beginning
## whole_P to whole_S  evenings 1, 2 and 3 in one go, without the host doing anything. Evening 2 has the offer in it
## job_P to job_S      the evening of the second job, after the first was done through the host
## half_A             the first evening left half way, again and again: with a cable in the hand, before and after it was cut
## meter_X            the visit after the new electricity meter, when nobody had pressed Save
## The save it starts from is copied. Without one it is the evening before the power cut, and that night is played through the host first.

const START_SAVE := "res://tests/saves/v4_month_done.json"
## Beside Birgitta's chair. Nobody gets past it.
const RECEPTION := Vector3(-0.53, 0, 0.62)
const BY_DOOR := Vector3(1.45, 0, 2.6)
const PASSAGE := Vector3(1.35, 0, -1.45)
const CUPBOARD := Vector3(1.40, 0, -2.45)

## What has to be brought for each way.
const BRINGS: Dictionary[String, Array] = {"P": [], "Q": ["r5_attic"], "R": ["r8"], "S": ["r8", "s24v"]}

const LATE := 460   ## a day in May 2009

var way: String = "A"


func _run() -> void:
	OutWork.forced = 1
	if DisplayServer.get_name() == "headless":
		# What is seen of things is asked at the speed of the game, because the test itself takes time.
		Engine.time_scale = 1.0 if OS.has_environment("AIM_CHECK") else 3.0
	await wait(0.3)
	await stop_game()
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var from: String = args[3] if args.size() > 3 else START_SAVE
	way = mode.get_slice("_", 1)
	_ready_save(from, mode.begins_with("job"))
	shot_number = 1
	await start_game()
	if mode.begins_with("visit") or mode.begins_with("late"):
		await _first_visit()
	elif mode.begins_with("job"):
		await _second_job()
	elif mode.begins_with("half"):
		await _half_way()
	elif mode.begins_with("whole"):
		await _first_visit()
		await _the_offer()
		await _second_job()
	else:
		await _new_meter()
	print("WALK_CLINIC %s passed=%d failed=%d" % [mode, passed, failed])
	await stop_game()
	DirAccess.remove_absolute(GameSettings.path)
	clean_up()
	quit(1 if failed > 0 else 0)


## Days go by through the host until the phone rings, or until they agreed on the second job.
func _ready_save(from: String, for_job: bool) -> void:
	var host := GameHost.new(7)
	check("the save loads", host.load_save(SaveFile.migrate(JSON.parse_string(FileAccess.get_file_as_string(from)) as Dictionary)))
	_past_the_night(host)
	if for_job:
		host = _start_of("go_clinic_2", {"apart": way, "brings": BRINGS[way]}, host)
	elif mode.begins_with("meter"):
		host = _start_of("meter", {"saves": false}, host)
	else:
		if mode.begins_with("late"):
			# A game that went on for a year after the power cut, before there was a dentist.
			OutWork.forced = 0
			for i: int in 60:
				if int(host.get_state()["firm"]["day"]) >= LATE:
					break
				host.submit(EndDayCommand.new(-1))
			OutWork.forced = 1
		for i: int in 60:
			if str(host.get_state()["firm"]["clinic"]["state"]) == ClinicJob.RANG:
				break
			host.submit(EndDayCommand.new(-1))
	OutWork.forced = 1
	print("        starts on ", host.get_state()["firm"]["date"]["text"], ", step ", Guide.step(host.get_state()))
	check("the start can be saved", SaveFile.write(host.to_save(), SAVE))


## The dentist calls only after the night of the power cut, and that night does not go by itself.
func _past_the_night(host: GameHost) -> void:
	for i: int in 60:
		if str(host.get_state()["firm"]["night"]["state"]) != "none":
			break
		host.submit(EndDayCommand.new(-1))
	var night: RefCounted = (load("res://tests/case_night.gd") as GDScript).new()
	if str(host.get_state()["firm"]["night"]["state"]) == "on":
		night.call("to_morning", host, "the power cut")
	check("the night of the power cut is over", str(host.get_state()["firm"]["night"]["state"]) == "done", str(night.get("failures")))


## The story, where nobody does anything more once it gets to a step.
class StoryUntil extends "res://tests/story2.gd":
	var stop_at: String = ""

	func _act(step: String) -> void:
		if step != stop_at:
			super(step)


func _start_of(wanted: String, choices: Dictionary, host: GameHost) -> GameHost:
	var story := StoryUntil.new()
	story.route.merge(choices, true)
	story.stop_at = wanted
	story.play_on(host)
	check("the story gets to " + wanted, Guide.step(story.h.get_state()) == wanted, str(story.problems))
	return story.h


# ---------------------------------------------------------------------------
# Helpers

## Without a window there are no pictures, and the clock goes faster.
func shot(file_name: String) -> void:
	if DisplayServer.get_name() != "headless":
		await super(file_name)


func now_at(wanted: String) -> void:
	check("the step is " + wanted, await until(func() -> bool: return step() == wanted), step())


func places() -> Places:
	return game.get("_places") as Places


func play() -> PlacePlay:
	return places().play()


func talk() -> TalkSheet:
	return places().talks.sheet


## Read what is said to the end, by clicking Go on.
func hear_out() -> String:
	var heard := PackedStringArray()
	for i: int in 40:
		if not talk().is_open:
			break
		var on: Button = talk().get("_go_on") as Button
		var words: String = (talk().get("_said") as Label).text
		if heard.is_empty() or heard[-1] != words:
			heard.append(words)
		if on.disabled:
			break
		await mouse(centre_of(on))
		await wait(0.05)
	return " ".join(heard)


func say(id: String) -> String:
	await hear_out()
	for row: Node in (talk().get("_rows") as Node).get_children():
		if str(row.get_meta("id", "")) == id and not (row as Button).disabled:
			await wait(0.5)
			await mouse(centre_of(row as Control))
			await wait(0.2)
			return await hear_out()
	check("'%s' can be said" % id, false, str((talk().get("_rows") as Node).get_children().map(func(row: Node) -> String: return str(row.get_meta("id", "")))))
	return ""


func end_talk() -> void:
	await mouse(centre_of(talk().get("_leave") as Control))
	check("the talk is over", await until(func() -> bool: return not talk().is_open))
	await wait(0.4)


## Walk up to a thing, look at it, and click it.
func click_on(kind: String, target: String, from: Vector3, wanted: String = "") -> bool:
	var spot: Interactable = spot_of(kind, target)
	if spot == null:
		check("%s %s is there" % [kind, target], false)
		return false
	await look(from, spot.global_position)
	var seen: Interactable = game.call("_look_target") as Interactable
	var ok: bool = seen == spot and (wanted == "" or prompt().begins_with(wanted))
	check("%s %s: %s" % [kind, target, prompt()], ok, "sees %s, prompt [%s], stands %s" % [seen.kind + " " + seen.target if seen != null else "nothing", prompt(), str(player.global_position)])
	await click_world()
	await wait(0.5)
	return ok


## Really walk, with W, from where the player stands. False when something is in the way.
func walk(points: Array[Vector3]) -> bool:
	for point: Vector3 in points:
		key(KEY_W, true)
		var near: bool = false
		for i: int in 420:
			var to: Vector3 = point - player.global_position
			to.y = 0.0
			if to.length() < 0.12:
				near = true
				break
			player.set("_yaw", atan2(-to.x, -to.z))
			player.set("_pitch", 0.0)
			await physics_frame
		key(KEY_W, false)
		await wait(0.15)
		if not near:
			print("        stuck at %s on the way to %s" % [str(player.global_position), str(point)])
			return false
	return true


func meet(who: String, from: Vector3) -> void:
	await look(from, play().people[who].call("click_spot").global_position)
	check("prompt: talk to " + who, prompt().begins_with("Talk to"), prompt())
	await click_world()
	check("%s talks" % who, await until(func() -> bool: return talk().is_open))
	await wait(0.4)


func drive(to: String, from: Vector3) -> void:
	await click_on("gate" if places().is_garage() else "leave", spot_target(), from)
	check("the map is open", places().outing.map.is_open)
	await snap("map_to_" + to)
	await _click_map(to)
	check("in the " + to, await until(func() -> bool: return places().at == to and not bool(game.get("_day_busy")), 40.0), places().at)
	await wait(1.0)


func spot_target() -> String:
	return "" if places().is_garage() else places().at


func _click_map(to: String) -> void:
	var map: MapSheet = places().outing.map
	var spots: Dictionary = map.get("_spots")
	check("the map has " + to, spots.has(to) and (spots[to] as Control).is_visible_in_tree())
	await mouse(centre_of(spots[to] as Control))


# ---------------------------------------------------------------------------
# The first evening

func _first_visit() -> void:
	print("== the phone")
	player = game.get_node("Player") as Player
	await wait(2.0)
	check("the step is the phone", step() == "phone_eva", step())
	var phone: Node3D = game.get_node("Mobile") as Node3D
	check("it lies there", phone.is_visible_in_tree())
	check("it rings", await until(func() -> bool: return bool(phone.call("is_ringing")), 12.0))
	await look(phone.global_position + Vector3(0, 0, 0.75), phone.global_position)
	await snap("phone_rings")
	await click_on("phone", spot_under(phone).target, phone.global_position + Vector3(0, 0, 0.75), "Answer")
	check("Eva talks", await until(func() -> bool: return talk().is_open))
	var opening: Array = PlaceTalk.opening(state())
	var own: bool = opening == SiteTalk.at("phone_eva/opening_own")
	check("she begins with %s" % ("her own power cut" if own else "the night everybody had"), own == mode.begins_with("late"), str(opening[0]))
	print("        Eva: ", opening)
	await wait(1.0)
	await snap("phone_call")
	await say("screen")
	await say("else")
	await snap("phone_choices")
	await say("come")
	await end_talk()
	await now_at("go_clinic")
	await wait(1.0)
	check("the phone is still on the bench", phone.is_visible_in_tree())
	await snap("phone_after_the_call")
	await snap("garage_door_marked")

	print("== the way there")
	await drive("clinic", Vector3(-0.2, 0, 1.7))
	await snap("clinic_first_look")
	await now_at("ask_birgitta")
	check("one mark, on Birgitta", mark_texts().size() == 1, str(mark_texts()))
	check("every cable hangs there", (game.get("_cables") as Dictionary).size() >= 11, str((game.get("_cables") as Dictionary).size()))
	check("the display says so", (play().room.get_node("Reception/CardMachine/DisplayText") as Label3D).text == "NO CONTACT")
	check("he can walk to the reception, the passage and the cupboard's door", await walk([Vector3(0.9, 0, 2.3), Vector3(0.5, 0, 0.9), RECEPTION, Vector3(0.6, 0, 1.0), Vector3(1.4, 0, 0.3), PASSAGE]))
	await meet("birgitta", Vector3(-0.9, 0, 2.55))
	await snap("birgitta_talks")
	await hear_out()
	await end_talk()
	await now_at("look_rec")

	print("== looking")
	await click_on("paper", "notebook", RECEPTION)
	await snap("notebook")
	await tap(KEY_ESCAPE)
	await wait(0.5)
	await look(PASSAGE + Vector3(0.1, 0, 0.1), spot_of("door", "treatment").global_position)
	check("the door is shut", prompt().begins_with("Knock"), prompt())
	await click_world()
	await wait(0.8)
	check("Eva answers through it", talk().is_open)
	await snap("door_knock")
	await hear_out()
	await end_talk()
	await sit("k_rec")
	await wait(2.0)
	await snap("reception_pc")
	check("it has been looked at", (clinic()["looked"] as Array).has("k_rec"))
	await stand()
	await click_on("look", "k_desk", RECEPTION)
	await snap("under_the_desk")
	await tap(KEY_C)
	await wait(0.6)
	await look(RECEPTION, spot_of("look", "k_desk").global_position)
	await snap("under_the_desk_low")
	await tap(KEY_C)
	await wait(0.4)
	check("the door is open now", bool(clinic()["door_open"]) and play().room.call("is_door_open", "treatment"))
	await wait(1.2)
	check("he can walk in", await walk([RECEPTION, Vector3(0.6, 0, 1.0), Vector3(1.4, 0, 0.3), PASSAGE, Vector3(0.45, 0, -1.50), Vector3(0.15, 0, -2.5)]))
	await snap("treatment_room")
	await sit("k_treat")
	await wait(2.0)
	await snap("treatment_pc")
	await stand()
	await click_on("look", "k_xray", Vector3(-1.40, 0, -2.95))
	await snap("xray_label")
	await tap(KEY_TAB)
	await wait(0.6)
	await snap("sketch")
	await tap(KEY_ESCAPE)
	await wait(0.5)
	await click_on("router5", "k_air", RECEPTION)
	await snap("w4_page")
	await tap(KEY_ESCAPE)
	await wait(0.5)
	await now_at("mend")
	check("no tags on the devices", mark_texts().is_empty(), str(mark_texts()))
	await click_on("door", "cupboard", PASSAGE)
	await wait(1.6)
	await look(CUPBOARD, Vector3(1.40, 1.42, -3.40))
	await snap("cupboard_open")
	await click_on("paper", "socket_list", Vector3(1.15, 0, -2.02))
	await snap("socket_list")
	await tap(KEY_ESCAPE)
	await wait(0.5)
	await click_on("router5", "k_router", CUPBOARD)
	await snap("router_page")
	await tap(KEY_ESCAPE)
	await wait(0.5)

	print("== mending, " + way)
	await call("_mend_" + (way if way in ["A", "B", "C", "D", "E"] else "A"))
	await wait(1.0)
	check("it is mended", bool(clinic()["mended"]), str(clinic()["needs"]))
	check("the machine has contact and printed", (play().room.get_node("Reception/CardMachine/DisplayText") as Label3D).text == "INSERT CARD" and (play().room.get_node("Reception/CardMachine/Receipt") as Node3D).visible)
	await look(Vector3(-0.62, 0, 2.45), Vector3(-0.70, 1.13, 1.80))
	await snap("receipt")
	await now_at("show_mended")
	await meet("birgitta", Vector3(-0.9, 0, 2.55))
	await say("mended")
	await snap("birgitta_mended")
	await end_talk()
	await now_at("home_clinic")
	await meet("zeb", Vector3(0.3, 0, 2.2))
	await snap("zeb")
	await hear_out()
	await snap("zeb_choice")
	await say("dentist")
	check("an answer, and that was it", await until(func() -> bool: return not talk().is_open))
	await wait(1.0)
	var eva: Node3D = play().people["eva"]
	await meet("eva", eva.global_position + Vector3(0.75, 0, 0.75) if eva.global_position.z > 0.0 else eva.global_position + eva.global_basis.z * 0.85)
	await snap("eva")
	await say("son")
	await end_talk()
	await drive("garage", BY_DOOR)
	check("the garage is there again", places().is_garage() and (game.get_node("Firm") as Node3D).visible)
	check("its cables too", (game.get("_cables") as Dictionary).values().all(func(view: CableView) -> bool: return not view.port_a.begins_with("k_")))
	await snap("garage_again")
	await wait(3.0)
	check("he has something to say", said() != "" or str(game.get("_pending_line")) != "", step())


func _mend_A() -> void:
	await click_on("router5", "k_air", RECEPTION)
	await _dhcp_off()
	await snap("w4_dhcp_off")
	await tap(KEY_ESCAPE)
	await wait(0.5)


func _dhcp_off() -> void:
	var page: Sheet = sheet("_router5_sheet")
	await mouse(centre_of(page.get("_dhcp_box") as Control))
	await mouse(centre_of(find_button(page.get("_dhcp_part") as Control, "Apply")))
	await wait(0.5)


func _mend_B() -> void:
	await _internet_auto("k_air")
	await _away("k_air/lan1")
	await click_on("router5", "k_air", RECEPTION)
	await snap("w4_wan")
	await tap(KEY_ESCAPE)
	await wait(0.5)


## Two routers in a row, and an opening for the patient records in the inner one.
func _mend_E() -> void:
	await _internet_auto("k_air")
	check("the records are what is left", step() == "mend_left" and not bool(clinic()["mended"]), step())
	await wait(3.0)
	await snap("behind_the_box")
	var page: Sheet = await _open_page("k_air", 2)
	await fill(edit_of(page.get("_rule"), "port"), "8400")
	await fill(edit_of(page.get("_rule"), "to_ip"), str(device("k_rec")["ports"]["eth0"]["ip"]))
	await snap("opening_filled_in")
	await mouse(centre_of(page.get("_rule_go") as Control))
	await wait(0.6)
	await snap("opening_made")
	await _shut_page()


func _mend_C() -> void:
	await _pull("k_desk/5")
	await click_world(MOUSE_BUTTON_RIGHT)
	await wait(0.4)


func _mend_D() -> void:
	await sit("k_rec")
	await screen_press("k_rec", "Use this one")
	await set_pc("k_rec", "192.168.1.30", "255.255.255.0", "192.168.1.1")
	await snap("typed_reception")
	await stand()
	await click_on("card", "k_card", Vector3(-0.62, 0, 2.45))
	await snap("card_machine")
	var card: CardMachineSheet = (play() as ClinicPlay).get("_card")
	for press_key: String in ["menu", "2"]:
		await _card_key(card, press_key)
	for text: String in ["192.168.1.31", "255.255.255.0", "192.168.1.1"]:
		for letter: String in text:
			await _card_key(card, letter)
		await _card_key(card, "ok")
	await snap("card_machine_saved")
	await tap(KEY_ESCAPE)
	await wait(0.5)


func _card_key(card: CardMachineSheet, name_of: String) -> void:
	var keys: Dictionary = card.get("_keys")
	if not keys.has(name_of):
		check("the machine has the key " + name_of, false, str(keys.keys()))
		return
	await mouse(centre_of(keys[name_of] as Control))


## Where somebody can stand to reach a socket, by the room it is in.
func _stand_for(port_id: String) -> Vector3:
	match port_id.get_slice("/", 0):
		"k_air":
			return RECEPTION
		"k_desk":
			return RECEPTION
		"k_router", "k_switch", "k_fibre", "k_r5", "k_r8", "k_s24v":
			return CUPBOARD
		"k_card":
			return Vector3(-0.15, 0, 1.75)
		"k_panel":
			return {"r4": RECEPTION, "r5": Vector3(1.60, 0, 0.75), "r3": RECEPTION}.get(port_id.get_slice("/", 1), CUPBOARD)
	return PASSAGE


func _at_socket(port_id: String) -> void:
	var parts: PackedStringArray = port_id.split("/")
	var mouth: Transform3D = (game.get("_devices") as Dictionary)[parts[0]].call("hand", parts[1])
	var low: bool = mouth.origin.y < 0.6
	if low:
		await tap(KEY_C)
		await wait(0.4)
	await look(_stand_for(port_id), mouth.origin)
	var seen: Interactable = game.call("_look_target") as Interactable
	check("at %s: %s" % [port_id, prompt()], seen != null and seen.kind == "port" and seen.target == port_id, "sees %s from %s" % [seen.kind + " " + seen.target if seen != null else "nothing", str(player.global_position)])
	await click_world()
	await wait(0.4)
	if low:
		await tap(KEY_C)
		await wait(0.4)


func _pull(port_id: String) -> void:
	await _at_socket(port_id)
	check("the plug is in the hand", game.get("_held") != null)


func _plug(port_id: String) -> void:
	await _at_socket(port_id)
	check("it is plugged in", game.get("_held") == null)


# ---------------------------------------------------------------------------
# The evening in between: the invoice for the visit and the offer

func _the_offer() -> void:
	print("== the evening in between")
	await wait(1.0)
	if step() != "visit_invoice":
		await go_home("Go home", "")
	await now_at("visit_invoice")
	await use_thing("InvoicePad", BENCH_FROM, "Fill in a blank invoice", "_invoice_sheet")
	await mouse(centre_of(sheet("_invoice_sheet").get("_post") as Button))
	await wait(0.6)
	await snap("invoice_posted")
	await esc_closes("_invoice_sheet")
	for i: int in 6:
		if step() == "offer":
			break
		await go_home("Go home", "")
		await wait(0.5)
	if step() == "offer_ask_first":
		# Nobody asked Zeb what he reaches, so she has to be told that there is more to do.
		await sit("pc1")
		await open_mail("eva_quiet")
		await snap("eva_quiet")
		await screen_click("pc1", centre_of((pc().get("_mail_actions") as Array).filter(func(one: Button) -> bool: return one.is_visible_in_tree())[0] as Control))
		await wait(0.6)
		await stand()
		for i: int in 4:
			if step() == "offer":
				break
			await go_home("Go home", "")
			await wait(0.5)
	await now_at("offer")
	await sit("pc1")
	await open_mail("eva_zeb" if (clinic()["mails"] as Array).any(func(mail: Dictionary) -> bool: return str(mail["id"]) == "eva_zeb") else str(clinic()["mails"][-1]["id"]))
	await snap("eva_asks")
	await stand()
	await use_thing("Offer", BENCH_FROM, "Write the offer to Eva", "_offer_sheet")
	await wait(0.6)
	var offer: Sheet = sheet("_offer_sheet")
	await mouse(centre_of((offer.get("_pays") as Dictionary)["month"] as Control))
	var things: Dictionary = offer.get("_things") as Dictionary
	var row: String = {"P": "nothing", "Q": "r5", "R": "r8", "S": "r8_s24v"}[way]
	check("the offer has what way %s needs" % way, things.has(row), str(things.keys()))
	await mouse(centre_of(things[row] as Control))
	await wait(0.2)
	await snap("offer_filled_in")
	await mouse(centre_of(offer.get("_send") as Button))
	await wait(0.6)
	check("Eva has it", str(clinic()["state"]) == ClinicJob.AGREED, str(clinic()["state"]))
	await esc_closes("_offer_sheet")
	for i: int in 8:
		if step() == "go_clinic_2":
			break
		await go_home("Go home", "")
		await wait(0.5)


# ---------------------------------------------------------------------------
# The evening of the second job

func _second_job() -> void:
	player = game.get_node("Player") as Player
	await wait(2.0)
	await now_at("go_clinic_2")
	await drive("clinic", Vector3(-0.2, 0, 1.7))
	await snap("job_first_look")
	print("== what was brought")
	await click_on("door", "cupboard", PASSAGE)
	await wait(1.6)
	await look(CUPBOARD, Vector3(1.40, 0.9, -3.40))
	await snap("job_cupboard")
	await meet("birgitta", Vector3(-0.9, 0, 2.55))
	await say("pause")
	await end_talk()
	for item: String in BRINGS[way]:
		await _unpack(item)
	print("== apart, " + way)
	await _zeb_tries("before")
	await call("_apart_" + way)
	await wait(1.0)
	check("they are apart", bool(clinic()["apart"]) if clinic().has("apart") else step() == "show_apart", step() + " " + str(clinic()["needs"]))
	await snap("job_done_" + way)
	await _zeb_tries("after")
	await meet("birgitta", Vector3(-0.9, 0, 2.55))
	await say("finished")
	await snap("job_shown")
	await end_talk()
	await wait(0.5)
	if step() == "save_air":
		await _save_air()
	await drive("garage", BY_DOOR)
	await wait(1.0)
	check("nothing at the clinic is left", not step() in ["go_clinic_job", "go_clinic_broken"], step())


func _zeb_tries(when: String) -> void:
	await meet("zeb", Vector3(0.3, 0, 2.2))
	await say("try")
	await snap("zeb_tries_" + when)
	var why: Button = talk().get("_why") as Button
	if why != null and why.is_visible_in_tree() and not why.disabled:
		await mouse(centre_of(why))
		await wait(3.0)
		await snap("zeb_why_" + when)
		await tap(KEY_ESCAPE)
		await wait(0.6)
	if talk().is_open:
		await end_talk()


## Off the floor. The two that take the place of an old one are held, and put where that one is.
func _unpack(item: String) -> void:
	await click_on("box", item, CUPBOARD)
	if item != "r5_attic":
		check("it is in the hands", play().has_hands_full())
		await wait(1.0)
		check("the eyes go up to where it goes", player.camera().global_basis.z.y < 0.5, str(-player.camera().global_basis.z))
		await snap("holding_" + item)
		await click_on("instead", "k_router" if item == "r8" else "k_switch", CUPBOARD)
	check("the hands are empty", not play().has_hands_full())
	await wait(0.6)
	await look(CUPBOARD, Vector3(1.40, 1.05, -3.40))
	await snap("unpacked_" + item)


## One cable from socket to socket. The first may have one in it already, which then comes out.
func _lead(from: String, to: String) -> void:
	await _at_socket(from)
	check("an end is in the hand", game.get("_held") != null, from)
	await _plug(to)
	check("%s and %s are joined" % [from, to], (state()["cables"] as Array).any(func(cable: Dictionary) -> bool: return [cable["a"], cable["b"]].has(from) and [cable["a"], cable["b"]].has(to)))


## Pull a cable out at one end and let go of it.
func _away(port_id: String) -> void:
	await _pull(port_id)
	await click_world(MOUSE_BUTTON_RIGHT)
	await wait(0.4)
	check("the cable is gone", game.get("_held") == null)


func _open_page(id: String, at: int) -> Sheet:
	await click_on("router5", id, _stand_for(id + "/lan1"))
	await open_tab(at)
	return sheet("_router5_sheet")


func _shut_page() -> void:
	await tap(KEY_ESCAPE)
	await wait(0.5)


func _internet_auto(id: String) -> void:
	var page: Sheet = await _open_page(id, 1)
	await mouse(centre_of(page.get("_auto") as Control))
	await press(page, "Apply")
	await wait(0.5)
	check(id + " asks for its address", str(device(id)["internet"]["mode"]) == "auto" if device(id).has("internet") else true, str(device(id).get("internet", {})))
	await _shut_page()


func _internet_fixed(id: String, ip: String, gateway: String) -> void:
	var page: Sheet = await _open_page(id, 1)
	await mouse(centre_of(page.get("_fixed") as Control))
	await wait(0.2)
	for pair: Array in [["ip", ip], ["mask", "255.255.255.0"], ["gateway", gateway]]:
		await fill(edit_of(page.get("_wan"), pair[0]), pair[1])
	await press(page, "Apply")
	await wait(0.5)
	await _shut_page()


func _box_hands_out(id: String, start: String) -> void:
	var page: Sheet = await _open_page(id, 0)
	var box: CheckBox = page.get("_dhcp_box") as CheckBox
	if not box.button_pressed:
		await mouse(centre_of(box))
	for pair: Array in [["first", start + "100"], ["last", start + "150"]]:
		await fill(edit_of(page.get("_dhcp"), pair[0]), pair[1])
	await mouse(centre_of(find_button(page.get("_dhcp_part") as Control, "Apply")))
	await wait(0.5)
	check(id + " hands out addresses", bool(device(id)["dhcp"]["on"]), str(device(id)["dhcp"]))
	await _shut_page()


func _new_net() -> void:
	var page: Sheet = await _open_page("k_router", 3)
	for pair: Array in [["name", "Waiting room"], ["ip", "192.168.5.1"], ["mask", "255.255.255.0"]]:
		await fill(edit_of(page.get("_net"), pair[0]), pair[1])
	await mouse(centre_of(page.get("_net")["port"]["boxes"]["lan2"] as Control))
	await mouse(centre_of(page.get("_net")["dhcp"]["box"] as Control))
	await wait(0.2)
	for pair: Array in [["first", "192.168.5.100"], ["last", "192.168.5.150"]]:
		await fill(edit_of(page.get("_net"), pair[0]), pair[1])
	await mouse(centre_of(page.get("_net_go") as Control))
	await wait(0.6)
	check("the waiting room has a network", (device("k_router")["nets"] as Array).size() == 2, str(device("k_router")["nets"]))
	await snap("waiting_room_net")
	await _shut_page()


func _no_reach() -> void:
	var page: Sheet = await _open_page("k_router", 3)
	for pair: Array in [[2, 1], [1, 2]]:
		await mouse(centre_of(page.call("reach_box", pair[0], pair[1]) as Control))
		await wait(0.4)
	await snap("no_reach")
	await _shut_page()


func _apart_P() -> void:
	await _away("k_fibre/lan")
	await _free_socket_4()
	await _lead("k_fibre/lan", "k_panel/c4")
	if _has_cable("k_air/lan1"):
		await _away("k_air/lan1")
	if not _has_cable("k_air/wan"):
		await _lead("k_panel/r4", "k_air/wan")
	await _internet_fixed("k_air", "203.0.113.71", "203.0.113.1")
	await _box_hands_out("k_air", "192.168.0.")
	await _lead("k_air/lan2", "k_panel/r5")
	await _lead("k_panel/c5", "k_router/wan")
	await _internet_auto("k_router")


func _apart_Q() -> void:
	var page: Sheet = await _open_page("k_r5", 0)
	await fill(edit_of(page.get("_lan"), "ip"), "192.168.5.1")
	await press(page, "Apply")
	await wait(0.6)
	check("the old R5 has a network of its own", str(device("k_r5")["ports"]["lan"]["ip"] if (device("k_r5")["ports"] as Dictionary).has("lan") else "192.168.5.1") == "192.168.5.1")
	await _shut_page()
	await _box_hands_out("k_r5", "192.168.5.")
	await _away("k_fibre/lan")
	await _lead("k_fibre/lan", "k_r5/wan")
	await _internet_auto("k_r5")
	await _lead("k_r5/lan1", "k_router/wan")
	await _internet_auto("k_router")
	await _free_socket_4()
	await _lead("k_r5/lan2", "k_panel/c4")
	await _air_behind()


func _apart_R() -> void:
	await _new_net()
	await _free_socket_4()
	await _lead("k_router/lan2", "k_panel/c4")
	await _air_behind()
	await _no_reach()


func _apart_S() -> void:
	await click_on("look", "k_switch", CUPBOARD)
	var page: Sheet = sheet("_switch_sheet")
	check("the switch's page opens", page.is_open)
	await fill(page.get("_number") as LineEdit, "30")
	await fill(page.get("_name") as LineEdit, "Waiting room")
	await mouse(centre_of(page.get("_add") as Control))
	await wait(0.5)
	await mouse(centre_of(page.get("_rows")[30] as Control))
	for port_name: String in ["20", "21"]:
		await mouse(centre_of(page.get("_ports")[port_name] as Control))
		await wait(0.3)
		check("port %s is in VLAN 30" % port_name, int(device("k_switch")["ports"][port_name]["vlan"]) == 30)
	await snap("clinic_vlan")
	await _shut_page()
	await _new_net()
	await _lead("k_router/lan2", "k_switch/21")
	await _free_socket_4()
	await _lead("k_switch/20", "k_panel/c4")
	await _air_behind()
	await _no_reach()


## The wireless box on wall socket 4, with its own network inside.
func _air_behind() -> void:
	if _has_cable("k_air/lan1"):
		await _away("k_air/lan1")
	if not _has_cable("k_air/wan"):
		await _lead("k_panel/r4", "k_air/wan")
	await _internet_auto("k_air")
	await _box_hands_out("k_air", "192.168.0.")


## In the cupboard the wireless box's cable comes out of socket 4, and goes to the switch from the start.
func _free_socket_4() -> void:
	if _has_cable("k_panel/c4"):
		await _away("k_panel/c4")


func _has_cable(port_id: String) -> bool:
	return bool(device(port_id.get_slice("/", 0))["ports"][port_id.get_slice("/", 1)]["link"])


func _save_air() -> void:
	var page: Sheet = await _open_page("k_air", 0)
	await snap("w4_not_saved")
	await press(page, "Save")
	await wait(0.5)
	await snap("w4_saved")
	await _shut_page()
	check("it is saved", step() != "save_air", step())


# ---------------------------------------------------------------------------
# Somebody who leaves in the middle

func play_phone_rings() -> bool:
	return bool(places().outing.get("_ringing"))

func _half_way() -> void:
	player = game.get_node("Player") as Player
	await wait(2.0)
	var phone: Node3D = game.get_node("Mobile") as Node3D
	await click_on("phone", spot_under(phone).target, phone.global_position + Vector3(0, 0, 0.75), "Answer")
	await until(func() -> bool: return talk().is_open)
	print("== hanging up at once, and answering again")
	await end_talk()
	check("she still wants somebody", step() == "phone_eva", step())
	await until(func() -> bool: return play_phone_rings(), 60.0)
	await click_on("phone", spot_under(phone).target, phone.global_position + Vector3(0, 0, 0.75), "Answer")
	await until(func() -> bool: return talk().is_open)
	await say("come")
	await end_talk()
	await drive("clinic", Vector3(-0.2, 0, 1.7))
	print("== out again without a word")
	await drive("garage", BY_DOOR)
	await now_at("go_clinic_again")
	await snap("half_garage")
	await drive("clinic", Vector3(-0.2, 0, 1.7))
	await now_at("ask_birgitta")
	print("== to the door with a cable in the hand")
	await _pull("k_desk/5")
	await look(BY_DOOR, spot_of("leave", "clinic").global_position)
	print("        the door says: ", prompt())
	await click_world()
	await wait(0.6)
	await snap("half_door_with_cable")
	if places().outing.map.is_open:
		await tap(KEY_ESCAPE)
		await wait(0.4)
	if game.get("_held") != null:
		await click_world(MOUSE_BUTTON_RIGHT)
		await wait(0.4)
	check("the hand is empty", game.get("_held") == null)
	await wait(1.0)
	print("        the step: ", step())
	print("== the card machine left without a cable")
	await _pull("k_desk/3" if _has_cable("k_desk/3") else "k_desk/2")
	await click_world(MOUSE_BUTTON_RIGHT)
	await wait(0.8)
	await snap("half_cut")
	await drive("garage", BY_DOOR)
	await now_at("go_clinic_again")
	print("== the game is closed and opened again there, and then at the clinic")
	await stop_game()
	await start_game()
	await now_at("go_clinic_again")
	await drive("clinic", Vector3(-0.2, 0, 1.7))
	var cables: int = (game.get("_cables") as Dictionary).size()
	await stop_game()
	await start_game()
	check("it opens at the clinic", await until(func() -> bool: return places().at == "clinic" and play() != null and not bool(game.get("_day_busy")), 20.0), places().at)
	await wait(1.0)
	check("with the same cables", (game.get("_cables") as Dictionary).size() == cables)
	await snap("half_loaded")
	print("== another day at home, and back")
	await drive("garage", BY_DOOR)
	await go_home("Go home", "half_next_day")
	await wait(1.0)
	print("        the day after: ", step())
	check("the clinic is what is asked for", step() in ["go_clinic", "go_clinic_again", "wait_clinic_fault"], step())
	await drive("clinic", Vector3(-0.2, 0, 1.7))
	print("        there: ", step(), " ", clinic()["needs"].map(func(need: Dictionary) -> String: return "%s %s" % [need["id"], need["ok"]]))
	await snap("half_back")
	for free: String in ["k_desk/2", "k_desk/3"]:
		if not _has_cable(free):
			await _pull_or_new(free)
			break
	await wait(0.8)
	check("a cable can be put back, and it is mended", bool(clinic()["mended"]), step() + " " + str(clinic()["needs"]))
	await meet("birgitta", Vector3(-0.9, 0, 2.55))
	await hear_out()
	await say("mended")
	await end_talk()
	await drive("garage", BY_DOOR)
	check("and home", places().is_garage())


## The machine that lost its cable gets a new one. Its other end is where the old one was.
func _pull_or_new(free: String) -> void:
	for device_port: String in ["k_card/eth0", "k_panel/r3"]:
		if not _has_cable(device_port):
			await _lead(free, device_port)
			return
	check("something has lost its cable", false)


# ---------------------------------------------------------------------------
# After the new electricity meter: the wireless box has forgotten everything

func _new_meter() -> void:
	player = game.get_node("Player") as Player
	await wait(2.0)
	await now_at("meter")
	await drive("clinic", Vector3(-0.2, 0, 1.7))
	await now_at("meter_there")
	await snap("meter_first_look")
	await meet("birgitta", Vector3(-0.9, 0, 2.55))
	await snap("meter_birgitta")
	await hear_out()
	await say("pause")
	await end_talk()
	await _internet_fixed("k_air", "203.0.113.71", "203.0.113.1")
	await _box_hands_out("k_air", "192.168.0.")
	await wait(0.6)
	print("        now: ", step(), " ", clinic()["needs"])
	await _save_air()
	await snap("meter_done")
	if step() == "clinic_back":
		await meet("birgitta", Vector3(-0.9, 0, 2.55))
		await say("mended")
		await end_talk()
	await drive("garage", BY_DOOR)
	check("it is over", not step() in ["meter", "meter_there"], step())
