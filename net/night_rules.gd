class_name NightRules
extends RefCounted
## What the night without power means for the commands. The host asks check() before every
## command, so none of the others has to know about the night.

## What is done on a screen or a page, and the field in the command that names whose it is.
const PAGE_OF: Dictionary = {
	"ping": "from_device", "lookup": "from_device", "connect": "from_device", "set_pc_address": "device_id", "set_pc_auto": "device_id", "renew_address": "device_id",
	"set_router_lan": "device_id", "set_internet": "device_id", "set_nat": "device_id",
	"set_dhcp": "device_id", "free_lease": "device_id", "set_extra_address": "device_id", "add_rule": "device_id", "remove_rule": "device_id",
	"change_rule": "device_id", "move_rule": "device_id", "set_vlan": "device_id", "remove_vlan": "device_id",
	"set_port_vlan": "device_id", "set_router_net": "device_id", "remove_router_net": "device_id", "set_reach": "device_id",
	"save_settings": "device_id", "set_ports_vlan": "device_id", "set_name": "device_id", "set_spanning_tree": "device_id", "open_console": "device_id", "close_console": "device_id", "set_secret": "device_id",
	"set_ports_shut": "device_id", "restart_device": "device_id",
	"set_route": "device_id", "remove_route": "device_id",
}
## What is written on PC-1. The Server window finds out by itself that nothing answers.
const ON_PC1: PackedStringArray = ["ask_micke", "ask_customer", "answer_customer", "point_name", "create_machine", "set_machine",
		"set_machine_power", "delete_machine", "reach_from_machine"]
## What is done on the old router itself, and on the server itself.
const ON_ROUTER: PackedStringArray = ["set_router_port"]
const ON_SERVER: PackedStringArray = ["set_power", "set_server_address"]
## Who has to be phoned is asleep.
const ASLEEP: PackedStringArray = ["order_fibre", "change_plan", "order_item", "return_item", "buy_server", "order_extra_address"]
## What has nothing to do with the night and takes light, time or a server that may stand still.
const LATER: PackedStringArray = ["answer_staff", "hear_customer", "send_zeb", "answer_zeb", "ask_zeb", "hang_up_zeb", "settle_zeb", "suggest_zeb", "buy_for_staff", "give_notice", "hang_note", "hire", "meet", "ring_errand", "say", "set_hours", "write_paper", "place_device", "store_device", "level_server", "plan_stop", "do_stop", "cancel_stop", "send_invoice", "set_firm_name",
		"go", "swap_device", "set_card_machine", "unplace_device", "answer_phone", "look", "talk", "ask_pause", "ask_guest", "show_work", "send_offer", "reply_mail",
		"invoice_clinic", "rent", "set_desk", "build_desk", "take_paper", "set_sign", "set_light", "plug_hood", "dictate_rule", "read_page", "cut_cable", "yard_plug", "wall_box", "box_lead", "fibre_end", "lay_fibre", "invoice_mill", "line_turn", "pin_sheet",
		"ask_stellan", "care_say", "mark_log", "set_password", "set_copy", "stop_copy", "copy_now", "try_copy_back", "set_reach_ports", "set_picture_address", "install_update",
		"restart_pc", "put_label", "invoice_care", "send_errand",
		"write_slips", "set_guard", "undo_update", "plan_updates", "pc_power", "night_drive", "wipe_pc", "put_back", "put_candle",
		"pick_notes", "answer_mum", "boy_answer", "boy_ask", "boy_city", "boy_tell", "boy_send", "boy_form", "set_watch", "hang_lamp", "call_clinic",
		"answer_auction", "go_to_auction", "look_at_lot", "set_limit", "start_selling", "bid", "pass_lot", "pay_auction", "carry_lot", "buy_from_jacket", "leave_auction",
		"make_standard", "change_standard", "use_standard", "hang_standard", "bill_way", "bill_call", "bill_bag", "bill_invoice", "bill_mail", "bill_door",
		"phone_night", "phone_say", "phone_rota",
		"sign_form", "send_paper", "judge_line", "roll_out", "write_why",
		"set_own_pay", "read_letter", "spring_call", "skip_note", "build_table", "visit_home", "leave_home", "look_at_home", "measure_home", "write_pad", "write_offer", "shut_envelope", "home_work", "home_ask", "home_moment", "shop_work", "shop_drive", "shop_look", "shop_name",
		"answer_roofs", "ask_roofs", "go_up", "go_down", "mount_dish", "aim_dish", "clamp_dish", "drop_cable",
		"take_lamp", "go_to_race", "race_talk", "lay_cable", "plug_road", "mend_road", "roll_up", "start_race", "next_heat", "race_switch", "race_pay", "leave_race",
		"empty_device", "power_plug", "plug_console"]
## What works in the dark.
const WORKS: PackedStringArray = ["connect_cable", "disconnect_cable", "note_seen", "close_chapter", "reset", "end_day",
		"night_look", "night_door", "roll_generator", "generator_lead", "start_generator", "stop_generator", "plug", "wall_plug", "night_call_micke", "night_ring", "night_answer", "night_ring_out", "night_spared"]


## What is done in bed and in the street, in the night with the phone: see PhoneNight.
const WITH_THE_PHONE: PackedStringArray = ["phone_night", "phone_say", "end_day", "note_seen", "reset"]


## Accept what can be done now, or say why not.
static func check(sim: NetworkSim, command: NetCommand) -> Dictionary:
	if PhoneNight.is_on(sim.firm) and not WITH_THE_PHONE.has(command.type_name()):
		return NetCommand.refuse("NIGHT", sim.error_text("PHONE_IN_BED"))
	if not sim.firm.night_call.is_on():
		return NetCommand.accept()
	var type: String = command.type_name()
	if ASLEEP.has(type):
		return NetCommand.refuse("NIGHT", sim.error_text("NIGHT_SHUT"))
	if LATER.has(type):
		return NetCommand.refuse("NIGHT", sim.error_text("NIGHT_LATER"))
	var device: String = ""
	if ON_PC1.has(type):
		device = NetworkSim.SENDER
	elif ON_ROUTER.has(type):
		device = "router"
	elif ON_SERVER.has(type):
		device = NetworkSim.SERVER
	elif PAGE_OF.has(type):
		device = str(command.to_dict()[PAGE_OF[type]])
	if not sim.is_present(device) or sim.has_power(device):
		return NetCommand.accept()
	var key: String = "NIGHT_NO_BUTTON" if type == "set_power" else "NIGHT_NO_POWER"
	return NetCommand.refuse("NO_POWER", sim.error_text(key + sim.no_power_key(device), {"device": sim.device_name(device)}))


static func check_night(sim: NetworkSim) -> Dictionary:
	if sim.firm.night_call.is_on():
		return NetCommand.accept()
	return NetCommand.refuse("NOT_NIGHT", sim.error_text("NIGHT_NOT_NOW"))


## The generator has to stand outside the door before anything is done with it.
static func check_generator(sim: NetworkSim) -> Dictionary:
	var night: Dictionary = check_night(sim)
	if bool(night["ok"]) and not sim.firm.night_call.rolled:
		return NetCommand.refuse("ON_TRAILER", sim.error_text("NIGHT_ON_TRAILER" if sim.firm.night_call.door else "NIGHT_DOOR_SHUT"))
	return night


## Every customer gets in. `who` picks the words: "MICKE" or "HOME".
static func check_all_in(sim: NetworkSim, who: String) -> Dictionary:
	var cut_off: Array = sim.who_is_in()["cut_off"]
	if cut_off.is_empty():
		return NetCommand.accept()
	if not sim.firm.night_call.is_live():
		return NetCommand.refuse("NOT_WORKING", sim.error_text("NIGHT_%s_DARK" % who))
	return NetCommand.refuse("NOT_WORKING", sim.error_text("NIGHT_%s_CUT_OFF" % who, {"customer": sim.firm.customers.called(str(cut_off[0]["customer"]))}))


## Whether the night can end by going home.
static func check_home(sim: NetworkSim) -> Dictionary:
	var working: Dictionary = check_all_in(sim, "HOME")
	if bool(working["ok"]) and sim.firm.night_call.ringing:
		return NetCommand.refuse("RINGING", sim.error_text("NIGHT_RINGING"))
	if bool(working["ok"]) and not sim.firm.night_call.told:
		return NetCommand.refuse("NOT_TOLD", sim.error_text("NIGHT_HOME_NOT_TOLD"))
	return working


## For a reply: what hangs on the generator now, and whether that made it stop. `how` is from NightCall:
## "tripped" for too much, "surge" when the strip was plugged into the wall as well, and "surge_again" when
## that was not the first time.
static func load_now(sim: NetworkSim, how: String) -> Dictionary:
	return {"tripped": how == NightCall.TRIP, "surge": how in [NightCall.SURGE, NightCall.SURGE_AGAIN], "surge_again": how == NightCall.SURGE_AGAIN, "watts": sim.firm.night_call.watts(), "capacity": sim.firm.night_call.capacity()}
